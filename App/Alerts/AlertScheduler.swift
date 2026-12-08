import DaybookCore
import Foundation
import OSLog

/// What a plan is made from, taken from `AppModel` when something changed. `rule` is the rule outside the app: the
/// bar's eye cannot be in it (spec 3.2).
struct AlertInputs {
    let enabled: Bool
    let verdict: CategoryReadVerdict
    let calendarAccess: CalendarAccess
    let rule: VisibilityRule
    /// `CalendarStore.alertReader()`: the events with their alerts, off the main thread.
    let read: EventReader
    let calendar: Calendar

    /// Everything but the events and the clock.
    struct Key: Equatable {
        let enabled: Bool
        let verdict: CategoryReadVerdict
        let calendarAccess: CalendarAccess
        let rule: VisibilityRule
    }

    var key: Key { Key(enabled: enabled, verdict: verdict, calendarAccess: calendarAccess, rule: rule) }
}

@MainActor
protocol AlertScheduling: AnyObject {
    /// Where a plan the scheduler starts by itself (`AlertPlan.nextReplan`) takes its inputs: the app's state at that
    /// moment, never inputs remembered from an earlier run. `nil` (or returning `nil`): no such run.
    var currentInputs: (@MainActor () -> AlertInputs?)? { get set }
    /// Plans again soon. `force: false` (only the snapshot was published: a theme, an appearance, perhaps an unchanged
    /// rule) skips the run when `inputs.key` equals the last run's; `force: true` (the events, the clock, the
    /// foreground, the switch) always runs.
    func replan(_ inputs: AlertInputs, force: Bool)
    /// Returns once no run is going or waiting (the background pass waits for it).
    func settle() async
}

/// Keeps the system's pending requests equal to the plan (spec 6.2). One run at a time: a request while a run goes
/// on only replaces the waiting inputs, and the run that follows takes the newest. A short pause first lets a burst
/// of changes (a sidebar switch publishes, refreshes and reloads) become one run. Logs counts only, never a title.
/// Read with: `log show --last 15m --info --predicate 'subsystem == "app.trim.daybook" AND category == "alerts"'`
///
/// Only the newest inputs ever reach the centre: a run whose inputs were overtaken by a request (while it waited for
/// the permission, the pending requests or the events) adds and removes nothing and leaves the work to the run that
/// follows. Cancelling everything is never held back: it only ever takes alerts away.
@MainActor
final class AlertScheduler: AlertScheduling {
    nonisolated static let log = Logger(subsystem: "app.trim.daybook", category: "alerts")

    private let center: AlertCenter
    private let background: AlertBackgroundRefreshing?
    /// How long a request waits for more before the run (300 ms; the tests use none).
    private let pause: Duration
    private var waiting: (inputs: AlertInputs, force: Bool)?
    private var worker: Task<Void, Never>?
    private var followUp: Task<Void, Never>?
    /// When the scheduler plans again by itself; kept so a run that is skipped or left alone arms it again.
    private(set) var followUpDate: Date?
    private var lastKey: AlertInputs.Key?
    var currentInputs: (@MainActor () -> AlertInputs?)?
    /// DEBUG probe (`-debug-alerts-log`): log every pending and delivered request after each run.
    var logsRequests = false

    init(center: AlertCenter, background: AlertBackgroundRefreshing? = nil, pause: Duration = .milliseconds(300)) {
        self.center = center
        self.background = background
        self.pause = pause
    }

    func replan(_ inputs: AlertInputs, force: Bool) {
        // Anything newer than the follow-up's moment replaces it; the run arms it again.
        followUp?.cancel()
        followUp = nil
        enqueue(inputs, force: force)
    }

    func settle() async {
        while let worker { await worker.value }
    }

    private func enqueue(_ inputs: AlertInputs, force: Bool) {
        waiting = (inputs, force || (waiting?.force ?? false))
        guard worker == nil else { return }
        let pause = pause
        worker = Task { [weak self] in
            if pause > .zero { try? await Task.sleep(for: pause) }
            while let next = self?.takeWaiting() {
                await self?.run(next.inputs, force: next.force)
            }
            // No suspension between the last `takeWaiting()` and here: a request cannot slip in unseen.
            self?.worker = nil
        }
    }

    private func takeWaiting() -> (inputs: AlertInputs, force: Bool)? {
        defer { waiting = nil }
        return waiting
    }

    /// A request came after the inputs of the run going on: its result is stale, and the run unfinished. The request
    /// then always runs, whatever its own `force`: what is pending may be half of a plan that no `lastKey` describes.
    private func overtaken() -> Bool {
        guard let newer = waiting else { return false }
        waiting = (newer.inputs, true)
        return true
    }

    /// `lastKey` describes the pending requests only after a run that finished: it is cleared before the first wait
    /// and set again at the very end, never after a run that was overtaken, left alone or failed to add.
    private func run(_ inputs: AlertInputs, force: Bool) async {
        if !force, inputs.key == lastKey {
            // Nothing changed: what is pending stays, and so does the moment to plan again.
            rearmFollowUp()
            return
        }
        lastKey = nil
        let permitted = await center.permission() == .allowed
        if overtaken() { return }
        switch AlertGate.decide(enabled: inputs.enabled, permitted: permitted, calendarAccess: inputs.calendarAccess,
                                verdict: inputs.verdict) {
        case .leave:
            // Not recorded as done (`lastKey` stays cleared): the decided verdict comes as another request and plans.
            Self.log.notice("Alerts: categories not decided yet; pending alerts left as they are")
            rearmFollowUp()
            return
        case .cancelAll:
            let changes = AlertChanges.cancelAll(scheduled: await center.scheduled())
            center.remove(changes.remove)
            followUp?.cancel()
            followUp = nil
            followUpDate = nil
            background?.cancel()
            Self.log.notice("Alerts: none planned (on \(inputs.enabled), permitted \(permitted), calendars \(inputs.calendarAccess == .granted), categories \(String(describing: inputs.verdict), privacy: .public)); \(changes.remove.count) removed")
            // Removing is never held back (it only takes alerts away), but a newer request still decides afresh.
            if overtaken() { return }
        case .plan:
            let now = Date()
            let read = inputs.read
            let window = AlertPlan.readWindow(now: now, calendar: inputs.calendar)
            let events = await Task.detached(priority: .utility) { read(window) }.value
            if overtaken() { return }
            let planned = AlertPlan.make(events: events, rule: inputs.rule, now: now)
            let requests = planned.map { AlertRequest($0, calendar: inputs.calendar) }
            let scheduled = await center.scheduled()
            if overtaken() { return }
            let changes = AlertChanges.between(planned: requests.map(\.stamp), scheduled: scheduled)
            center.remove(changes.remove)
            let adding = Set(changes.add)
            var failed = 0
            for request in requests where adding.contains(request.planned.id) {
                // Each add waits on the system: newer inputs may come in between and must win.
                if overtaken() { return }
                guard let system = request.request(now: Date()) else { continue }
                do { try await center.add(system) } catch { failed += 1 }
            }
            if overtaken() { return }
            Self.log.notice("Alerts: \(events.count) events read, \(planned.count) planned, \(changes.remove.count) removed, \(changes.add.count) added, \(failed) failed")
            armFollowUp(at: AlertPlan.nextReplan(after: planned, now: now))
            background?.submit()
            // A failed add leaves the run unfinished: the next request, even an unforced one, tries again.
            guard failed == 0 else { return }
        }
        lastKey = inputs.key
        if logsRequests {
            for line in await center.describe() { Self.log.notice("\(line, privacy: .public)") }
        }
    }

    /// While the app runs, plans again by itself (`AlertPlan.nextReplan`) with the inputs of that moment
    /// (`currentInputs`); any request before then replaces it.
    private func armFollowUp(at date: Date) {
        followUp?.cancel()
        followUpDate = date
        followUp = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1, date.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.fireFollowUp()
        }
    }

    /// A run that changed nothing keeps the moment a plan set (a request cancelled its timer).
    private func rearmFollowUp() {
        guard followUp == nil, let followUpDate else { return }
        armFollowUp(at: followUpDate)
    }

    /// The follow-up's moment came: plan with the app's inputs now. Does nothing while a run goes on or a request
    /// waits, whose inputs are newer than anything the follow-up could bring. Internal for the tests.
    func fireFollowUp() {
        followUp = nil
        guard worker == nil, waiting == nil, let inputs = currentInputs?() else { return }
        enqueue(inputs, force: true)
    }
}

/// Stands in for the DEBUG probe of Task 14 (docs/superpowers/plans/2026-12-08-m8-alerts.md), which replaces it.
enum AlertProbe {
    static let isProvisional = false
    static let logsRequests = false
}

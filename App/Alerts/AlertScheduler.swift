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
@MainActor
final class AlertScheduler: AlertScheduling {
    static let log = Logger(subsystem: "app.trim.daybook", category: "alerts")
    static let pause: Duration = .milliseconds(300)

    private let center: AlertCenter
    private let background: AlertBackgroundRefreshing?
    private var waiting: (inputs: AlertInputs, force: Bool)?
    private var worker: Task<Void, Never>?
    private var followUp: Task<Void, Never>?
    private var lastKey: AlertInputs.Key?
    private var lastInputs: AlertInputs?
    /// DEBUG probe (`-debug-alerts-log`): log every pending and delivered request after each run.
    var logsRequests = false

    init(center: AlertCenter, background: AlertBackgroundRefreshing? = nil) {
        self.center = center
        self.background = background
    }

    func replan(_ inputs: AlertInputs, force: Bool) {
        waiting = (inputs, force || (waiting?.force ?? false))
        guard worker == nil else { return }
        worker = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            while let next = self?.takeWaiting() {
                await self?.run(next.inputs, force: next.force)
            }
            // No suspension between the last `takeWaiting()` and here: a request cannot slip in unseen.
            self?.worker = nil
        }
    }

    func settle() async {
        while let worker { await worker.value }
    }

    private func takeWaiting() -> (inputs: AlertInputs, force: Bool)? {
        defer { waiting = nil }
        return waiting
    }

    private func run(_ inputs: AlertInputs, force: Bool) async {
        if !force, inputs.key == lastKey { return }
        let permitted = await center.permission() == .allowed
        switch AlertGate.decide(enabled: inputs.enabled, permitted: permitted, calendarAccess: inputs.calendarAccess,
                                verdict: inputs.verdict) {
        case .leave:
            // Not recorded as done: the decided verdict comes as another request and plans.
            Self.log.notice("Alerts: categories not decided yet; pending alerts left as they are")
            return
        case .cancelAll:
            let changes = AlertChanges.cancelAll(scheduled: await center.scheduled())
            center.remove(changes.remove)
            followUp?.cancel()
            background?.cancel()
            Self.log.notice("Alerts: none planned (on \(inputs.enabled), permitted \(permitted), calendars \(inputs.calendarAccess == .granted), categories \(String(describing: inputs.verdict), privacy: .public)); \(changes.remove.count) removed")
        case .plan:
            let now = Date()
            let read = inputs.read
            let window = AlertPlan.readWindow(now: now, calendar: inputs.calendar)
            let events = await Task.detached(priority: .utility) { read(window) }.value
            let planned = AlertPlan.make(events: events, rule: inputs.rule, now: now)
            let requests = planned.map { AlertRequest($0, calendar: inputs.calendar) }
            let changes = AlertChanges.between(planned: requests.map(\.stamp), scheduled: await center.scheduled())
            center.remove(changes.remove)
            let adding = Set(changes.add)
            var failed = 0
            for request in requests where adding.contains(request.planned.id) {
                guard let system = request.request(now: Date()) else { continue }
                do { try await center.add(system) } catch { failed += 1 }
            }
            Self.log.notice("Alerts: \(events.count) events read, \(planned.count) planned, \(changes.remove.count) removed, \(changes.add.count) added, \(failed) failed")
            armFollowUp(at: AlertPlan.nextReplan(after: planned, now: now))
            background?.submit()
        }
        lastKey = inputs.key
        lastInputs = inputs
        if logsRequests {
            for line in await center.describe() { Self.log.notice("\(line, privacy: .public)") }
        }
    }

    /// While the app runs, plans again by itself (`AlertPlan.nextReplan`) with the last inputs; any change before then
    /// replaces it.
    private func armFollowUp(at date: Date) {
        followUp?.cancel()
        followUp = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1, date.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self, let inputs = self.lastInputs else { return }
            self.replan(inputs, force: true)
        }
    }
}

/// Stands in for the DEBUG probe of Task 14 (docs/superpowers/plans/2026-12-08-m8-alerts.md), which replaces it.
enum AlertProbe {
    static let isProvisional = false
    static let logsRequests = false
}

import DaybookCore
import Foundation
import Testing
import UserNotifications

/// The scheduler writes to the centre only what the newest inputs plan: its own follow-up takes the app's state of
/// its moment, and a run overtaken by a request (while reading) adds nothing. Never the system's centre: a double.
@MainActor
@Suite struct AlertSchedulerTests {
    /// The centre as far as the scheduler uses it: pending requests by identifier, permission allowed.
    @MainActor
    final class FakeCenter: AlertCenter {
        struct Refused: Error {}

        var pending: [String: UNNotificationRequest] = [:]
        var added: [String] = []
        /// The next add waits until `releaseAdd()`.
        var holdsNextAdd = false
        /// Every add throws, as the system's can.
        var refusesAdds = false
        private var held: CheckedContinuation<Void, Never>?
        var isHoldingAnAdd: Bool { held != nil }

        func permission() async -> AlertPermission { .allowed }
        func askPermission() async -> AlertPermission { .allowed }
        func scheduled() async -> [AlertStamp] { pending.values.map(AlertRequest.stamp(of:)) }
        func add(_ request: UNNotificationRequest) async throws {
            if refusesAdds { throw Refused() }
            if holdsNextAdd {
                holdsNextAdd = false
                await withCheckedContinuation { held = $0 }
            }
            pending[request.identifier] = request
            added.append(request.identifier)
        }
        func releaseAdd() {
            held?.resume()
            held = nil
        }
        /// Waits (at most two seconds) until an add is held.
        func untilAnAddIsHeld() async {
            for _ in 0..<400 where !isHoldingAnAdd { try? await Task.sleep(for: .milliseconds(5)) }
        }
        func remove(_ ids: [String]) { for id in ids { pending[id] = nil } }
        func describe() async -> [String] { [] }
    }

    /// A read that waits, off the main thread, until the test lets it go.
    final class HeldRead: @unchecked Sendable {
        let started = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)

        /// Blocks the calling thread until the read began (run off the main actor).
        func waitUntilStarted() { started.wait() }
    }

    private let calendar = Calendar(identifier: .gregorian)
    private let event: EventInfo = {
        let start = Date().addingTimeInterval(2 * 3600)
        return EventInfo(key: EventKey(externalID: "api", occurrenceStart: start), calendarID: "Práce",
                         title: "Návrh API", start: start, end: start.addingTimeInterval(3600), isAllDay: false,
                         alerts: [.relative(-900)])
    }()

    private func rule(hiding calendars: Set<String> = []) -> VisibilityRule {
        VisibilityRule(calendars: VisibilityFilter(hiddenIDs: calendars), categoryFilter: CategoryFilter(),
                       categories: [], assignments: CategoryAssignments(), hidesCanceled: false)
    }

    private func inputs(enabled: Bool = true, verdict: CategoryReadVerdict = .reliable, rule: VisibilityRule? = nil,
                        read: EventReader? = nil) -> AlertInputs {
        let events = [event]
        return AlertInputs(enabled: enabled, verdict: verdict, calendarAccess: .granted, rule: rule ?? self.rule(),
                           read: read ?? { _ in events }, calendar: calendar)
    }

    private func daybookPending(_ center: FakeCenter) -> [String] {
        center.pending.keys.filter { $0.hasPrefix(AlertPlan.idPrefix) }.sorted()
    }

    @Test func plansAVisibleEventsAlert() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .zero)
        scheduler.replan(inputs(), force: true)
        await scheduler.settle()
        #expect(daybookPending(center).count == 1)
        #expect(scheduler.followUpDate != nil)
    }

    /// (a) The calendar was hidden after the plan, before the follow-up: the follow-up plans from the app's state
    /// now and takes the alert away, never adding it back from what it planned before.
    @Test func theFollowUpTakesTheInputsOfItsMoment() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .zero)
        var current = inputs()
        scheduler.currentInputs = { current }
        scheduler.replan(current, force: true)
        await scheduler.settle()
        #expect(daybookPending(center).count == 1)
        center.added = []

        current = inputs(rule: rule(hiding: ["Práce"]))
        scheduler.fireFollowUp()
        await scheduler.settle()
        #expect(daybookPending(center).isEmpty)
        #expect(center.added.isEmpty)
    }

    /// A follow-up without the app's inputs plans nothing (never from remembered ones).
    @Test func aFollowUpWithoutCurrentInputsDoesNothing() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .zero)
        scheduler.replan(inputs(), force: true)
        await scheduler.settle()
        center.pending = [:]
        scheduler.fireFollowUp()
        await scheduler.settle()
        #expect(center.pending.isEmpty)
    }

    /// (b) The switch went off while the events were being read: the read's result is dropped and everything is
    /// cancelled.
    @Test func theSwitchOffDuringAReadCancelsEverything() async {
        await overtakeARead(with: inputs(enabled: false))
    }

    /// (b) The categories turned unreliable while the events were being read: likewise.
    @Test func unreliableCategoriesDuringAReadCancelEverything() async {
        await overtakeARead(with: inputs(verdict: .unreliable))
    }

    /// (b) A calendar was hidden while the events were being read: its alert is never added.
    @Test func aHiddenCalendarDuringAReadIsNeverPlanned() async {
        await overtakeARead(with: inputs(rule: rule(hiding: ["Práce"])))
    }

    private func overtakeARead(with newer: AlertInputs) async {
        let center = FakeCenter()
        // A Daybook alert planned earlier and one that is not Daybook's.
        let old = AlertRequest(PlannedAlert(id: AlertPlan.identifier(for: event.key, fireDate: event.start),
                                            fireDate: event.start, event: event), calendar: calendar)
        try? await center.add(old.request(now: Date())!)
        let foreign = UNNotificationRequest(identifier: "someone.else", content: UNMutableNotificationContent(),
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 600, repeats: false))
        try? await center.add(foreign)
        center.added = []

        let held = HeldRead()
        let events = [event]
        let scheduler = AlertScheduler(center: center, pause: .zero)
        scheduler.replan(inputs(read: { _ in
            held.started.signal()
            held.release.wait()
            return events
        }), force: true)
        await Task.detached { held.waitUntilStarted() }.value
        scheduler.replan(newer, force: true)
        held.release.signal()
        await scheduler.settle()

        #expect(center.added.isEmpty)
        #expect(daybookPending(center).isEmpty)
        #expect(center.pending["someone.else"] != nil)
    }

    /// (c) A run skipped because nothing changed (`force: false`) keeps the follow-up that the request cancelled.
    @Test func theFollowUpSurvivesASkippedRun() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .zero)
        var current = inputs()
        scheduler.currentInputs = { current }
        scheduler.replan(current, force: true)
        await scheduler.settle()
        let armed = scheduler.followUpDate
        #expect(armed != nil)

        scheduler.replan(current, force: false)
        await scheduler.settle()
        #expect(scheduler.followUpDate == armed)

        // And it still works: fired, it plans from the app's state then.
        current = inputs(rule: rule(hiding: ["Práce"]))
        scheduler.fireFollowUp()
        await scheduler.settle()
        #expect(daybookPending(center).isEmpty)
    }

    /// Overtaken while adding: hidden, then visible (that run held in an add), then hidden again without `force`
    /// (the key of the last finished run). The overtaken run counts as unfinished, so the last request plans and
    /// takes the half-added alert away.
    @Test func anOvertakenRunIsUnfinished() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .zero)
        let hidden = inputs(rule: rule(hiding: ["Práce"]))
        scheduler.replan(hidden, force: true)
        await scheduler.settle()
        #expect(daybookPending(center).isEmpty)

        center.holdsNextAdd = true
        scheduler.replan(inputs(), force: true)
        await center.untilAnAddIsHeld()
        #expect(center.isHoldingAnAdd)
        scheduler.replan(hidden, force: false)
        center.releaseAdd()
        await scheduler.settle()
        #expect(daybookPending(center).isEmpty)
    }

    /// A forced run overtaken while adding by an unforced request with the same key: the request runs whole, and
    /// what is pending is the plan.
    @Test func anUnforcedRequestAfterAnOvertakenRunStillPlans() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .zero)
        let start = Date().addingTimeInterval(3 * 3600)
        let second = EventInfo(key: EventKey(externalID: "retro", occurrenceStart: start), calendarID: "Práce",
                               title: "Retro", start: start, end: start.addingTimeInterval(3600), isAllDay: false,
                               alerts: [.relative(-600)])
        let both = [event, second]
        scheduler.replan(inputs(read: { _ in [] }), force: true)
        await scheduler.settle()

        center.holdsNextAdd = true
        scheduler.replan(inputs(read: { _ in both }), force: true)
        await center.untilAnAddIsHeld()
        #expect(center.isHoldingAnAdd)
        scheduler.replan(inputs(read: { _ in both }), force: false)
        center.releaseAdd()
        await scheduler.settle()
        #expect(daybookPending(center).count == 2)
    }

    /// An add the system refused leaves the run unfinished: the next unforced request with the same key plans again.
    @Test func aFailedAddIsTriedAgain() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .zero)
        center.refusesAdds = true
        scheduler.replan(inputs(), force: true)
        await scheduler.settle()
        #expect(daybookPending(center).isEmpty)

        center.refusesAdds = false
        scheduler.replan(inputs(), force: false)
        await scheduler.settle()
        #expect(daybookPending(center).count == 1)
    }

    /// A follow-up whose moment comes while a request waits or a run goes on leaves it to them.
    @Test func aFollowUpNeverReplacesANewerRequest() async {
        let center = FakeCenter()
        let scheduler = AlertScheduler(center: center, pause: .milliseconds(200))
        scheduler.currentInputs = { self.inputs() }
        scheduler.replan(inputs(rule: rule(hiding: ["Práce"])), force: true)
        scheduler.fireFollowUp()
        await scheduler.settle()
        #expect(daybookPending(center).isEmpty)
        #expect(center.added.isEmpty)
    }
}

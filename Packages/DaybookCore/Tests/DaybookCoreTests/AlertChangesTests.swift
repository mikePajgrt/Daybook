import Foundation
import Testing
@testable import DaybookCore

@Suite struct AlertChangesTests {
    // MARK: Gate

    @Test func plansOnlyWhenEverythingIsThereAndTheCategoriesAreReliable() {
        #expect(AlertGate.decide(enabled: true, permitted: true, calendarAccess: .granted, verdict: .reliable) == .plan)
    }

    /// Fail-closed, as the widgets: categories that may be incomplete could let a hidden event alert.
    @Test func unreliableCategoriesCancelEverything() {
        #expect(AlertGate.decide(enabled: true, permitted: true, calendarAccess: .granted, verdict: .unreliable) == .cancelAll)
    }

    /// Not known yet (the iCloud account status has not come): what is pending was planned under a reliable
    /// verdict, so it stays; nothing new is planned.
    @Test func undecidedCategoriesLeaveEverythingAsItIs() {
        #expect(AlertGate.decide(enabled: true, permitted: true, calendarAccess: .granted, verdict: .undecided) == .leave)
    }

    @Test func offWithoutPermissionOrWithoutCalendarsCancelsWhateverTheVerdict() {
        for verdict in [CategoryReadVerdict.reliable, .unreliable, .undecided] {
            #expect(AlertGate.decide(enabled: false, permitted: true, calendarAccess: .granted, verdict: verdict) == .cancelAll)
            #expect(AlertGate.decide(enabled: true, permitted: false, calendarAccess: .granted, verdict: verdict) == .cancelAll)
            for access in [CalendarAccess.denied, .notDetermined] {
                #expect(AlertGate.decide(enabled: true, permitted: true, calendarAccess: access, verdict: verdict) == .cancelAll)
            }
        }
    }

    // MARK: Changes

    private func stamp(_ id: String, _ fingerprint: String = "f") -> AlertStamp {
        AlertStamp(id: AlertPlan.idPrefix + id, fingerprint: fingerprint)
    }

    @Test func nothingChangesWhenThePlanIsPending() {
        let changes = AlertChanges.between(planned: [stamp("a"), stamp("b")], scheduled: [stamp("b"), stamp("a")])
        #expect(changes.isEmpty)
    }

    @Test func extraOnesGoMissingOnesCome() {
        let changes = AlertChanges.between(planned: [stamp("a"), stamp("c")], scheduled: [stamp("b"), stamp("a")])
        #expect(changes.remove == [AlertPlan.idPrefix + "b"])
        #expect(changes.add == [AlertPlan.idPrefix + "c"])
    }

    @Test func aChangedTextIsAddedAgainUnderItsIdentifier() {
        let changes = AlertChanges.between(planned: [stamp("a", "new")], scheduled: [stamp("a", "old")])
        #expect(changes.remove.isEmpty)
        #expect(changes.add == [AlertPlan.idPrefix + "a"])
    }

    @Test func requestsThatAreNotDaybooksAreNeverTouched() {
        let foreign = AlertStamp(id: "something-else", fingerprint: "")
        #expect(AlertChanges.between(planned: [], scheduled: [foreign]).isEmpty)
        #expect(AlertChanges.cancelAll(scheduled: [foreign, stamp("a")]).remove == [AlertPlan.idPrefix + "a"])
    }

    @Test func addingKeepsThePlansOrder() {
        let changes = AlertChanges.between(planned: [stamp("z"), stamp("a"), stamp("m")], scheduled: [])
        #expect(changes.add == ["z", "a", "m"].map { AlertPlan.idPrefix + $0 })
    }
}

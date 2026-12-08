import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct AlertPlanTests {
    private let calendar = TestCalendar.prague()
    private let meetings = Category(name: "Porady", symbol: "person.2", order: 0)
    private let children = Category(name: "Děti", symbol: "figure.and.child.holdinghands", order: 1, isHidden: true)
    private let now = TestCalendar.date(2026, 11, 17, 10)

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 17) -> Date { TestCalendar.date(2026, 11, day, hour, minute) }

    private func event(_ id: String, _ start: Date, calendar: String = "home", alerts: [EventAlert],
                       status: EventStatus = .none, occurrence: Date? = nil, allDay: Bool = false) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: occurrence ?? start), calendarID: calendar, title: id,
                  start: start, end: start.addingTimeInterval(3600), isAllDay: allDay, alerts: alerts, status: status)
    }

    private func rule(hiddenCalendars: Set<String> = [], filter: CategoryFilter = CategoryFilter(),
                      hidesCanceled: Bool = false) -> VisibilityRule {
        VisibilityRule(calendars: VisibilityFilter(hiddenIDs: hiddenCalendars), categoryFilter: filter,
                       categories: [meetings, children],
                       assignments: CategoryAssignments([
                           CategoryAssignment(categoryID: meetings.id, externalID: "standup", occurrenceStart: nil),
                           CategoryAssignment(categoryID: children.id, externalID: "swim", occurrenceStart: nil)
                       ]),
                       hidesCanceled: hidesCanceled)
    }

    private func ids(_ planned: [PlannedAlert]) -> [String] { planned.map(\.event.key.externalID) }

    @Test func plansEachFutureAlertOfAVisibleEventInTimeOrder() {
        let events = [event("late", at(15), alerts: [.relative(-900)]),
                      event("early", at(11), alerts: [.relative(0)])]
        let planned = AlertPlan.make(events: events, rule: rule(), now: now)
        #expect(planned.map(\.fireDate) == [at(11), at(14, 45)])
        #expect(ids(planned) == ["early", "late"])
    }

    @Test func severalAlertsOfOneEventAreEachPlanned() {
        let planned = AlertPlan.make(events: [event("api", at(14), alerts: [.relative(-900), .relative(-300),
                                                                             .absolute(at(12))])],
                                     rule: rule(), now: now)
        #expect(planned.map(\.fireDate) == [at(12), at(13, 45), at(13, 55)])
        #expect(Set(planned.map(\.id)).count == 3)
    }

    @Test func passedTimesAreLeftOutAndNowIsPassed() {
        let planned = AlertPlan.make(events: [event("api", at(10, 30), alerts: [.relative(-3600), .relative(-1800),
                                                                                 .relative(-900)])],
                                     rule: rule(), now: now)
        #expect(planned.map(\.fireDate) == [at(10, 15)])
    }

    @Test func anAlertAfterTheStartOfARunningEventIsPlanned() {
        let planned = AlertPlan.make(events: [event("run", at(9, 30), alerts: [.relative(3600)])], rule: rule(), now: now)
        #expect(planned.map(\.fireDate) == [at(10, 30)])
    }

    @Test func hiddenEventsAreLeftOut() {
        let events = [event("work", at(11), calendar: "work", alerts: [.relative(0)]),
                      event("standup", at(11), alerts: [.relative(0)]),
                      event("swim", at(11), alerts: [.relative(0)]),
                      event("called-off", at(11), alerts: [.relative(0)], status: .canceled),
                      event("free", at(11), alerts: [.relative(0)])]
        let hiding = rule(hiddenCalendars: ["work"], filter: CategoryFilter(hiddenIDs: [meetings.id]), hidesCanceled: true)
        // Děti is marked hidden: the rule outside the app always conceals it (there is no eye in a rule).
        #expect(ids(AlertPlan.make(events: events, rule: hiding, now: now)) == ["free"])
        #expect(ids(AlertPlan.make(events: events, rule: rule(), now: now)).sorted()
                == ["called-off", "free", "standup", "work"])
    }

    @Test func theNearestSixtyAreKept() {
        let events = (0..<100).map { event("e\($0)", now.addingTimeInterval(Double(100 - $0) * 600), alerts: [.relative(0)]) }
        let planned = AlertPlan.make(events: events, rule: rule(), now: now)
        #expect(AlertPlan.limit == 60)
        #expect(planned.count == 60)
        #expect(planned.map(\.fireDate) == planned.map(\.fireDate).sorted())
        #expect(planned.last?.fireDate == now.addingTimeInterval(60 * 600))
    }

    @Test func identifiersAreStable() {
        let api = event("api", at(14), alerts: [.relative(-900)])
        let first = AlertPlan.make(events: [api], rule: rule(), now: now)
        let later = AlertPlan.make(events: [event("other", at(16), alerts: [.relative(0)]), api], rule: rule(),
                                   now: now.addingTimeInterval(1800))
        #expect(first.first?.id == later.first { $0.event.key.externalID == "api" }?.id)
        let start = Int(at(14).timeIntervalSince1970), fire = Int(at(13, 45).timeIntervalSince1970)
        #expect(first.first?.id == "daybook.alert/\(start)/\(fire)/api")
    }

    @Test func occurrencesOfASeriesHaveTheirOwnAlerts() {
        let monday = event("series", at(9, day: 18), alerts: [.relative(-600)])
        let tuesday = event("series", at(9, day: 19), alerts: [.relative(-600)])
        let planned = AlertPlan.make(events: [tuesday, monday], rule: rule(), now: now)
        #expect(planned.map(\.fireDate) == [at(8, 50, day: 18), at(8, 50, day: 19)])
        #expect(Set(planned.map(\.id)).count == 2)
    }

    @Test func aFixedAlertOfASeriesIsPlannedOnceWithTheEarliestOccurrence() {
        let fixed = EventAlert.absolute(at(20))
        let occurrences = (18...25).map { event("daily", at(9, day: $0), alerts: [fixed]) }
        let planned = AlertPlan.make(events: occurrences.reversed(), rule: rule(), now: now)
        #expect(planned.count == 1)
        #expect(planned.first?.event.key.occurrenceStart == at(9, day: 18))
    }

    @Test func aMovedOccurrenceAlertsFromItsActualStart() {
        let moved = event("series", at(15), alerts: [.relative(-600)], occurrence: at(9))
        #expect(AlertPlan.make(events: [moved], rule: rule(), now: now).map(\.fireDate) == [at(14, 50)])
    }

    @Test func anAllDayEventAlertsFromItsLocalMidnight() {
        // 13 hours before midnight of the 18th is 11:00 on the 17th, after `now` (10:00).
        let holiday = event("holiday", at(0, day: 18), alerts: [.relative(-13 * 3600)], allDay: true)
        #expect(AlertPlan.make(events: [holiday], rule: rule(), now: now).map(\.fireDate) == [at(11, day: 17)])
    }

    @Test func theReadWindowReachesBackADayAndFiveWeeksAhead() {
        let window = AlertPlan.readWindow(now: now, calendar: calendar)
        #expect(window.start == now.addingTimeInterval(-86400))
        #expect(window.end == calendar.date(byAdding: .day, value: 35, to: now))
    }

    @Test func aFullPlanIsRenewedHalfwayElseAfterSixHours() {
        let few = AlertPlan.make(events: [event("api", at(14), alerts: [.relative(0)])], rule: rule(), now: now)
        #expect(AlertPlan.nextReplan(after: few, now: now) == now.addingTimeInterval(6 * 3600))
        let events = (1...70).map { event("e\($0)", now.addingTimeInterval(Double($0) * 120), alerts: [.relative(0)]) }
        let full = AlertPlan.make(events: events, rule: rule(), now: now)
        #expect(AlertPlan.nextReplan(after: full, now: now) == full[30].fireDate)
        let soon = (1...70).map { event("s\($0)", now.addingTimeInterval(Double($0)), alerts: [.relative(0)]) }
        #expect(AlertPlan.nextReplan(after: AlertPlan.make(events: soon, rule: rule(), now: now), now: now)
                == now.addingTimeInterval(60))
    }
}

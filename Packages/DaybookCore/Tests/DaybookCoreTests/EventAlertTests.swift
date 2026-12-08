import Foundation
import Testing
@testable import DaybookCore

@Suite struct EventAlertTests {
    private let start = TestCalendar.date(2026, 11, 17, 14)

    private func event(alerts: [EventAlert]) -> EventInfo {
        EventInfo(key: EventKey(externalID: "api", occurrenceStart: start), calendarID: "work", title: "Návrh API",
                  start: start, end: start.addingTimeInterval(3600), isAllDay: false,
                  alert: AlertOffset(minutesBefore: 15), alerts: alerts)
    }

    @Test func aRelativeAlertCountsFromTheStart() {
        #expect(EventAlert.relative(-900).fireDate(start: start) == TestCalendar.date(2026, 11, 17, 13, 45))
        #expect(EventAlert.relative(0).fireDate(start: start) == start)
        #expect(EventAlert.relative(600).fireDate(start: start) == TestCalendar.date(2026, 11, 17, 14, 10))
    }

    @Test func anAbsoluteAlertIsItsOwnInstant() {
        let fixed = TestCalendar.date(2026, 11, 16, 20)
        #expect(EventAlert.absolute(fixed).fireDate(start: start) == fixed)
    }

    @Test func alertsAreEmptyUnlessRead() {
        let plain = EventInfo(key: EventKey(externalID: "x", occurrenceStart: start), calendarID: "work", title: "x",
                              start: start, end: start, isAllDay: false)
        #expect(plain.alerts.isEmpty)
    }

    @Test func anotherKeyKeepsTheAlerts() {
        let alerts: [EventAlert] = [.relative(-900), .absolute(TestCalendar.date(2026, 11, 16, 20))]
        let moved = event(alerts: alerts).with(key: EventKey(externalID: "api", occurrenceStart: start.addingTimeInterval(86400)))
        #expect(moved.alerts == alerts)
        #expect(moved.alert == AlertOffset(minutesBefore: 15))
    }

    @Test func theEditorsDraftLeavesTheFirstAlertAlone() {
        let original = event(alerts: [.relative(-900), .relative(-300)])
        let made = EventDraft(event: original, calendar: TestCalendar.prague())
            .makeEvent(key: original.key, calendar: TestCalendar.prague())
        #expect(made.alert == original.alert)
    }
}

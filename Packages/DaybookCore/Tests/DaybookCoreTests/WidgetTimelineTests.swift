import Foundation
import Testing
@testable import DaybookCore

@Suite struct WidgetTimelineTests {
    private let calendar = TestCalendar.prague()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        TestCalendar.date(2026, 11, day, hour, minute)
    }

    private func event(_ id: String, _ start: Date, _ end: Date, allDay: Bool = false) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: "home", title: id,
                  start: start, end: end, isAllDay: allDay)
    }

    private func dates(_ events: [EventInfo], at now: Date) -> [Date] {
        WidgetTimeline.entryDates(for: events, now: now, calendar: calendar)
    }

    @Test func entriesAreNowEveryStartAndEndAheadAndMidnight() {
        let events = [event("a", at(17, 9), at(17, 11)), event("b", at(17, 14), at(17, 15, 30))]
        #expect(dates(events, at: at(17, 10)) == [at(17, 10), at(17, 11), at(17, 14), at(17, 15, 30), at(18, 0)])
    }

    @Test func instantsBeforeNowOrAfterMidnightAreLeftOut() {
        let late = event("late", at(17, 23, 30), at(18, 0, 30))
        let tomorrow = event("tomorrow", at(18, 9), at(18, 10))
        #expect(dates([late, tomorrow], at: at(17, 23)) == [at(17, 23), at(17, 23, 30), at(18, 0)])
    }

    @Test func sharedInstantsAppearOnce() {
        let events = [event("a", at(17, 11), at(17, 12)), event("b", at(17, 12), at(17, 13)),
                      event("c", at(17, 11), at(17, 13)), event("d", at(17, 10), at(17, 12))]
        #expect(dates(events, at: at(17, 10)) == [at(17, 10), at(17, 11), at(17, 12), at(17, 13), at(18, 0)])
    }

    @Test func withoutEventsNowAndMidnight() {
        #expect(dates([], at: at(17, 10)) == [at(17, 10), at(18, 0)])
    }

    @Test func allDayEventsAddNoInstant() {
        #expect(dates([event("holiday", at(17, 0), at(18, 0), allDay: true)], at: at(17, 10)) == [at(17, 10), at(18, 0)])
    }

    @Test func midnightFollowsTheCalendarAcrossTheClockChange() {
        // Europe/Prague leaves summer time on 25 October 2026: that day has 25 hours.
        #expect(WidgetTimeline.nextMidnight(after: TestCalendar.date(2026, 10, 25, 10), calendar: calendar)
                == TestCalendar.date(2026, 10, 26))
        #expect(WidgetTimeline.nextMidnight(after: TestCalendar.date(2026, 10, 25), calendar: calendar)
                == TestCalendar.date(2026, 10, 26))
    }
}

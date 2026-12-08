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

    @Test func instantsInsideAMinuteMeetAtItsEnd() {
        let events = [event("a", at(17, 10).addingTimeInterval(15), at(17, 11).addingTimeInterval(1)),
                      event("b", at(17, 10).addingTimeInterval(40), at(17, 11))]
        // a: 10:00:15–11:00:01, b: 10:00:40–11:00:00.
        #expect(dates(events, at: at(17, 9)) == [at(17, 9), at(17, 10, 1), at(17, 11), at(17, 11, 1), at(18, 0)])
    }

    /// The timeline as it was before the rounding: every start and end at its own instant.
    private func exactDates(_ events: [EventInfo], at now: Date) -> [Date] {
        let midnight = WidgetTimeline.nextMidnight(after: now, calendar: calendar)
        let changes = events.filter { !$0.isAllDay }.flatMap { [$0.start, $0.end] }.filter { now < $0 && $0 < midnight }
        return Set([now, midnight] + changes).sorted()
    }

    /// What a widget draws from an instant: the next event and its following rows, today's agenda, the days.
    private struct Shown: Equatable {
        let next: NextEvent.Pick?
        let following: [EventInfo]
        let today: TodayAgenda
        let days: DaysAgenda
    }

    private func shown(_ events: [EventInfo], at now: Date) -> Shown {
        let next = NextEvent.pick(from: events, now: now, calendar: calendar)
        return Shown(next: next,
                     following: next.map { NextEvent.following($0, in: events, now: now, calendar: calendar) } ?? [],
                     today: TodayAgenda(events: events, now: now, calendar: calendar),
                     days: DaysAgenda(events: events, now: now, calendar: calendar))
    }

    /// A thousand events every 31 seconds, at odd seconds, over eight and a half hours (about two thousand instants
    /// before the rounding, more than the day's minutes): at most one entry a minute, and in every minute of the day
    /// the entry in force shows what the entry of the timeline before the rounding showed, and what the minute
    /// itself shows (next event and its rows, today's agenda, the days).
    @Test func aBusyDayHasAtMostOneEntryAMinuteAndShowsTheSame() {
        let midnight = at(17, 0)
        let events = (0..<1000).map { index -> EventInfo in
            let start = midnight.addingTimeInterval(Double(index * 31 + 7))
            return event("e\(index)", start, start.addingTimeInterval(Double(600 + index % 97)))
        }
        let now = midnight.addingTimeInterval(1)
        let entries = dates(events, at: now)
        let before = exactDates(events, at: now)
        #expect(before.count > 24 * 60 + 2)
        #expect(entries.count <= 24 * 60 + 2)
        var cache: [Date: Shown] = [:]
        func shownCached(_ date: Date) -> Shown {
            if let known = cache[date] { return known }
            let made = shown(events, at: date)
            cache[date] = made
            return made
        }
        var newIndex = 0, oldIndex = 0
        for minute in 1..<(24 * 60) {
            let instant = midnight.addingTimeInterval(Double(minute * 60))
            while newIndex + 1 < entries.count, entries[newIndex + 1] <= instant { newIndex += 1 }
            while oldIndex + 1 < before.count, before[oldIndex + 1] <= instant { oldIndex += 1 }
            let shownNow = shownCached(entries[newIndex])
            #expect(shownNow == shownCached(before[oldIndex]), "\(minute)")
            #expect(shownNow == shownCached(instant), "\(minute)")
        }
    }

    @Test func midnightFollowsTheCalendarAcrossTheClockChange() {
        // Europe/Prague leaves summer time on 25 October 2026: that day has 25 hours.
        #expect(WidgetTimeline.nextMidnight(after: TestCalendar.date(2026, 10, 25, 10), calendar: calendar)
                == TestCalendar.date(2026, 10, 26))
        #expect(WidgetTimeline.nextMidnight(after: TestCalendar.date(2026, 10, 25), calendar: calendar)
                == TestCalendar.date(2026, 10, 26))
    }
}

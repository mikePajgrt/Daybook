import Foundation
import Testing
@testable import DaybookCore

@Suite struct NextEventTests {
    private let calendar = TestCalendar.prague()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        TestCalendar.date(2026, 11, day, hour, minute)
    }

    private func event(_ id: String, _ start: Date, _ end: Date, allDay: Bool = false) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: "home", title: id,
                  start: start, end: end, isAllDay: allDay)
    }

    private func pick(_ events: [EventInfo], at now: Date) -> NextEvent.Pick? {
        NextEvent.pick(from: events, now: now, calendar: calendar)
    }

    @Test func theNearestEventTodayThatHasNotStartedWinsOverOneInProgress() {
        let running = event("running", at(17, 9), at(17, 11))
        let soon = event("soon", at(17, 10, 30), at(17, 11))
        let later = event("later", at(17, 14), at(17, 15))
        #expect(pick([later, running, soon], at: at(17, 10)) == NextEvent.Pick(event: soon, reason: .laterToday))
    }

    @Test func withNothingLaterTodayTheEventInProgress() {
        let running = event("running", at(17, 9), at(17, 11))
        let tomorrow = event("tomorrow", at(18, 8), at(18, 9))
        #expect(pick([running, tomorrow], at: at(17, 10)) == NextEvent.Pick(event: running, reason: .inProgress))
    }

    @Test func ofSeveralInProgressTheOneThatStartedLast() {
        let long = event("long", at(17, 8), at(17, 18))
        let short = event("short", at(17, 9, 30), at(17, 10, 30))
        #expect(pick([long, short], at: at(17, 10))?.event == short)
    }

    @Test func anEventStartingNowIsInProgress() {
        #expect(pick([event("now", at(17, 10), at(17, 11))], at: at(17, 10))?.reason == .inProgress)
    }

    @Test func anEventEndingNowIsOver() {
        #expect(pick([event("ended", at(17, 9), at(17, 10))], at: at(17, 10)) == nil)
    }

    @Test func anEventFromYesterdayStillRunningCounts() {
        let night = event("night", at(16, 23), at(17, 1))
        #expect(pick([night], at: at(17, 0, 30)) == NextEvent.Pick(event: night, reason: .inProgress))
    }

    @Test func withNothingLeftTodayTomorrowsFirst() {
        let over = event("over", at(17, 9), at(17, 10))
        let second = event("second", at(18, 9), at(18, 10))
        let first = event("first", at(18, 8), at(18, 9))
        #expect(pick([over, second, first], at: at(17, 22)) == NextEvent.Pick(event: first, reason: .tomorrow))
    }

    @Test func nothingWhenTodayAndTomorrowAreEmpty() {
        #expect(pick([event("later", at(19, 9), at(19, 10)), event("over", at(17, 9), at(17, 10))], at: at(17, 12)) == nil)
        #expect(pick([], at: at(17, 12)) == nil)
    }

    @Test func allDayEventsAreNeverNext() {
        let holiday = event("holiday", at(17, 0), at(18, 0), allDay: true)
        let trip = event("trip", at(18, 0), at(19, 0), allDay: true)
        #expect(pick([holiday, trip], at: at(17, 8)) == nil)
    }

    @Test func equalStartsAreOrderedTheSameWayWhateverTheInputOrder() {
        let b = event("b", at(17, 11), at(17, 12))
        let a = event("a", at(17, 11), at(17, 12))
        #expect(pick([b, a], at: at(17, 10))?.event == a)
        #expect(pick([a, b], at: at(17, 10))?.event == a)
    }

    @Test func theFollowingEventsAreLaterOnTheSameDay() {
        let running = event("running", at(17, 9), at(17, 12))
        let next = event("next", at(17, 10, 30), at(17, 11))
        let after = event("after", at(17, 13), at(17, 14))
        let evening = event("evening", at(17, 19), at(17, 20))
        let tomorrow = event("tomorrow", at(18, 9), at(18, 10))
        let holiday = event("holiday", at(17, 0), at(18, 0), allDay: true)
        let events = [evening, running, tomorrow, next, holiday, after]
        let chosen = pick(events, at: at(17, 10))
        #expect(chosen?.event == next)
        #expect(chosen.map { NextEvent.following($0, in: events, now: at(17, 10), calendar: calendar) } == [after, evening])
    }

    @Test func tomorrowsFirstIsFollowedByTomorrowsOthers() {
        let first = event("first", at(18, 8), at(18, 9))
        let second = event("second", at(18, 10), at(18, 11))
        let later = event("later", at(19, 9), at(19, 10))
        let events = [first, second, later]
        let chosen = pick(events, at: at(17, 22))
        #expect(chosen.map { NextEvent.following($0, in: events, now: at(17, 22), calendar: calendar) } == [second])
    }
}

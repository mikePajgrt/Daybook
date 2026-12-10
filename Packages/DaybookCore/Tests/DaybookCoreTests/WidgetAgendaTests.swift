import Foundation
import Testing
@testable import DaybookCore

@Suite struct WidgetAgendaTests {
    private let calendar = TestCalendar.prague()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        TestCalendar.date(2026, 11, day, hour, minute)
    }

    private func event(_ id: String, _ start: Date, _ end: Date, allDay: Bool = false) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: "home", title: id,
                  start: start, end: end, isAllDay: allDay)
    }

    private func allDay(_ id: String, _ day: Int, days: Int = 1) -> EventInfo {
        event(id, at(day, 0), at(day + days, 0), allDay: true)
    }

    // MARK: Today

    @Test func todayKeepsTimedEventsNotYetOverAndTheAllDayOnes() {
        let over = event("over", at(17, 8), at(17, 9))
        let running = event("running", at(17, 9, 30), at(17, 10, 30))
        let later = event("later", at(17, 14), at(17, 15))
        let tomorrow = event("tomorrow", at(18, 9), at(18, 10))
        let holiday = allDay("holiday", 17)
        let trip = allDay("trip", 16, days: 3)
        let agenda = TodayAgenda(events: [later, tomorrow, over, trip, holiday, running], now: at(17, 10),
                                 calendar: calendar)
        #expect(agenda.timed == [running, later])
        #expect(agenda.allDay == [holiday, trip])
        #expect(agenda.count == 4)
        #expect(!agenda.isEmpty)
    }

    @Test func anEventFromYesterdayStillRunningIsToday() {
        let night = event("night", at(16, 23), at(17, 1))
        #expect(TodayAgenda(events: [night], now: at(17, 0, 30), calendar: calendar).timed == [night])
    }

    @Test func anEmptyDayIsEmpty() {
        #expect(TodayAgenda(events: [event("over", at(17, 8), at(17, 9))], now: at(17, 10), calendar: calendar).isEmpty)
    }

    @Test func fittingPrefersTimedEventsAndDrawsTheAllDayOnesOnTop() {
        let timed = (0..<3).map { event("t\($0)", at(17, 11 + $0), at(17, 12 + $0)) }
        let allDays = [allDay("a0", 17), allDay("a1", 17)]
        let agenda = TodayAgenda(events: timed + allDays, now: at(17, 10), calendar: calendar)
        #expect(agenda.fitting(10) == AgendaFit(rows: allDays + timed, hiddenCount: 0))
        #expect(agenda.fitting(4) == AgendaFit(rows: [allDays[0]] + timed, hiddenCount: 1))
        #expect(agenda.fitting(2) == AgendaFit(rows: [timed[0], timed[1]], hiddenCount: 3))
        #expect(agenda.fitting(0) == AgendaFit(rows: [], hiddenCount: 5))
    }

    // The lock screen: timed events first; all-day events only when no timed event of today is left to show.
    // Never both, so the lock screen never lists an all-day event beside a timed one.

    @Test func theLockScreenShowsOnlyTimedEventsWhenTodayHasAny() {
        let two = (0..<2).map { event("t\($0)", at(17, 11 + $0), at(17, 12 + $0)) }
        let four = (0..<4).map { event("u\($0)", at(17, 11 + $0), at(17, 12 + $0)) }
        let allDays = [allDay("a0", 17), allDay("a1", 17)]
        #expect(TodayAgenda(events: two + allDays, now: at(17, 10), calendar: calendar).lockScreen() == two)
        #expect(TodayAgenda(events: four + allDays, now: at(17, 10), calendar: calendar).lockScreen() == Array(four.prefix(3)))
        #expect(TodayAgenda(events: two + allDays, now: at(17, 10), calendar: calendar).lockScreen(lines: 1) == [two[0]])
    }

    @Test func theLockScreenShowsTheAllDayEventsWhenTodayHasNoTimedOnes() {
        let allDays = [allDay("a2", 17), allDay("a0", 17), allDay("a1", 16, days: 3), allDay("a3", 17)]
        let tomorrow = event("tomorrow", at(18, 9), at(18, 10))
        let agenda = TodayAgenda(events: allDays + [tomorrow], now: at(17, 10), calendar: calendar)
        #expect(agenda.lockScreen() == [allDays[1], allDays[2], allDays[0]])
        #expect(agenda.lockScreen(lines: 1) == [allDays[1]])
    }

    @Test func theLockScreenIsEmptyWithNeither() {
        let agenda = TodayAgenda(events: [event("tomorrow", at(18, 9), at(18, 10))], now: at(17, 10), calendar: calendar)
        #expect(agenda.lockScreen().isEmpty)
        #expect(agenda.isEmpty)
    }

    /// The fallback is decided at each instant: once today's last timed event is over, the all-day events come back,
    /// and the timeline has an entry at exactly that end.
    @Test func theLockScreenTurnsToTheAllDayEventsWhenTheLastTimedEventEnds() {
        let meeting = event("meeting", at(17, 11), at(17, 12))
        let holiday = allDay("holiday", 17)
        let events = [meeting, holiday]
        #expect(TodayAgenda(events: events, now: at(17, 10), calendar: calendar).lockScreen() == [meeting])
        #expect(TodayAgenda(events: events, now: at(17, 11, 30), calendar: calendar).lockScreen() == [meeting])
        #expect(TodayAgenda(events: events, now: at(17, 12), calendar: calendar).lockScreen() == [holiday])
        #expect(WidgetTimeline.entryDates(for: events, now: at(17, 10), calendar: calendar).contains(at(17, 12)))
    }

    // MARK: Days

    @Test func daysStartWithTodayAndLeaveOutEmptyLaterDays() {
        let today = event("today", at(17, 14), at(17, 15))
        let thursday = event("thursday", at(19, 9), at(19, 10))
        let holiday = allDay("holiday", 19)
        let agenda = DaysAgenda(events: [thursday, today, holiday], now: at(17, 10), calendar: calendar)
        #expect(agenda.days.map(\.day) == [at(17, 0), at(19, 0)])
        #expect(agenda.days.map(\.events) == [[today], [holiday, thursday]])
    }

    @Test func todayStaysWhenItIsEmpty() {
        let agenda = DaysAgenda(events: [event("later", at(18, 9), at(18, 10))], now: at(17, 10), calendar: calendar)
        #expect(agenda.days.map(\.day) == [at(17, 0), at(18, 0)])
        #expect(agenda.days[0].events.isEmpty)
    }

    @Test func todayDropsWhatIsOverLaterDaysKeepEverything() {
        let over = event("over", at(17, 8), at(17, 9))
        let early = event("early", at(18, 7), at(18, 8))
        let agenda = DaysAgenda(events: [over, early], now: at(17, 10), calendar: calendar)
        #expect(agenda.days.map(\.events) == [[], [early]])
    }

    @Test func timedEventsBelongToTheirStartDayAndToTodayWhileRunning() {
        let night = event("night", at(16, 22), at(17, 11))
        let overnight = event("overnight", at(18, 22), at(19, 2))
        let agenda = DaysAgenda(events: [night, overnight], now: at(17, 10), calendar: calendar)
        #expect(agenda.days.map(\.day) == [at(17, 0), at(18, 0)])
        #expect(agenda.days.map(\.events) == [[night], [overnight]])
    }

    @Test func aMultiDayAllDayEventShowsOnEachOfItsDays() {
        let agenda = DaysAgenda(events: [allDay("trip", 18, days: 2)], now: at(17, 10), calendar: calendar)
        #expect(agenda.days.map(\.day) == [at(17, 0), at(18, 0), at(19, 0)])
    }

    @Test func onlyTodayAndTheSixDaysAfterItCount() {
        let inside = event("inside", at(23, 9), at(23, 10))
        let outside = event("outside", at(24, 9), at(24, 10))
        let agenda = DaysAgenda(events: [inside, outside], now: at(17, 10), calendar: calendar)
        #expect(agenda.days.map(\.day) == [at(17, 0), at(23, 0)])
    }

    @Test func fittingFillsTheDaysInOrderAndCountsTheRest() {
        let a = event("a", at(17, 11), at(17, 12))
        let b = event("b", at(17, 13), at(17, 14))
        let c = event("c", at(18, 9), at(18, 10))
        let d = event("d", at(20, 9), at(20, 10))
        let agenda = DaysAgenda(events: [a, b, c, d], now: at(17, 10), calendar: calendar)
        #expect(agenda.count == 4)
        let three = agenda.fitting(3)
        #expect(three.days.map(\.day) == [at(17, 0), at(18, 0)])
        #expect(three.days.map(\.events) == [[a, b], [c]])
        #expect(three.hiddenCount == 1)
        #expect(agenda.fitting(1) == DaysFit(days: [AgendaDay(day: at(17, 0), events: [a])], hiddenCount: 3))
        #expect(agenda.fitting(9).hiddenCount == 0)
    }

    @Test func aBusyTodayThatDoesNotFitIsNeverDrawnAsEmpty() {
        let busy = DaysAgenda(events: [event("a", at(17, 11), at(17, 12))], now: at(17, 10), calendar: calendar)
        #expect(busy.fitting(0) == DaysFit(days: [], hiddenCount: 1))
        let empty = DaysAgenda(events: [], now: at(17, 10), calendar: calendar)
        #expect(empty.fitting(0) == DaysFit(days: [AgendaDay(day: at(17, 0), events: [])], hiddenCount: 0))
    }
}

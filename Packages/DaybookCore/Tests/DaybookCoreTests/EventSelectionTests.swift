import Foundation
import Testing
@testable import DaybookCore

@Suite struct EventSelectionTests {
    private func event(_ id: String, hour: Int = 10) -> EventInfo {
        let start = TestCalendar.date(2026, 11, 17, hour)
        return EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: "work", title: id,
                         start: start, end: start.addingTimeInterval(3600), isAllDay: false)
    }

    @Test func aSelectionOnScreenIsKept() {
        let events = [event("a"), event("b")]
        #expect(EventSelection.kept(events[1].key, among: events) == events[1].key)
    }

    @Test func nothingSelectedStaysNothing() {
        #expect(EventSelection.kept(nil, among: [event("a")]) == nil)
    }

    @Test func anEventNoLongerOnScreenIsDropped() {
        let gone = event("gone")
        #expect(EventSelection.kept(gone.key, among: [event("a")]) == nil)
        #expect(EventSelection.kept(gone.key, among: []) == nil)
    }

    @Test func anotherOccurrenceOfTheSameSeriesIsNotTheSelection() {
        let monday = event("series", hour: 10)
        let later = event("series", hour: 12)
        #expect(EventSelection.kept(monday.key, among: [later]) == nil)
    }
}

@Suite struct ClickCounterTests {
    @Test func aLoneClickIsOne() {
        var counter = ClickCounter(interval: 0.5)
        #expect(counter.click(at: 10) == 1)
    }

    @Test func aSecondClickInTimeAndPlaceIsTwo() {
        var counter = ClickCounter(interval: 0.5, tolerance: 4)
        #expect(counter.click(at: 10, x: 20, y: 30) == 1)
        #expect(counter.click(at: 10.4, x: 22, y: 27) == 2)
    }

    @Test func aSlowSecondClickStartsAgain() {
        var counter = ClickCounter(interval: 0.5)
        #expect(counter.click(at: 10) == 1)
        #expect(counter.click(at: 10.6) == 1)
        #expect(counter.click(at: 10.9) == 2)
    }

    @Test func aSecondClickElsewhereStartsAgain() {
        var counter = ClickCounter(interval: 0.5, tolerance: 4)
        #expect(counter.click(at: 10, x: 0, y: 0) == 1)
        #expect(counter.click(at: 10.1, x: 0, y: 30) == 1)
        #expect(counter.click(at: 10.2, x: 1, y: 31) == 2)
    }

    @Test func aThirdClickStartsANewPair() {
        var counter = ClickCounter(interval: 0.5)
        #expect(counter.click(at: 10) == 1)
        #expect(counter.click(at: 10.1) == 2)
        #expect(counter.click(at: 10.2) == 1)
        #expect(counter.click(at: 10.3) == 2)
    }

    @Test func aClockGoingBackDoesNotMakeADoubleClick() {
        var counter = ClickCounter(interval: 0.5)
        #expect(counter.click(at: 10) == 1)
        #expect(counter.click(at: 9.9) == 1)
    }
}

@Suite struct TimeGridClickSlotTests {
    let cal = TestCalendar.prague()
    let day = TestCalendar.date(2026, 11, 17)

    private func slot(_ y: Double) -> Date {
        TimeGridLayout.slotStart(day: day, y: y, inset: 9, hourHeight: 52, calendar: cal)
    }

    @Test func aClickFallsInTheHalfHourUnderIt() {
        // 10:00 sits at 9 + 10 × 52 = 529; 10:30 at 555.
        #expect(slot(529) == TestCalendar.date(2026, 11, 17, 10, 0))
        #expect(slot(554) == TestCalendar.date(2026, 11, 17, 10, 0))
        #expect(slot(555) == TestCalendar.date(2026, 11, 17, 10, 30))
        #expect(slot(580) == TestCalendar.date(2026, 11, 17, 10, 30))
    }

    @Test func clicksAboveMidnightOrBelowTheLastSlotStayInTheDay() {
        #expect(slot(0) == day)
        #expect(slot(5) == day)
        #expect(slot(9 + 24 * 52 + 9) == TestCalendar.date(2026, 11, 17, 23, 30))
    }

    @Test func largerTextScalesTheHours() {
        let start = TimeGridLayout.slotStart(day: day, y: 12 + 8.5 * 80, inset: 12, hourHeight: 80, calendar: cal)
        #expect(start == TestCalendar.date(2026, 11, 17, 8, 30))
    }

    @Test func aZeroHourHeightFallsBackToMidnight() {
        #expect(TimeGridLayout.slotStart(day: day, y: 300, inset: 9, hourHeight: 0, calendar: cal) == day)
    }
}

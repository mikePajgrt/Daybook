import Foundation
import Testing
@testable import DaybookCore

@Suite struct CanceledEventsTests {
    let cal = TestCalendar.prague()
    let november = TestCalendar.date(2026, 11, 17)

    private func event(_ id: String, _ title: String, status: EventStatus = .none) -> EventInfo {
        let start = TestCalendar.date(2026, 11, 17, 10)
        return EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: "work", title: title,
                         start: start, end: start.addingTimeInterval(3600), isAllDay: false, status: status)
    }

    @Test func theCanceledStatusCounts() {
        #expect(event("a", "Retro", status: .canceled).isCanceled)
        #expect(!event("a", "Retro", status: .confirmed).isCanceled)
        #expect(!event("a", "Retro", status: .tentative).isCanceled)
        #expect(!event("a", "Retro").isCanceled)
    }

    @Test(arguments: ["Canceled: Retro", "Cancelled: Retro", "Zrušeno: Retro", "CANCELED: Retro",
                      "cancelled:Retro", "zrušeno: Retro", "ZRUŠENO: Retro", "  Canceled: Retro",
                      "\tZrušeno: Retro", "Canceled:"])
    func aCancellationPrefixCounts(title: String) {
        #expect(event("a", title).isCanceled)
    }

    @Test(arguments: ["Retro", "", "Canceled Retro", "Cancel: Retro", "Retro Canceled:", "Retro – Zrušeno:",
                      "Zrušeno Retro", "Zruseno: Retro", "Nezrušeno: Retro", "Re: Canceled: Retro"])
    func otherTitlesDoNot(title: String) {
        #expect(!event("a", title).isCanceled)
    }

    @Test func shownKeepsEverythingWhileTheSettingIsOff() {
        let events = [event("a", "Retro"), event("b", "Zrušeno: Demo"), event("c", "Plán", status: .canceled)]
        #expect(events.shown(hidingCanceled: false) == events)
    }

    @Test func shownLeavesOutCanceledMeetingsWhileTheSettingIsOn() {
        let events = [event("a", "Retro"), event("b", "Zrušeno: Demo"), event("c", "Plán", status: .canceled),
                      event("d", "Cancelled: Call"), event("e", "Sprint planning", status: .tentative)]
        #expect(events.shown(hidingCanceled: true).map(\.key.externalID) == ["a", "e"])
    }

    @Test func theStatusSurvivesARekey() {
        let moved = event("a", "Retro", status: .canceled)
            .with(key: EventKey(externalID: "b", occurrenceStart: TestCalendar.date(2026, 11, 18, 10)))
        #expect(moved.status == .canceled)
    }

    @Test func theDemoHasACanceledMeeting() throws {
        let events = DemoData.events(month: november, calendar: cal)
        let canceled = try #require(events.first { $0.key.externalID == DemoData.canceledEventID })
        #expect(canceled.isCanceled && canceled.status == .canceled)
        #expect(events.shown(hidingCanceled: true).count == events.count - 1)
    }
}

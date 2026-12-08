import Foundation
import Testing
@testable import DaybookCore

@Suite struct DaybookLinkTests {
    private let calendar = TestCalendar.prague()

    private func event(_ id: String, _ start: Date) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: "home", title: id,
                  start: start, end: start.addingTimeInterval(3600), isAllDay: false)
    }

    private func resolve(_ link: DaybookLink, _ candidates: [EventInfo] = [], visible: Bool = true) -> LinkTarget {
        LinkTarget.resolve(link, candidates: candidates, calendar: calendar, isVisible: { _ in visible })
    }

    @Test func theThreeFormsRoundTrip() {
        let key = EventKey(externalID: "a&b=c+d/e?f ü#g", occurrenceStart: Date(timeIntervalSince1970: 1_795_420_800))
        for link in [DaybookLink.open, .day(year: 2026, month: 11, day: 17), .event(key)] {
            #expect(DaybookLink(url: link.url) == link)
        }
        #expect(DaybookLink.open.url.absoluteString == "daybook://open")
        #expect(DaybookLink.day(year: 2026, month: 11, day: 7).url.absoluteString == "daybook://day/2026-11-07")
    }

    @Test func anEventLinkCarriesWholeSeconds() {
        let key = EventKey(externalID: "x", occurrenceStart: Date(timeIntervalSince1970: 100.75))
        #expect(DaybookLink.event(key).url.absoluteString == "daybook://event?id=x&start=100")
    }

    @Test func theDayOfADateIsItsLocalDay() {
        #expect(DaybookLink.day(of: TestCalendar.date(2026, 11, 17, 23, 30), calendar: calendar)
                == .day(year: 2026, month: 11, day: 17))
    }

    @Test func schemeAndHostIgnoreCase() {
        #expect(DaybookLink(url: URL(string: "DAYBOOK://Day/2026-11-17")!) == .day(year: 2026, month: 11, day: 17))
    }

    @Test func anythingElseIsNoLink() {
        let texts = ["https://day/2026-11-17", "daybook://week/2026-11-17", "daybook://day/2026-13-01",
                     "daybook://day/2026-11", "daybook://day/x-y-z", "daybook://event?id=x", "daybook://event?start=100",
                     "daybook://event?id=&start=100", "daybook://event?id=x&start=soon", "daybook:"]
        for text in texts {
            #expect(DaybookLink(url: URL(string: text)!) == nil, "\(text)")
        }
    }

    @Test func aVisibleEventOpens() {
        let api = event("api", TestCalendar.date(2026, 11, 17, 13))
        #expect(resolve(.event(api.key), [api]) == .event(api))
    }

    @Test func aHiddenEventOpensOnlyItsDay() {
        let api = event("api", TestCalendar.date(2026, 11, 17, 13))
        #expect(resolve(.event(api.key), [api], visible: false) == .day(TestCalendar.date(2026, 11, 17)))
    }

    @Test func aMissingEventOpensTheDayItWasOn() {
        let key = EventKey(externalID: "gone", occurrenceStart: TestCalendar.date(2026, 11, 17, 13))
        #expect(resolve(.event(key)) == .day(TestCalendar.date(2026, 11, 17)))
    }

    @Test func theOccurrenceIsMatchedToTheSecond() {
        let api = event("api", TestCalendar.date(2026, 11, 17, 13).addingTimeInterval(0.4))
        let link = DaybookLink(url: DaybookLink.event(api.key).url)!
        #expect(resolve(link, [api]) == .event(api))
        let nextWeek = event("api", TestCalendar.date(2026, 11, 24, 13))
        #expect(resolve(link, [nextWeek]) == .day(TestCalendar.date(2026, 11, 17)))
    }

    @Test func aDayOpensADayThatDoesNotExistAndOpenDoNothing() {
        #expect(resolve(.day(year: 2026, month: 11, day: 17)) == .day(TestCalendar.date(2026, 11, 17)))
        #expect(resolve(.day(year: 2026, month: 2, day: 30)) == .nothing)
        #expect(resolve(.open) == .nothing)
    }
}

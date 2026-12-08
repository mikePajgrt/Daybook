import DaybookCore
import Foundation
import Testing

@Suite struct DaybookProviderTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        return calendar
    }()

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: hour, minute: minute))!
    }

    @Test func aPromptHasOneEntryAndAsksAgainInAnHour() {
        let source = WidgetSource.prompt(.snapshot(.missing))
        #expect(DaybookProvider.entryDates(source: source, now: at(10), calendar: calendar) == [at(10)])
        #expect(DaybookProvider.reloadDate(source: source, now: at(10), calendar: calendar) == at(11))
    }

    @Test func readyDataHasAnEntryAtEveryChangeAndAsksAgainAtMidnight() {
        let event = EventInfo(key: EventKey(externalID: "a", occurrenceStart: at(11)), calendarID: "c", title: "a",
                              start: at(11), end: at(12), isAllDay: false)
        let rule = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(), categories: [],
                                  assignments: CategoryAssignments(), hidesCanceled: false)
        let source = WidgetSource.ready(WidgetData(events: [event], rule: rule, categories: [], calendars: [],
                                                   theme: .default, appearance: .system))
        let midnight = calendar.date(from: DateComponents(year: 2026, month: 11, day: 18))!
        #expect(DaybookProvider.entryDates(source: source, now: at(10), calendar: calendar) == [at(10), at(11), at(12), midnight])
        #expect(DaybookProvider.reloadDate(source: source, now: at(10), calendar: calendar) == midnight)
    }

    @Test func theSampleIsReadyAndMadeUp() throws {
        let data = try #require(WidgetSample.source(now: at(10), calendar: calendar).data)
        #expect(data.events.count == 3)
        #expect(data.events.allSatisfy { $0.key.externalID.hasPrefix("sample-") })
    }
}

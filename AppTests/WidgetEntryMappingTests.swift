import DaybookCore
import Foundation
import SwiftUI
import Testing
import WidgetKit

@Suite struct WidgetEntryMappingTests {
    @Test func familiesBecomeShapes() {
        #expect(WidgetShape(.systemSmall) == .small)
        #expect(WidgetShape(.systemMedium) == .medium)
        #expect(WidgetShape(.systemLarge) == .large)
    }

    @Test func renderingModesBecomeInks() {
        #expect(WidgetInk(.fullColor) == .fullColor)
        #expect(WidgetInk(.accented) == .accented)
        #expect(WidgetInk(.vibrant) == .vibrant)
    }

    @Test func theKindsOfferTheirFamiliesOnTheMac() {
        #expect(NextEventWidget.families == [.systemSmall])
        #expect(AgendaWidget.families == [.systemMedium, .systemLarge])
    }

    /// The whole widget's link while the system hides the content (`.privacy`), and for the redacted placeholder:
    /// the app alone, never an event or a day.
    @Test func aHiddenOrPlaceholderWidgetLinksOnlyToTheApp() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 10))!
        let event = EventInfo(key: EventKey(externalID: "a", occurrenceStart: now.addingTimeInterval(3600)),
                              calendarID: "c", title: "a", start: now.addingTimeInterval(3600),
                              end: now.addingTimeInterval(7200), isAllDay: false)
        let rule = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(), categories: [],
                                  assignments: CategoryAssignments(), hidesCanceled: false)
        let source = WidgetSource.ready(WidgetData(events: [event], rule: rule, categories: [], calendars: [],
                                                   theme: .default, appearance: .system))
        let entry = DaybookEntry(date: now, source: source)
        // Shown: the next event, and today for the agenda.
        #expect(WidgetEntryView.link(kind: .nextEvent, entry: entry, calendar: calendar, redaction: [])
                == DaybookLink.event(event.key).url)
        #expect(WidgetEntryView.link(kind: .agenda, entry: entry, calendar: calendar, redaction: [])
                == DaybookLink.day(year: 2026, month: 11, day: 17).url)
        for kind in [WidgetKindID.nextEvent, .agenda] {
            #expect(WidgetEntryView.link(kind: kind, entry: entry, calendar: calendar, redaction: .privacy)
                    == DaybookLink.open.url)
            let placeholder = DaybookEntry(date: now, source: source, isPlaceholder: true)
            #expect(WidgetEntryView.link(kind: kind, entry: placeholder, calendar: calendar, redaction: [])
                    == DaybookLink.open.url)
        }
    }
}

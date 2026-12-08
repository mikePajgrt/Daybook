import DaybookCore
import Foundation

/// Made-up events for the widget gallery's preview and the redacted placeholder. Never the user's data, and
/// not the debug demo data, which release builds do not have.
enum WidgetSample {
    static func source(now: Date, calendar: Calendar) -> WidgetSource {
        let hour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        func event(_ id: String, after hours: Double, lasting length: Double, _ title: String, in calendarID: String,
                   at place: String? = nil) -> EventInfo {
            let start = hour.addingTimeInterval(hours * 3600)
            return EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: calendarID, title: title,
                             start: start, end: start.addingTimeInterval(length * 3600), isAllDay: false, location: place)
        }
        let events = [
            event("sample-1", after: 1, lasting: 1, String(localized: "Porada týmu"), in: "sample-work",
                  at: String(localized: "Zasedačka 2")),
            event("sample-2", after: 3, lasting: 1, String(localized: "Oběd"), in: "sample-home"),
            event("sample-3", after: 5.5, lasting: 1.5, String(localized: "Trénink"), in: "sample-home")
        ]
        let calendars = [
            CalendarInfo(id: "sample-work", title: String(localized: "Práce"), color: RGBA(r: 0.23, g: 0.51, b: 1.0),
                         sourceTitle: "", sourceKind: .local),
            CalendarInfo(id: "sample-home", title: String(localized: "Osobní"), color: RGBA(r: 1.0, g: 0.23, b: 0.31),
                         sourceTitle: "", sourceKind: .local)
        ]
        let rule = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(), categories: [],
                                  assignments: CategoryAssignments(), hidesCanceled: false)
        return .ready(WidgetData(events: events, rule: rule, categories: [], calendars: calendars,
                                 theme: .default, appearance: .system))
    }
}

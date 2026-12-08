import DaybookCore
import Foundation

/// Words for one event that the app and the widgets share: its title as shown, and what VoiceOver says.
enum EventWords {
    /// The title, or "Bez názvu".
    static func title(of event: EventInfo) -> String {
        event.title.isEmpty ? String(localized: "Bez názvu") : event.title
    }

    /// What VoiceOver says for an event wherever it is drawn: time, title, calendar, category.
    /// "13:00–14:30, Návrh API, kalendář Práce, kategorie Porady".
    static func spoken(_ event: EventInfo, calendar: Calendar, calendarTitle: String?, category: Category?) -> String {
        var parts: [String] = []
        if event.isAllDay {
            parts.append(String(localized: "celý den"))
        } else {
            parts.append(TimeText.span(event, calendar: calendar))
        }
        parts.append(title(of: event))
        if let calendarTitle { parts.append(String(localized: "kalendář \(calendarTitle)")) }
        if let category { parts.append(self.category(category)) }
        return parts.joined(separator: ", ")
    }

    /// "kategorie Porady".
    static func category(_ category: Category) -> String {
        String(localized: "kategorie \(category.name)")
    }
}

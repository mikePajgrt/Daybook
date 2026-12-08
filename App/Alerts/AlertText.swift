import DaybookCore
import Foundation

/// What an alert says (spec 6.2): the event's title, then when it is and where. Never the calendar's name, notes,
/// attendees or category. Title and place are anyone's text (an invitation brings them): both are bounded as the
/// widgets bound them (`TextBound`), before any formatting looks at them.
enum AlertText {
    /// As the widgets' `WidgetText.shownCharacters`: more than a banner or the lock screen ever shows.
    static let shownCharacters = 200

    /// The day in front of the time when the alert goes off on another day than the event: "čt 19. 11.".
    static let dayStyle = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.defaultDigits)

    /// The title as the app shows it ("Bez názvu" when empty), bounded.
    static func title(of event: EventInfo) -> String {
        TextBound.shown(EventWords.title(of: event), characters: shownCharacters)
    }

    /// "14:00–15:00 · Zasedačka 2"; "čt 19. 11. 14:00–15:00" from an alert the day before; "Celý den".
    static func body(of event: EventInfo, firing: Date, calendar: Calendar) -> String {
        let when = when(event, firing: firing, calendar: calendar)
        let place = TextBound.shown(event.location ?? "", characters: shownCharacters)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return place.isEmpty ? when : "\(when) · \(place)"
    }

    static func when(_ event: EventInfo, firing: Date, calendar: Calendar) -> String {
        let sameDay = calendar.isDate(event.start, inSameDayAs: firing)
        if event.isAllDay {
            return sameDay ? String(localized: "Celý den")
                : String(localized: "Celý den, \(event.start.formatted(dayStyle))")
        }
        let span = TimeText.span(event, calendar: calendar)
        return sameDay ? span : "\(event.start.formatted(dayStyle)) \(span)"
    }

    /// What the system shows instead of title and body when the user's preview setting hides them.
    static var hiddenPreviewPlaceholder: String { String(localized: "Upozornění na událost") }
}

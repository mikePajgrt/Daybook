import DaybookCore
import Foundation

/// The widgets' own words. Czech source; English in `Widgets/Localizable.xcstrings` (Task 18).
enum WidgetText {
    static var nothingPlanned: String { String(localized: "Nic v plánu") }
    static var openDaybook: String { String(localized: "Otevřete Daybook") }

    /// The widget's name, the only thing VoiceOver says while the system hides its content.
    /// The same words as the kinds' gallery names (Task 14), so one translation.
    static func name(of kind: WidgetKindID) -> String {
        switch kind {
        case .nextEvent: String(localized: "Příští událost")
        case .agenda: String(localized: "Agenda")
        }
    }
    /// Under the prompt where there is room.
    static var promptDetail: String { String(localized: "Widget pak ukáže nejbližší události.") }
    /// A title cut after whole words, longest first, each ending in "…" ("Návrh API pro…", "Návrh…"), for a
    /// line that holds a time and only part of the title: it never stops inside a word. Empty for one word.
    static func wordPrefixes(of title: String) -> [String] {
        let words = title.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count > 1 else { return [] }
        return (1..<words.count).reversed().map { words.prefix($0).joined(separator: " ") + "…" }
    }

    /// The circle with no next event.
    static let noTime = "–"

    /// The count row: "Ještě 3 události" (plural forms from the catalog).
    static func more(_ count: Int) -> String { String(localized: "Ještě \(count) událostí") }

    /// When the next event is: "14:00–15:00" later today, "Teď, do 11:00" in progress, "Zítra 8:00".
    static func when(_ pick: NextEvent.Pick, calendar: Calendar) -> String {
        let event = pick.event
        switch pick.reason {
        case .laterToday:
            return TimeText.endsOnStartDay(event, calendar: calendar) ? TimeText.range(event.start, event.end)
                : TimeText.span(event, calendar: calendar)
        case .inProgress:
            return String(localized: "Teď, do \(TimeText.time(event.end))")
        case .tomorrow:
            return String(localized: "Zítra \(TimeText.time(event.start))")
        }
    }

    /// The short form of `when`, where the full one is wider than the face: "13:00", "Teď", "Zítra 8:00".
    static func whenShort(_ pick: NextEvent.Pick) -> String {
        switch pick.reason {
        case .laterToday: TimeText.time(pick.event.start)
        case .inProgress: now
        case .tomorrow: String(localized: "Zítra \(TimeText.time(pick.event.start))")
        }
    }

    /// The shortest form, where even the short one does not fit: "13:00", "Teď", "Zítra".
    static func whenShortest(_ pick: NextEvent.Pick) -> String {
        pick.reason == .tomorrow ? tomorrow : whenShort(pick)
    }

    /// Above the circle's time: the next event is in progress, or tomorrow's.
    static var now: String { String(localized: "Teď") }
    static var tomorrow: String { String(localized: "Zítra") }

    /// The inline line above the clock: "14:00 Porada", "Teď: Porada", "Zítra 8:00 Porada".
    static func inline(_ pick: NextEvent.Pick) -> String {
        let title = EventWords.title(of: pick.event)
        switch pick.reason {
        case .laterToday: return "\(TimeText.time(pick.event.start)) \(title)"
        case .inProgress: return String(localized: "Teď: \(title)")
        case .tomorrow: return String(localized: "Zítra \(TimeText.time(pick.event.start)) \(title)")
        }
    }

    /// VoiceOver for the next event: the app's sentence, after "Probíhá" or "Zítra" when it is not later today.
    static func spoken(_ pick: NextEvent.Pick, data: WidgetData, calendar: Calendar) -> String {
        let sentence = EventWords.spoken(pick.event, calendar: calendar,
                                         calendarTitle: data.calendar(pick.event.calendarID)?.title,
                                         category: data.category(for: pick.event))
        switch pick.reason {
        case .laterToday: return sentence
        case .inProgress: return String(localized: "Probíhá, \(sentence)")
        case .tomorrow: return String(localized: "Zítra, \(sentence)")
        }
    }

    /// A day's name beside its number in a heading: "Dnes", "Zítra", then the weekday ("čtvrtek").
    static func dayName(_ day: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return String(localized: "Dnes") }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
           calendar.isDate(day, inSameDayAs: tomorrow) { return String(localized: "Zítra") }
        return day.formatted(.dateTime.weekday(.wide))
    }

    /// A day's heading for VoiceOver: "Dnes", "Zítra", then "čtvrtek 19. 11.".
    static func day(_ day: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return String(localized: "Dnes") }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
           calendar.isDate(day, inSameDayAs: tomorrow) { return String(localized: "Zítra") }
        return day.formatted(.dateTime.weekday(.wide).day().month(.defaultDigits))
    }
}

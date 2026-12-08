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
    /// How much of a title the one-line cut looks at: more than the widest line it serves can show. That line is
    /// the lock-screen rectangle (about 186 pt on the largest iPhone) after the time; at the smallest text size
    /// about 48 of the narrowest letters fit there, so 64 characters never hide a prefix that would have fitted.
    static let titlePrefixCharacters = 64
    /// At most this many candidates, longest first. 64 characters hold at most 32 words (a letter and a space
    /// each), so this bound only states what the window already guarantees; dropping the longest candidates
    /// instead would hide prefixes that fit, dropping the shortest would leave a narrow line with none.
    static let titlePrefixLimit = titlePrefixCharacters / 2

    /// A title cut after whole words, longest first, each ending in "…" ("Návrh API pro…", "Návrh…"), for a
    /// line that holds a time and only part of the title: it never stops inside a word. Empty for one word.
    /// A title is anyone's text (an invitation brings it): only its first `titlePrefixCharacters` are read, and
    /// at most `titlePrefixLimit` candidates are made, so the work and the views stay small however long it is.
    static func wordPrefixes(of title: String) -> [String] {
        let end = title.index(title.startIndex, offsetBy: titlePrefixCharacters, limitedBy: title.endIndex)
            ?? title.endIndex
        var words = title[..<end].split(separator: " ", omittingEmptySubsequences: true)
        // Cut inside a word: that word is not whole, so it is not offered.
        if end < title.endIndex, !words.isEmpty, title[end] != " ", title[title.index(before: end)] != " " {
            words.removeLast()
        }
        // Whether the title goes on past the words read (then even all of them end in "…").
        let more = end < title.endIndex && title[end...].contains { $0 != " " }
        let longest = min(more ? words.count : words.count - 1, titlePrefixLimit)
        guard longest > 0 else { return [] }
        return (1...longest).reversed().map { words.prefix($0).joined(separator: " ") + "…" }
    }

    /// The most of an event's own text (title, place) a face lays out. The widest line, a large widget's row,
    /// holds about 70 characters at the smallest text size and a title shows on two lines at most, so 200 are
    /// never seen whole; a longer text is cut there, with "…", before any view measures it.
    static let shownCharacters = 200

    /// `text` as a face lays it out: at most `shownCharacters`, then "…".
    static func shown(_ text: String) -> String {
        guard let end = text.index(text.startIndex, offsetBy: shownCharacters, limitedBy: text.endIndex),
              end < text.endIndex else { return text }
        return String(text[..<end]) + "…"
    }

    /// An event's title as a face lays it out ("Bez názvu" when it has none).
    static func title(of event: EventInfo) -> String { shown(EventWords.title(of: event)) }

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
        let title = Self.title(of: pick.event)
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

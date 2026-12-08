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
    /// The same window in Unicode scalars (`scalarsPerCharacter` each), so a few characters heavy with combining
    /// marks cannot carry megabytes past it.
    static let titlePrefixScalars = titlePrefixCharacters * scalarsPerCharacter
    /// At most this many candidates, longest first. 64 characters hold at most 32 words (a letter and a space
    /// each), so this bound only states what the window already guarantees; dropping the longest candidates
    /// instead would hide prefixes that fit, dropping the shortest would leave a narrow line with none.
    static let titlePrefixLimit = titlePrefixCharacters / 2

    /// The most of an event's own text (title, place) a face lays out. The widest line, a large widget's row,
    /// holds about 70 characters at the smallest text size and a title shows on two lines at most, so 200 are
    /// never seen whole; a longer text is cut there, with "…", before any view measures it.
    static let shownCharacters = 200
    /// The same bound in Unicode scalars.
    static let shownScalars = shownCharacters * scalarsPerCharacter
    /// Scalars allowed per character by the two bounds above. Czech letters take at most two (a base and a háček
    /// or čárka, written decomposed), emoji sequences up to about seven but are rare in titles; four per
    /// character leaves every ordinary text whole up to the character bound and stops a cluster of thousands.
    static let scalarsPerCharacter = 4

    /// The start of an event's text, at most `characters` characters and `characters * scalarsPerCharacter`
    /// Unicode scalars, cut first by scalars (never walking the whole text by characters) and then by
    /// characters. `next` is the first scalar after it (`nil` when the text ends there); `more` whether anything
    /// but spaces follows. Every bound on an event's text goes through here.
    static func head(of text: String, characters: Int) -> (head: String, next: Unicode.Scalar?, more: Bool) {
        let scalars = text.unicodeScalars
        let scalarEnd = scalars.index(scalars.startIndex, offsetBy: characters * scalarsPerCharacter,
                                      limitedBy: scalars.endIndex) ?? scalars.endIndex
        let rest = scalars[scalarEnd...]
        let bounded = String(String.UnicodeScalarView(scalars[..<scalarEnd]))
        if let end = bounded.index(bounded.startIndex, offsetBy: characters, limitedBy: bounded.endIndex),
           end < bounded.endIndex {
            let tail = bounded.unicodeScalars[end...]
            return (String(bounded[..<end]), tail.first, tail.contains { $0 != " " } || rest.contains { $0 != " " })
        }
        return (bounded, rest.first, rest.contains { $0 != " " })
    }

    /// A title cut after whole words, longest first, each ending in "…" ("Návrh API pro…", "Návrh…"), for a
    /// line that holds a time and only part of the title: it never stops inside a word. Empty for one word.
    /// A title is anyone's text (an invitation brings it): only its `head` of `titlePrefixCharacters` is read,
    /// and at most `titlePrefixLimit` candidates are made, so the work and the views stay small however long it is.
    static func wordPrefixes(of title: String) -> [String] {
        let (head, next, more) = Self.head(of: title, characters: titlePrefixCharacters)
        var words = head.split(separator: " ", omittingEmptySubsequences: true)
        // Cut inside a word (or inside a character): that word is not whole, so it is not offered.
        if let next, next != " ", head.unicodeScalars.last != " ", !words.isEmpty { words.removeLast() }
        // Whether the title goes on past the words read (then even all of them end in "…").
        let longest = min(more ? words.count : words.count - 1, titlePrefixLimit)
        guard longest > 0 else { return [] }
        return (1...longest).reversed().map { words.prefix($0).joined(separator: " ") + "…" }
    }

    /// One form of the lock rectangle's last line: a time, and beside it the title or part of it (`nil`: the time
    /// alone).
    struct LockLine: Hashable {
        let time: String
        let title: String?
    }

    /// The lock rectangle's one-line forms, fullest first; a face draws the first that fits. The time always
    /// leads: with the whole title, then with as many of its whole words as fit ("…", from `wordPrefixes`, so
    /// bounded like them), then alone, in `time` and then in `shortestTime` when that is shorter. The title is
    /// never shown without the time.
    static func lockLines(title: String, time: String, shortestTime: String) -> [LockLine] {
        var lines = [LockLine(time: time, title: title)]
        lines += wordPrefixes(of: title).map { LockLine(time: time, title: $0) }
        lines.append(LockLine(time: time, title: nil))
        if shortestTime != time { lines.append(LockLine(time: shortestTime, title: nil)) }
        return lines
    }

    /// `lockLines` for the next event: the short time ("13:00", "Teď", "Zítra 8:00"), then the shortest ("Zítra").
    static func lockLines(_ pick: NextEvent.Pick) -> [LockLine] {
        lockLines(title: title(of: pick.event), time: whenShort(pick), shortestTime: whenShortest(pick))
    }

    /// `text` as a face lays it out: its `head` of `shownCharacters`, then "…" when that is not all of it.
    static func shown(_ text: String) -> String {
        let (head, next, _) = Self.head(of: text, characters: shownCharacters)
        return next == nil ? text : head + "…"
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

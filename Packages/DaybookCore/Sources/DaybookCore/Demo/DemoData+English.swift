// Demo data exists in debug builds only: release builds carry no synthetic calendars.
#if DEBUG
import Foundation

/// The demo content in English, so English captures show English events. Only the words change:
/// the same events, dates, calendars, colours and category assignments as in Czech.
extension DemoData {
    public enum Language: Sendable {
        case czech, english

        /// English when the app runs in English (its first localisation), Czech otherwise.
        public init(localization: String?) {
            self = localization?.hasPrefix("en") == true ? .english : .czech
        }
    }

    /// Every Czech text of the demo content and its English counterpart.
    static let english: [String: String] = [
        // Calendars
        "Práce": "Work", "Osobní": "Personal", "Státní svátky": "Public holidays", "Rodina": "Family",
        "Tým produkt": "Product team",
        // Work
        "Standup platformy": "Platform standup", "1:1 s Tomášem": "1:1 with Tom",
        "Review roadmapy Q1": "Q1 roadmap review", "Pohovor: senior iOS": "Interview: senior iOS",
        "Sprint planning": "Sprint planning", "Demo pro klienta": "Client demo",
        "Architektura sync": "Sync architecture", "Retro": "Retro", "Rozpočet 2027": "2027 budget",
        "Workshop onboarding": "Onboarding workshop", "Call s dodavatelem": "Supplier call",
        "Design review": "Design review",
        // Personal
        "Běh Stromovka": "Run in the park", "Zubař": "Dentist", "Fyzio": "Physio", "Čtenářský klub": "Book club",
        "Servis kola": "Bike service", "Angličtina": "Spanish class", "Večeře s Petrou": "Dinner with Petra",
        "Squash": "Squash",
        // Family
        "Ema: plavání": "Emma: swimming", "Třídní schůzky": "Parents' evening",
        "Oběd u babičky": "Lunch at Grandma's", "Kuba: florbal": "Jake: football",
        "Očkování Ema": "Emma's vaccination", "Narozeniny táty": "Dad's birthday", "Kino s dětmi": "Cinema with the kids",
        // Product team
        "Release 4.2": "Release 4.2", "Odstávka DB": "Database maintenance", "Code freeze": "Code freeze",
        "Uzávěrka faktur": "Invoice deadline", "All-hands": "All-hands",
        // All-day and fixed events
        "Podpora: služba": "Support: on call", "WebExpo": "WebExpo", "Státní svátek": "Public holiday",
        "Lisabon": "Lisbon", "Hlídání Emy": "Babysitting Emma", "Návrh API": "API design",
        "Noční nasazení": "Night deployment", "Zrušeno: Call s dodavatelem": "Cancelled: Supplier call",
        "Týdenní plán": "Weekly plan",
        // Places, notes, people
        "Zasedačka Vltava": "Vltava meeting room", "Bazén Podolí": "Podolí swimming pool",
        "Projít návrh endpointů pro synchronizaci kategorií a rozhodnout o stránkování.":
            "Go through the endpoints for category sync and decide on pagination.",
        "Tomáš Novák": "Tom Novak", "Petra Svobodová": "Petra Svoboda", "Jan Dvořák": "Jan Dvorak",
        // Categories and their prefixes
        "Porady": "Meetings", "Soustředěná práce": "Focus time", "Děti": "Kids", "Cestování": "Travel",
        "Zdraví": "Health", "Kuba:": "Jake:", "Ema:": "Emma:"
    ]

    /// `text` in `language`; Czech text without a counterpart stays as it is.
    static func text(_ text: String, in language: Language) -> String {
        language == .english ? english[text] ?? text : text
    }

    /// The demo calendars with their titles in `language`.
    public static func calendars(in language: Language) -> [CalendarInfo] {
        calendars.map { calendar in
            var translated = calendar
            translated.title = text(calendar.title, in: language)
            return translated
        }
    }

    /// The demo categories with their names and prefixes in `language`.
    public static func categories(in language: Language) -> [Category] {
        categories.map { category in
            var translated = category
            translated.name = text(category.name, in: language)
            translated.prefixes = category.prefixes.map { text($0, in: language) }
            return translated
        }
    }

    /// `event` with its words in `language`.
    static func translated(_ event: EventInfo, into language: Language) -> EventInfo {
        guard language != .czech else { return event }
        var result = event
        result.title = text(event.title, in: language)
        result.location = event.location.map { text($0, in: language) }
        result.notes = event.notes.map { text($0, in: language) }
        result.attendees = event.attendees.map { person in
            var translated = person
            translated.name = person.name.map { text($0, in: language) }
            return translated
        }
        return result
    }
}
#endif

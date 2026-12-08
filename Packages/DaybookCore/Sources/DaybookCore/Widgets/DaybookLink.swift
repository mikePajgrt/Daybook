import Foundation

/// A link from a widget into Daybook (spec 5.5), on the app's URL scheme `daybook`:
/// `daybook://open`, `daybook://day/2026-11-17`, `daybook://event?id=<external id>&start=<whole seconds since 1970>`.
public enum DaybookLink: Equatable, Sendable {
    /// Opens the app (the prompt).
    case open
    /// A local calendar day.
    case day(year: Int, month: Int, day: Int)
    /// One occurrence of an event, by its stable key.
    case event(EventKey)

    public static let scheme = "daybook"

    /// The day `date` falls on in `calendar`.
    public static func day(of date: Date, calendar: Calendar) -> DaybookLink {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return .day(year: parts.year ?? 1, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .open:
            components.host = "open"
        case .day(let year, let month, let day):
            components.host = "day"
            components.path = String(format: "/%04d-%02d-%02d", year, month, day)
        case .event(let key):
            components.host = "event"
            let seconds = Int(key.occurrenceStart.timeIntervalSince1970.rounded(.down))
            components.queryItems = [URLQueryItem(name: "id", value: key.externalID),
                                     URLQueryItem(name: "start", value: String(seconds))]
        }
        // Every part above is valid in a URL (URLComponents encodes the id), so this never fails.
        return components.url!
    }

    /// `nil` for any other scheme, host or malformed part.
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        switch parts.host?.lowercased() {
        case "open":
            self = .open
        case "day":
            let fields = parts.path.dropFirst().split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
            guard fields.count == 3, let year = fields[0], let month = fields[1], let day = fields[2],
                  (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
            self = .day(year: year, month: month, day: day)
        case "event":
            let items = parts.queryItems ?? []
            guard let id = items.first(where: { $0.name == "id" })?.value, !id.isEmpty,
                  let start = items.first(where: { $0.name == "start" })?.value.flatMap({ Int($0) }) else { return nil }
            self = .event(EventKey(externalID: id, occurrenceStart: Date(timeIntervalSince1970: TimeInterval(start))))
        default:
            return nil
        }
    }
}

/// What the app opens for a link.
public enum LinkTarget: Equatable, Sendable {
    case event(EventInfo)
    case day(Date)
    case nothing

    /// An event opens only when it is still among `candidates` (same external id, occurrence within a second)
    /// and the app shows it right now (`isVisible`). Otherwise only its day opens: a widget drawn before a change
    /// never opens an event that is gone or hidden. A day that does not exist, and `.open`, open nothing.
    public static func resolve(_ link: DaybookLink, candidates: [EventInfo], calendar: Calendar,
                               isVisible: (EventInfo) -> Bool) -> LinkTarget {
        switch link {
        case .open:
            return .nothing
        case .day(let year, let month, let day):
            guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else { return .nothing }
            let found = calendar.dateComponents([.year, .month, .day], from: date)
            guard found.year == year, found.month == month, found.day == day else { return .nothing }
            return .day(calendar.startOfDay(for: date))
        case .event(let key):
            let match = candidates.first {
                $0.key.externalID == key.externalID
                    && abs($0.key.occurrenceStart.timeIntervalSince(key.occurrenceStart)) < 1
            }
            if let match, isVisible(match) { return .event(match) }
            return .day(calendar.startOfDay(for: match?.start ?? key.occurrenceStart))
        }
    }
}

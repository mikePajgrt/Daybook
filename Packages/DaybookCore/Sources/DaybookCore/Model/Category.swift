import Foundation

/// A category: Daybook's own label for events, stored outside the calendar database.
/// It carries a symbol and, optionally, a colour. A calendar's colour is drawn as its line and fill; a
/// category's colour as the titles of its events and as its symbol, and, when it overrides the calendar's
/// colour, hatched with the calendar's into its events' lines and fills (DESIGN.md, Category colours).
public struct Category: Identifiable, Hashable, Sendable, Codable {
    public let id: UUID
    public var name: String
    /// An SF Symbol name.
    public var symbol: String
    /// Position in the sidebar, ascending.
    public var order: Int
    /// Marked hidden: its events leave the calendar views until the bar's eye reveals them (`HiddenCategories`).
    /// Synced with the category; `false` for every category made before the flag existed.
    public var isHidden: Bool
    /// The colour its events' titles are written in, `nil` for none. Synced with the category; `nil` for
    /// every category made before colours existed.
    public var color: RGBA?
    /// Its colour also goes into its events' lines and fills, hatched with the calendar's (The Shared Line
    /// Rule). Has an effect only while `color` is set; kept when the colour is removed, so choosing one
    /// again restores it. Synced; `false` for every category made before the flag existed.
    public var overridesCalendarColor: Bool
    /// Title prefixes that give a new or renamed event this category when it has none (`CategoryPrefixes`),
    /// normalised. Synced; empty for every category made before prefixes existed.
    public var prefixes: [String]

    public init(id: UUID = UUID(), name: String, symbol: String, order: Int, isHidden: Bool = false,
                color: RGBA? = nil, overridesCalendarColor: Bool = false, prefixes: [String] = []) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.order = order
        self.isHidden = isHidden
        self.color = color
        self.overridesCalendarColor = overridesCalendarColor
        self.prefixes = CategoryPrefixes.normalized(prefixes)
    }

    private enum CodingKeys: String, CodingKey { case id, name, symbol, order, isHidden, color, overridesCalendarColor, prefixes }

    /// Encoded categories from before the flags decode as not hidden and not overriding, from before
    /// colours as without one, from before prefixes as without any.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        symbol = try container.decode(String.self, forKey: .symbol)
        order = try container.decode(Int.self, forKey: .order)
        isHidden = try container.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        color = try container.decodeIfPresent(RGBA.self, forKey: .color)
        overridesCalendarColor = try container.decodeIfPresent(Bool.self, forKey: .overridesCalendarColor) ?? false
        prefixes = CategoryPrefixes.normalized(try container.decodeIfPresent([String].self, forKey: .prefixes) ?? [])
    }

    /// The colour hatched with the calendar's into its events' lines and fills: its colour, when it
    /// overrides the calendar's colour.
    public var hatchColor: RGBA? { overridesCalendarColor ? color : nil }
}

/// What an assignment covers: the whole series (or a single event, wherever it moves), or one occurrence.
public enum CategoryScope: Hashable, Sendable, Codable {
    case series
    case occurrence
}

/// One category on one event. Without an occurrence start it covers the whole series.
public struct CategoryAssignment: Hashable, Sendable, Codable {
    public let categoryID: UUID
    public let externalID: String
    /// `nil` for the whole series; otherwise the start of the one occurrence.
    public let occurrenceStart: Date?

    public init(categoryID: UUID, externalID: String, occurrenceStart: Date?) {
        self.categoryID = categoryID
        self.externalID = externalID
        self.occurrenceStart = occurrenceStart
    }

    public var scope: CategoryScope { occurrenceStart == nil ? .series : .occurrence }
}

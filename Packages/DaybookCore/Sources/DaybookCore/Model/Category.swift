import Foundation

/// A category: Daybook's own label for events, stored outside the calendar database.
/// It carries a symbol and, optionally, a colour. A calendar's colour is drawn as its line and fill; a
/// category's colour only as the titles of its events and as its symbol (DESIGN.md, Category colours).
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

    public init(id: UUID = UUID(), name: String, symbol: String, order: Int, isHidden: Bool = false,
                color: RGBA? = nil) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.order = order
        self.isHidden = isHidden
        self.color = color
    }

    private enum CodingKeys: String, CodingKey { case id, name, symbol, order, isHidden, color }

    /// Encoded categories from before the flag decode as not hidden, from before colours as without one.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        symbol = try container.decode(String.self, forKey: .symbol)
        order = try container.decode(Int.self, forKey: .order)
        isHidden = try container.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        color = try container.decodeIfPresent(RGBA.self, forKey: .color)
    }

    /// The colour an event's title is written in: that of the first of `categories` that has one, in
    /// the order given (the order its symbols are drawn in, the sidebar's). `nil` when none has a colour.
    public static func titleColor(of categories: [Category]) -> RGBA? {
        categories.lazy.compactMap(\.color).first
    }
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

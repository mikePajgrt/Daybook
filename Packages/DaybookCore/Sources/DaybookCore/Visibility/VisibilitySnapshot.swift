import Foundation

/// What the app shares with its widgets and alert planner (spec 4.2): the rule's inputs, not a list of
/// events, so a widget reading EventKit itself stays current however long the app has not run; and what a
/// widget needs to draw like the app: the categories (colour, symbol, whether they override the calendar's
/// colour), the colour theme and the appearance (system, light, dark), so a widget can look like the app even
/// when the app forces one. Calendar colours come from EventKit.
public struct VisibilitySnapshot: Codable, Equatable, Sendable {
    /// The format this code writes and the only one it reads.
    public static let currentVersion = 1

    public let version: Int
    public let rule: VisibilityRule
    /// In sidebar order.
    public let categories: [Category]
    /// `ColorTheme.rawValue`; a name this build does not know reads as the default (`theme`).
    public let themeID: String
    /// `AppearanceChoice.rawValue`; a name this build does not know reads as the system's (`appearance`).
    public let appearanceID: String

    public init(rule: VisibilityRule, categories: [Category], theme: ColorTheme,
                appearance: AppearanceChoice = .system) {
        version = Self.currentVersion
        self.rule = rule
        self.categories = categories
        themeID = theme.rawValue
        appearanceID = appearance.rawValue
    }

    private enum CodingKeys: String, CodingKey {
        case version, rule, categories
        case themeID = "theme"
        case appearanceID = "appearance"
    }

    public var theme: ColorTheme { ColorTheme(rawValue: themeID) ?? .default }

    public var appearance: AppearanceChoice { AppearanceChoice(rawValue: appearanceID) ?? .system }

    /// The file's bytes: keys sorted, so the same snapshot always gives the same bytes.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// Reads a snapshot from a file's bytes (`nil`: there was no file). Never an empty rule: anything but a
    /// complete snapshot of this version is `.unknown`, and whoever reads it shows nothing hidden-sensitive.
    public static func reading(_ data: Data?) -> SnapshotReading {
        guard let data else { return .unknown(.missing) }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { return .unknown(.unreadable) }
        guard header.version == currentVersion else { return .unknown(.unsupportedVersion(header.version)) }
        guard let snapshot = try? decoder.decode(VisibilitySnapshot.self, from: data) else { return .unknown(.unreadable) }
        return .valid(snapshot)
    }

    private struct Header: Decodable { let version: Int }
}

/// The outcome of reading a snapshot: a complete one, or "unknown", in which case nothing may be shown as if
/// it were visible (spec 4.3).
public enum SnapshotReading: Equatable, Sendable {
    case valid(VisibilitySnapshot)
    case unknown(UnknownSnapshot)

    /// The snapshot, or `nil` when it is unknown.
    public var snapshot: VisibilitySnapshot? {
        if case .valid(let snapshot) = self { return snapshot }
        return nil
    }
}

/// Why a snapshot is unknown; for logs and for the widget's prompt, never for guessing a rule.
public enum UnknownSnapshot: Equatable, Sendable {
    /// No file: the app has not written one yet.
    case missing
    /// Not a complete snapshot: damaged, cut short, or missing a key.
    case unreadable
    /// Written by another version of the format.
    case unsupportedVersion(Int)
}

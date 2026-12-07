import Foundation

/// Automatic categorisation by title prefix: a category may list prefixes ("Kuba:", "Ema:"), and an event
/// saved from Daybook's editor whose title starts with one gets that category, if it has none yet.
public enum CategoryPrefixes {
    /// The fixed comparison form: case and diacritics folded, the same on every device whatever its locale.
    public static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    /// A typed or stored list as prefixes: split on ";", trimmed, empties dropped, and duplicates (case and
    /// diacritics folded) dropped keeping the first spelling.
    public static func normalized(_ text: String) -> [String] {
        normalized(text.split(separator: ";", omittingEmptySubsequences: false).map(String.init))
    }

    public static func normalized(_ prefixes: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in prefixes {
            let prefix = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !prefix.isEmpty, seen.insert(folded(prefix)).inserted else { continue }
            result.append(prefix)
        }
        return result
    }

    /// The stored form (SwiftData, CloudKit): the normalised prefixes joined by ";".
    public static func stored(_ prefixes: [String]) -> String {
        normalized(prefixes).joined(separator: ";")
    }

    /// Whether `title`, leading whitespace trimmed, starts with `prefix` (a literal string) under the folding.
    public static func matches(_ title: String, prefix: String) -> Bool {
        let folded = folded(prefix)
        guard !folded.isEmpty else { return false }
        let start = title.drop { $0.isWhitespace || $0.isNewline }
        return Self.folded(String(start)).hasPrefix(folded)
    }

    /// The category whose prefix `title` starts with: the longest matching prefix (folded) wins, on a tie
    /// the first category in sidebar order. Duplicates arriving through sync resolve the same way.
    public static func category(for title: String, among categories: [Category]) -> Category? {
        var best: (category: Category, length: Int)?
        for category in categories.sorted(by: { $0.order < $1.order }) {
            for prefix in category.prefixes where matches(title, prefix: prefix) {
                let length = folded(prefix).count
                if length > (best?.length ?? 0) { best = (category, length) }
            }
        }
        return best?.category
    }

    /// The category a save from the event editor fills in, or `nil` to leave the choice alone. It runs for a
    /// new event, or when the title changed; only when the event has no category; never after the person
    /// cleared the category in this editor; never replacing a category.
    public static func autoCategory(title: String, previousTitle: String?, isNew: Bool, current: UUID?,
                                    clearedByUser: Bool, among categories: [Category]) -> UUID? {
        guard isNew || previousTitle != title, current == nil, !clearedByUser else { return nil }
        return category(for: title, among: categories)?.id
    }

    /// A prefix of the edited category another category already has (exact folded equality).
    public struct Conflict: Hashable, Sendable {
        public let prefix: String
        public let category: Category
    }

    /// The conflicts of `prefixes` for the category `editing` (`nil` for a new one) with every other
    /// category: one per conflicting prefix, naming the first other category in sidebar order.
    public static func conflicts(_ prefixes: [String], editing: UUID?, among categories: [Category]) -> [Conflict] {
        let others = categories.filter { $0.id != editing }.sorted { $0.order < $1.order }
        return normalized(prefixes).compactMap { prefix in
            let key = folded(prefix)
            return others.first { $0.prefixes.contains { folded($0) == key } }
                .map { Conflict(prefix: prefix, category: $0) }
        }
    }
}

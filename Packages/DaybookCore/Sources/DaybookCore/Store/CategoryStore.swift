import Foundation

/// Where categories are kept, in words the sidebar can say.
public enum CategorySyncState: Hashable, Sendable {
    /// This build has no iCloud container: categories stay on this device.
    case localOnly
    /// Categories sync through the user's private iCloud database.
    case syncing
    /// Sync is configured but iCloud is signed out, restricted or the synced store failed to open:
    /// categories are kept on this device for now.
    case iCloudUnavailable
    /// Not even local storage opened: changes last until the app quits.
    case notSaved
}

/// Why a category write was refused.
public enum CategoryStoreError: Error, Equatable, Sendable {
    case categoryNotFound
    case invalidName([CategoryNameProblem])
    case invalidSymbol
    case system(String)
}

/// Daybook's own categories and their assignments to events.
/// Implementations are used from the main actor only.
public protocol CategoryStore: AnyObject {
    var syncState: CategorySyncState { get }
    /// Whether the last `categories()` and `assignments()` can be trusted to be everything the user has:
    /// `.unreliable` for an emergency store (memory, or the device-only file standing in for a synced store that
    /// failed), after a read that failed, and for a synced store with an iCloud account until its first import
    /// from iCloud finished on this device; `.undecided` while a synced store without that import waits for the
    /// account status (`CategoryReadTrust`). Only what reads reliably may leave the app (the visibility
    /// snapshot); the app itself shows whatever it read.
    var readVerdict: CategoryReadVerdict { get }

    /// All categories, by order then name.
    func categories() -> [Category]

    /// Every assignment, including those of events that no longer exist.
    func assignments() -> CategoryAssignments

    @discardableResult func createCategory(name: String, symbol: String) throws -> Category
    func renameCategory(_ id: UUID, to name: String) throws
    func setSymbol(_ symbol: String, ofCategory id: UUID) throws
    /// Marks the category hidden or not (`Category.isHidden`).
    func setHidden(_ isHidden: Bool, ofCategory id: UUID) throws
    /// Gives the category a colour for its events' titles, or none (`nil`).
    func setColor(_ color: RGBA?, ofCategory id: UUID) throws
    /// Whether the category's colour is hatched into its events' lines and fills (`Category.overridesCalendarColor`).
    func setOverridesCalendarColor(_ overrides: Bool, ofCategory id: UUID) throws
    /// The category's title prefixes, stored normalised (`CategoryPrefixes.normalized`).
    func setPrefixes(_ prefixes: [String], ofCategory id: UUID) throws
    /// Puts the listed categories first, in that order; the rest keep their order after them.
    func reorderCategories(_ ids: [UUID]) throws
    /// Deletes a category and every assignment of it.
    func deleteCategory(_ id: UUID) throws

    func assign(_ categoryID: UUID, to key: EventKey, scope: CategoryScope) throws
    func unassign(_ categoryID: UUID, from key: EventKey, scope: CategoryScope) throws

    /// Emits after every change, the app's own and (for a synced store) those from other devices.
    var changes: AsyncStream<Void> { get }
}

extension CategoryStore {
    /// `readVerdict` is `.reliable`.
    public var readsReliably: Bool { readVerdict == .reliable }

    /// Gives the series that "this and future events" split off from `oldID` the categories it had.
    public func carryOver(from oldID: String, to newID: String, splitAt start: Date) throws {
        for item in assignments().carriedOver(from: oldID, to: newID, splitAt: start) {
            try assign(item.categoryID, to: EventKey(externalID: newID, occurrenceStart: item.occurrenceStart ?? start),
                       scope: item.scope)
        }
    }

    /// The one category of an event (see `CategoryAssignments.categoryID(for:order:)`).
    public func category(for key: EventKey) -> Category? {
        let all = categories()
        guard let id = assignments().categoryID(for: key, order: all.map(\.id)) else { return nil }
        return all.first { $0.id == id }
    }
}

/// Validation and ordering every store shares.
public enum CategoryRules {
    public static func sorted(_ categories: [Category]) -> [Category] {
        categories.sorted { ($0.order, $0.name, $0.id.uuidString) < ($1.order, $1.name, $1.id.uuidString) }
    }

    public static func checkName(_ name: String, among existing: [Category], excluding: UUID? = nil) throws {
        let problems = CategoryName.problems(name, among: existing, excluding: excluding)
        guard problems.isEmpty else { throw CategoryStoreError.invalidName(problems) }
    }

    public static func checkSymbol(_ symbol: String) throws {
        guard !symbol.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CategoryStoreError.invalidSymbol
        }
    }

    /// New orders for `categories` with `ids` first.
    public static func reordered(_ categories: [Category], first ids: [UUID]) -> [UUID: Int] {
        let current = sorted(categories)
        let listed = ids.filter { id in current.contains { $0.id == id } }
        let rest = current.map(\.id).filter { !listed.contains($0) }
        var result: [UUID: Int] = [:]
        for (index, id) in (listed + rest).enumerated() { result[id] = index }
        return result
    }
}

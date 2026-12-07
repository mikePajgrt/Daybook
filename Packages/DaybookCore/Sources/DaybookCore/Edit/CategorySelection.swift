import Foundation

/// One assignment to add or remove.
public struct CategoryChange: Hashable, Sendable {
    public let categoryID: UUID
    public let assigned: Bool
    public let scope: CategoryScope

    public init(categoryID: UUID, assigned: Bool, scope: CategoryScope) {
        self.categoryID = categoryID
        self.assigned = assigned
        self.scope = scope
    }
}

/// The category of one event as an editor or the detail chooses it: the series' category and, for one
/// occurrence, its own category that overrides the series'. An event has at most one category.
public struct CategorySelection: Equatable, Sendable {
    public private(set) var series: UUID?
    /// Only when it differs from the series' category.
    public private(set) var occurrence: UUID?

    public init(series: UUID? = nil, occurrence: UUID? = nil) {
        self.series = series
        self.occurrence = occurrence == series ? nil : occurrence
    }

    /// What is stored for `key`, resolved as readers see it (`CategoryAssignments.categoryID(for:order:)`).
    public init(assignments: CategoryAssignments, key: EventKey, order: [UUID]) {
        self.init(series: order.first(where: assignments.seriesCategoryIDs(of: key.externalID).contains),
                  occurrence: order.first(where: assignments.occurrenceCategoryIDs(of: key).contains))
    }

    /// The event's category.
    public var category: UUID? { occurrence ?? series }

    /// The category chosen in `scope`: the series', or the one this occurrence shows.
    public func chosen(scope: CategoryScope) -> UUID? { scope == .series ? series : category }

    /// Chosen in "Jen tato událost" only because the series has it.
    public func isInherited(_ id: UUID, scope: CategoryScope) -> Bool {
        scope == .occurrence && occurrence == nil && series == id
    }

    /// Chooses `id` (`nil`: none). For the series it also clears this occurrence's own choice, so the
    /// event shows what was chosen; for one occurrence, choosing the series' category or none falls back
    /// to the series'.
    public mutating func choose(_ id: UUID?, scope: CategoryScope) {
        switch scope {
        case .series:
            series = id
            occurrence = nil
        case .occurrence:
            occurrence = id == series ? nil : id
        }
    }

    /// The radio row's tap: the chosen category again clears the choice, another one replaces it.
    public mutating func toggle(_ id: UUID, scope: CategoryScope) {
        if isInherited(id, scope: scope) { return }
        choose(chosen(scope: scope) == id ? nil : id, scope: scope)
    }
}

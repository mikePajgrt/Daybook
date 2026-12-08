import Foundation

/// The rule in `visibility.json` (format version 1, see `VisibilitySnapshot`). Every key is required; sets are
/// written sorted, so the same rule always gives the same bytes.
extension VisibilityRule: Codable {
    private enum CodingKeys: String, CodingKey {
        case switchedOffCalendarIDs, switchedOffCategoryIDs, showsUncategorized, markedHiddenCategoryIDs,
             categoryOrder, assignments, hidesCanceled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            calendars: VisibilityFilter(hiddenIDs: Set(try container.decode([String].self, forKey: .switchedOffCalendarIDs))),
            categoryFilter: CategoryFilter(hiddenIDs: Set(try container.decode([UUID].self, forKey: .switchedOffCategoryIDs)),
                                           showsUncategorized: try container.decode(Bool.self, forKey: .showsUncategorized)),
            markedHiddenCategoryIDs: Set(try container.decode([UUID].self, forKey: .markedHiddenCategoryIDs)),
            categoryOrder: try container.decode([UUID].self, forKey: .categoryOrder),
            assignments: CategoryAssignments(try container.decode([CategoryAssignment].self, forKey: .assignments)),
            hidesCanceled: try container.decode(Bool.self, forKey: .hidesCanceled))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(calendars.storedValue, forKey: .switchedOffCalendarIDs)
        try container.encode(categoryFilter.hiddenIDs.sorted { $0.uuidString < $1.uuidString }, forKey: .switchedOffCategoryIDs)
        try container.encode(categoryFilter.showsUncategorized, forKey: .showsUncategorized)
        try container.encode(markedHiddenCategoryIDs.sorted { $0.uuidString < $1.uuidString }, forKey: .markedHiddenCategoryIDs)
        try container.encode(categoryOrder, forKey: .categoryOrder)
        try container.encode(assignments.all, forKey: .assignments)
        try container.encode(hidesCanceled, forKey: .hidesCanceled)
    }
}

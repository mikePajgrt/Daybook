import Foundation

/// Categories marked hidden (`Category.isHidden`), and whether the bar's eye reveals their events for now.
/// An event is concealed when at least one of its categories is hidden and nothing reveals them.
/// Unlike `CategoryFilter`, which is the sidebar's per-device switches, the mark travels with the category;
/// the reveal is the app's state for this launch only. It applies to the calendar views, not to search.
public struct HiddenCategories: Equatable, Sendable {
    public let ids: Set<UUID>
    /// The bar's eye is open: hidden categories' events show like any other.
    public var isRevealed: Bool

    public init(ids: Set<UUID> = [], isRevealed: Bool = false) {
        self.ids = ids
        self.isRevealed = isRevealed
    }

    /// The hidden ones among `categories`.
    public init(_ categories: [Category], isRevealed: Bool = false) {
        self.init(ids: Set(categories.filter(\.isHidden).map(\.id)), isRevealed: isRevealed)
    }

    /// Whether any category is marked hidden, so the eye has something to reveal.
    public var isEmpty: Bool { ids.isEmpty }

    /// Whether hidden categories keep any event off screen right now.
    public var isConcealing: Bool { !isRevealed && !ids.isEmpty }

    /// Whether an event with `categoryIDs` is kept off the calendar views.
    public func conceals(categoryIDs: Set<UUID>) -> Bool {
        isConcealing && !categoryIDs.isDisjoint(with: ids)
    }

    /// `events` without the concealed ones.
    public func visibleEvents(_ events: [EventInfo], assignments: CategoryAssignments) -> [EventInfo] {
        guard isConcealing else { return events }
        return events.filter { !conceals(categoryIDs: assignments.categoryIDs(for: $0.key)) }
    }
}

extension VisibilityFilter {
    /// The calendar views' events: those whose calendar is on, whose categories pass `categories`, and which
    /// no hidden category conceals. Search uses the overload without `hidden`.
    public func visibleEvents(_ events: [EventInfo], categories: CategoryFilter, hidden: HiddenCategories,
                              assignments: CategoryAssignments, known: Set<UUID>) -> [EventInfo] {
        hidden.visibleEvents(visibleEvents(events, categories: categories, assignments: assignments, known: known),
                             assignments: assignments)
    }
}

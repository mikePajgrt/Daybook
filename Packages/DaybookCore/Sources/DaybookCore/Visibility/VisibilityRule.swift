import Foundation

/// Which events show: the one rule behind the calendar views, search (`searchCandidates`), and, through
/// the snapshot, the widgets and alerts. Its inputs are the switched-off calendars, the sidebar's category
/// filter with "Bez kategorie", the categories marked hidden, the called-off switch, and the assignments
/// with the category order that picks an event's one category.
///
/// The bar's eye is deliberately not an input. The categories marked hidden always conceal in the rule; only
/// the app's own calendar views reveal them, by passing `revealingHiddenCategories: true` to a call. No rule,
/// and so no snapshot written from one, can carry the reveal (spec 3.2).
public struct VisibilityRule: Equatable, Sendable {
    public let calendars: VisibilityFilter
    public let categoryFilter: CategoryFilter
    /// The categories marked hidden (`Category.isHidden`).
    public let markedHiddenCategoryIDs: Set<UUID>
    /// Every category id in sidebar order (`CategoryAssignments.categoryID(for:order:)`).
    public let categoryOrder: [UUID]
    public let assignments: CategoryAssignments
    /// "Nezobrazovat zrušené schůzky".
    public let hidesCanceled: Bool

    /// `categories` in sidebar order: the order and the marked ones come from them, so the two can never
    /// disagree with the categories the app shows.
    public init(calendars: VisibilityFilter, categoryFilter: CategoryFilter, categories: [Category],
                assignments: CategoryAssignments, hidesCanceled: Bool) {
        self.init(calendars: calendars, categoryFilter: categoryFilter,
                  markedHiddenCategoryIDs: Set(categories.filter(\.isHidden).map(\.id)),
                  categoryOrder: categories.map(\.id), assignments: assignments, hidesCanceled: hidesCanceled)
    }

    /// For decoding only.
    init(calendars: VisibilityFilter, categoryFilter: CategoryFilter, markedHiddenCategoryIDs: Set<UUID>,
         categoryOrder: [UUID], assignments: CategoryAssignments, hidesCanceled: Bool) {
        self.calendars = calendars
        self.categoryFilter = categoryFilter
        self.markedHiddenCategoryIDs = markedHiddenCategoryIDs
        self.categoryOrder = categoryOrder
        self.assignments = assignments
        self.hidesCanceled = hidesCanceled
    }

    /// The event's one category; `nil` for none, or for a category that no longer exists.
    public func categoryID(for event: EventInfo) -> UUID? {
        assignments.categoryID(for: event.key, order: categoryOrder)
    }

    /// Whether `event` shows outside the app: every input applies, the marked categories conceal.
    public func isVisible(_ event: EventInfo) -> Bool {
        isVisible(event, revealingHiddenCategories: false)
    }

    /// The app's calendar views: as `isVisible(_:)`, but the bar's eye may reveal the marked categories.
    public func isVisible(_ event: EventInfo, revealingHiddenCategories revealing: Bool) -> Bool {
        guard passesCanceled(event), calendars.isVisible(event.calendarID) else { return false }
        let concealing = !revealing && !markedHiddenCategoryIDs.isEmpty
        guard concealing || categoryFilter.isFiltering else { return true }
        let category = categoryID(for: event)
        if concealing, let category, markedHiddenCategoryIDs.contains(category) { return false }
        return passesSwitches(category: category)
    }

    /// `events` that show, in their order. Defined through `isVisible`.
    public func visibleEvents(_ events: [EventInfo]) -> [EventInfo] {
        events.filter { isVisible($0) }
    }

    /// The app's calendar views (see `isVisible(_:revealingHiddenCategories:)`).
    public func visibleEvents(_ events: [EventInfo], revealingHiddenCategories revealing: Bool) -> [EventInfo] {
        events.filter { isVisible($0, revealingHiddenCategories: revealing) }
    }

    // MARK: Search

    /// Search's deliberate deviation (spec 3.1), from the same parts: called-off meetings stay hidden when
    /// the user hides them, whatever "Hledat i ve vypnutých" says; the categories marked hidden do not apply;
    /// `includingSwitchedOff` ("Hledat i ve vypnutých") drops the calendar and category switches.
    public func searchCandidates(_ events: [EventInfo], includingSwitchedOff: Bool) -> [EventInfo] {
        events.filter { event in
            guard passesCanceled(event) else { return false }
            if includingSwitchedOff { return true }
            return calendars.isVisible(event.calendarID)
                && (!categoryFilter.isFiltering || passesSwitches(category: categoryID(for: event)))
        }
    }

    /// Whether the calendar or category switches hide anything, so "Hledat i ve vypnutých" matters.
    public var switchesHideSomething: Bool { !calendars.hiddenIDs.isEmpty || categoryFilter.isFiltering }

    // MARK: Parts

    /// Not a called-off meeting the user hides.
    func passesCanceled(_ event: EventInfo) -> Bool { !(hidesCanceled && event.isCanceled) }

    /// The sidebar's category switches pass an event whose one category is `category`.
    func passesSwitches(category: UUID?) -> Bool {
        !categoryFilter.isFiltering || categoryFilter.isVisible(categoryID: category)
    }
}

import DaybookCore
import Foundation
import Observation

/// Category state: the list, the assignments, the filter, where categories are kept, and the open
/// category editor. Owned by `AppModel`, which re-lays-out its views when `onChange` fires.
@MainActor
@Observable
final class CategoryModel {
    static let filterKey = "categoryFilter"

    let store: CategoryStore
    private let defaults: UserDefaults

    private(set) var categories: [Category] = []
    private(set) var assignments = CategoryAssignments()
    /// Switched-off categories and "Bez kategorie". Remembered per device.
    private(set) var filter: CategoryFilter
    private(set) var syncState: CategorySyncState
    /// The create or edit sheet on screen, if any.
    var editor: CategoryEditorModel?
    /// The category whose deletion is being confirmed.
    var pendingDelete: Category?

    /// Called after anything that changes which events show or what they carry.
    @ObservationIgnored var onChange: (() -> Void)?
    /// Called with a refused write that has no form to show it in.
    @ObservationIgnored var onNotice: ((Notice) -> Void)?

    init(store: CategoryStore, defaults: UserDefaults) {
        self.store = store
        self.defaults = defaults
        self.filter = CategoryFilter(storedValue: defaults.stringArray(forKey: Self.filterKey) ?? [])
        self.syncState = store.syncState
        reload()
    }

    /// Whether `categories` and `assignments` are everything the user has (`CategoryStore.readVerdict` at the
    /// last `reload()`); `.undecided` until the first one. Only reliable ones may leave the app in the snapshot.
    @ObservationIgnored private(set) var readVerdict = CategoryReadVerdict.undecided

    /// Reads the store. Only values that changed are assigned.
    func reload() {
        let newCategories = store.categories()
        if newCategories != categories { categories = newCategories }
        let newAssignments = store.assignments()
        if newAssignments != assignments { assignments = newAssignments }
        readVerdict = store.readVerdict
        if store.syncState != syncState { syncState = store.syncState }
    }

    var knownIDs: Set<UUID> { Set(categories.map(\.id)) }
    /// Every category id in sidebar order: resolves older data that stored several categories on one event.
    var order: [UUID] { categories.map(\.id) }

    /// Whether any category is marked hidden, so the bar offers its eye.
    var hasHidden: Bool { categories.contains(where: \.isHidden) }

    /// An event's one category (`CategoryAssignments.categoryID(for:order:)`): every view reads it here and
    /// never sees the stored list. Deleted or not-yet-synced categories count as none.
    func category(for key: EventKey) -> Category? {
        guard let id = assignments.categoryID(for: key, order: order) else { return nil }
        return categories.first { $0.id == id }
    }

    func selection(for key: EventKey) -> CategorySelection {
        CategorySelection(assignments: assignments, key: key, order: order)
    }

    /// How many events lose `category` when it is deleted (a series counts once).
    func eventCount(of category: Category) -> Int { assignments.count(of: category.id) }

    // MARK: Filter

    func toggle(_ category: Category) { updateFilter { $0.toggle(category.id) } }
    func toggleUncategorized() { updateFilter { $0.toggleUncategorized() } }
    func showOnly(_ category: Category) { updateFilter { $0.showOnly(category.id, among: knownIDs) } }
    func showOnlyUncategorized() { updateFilter { $0.showOnlyUncategorized(among: knownIDs) } }
    func showAll() { updateFilter { $0.showAll() } }

    private func updateFilter(_ change: (inout CategoryFilter) -> Void) {
        change(&filter)
        defaults.set(filter.storedValue, forKey: Self.filterKey)
        onChange?()
    }

    // MARK: Managing

    func beginNew() {
        editor = CategoryEditorModel(mode: .new, others: categories)
    }

    func beginEditing(_ category: Category, focus: CategoryEditorModel.Focus = .name) {
        editor = CategoryEditorModel(mode: .edit(category), others: categories, focus: focus)
    }

    /// Creates or changes the category. On failure the text goes into the sheet, which stays open.
    @discardableResult
    func save(_ editor: CategoryEditorModel) -> Bool {
        do {
            switch editor.mode {
            case .new:
                let made = try store.createCategory(name: editor.name, symbol: editor.symbol)
                if editor.isHidden { try store.setHidden(true, ofCategory: made.id) }
                if let color = editor.color { try store.setColor(color, ofCategory: made.id) }
                if editor.overridesCalendarColor { try store.setOverridesCalendarColor(true, ofCategory: made.id) }
                if !editor.prefixes.isEmpty { try store.setPrefixes(editor.prefixes, ofCategory: made.id) }
            case .edit(let category):
                if CategoryName.normalized(editor.name) != category.name {
                    try store.renameCategory(category.id, to: editor.name)
                }
                if editor.symbol != category.symbol { try store.setSymbol(editor.symbol, ofCategory: category.id) }
                if editor.isHidden != category.isHidden { try store.setHidden(editor.isHidden, ofCategory: category.id) }
                if editor.color != category.color { try store.setColor(editor.color, ofCategory: category.id) }
                if editor.overridesCalendarColor != category.overridesCalendarColor {
                    try store.setOverridesCalendarColor(editor.overridesCalendarColor, ofCategory: category.id)
                }
                if editor.prefixes != category.prefixes { try store.setPrefixes(editor.prefixes, ofCategory: category.id) }
            }
            changed()
            return true
        } catch {
            editor.errorMessage = CategoryText.message(for: error)
            return false
        }
    }

    /// Marks a category hidden or not, from its menu; its events leave or return with the filter's motion.
    func setHidden(_ category: Category, _ isHidden: Bool) {
        perform { try store.setHidden(isHidden, ofCategory: category.id) }
    }

    func delete(_ category: Category) {
        perform { try store.deleteCategory(category.id) }
    }

    /// Drag to reorder in the sidebar.
    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        var ids = categories.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        perform { try store.reorderCategories(ids) }
    }

    // MARK: Assigning

    /// Gives an event `category` (`nil`: none) in `scope`, from a menu.
    func choose(_ category: Category?, for key: EventKey, scope: CategoryScope) {
        var selection = selection(for: key)
        selection.choose(category?.id, scope: scope)
        if let problem = apply(selection, to: key) {
            onNotice?(Notice(title: String(localized: "Kategorii se nepodařilo změnit"), message: problem))
        }
    }

    /// Writes an event's category: its stored assignments become exactly `selection`, replacing any
    /// others older data held. Returns the error text, or `nil` when it worked.
    func apply(_ selection: CategorySelection, to key: EventKey) -> String? {
        do {
            for change in assignments.changes(to: selection, for: key) {
                if change.assigned {
                    try store.assign(change.categoryID, to: key, scope: change.scope)
                } else {
                    try store.unassign(change.categoryID, from: key, scope: change.scope)
                }
            }
            changed()
            return nil
        } catch {
            changed()
            return CategoryText.message(for: error)
        }
    }

    private func perform(_ write: () throws -> Void) {
        do {
            try write()
        } catch {
            onNotice?(Notice(title: String(localized: "Kategorii se nepodařilo změnit"), message: CategoryText.message(for: error)))
        }
        changed()
    }

    private func changed() {
        reload()
        onChange?()
    }
}

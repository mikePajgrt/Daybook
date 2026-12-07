import DaybookCore
import Foundation
import Observation

/// The form state of the new-category or edit-category sheet.
@MainActor
@Observable
final class CategoryEditorModel: Identifiable {
    enum Mode {
        case new
        case edit(Category)
    }

    /// What the sheet was opened for: "Přejmenovat…" puts the cursor in the name,
    /// "Změnit symbol…" leaves the name alone, "Změnit barvu…" scrolls to the colours.
    enum Focus { case name, symbol, color }

    let id = UUID()
    let mode: Mode
    let focus: Focus
    /// The other categories, for the unique-name rule.
    private let others: [Category]
    var name: String
    var symbol: String
    /// "Skrytá": its events leave the calendar views until the bar's eye reveals them.
    var isHidden: Bool
    /// The colour of its events' titles; `nil` for "Bez barvy".
    var color: RGBA?
    /// "Šrafovat čáru barvou kategorie". Kept while "Bez barvy" is chosen, so a colour chosen again restores it.
    var overridesCalendarColor: Bool
    /// "Automatické zařazení" as typed: prefixes separated by ";".
    var prefixesText: String
    var errorMessage: String?

    init(mode: Mode, others: [Category], focus: Focus = .name) {
        self.mode = mode
        self.others = others
        self.focus = focus
        switch mode {
        case .new:
            name = ""
            isHidden = false
            color = nil
            overridesCalendarColor = false
            prefixesText = ""
            symbol = CategorySymbols.offered.first { symbol in !others.contains { $0.symbol == symbol } }
                ?? CategorySymbols.fallback
        case .edit(let category):
            name = category.name
            symbol = category.symbol
            isHidden = category.isHidden
            color = category.color
            overridesCalendarColor = category.overridesCalendarColor
            prefixesText = category.prefixes.joined(separator: "; ")
        }
    }

    var isNew: Bool {
        if case .new = mode { return true }
        return false
    }

    private var editedID: UUID? {
        if case .edit(let category) = mode { return category.id }
        return nil
    }

    /// The typed prefixes as they will be stored.
    var prefixes: [String] { CategoryPrefixes.normalized(prefixesText) }

    /// Prefixes another category already has; saving waits until there are none.
    var prefixConflicts: [CategoryPrefixes.Conflict] {
        CategoryPrefixes.conflicts(prefixes, editing: editedID, among: others)
    }

    var problems: [CategoryNameProblem] { CategoryName.problems(name, among: others, excluding: editedID) }

    var hasChanges: Bool {
        switch mode {
        case .new: return true
        case .edit(let category): return CategoryName.normalized(name) != category.name || symbol != category.symbol
            || isHidden != category.isHidden || color != category.color
            || overridesCalendarColor != category.overridesCalendarColor || prefixes != category.prefixes
        }
    }

    var canSave: Bool { problems.isEmpty && prefixConflicts.isEmpty && hasChanges }

    /// Symbols offered: the curated set, plus the category's own when it came from elsewhere.
    var symbolChoices: [String] {
        CategorySymbols.offered.contains(symbol) ? CategorySymbols.offered : [symbol] + CategorySymbols.offered
    }
}

import DaybookCore
import SwiftUI

/// The event's category as a choice in its context menu: "Bez kategorie", then every category, the chosen
/// one checked. For an occurrence of a recurring event, one submenu for the whole series and one for this
/// occurrence only.
struct EventCategoryMenu: View {
    @Environment(CategoryModel.self) private var categories
    let event: EventInfo

    var body: some View {
        if categories.categories.isEmpty {
            Button("Kategorie: zatím žádné", systemImage: "tag") {}
                .disabled(true)
        } else if event.isRecurring {
            Menu("Kategorie celé série", systemImage: "tag") { choices(.series) }
            Menu("Kategorie jen této události", systemImage: "tag") { choices(.occurrence) }
        } else {
            Menu("Kategorie", systemImage: "tag") { choices(.series) }
        }
    }

    @ViewBuilder private func choices(_ scope: CategoryScope) -> some View {
        let selection = categories.selection(for: event.key)
        let chosen = selection.chosen(scope: scope)
        Picker(selection: Binding(get: { chosen },
                                  set: { id in categories.choose(categories.categories.first { $0.id == id },
                                                                 for: event.key, scope: scope) })) {
            // For one occurrence "none" falls back to the series' category, so it is offered only when there is none.
            if scope == .series || selection.series == nil {
                Label(CategoryText.uncategorized, systemImage: "tag.slash").tag(UUID?.none)
            }
            ForEach(categories.categories) { category in
                Label(category.name, systemImage: category.symbol).tag(UUID?.some(category.id))
            }
        } label: {
            EmptyView()
        }
        .pickerStyle(.inline)
    }
}

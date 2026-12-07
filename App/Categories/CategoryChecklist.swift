import DaybookCore
import SwiftUI

/// The category of one event as a single choice: "Bez kategorie" first, then every category, the
/// chosen one marked; with the "Celá série" / "Jen tato událost" choice for an occurrence of a recurring
/// event. In "Jen tato událost" the series' category is the default ("z celé série"); choosing another
/// overrides it for this occurrence. Shared by the editor's category page and the detail.
struct CategoryChecklist: View {
    let categories: [Category]
    let isRecurring: Bool
    @Binding var scope: CategoryScope
    @Binding var selection: CategorySelection

    /// One column for every symbol, so names share a left edge.
    @ScaledMetric(relativeTo: .body) private var symbolWidth: CGFloat = 26

    var body: some View {
        if isRecurring {
            Picker("Přiřadit", selection: $scope) {
                Text("Celá série").tag(CategoryScope.series)
                Text("Jen tato událost").tag(CategoryScope.occurrence)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("Přiřadit kategorii")
        }
        let chosen = selection.chosen(scope: scope)
        // For one occurrence, "none" would only fall back to the series' category: offered only when it has none.
        row(symbol: Image(systemName: "tag.slash"), name: Text(CategoryText.uncategorized), on: chosen == nil,
            caption: nil, disabled: scope == .occurrence && selection.series != nil) {
            selection.choose(nil, scope: scope)
        }
        ForEach(categories) { category in
            let inherited = selection.isInherited(category.id, scope: scope)
            row(symbol: Image(systemName: category.symbol)
                    .foregroundStyle(Theme.categorySymbol(category, fallback: Theme.ink)),
                name: category.isHidden
                    // Marked hidden: a closed eye after the name, read as "skrytá".
                    ? Text("\(Text(category.name)) \(Text(Image(systemName: "eye.slash")).foregroundStyle(Theme.secondaryInk))")
                    : Text(category.name),
                spokenName: category.isHidden ? Text("\(category.name), skrytá") : nil,
                on: chosen == category.id, caption: inherited ? Text("z celé série") : nil, disabled: false) {
                selection.toggle(category.id, scope: scope)
            }
        }
    }

    private func row<Symbol: View>(symbol: Symbol, name: Text, spokenName: Text? = nil, on: Bool, caption: Text?,
                                   disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                symbol
                    .frame(width: symbolWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    name
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(spokenName ?? name)
                    if let caption {
                        caption
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryInk)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .imageScale(.large)
                    .foregroundStyle(on ? Theme.ink : Theme.secondaryInk)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: Self.minimumRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(disabled ? Theme.secondaryInk : Theme.ink)
        .disabled(disabled)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Touch screens get 44 pt rows; the Mac keeps them compact.
    #if os(iOS)
    private static let minimumRowHeight: CGFloat = 44
    #else
    private static let minimumRowHeight: CGFloat = 32
    #endif

    /// What the choice means, under the list.
    static func explanation(isRecurring: Bool, scope: CategoryScope) -> String? {
        guard isRecurring else { return nil }
        return scope == .series
            ? String(localized: "Kategorie platí pro všechny výskyty této opakované události.")
            : String(localized: "Jiná kategorie platí jen pro tuto událost. Bez volby platí kategorie celé série.")
    }
}

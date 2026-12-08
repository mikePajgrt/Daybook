import DaybookCore
import SwiftUI

/// An event's category symbol, drawn after its title where there is room.
/// Decorative for VoiceOver: the event's own label names its category.
struct CategorySymbolsView: View {
    let category: Category
    /// Secondary ink; a widget drawn by the system in one ink (lock screen, tinted home screen, the Mac desktop
    /// behind windows) passes the system's own secondary style instead of the theme's.
    var ink: AnyShapeStyle = AnyShapeStyle(Theme.secondaryInk)

    var body: some View {
        // Filled where the symbol has a fill: outlines blur into blobs at event-row size.
        Image(systemName: category.symbol)
            .symbolVariant(.fill)
            .foregroundStyle(ink)
            .fixedSize()
            .accessibilityHidden(true)
    }

    /// The category's symbol and name as one line of text, for full-width rows.
    static func name(_ category: Category) -> Text {
        Text("\(Image(systemName: category.symbol)) \(category.name)")
    }
}

extension View {
    /// The title, followed by `category`'s symbol only when both fit whole on the line:
    /// the symbol never takes room from the title.
    func withCategorySymbol(_ category: Category?, spacing: CGFloat = 4,
                            ink: AnyShapeStyle = AnyShapeStyle(Theme.secondaryInk)) -> some View {
        modifier(CategorySymbolAfter(category: category, spacing: spacing, ink: ink))
    }
}

private struct CategorySymbolAfter: ViewModifier {
    let category: Category?
    let spacing: CGFloat
    let ink: AnyShapeStyle

    func body(content: Content) -> some View {
        if let category {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: spacing) {
                    content.fixedSize()
                    CategorySymbolsView(category: category, ink: ink)
                }
                content
            }
        } else {
            content
        }
    }
}

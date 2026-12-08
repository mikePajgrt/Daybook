import DaybookCore
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// The mark of the event a click selected (Mac): an ink ring round the event's own frame, the way the
/// navigator rings its shown day and a swatch its chosen colour. Ink, not a hue (The Line Is the Only
/// Colour Rule), and a shape, not a tint, so it reads on a passed event, on a hatched one and on every
/// fill, and does not depend on telling colours apart. 1.5 pt, 2 pt under Increased Contrast, like
/// today's outline; 4 pt corners, like a block. Where a span line runs on past the frame (`openLeading`,
/// `openTrailing`) the ring stays open on that side, so the line and the ring do not cross.
struct SelectionRing: View {
    var openLeading = false
    var openTrailing = false

    @Environment(\.colorSchemeContrast) private var contrast

    static let cornerRadius: CGFloat = 4

    var body: some View {
        let width: CGFloat = contrast == .increased ? 2 : 1.5
        // An open side: the ring is drawn wider than the frame on that side and cut back to it.
        let overhang = Self.cornerRadius + width
        RoundedRectangle(cornerRadius: Self.cornerRadius)
            .strokeBorder(Theme.ink, lineWidth: width)
            .padding(.leading, openLeading ? -overhang : 0)
            .padding(.trailing, openTrailing ? -overhang : 0)
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Rings the view while `selected` (see `SelectionRing`), `inset` points in from its sides, so the
    /// ring keeps clear of the rules between day cells.
    func selectionRing(_ selected: Bool, inset: CGFloat = 0, openLeading: Bool = false,
                       openTrailing: Bool = false) -> some View {
        overlay {
            if selected {
                SelectionRing(openLeading: openLeading, openTrailing: openTrailing)
                    .padding(.leading, openLeading ? 0 : inset)
                    .padding(.trailing, openTrailing ? 0 : inset)
            }
        }
    }

    /// Mac: every click on the view, counted by hand (`ClickCounter`), so the first acts at once and the
    /// second of a double click acts on top of it. `action` gets 1 or 2 and the click's local point.
    /// Elsewhere the view is left as it is: touch keeps its own taps.
    func pointerClicks(_ action: @escaping (_ count: Int, _ location: CGPoint) -> Void) -> some View {
        modifier(PointerClicks(action: action))
    }
}

private struct PointerClicks: ViewModifier {
    let action: (Int, CGPoint) -> Void

    #if os(macOS)
    @State private var counter = ClickCounter(interval: NSEvent.doubleClickInterval)

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onTapGesture(count: 1, coordinateSpace: .local) { location in
                let count = counter.click(at: ProcessInfo.processInfo.systemUptime,
                                          x: Double(location.x), y: Double(location.y))
                action(count, location)
            }
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}

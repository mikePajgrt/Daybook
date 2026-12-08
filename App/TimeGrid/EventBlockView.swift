import DaybookCore
import SwiftUI

/// One timed event in the grid: its calendar's line on the left with a station dot,
/// then the title (always), the time and the place when the block has room.
/// Text never breaks inside a word: the title wraps onto as many lines as the block holds when its
/// longest word fits the width, and otherwise holds one line with a tail ellipsis. The time shows only
/// when it fits on one line, and the place only when its first word fits whole.
struct EventBlockView: View {
    let placement: TimedPlacement
    let color: RGBA
    let calendarTitle: String?
    /// The block's width.
    let width: CGFloat
    /// One width for the whole grid: condensed when its day columns are narrow.
    let condensed: Bool

    /// Widths of the title's longest word and of the place's first word, measured in the block's type.
    @State private var longestTitleWord: CGFloat = 0
    @Environment(CategoryModel.self) private var categoryModel
    @Environment(AppModel.self) private var model

    private var category: Category? { categoryModel.category(for: placement.event.key) }
    @State private var firstPlaceWord: CGFloat = 0

    /// Room for text: the block less the line, the dot's overhang and the text insets.
    private var textWidth: CGFloat { width - 13 }

    /// Wrapping only happens between words: when a word is wider than the block, one line and an ellipsis.
    private var titleWraps: Bool { longestTitleWord > 0 && longestTitleWord <= textWidth }

    private var location: String? {
        guard let location = placement.event.location, !location.isEmpty else { return nil }
        return location
    }

    private static func words(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    private var title: String { EventRowView.title(of: placement.event) }

    /// The same format as the hour axis beside the block.
    private var timeRange: String { TimeText.range(placement.event.start, placement.event.end) }

    var body: some View {
        let line = Theme.line(color)
        let passed = model.hasPassed(placement.event)
        let hatch = category?.hatchColor
        HStack(alignment: .top, spacing: 0) {
            // The line keeps its full strength when the event has passed; only the station goes hollow.
            StationMark(color: line, hatch: hatch.map(Theme.line), passed: passed, dotTop: 4)
                // The dot is wider than the line: inset the line so the clip keeps the dot whole.
                .padding(.leading, 2)
            ViewThatFits(in: .vertical) {
                details(time: true, place: true, passed: passed)
                details(time: true, place: false, passed: passed)
                details(time: false, place: false, passed: passed)
            }
            .padding(.leading, 5)
            .padding(.trailing, 3)
            .padding(.vertical, 2)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { probes }
        // Marked by a click (Mac): an ink ring along the block's edge, over the fill (ink holds on every
        // fill, passed and hatched ones too) and under the station, so the dot stays whole.
        .background { if model.selectedEvent == placement.event.key { SelectionRing() } }
        .background { fill(passed: passed, hatch: hatch) }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([EventText.spoken(placement.event, calendar: model.calendar, calendarTitle: calendarTitle,
                                              category: category), placement.event.location]
            .compactMap { $0 }.joined(separator: ", "))
    }

    /// The Own Hue Fill (passed: the passed fill), or both colours' fills in wide bands when hatched.
    @ViewBuilder private func fill(passed: Bool, hatch: RGBA?) -> some View {
        let fill: (RGBA) -> ThemeColor = passed ? Theme.passedBlockFill : Theme.blockFill
        if let hatch {
            HatchPaint(first: fill(color), second: fill(hatch), band: Hatch.fillBand)
        } else {
            Rectangle().fill(fill(color))
        }
    }

    @ViewBuilder private var symbols: some View {
        if let category {
            CategorySymbolsView(category: category)
                .foregroundStyle(Theme.blockSecondaryInk)
        }
    }

    /// Invisible measurements of the words that decide wrapping, in the same type as the text.
    private var probes: some View {
        let firstPlace = location.flatMap { Self.words($0).first } ?? ""
        return ZStack {
            // One word per line: the stack is as wide as the widest word.
            VStack(spacing: 0) {
                ForEach(Array(Self.words(title).enumerated()), id: \.offset) { _, word in Text(word) }
            }
                .font(.caption.weight(.semibold))
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { longestTitleWord = $0 }
            Text(firstPlace)
                .font(.caption2)
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { firstPlaceWord = $0 }
        }
        .fontWidth(condensed ? .condensed : .standard)
        .hidden()
        .accessibilityHidden(true)
    }

    @ViewBuilder private func details(time: Bool, place: Bool, passed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption.weight(.semibold))
                // As many whole-word lines as the block's height holds; the last one ends in an ellipsis.
                .lineLimit(titleWraps ? nil : 1)
                .truncationMode(.tail)
                // Held against this block's own fill when it takes its category's colour.
                .foregroundStyle(Theme.blockTitle(category?.color, calendarColor: color,
                                                  hatchColor: category?.hatchColor, passed: passed))
            if time {
                // The whole range on one line, else the start alone, else nothing. Category symbols
                // follow the time where both fit; they never displace it.
                let start = Text(TimeText.time(placement.event.start))
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) { Text(timeRange).fixedSize(); symbols }
                    Text(timeRange).fixedSize()
                    HStack(spacing: 4) { start.fixedSize(); symbols }
                    start.fixedSize()
                    Color.clear.frame(width: 0, height: 0)
                }
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(Theme.blockSecondaryInk)
            }
            // A place whose first word does not fit is dropped rather than shown as a stub.
            if place, let location, firstPlaceWord > 0, firstPlaceWord <= textWidth {
                Text(location)
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(Theme.blockSecondaryInk)
            }
        }
        .fontWidth(condensed ? .condensed : .standard)
    }
}

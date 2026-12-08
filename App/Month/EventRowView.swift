import DaybookCore
import SwiftUI

/// One timed event in a day cell: a piece of its calendar's line, a station dot, time and title.
struct EventRowView: View {
    let event: EventInfo
    let color: ThemeColor
    /// Narrow columns (iPhone, iPad beside the sidebar): no time, condensed type.
    let compact: Bool

    @Environment(CategoryModel.self) private var categoryModel
    @Environment(AppModel.self) private var model

    static func title(of event: EventInfo) -> String { EventWords.title(of: event) }

    private var font: Font {
        #if os(macOS)
        .subheadline
        #else
        compact ? .caption2 : .caption
        #endif
    }

    var body: some View {
        let category = categoryModel.category(for: event.key)
        let passed = model.hasPassed(event)
        return HStack(spacing: compact ? 4 : 6) {
            // Grey on an event means only that it has passed: a day of the neighbouring month dims its
            // number, never its events.
            StationMark(color: color, hatch: category?.hatchColor.map(Theme.line), passed: passed)
            if !compact {
                // As wide as the widest time in this font, right-aligned, so titles share one left edge.
                Text(verbatim: "00:00")
                    .hidden()
                    .overlay(alignment: .trailing) {
                        Text(TimeText.time(event.start))
                            .foregroundStyle(Theme.secondaryInk)
                            .fixedSize()
                    }
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            Text(Self.title(of: event))
                // In its category's colour, if any; a passed event steps its title back.
                .foregroundStyle(Theme.title(category?.color, passed: passed))
                .lineLimit(1)
                .withCategorySymbol(category, spacing: compact ? 2 : 4)
            Spacer(minLength: 0)
        }
        .font(font)
        .fontWidth(compact ? .condensed : .standard)
        .padding(.leading, compact ? 4 : 8)
        // Marked by a click (Mac): an ink ring round the row, clear of the cell's rules.
        .selectionRing(model.selectedEvent == event.key, inset: compact ? 1 : 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(EventText.spoken(event, calendar: model.calendar,
                                             calendarTitle: model.calendarInfo(event.calendarID)?.title,
                                             category: category))
    }
}

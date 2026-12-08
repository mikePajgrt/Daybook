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

    static func title(of event: EventInfo) -> String {
        event.title.isEmpty ? String(localized: "Bez názvu") : event.title
    }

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

/// A piece of a calendar's line with the station dot that marks one event on it.
struct StationMark: View {
    let color: ThemeColor
    /// The category colour hatched with `color` into the line and the ring (The Shared Line Rule).
    var hatch: ThemeColor? = nil
    /// The event is over: the station is hollow, showing whatever surface is behind it.
    var passed = false
    /// The dot's top inset (event blocks); `nil` centres it.
    var dotTop: CGFloat? = nil

    var body: some View {
        let alignment: Alignment = dotTop == nil ? .center : .top
        if let hatch {
            // Line and ring are cut from bands laid over the same frame, the line's, so they register.
            HatchPaint(first: color, second: hatch)
                .mask { Rectangle() }
                .frame(width: 3)
                .stationHollow(passed, top: dotTop)
                .overlay(alignment: alignment) {
                    if !passed {
                        Circle().fill(Theme.station)
                            .frame(width: StationDot.diameter, height: StationDot.diameter)
                            .padding(.top, dotTop ?? 0)
                    }
                }
                .overlay {
                    HatchPaint(first: color, second: hatch)
                        .mask(alignment: alignment) {
                            Circle().stroke(lineWidth: 1.5)
                                .frame(width: StationDot.diameter, height: StationDot.diameter)
                                .padding(.top, dotTop ?? 0)
                        }
                }
        } else {
            Rectangle()
                .fill(color)
                .frame(width: 3)
                .stationHollow(passed, top: dotTop)
                .overlay(alignment: alignment) { StationDot(color: color, passed: passed).padding(.top, dotTop ?? 0) }
        }
    }
}

/// The 7 pt station: station white inside a 1.5 pt ring of the line, or, once the event has passed,
/// the ring alone.
struct StationDot: View {
    static let diameter: CGFloat = 7
    let color: ThemeColor
    var passed = false

    var body: some View {
        Circle()
            .fill(passed ? AnyShapeStyle(Color.clear) : AnyShapeStyle(Theme.station))
            .frame(width: Self.diameter, height: Self.diameter)
            .overlay { Circle().stroke(color, lineWidth: 1.5) }
    }
}

extension View {
    /// Cuts the station's disc out of the line under it when `passed`, so a hollow station shows the
    /// surface behind the mark (ground, weekend veil, block fill) rather than a colour of its own.
    /// `top`: the dot's top inset; `nil` centres it.
    func stationHollow(_ passed: Bool, top: CGFloat? = nil) -> some View {
        mask {
            ZStack(alignment: top == nil ? .center : .top) {
                Rectangle()
                if passed {
                    Circle()
                        .frame(width: StationDot.diameter, height: StationDot.diameter)
                        .padding(.top, top ?? 0)
                        .blendMode(.destinationOut)
                }
            }
            .compositingGroup()
        }
    }
}

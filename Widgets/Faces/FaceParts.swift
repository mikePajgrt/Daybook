import DaybookCore
import SwiftUI
import WidgetKit

/// The face's theme: the snapshot's theme everywhere it resolves colours, and in full colour its forced
/// appearance (system, light, dark). The tinted, clear and lock-screen inks keep the system's appearance.
struct FaceTheme: ViewModifier {
    let data: WidgetData?
    let ink: WidgetInk
    @Environment(\.colorScheme) private var systemScheme

    func body(content: Content) -> some View {
        let forced = ink.usesColor ? data?.appearance.colorScheme : nil
        content
            .environment(\.colorTheme, data?.theme ?? .default)
            .environment(\.colorScheme, forced ?? systemScheme)
    }
}

/// The ground behind a face: the theme's ground in full colour, nothing otherwise (the system draws its own).
struct FaceGround: View {
    let data: WidgetData?
    let ink: WidgetInk

    var body: some View {
        if ink.usesColor {
            Theme.ground.modifier(FaceTheme(data: data, ink: ink))
        } else {
            Color.clear
        }
    }
}

/// Primary and secondary ink: the theme's in full colour, the system's hierarchy otherwise, so the lock screen
/// and the tinted home screen never get a dark theme ink on a dark wallpaper.
extension WidgetInk {
    var primary: AnyShapeStyle { usesColor ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(.primary) }
    var secondary: AnyShapeStyle { usesColor ? AnyShapeStyle(Theme.secondaryInk) : AnyShapeStyle(.secondary) }
}

/// The station mark of an event: its calendar's line (hatched with its category's colour when that overrides
/// the calendar's, The Shared Line Rule) in full colour; a plain line in the system ink, accentable, otherwise.
/// It grows with the text beside it: line, dot and ring are the app's 3, 7 and 1.5 pt at the default size and
/// scale as the caption does (up to twice), so at accessibility sizes the station does not shrink to a speck beside the words.
/// Its frame is the dot's width, so nothing overhangs the widget's margin and a heading above lines up with it.
struct FaceStationMark: View {
    let event: EventInfo
    let data: WidgetData
    let passed: Bool
    let ink: WidgetInk
    /// The mark's height at the default text size (a row); `nil` takes the height it is given (a block).
    var height: CGFloat? = FaceStationMark.rowHeight
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    static let rowHeight: CGFloat = 14

    /// Twice the default at most: beyond that the dot outweighs the words it marks.
    private var scale: CGFloat { min(unit, 2) }

    var body: some View {
        GeometryReader { box in
            mark
                .frame(width: StationDot.diameter, height: box.size.height / scale)
                .scaleEffect(scale)
                .frame(width: box.size.width, height: box.size.height)
        }
        .frame(width: Self.width(unit))
        .frame(height: height.map { $0 * scale })
        .accessibilityHidden(true)
    }

    /// The mark's width for a caption-relative `unit`, for faces that set text beside a stretched mark.
    static func width(_ unit: CGFloat) -> CGFloat { StationDot.diameter * min(unit, 2) }

    @ViewBuilder private var mark: some View {
        if ink.usesColor {
            let line = data.calendar(event.calendarID)?.color ?? Theme.fallbackLine
            StationMark(color: Theme.line(line), hatch: data.category(for: event)?.hatchColor.map(Theme.line),
                        passed: passed)
        } else {
            Rectangle()
                .frame(width: 3)
                .stationHollow(passed)
                .overlay {
                    Circle().stroke(lineWidth: 1.5)
                        .background { if !passed { Circle() } }
                        .frame(width: StationDot.diameter, height: StationDot.diameter)
                }
                .foregroundStyle(.primary)
                .widgetAccentable()
        }
    }
}

/// One event: station mark, start time (or "Celý den") right-aligned in a slot as wide as `timeSlot`, title in
/// its category's colour (full colour only), the category symbol when it fits. VoiceOver reads it as the app does.
struct FaceRow: View {
    let event: EventInfo
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk
    var font: Font = .caption
    /// The widest time among the rows drawn with this one, so their titles share one left edge
    /// (The Tabular Figures Rule): `FaceRow.slot(for:)`.
    var timeSlot: String = FaceRow.timedSlot

    static let timedSlot = "00:00"

    /// "Celý den" when an all-day row is among `events`, "00:00" otherwise.
    static func slot(for events: [EventInfo]) -> String {
        events.contains(where: \.isAllDay) ? WidgetText.allDay : timedSlot
    }

    var body: some View {
        let category = data.category(for: event)
        let passed = event.hasPassed(at: now, calendar: calendar)
        HStack(alignment: .center, spacing: 6) {
            FaceStationMark(event: event, data: data, passed: passed, ink: ink)
            Text(timeSlot)
                .hidden()
                .overlay(alignment: .trailing) {
                    Text(event.isAllDay ? WidgetText.allDay : TimeText.time(event.start))
                        .fixedSize()
                        .foregroundStyle(ink.secondary)
                }
                .monospacedDigit()
                .fixedSize()
            Text(EventWords.title(of: event))
                .lineLimit(1)
                .foregroundStyle(ink.usesColor ? AnyShapeStyle(Theme.title(category?.color, passed: passed))
                                 : (passed ? ink.secondary : ink.primary))
                .withCategorySymbol(category, spacing: 3)
            Spacer(minLength: 0)
        }
        .font(font)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(EventWords.spoken(event, calendar: calendar,
                                              calendarTitle: data.calendar(event.calendarID)?.title, category: category))
    }
}

/// "Ještě 3 události": the last row when events did not fit (the widgets' exception to The Nothing Hidden Rule).
struct FaceMoreRow: View {
    let count: Int
    let ink: WidgetInk

    var body: some View {
        Text(WidgetText.more(count))
            .font(.caption)
            .foregroundStyle(ink.secondary)
            .lineLimit(1)
    }
}

extension EnvironmentValues {
    /// Mac render tests only: `ImageRenderer` cannot draw a `Link` (a platform control; it draws a placeholder),
    /// so the faces draw the link's label alone there.
    @Entry var faceLinksAsLabels = false
}

/// A row's or heading's own tap target in the medium and large faces: a `Link`, or its label alone in renders.
struct FaceLink<Label: View>: View {
    let destination: URL
    @ViewBuilder let label: () -> Label
    @Environment(\.faceLinksAsLabels) private var asLabels
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        if asLabels {
            label()
        } else {
            Link(destination: WidgetFace.rowLink(destination, redacted: redaction.contains(.privacy)), label: label)
        }
    }
}

/// A day's heading in the agendas.
struct FaceDayHeading: View {
    let day: Date
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk

    var body: some View {
        Text(WidgetText.day(day, now: now, calendar: calendar))
            .font(.caption.weight(.semibold))
            .foregroundStyle(ink.primary)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The most rows, from `maximum` down to none, whose layout fits: the face's size and the text size decide,
/// never a fixed count. `content(n)` draws `n` rows, and the count row when some are left.
struct FittingRows<Content: View>: View {
    let maximum: Int
    @ViewBuilder let content: (Int) -> Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            // A large widget holds about a dozen rows; more candidates would only cost layout passes.
            ForEach(Array((0...min(maximum, 14)).reversed()), id: \.self) { n in
                content(n)
            }
        }
    }
}

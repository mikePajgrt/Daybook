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
struct FaceStationMark: View {
    let event: EventInfo
    let data: WidgetData
    let passed: Bool
    let ink: WidgetInk

    var body: some View {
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
                .accessibilityHidden(true)
        }
    }
}

/// One event: station mark, start time (or "Celý den"), title in its category's colour (full colour only),
/// the category symbol when it fits. VoiceOver reads it as the app does.
struct FaceRow: View {
    let event: EventInfo
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk

    var body: some View {
        let category = data.category(for: event)
        let passed = event.hasPassed(at: now, calendar: calendar)
        HStack(alignment: .center, spacing: 6) {
            FaceStationMark(event: event, data: data, passed: passed, ink: ink)
                .frame(height: 14)
            Text(event.isAllDay ? WidgetText.allDay : TimeText.time(event.start))
                .monospacedDigit()
                .foregroundStyle(ink.secondary)
                .fixedSize()
            Text(EventWords.title(of: event))
                .lineLimit(1)
                .foregroundStyle(ink.usesColor ? AnyShapeStyle(Theme.title(category?.color, passed: passed))
                                 : (passed ? ink.secondary : ink.primary))
                .withCategorySymbol(category, spacing: 3)
            Spacer(minLength: 0)
        }
        .font(.caption)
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

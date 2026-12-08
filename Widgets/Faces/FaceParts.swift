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

/// One event. A timed one: station mark, start time right-aligned in a slot as wide as "00:00", title in its
/// category's colour (full colour only), the category symbol when it fits. An all-day one, as the app draws it
/// (Span Line): its line runs as a stub across the mark and time columns and the semibold title follows, so every
/// title shares one left edge and no wider "Celý den" slot pushes the times away from their stations.
/// VoiceOver reads it as the app does.
struct FaceRow: View {
    let event: EventInfo
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk
    var font: Font = .caption
    /// The day the row is drawn under (the large agenda's later days); today otherwise. An all-day line's start
    /// is rounded only when the event starts that day.
    var day: Date?
    /// Where the title may stop: the row's last resort is one line with a tail ellipsis (The No Broken Words
    /// Rule); a face that would rather show fewer rows than cut a title sets this and checks the ideal width.
    var wholeTitle = false
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    static let timedSlot = "00:00"

    var body: some View {
        let category = data.category(for: event)
        let passed = event.hasPassed(at: now, calendar: calendar)
        HStack(alignment: .center, spacing: 6) {
            if event.isAllDay {
                // The mark's column and the time's, as one stub of the event's line.
                HStack(spacing: 6) {
                    Color.clear.frame(width: FaceStationMark.width(unit), height: 1)
                    Text(Self.timedSlot).monospacedDigit().hidden()
                }
                .fixedSize()
                .overlay {
                    FaceSpanStub(event: event, data: data, passed: passed, ink: ink,
                                 startsHere: event.start >= calendar.startOfDay(for: day ?? now))
                }
            } else {
                FaceStationMark(event: event, data: data, passed: passed, ink: ink)
                Text(Self.timedSlot)
                    .hidden()
                    .overlay(alignment: .trailing) {
                        Text(TimeText.time(event.start))
                            .fixedSize()
                            .foregroundStyle(ink.secondary)
                    }
                    .monospacedDigit()
                    .fixedSize()
            }
            Text(WidgetText.title(of: event))
                .fontWeight(event.isAllDay ? .semibold : nil)
                .lineLimit(1)
                .fixedSize(horizontal: wholeTitle, vertical: false)
                .foregroundStyle(ink.usesColor ? AnyShapeStyle(Theme.title(category?.color, passed: passed))
                                 : (passed ? ink.secondary : ink.primary))
                .withCategorySymbol(category, spacing: 3, ink: ink.secondary)
            Spacer(minLength: 0)
        }
        .font(font)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(EventWords.spoken(event, calendar: calendar,
                                              calendarTitle: data.calendar(event.calendarID)?.title, category: category))
    }
}

/// An all-day event's line in a row: 8 pt tall at the default text size (growing with it, as the station does),
/// square-cut, its start rounded (4 pt) only where the event starts that day. Full colour: the calendar's
/// adjusted line, hatched with its category's colour when that overrides the calendar's (The Shared Line Rule).
/// The other inks: the system's primary ink, accentable.
struct FaceSpanStub: View {
    let event: EventInfo
    let data: WidgetData
    let passed: Bool
    let ink: WidgetInk
    let startsHere: Bool
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    var body: some View {
        let scale = min(unit, 2)
        let lead: CGFloat = startsHere ? 4 * scale : 0
        let shape = UnevenRoundedRectangle(topLeadingRadius: lead, bottomLeadingRadius: lead,
                                           bottomTrailingRadius: 0, topTrailingRadius: 0)
        Group {
            if ink.usesColor {
                let line = data.calendar(event.calendarID)?.color ?? Theme.fallbackLine
                let hatchColor = data.category(for: event)?.hatchColor
                shape.linePaint(passed ? Theme.passedSpanLine(line) : Theme.line(line),
                                hatch: hatchColor.map { passed ? Theme.passedSpanLine($0) : Theme.line($0) })
            } else {
                shape.foregroundStyle(.primary).widgetAccentable()
            }
        }
        .frame(height: 8 * scale)
        .accessibilityHidden(true)
    }
}

/// "Ještě 3 události": the last row when events did not fit (the widgets' exception to The Nothing Hidden Rule).
/// It stands for no single event, so it has no station: it starts where the rows' text starts, leaving the
/// column of stations to events.
struct FaceMoreRow: View {
    let count: Int
    let ink: WidgetInk
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    var body: some View {
        // Wraps between its words rather than cutting one; the faces' fitting decides whether it has the room.
        Text(WidgetText.more(count))
            .font(.caption)
            .foregroundStyle(ink.secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, FaceStationMark.width(unit) + 6)
    }
}

extension EnvironmentValues {
    /// Mac render tests only: `ImageRenderer` cannot draw a `Link` (a platform control; it draws a placeholder),
    /// so the faces draw the link's label alone there.
    @Entry var faceLinksAsLabels = false
}

/// A row's or heading's own tap target in the medium and large faces: a `Link`, or its label alone in renders.
/// A `Link` paints its label in the accent colour, which reaches every hierarchical style inside it (`.primary`,
/// `.secondary`: the tinted, clear and Mac-background inks). The label is set back to the plain primary
/// colour, so a row is drawn in the face's ink whatever the host's accent: no hue of the interface's own
/// (The Line Is the Only Colour Rule). Explicit colours (the theme's in full colour) are unaffected.
struct FaceLink<Label: View>: View {
    let destination: URL
    @ViewBuilder let label: () -> Label
    @Environment(\.faceLinksAsLabels) private var asLabels
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        if asLabels {
            label()
        } else {
            Link(destination: WidgetFace.rowLink(destination, redacted: redaction.contains(.privacy))) {
                label().foregroundStyle(Color.primary)
            }
        }
    }
}

/// When the next event is, in the full form ("13:00–14:30", "Teď, do 14:30", "Zítra 8:00") or, where that is
/// wider than the room, the short one ("13:00", "Teď", "Zítra 8:00"), then the shortest ("Zítra"). Never cut.
struct FaceWhen: View {
    let pick: NextEvent.Pick
    let calendar: Calendar

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(WidgetText.when(pick, calendar: calendar))
            Text(WidgetText.whenShort(pick))
            Text(WidgetText.whenShortest(pick))
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// Today's interchange circle: the day's number reversed out of a filled ink circle (DESIGN.md, Interchange
/// Circle). The number is cut out of the circle, so it shows the widget's ground in every ink: the theme's in
/// full colour, the wallpaper's in the tinted, clear and Mac-background inks. `size` is the diameter at the
/// default text size; it grows with the text, as the number in it does, so the number never leaves the circle.
struct FaceInterchange: View {
    let day: Date
    let calendar: Calendar
    let ink: WidgetInk
    var size: CGFloat = 20
    var font: Font = .caption.weight(.bold)
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    static func diameter(_ size: CGFloat, unit: CGFloat) -> CGFloat { size * unit }

    /// The day's number alone ("17", not the Czech ordinal "17."), as the app's month writes it.
    static func number(_ day: Date, calendar: Calendar) -> String { String(calendar.component(.day, from: day)) }

    var body: some View {
        let diameter = Self.diameter(size, unit: unit)
        Circle()
            .fill(ink.primary)
            .overlay {
                Text(Self.number(day, calendar: calendar))
                    .font(font)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
            .frame(width: diameter, height: diameter)
            .accessibilityHidden(true)
    }
}

/// A day's heading in the large agenda: today's number in the interchange circle, another day's number bold in
/// a slot as wide, then "Dnes", "Zítra" or the weekday. VoiceOver hears the full date.
struct FaceDayHeading: View {
    let day: Date
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    var body: some View {
        let isToday = calendar.isDate(day, inSameDayAs: now)
        HStack(spacing: 6) {
            if isToday {
                FaceInterchange(day: day, calendar: calendar, ink: ink)
            } else {
                Text(FaceInterchange.number(day, calendar: calendar))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ink.primary)
                    .fixedSize()
                    .frame(width: FaceInterchange.diameter(20, unit: unit))
            }
            Text(WidgetText.dayName(day, now: now, calendar: calendar))
                .font(.caption.weight(.semibold))
                .foregroundStyle(ink.primary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidgetText.day(day, now: now, calendar: calendar))
        .accessibilityAddTraits(.isHeader)
    }
}

/// The most rows, from `maximum` down to none, whose layout fits: the face's size and the text size decide,
/// never a fixed count. `content(n)` draws `n` rows, and the count row when some are left.
struct FittingRows<Content: View>: View {
    let maximum: Int
    @ViewBuilder let content: (Int) -> Content

    /// More rows than any face holds at the smallest text size (a large widget there holds about twenty), so the
    /// largest candidate is never cut short by this bound; more would only cost layout passes.
    static var candidateLimit: Int { 24 }

    var body: some View {
        ViewThatFits(in: .vertical) {
            ForEach(Array((0...min(maximum, Self.candidateLimit)).reversed()), id: \.self) { n in
                content(n)
            }
        }
    }
}

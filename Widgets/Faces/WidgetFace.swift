import DaybookCore
import SwiftUI

/// One widget at one instant: the prompt, or the face for its kind and shape, in the snapshot's theme.
/// The extension (Task 14), the app's debug gallery and the Mac render tests all draw through it.
struct WidgetFace: View {
    let source: WidgetSource
    let date: Date
    let calendar: Calendar
    let shape: WidgetShape
    let ink: WidgetInk
    let kind: WidgetKindID
    /// `.privacy` when the system hides the widget's content (a locked device with widget access on the lock
    /// screen turned off, or the Always-On display set to hide it).
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        Group {
            switch source {
            case .prompt:
                PromptFace(shape: shape, ink: ink)
            case .ready(let data):
                // While the system hides the content, the face drawn from the data is not drawn at all: greyed
                // text would still show its stations, tints, rows and count. The neutral face (the widget's
                // name) is the same for every day and is not privacy sensitive, so redaction leaves it as it is.
                // Every face goes through here, so a new one cannot skip this.
                if let spoken = Self.spokenLabel(kind: kind, redacted: redaction.contains(.privacy)) {
                    NeutralFace(shape: shape, ink: ink, kind: kind)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(spoken)
                } else {
                    // Everything drawn from events is privacy sensitive, "Nic v plánu" too (it tells the
                    // calendar's state): the system's signal that this branch must not show on a locked device.
                    ready(data)
                        .privacySensitive()
                }
            }
        }
        .modifier(FaceTheme(data: source.data, ink: ink))
        .modifier(TextSizeCap(largest: Self.largestTextSize(for: shape)))
    }

    /// The largest text size a shape is drawn at, `nil` for no cap. The lock-screen shapes have a fixed small
    /// size and nothing to give up but lines: beyond `.accessibility2` their text no longer fits and is cut
    /// (the line above the clock is set by the system in its own font, so the cap changes nothing there). The
    /// home-screen and Mac sizes are not capped: they give up rows instead. Every face, the prompt and the
    /// neutral face draw through here, in the widget and in the gallery alike.
    static func largestTextSize(for shape: WidgetShape) -> DynamicTypeSize? {
        shape.isLockScreen ? .accessibility2 : nil
    }

    /// What VoiceOver says for the whole widget while the system hides its content: the widget's name, never a
    /// title, place or time. `nil` when nothing is hidden (each part speaks for itself).
    static func spokenLabel(kind: WidgetKindID, redacted: Bool) -> String? {
        redacted ? WidgetText.name(of: kind) : nil
    }

    /// A row's or heading's own link: the app alone while the content is hidden, so a hidden widget's tap
    /// carries no event's identifier.
    static func rowLink(_ url: URL, redacted: Bool) -> URL {
        redacted ? DaybookLink.open.url : url
    }

    @ViewBuilder private func ready(_ data: WidgetData) -> some View {
        switch (kind, shape) {
        #if os(iOS)
        case (.nextEvent, .lockRectangular): LockNextFace(data: data, now: date, calendar: calendar)
        case (.agenda, .lockRectangular): LockAgendaFace(data: data, now: date, calendar: calendar)
        case (_, .lockInline): LockInlineFace(data: data, now: date, calendar: calendar)
        case (_, .lockCircular): LockCircleFace(data: data, now: date, calendar: calendar)
        #endif
        case (.agenda, .large): LargeAgendaFace(data: data, now: date, calendar: calendar, ink: ink)
        case (.agenda, _): MediumAgendaFace(data: data, now: date, calendar: calendar, ink: ink)
        case (.nextEvent, _): SmallNextFace(data: data, now: date, calendar: calendar, ink: ink)
        }
    }

    /// What a tap on the whole widget opens (spec 5.5): the prompt opens the app; "Příští událost" its event,
    /// or today when there is none; "Agenda" today (its rows carry their own links).
    /// While the content is hidden (`redacted`), only the app, so the link carries no event's identifier.
    static func link(kind: WidgetKindID, source: WidgetSource, date: Date, calendar: Calendar,
                     redacted: Bool = false) -> URL {
        guard let data = source.data, !redacted else { return DaybookLink.open.url }
        let today = DaybookLink.day(of: date, calendar: calendar)
        switch kind {
        case .nextEvent:
            return (data.next(at: date, calendar: calendar).map { DaybookLink.event($0.event.key) } ?? today).url
        case .agenda:
            return today.url
        }
    }
}

/// Holds the text size at or below `largest`; leaves it alone when `nil`.
private struct TextSizeCap: ViewModifier {
    let largest: DynamicTypeSize?

    func body(content: Content) -> some View {
        if let largest {
            content.dynamicTypeSize(...largest)
        } else {
            content
        }
    }
}

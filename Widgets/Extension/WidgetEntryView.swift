import DaybookCore
import SwiftUI
import WidgetKit

/// WidgetKit's side of a face: the family and rendering mode become a `WidgetShape` and `WidgetInk`, the
/// container background is the theme's ground (full colour), the system disc (circle) or nothing, and a tap on
/// the whole widget opens what spec 5.5 says.
struct WidgetEntryView: View {
    let entry: DaybookEntry
    let kind: WidgetKindID
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    /// `.privacy` while the system hides the widget's content: the whole widget then opens only the app.
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        let shape = WidgetShape(family)
        let ink = WidgetInk(renderingMode)
        let calendar = Calendar.current
        WidgetFace(source: entry.source, date: entry.date, calendar: calendar, shape: shape, ink: ink, kind: kind)
            .redacted(reason: entry.isPlaceholder ? .placeholder : [])
            .widgetURL(Self.link(kind: kind, entry: entry, calendar: calendar, redaction: redaction))
            .containerBackground(for: .widget) {
                WidgetBackground(shape: shape, data: entry.source.data, ink: ink)
            }
    }

    /// The whole widget's link: `WidgetFace.link`, redacted while the system hides the content (`.privacy`) and
    /// for the placeholder (made-up sample events), so neither carries an event's or a day's identifier.
    static func link(kind: WidgetKindID, entry: DaybookEntry, calendar: Calendar,
                     redaction: RedactionReasons) -> URL {
        WidgetFace.link(kind: kind, source: entry.source, date: entry.date, calendar: calendar,
                        redacted: redaction.contains(.privacy) || entry.isPlaceholder)
    }
}

private struct WidgetBackground: View {
    let shape: WidgetShape
    let data: WidgetData?
    let ink: WidgetInk

    var body: some View {
        #if os(iOS)
        if shape == .lockCircular {
            AccessoryWidgetBackground()
        } else {
            FaceGround(data: data, ink: ink)
        }
        #else
        FaceGround(data: data, ink: ink)
        #endif
    }
}

extension WidgetShape {
    init(_ family: WidgetFamily) {
        switch family {
        case .systemMedium: self = .medium
        case .systemLarge: self = .large
        #if os(iOS)
        case .accessoryRectangular: self = .lockRectangular
        case .accessoryInline: self = .lockInline
        case .accessoryCircular: self = .lockCircular
        #endif
        default: self = .small
        }
    }
}

extension WidgetInk {
    init(_ mode: WidgetRenderingMode) {
        if mode == .fullColor {
            self = .fullColor
        } else if mode == .vibrant {
            self = .vibrant
        } else {
            self = .accented
        }
    }
}

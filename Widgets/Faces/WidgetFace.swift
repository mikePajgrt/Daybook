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

    var body: some View {
        Group {
            switch source {
            case .prompt:
                PromptFace(shape: shape, ink: ink)
            case .ready(let data):
                ready(data)
            }
        }
        .modifier(FaceTheme(data: source.data, ink: ink))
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
    static func link(kind: WidgetKindID, source: WidgetSource, date: Date, calendar: Calendar) -> URL {
        guard let data = source.data else { return DaybookLink.open.url }
        let today = DaybookLink.day(of: date, calendar: calendar)
        switch kind {
        case .nextEvent:
            return (data.next(at: date, calendar: calendar).map { DaybookLink.event($0.event.key) } ?? today).url
        case .agenda:
            return today.url
        }
    }
}

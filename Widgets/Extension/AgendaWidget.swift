import SwiftUI
import WidgetKit

/// "Agenda": "Dnešní agenda" on the iOS and iPadOS lock screen, the medium and large sizes everywhere
/// (spec 5.2, 5.3).
struct AgendaWidget: Widget {
    static var families: [WidgetFamily] {
        #if os(iOS)
        [.systemMedium, .systemLarge, .accessoryRectangular]
        #else
        [.systemMedium, .systemLarge]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKindID.agenda.rawValue, provider: DaybookProvider()) { entry in
            WidgetEntryView(entry: entry, kind: .agenda)
        }
        .configurationDisplayName("Agenda")
        .description("Události dneška a dalších dnů.")
        .supportedFamilies(Self.families)
    }
}

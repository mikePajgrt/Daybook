import SwiftUI
import WidgetKit

/// "Příští událost": the lock-screen rectangle, line ("Řádek") and circle ("Kulatý") on iOS and iPadOS, the
/// small size everywhere (spec 5.2, 5.3).
struct NextEventWidget: Widget {
    static var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .accessoryRectangular, .accessoryInline, .accessoryCircular]
        #else
        [.systemSmall]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKindID.nextEvent.rawValue, provider: DaybookProvider()) { entry in
            WidgetEntryView(entry: entry, kind: .nextEvent)
        }
        .configurationDisplayName("Příští událost")
        .description("Nejbližší událost s časem a místem.")
        .supportedFamilies(Self.families)
    }
}

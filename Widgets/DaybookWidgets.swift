import SwiftUI
import WidgetKit

/// First version (Task 1): one widget that draws only its name, for the platform checks of Task 2.
/// Task 14 replaces it with the two real kinds.
@main
struct DaybookWidgets: WidgetBundle {
    var body: some Widget {
        ProbeWidget()
    }
}

struct ProbeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.trim.daybook.next-event", provider: DaybookProvider()) { _ in
            Text(verbatim: "Daybook")
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(Text(verbatim: "Daybook"))
        .supportedFamilies([.systemSmall])
    }
}

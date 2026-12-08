import SwiftUI
import WidgetKit

/// Daybook's widgets: the next event and the agenda (docs/superpowers/plans/2026-12-08-m7-widgets.md).
@main
struct DaybookWidgets: WidgetBundle {
    var body: some Widget {
        NextEventWidget()
        AgendaWidget()
    }
}

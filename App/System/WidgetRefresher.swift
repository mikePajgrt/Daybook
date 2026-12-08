import WidgetKit

/// Asks WidgetKit to draw the widgets again (spec 5.4): after the visibility snapshot was written or deleted,
/// after the calendar database changed and after calendar access was granted, while the app runs. Demo mode
/// has none, so it never touches the user's widgets.
@MainActor
protocol WidgetRefreshing: AnyObject {
    func reloadAll()
}

@MainActor
final class WidgetRefresher: WidgetRefreshing {
    func reloadAll() { WidgetCenter.shared.reloadAllTimelines() }
}

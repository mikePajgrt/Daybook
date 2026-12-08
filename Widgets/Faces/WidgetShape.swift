import CoreGraphics

/// The shapes Daybook draws (spec 5.2, 5.3), independent of WidgetKit's environment, so the app's debug
/// gallery and the Mac render tests draw exactly the extension's faces.
enum WidgetShape: String, CaseIterable, Sendable {
    case lockRectangular, lockInline, lockCircular, small, medium, large

    var isLockScreen: Bool { self == .lockRectangular || self == .lockInline || self == .lockCircular }

    /// The nominal size on an iPhone 17 Pro, for the gallery and the render tests only; the system decides the
    /// real one. From Apple's Human Interface Guidelines, Widgets, Specifications.
    var nominalSize: CGSize {
        switch self {
        case .lockRectangular: CGSize(width: 172, height: 76)
        case .lockInline: CGSize(width: 257, height: 26)
        case .lockCircular: CGSize(width: 76, height: 76)
        case .small: CGSize(width: 170, height: 170)
        case .medium: CGSize(width: 364, height: 170)
        case .large: CGSize(width: 364, height: 382)
        }
    }

    /// The system's content margin around a home-screen widget, for the gallery and the render tests.
    var nominalMargin: CGFloat { isLockScreen ? 0 : 16 }
}

/// How the system paints the widget (`WidgetRenderingMode`).
enum WidgetInk: String, CaseIterable, Sendable {
    /// Home screen, Notification Center, the Mac desktop in front: the app's colours.
    case fullColor
    /// Tinted and clear home screen: the system replaces every hue; shape and ink carry the meaning.
    case accented
    /// Lock screen, and the Mac desktop behind windows: monochrome over the wallpaper.
    case vibrant

    var usesColor: Bool { self == .fullColor }
}

/// The two widget kinds (Task 14); the raw value is WidgetKit's `kind`.
enum WidgetKindID: String, Sendable {
    case nextEvent = "app.trim.daybook.next-event"
    case agenda = "app.trim.daybook.agenda"
}

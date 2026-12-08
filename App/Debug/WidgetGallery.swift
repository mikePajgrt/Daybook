#if DEBUG
import DaybookCore
import SwiftUI

/// Debug demo only: `-demo -demo-widgets <page>` draws the widget faces from the demo model, through the
/// extension's own `WidgetFace`, at their nominal sizes, so `scripts/capture-widgets.sh` can photograph them
/// headless. `-demo-widgets-appearance light|dark` sets the snapshot's forced appearance. The demo model's
/// rule applies (`-demo-off`, `-demo-hidden`, `-demo-category-off` hide here too), `-demo-denied` shows the
/// prompt, `-demo-hour` moves the clock. The gallery only approximates the system: the tinted, clear and
/// lock-screen rendering is checked on a device (Task 21).
enum WidgetGalleryPage: String, CaseIterable {
    /// The four lock-screen shapes, vibrant ink.
    case lock
    /// Small and medium, full colour.
    case home
    /// Large, full colour.
    case large
    /// Small and medium, accented ink.
    case tinted
    /// Large, accented ink.
    case tintedLarge = "tinted-large"
    /// Every shape's prompt.
    case prompt
    /// The four lock-screen shapes as the system hides them on a locked device (`.redacted(reason: .privacy)`).
    case redacted
    /// Small and medium, full colour, hidden the same way.
    case redactedHome = "redacted-home"
    /// Large, full colour, hidden the same way.
    case redactedLarge = "redacted-large"

    static func requested(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> WidgetGalleryPage? {
        DemoStaging.value(after: "-demo-widgets", in: arguments).flatMap(WidgetGalleryPage.init(rawValue:))
    }

    struct Item: Hashable {
        let shape: WidgetShape
        let kind: WidgetKindID
        let ink: WidgetInk
    }

    var items: [Item] {
        switch self {
        case .lock:
            [Item(shape: .lockRectangular, kind: .nextEvent, ink: .vibrant), Item(shape: .lockRectangular, kind: .agenda, ink: .vibrant),
             Item(shape: .lockInline, kind: .nextEvent, ink: .vibrant), Item(shape: .lockCircular, kind: .nextEvent, ink: .vibrant)]
        case .home:
            [Item(shape: .small, kind: .nextEvent, ink: .fullColor), Item(shape: .medium, kind: .agenda, ink: .fullColor)]
        case .large:
            [Item(shape: .large, kind: .agenda, ink: .fullColor)]
        case .tinted:
            [Item(shape: .small, kind: .nextEvent, ink: .accented), Item(shape: .medium, kind: .agenda, ink: .accented)]
        case .tintedLarge:
            [Item(shape: .large, kind: .agenda, ink: .accented)]
        case .prompt:
            [Item(shape: .lockRectangular, kind: .nextEvent, ink: .vibrant), Item(shape: .lockCircular, kind: .nextEvent, ink: .vibrant),
             Item(shape: .small, kind: .nextEvent, ink: .fullColor), Item(shape: .medium, kind: .agenda, ink: .fullColor)]
        case .redacted:
            WidgetGalleryPage.lock.items
        case .redactedHome:
            WidgetGalleryPage.home.items
        case .redactedLarge:
            WidgetGalleryPage.large.items
        }
    }

    /// Whether the faces are drawn as the system hides them on a locked device.
    var isRedacted: Bool { self == .redacted || self == .redactedHome || self == .redactedLarge }

    /// A neutral wallpaper: dark behind the monochrome inks, light behind full colour.
    var wallpaper: Color {
        switch self {
        case .lock, .tinted, .tintedLarge, .redacted: Color(white: 0.16)
        case .home, .large, .prompt, .redactedHome, .redactedLarge: Color(white: 0.82)
        }
    }
}

struct WidgetGalleryView: View {
    let page: WidgetGalleryPage
    @Environment(AppModel.self) private var model
    @Environment(\.colorTheme) private var theme

    var body: some View {
        let now = model.now(Date())
        let source = page == .prompt ? WidgetSource.prompt(.snapshot(.missing)) : Self.source(model: model, theme: theme, now: now)
        ScrollView {
            VStack(spacing: 20) {
                ForEach(page.items, id: \.self) { item in
                    VStack(spacing: 4) {
                        WidgetFace(source: source, date: now, calendar: model.calendar, shape: item.shape,
                                   ink: item.ink, kind: item.kind)
                            .redacted(reason: page.isRedacted ? .privacy : [])
                            .padding(item.shape.nominalMargin)
                            .frame(width: item.shape.nominalSize.width, height: item.shape.nominalSize.height)
                            .background { Self.backdrop(item, data: source.data) }
                            .clipShape(item.shape == .lockCircular ? AnyShape(Circle())
                                       : AnyShape(RoundedRectangle(cornerRadius: item.shape.isLockScreen ? 12 : 22,
                                                                   style: .continuous)))
                            .environment(\.colorScheme, item.ink.usesColor ? colorSchemeForFullColor : .dark)
                        Text(verbatim: "\(item.kind.rawValue) · \(item.shape.rawValue) · \(item.ink.rawValue)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
        .background(page.wallpaper)
    }

    @Environment(\.colorScheme) private var colorSchemeForFullColor

    /// Behind a face: the theme's ground in full colour. The monochrome inks are drawn for a dark wallpaper (the
    /// gallery draws them in the dark appearance), so on a light page they get a dark stand-in for it, and the
    /// circle a stand-in for the system's disc (`AccessoryWidgetBackground`); neither is part of the face.
    @ViewBuilder static func backdrop(_ item: WidgetGalleryPage.Item, data: WidgetData?) -> some View {
        if item.ink.usesColor {
            FaceGround(data: data, ink: item.ink)
        } else if item.shape == .lockCircular {
            Color(white: 0.16).overlay { Circle().fill(Color.white.opacity(0.14)) }
        } else {
            Color(white: 0.16)
        }
    }

    /// The demo model's rule, categories and events, as the app would write and the extension read them.
    static func source(model: AppModel, theme: ColorTheme, now: Date) -> WidgetSource {
        let appearance = DemoStaging.value(after: "-demo-widgets-appearance").flatMap(AppearanceChoice.init(rawValue:)) ?? .system
        let snapshot = VisibilitySnapshot(rule: model.visibilityRule, categories: model.categoryModel.categories,
                                          theme: theme, appearance: appearance)
        let calendars = model.store.calendars()
        let events = model.store.events(in: WidgetSource.window(around: now, calendar: model.calendar),
                                        calendarIDs: Set(calendars.map(\.id)))
        return WidgetSource.make(reading: .valid(snapshot), access: model.access, calendars: calendars, events: events)
    }
}
#endif

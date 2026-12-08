import DaybookCore
import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct DaybookApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var appDelegate
    #endif
    @State private var model: AppModel
    /// Debug demo only: forces one appearance so screenshots do not touch the system setting.
    private let demoColorScheme: ColorScheme?
    /// Debug demo only: the window size the direction contract's first viewport describes.
    private let demoWindowSize: CGSize?
    #if DEBUG
    /// Debug demo only (`-demo-link <url>`): a link opened at launch as if a widget had been tapped.
    private let demoLink: URL?
    #endif

    init() {
        #if DEBUG
        // Before anything else (EventKit, the category store, any window): create the CloudKit schema and quit.
        CloudKitSchemaInitializer.runIfRequested()
        AppGroupProbe.runIfRequested()
        DemoStaging.forceLocale(ProcessInfo.processInfo.arguments)
        #endif
        let calendar = Calendar.current
        #if DEBUG
        // Debug builds only: synthetic data on a fixed date, with optional staged states for screenshots.
        //   -demo-off        one calendar switched off
        //   -demo-day        the day list open on today (narrow columns)
        //   -demo-calendars  the calendars sheet open (compact width)
        //   -demo-denied     calendar access refused
        //   -demo-week, -demo-day-view  open the week or day view (the month otherwise)
        //   -demo-light, -demo-dark  force that appearance
        //   -demo-detail, -demo-detail-readonly, -demo-delete, -demo-editor-new, -demo-editor-edit,
        //   -demo-new-calendar, -demo-calendar-color  editing states (see DemoStaging)
        //   -demo-category-off       the category Porady switched off
        //   -demo-uncategorized-off  "Bez kategorie" switched off
        //   -demo-hidden             the category Děti marked hidden (its events concealed, the bar's eye shown)
        //   -demo-hidden-revealed    as -demo-hidden, with the eye open: Děti's events shown
        //   -demo-icloud-unavailable, -demo-icloud-syncing, -demo-not-saved  the sync line's other states
        //   -demo-categories, -demo-category-editor, -demo-category-delete, -demo-editor-categories,
        //   -demo-detail-categories  category states (see DemoStaging)
        // On the Mac the demo window opens at 1440 x 900.
        //   -demo-first-run          access not asked yet (the first-run screen)
        //   -demo-no-accounts        access granted, but the system has no calendars
        //   -demo-search, -demo-search-empty, -demo-search-none  search states (see DemoStaging)
        //   -demo-scrolled           the month scrolled across its end into the next month
        //   -demo-no-categories      no categories yet (the empty categories page)
        //   -demo-locale <id>        the app in another language, e.g. -demo-locale en
        //   -demo-theme <id>         a colour theme (nocturne, boss, kiss, slate, graphite); the default otherwise
        //   -demo-settings           the settings open (iPhone: in the calendars sheet; iPad: from the rail)
        //   -demo-load-delay <s>     events arrive that many seconds late, as real calendars can
        //   -demo-hour <h[:mm]>      the demo clock at that time of the 17th (10:00 otherwise);
        //                            week and day open an hour before it
        //   -demo-link <url>         opens that link at launch, as a tap on a widget would (onOpenURL's path),
        //                            e.g. -demo-link daybook://day/2026-11-19
        //   -demo-widgets <page>     the widget faces instead of the calendar (lock, home, large, tinted,
        //                            tinted-large, prompt, redacted, redacted-home, redacted-large; see
        //                            WidgetGallery); -demo-widgets-appearance light|dark
        //   -demo-alerts <on|off|refused|blocked>  the alerts' switch and permission in Settings (staged, never the system)
        //   -demo-settings-alerts    the settings open on the alerts section
        // The demo never writes the visibility snapshot (no writer), never reloads the widgets (no refresher) and
        // never plans or cancels alerts (no scheduler), so the user's widgets and alerts keep their state.
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-demo") {
            let time = (DemoStaging.value(after: "-demo-hour", in: arguments) ?? "10").split(separator: ":")
            let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17,
                                                         hour: time.first.flatMap { Int($0) } ?? 10,
                                                         minute: time.dropFirst().first.flatMap { Int($0) } ?? 0))
                ?? Date()
            let defaults = UserDefaults(suiteName: "app.daybook.demo") ?? .standard
            defaults.set(arguments.contains("-demo-off") ? ["demo-work"] : [], forKey: AppModel.hiddenCalendarsKey)
            var categoryFilter = CategoryFilter()
            if arguments.contains("-demo-category-off") { categoryFilter.toggle(DemoData.meetingsCategoryID) }
            if arguments.contains("-demo-uncategorized-off") { categoryFilter.toggleUncategorized() }
            defaults.set(categoryFilter.storedValue, forKey: CategoryModel.filterKey)
            let mode: ViewMode = arguments.contains("-demo-week") ? .week
                : arguments.contains("-demo-day-view") ? .day : .month
            defaults.set(mode.rawValue, forKey: AppModel.viewModeKey)
            // The theme and appearance come from the demo suite, never from the user's own choice.
            AppearanceSettings.store = defaults
            defaults.set(DemoStaging.value(after: "-demo-theme", in: arguments) ?? ColorTheme.default.rawValue,
                         forKey: AppearanceSettings.themeKey)
            defaults.set(AppearanceChoice.system.rawValue, forKey: AppearanceSettings.appearanceKey)
            let access: CalendarAccess = arguments.contains("-demo-denied") ? .denied
                : arguments.contains("-demo-first-run") ? .notDetermined : .granted
            // The demo content speaks the language the app runs in (English or Czech).
            let language = DemoData.Language(localization: Bundle.main.preferredLocalizations.first)
            let store = arguments.contains("-demo-no-accounts")
                ? InMemoryCalendarStore(calendars: [], events: [], access: access, calendar: calendar)
                : DemoData.store(month: now, calendar: calendar, access: access, language: language)
            var staged: Set<String> = []
            if arguments.contains("-demo-day") { staged.insert("day") }
            if arguments.contains("-demo-calendars") { staged.insert("calendars") }
            staged.formUnion(DemoStaging.screens(in: arguments))
            defaults.removeObject(forKey: AppModel.lastCalendarKey)
            defaults.removeObject(forKey: AppModel.hidesCanceledKey)
            // Demo categories live in memory only, never in the on-disk store.
            let categoryStore = arguments.contains("-demo-no-categories")
                ? InMemoryCategoryStore()
                : DemoData.categoryStore(
                    month: now, calendar: calendar,
                    syncState: arguments.contains("-demo-icloud-unavailable") ? .iCloudUnavailable
                        : arguments.contains("-demo-icloud-syncing") ? .syncing
                        : arguments.contains("-demo-not-saved") ? .notSaved : .localOnly,
                    language: language)
            if arguments.contains("-demo-hidden") || arguments.contains("-demo-hidden-revealed") {
                try? categoryStore.setHidden(true, ofCategory: DemoData.childrenCategoryID)
            }
            // -demo-alerts on|off|refused|blocked: the settings' states on a staged centre (no scheduler, no system).
            let alertStage = DemoStaging.value(after: "-demo-alerts", in: arguments) ?? "off"
            defaults.set(alertStage == "on" || alertStage == "blocked", forKey: AlertSettingsModel.enabledKey)
            let stagedPermission: AlertPermission = switch alertStage {
            case "on": .allowed
            case "refused", "blocked": .refused
            default: .notAsked
            }
            let alertSettings = AlertSettingsModel(center: StagedAlertCenter(permission: stagedPermission),
                                                   defaults: defaults)
            let model = AppModel(store: store, categoryStore: categoryStore, defaults: defaults, calendar: calendar,
                                 now: now, clockIsFixed: true, stagedScreens: staged, alertSettings: alertSettings)
            if arguments.contains("-demo-hidden-revealed") { model.demoRevealHiddenCategories() }
            if let delay = DemoStaging.value(after: "-demo-load-delay", in: arguments).flatMap(Double.init) {
                model.demoLoadDelay = .milliseconds(Int(delay * 1000))
            }
            model.detailRequest = DemoStaging.detail(for: staged, today: model.today, calendar: calendar)
                .map { DetailRequest(key: $0.key, asksDelete: $0.asksDelete) }
            _model = State(initialValue: model)
            demoColorScheme = arguments.contains("-demo-light") ? .light
                : arguments.contains("-demo-dark") ? .dark : nil
            demoWindowSize = CGSize(width: 1440, height: 900)
            demoLink = DemoStaging.link(in: arguments)
            return
        }
        #endif
        // Daybook's own alerts (docs/superpowers/plans/2026-12-08-m8-alerts.md). Only here: the demo gets a staged
        // centre and no scheduler, so it never plans, cancels or asks anything of the system.
        let alertCenter = SystemAlertCenter(provisional: AlertProbe.isProvisional)
        #if os(iOS)
        let background: AlertBackgroundRefreshing? = AlertBackgroundRefresh()
        #else
        let background: AlertBackgroundRefreshing? = nil
        #endif
        let alertScheduler = AlertScheduler(center: alertCenter, background: background)
        alertScheduler.logsRequests = AlertProbe.logsRequests
        let store = EventKitCalendarStore()
        #if DEBUG && targetEnvironment(simulator)
        AlertProbe.seedIfRequested(in: store.eventStore)
        #endif
        let model = AppModel(store: store, categoryStore: CategoryContainer.makeStore(),
                             calendar: calendar, snapshotWriter: VisibilitySnapshotWriter.appGroup(),
                             widgetRefresher: WidgetRefresher(),
                             alertSettings: AlertSettingsModel(center: alertCenter, defaults: .standard),
                             alertScheduler: alertScheduler)
        AlertDelivery.shared.attach(model)
        _model = State(initialValue: model)
        demoColorScheme = nil
        demoWindowSize = nil
        #if DEBUG
        demoLink = nil
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        WindowGroup { content }
            .defaultSize(width: 1280, height: 860)
            .commands { ViewCommands(model: model) }
        // App menu, Settings… (⌘,).
        Settings {
            SettingsView()
                .environment(model)
                .frame(width: 460)
                .frame(minHeight: 520)
                .modifier(ThemedRoot(forcedScheme: demoColorScheme))
        }
        #else
        WindowGroup { content }
            .commands { ViewCommands(model: model) }
            // The system's wake-up to plan Daybook's alerts (spec 6.3). In demo mode the model has no scheduler and
            // nothing is ever submitted, so this never runs there.
            .backgroundTask(.appRefresh(AlertBackgroundRefresh.identifier)) {
                await model.refreshAlertsInBackground()
            }
        #endif
    }

    private var content: some View {
        Group {
            #if DEBUG
            if let page = WidgetGalleryPage.requested() {
                WidgetGalleryView(page: page)
            } else {
                RootView()
            }
            #else
            RootView()
            #endif
        }
        .environment(model)
        .environment(model.categoryModel)
        .modifier(ThemedRoot(forcedScheme: demoColorScheme))
        #if DEBUG && os(macOS)
        .background { if let demoWindowSize { DemoWindowFrame(size: demoWindowSize) } }
        #endif
        .task {
            model.start()
            #if DEBUG
            // Demo only: the link a widget tap would bring, through the same path as onOpenURL below.
            if let demoLink { model.open(url: demoLink) }
            // The alert probe (App/Debug/AlertProbe.swift): never in demo mode, whose model has no scheduler.
            if AlertProbe.switchesOn, let alerts = model.alertSettings, !alerts.isOn {
                await alerts.setOn(true)
            }
            if AlertProbe.switchesOff, let alerts = model.alertSettings, alerts.isOn { await alerts.setOn(false) }
            if AlertProbe.hidesCalendar || AlertProbe.showsCalendar,
               let probe = model.calendars.first(where: { $0.title == AlertProbe.calendarTitle }),
               model.filter.isVisible(probe.id) == AlertProbe.hidesCalendar {
                model.toggle(probe)
            }
            #endif
        }
        .onOpenURL { url in model.open(url: url) }
        #if os(macOS)
        // On the Mac a link opens in the window already open, not in a new one (WindowGroup's default).
        .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
        #endif
    }
}

#if os(macOS)
/// Closing the last window leaves Daybook running, as Calendar does: the Dock icon (or ⌘-Tab) opens the
/// window again. Without this, macOS quits a windowless SwiftUI app through automatic termination (also
/// switched off in Info.plist, `NSSupportsAutomaticTermination`).
/// While it runs, the Dock icon carries today's day of the month (DayIcon), redrawn when the day changes.
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    private var iconDay: Int?

    func applicationDidFinishLaunching(_ notification: Notification) {
        ProcessInfo.processInfo.disableAutomaticTermination("Daybook stays open without a window")
        updateIcon()
        // Midnight, a clock or time-zone change, a new calendar or locale, and waking (a day may have passed asleep).
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange,
                     NSLocale.currentLocaleDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(updateIcon), name: name, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(updateIcon),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// The application icon rather than a Dock tile view: it also reaches ⌘-Tab and alerts, and DayIcon gives it
    /// a bitmap drawn at each size, so it stays sharp at every Dock size.
    @objc private func updateIcon() {
        DispatchQueue.main.async { [self] in
            let day = DayIcon.day()
            guard day != iconDay else { return }
            iconDay = day
            NSApp.applicationIconImage = DayIcon.image(day: day)
        }
    }
}
#endif

#if DEBUG && os(macOS)
/// Debug demo only: puts the window at a fixed size, whatever size was restored, so Mac captures compare.
private struct DemoWindowFrame: NSViewRepresentable {
    let size: CGSize

    func makeNSView(context: Context) -> NSView { Sizer(size: size) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class Sizer: NSView {
        let size: CGSize

        init(size: CGSize) {
            self.size = size
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            let size = size
            DispatchQueue.main.async {
                // Centred on the sharpest screen: 1440 x 900 points on a 2x screen capture at 2880 x 1800 pixels.
                guard let screen = NSScreen.screens.max(by: { $0.backingScaleFactor < $1.backingScaleFactor })
                    ?? window.screen else { return }
                let area = screen.visibleFrame
                window.setFrame(NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2,
                                       width: size.width, height: size.height), display: true)
            }
        }
    }
}
#endif

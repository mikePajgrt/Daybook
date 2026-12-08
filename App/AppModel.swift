import DaybookCore
import Foundation
import Observation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Calendars of one account, as shown in the sidebar.
struct CalendarSection: Identifiable {
    let title: String
    let calendars: [CalendarInfo]
    var id: String { title }
}

/// A day the user picked, in a form `sheet(item:)` accepts.
struct SelectedDay: Identifiable {
    let date: Date
    var id: Date { date }
}

/// A message the app shows in an alert: a refused action or a failed write outside an editor.
struct Notice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

/// Asks the view showing `key` to open its detail (after a search, or a debug staging).
struct DetailRequest: Equatable {
    let id = UUID()
    let key: EventKey
    var asksDelete = false
    /// Waits for a view switch to settle before the popover attaches. A request for an event already
    /// on screen (Return on the marked event) opens at once.
    var waitsForViewSwitch = true
}

/// An event whose detail opens as a sheet over everything: a search result the filter hides.
struct DetachedDetail: Identifiable {
    let event: EventInfo
    var id: EventKey { event.key }
}

@MainActor
@Observable
final class AppModel {
    static let lastCalendarKey = "lastCalendarID"
    static let hiddenCalendarsKey = "hiddenCalendarIDs"
    static let viewModeKey = "viewMode"
    static let hidesCanceledKey = "hidesCanceledEvents"
    /// For overlap, a timed event lasts at least this long: blocks are never drawn shorter.
    static let minimumBlockDuration: TimeInterval = 30 * 60
    /// Months either side of the focused one that the month view scrolls through.
    static let monthRadius = 3

    let calendar: Calendar
    /// Today's local midnight. Rolls over at midnight and after a clock or time-zone change.
    private(set) var today: Date
    /// The instant events are judged passed against (`EventInfo.hasPassed`). Follows the clock minute by
    /// minute, but is only reassigned when some loaded event actually changes state, so views redraw only then.
    private(set) var passageNow: Date
    /// Screens a debug demo launch asks to open straight away, for screenshots.
    let stagedScreens: Set<String>
    /// Bumped by "Dnes", so the month scrolls back to today even when it is already on screen.
    private(set) var todayRequests = 0
    let store: CalendarStore
    let defaults: UserDefaults
    /// Categories: Daybook's own data, kept outside the calendar database.
    let categoryModel: CategoryModel
    /// Search across five years back and forward.
    let search: SearchModel
    private var watcher: Task<Void, Never>?
    private var categoryWatcher: Task<Void, Never>?
    /// Shares the visibility snapshot with the widgets; `nil` in demo mode and the unsigned build.
    private let snapshotWriter: VisibilitySnapshotWriter?
    /// Reloads the widgets; `nil` in demo mode, like the writer.
    private let widgetRefresher: WidgetRefreshing?
    /// Daybook's own alerts: the switch (`nil` in the app tests' models), and the scheduler (`nil` in demo mode, so the
    /// demo never plans or cancels anything).
    let alertSettings: AlertSettingsModel?
    private let alertScheduler: AlertScheduling?
    /// A tapped alert's link that came before `start()` (a cold launch); opened at its end.
    private var pendingURL: URL?
    private var clockObservers: [NSObjectProtocol] = []
    private var minuteTicker: Task<Void, Never>?

    private(set) var access: CalendarAccess
    private(set) var calendars: [CalendarInfo] = []
    private(set) var filter: VisibilityFilter
    /// "Nezobrazovat zrušené schůzky": called-off meetings leave every view and search. Remembered per device.
    var hidesCanceled: Bool {
        didSet {
            guard hidesCanceled != oldValue else { return }
            defaults.set(hidesCanceled, forKey: Self.hidesCanceledKey)
            filterChanged()
        }
    }
    /// Day, week or month. Remembered per device.
    private(set) var mode: ViewMode
    /// Any instant inside the period on screen. In the month it follows the month that owns the viewport.
    private(set) var focusedDate: Date
    /// The period on screen: the day, the week, or the full weeks of the month on screen.
    private(set) var loadedInterval: DateInterval?
    /// Month view: the first and last month of the window of months that scrolls as one column.
    private(set) var monthWindow: (first: Date, last: Date)
    /// The month the window was last centred on by navigation; the month view opens on it.
    private(set) var windowCenter: Date
    /// Bumped whenever navigation re-centres the month, so the month view scrolls to `windowCenter`.
    private(set) var windowRevision = 0
    /// Month view: the weeks of the window.
    private(set) var weeks: [WeekLayout] = []
    /// Week and day views: the columns, their all-day lanes and each column's timed events.
    private(set) var gridDays: [Date] = []
    private(set) var allDaySegments: [SpanSegment] = []
    private(set) var placements: [[TimedPlacement]] = []
    /// The bar's eye is open: events of categories marked hidden show for now. App state only: never
    /// remembered or synced, so every launch starts with them concealed.
    private(set) var revealsHiddenCategories = false
    /// Bumped by every calendar or category switch. Under Reduce Motion the views crossfade on it.
    private(set) var filterRevision = 0
    /// The event editor on screen, if any. Its form state lives in the editor model.
    var editor: EventEditorModel?
    /// The editor opened from the iPhone day sheet and is shown on top of it, not from the root.
    var editorInDaySheet = false
    /// The new-calendar or calendar-colour sheet on screen, if any.
    var calendarEditor: CalendarEditorModel?
    /// The detail a view should open by itself (a chosen search result, a debug staging).
    var detailRequest: DetailRequest?
    /// The one event marked by a click (Mac). Views draw the mark; only `layout()` and `select(_:)` change it,
    /// and `layout()` drops it once the event is no longer among the events on screen.
    private(set) var selectedEvent: EventKey?
    /// A detail shown as a sheet from the root, for an event no view on screen shows.
    var detachedDetail: DetachedDetail?
    /// An alert about a refused action or a failed write outside an editor.
    var notice: Notice?

    /// The day view on a narrow detail column hands its month navigator to the sidebar.
    var dayNavigatorInSidebar = false
    /// Demo mode freezes the clock so screenshots compare; otherwise `nil` and the real time is used.
    private let fixedNow: Date?

    /// Every event of every calendar in `cached.interval`, read off the main thread.
    private var cached: (interval: DateInterval, events: [EventInfo])?
    /// The database changed since the cache was read.
    private var cacheIsStale = true
    private var loading: Task<Void, Never>?
    private var loadingInterval: DateInterval?

    /// Any instant inside the month on screen (the month view's name for the focused date).
    var month: Date { focusedDate }

    init(store: CalendarStore, categoryStore: CategoryStore, defaults: UserDefaults = .standard,
         calendar: Calendar = .current, now: Date = Date(), clockIsFixed: Bool = false,
         stagedScreens: Set<String> = [], snapshotWriter: VisibilitySnapshotWriter? = nil,
         widgetRefresher: WidgetRefreshing? = nil, alertSettings: AlertSettingsModel? = nil,
         alertScheduler: AlertScheduling? = nil) {
        self.stagedScreens = stagedScreens
        self.snapshotWriter = snapshotWriter
        self.widgetRefresher = widgetRefresher
        self.alertSettings = alertSettings
        self.alertScheduler = alertScheduler
        self.store = store
        self.defaults = defaults
        self.calendar = calendar
        self.today = calendar.startOfDay(for: now)
        self.passageNow = now
        self.focusedDate = now
        self.windowCenter = now
        self.monthWindow = MonthLayout.window(around: now, radius: Self.monthRadius, calendar: calendar)
        self.fixedNow = clockIsFixed ? now : nil
        self.mode = defaults.string(forKey: Self.viewModeKey).flatMap(ViewMode.init(rawValue:)) ?? .month
        self.access = store.access
        self.filter = VisibilityFilter(storedValue: defaults.stringArray(forKey: Self.hiddenCalendarsKey) ?? [])
        self.hidesCanceled = defaults.bool(forKey: Self.hidesCanceledKey)
        self.categoryModel = CategoryModel(store: categoryStore, defaults: defaults)
        self.search = SearchModel()
        search.app = self
        categoryModel.onChange = { [weak self] in self?.filterChanged() }
        categoryModel.onNotice = { [weak self] in self?.notice = $0 }
        watchCategories()
        alertSettings?.onChange = { [weak self] in self?.replanAlerts() }
        // The scheduler's own follow-up plans from the state of its moment, never from remembered inputs.
        alertScheduler?.currentInputs = { [weak self] in self?.alertInputs() }
        publishSnapshot()
    }

    /// Set once `start()` ran: before it, an empty calendar list only means nothing was read yet.
    private(set) var didStart = false

    #if DEBUG
    /// Debug demo only: how long every read of events waits (`-demo-load-delay <seconds>`).
    var demoLoadDelay: Duration?

    /// Debug demo only (`-demo-hidden-revealed`): starts with the eye open.
    func demoRevealHiddenCategories() { revealsHiddenCategories = true }
    #endif

    /// Lays out the first period at once, loads its events, and keeps up with the database and the clock.
    func start() {
        reload()
        didStart = true
        replanAlerts()
        if let pendingURL {
            self.pendingURL = nil
            open(url: pendingURL)
        }
        watchClock()
        guard watcher == nil else { return }
        watcher = Task { [weak self] in
            guard let changes = self?.store.changes else { return }
            for await _ in changes {
                self?.reload()
                self?.search.databaseChanged()
                // The widgets read EventKit themselves: they draw the changed events.
                self?.widgetRefresher?.reloadAll()
                // Daybook plans its alerts itself: a changed event changes them (spec 6.3).
                self?.replanAlerts()
            }
        }
    }

    /// Follows category changes, also those imported from iCloud. Started from `init`, so a background launch
    /// by a CloudKit push, which may never run the root view's `.task`, still shares them.
    private func watchCategories() {
        guard categoryWatcher == nil else { return }
        categoryWatcher = Task { [weak self] in
            guard let changes = self?.categoryModel.store.changes else { return }
            for await _ in changes {
                guard let self else { return }
                self.categoryModel.reload()
                // Also changes imported from iCloud while the app was woken in the background, before any view.
                self.publishSnapshot()
                guard self.didStart else { continue }
                self.refresh()
                self.search.filterChanged()
            }
        }
    }

    // MARK: - Sharing

    /// The colour theme chosen in Settings (stored by `@AppStorage`, see `AppearanceSettings`).
    private var colorTheme: ColorTheme {
        AppearanceSettings.store.string(forKey: AppearanceSettings.themeKey).flatMap(ColorTheme.init(rawValue:)) ?? .default
    }

    /// The appearance chosen in Settings (system, light, dark), stored beside the theme.
    private var appearance: AppearanceChoice {
        AppearanceSettings.store.string(forKey: AppearanceSettings.appearanceKey)
            .flatMap(AppearanceChoice.init(rawValue:)) ?? .system
    }

    /// Hands the rule, the categories, the theme and the appearance to the widgets and alerts (spec 4.2).
    /// Unchanged snapshots are not written again; without a writer (demo mode, the unsigned build) nothing is
    /// written. Categories that were not read reliably (an emergency store, a failed read, a synced store before
    /// its first import from iCloud finished) never leave the app: the file is deleted instead, so the widgets show
    /// nothing rather than events the user hides. While that is undecided (the iCloud account status has not come)
    /// the file is left as it is (spec 4.3).
    func publishSnapshot() {
        // The rule or the categories may have changed (a switch, a sync from iCloud, a settled verdict); a theme or an
        // appearance changes nothing the alerts use, so an unchanged input is skipped (spec 6.3).
        replanAlerts(force: false)
        guard let snapshotWriter else { return }
        let changed = snapshotWriter.apply(categoryModel.readVerdict) {
            VisibilitySnapshot(rule: visibilityRule, categories: categoryModel.categories, theme: colorTheme,
                               appearance: appearance)
        }
        // Written or deleted: the widgets draw from the new state. "Undecided" and an unchanged snapshot changed
        // nothing and reload nothing.
        if changed { widgetRefresher?.reloadAll() }
    }

    /// The colour theme changed in Settings.
    func colorThemeChanged() { publishSnapshot() }

    /// The appearance changed in Settings.
    func appearanceChanged() { publishSnapshot() }

    func requestAccess() async {
        access = await store.requestAccess()
        reload()
        replanAlerts()
        // Granted: the widgets can leave their prompt.
        if access == .granted { widgetRefresher?.reloadAll() }
    }

    // MARK: - Alerts

    /// Hands the scheduler what a plan is made from (spec 6.2, 6.3). Never the bar's eye: `visibilityRule` cannot
    /// carry it.
    func replanAlerts(force: Bool = true) {
        alertScheduler?.replan(alertInputs(), force: force)
    }

    /// The app's state as a plan's inputs, read at the moment of asking (also by the scheduler's own follow-up).
    private func alertInputs() -> AlertInputs {
        AlertInputs(enabled: alertSettings?.isOn ?? false, verdict: categoryModel.readVerdict,
                    calendarAccess: store.access, rule: visibilityRule, read: store.alertReader(), calendar: calendar)
    }

    /// The system woke Daybook to plan (iOS, `BGAppRefreshTask`). The categories' verdict may wait for the iCloud
    /// account (at most 10 seconds, spec 4.3); then plan and wait until it is done.
    func refreshAlertsInBackground() async {
        guard let alertScheduler else { return }
        let deadline = ContinuousClock.now + .seconds(12)
        while categoryModel.readVerdict == .undecided, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(250))
        }
        replanAlerts()
        await alertScheduler.settle()
    }

    /// A tapped alert: opens as a widget's link does (`open(url:)`), at once when the app runs, else after `start()`.
    func openWhenReady(url: URL) {
        if didStart { open(url: url) } else { pendingURL = url }
    }

    // MARK: - Loading

    /// The database may have changed: lays out what is cached at once, then reads again off the main thread.
    func reload() {
        cacheIsStale = true
        refresh()
    }

    /// Lays out the period on screen from the cache, synchronously, so switches and navigation draw at once.
    /// Reads off the main thread when the cache does not cover what is needed or is stale; the grid is drawn
    /// meanwhile and the events fill in.
    func refresh() {
        update(\.access, to: store.access)
        // The last hidden category was unmarked (here or on another device): the next one starts concealed.
        if revealsHiddenCategories && !categoryModel.hasHidden { revealsHiddenCategories = false }
        update(\.calendars, to: access == .granted ? store.calendars() : [])
        let period = Period.interval(mode, containing: focusedDate, calendar: calendar)
        update(\.loadedInterval, to: period)
        let needed = mode == .month ? MonthLayout.interval(of: monthWindow, calendar: calendar) : period
        layout()
        guard access == .granted else { return }
        let covered = cached.map { $0.interval.start <= needed.start && needed.end <= $0.interval.end } ?? false
        if !covered || cacheIsStale {
            // Read the whole window around the focused month, so stepping within it needs no new read.
            let around = MonthLayout.interval(of: MonthLayout.window(around: focusedDate, radius: Self.monthRadius,
                                                                     calendar: calendar), calendar: calendar)
            let interval = DateInterval(start: min(around.start, needed.start), end: max(around.end, needed.end))
            load(interval)
        }
    }

    private func load(_ interval: DateInterval) {
        if loading != nil, loadingInterval == interval, !cacheIsStale { return }
        loading?.cancel()
        loadingInterval = interval
        cacheIsStale = false
        let read = store.reader()
        #if DEBUG
        let delay = demoLoadDelay
        #endif
        loading = Task { [weak self] in
            #if DEBUG
            // Debug demo only (-demo-load-delay): events arrive late, as real calendars do.
            if let delay { try? await Task.sleep(for: delay) }
            #endif
            let events = await Task.detached(priority: .userInitiated) { read(interval) }.value
            guard !Task.isCancelled, let self else { return }
            self.cached = (interval, events)
            self.loading = nil
            self.loadingInterval = nil
            self.advancePassage()
            self.layout()
        }
    }

    /// The events of the period on screen, after the calendar and category filters and without called-off
    /// meetings when the user hides them.
    private func visibleEvents(in interval: DateInterval) -> [EventInfo] {
        guard access == .granted, let cached else { return [] }
        let inside = cached.events.filter {
            ($0.start < interval.end && $0.end > interval.start) || ($0.start == $0.end && interval.contains($0.start))
        }
        // Every filter applies before any layout, so rows close up and grids re-lay-out. Hidden categories
        // conceal here unless the bar's eye reveals them; search builds its own candidates from the same rule.
        return visibilityRule.visibleEvents(inside, revealingHiddenCategories: revealsHiddenCategories)
    }

    /// Which events show, as everything outside this launch sees it: the calendar and category switches,
    /// the categories marked hidden, the called-off switch. Never the bar's eye: the calendar views pass
    /// `revealsHiddenCategories` to each call instead (spec 3.2).
    var visibilityRule: VisibilityRule {
        VisibilityRule(calendars: filter, categoryFilter: categoryModel.filter, categories: categoryModel.categories,
                       assignments: categoryModel.assignments, hidesCanceled: hidesCanceled)
    }

    /// The bar's eye: shows or conceals the events of hidden categories, with the filter's motion.
    func toggleHiddenCategories() {
        revealsHiddenCategories.toggle()
        filterChanged()
    }

    /// Whether `event` passes the calendar and category filters, is not a hidden called-off meeting, and
    /// no hidden category conceals it.
    func isVisible(_ event: EventInfo) -> Bool {
        visibilityRule.isVisible(event, revealingHiddenCategories: revealsHiddenCategories)
    }

    /// Only values that changed are assigned, so a layout that finds nothing new redraws nothing.
    private func layout() {
        if mode == .month {
            let weeksOfWindow = MonthLayout.weeks(fromMonth: monthWindow.first, throughMonth: monthWindow.last,
                                                  calendar: calendar)
            let interval = MonthLayout.interval(of: monthWindow, calendar: calendar)
            let events = visibleEvents(in: interval)
            update(\.weeks, to: MonthLayout.layout(weeks: weeksOfWindow, month: windowCenter,
                                                   events: events, calendar: calendar))
            keepSelection(among: events)
            update(\.gridDays, to: [])
            update(\.allDaySegments, to: [])
            update(\.placements, to: [])
        } else {
            let interval = loadedInterval ?? Period.interval(mode, containing: focusedDate, calendar: calendar)
            let events = visibleEvents(in: interval)
            let days = Period.days(in: interval, calendar: calendar)
            update(\.weeks, to: [])
            update(\.gridDays, to: days)
            update(\.allDaySegments, to: TimeGridLayout.allDaySegments(days: days, events: events, calendar: calendar))
            update(\.placements, to: days.map {
                TimeGridLayout.layout(day: $0, events: events, calendar: calendar,
                                      minimumDuration: Self.minimumBlockDuration)
            })
            keepSelection(among: events)
        }
    }

    /// The marked event leaves with its event: deleted, filtered out, or no longer in the period on screen.
    private func keepSelection(among events: [EventInfo]) {
        update(\.selectedEvent, to: EventSelection.kept(selectedEvent, among: events))
    }

    // MARK: - Selection

    /// Marks `key` (a click on an event), or clears the mark (`nil`: a click on empty space, Esc).
    /// Mac only: a touch screen keeps the tap that opens an event, so nothing is marked there.
    func select(_ key: EventKey?) {
        #if os(macOS)
        update(\.selectedEvent, to: key)
        #endif
    }

    /// Return on the marked event: its detail opens where it is drawn.
    func openSelection() -> Bool {
        guard let selectedEvent else { return false }
        detailRequest = DetailRequest(key: selectedEvent, waitsForViewSwitch: false)
        return true
    }

    private func update<Value: Equatable>(_ path: ReferenceWritableKeyPath<AppModel, Value>, to value: Value) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }

    // MARK: - Clock

    /// Today follows the clock: at midnight, after a clock or time-zone change, and on return to the app.
    private func watchClock() {
        guard fixedNow == nil, clockObservers.isEmpty else { return }
        var names: [Notification.Name] = [.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange]
        #if canImport(UIKit)
        names += [UIApplication.significantTimeChangeNotification, UIApplication.didBecomeActiveNotification]
        #else
        names += [NSApplication.didBecomeActiveNotification]
        #endif
        clockObservers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.clockChanged() }
            }
        }
        // Events pass on the minute: wake just after each minute starts and see whether any did.
        let calendar = calendar
        minuteTicker = Task { [weak self] in
            while !Task.isCancelled {
                let now = Date()
                let next = calendar.nextDate(after: now, matching: DateComponents(second: 0),
                                             matchingPolicy: .nextTime) ?? now.addingTimeInterval(60)
                try? await Task.sleep(for: .seconds(next.timeIntervalSince(now) + 0.05))
                guard let self else { return }
                self.advancePassage()
            }
        }
    }

    /// Moves `passageNow` to the clock, but only when a loaded event passed (or un-passed, after a clock
    /// change) in between; otherwise nothing is assigned and nothing redraws.
    private func advancePassage() {
        guard fixedNow == nil else { return }
        let now = Date()
        let old = passageNow
        guard let events = cached?.events,
              events.contains(where: { $0.hasPassed(at: old, calendar: calendar) != $0.hasPassed(at: now, calendar: calendar) })
        else { return }
        passageNow = now
    }

    /// Whether `event` is over: drawn as a passed station.
    func hasPassed(_ event: EventInfo) -> Bool {
        event.hasPassed(at: passageNow, calendar: calendar)
    }

    func clockChanged() {
        guard fixedNow == nil else { return }
        // Foreground, a new day, a clock or time-zone change: alert times may have moved (spec 6.3).
        replanAlerts()
        advancePassage()
        let newToday = calendar.startOfDay(for: Date())
        guard newToday != today else { return }
        today = newToday
        search.filterChanged()
        refresh()
    }

    // MARK: - Calendars

    private static let kindOrder: [SourceKind] = [.icloud, .exchange, .google, .local, .subscribed, .other]

    var sections: [CalendarSection] {
        Dictionary(grouping: calendars, by: \.sourceTitle)
            .map { title, items in
                CalendarSection(title: title.isEmpty ? String(localized: "Ostatní") : title,
                                calendars: items.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending })
            }
            .sorted { a, b in
                let ka = Self.kindOrder.firstIndex(of: a.calendars[0].sourceKind) ?? Self.kindOrder.count
                let kb = Self.kindOrder.firstIndex(of: b.calendars[0].sourceKind) ?? Self.kindOrder.count
                return (ka, a.title) < (kb, b.title)
            }
    }

    func calendarInfo(_ id: String) -> CalendarInfo? { calendars.first { $0.id == id } }

    /// The calendar's colour, or the fallback grey when it cannot be resolved.
    func color(of calendarID: String) -> RGBA { calendarInfo(calendarID)?.color ?? Theme.fallbackLine }

    /// What the filters hide right now, in sidebar order: switched-off calendars, then categories,
    /// then "Bez kategorie". Empty when everything is shown.
    var hiddenNames: [String] {
        let calendarNames = sections.flatMap(\.calendars).filter { !filter.isVisible($0.id) }.map(\.title)
        let categoryNames = categoryModel.categories.filter { !categoryModel.filter.isOn($0.id) }.map(\.name)
        let uncategorized = categoryModel.filter.showsUncategorized ? [] : [CategoryText.uncategorized]
        return calendarNames + categoryNames + uncategorized
    }

    func toggle(_ calendar: CalendarInfo) { updateFilter { $0.toggle(calendar.id) } }

    func showOnly(_ calendar: CalendarInfo) {
        let all = Set(calendars.map(\.id))
        updateFilter { $0.showOnly(calendar.id, among: all) }
    }

    func showAll() { updateFilter { $0.showAll() } }

    private func updateFilter(_ change: (inout VisibilityFilter) -> Void) {
        change(&filter)
        defaults.set(filter.storedValue, forKey: Self.hiddenCalendarsKey)
        filterChanged()
    }

    /// A calendar or category was switched: its lines leave every day at once and the rows close up,
    /// with the system's default spring (a crossfade under Reduce Motion).
    private func filterChanged() {
        withAnimation(Motion.filterChange(reduceMotion: Motion.reduceMotion)) {
            filterRevision += 1
            refresh()
        }
        search.filterChanged()
        publishSnapshot()
    }

    // MARK: - Navigation

    func step(by count: Int) {
        focusedDate = Period.step(mode, from: focusedDate, by: count, calendar: calendar)
        recentre()
    }

    func goToToday() {
        focusedDate = fixedNow ?? Date()
        todayRequests += 1
        recentre()
    }

    /// Switches the view. When today is in the period on screen, the new view shows today.
    func setMode(_ newMode: ViewMode) {
        guard newMode != mode else { return }
        if let loadedInterval, loadedInterval.start <= today, today < loadedInterval.end {
            focusedDate = fixedNow ?? today
        }
        mode = newMode
        defaults.set(newMode.rawValue, forKey: Self.viewModeKey)
        recentre()
    }

    /// Opens the day view on `day`.
    func show(day: Date) {
        focusedDate = calendar.startOfDay(for: day)
        mode = .day
        defaults.set(ViewMode.day.rawValue, forKey: Self.viewModeKey)
        recentre()
    }

    /// Navigation: the month window is centred on the focused month again and the view scrolls there.
    private func recentre() {
        monthWindow = MonthLayout.window(around: focusedDate, radius: Self.monthRadius, calendar: calendar)
        windowCenter = focusedDate
        windowRevision += 1
        refresh()
    }

    /// The month view scrolled: the month owning most of the viewport becomes the period on screen
    /// (title, dimming, Today, back and forward), without moving the window under the user's finger.
    func scrolled(toMonth monthStart: Date) {
        guard mode == .month,
              calendar.dateInterval(of: .month, for: focusedDate)?.start != monthStart else { return }
        focusedDate = monthStart
        update(\.loadedInterval, to: Period.interval(.month, containing: monthStart, calendar: calendar))
    }

    /// The current instant: frozen in demo mode, `clock` otherwise.
    func now(_ clock: Date) -> Date { fixedNow ?? clock }

    /// Changes whenever a view should scroll back to its opening position (today's week, the current hour).
    var scrollKey: String {
        let start = mode == .month ? windowCenter : (loadedInterval?.start ?? focusedDate)
        return "\(mode.rawValue)-\(start.timeIntervalSinceReferenceDate)-\(todayRequests)-\(windowRevision)"
    }

    // MARK: - Search results

    /// Shows the event's day and opens its detail there; an event the filter hides opens as a sheet.
    func open(_ event: EventInfo) {
        show(day: event.start)
        if isVisible(event) {
            // Mac: marked too, so it is still findable in the day once its detail closes.
            select(event.key)
            detailRequest = DetailRequest(key: event.key)
        } else {
            detachedDetail = DetachedDetail(event: event)
        }
    }

    // MARK: - Links from widgets

    /// A URL the app was asked to open (`onOpenURL`; in demo mode also `-demo-link`): a `daybook://` link opens
    /// as `open(_ link:)` says, anything else is ignored.
    func open(url: URL) {
        guard let link = DaybookLink(url: url) else { return }
        open(link)
    }

    /// A tap on a widget (spec 5.5): the event's detail when the event is still there and shown right now,
    /// otherwise only its day; a day link opens that day. Never a hidden event, not even as a detached sheet.
    func open(_ link: DaybookLink) {
        switch LinkTarget.resolve(link, candidates: linkCandidates(for: link), calendar: calendar,
                                  isVisible: { self.isVisible($0) }) {
        case .event(let event): open(event)
        case .day(let day): show(day: day)
        case .nothing: break
        }
    }

    /// The events of the linked occurrence's day and the days either side, read now: the cache may not hold them
    /// (a cold launch, another month on screen).
    private func linkCandidates(for link: DaybookLink) -> [EventInfo] {
        guard case .event(let key) = link, store.access == .granted else { return [] }
        let day = calendar.startOfDay(for: key.occurrenceStart)
        guard let start = calendar.date(byAdding: .day, value: -1, to: day),
              let end = calendar.date(byAdding: .day, value: 2, to: day) else { return [] }
        return store.events(in: DateInterval(start: start, end: end), calendarIDs: Set(store.calendars().map(\.id)))
    }

    /// Everything planned on `day`, all-day and multi-day events first. Covers the days on screen.
    func events(on day: Date) -> [EventInfo] {
        if let column = gridDays.firstIndex(of: day) {
            let spans = allDaySegments
                .filter { $0.startColumn <= column && column <= $0.endColumn }
                .sorted { $0.lane < $1.lane }
                .map(\.event)
            let timed = column < placements.count ? placements[column].map(\.event) : []
            return spans + timed.sorted { ($0.start, $0.title) < ($1.start, $1.title) }
        }
        for week in weeks {
            guard let column = week.days.firstIndex(where: { $0.date == day }) else { continue }
            let spans = week.spans
                .filter { $0.startColumn <= column && column <= $0.endColumn }
                .sorted { $0.lane < $1.lane }
                .map(\.event)
            return spans + week.days[column].timed
        }
        return []
    }
}

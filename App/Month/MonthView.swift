import DaybookCore
import SwiftUI

/// The month: a weekday header over one continuous column of weeks of unequal height that never hide
/// an event. The column holds the focused month and three months either side; scrolling carries on
/// into them, and the title and the dimmed day numbers follow the month that owns most of the viewport.
/// Events are never dimmed for their month; only a passed event steps back.
/// Back, Today and forward re-centre the window.
struct MonthView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedDay: SelectedDay?
    /// The week at the top of the viewport; setting it scrolls there.
    @State private var topWeek: Date?
    /// The user is dragging or the scroll is coasting: only then does the title follow the scroll.
    @State private var userScrolls = false
    /// The weeks on screen, as the scroll view reports them; the title follows the month owning most of them.
    @State private var visibleWeeks: [Date] = []
    @State private var viewport: CGFloat = 0
    /// Opened on today's week (launch, "Dnes", back from the week or day): until the user scrolls, the
    /// title stays on today's month and the next month, which fills the rest of the screen, has its day
    /// numbers in full ink.
    @State private var anchoredOnToday = false
    /// The week the view opened on, kept apart from `topWeek` (which the scroll view rewrites as rows above
    /// change height): until the user scrolls, every later layout change scrolls back to it.
    @State private var anchor = ScrollAnchor<Date>()
    /// The scroll view's content height, part of the layout the anchor watches.
    @State private var contentHeight: CGFloat = 0

    @ScaledMetric(relativeTo: .caption) private var rowHeight: CGFloat = 17
    @ScaledMetric(relativeTo: .caption) private var numberHeight: CGFloat = 28

    private var compact: Bool { sizeClass == .compact }

    /// A finger's long press on a day creates an event there: on a touch screen only. The Mac (and the
    /// iPad app on a Mac) double-clicks instead, and keeps the right-click menu.
    private var holdCreatesEvent: Bool {
        #if os(iOS)
        !ProcessInfo.processInfo.isiOSAppOnMac
        #else
        false
        #endif
    }

    private var weekdaySymbols: [String] {
        let symbols = model.calendar.shortStandaloneWeekdaySymbols
        let first = model.calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// The days whose numbers are drawn in full ink: the month on screen; while anchored on today, also the month after it,
    /// since the weeks ahead are what the view opened to show.
    private var shownMonth: DateInterval? {
        guard let month = model.calendar.dateInterval(of: .month, for: model.focusedDate) else { return nil }
        guard anchoredOnToday, let next = model.calendar.dateInterval(of: .month, for: month.end) else { return month }
        return DateInterval(start: month.start, end: next.end)
    }

    var body: some View {
        GeometryReader { outer in
            // Below this column width a time and a readable title no longer fit on one row.
            let dense = outer.size.width / 7 < 130
            if dense && dynamicTypeSize.isAccessibilitySize {
                AgendaView(days: monthDays, color: color(for:))
            } else {
                VStack(spacing: 0) {
                    weekdayHeader
                    GeometryReader { proxy in
                        grid(viewport: proxy.size.height, dense: dense)
                    }
                }
            }
        }
        .background(Theme.ground)
        .foregroundStyle(Theme.ink)
        .sheet(item: $selectedDay) { day in
            NavigationStack { DayListView(day: day.date) }
                .environment(model)
                .environment(model.categoryModel)
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.rail)
        }
        #if DEBUG
        .onAppear {
            if model.stagedScreens.contains("day") { selectedDay = SelectedDay(date: model.today) }
        }
        #endif
    }

    /// The days of the month the window is centred on, for the agenda at accessibility sizes.
    private var monthDays: [Date] {
        model.weeks.flatMap(\.days).filter(\.isInMonth).map(\.date)
    }

    /// The weeks covering the month the window is centred on.
    private var centreWeekIDs: Set<Date> {
        Set(MonthLayout.weeks(containing: model.windowCenter, calendar: model.calendar).compactMap(\.first))
    }

    /// Every week gets the height its fullest day needs. When the centred month needs less than the
    /// viewport, the spare height is shared in proportion to need, so busy weeks stay the tall ones and
    /// the month fills the screen; its neighbours are scaled alike so the column reads as one.
    private func heights(viewport: CGFloat, metrics: WeekMetrics) -> [CGFloat] {
        let needed = model.weeks.map(metrics.contentHeight(for:))
        let centre = centreWeekIDs
        let total = zip(model.weeks, needed).filter { centre.contains($0.0.id) }.map(\.1).reduce(0, +)
        guard total > 0, viewport > total else { return needed }
        let scale = viewport / total
        return needed.map { $0 * scale }
    }

    /// The week the month opens on, on every platform: today's week at the top when the centred month is
    /// today's, so the weeks ahead fill the screen; another month's first week otherwise.
    private var openingWeek: Date? {
        MonthLayout.openingWeek(month: model.windowCenter, today: model.today, calendar: model.calendar)
    }

    private func grid(viewport: CGFloat, dense: Bool) -> some View {
        let metrics = WeekMetrics(rowHeight: rowHeight, numberHeight: numberHeight)
        let rowHeights = heights(viewport: viewport, metrics: metrics)
        let rows = Array(zip(model.weeks, rowHeights))
        let month = shownMonth
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(rows, id: \.0.id) { week, height in
                    WeekRowView(week: week, today: model.today, calendar: model.calendar,
                                metrics: metrics, compact: dense, color: color(for:), month: month,
                                // iPhone: a tap on a day opens the day sheet. Mac and iPad: the day number opens the day view.
                                onSelectDay: compact ? { selectedDay = SelectedDay(date: $0) } : nil,
                                onOpenDay: compact ? nil : { model.show(day: $0) },
                                // Mac and iPad: double-click on empty space creates an event that day; its
                                // context menu offers a timed or an all-day one.
                                onCreateEvent: compact ? nil : { model.beginNewEvent(onDay: $0) },
                                onCreateAllDayEvent: compact ? nil : { model.beginNewAllDayEvent(onDay: $0) },
                                // iPhone and iPad: pressing and holding a day's empty space creates an event that day.
                                onHoldDay: holdCreatesEvent ? { model.beginNewEvent(onDay: $0) } : nil,
                                eventsOpenDetail: !compact)
                        .frame(height: height)
                        .id(week.id)
                }
            }
            .scrollTargetLayout()
            // Reduce Motion: a calendar switched off crossfades the month instead of closing rows up.
            .modifier(CrossfadeOnFilter())
        }
        .onAppear { self.viewport = viewport }
        .onChange(of: viewport) {
            self.viewport = viewport
            realignTopWeek()
        }
        // The rail opening or closing changes the column under the scroll: keep the top week at the top.
        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded() } action: { _ in realignTopWeek() }
        // The layout under the scroll: row heights (events arriving, calendars switched in), the viewport,
        // and the content height as the lazy rows come in. While anchored, each change scrolls back to the
        // opening week. Scrolling changes none of these, so it cannot set itself off.
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height.rounded() } action: { _, height in
            contentHeight = height
        }
        .onChange(of: Self.signature(heights: rowHeights, viewport: viewport, content: contentHeight), initial: true) {
            _, signature in
            guard !userScrolls, let week = anchor.layoutChanged(signature) else { return }
            scroll(to: week)
        }
        // The scroll view left the anchor (estimated heights of rows not laid out yet): back, a few times.
        .onChange(of: topWeek) { _, top in
            guard !userScrolls, let week = anchor.reported(top: top) else { return }
            scroll(to: week)
        }
        .scrollPosition(id: $topWeek, anchor: .top)
        .onScrollPhaseChange { _, phase in
            userScrolls = phase == .interacting || phase == .decelerating
            // The user takes over: the title and the ink follow what they scroll to.
            if phase == .interacting {
                anchoredOnToday = false
                anchor.release()
            }
            // The scroll came to rest: the month on screen settles with it.
            if phase == .idle { followTitle(heights: rowHeights) }
        }
        // The weeks at least half on screen, as the scroll view itself reports them.
        .onScrollTargetVisibilityChange(idType: Date.self, threshold: 0.5) { ids in
            visibleWeeks = ids
            if userScrolls { followTitle(heights: rowHeights) }
        }
        .task(id: model.scrollKey) {
            // The key changes with every "Dnes", so it scrolls back even when the week is already the target.
            let week = openingWeek
            // Kept until the user scrolls: events loading later (real calendars take seconds), calendars
            // switched in and resizing all scroll back to it (see the layout signature above).
            anchor.anchor(on: week)
            if let week { scroll(to: week) }
            anchoredOnToday = week != nil && model.calendar.isDate(model.windowCenter, equalTo: model.today,
                                                                  toGranularity: .month)
            #if DEBUG
            if model.stagedScreens.contains("scrolled") { await stageScroll() }
            if model.stagedScreens.contains("scrolled-end") { await stageScrollToEnd() }
            #endif
        }
    }

    /// Scrolls `week` to the top, also when the binding already holds it (after the scroll view drifted).
    private func scroll(to week: Date) {
        Task { @MainActor in
            topWeek = nil
            await Task.yield()
            topWeek = week
        }
    }

    /// The layout under the scroll view, in whole points: what the anchor re-scrolls on.
    static func signature(heights: [CGFloat], viewport: CGFloat, content: CGFloat) -> Int {
        var hasher = Hasher()
        heights.forEach { hasher.combine(Int($0.rounded())) }
        hasher.combine(Int(viewport.rounded()))
        hasher.combine(Int(content.rounded()))
        return hasher.finalize()
    }

    /// After the column changes size the scroll keeps its offset in points, which leaves the top week
    /// a few points cut off; scrolling to it again puts its day numbers back at the top. While anchored,
    /// the anchor's week; otherwise the week the user left at the top.
    private func realignTopWeek() {
        guard !userScrolls, let week = anchor.target ?? topWeek else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            topWeek = nil
            await Task.yield()
            topWeek = week
        }
    }

    /// Makes the month that owns most of the visible weeks the month on screen.
    /// While anchored on today the title stays on today's month.
    private func followTitle(heights: [CGFloat]) {
        guard !anchoredOnToday else { return }
        let visible = Set(visibleWeeks)
        guard let owner = Self.owner(weeks: model.weeks.filter { visible.contains($0.id) },
                                     heights: zip(model.weeks, heights).filter { visible.contains($0.0.id) }.map(\.1),
                                     calendar: model.calendar) else { return }
        model.scrolled(toMonth: owner)
    }

    /// The month whose weeks take the most height among `weeks` (the ones on screen); a week belongs to
    /// the month of its middle day.
    static func owner(weeks: [WeekLayout], heights: [CGFloat], calendar: Calendar) -> Date? {
        var shares: [Date: CGFloat] = [:]
        for (week, height) in zip(weeks, heights) {
            if let month = MonthLayout.owner(of: week.days.map(\.date), calendar: calendar) {
                shares[month, default: 0] += height
            }
        }
        return shares.max { $0.value < $1.value }?.key
    }

    #if DEBUG
    /// Debug staging: scrolls down across the month's end, as a user would, so the capture shows the
    /// title and the dimmed day numbers following the month that now owns the screen.
    private func stageScroll() async {
        // After the events have filled in, so the rows have their real heights.
        try? await Task.sleep(for: .milliseconds(1500))
        anchoredOnToday = false
        anchor.release()
        guard let next = model.calendar.date(byAdding: .month, value: 1, to: model.windowCenter),
              let nextStart = model.calendar.dateInterval(of: .month, for: next)?.start,
              let index = model.weeks.firstIndex(where: { $0.days.contains { $0.date == nextStart } }) else { return }
        // The week before the one holding the 1st at the top: the old month's last week, then the new month.
        withAnimation { topWeek = model.weeks[max(0, index - 1)].id }
        try? await Task.sleep(for: .milliseconds(900))
        let metrics = WeekMetrics(rowHeight: rowHeight, numberHeight: numberHeight)
        followTitle(heights: heights(viewport: viewport, metrics: metrics))
    }
    #endif

    #if DEBUG
    /// Debug staging: scrolls to the last week of the window, as far as a user can go.
    private func stageScrollToEnd() async {
        try? await Task.sleep(for: .milliseconds(1500))
        anchoredOnToday = false
        anchor.release()
        guard let start = model.weeks.firstIndex(where: { $0.id == topWeek }) else { return }
        // A month at a time, as a hand would scroll, so the weeks on screen are reported along the way.
        for index in stride(from: start + 4, through: model.weeks.count - 1 + 4, by: 4) {
            withAnimation { topWeek = model.weeks[min(index, model.weeks.count - 1)].id }
            try? await Task.sleep(for: .milliseconds(450))
        }
        try? await Task.sleep(for: .milliseconds(900))
        let metrics = WeekMetrics(rowHeight: rowHeight, numberHeight: numberHeight)
        followTitle(heights: heights(viewport: viewport, metrics: metrics))
    }
    #endif

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.leading, compact ? 3 : 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
        .accessibilityHidden(true)
    }

    private func color(for calendarID: String) -> ThemeColor {
        Theme.line(model.color(of: calendarID))
    }
}

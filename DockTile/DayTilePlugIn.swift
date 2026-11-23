import AppKit

/// Daybook's Dock tile while the app is not running, as Calendar's: the Dock loads this plug-in
/// (Contents/PlugIns/DaybookDockTile.docktileplugin, named by `NSDockTilePlugIn` in the app's Info.plist) for the
/// app kept in the Dock and draws the same tile the running app sets (DayIcon), redrawn when the day changes.
@objc(DaybookDayTilePlugIn)
final class DayTilePlugIn: NSObject, NSDockTilePlugIn {
    private var dockTile: NSDockTile?
    private var day: Int?

    func setDockTile(_ dockTile: NSDockTile?) {
        self.dockTile = dockTile
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        guard dockTile != nil else { return }
        day = nil
        update()
        // As in MacAppDelegate: midnight, clock, time zone, locale, and waking.
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange,
                     NSLocale.currentLocaleDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(update), name: name, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(update),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
    }

    @objc private func update() {
        DispatchQueue.main.async { [self] in
            guard let dockTile else { return }
            let today = DayIcon.day()
            guard today != day else { return }
            day = today
            let view = NSImageView(frame: NSRect(origin: .zero, size: dockTile.size))
            view.imageScaling = .scaleProportionallyUpOrDown
            view.image = DayIcon.image(day: today)
            dockTile.contentView = view
            dockTile.display()
        }
    }
}

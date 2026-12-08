import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The world's motion: the platform's own, and nothing that moves under Reduce Motion.
enum Motion {
    /// Re-laying-out after a calendar or category is switched on or off: the system's default spring,
    /// which the rows close up with. Under Reduce Motion the content crossfades instead (see `crossfadeID`).
    static func filterChange(reduceMotion: Bool) -> Animation {
        reduceMotion ? .default : .spring
    }

    /// Whether the system asks for less motion right now, for code outside a view.
    @MainActor static var reduceMotion: Bool {
        #if canImport(UIKit)
        UIAccessibility.isReduceMotionEnabled
        #else
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #endif
    }
}

import Foundation
import Testing

/// The alert planner reads only events whose identifier stays the same from read to read (an alert's identifier
/// and its tap's link are made from it).
@Suite struct EventKitEventsTests {
    @Test func theExternalIDComesFirstThenEventKitsOwn() {
        #expect(EventKitEvents.stableID(external: "ext", local: "loc") == "ext")
        #expect(EventKitEvents.stableID(external: nil, local: "loc") == "loc")
    }

    @Test func anEventWithoutAnyIdentifierHasNoStableOne() {
        #expect(EventKitEvents.stableID(external: nil, local: nil) == nil)
        #expect(EventKitEvents.stableID(external: nil, local: "") == nil)
        #expect(EventKitEvents.stableID(external: "", local: "loc") == nil)
    }
}

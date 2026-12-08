# Daybook M6: Shared Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The rule that decides which events show lives in one value type, `VisibilityRule`, in `DaybookCore`. The app's calendar views and search use it, with no change in behaviour. The app writes the rule's inputs, plus what a widget needs for drawing (categories, colour theme), as a versioned JSON snapshot into the App Group container, after every change of any input. Reading the snapshot gives either a valid snapshot or "unknown", never an empty rule. Demo mode writes nothing. M7 (widgets) and M8 (alerts) build on these interfaces.

**Architecture:** Pure logic and file format in `Packages/DaybookCore/Sources/DaybookCore/Visibility/`: `VisibilityRule` (built from `VisibilityFilter`, `CategoryFilter`, the categories marked hidden, `CategoryAssignments` and the category order, and the called-off switch), its explicit `Codable` form, `VisibilitySnapshot` (version, rule, categories, theme), `SnapshotReading` (`.valid` or `.unknown`) and `VisibilitySnapshotFile` (atomic write, safe read). The eye's temporary reveal is not part of the rule: it exists only as an argument of the app's own calls (`revealingHiddenCategories:`), so nothing that is written out can carry it. In the app, `App/System/AppGroup.swift` reads the group identifier from Info.plist (build setting `DAYBOOK_APP_GROUP`), `App/System/VisibilitySnapshotWriter.swift` writes a snapshot when it differs from the last one written, and `AppModel` builds the rule (`visibilityRule`) and publishes it from every place an input changes. A debug-only `-probe-app-group` launch argument checks, on a signed Mac build, that the sandboxed app really opens the group container.

**Tech Stack:** Swift (language mode 5), SwiftUI, Foundation `JSONEncoder`/`JSONDecoder`, Swift Testing, XcodeGen, Xcode 26, iOS 26, macOS 26, App Groups.

**Spec:** `docs/superpowers/specs/2026-12-08-widgets-and-alerts-design.md`, sections 3, 4 and the M6 part of 7. This plan is milestone M6 of section 8.

**Scope notes for M6:**
- Nothing visible changes for the user. The calendar views, the eye, search and "Hledat i ve vypnutých" behave exactly as before; Task 3 proves it on the demo data.
- `VisibilityRule` inputs: switched-off calendars (`hiddenCalendarIDs`), the sidebar's category filter including "Bez kategorie" (`categoryFilter`), the categories marked hidden (`Category.isHidden`, synced through SwiftData), "Nezobrazovat zrušené schůzky" (`hidesCanceledEvents`), the assignments and the category order (which resolves older data with several categories on one event).
- The rule's categories marked hidden always conceal. The bar's eye (`AppModel.revealsHiddenCategories`) is applied only by the app's own calls `isVisible(_:revealingHiddenCategories:)` and `visibleEvents(_:revealingHiddenCategories:)`. `VisibilityRule` has no stored property for it and no way to drop the marked categories, so a snapshot can never carry the reveal (spec 3.2).
- Search keeps its deliberate deviation (spec 3.1), built from the same rule: called-off meetings are hidden when the preference is on, whatever "Hledat i ve vypnutých" says; the categories marked hidden are not applied; "Hledat i ve vypnutých" drops the calendar and category switches. This is exactly what `SearchModel` does today.
- The snapshot (`visibility.json`, format version 1) carries the rule, the categories (`Category`, with colour, symbol, `overridesCalendarColor`, name and prefixes) and the colour theme as its raw value. An unknown theme name reads as the default theme; it does not make the snapshot unknown. The appearance choice (system, light, dark) is not shared: a widget follows the system appearance.
- Reading: the file missing, unreadable, malformed, missing any key or with another version gives `.unknown(reason)`. There is no initialiser that makes a rule from nothing, and no reader falls back to one.
- Writing: atomically (`Data.write(options: .atomic)`), on the main thread, only when the snapshot differs from the last one written in this launch (so the first publish after launch always writes). A failed write is logged (`Logger`, subsystem `app.trim.daybook`, category `snapshot`) and retried at the next change; it never shows an alert.
- Publish points: launch (end of `AppModel.init`), every calendar switch, the category filter, the called-off switch, every category or assignment change made here (all of them go through `CategoryModel.onChange` → `filterChanged()`), changes arriving from iCloud (the category store's change stream), and the colour theme (the Settings picker). The category watcher moves from `start()` into `init`, so a background launch by a CloudKit push, which builds the model but may never run the root view's `.task`, still publishes.
- Demo mode (`-demo`) never writes: `AppModel` takes the writer as an optional init parameter that defaults to `nil`, and only the non-demo branch of `DaybookApp.init` passes one.
- App Group: `group.app.trim.daybook` on both platforms through the build setting `DAYBOOK_APP_GROUP`, used by both entitlements files and by the Info.plist key `DaybookAppGroup`. If the Mac cannot open that container (Task 1), the Mac gets `XZR6HSC88P.app.trim.daybook` through `DAYBOOK_APP_GROUP[sdk=macosx*]`. The unsigned local Mac build (`scripts/build-local-mac.sh`) empties the setting and so writes no snapshot. The extension's own access is checked in M7, when it exists.
- Not in M6: the widget extension, reading the snapshot anywhere in the app, alerts, `EventInfo` alarms, `PRODUCT.md`.

**Conventions:** as in the M1 plan. Work on a new branch `m6-shared-foundation` made from `m5-search-polish` (whose tree was clean when this plan was written; if it is not, stop and ask the orchestrator before branching). Stage only the files a task names, never `git add -A`. Commit messages: one plain English sentence in the imperative, no prefix, as in `git log`. Package tests: `swift test --package-path Packages/DaybookCore` (one suite: append `--filter VisibilityRuleTests`). App tests: `xcodebuild test -project Daybook.xcodeproj -scheme Daybook -destination 'platform=macOS' -derivedDataPath .build/xcode -only-testing:DaybookAppTests`. Builds: `xcodegen generate` (it is at `/opt/homebrew/bin/xcodegen` if not on `PATH`), then `xcodebuild -project Daybook.xcodeproj -scheme Daybook -derivedDataPath .build/xcode -quiet build` with `-destination 'platform=macOS'` and `-destination 'generic/platform=iOS Simulator'`, and `-configuration Release` for the Release builds. If a signed Mac build fails with a provisioning or `application-groups` error after Task 1, add `-allowProvisioningUpdates` once. Never quit or kill a running Daybook process: the user may have their own open (`pgrep -x Daybook` shows it).

**Order and dependencies:** run the tasks one after another in this order. Task 1 has a part the user may have to do (marked **USER**); nothing else waits for that part: Tasks 2 to 9 need only Task 1 Part A. Task 10 checks the Mac only if Task 1 Part B succeeded.

| Task | Depends on |
|---|---|
| 1. App Group identifier and the Mac probe | nothing (Part C: the user) |
| 2. `VisibilityRule` | nothing |
| 3. Same results as the current logic, on the demo data | 2 |
| 4. Search's deviation from the same parts | 2, 3 |
| 5. The rule's file format | 2 |
| 6. Snapshot, reading result and file | 5 |
| 7. `AppModel` and `SearchModel` use the rule | 2, 4 |
| 8. Snapshot writer | 1 Part A, 6 |
| 9. Publishing from the app | 7, 8 |
| 10. Verification | all; the Mac part needs 1 Part B |

---

## File Structure

| Path | Responsibility |
|---|---|
| `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilityRule.swift` | The rule: inputs, `isVisible`, `visibleEvents`, the reveal as an argument only, search candidates |
| `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilityRule+Codable.swift` | The rule's explicit JSON keys, strict decoding |
| `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilitySnapshot.swift` | `VisibilitySnapshot`, `SnapshotReading`, `UnknownSnapshot`, encoding and reading data |
| `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilitySnapshotFile.swift` | `visibility.json` in a folder: atomic write, read that never throws |
| `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilityRuleTests.swift` | Each input, combinations, reveal, `isVisible` against `visibleEvents` |
| `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilityRuleParityTests.swift` | Same results as the current composition on the demo data, calendar views and search |
| `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilitySnapshotTests.swift` | Round trip, keys, missing, corrupt, unknown version, file |
| `App/System/AppGroup.swift` | The group identifier from Info.plist, its container |
| `App/System/AppGroupProbe.swift` | Debug only: `-probe-app-group` writes, reads back and deletes a file in the container, then quits |
| `App/System/VisibilitySnapshotWriter.swift` | Writes a snapshot when it changed; logs failures |
| `AppTests/VisibilitySnapshotWriterTests.swift`, `AppTests/AppGroupTests.swift` | The writer on a temporary folder; reading the identifier |
| `App/AppModel.swift` | `visibilityRule`, both visibility places through it, publishing, category watcher from `init` |
| `App/Search/SearchModel.swift` | Candidates and `filterHidesSomething` through the rule |
| `App/Settings/SettingsView.swift` | Tells the model the theme changed |
| `App/DaybookApp.swift` | Probe argument; the writer for the non-demo model only |
| `App/DaybookCloud-iOS.entitlements`, `App/DaybookCloud-macOS.entitlements` | `com.apple.security.application-groups` |
| `project.yml` | `DAYBOOK_APP_GROUP`, Info.plist key, app test sources |
| `scripts/build-local-mac.sh` | Empties `DAYBOOK_APP_GROUP` for the unsigned build |

---

### Task 1: App Group identifier and the Mac probe

Depends on: nothing. Part A needs no Apple account. Part B needs the Apple Developer account signed in to Xcode on this Mac (it was on 2026-12-02). Part C is for the user and only if Part B fails.

**Files:**
- Create: `App/System/AppGroup.swift`, `App/System/AppGroupProbe.swift`, `AppTests/AppGroupTests.swift`
- Modify: `project.yml`, `App/DaybookApp.swift`, `scripts/build-local-mac.sh`, then (Part B) `App/DaybookCloud-iOS.entitlements`, `App/DaybookCloud-macOS.entitlements`

#### Part A: identifier, probe (no account needed)

- [ ] **Step 1: Write the failing test** `AppTests/AppGroupTests.swift`:

```swift
import Foundation
import Testing

@Suite struct AppGroupTests {
    @Test func readsTheIdentifierFromInfo() {
        #expect(AppGroup.identifier(info: ["DaybookAppGroup": "group.app.trim.daybook"]) == "group.app.trim.daybook")
    }

    @Test func emptyMissingOrUnexpandedMeansNone() {
        #expect(AppGroup.identifier(info: [:]) == nil)
        #expect(AppGroup.identifier(info: ["DaybookAppGroup": ""]) == nil)
        #expect(AppGroup.identifier(info: ["DaybookAppGroup": "  "]) == nil)
        #expect(AppGroup.identifier(info: ["DaybookAppGroup": "$(DAYBOOK_APP_GROUP)"]) == nil)
    }
}
```

In `project.yml`, add `- path: App/System/AppGroup.swift` to `targets.DaybookAppTests.sources`.

- [ ] **Step 2: Run** `xcodegen generate && xcodebuild test -project Daybook.xcodeproj -scheme Daybook -destination 'platform=macOS' -derivedDataPath .build/xcode -only-testing:DaybookAppTests`. Expected: build fails, `cannot find 'AppGroup' in scope` (or the file in `sources` is missing).

- [ ] **Step 3: Implement** `App/System/AppGroup.swift`:

```swift
import Foundation

/// The App Group the app shares with its widgets (M7): the visibility snapshot lives in its container.
/// The identifier comes from the Info.plist key `DaybookAppGroup`, set from the build setting
/// `DAYBOOK_APP_GROUP`; empty in the unsigned local Mac build, which then shares nothing.
enum AppGroup {
    static let infoKey = "DaybookAppGroup"

    /// The group's identifier, or `nil` when this build names none.
    static func identifier(info: [String: Any] = Bundle.main.infoDictionary ?? [:]) -> String? {
        guard let value = (info[infoKey] as? String)?.trimmingCharacters(in: .whitespaces),
              !value.isEmpty, !value.hasPrefix("$(") else { return nil }
        return value
    }

    /// The group's container, or `nil` when this build names no group or the system gives no container.
    static func containerURL(info: [String: Any] = Bundle.main.infoDictionary ?? [:]) -> URL? {
        identifier(info: info).flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }
    }
}
```

In `project.yml`, under `targets.Daybook.info.properties` add (next to `DaybookCloudKitContainer`):

```yaml
        # The App Group shared with the widgets (M7); empty in the unsigned local Mac build.
        DaybookAppGroup: $(DAYBOOK_APP_GROUP)
```

and under `targets.Daybook.settings.base` add (after the CloudKit settings):

```yaml
        # The App Group for the visibility snapshot (docs/superpowers/plans/2026-12-08-m6-shared-foundation.md,
        # Task 1). Registered for the app id app.trim.daybook; on the Mac the team-prefixed form
        # XZR6HSC88P.app.trim.daybook is the fallback, set with "DAYBOOK_APP_GROUP[sdk=macosx*]".
        DAYBOOK_APP_GROUP: group.app.trim.daybook
```

In `scripts/build-local-mac.sh`, append ` DAYBOOK_APP_GROUP=` to the `xcodebuild` line after `DAYBOOK_CLOUDKIT_CONTAINER=` (inside the same command, before `|| exit 1`).

- [ ] **Step 4: Run** the app tests again. Expected: `AppGroupTests` pass, the existing `SwiftDataCategoryStoreTests` and `CloudStoreNameTests` still pass.

- [ ] **Step 5: Write the probe** `App/System/AppGroupProbe.swift`:

```swift
#if DEBUG
import Foundation
import OSLog

/// Debug only: `-probe-app-group` checks that this signed build opens its App Group container: it writes a
/// file there atomically, reads it back, deletes it, prints the outcome and quits (0 worked, 1 failed,
/// 2 timed out). On macOS 15 and later a group the provisioning profile does not authorise makes the system
/// ask the user for access to "data from other apps" instead of answering; the timeout reports that case.
enum AppGroupProbe {
    static let argument = "-probe-app-group"
    private static let log = Logger(subsystem: "app.trim.daybook", category: "snapshot")

    private final class Outcome: @unchecked Sendable { var result: Result<URL, Error>? }
    private struct Failure: Error, CustomStringConvertible { let description: String }

    /// Runs and exits the process when the argument is present; returns otherwise.
    static func runIfRequested(_ arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(argument) else { return }
        guard let identifier = AppGroup.identifier() else {
            report("App group probe: this build names no group (DaybookAppGroup is empty)", failed: true)
            exit(1)
        }
        let outcome = Outcome()
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            outcome.result = Result { try probe(identifier) }
            done.signal()
        }
        guard done.wait(timeout: .now() + 20) == .success else {
            report("App group probe: \(identifier) timed out after 20 s; macOS is probably asking for access "
                   + "(the provisioning profile does not authorise the group)", failed: true)
            exit(2)
        }
        switch outcome.result {
        case .success(let folder):
            report("App group probe: \(identifier) wrote, read back and deleted a file in \(folder.path)")
            exit(0)
        case .failure(let error):
            report("App group probe: \(identifier) failed: \(error)", failed: true)
            exit(1)
        case nil:
            exit(1)
        }
    }

    private static func probe(_ identifier: String) throws -> URL {
        guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
            throw Failure(description: "the system gives no container (the entitlement is missing)")
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "probe-\(UUID().uuidString).txt")
        let written = Data("Daybook probe \(Date())".utf8)
        try written.write(to: file, options: .atomic)
        let read = try Data(contentsOf: file)
        try FileManager.default.removeItem(at: file)
        guard read == written else { throw Failure(description: "read back different bytes") }
        return folder
    }

    private static func report(_ message: String, failed: Bool = false) {
        print(message)
        if failed { log.error("\(message, privacy: .public)") } else { log.notice("\(message, privacy: .public)") }
    }
}
#endif
```

In `App/DaybookApp.swift`, inside `init()`, in the first `#if DEBUG` block, add `AppGroupProbe.runIfRequested()` on the line after `CloudKitSchemaInitializer.runIfRequested()`.

- [ ] **Step 6: Build** both platforms, Debug (see Conventions). Expected: both succeed (no entitlement yet, so signing is unchanged).

- [ ] **Step 7: Commit** `project.yml`, `scripts/build-local-mac.sh`, `App/System/AppGroup.swift`, `App/System/AppGroupProbe.swift`, `App/DaybookApp.swift`, `AppTests/AppGroupTests.swift`: `Name the App Group in the build settings and add a probe for its container`.

#### Part B: entitlement and the probe on a signed Mac build

- [ ] **Step 8: Add the entitlement** to both `App/DaybookCloud-iOS.entitlements` and `App/DaybookCloud-macOS.entitlements`, inside `<dict>`, after the last existing key:

```xml
	<key>com.apple.security.application-groups</key>
	<array>
		<string>$(DAYBOOK_APP_GROUP)</string>
	</array>
```

Leave `App/Daybook.entitlements` (the unsigned build's) unchanged.

- [ ] **Step 9: Build signed for the Mac:** `sh scripts/build-mac-icloud.sh development`. It passes `-allowProvisioningUpdates`, so automatic signing may register the group and refresh the profile itself. Expected: the app path and `CloudKit environment: signed Development, Info.plist Development`. If it fails with a message about the account, the team, App Groups or the profile, go to Part C.

- [ ] **Step 10: Check the signature and the profile** (write the temporary files into the session scratchpad, shown as `$SCRATCH` here):

```sh
APP=.build/schema/Build/Products/Debug/Daybook.app
codesign -d --entitlements - --xml "$APP" > "$SCRATCH/entitlements.plist" 2>/dev/null
/usr/libexec/PlistBuddy -c "Print :com.apple.security.application-groups" "$SCRATCH/entitlements.plist"
security cms -D -i "$APP/Contents/embedded.provisionprofile" > "$SCRATCH/profile.plist"
/usr/libexec/PlistBuddy -c "Print :Entitlements:com.apple.security.application-groups" "$SCRATCH/profile.plist"
/usr/libexec/PlistBuddy -c "Print :DaybookAppGroup" "$APP/Contents/Info.plist"
```

Expected: the first two print an array containing `group.app.trim.daybook` (the profile may also list it with a wildcard form; the exact identifier must be covered), the third prints `group.app.trim.daybook`.

- [ ] **Step 11: Run the probe:** `"$APP/Contents/MacOS/Daybook" -probe-app-group; echo "exit $?"`. It quits by itself before any window or store opens, so it does not touch a Daybook the user has open. Expected: `App group probe: group.app.trim.daybook wrote, read back and deleted a file in /Users/…/Library/Group Containers/group.app.trim.daybook` and `exit 0`.

- [ ] **Step 12: If Step 10 shows the group missing from the profile, or Step 11 exits 1 or 2 — the team-prefixed fallback (spec 4.1).** In `project.yml`, under `targets.Daybook.settings.base`, after `DAYBOOK_APP_GROUP`, add:

```yaml
        "DAYBOOK_APP_GROUP[sdk=macosx*]": XZR6HSC88P.app.trim.daybook
```

Run Steps 9 to 11 again, expecting `XZR6HSC88P.app.trim.daybook` everywhere `group.app.trim.daybook` was expected. A team-prefixed group needs no registration on the Mac. If the fallback also fails, remove that line and go to Part C.

- [ ] **Step 13: Check the iOS signing** (registers the group for the iOS profile; no device needed): `xcodebuild -project Daybook.xcodeproj -scheme Daybook -destination 'generic/platform=iOS' -derivedDataPath .build/xcode -allowProvisioningUpdates -quiet build`. Expected: success. If it fails on App Groups or the profile, go to Part C for iOS; the Mac result stands.

- [ ] **Step 14: Build** both platforms, Debug, the normal way (Conventions). Expected: success.

- [ ] **Step 15: Commit** the two entitlements files (and `project.yml` if Step 12 changed it): `Give the app the App Group entitlement` (with Step 12: `Give the app the App Group entitlement, team-prefixed on the Mac`). Record in the commit body which identifier the Mac probe opened and the probe's output line.

- [ ] **If Part B cannot finish:** `git checkout -- App/DaybookCloud-iOS.entitlements App/DaybookCloud-macOS.entitlements project.yml` (only these, only if uncommitted), so every later build keeps signing as before, note the exact error message for the orchestrator, and continue with Task 2. The writer (Task 8) then finds no usable container and logs it; nothing else depends on Part B.

#### Part C: USER — only if Part B fails on registration or signing

These are done by the owner of the Apple Developer account (team XZR6HSC88P); an agent cannot sign in to the developer portal.

- [ ] **USER:** Xcode, Settings, Accounts: the account of team XZR6HSC88P is signed in and not marked as needing attention.
- [ ] **USER:** developer.apple.com, Certificates, Identifiers & Profiles, Identifiers, App Groups: register `group.app.trim.daybook` (description "Daybook") if it is not there.
- [ ] **USER:** Identifiers, App IDs, `app.trim.daybook`: turn on the App Groups capability, Configure, tick `group.app.trim.daybook`, Save. (The same app id serves iOS and macOS.)
- [ ] **USER:** tell the orchestrator; an agent then runs Part B again from Step 9. Xcode-managed profiles are refreshed by `-allowProvisioningUpdates`; no profile needs downloading by hand.
- [ ] **USER (later, at the next TestFlight upload):** the App Store distribution profiles are made at archive time by `scripts/release.sh`; if the upload complains about App Groups, the capability above is missing for that platform.

---

### Task 2: VisibilityRule

Depends on: nothing.

**Files:**
- Create: `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilityRule.swift`
- Test: `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilityRuleTests.swift`

- [ ] **Step 1: Write the failing tests** `VisibilityRuleTests.swift`:

```swift
import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct VisibilityRuleTests {
    private let meetings = Category(name: "Porady", symbol: "person.2", order: 0)
    private let children = Category(name: "Děti", symbol: "figure.and.child.holdinghands", order: 1, isHidden: true)
    private let health = Category(name: "Zdraví", symbol: "heart", order: 2)
    private var categories: [Category] { [meetings, children, health] }
    private let start = TestCalendar.date(2026, 11, 17, 9)

    private func event(_ id: String, calendar: String = "home", title: String? = nil,
                       status: EventStatus = .none) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: calendar, title: title ?? id,
                  start: start, end: start.addingTimeInterval(3600), isAllDay: false, status: status)
    }

    private var assignments: CategoryAssignments {
        CategoryAssignments([
            CategoryAssignment(categoryID: meetings.id, externalID: "standup", occurrenceStart: nil),
            CategoryAssignment(categoryID: children.id, externalID: "swim", occurrenceStart: nil),
            CategoryAssignment(categoryID: health.id, externalID: "run", occurrenceStart: nil),
            CategoryAssignment(categoryID: UUID(), externalID: "orphan", occurrenceStart: nil)
        ])
    }

    private func rule(calendars: VisibilityFilter = VisibilityFilter(), filter: CategoryFilter = CategoryFilter(),
                      categories: [Category]? = nil, hidesCanceled: Bool = false) -> VisibilityRule {
        VisibilityRule(calendars: calendars, categoryFilter: filter, categories: categories ?? self.categories,
                       assignments: assignments, hidesCanceled: hidesCanceled)
    }

    private var events: [EventInfo] {
        [event("standup"), event("swim"), event("run"), event("orphan"), event("free"),
         event("work", calendar: "work"),
         event("called-off", status: .canceled), event("prefixed", title: "Zrušeno: Call")]
    }

    private func visibleIDs(_ rule: VisibilityRule, revealing: Bool = false) -> [String] {
        rule.visibleEvents(events, revealingHiddenCategories: revealing).map(\.key.externalID)
    }

    @Test func withNothingSwitchedOffOnlyTheMarkedCategoryConceals() {
        #expect(visibleIDs(rule()) == ["standup", "run", "orphan", "free", "work", "called-off", "prefixed"])
    }

    @Test func aSwitchedOffCalendarHidesItsEvents() {
        #expect(!visibleIDs(rule(calendars: VisibilityFilter(hiddenIDs: ["work"]))).contains("work"))
    }

    @Test func aSwitchedOffCategoryHidesItsEvents() {
        #expect(visibleIDs(rule(filter: CategoryFilter(hiddenIDs: [meetings.id])))
                == ["run", "orphan", "free", "work", "called-off", "prefixed"])
    }

    @Test func uncategorizedOffHidesEventsWithoutACategoryAndThoseOfDeletedOnes() {
        #expect(visibleIDs(rule(filter: CategoryFilter(showsUncategorized: false))) == ["standup", "run"])
    }

    @Test func theCalledOffSwitchHidesStatusAndPrefix() {
        let ids = visibleIDs(rule(hidesCanceled: true))
        #expect(!ids.contains("called-off"))
        #expect(!ids.contains("prefixed"))
        #expect(ids.contains("free"))
    }

    @Test func aMarkedCategoryConcealsUnlessTheAppRevealsIt() {
        #expect(!rule().isVisible(event("swim")))
        #expect(rule().isVisible(event("swim"), revealingHiddenCategories: true))
        #expect(visibleIDs(rule(), revealing: true).contains("swim"))
    }

    @Test func revealingDoesNotOverrideTheSwitches() {
        let switchedOff = rule(filter: CategoryFilter(hiddenIDs: [children.id]))
        #expect(!switchedOff.isVisible(event("swim"), revealingHiddenCategories: true))
        let calendarOff = rule(calendars: VisibilityFilter(hiddenIDs: ["home"]))
        #expect(!calendarOff.isVisible(event("swim"), revealingHiddenCategories: true))
    }

    @Test func combinedInputsAllHaveToPass() {
        let combined = rule(calendars: VisibilityFilter(hiddenIDs: ["work"]),
                            filter: CategoryFilter(hiddenIDs: [health.id], showsUncategorized: false),
                            hidesCanceled: true)
        #expect(visibleIDs(combined) == ["standup"])
        #expect(visibleIDs(combined, revealing: true) == ["standup", "swim"])
    }

    @Test func theOrderResolvesOlderDataWithSeveralCategories() {
        let both = CategoryAssignments([
            CategoryAssignment(categoryID: health.id, externalID: "x", occurrenceStart: nil),
            CategoryAssignment(categoryID: children.id, externalID: "x", occurrenceStart: nil)
        ])
        let childrenFirst = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                           categories: [children, health], assignments: both, hidesCanceled: false)
        let healthFirst = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                         categories: [health, children], assignments: both, hidesCanceled: false)
        #expect(!childrenFirst.isVisible(event("x")))
        #expect(healthFirst.isVisible(event("x")))
        #expect(childrenFirst.categoryOrder == [children.id, health.id])
        #expect(childrenFirst.markedHiddenCategoryIDs == [children.id])
    }

    @Test func isVisibleAgreesWithVisibleEventsForEveryInput() {
        let rules = [rule(), rule(calendars: VisibilityFilter(hiddenIDs: ["work"])),
                     rule(filter: CategoryFilter(hiddenIDs: [meetings.id], showsUncategorized: false)),
                     rule(hidesCanceled: true), rule(categories: [meetings, health])]
        for rule in rules {
            for revealing in [false, true] {
                let listed = Set(rule.visibleEvents(events, revealingHiddenCategories: revealing).map(\.key))
                let single = Set(events.filter { rule.isVisible($0, revealingHiddenCategories: revealing) }.map(\.key))
                #expect(listed == single)
            }
            #expect(rule.visibleEvents(events).map(\.key) == events.filter { rule.isVisible($0) }.map(\.key))
        }
    }
}
```

- [ ] **Step 2: Run** `swift test --package-path Packages/DaybookCore --filter VisibilityRuleTests`. Expected: build fails, `cannot find 'VisibilityRule' in scope`.

- [ ] **Step 3: Implement** `Visibility/VisibilityRule.swift`:

```swift
import Foundation

/// Which events show: the one rule behind the calendar views, search (`searchCandidates`), and, through
/// the snapshot, the widgets and alerts. Its inputs are the switched-off calendars, the sidebar's category
/// filter with "Bez kategorie", the categories marked hidden, the called-off switch, and the assignments
/// with the category order that picks an event's one category.
///
/// The bar's eye is deliberately not an input. The categories marked hidden always conceal in the rule; only
/// the app's own calendar views reveal them, by passing `revealingHiddenCategories: true` to a call. No rule,
/// and so no snapshot written from one, can carry the reveal (spec 3.2).
public struct VisibilityRule: Equatable, Sendable {
    public let calendars: VisibilityFilter
    public let categoryFilter: CategoryFilter
    /// The categories marked hidden (`Category.isHidden`).
    public let markedHiddenCategoryIDs: Set<UUID>
    /// Every category id in sidebar order (`CategoryAssignments.categoryID(for:order:)`).
    public let categoryOrder: [UUID]
    public let assignments: CategoryAssignments
    /// "Nezobrazovat zrušené schůzky".
    public let hidesCanceled: Bool

    /// `categories` in sidebar order: the order and the marked ones come from them, so the two can never
    /// disagree with the categories the app shows.
    public init(calendars: VisibilityFilter, categoryFilter: CategoryFilter, categories: [Category],
                assignments: CategoryAssignments, hidesCanceled: Bool) {
        self.init(calendars: calendars, categoryFilter: categoryFilter,
                  markedHiddenCategoryIDs: Set(categories.filter(\.isHidden).map(\.id)),
                  categoryOrder: categories.map(\.id), assignments: assignments, hidesCanceled: hidesCanceled)
    }

    /// For decoding only.
    init(calendars: VisibilityFilter, categoryFilter: CategoryFilter, markedHiddenCategoryIDs: Set<UUID>,
         categoryOrder: [UUID], assignments: CategoryAssignments, hidesCanceled: Bool) {
        self.calendars = calendars
        self.categoryFilter = categoryFilter
        self.markedHiddenCategoryIDs = markedHiddenCategoryIDs
        self.categoryOrder = categoryOrder
        self.assignments = assignments
        self.hidesCanceled = hidesCanceled
    }

    /// The event's one category; `nil` for none, or for a category that no longer exists.
    public func categoryID(for event: EventInfo) -> UUID? {
        assignments.categoryID(for: event.key, order: categoryOrder)
    }

    /// Whether `event` shows outside the app: every input applies, the marked categories conceal.
    public func isVisible(_ event: EventInfo) -> Bool {
        isVisible(event, revealingHiddenCategories: false)
    }

    /// The app's calendar views: as `isVisible(_:)`, but the bar's eye may reveal the marked categories.
    public func isVisible(_ event: EventInfo, revealingHiddenCategories revealing: Bool) -> Bool {
        guard passesCanceled(event), calendars.isVisible(event.calendarID) else { return false }
        let concealing = !revealing && !markedHiddenCategoryIDs.isEmpty
        guard concealing || categoryFilter.isFiltering else { return true }
        let category = categoryID(for: event)
        if concealing, let category, markedHiddenCategoryIDs.contains(category) { return false }
        return passesSwitches(category: category)
    }

    /// `events` that show, in their order. Defined through `isVisible`.
    public func visibleEvents(_ events: [EventInfo]) -> [EventInfo] {
        events.filter { isVisible($0) }
    }

    /// The app's calendar views (see `isVisible(_:revealingHiddenCategories:)`).
    public func visibleEvents(_ events: [EventInfo], revealingHiddenCategories revealing: Bool) -> [EventInfo] {
        events.filter { isVisible($0, revealingHiddenCategories: revealing) }
    }

    // MARK: Parts

    /// Not a called-off meeting the user hides.
    func passesCanceled(_ event: EventInfo) -> Bool { !(hidesCanceled && event.isCanceled) }

    /// The sidebar's category switches pass an event whose one category is `category`.
    func passesSwitches(category: UUID?) -> Bool {
        !categoryFilter.isFiltering || categoryFilter.isVisible(categoryID: category)
    }
}
```

- [ ] **Step 4: Run** the suite again. Expected: all `VisibilityRuleTests` pass. Then the whole package: `swift test --package-path Packages/DaybookCore`. Expected: everything passes.

- [ ] **Step 5: Commit** both files: `Add the visibility rule`.

---

### Task 3: Same results as the current logic, on the demo data

Depends on: Task 2. This test pins today's behaviour before `AppModel` changes (Task 7). It is expected to pass at once; if it fails, the rule is wrong, not the reference.

**Files:**
- Create: `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilityRuleParityTests.swift`

- [ ] **Step 1: Write the test.** The two reference functions copy `AppModel.visibleEvents(in:)` (without the interval) and `AppModel.isVisible(_:)` as they are at the start of M6, with `categoryModel` replaced by its parts:

```swift
import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

/// `VisibilityRule` gives exactly what the app computed before it existed, on the demo month and its
/// neighbours, for every combination of inputs.
@Suite struct VisibilityRuleParityTests {
    struct Inputs {
        var calendars: VisibilityFilter
        var categoryFilter: CategoryFilter
        var categories: [Category]
        var hidesCanceled: Bool
        var revealed: Bool
    }

    static let calendar = TestCalendar.prague()
    static let month = TestCalendar.date(2026, 11, 17, 10)
    static let events = DemoData.events(month: month, radius: DemoData.monthRadius, calendar: calendar)
    static let assignments = CategoryAssignments(DemoData.categoryAssignments(month: month, calendar: calendar))

    /// Every combination: calendars (none off, Práce off), category filter (all, Porady off, "Bez kategorie"
    /// off, only Děti), Děti marked hidden or not, called-off hidden or not, the eye open or not.
    static var combinations: [Inputs] {
        let calendarFilters = [VisibilityFilter(), VisibilityFilter(hiddenIDs: ["demo-work"])]
        var onlyChildren = CategoryFilter()
        onlyChildren.showOnly(DemoData.childrenCategoryID, among: Set(DemoData.categories.map(\.id)))
        let categoryFilters = [CategoryFilter(), CategoryFilter(hiddenIDs: [DemoData.meetingsCategoryID]),
                               CategoryFilter(showsUncategorized: false), onlyChildren]
        let marked = DemoData.categories.map { category -> Category in
            var copy = category
            copy.isHidden = category.id == DemoData.childrenCategoryID
            return copy
        }
        var result: [Inputs] = []
        for calendars in calendarFilters {
            for filter in categoryFilters {
                for categories in [DemoData.categories, marked] {
                    for hidesCanceled in [false, true] {
                        for revealed in [false, true] {
                            result.append(Inputs(calendars: calendars, categoryFilter: filter, categories: categories,
                                                 hidesCanceled: hidesCanceled, revealed: revealed))
                        }
                    }
                }
            }
        }
        return result
    }

    static func rule(_ inputs: Inputs) -> VisibilityRule {
        VisibilityRule(calendars: inputs.calendars, categoryFilter: inputs.categoryFilter, categories: inputs.categories,
                       assignments: assignments, hidesCanceled: inputs.hidesCanceled)
    }

    /// `AppModel.visibleEvents(in:)` before M6, without the interval.
    static func referenceVisibleEvents(_ events: [EventInfo], _ inputs: Inputs) -> [EventInfo] {
        let order = inputs.categories.map(\.id)
        let hidden = HiddenCategories(inputs.categories, isRevealed: inputs.revealed)
        return inputs.calendars.visibleEvents(events.shown(hidingCanceled: inputs.hidesCanceled),
                                              categories: inputs.categoryFilter, hidden: hidden,
                                              assignments: assignments, order: order)
    }

    /// `AppModel.isVisible(_:)` before M6.
    static func referenceIsVisible(_ event: EventInfo, _ inputs: Inputs) -> Bool {
        let order = inputs.categories.map(\.id)
        let hidden = HiddenCategories(inputs.categories, isRevealed: inputs.revealed)
        let category = assignments.categoryID(for: event.key, order: order)
            .flatMap { id in inputs.categories.first { $0.id == id } }
        return !(inputs.hidesCanceled && event.isCanceled)
            && !hidden.conceals(categoryID: category?.id)
            && inputs.calendars.isVisible(event.calendarID)
            && (!inputs.categoryFilter.isFiltering || inputs.categoryFilter.isVisible(categoryID: category?.id))
    }

    @Test func theDemoDataExercisesEveryInput() {
        #expect(Self.events.contains { $0.key.externalID == DemoData.canceledEventID })
        #expect(Self.events.contains { $0.calendarID == "demo-work" })
        #expect(Self.events.contains { Self.assignments.categoryID(for: $0.key, order: DemoData.categories.map(\.id))
                                       == DemoData.childrenCategoryID })
        #expect(Self.events.contains { Self.assignments.categoryID(for: $0.key, order: DemoData.categories.map(\.id)) == nil })
    }

    @Test func calendarViewsMatch() {
        for inputs in Self.combinations {
            let expected = Self.referenceVisibleEvents(Self.events, inputs).map(\.key)
            let actual = Self.rule(inputs).visibleEvents(Self.events, revealingHiddenCategories: inputs.revealed).map(\.key)
            #expect(actual == expected)
        }
    }

    @Test func singleEventsMatch() {
        for inputs in Self.combinations {
            let rule = Self.rule(inputs)
            for event in Self.events {
                #expect(rule.isVisible(event, revealingHiddenCategories: inputs.revealed)
                        == Self.referenceIsVisible(event, inputs))
            }
        }
    }

    @Test func theCombinationsAreNotVacuous() {
        let counts = Set(Self.combinations.map { Self.rule($0).visibleEvents(Self.events, revealingHiddenCategories: $0.revealed).count })
        #expect(counts.count > 5)
    }
}
```

- [ ] **Step 2: Run** `swift test --package-path Packages/DaybookCore --filter VisibilityRuleParityTests`. Expected: all pass. If `calendarViewsMatch` or `singleEventsMatch` fails, fix `VisibilityRule` (Task 2's file), never the reference functions, and run both suites again.

- [ ] **Step 3: Commit** `Prove the visibility rule matches the app's filtering on the demo data`.

---

### Task 4: Search's deviation from the same parts

Depends on: Tasks 2 and 3.

**Files:**
- Modify: `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilityRule.swift`
- Modify: `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilityRuleTests.swift`, `VisibilityRuleParityTests.swift`

- [ ] **Step 1: Write the failing tests.** Add to `VisibilityRuleTests`:

```swift
    @Test func searchIgnoresMarkedCategoriesAndCanIncludeSwitchedOffOnes() {
        let switchedOff = rule(calendars: VisibilityFilter(hiddenIDs: ["work"]),
                               filter: CategoryFilter(hiddenIDs: [meetings.id]), hidesCanceled: true)
        let within = switchedOff.searchCandidates(events, includingSwitchedOff: false).map(\.key.externalID)
        #expect(within == ["swim", "run", "orphan", "free"])
        let all = switchedOff.searchCandidates(events, includingSwitchedOff: true).map(\.key.externalID)
        #expect(all == ["standup", "swim", "run", "orphan", "free", "work"])
    }

    @Test func switchesHideSomethingOnlyForCalendarsAndTheCategoryFilter() {
        #expect(!rule().switchesHideSomething)
        #expect(!rule(hidesCanceled: true).switchesHideSomething)
        #expect(rule(calendars: VisibilityFilter(hiddenIDs: ["work"])).switchesHideSomething)
        #expect(rule(filter: CategoryFilter(showsUncategorized: false)).switchesHideSomething)
    }
```

Add to `VisibilityRuleParityTests`:

```swift
    /// `SearchModel`'s candidates before M6.
    static func referenceSearch(_ events: [EventInfo], _ inputs: Inputs, includesHidden: Bool) -> [EventInfo] {
        let shown = events.shown(hidingCanceled: inputs.hidesCanceled)
        return includesHidden ? shown
            : inputs.calendars.visibleEvents(shown, categories: inputs.categoryFilter, assignments: assignments,
                                             order: inputs.categories.map(\.id))
    }

    @Test func searchMatches() {
        for inputs in Self.combinations where !inputs.revealed {
            for includesHidden in [false, true] {
                let expected = Self.referenceSearch(Self.events, inputs, includesHidden: includesHidden).map(\.key)
                let actual = Self.rule(inputs).searchCandidates(Self.events, includingSwitchedOff: includesHidden).map(\.key)
                #expect(actual == expected)
            }
            #expect(Self.rule(inputs).switchesHideSomething
                    == (!inputs.calendars.hiddenIDs.isEmpty || inputs.categoryFilter.isFiltering))
        }
    }
```

- [ ] **Step 2: Run** `swift test --package-path Packages/DaybookCore --filter VisibilityRule`. Expected: build fails, `value of type 'VisibilityRule' has no member 'searchCandidates'`.

- [ ] **Step 3: Implement.** Add to `VisibilityRule` (before `// MARK: Parts`):

```swift
    // MARK: Search

    /// Search's deliberate deviation (spec 3.1), from the same parts: called-off meetings stay hidden when
    /// the user hides them, whatever "Hledat i ve vypnutých" says; the categories marked hidden do not apply;
    /// `includingSwitchedOff` ("Hledat i ve vypnutých") drops the calendar and category switches.
    public func searchCandidates(_ events: [EventInfo], includingSwitchedOff: Bool) -> [EventInfo] {
        events.filter { event in
            guard passesCanceled(event) else { return false }
            if includingSwitchedOff { return true }
            return calendars.isVisible(event.calendarID)
                && (!categoryFilter.isFiltering || passesSwitches(category: categoryID(for: event)))
        }
    }

    /// Whether the calendar or category switches hide anything, so "Hledat i ve vypnutých" matters.
    public var switchesHideSomething: Bool { !calendars.hiddenIDs.isEmpty || categoryFilter.isFiltering }
```

- [ ] **Step 4: Run** the two suites, then the whole package. Expected: all pass.

- [ ] **Step 5: Commit** `Build search's candidates from the visibility rule`.

---

### Task 5: The rule's file format

Depends on: Task 2.

The JSON keys are written out explicitly so the format does not follow internal property names, and decoding is strict: a missing key fails, which the snapshot reader (Task 6) turns into "unknown".

**Files:**
- Create: `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilityRule+Codable.swift`
- Test: `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilitySnapshotTests.swift` (started here)

- [ ] **Step 1: Write the failing tests** `VisibilitySnapshotTests.swift`:

```swift
import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct VisibilitySnapshotTests {
    static let children = Category(name: "Děti", symbol: "figure.and.child.holdinghands", order: 0, isHidden: true,
                                   color: RGBA(hex: 0x8e5bd8), overridesCalendarColor: true, prefixes: ["Ema:"])
    static let health = Category(name: "Zdraví", symbol: "heart", order: 1)
    /// An occurrence start with a fraction of a second: assignments must match EventKit's keys exactly.
    static let occurrence = Date(timeIntervalSinceReferenceDate: 816_000_000.123_456)

    static var rule: VisibilityRule {
        VisibilityRule(calendars: VisibilityFilter(hiddenIDs: ["work", "holidays"]),
                       categoryFilter: CategoryFilter(hiddenIDs: [health.id], showsUncategorized: false),
                       categories: [children, health],
                       assignments: CategoryAssignments([
                           CategoryAssignment(categoryID: children.id, externalID: "swim", occurrenceStart: nil),
                           CategoryAssignment(categoryID: health.id, externalID: "weekly", occurrenceStart: occurrence)
                       ]),
                       hidesCanceled: true)
    }

    static func json(_ data: Data) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func theRuleRoundTrips() throws {
        let data = try JSONEncoder().encode(Self.rule)
        #expect(try JSONDecoder().decode(VisibilityRule.self, from: data) == Self.rule)
    }

    @Test func theRuleHasExactlyTheseKeysAndNoReveal() throws {
        let object = try Self.json(try JSONEncoder().encode(Self.rule))
        #expect(Set(object.keys) == ["switchedOffCalendarIDs", "switchedOffCategoryIDs", "showsUncategorized",
                                     "markedHiddenCategoryIDs", "categoryOrder", "assignments", "hidesCanceled"])
        #expect(object["switchedOffCalendarIDs"] as? [String] == ["holidays", "work"])
    }

    @Test func aMissingKeyFailsToDecode() throws {
        var object = try Self.json(try JSONEncoder().encode(Self.rule))
        object["markedHiddenCategoryIDs"] = nil
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(VisibilityRule.self, from: data) }
    }

    @Test func occurrenceStartsSurviveExactly() throws {
        let decoded = try JSONDecoder().decode(VisibilityRule.self, from: try JSONEncoder().encode(Self.rule))
        let key = EventKey(externalID: "weekly", occurrenceStart: Self.occurrence)
        #expect(decoded.assignments.occurrenceCategoryIDs(of: key) == [Self.health.id])
    }
}
```

- [ ] **Step 2: Run** `swift test --package-path Packages/DaybookCore --filter VisibilitySnapshotTests`. Expected: build fails, `type 'VisibilityRule' does not conform to protocol 'Encodable'`.

- [ ] **Step 3: Implement** `Visibility/VisibilityRule+Codable.swift`:

```swift
import Foundation

/// The rule in `visibility.json` (format version 1, see `VisibilitySnapshot`). Every key is required; sets are
/// written sorted, so the same rule always gives the same bytes.
extension VisibilityRule: Codable {
    private enum CodingKeys: String, CodingKey {
        case switchedOffCalendarIDs, switchedOffCategoryIDs, showsUncategorized, markedHiddenCategoryIDs,
             categoryOrder, assignments, hidesCanceled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            calendars: VisibilityFilter(hiddenIDs: Set(try container.decode([String].self, forKey: .switchedOffCalendarIDs))),
            categoryFilter: CategoryFilter(hiddenIDs: Set(try container.decode([UUID].self, forKey: .switchedOffCategoryIDs)),
                                           showsUncategorized: try container.decode(Bool.self, forKey: .showsUncategorized)),
            markedHiddenCategoryIDs: Set(try container.decode([UUID].self, forKey: .markedHiddenCategoryIDs)),
            categoryOrder: try container.decode([UUID].self, forKey: .categoryOrder),
            assignments: CategoryAssignments(try container.decode([CategoryAssignment].self, forKey: .assignments)),
            hidesCanceled: try container.decode(Bool.self, forKey: .hidesCanceled))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(calendars.storedValue, forKey: .switchedOffCalendarIDs)
        try container.encode(categoryFilter.hiddenIDs.sorted { $0.uuidString < $1.uuidString }, forKey: .switchedOffCategoryIDs)
        try container.encode(categoryFilter.showsUncategorized, forKey: .showsUncategorized)
        try container.encode(markedHiddenCategoryIDs.sorted { $0.uuidString < $1.uuidString }, forKey: .markedHiddenCategoryIDs)
        try container.encode(categoryOrder, forKey: .categoryOrder)
        try container.encode(assignments.all, forKey: .assignments)
        try container.encode(hidesCanceled, forKey: .hidesCanceled)
    }
}
```

- [ ] **Step 4: Run** the suite, then the whole package. Expected: all pass. If `occurrenceStartsSurviveExactly` fails, the encoder lost precision: stop and report to the orchestrator (do not switch to ISO 8601, which drops fractions).

- [ ] **Step 5: Commit** `Encode the visibility rule with explicit keys`.

---

### Task 6: Snapshot, reading result and file

Depends on: Task 5.

**Files:**
- Create: `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilitySnapshot.swift`, `Packages/DaybookCore/Sources/DaybookCore/Visibility/VisibilitySnapshotFile.swift`
- Modify: `Packages/DaybookCore/Tests/DaybookCoreTests/VisibilitySnapshotTests.swift`

- [ ] **Step 1: Write the failing tests.** Add to `VisibilitySnapshotTests`:

```swift
    static var snapshot: VisibilitySnapshot {
        VisibilitySnapshot(rule: rule, categories: [children, health], theme: .boss)
    }

    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "VisibilitySnapshotTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func theSnapshotRoundTrips() throws {
        let reading = VisibilitySnapshot.reading(try Self.snapshot.encoded())
        #expect(reading == .valid(Self.snapshot))
        #expect(reading.snapshot?.rule == Self.rule)
        #expect(reading.snapshot?.theme == .boss)
        #expect(reading.snapshot?.categories.first?.color == Self.children.color)
        #expect(reading.snapshot?.categories.first?.overridesCalendarColor == true)
    }

    @Test func theSnapshotCarriesItsVersion() throws {
        let object = try Self.json(try Self.snapshot.encoded())
        #expect(object["version"] as? Int == VisibilitySnapshot.currentVersion)
        #expect(Set(object.keys) == ["version", "rule", "categories", "theme"])
    }

    @Test func theSameSnapshotGivesTheSameBytes() throws {
        #expect(try Self.snapshot.encoded() == Self.snapshot.encoded())
    }

    @Test func nothingReadIsMissing() {
        #expect(VisibilitySnapshot.reading(nil) == .unknown(.missing))
        #expect(VisibilitySnapshot.reading(nil).snapshot == nil)
    }

    @Test func corruptDataIsUnreadable() {
        #expect(VisibilitySnapshot.reading(Data("{\"version\": 1, \"rule\": ".utf8)) == .unknown(.unreadable))
        #expect(VisibilitySnapshot.reading(Data()) == .unknown(.unreadable))
        #expect(VisibilitySnapshot.reading(Data("{}".utf8)) == .unknown(.unreadable))
    }

    @Test func aMissingRuleIsUnreadableNotEmpty() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["rule"] = nil
        #expect(VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object)) == .unknown(.unreadable))
    }

    @Test func anotherVersionIsUnsupported() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["version"] = 2
        #expect(VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object))
                == .unknown(.unsupportedVersion(2)))
    }

    @Test func anUnknownThemeReadsAsTheDefault() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["theme"] = "aurora"
        let reading = VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object))
        #expect(reading.snapshot?.theme == ColorTheme.default)
        #expect(reading.snapshot?.rule == Self.rule)
    }

    @Test func theFileWritesAndReads() throws {
        let folder = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = VisibilitySnapshotFile(directory: folder)
        #expect(file.url.lastPathComponent == "visibility.json")
        #expect(file.read() == .unknown(.missing))
        try file.write(Self.snapshot)
        #expect(file.read() == .valid(Self.snapshot))
        let other = VisibilitySnapshot(rule: Self.rule, categories: [], theme: .kiss)
        try file.write(other)
        #expect(file.read() == .valid(other))
    }

    @Test func aDamagedFileReadsAsUnknown() throws {
        let folder = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = VisibilitySnapshotFile(directory: folder)
        try Data("not json".utf8).write(to: file.url)
        #expect(file.read() == .unknown(.unreadable))
    }

    @Test func aMissingFolderReadsAsMissing() {
        let file = VisibilitySnapshotFile(directory: URL(filePath: "/nonexistent-\(UUID().uuidString)"))
        #expect(file.read() == .unknown(.missing))
    }
```

- [ ] **Step 2: Run** `swift test --package-path Packages/DaybookCore --filter VisibilitySnapshotTests`. Expected: build fails, `cannot find 'VisibilitySnapshot' in scope`.

- [ ] **Step 3: Implement** `Visibility/VisibilitySnapshot.swift`:

```swift
import Foundation

/// What the app shares with its widgets and alert planner (spec 4.2): the rule's inputs, not a list of
/// events, so a widget reading EventKit itself stays current however long the app has not run; and what a
/// widget needs to draw like the app: the categories (colour, symbol, whether they override the calendar's
/// colour) and the colour theme. Calendar colours come from EventKit.
public struct VisibilitySnapshot: Codable, Equatable, Sendable {
    /// The format this code writes and the only one it reads.
    public static let currentVersion = 1

    public let version: Int
    public let rule: VisibilityRule
    /// In sidebar order.
    public let categories: [Category]
    /// `ColorTheme.rawValue`; a name this build does not know reads as the default (`theme`).
    public let themeID: String

    public init(rule: VisibilityRule, categories: [Category], theme: ColorTheme) {
        version = Self.currentVersion
        self.rule = rule
        self.categories = categories
        themeID = theme.rawValue
    }

    private enum CodingKeys: String, CodingKey {
        case version, rule, categories
        case themeID = "theme"
    }

    public var theme: ColorTheme { ColorTheme(rawValue: themeID) ?? .default }

    /// The file's bytes: keys sorted, so the same snapshot always gives the same bytes.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// Reads a snapshot from a file's bytes (`nil`: there was no file). Never an empty rule: anything but a
    /// complete snapshot of this version is `.unknown`, and whoever reads it shows nothing hidden-sensitive.
    public static func reading(_ data: Data?) -> SnapshotReading {
        guard let data else { return .unknown(.missing) }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { return .unknown(.unreadable) }
        guard header.version == currentVersion else { return .unknown(.unsupportedVersion(header.version)) }
        guard let snapshot = try? decoder.decode(VisibilitySnapshot.self, from: data) else { return .unknown(.unreadable) }
        return .valid(snapshot)
    }

    private struct Header: Decodable { let version: Int }
}

/// The outcome of reading a snapshot: a complete one, or "unknown", in which case nothing may be shown as if
/// it were visible (spec 4.3).
public enum SnapshotReading: Equatable, Sendable {
    case valid(VisibilitySnapshot)
    case unknown(UnknownSnapshot)

    /// The snapshot, or `nil` when it is unknown.
    public var snapshot: VisibilitySnapshot? {
        if case .valid(let snapshot) = self { return snapshot }
        return nil
    }
}

/// Why a snapshot is unknown; for logs and for the widget's prompt, never for guessing a rule.
public enum UnknownSnapshot: Equatable, Sendable {
    /// No file: the app has not written one yet.
    case missing
    /// Not a complete snapshot: damaged, cut short, or missing a key.
    case unreadable
    /// Written by another version of the format.
    case unsupportedVersion(Int)
}
```

`Visibility/VisibilitySnapshotFile.swift`:

```swift
import Foundation

/// `visibility.json` in a folder (the App Group container). Writes atomically, so a reader never sees half a
/// file; reading never throws.
public struct VisibilitySnapshotFile: Sendable {
    public static let fileName = "visibility.json"

    public let url: URL

    public init(directory: URL) {
        url = directory.appending(path: Self.fileName)
    }

    public func write(_ snapshot: VisibilitySnapshot) throws {
        try snapshot.encoded().write(to: url, options: .atomic)
    }

    public func read() -> SnapshotReading {
        guard FileManager.default.fileExists(atPath: url.path) else { return .unknown(.missing) }
        guard let data = try? Data(contentsOf: url) else { return .unknown(.unreadable) }
        return VisibilitySnapshot.reading(data)
    }
}
```

- [ ] **Step 4: Run** the suite, then the whole package. Expected: all pass.

- [ ] **Step 5: Commit** `Add the visibility snapshot and its file`.

---

### Task 7: AppModel and SearchModel use the rule

Depends on: Tasks 2 and 4. No behaviour changes; Task 3's parity test is the proof, the builds and a quick demo look are the check.

**Files:**
- Modify: `App/AppModel.swift` (the members `visibleEvents(in:)`, `hiddenCategories`, `isVisible(_:)` around lines 261–293), `App/Search/SearchModel.swift` (`filterHidesSomething`, `schedule(debounce:)`)

- [ ] **Step 1: AppModel.** Read the current file first (it contains the event-selection work: `keepSelection`, `select`, `openSelection`; keep all of it). Add, next to `hiddenCategories`:

```swift
    /// Which events show, as everything outside this launch sees it: the calendar and category switches,
    /// the categories marked hidden, the called-off switch. Never the bar's eye: the calendar views pass
    /// `revealsHiddenCategories` to each call instead (spec 3.2).
    var visibilityRule: VisibilityRule {
        VisibilityRule(calendars: filter, categoryFilter: categoryModel.filter, categories: categoryModel.categories,
                       assignments: categoryModel.assignments, hidesCanceled: hidesCanceled)
    }
```

Replace the body of `visibleEvents(in:)` after the `guard` with:

```swift
        let inside = cached.events.filter {
            ($0.start < interval.end && $0.end > interval.start) || ($0.start == $0.end && interval.contains($0.start))
        }
        // Every filter applies before any layout, so rows close up and grids re-lay-out. Hidden categories
        // conceal here unless the bar's eye reveals them; search builds its own candidates from the same rule.
        return visibilityRule.visibleEvents(inside, revealingHiddenCategories: revealsHiddenCategories)
```

and its doc comment's first line stays. Replace the body of `isVisible(_:)` with
`visibilityRule.isVisible(event, revealingHiddenCategories: revealsHiddenCategories)`, keeping its doc comment. Remove the `hiddenCategories` property if `grep -rn "hiddenCategories\b" App` shows no other use (at the start of M6 there is none outside `AppModel`; `RootView` and `ViewCommands` use `revealsHiddenCategories` and `toggleHiddenCategories()`, which stay).

- [ ] **Step 2: SearchModel.** Replace `filterHidesSomething`'s body with `app?.visibilityRule.switchesHideSomething ?? false`. In `schedule(debounce:)` replace the two statements that compute `shown` and `candidates` (and the comment above them) with:

```swift
            // The same rule as the calendar, with search's deviation: called-off meetings stay hidden when the
            // user hides them, even with "Hledat i ve vypnutých"; categories marked hidden do not apply.
            let candidates = app.visibilityRule.searchCandidates(events, includingSwitchedOff: self.includesHidden)
```

- [ ] **Step 3: Verify.** `swift test --package-path Packages/DaybookCore` (all pass); `xcodegen generate`; build both platforms Debug. Expected: success, no new warnings in `AppModel.swift` or `SearchModel.swift`. Then on the iPhone simulator (an iOS 26 device from `xcrun simctl list devices available`): install `.build/xcode/Build/Products/Debug-iphonesimulator/Daybook.app` with `xcrun simctl install <udid> <app>`, and launch `xcrun simctl launch <udid> app.trim.daybook -demo -demo-hidden` and then `-demo -demo-hidden-revealed`, `-demo -demo-category-off`, `-demo -demo-off`, `-demo -demo-search`; take `xcrun simctl io <udid> screenshot <scratchpad>/m6-<state>.png` of each and open it. Expected: with `-demo-hidden` Děti's events (e.g. "Ema: plavání") are absent and the bar shows the eye; with `-demo-hidden-revealed` they are back; with `-demo-category-off` Porady's events ("Standup platformy") are absent; with `-demo-off` the Práce calendar's lines are absent; `-demo-search` shows results for "porada". Task 3's parity test is the proof of sameness; this only catches wiring mistakes.

- [ ] **Step 4: Commit** `App/AppModel.swift`, `App/Search/SearchModel.swift`: `Filter the calendar views and search through the visibility rule`.

---

### Task 8: Snapshot writer

Depends on: Task 1 Part A (`AppGroup`), Task 6.

**Files:**
- Create: `App/System/VisibilitySnapshotWriter.swift`, `AppTests/VisibilitySnapshotWriterTests.swift`
- Modify: `project.yml` (`DaybookAppTests.sources`)

- [ ] **Step 1: Write the failing tests** `AppTests/VisibilitySnapshotWriterTests.swift`:

```swift
import DaybookCore
import Foundation
import Testing

@MainActor
@Suite struct VisibilitySnapshotWriterTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "SnapshotWriterTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func snapshot(hidesCanceled: Bool = false, theme: ColorTheme = .nocturne) -> VisibilitySnapshot {
        VisibilitySnapshot(rule: VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                                categories: [], assignments: CategoryAssignments(),
                                                hidesCanceled: hidesCanceled),
                           categories: [], theme: theme)
    }

    @Test func writesTheFirstSnapshot() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        #expect(writer.publish(snapshot()))
        #expect(writer.file.read() == .valid(snapshot()))
    }

    @Test func skipsAnUnchangedSnapshotAndWritesAChangedOne() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        writer.publish(snapshot())
        #expect(!writer.publish(snapshot()))
        #expect(writer.publish(snapshot(hidesCanceled: true)))
        #expect(writer.publish(snapshot(hidesCanceled: true, theme: .slate)))
        #expect(writer.file.read().snapshot?.theme == .slate)
    }

    @Test func aFailedWriteIsTriedAgain() throws {
        let missing = FileManager.default.temporaryDirectory.appending(path: "SnapshotWriterTests-\(UUID().uuidString)")
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: missing))
        #expect(!writer.publish(snapshot()))
        try FileManager.default.createDirectory(at: missing, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: missing) }
        #expect(writer.publish(snapshot()))
    }
}
```

In `project.yml`, add `- path: App/System/VisibilitySnapshotWriter.swift` to `targets.DaybookAppTests.sources`.

- [ ] **Step 2: Run** `xcodegen generate` and the app tests. Expected: build fails, `cannot find 'VisibilitySnapshotWriter' in scope`.

- [ ] **Step 3: Implement** `App/System/VisibilitySnapshotWriter.swift`:

```swift
import DaybookCore
import Foundation
import OSLog

/// Writes the visibility snapshot into the App Group container when it changed (spec 4.2). The first snapshot
/// of a launch is always written. A failure is logged and the next change tries again; it never interrupts the
/// user. Demo mode has no writer (`DaybookApp`), so it never overwrites the user's snapshot.
@MainActor
final class VisibilitySnapshotWriter {
    private static let log = Logger(subsystem: "app.trim.daybook", category: "snapshot")

    let file: VisibilitySnapshotFile
    private var lastWritten: VisibilitySnapshot?

    init(file: VisibilitySnapshotFile) {
        self.file = file
    }

    /// The writer for this build's App Group, or `nil` when the build names none (the unsigned Mac build) or
    /// the system gives no container (the entitlement is missing).
    static func appGroup() -> VisibilitySnapshotWriter? {
        guard let folder = AppGroup.containerURL() else {
            log.notice("No App Group container; the visibility snapshot is not shared")
            return nil
        }
        return VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
    }

    /// Writes `snapshot` unless it is the one last written. Returns whether it wrote (M7 reloads the widgets then).
    @discardableResult
    func publish(_ snapshot: VisibilitySnapshot) -> Bool {
        guard snapshot != lastWritten else { return false }
        do {
            try file.write(snapshot)
            lastWritten = snapshot
            return true
        } catch {
            Self.log.error("Writing the visibility snapshot failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
```

- [ ] **Step 4: Run** the app tests. Expected: `VisibilitySnapshotWriterTests`, `AppGroupTests` and the existing suites pass. Build both platforms Debug.

- [ ] **Step 5: Commit** `project.yml`, `App/System/VisibilitySnapshotWriter.swift`, `AppTests/VisibilitySnapshotWriterTests.swift`: `Write the visibility snapshot when it changes`.

---

### Task 9: Publishing from the app

Depends on: Tasks 7 and 8.

**Files:**
- Modify: `App/AppModel.swift`, `App/Settings/SettingsView.swift`, `App/DaybookApp.swift`

- [ ] **Step 1: The writer in AppModel.** Add a stored property `private let snapshotWriter: VisibilitySnapshotWriter?` and an init parameter `snapshotWriter: VisibilitySnapshotWriter? = nil` (after `stagedScreens`), assigned in `init`. Add:

```swift
    // MARK: - Sharing

    /// The colour theme chosen in Settings (stored by `@AppStorage`, see `AppearanceSettings`).
    private var colorTheme: ColorTheme {
        AppearanceSettings.store.string(forKey: AppearanceSettings.themeKey).flatMap(ColorTheme.init(rawValue:)) ?? .default
    }

    /// Hands the rule, the categories and the theme to the widgets and alerts (spec 4.2). Unchanged snapshots
    /// are not written again; without a writer (demo mode, the unsigned build) nothing is written.
    func publishSnapshot() {
        snapshotWriter?.publish(VisibilitySnapshot(rule: visibilityRule, categories: categoryModel.categories,
                                                   theme: colorTheme))
    }
```

- [ ] **Step 2: Every input.** In `AppModel`:
  - `filterChanged()`: call `publishSnapshot()` after `search.filterChanged()`. This covers `toggle(_:)`, `showOnly(_:)`, `showAll()` (calendars, through `updateFilter`), `hidesCanceled`'s `didSet`, and everything `CategoryModel` reports through `onChange` (its filter, creating, editing, hiding, deleting and reordering categories, assigning). `toggleHiddenCategories()` also passes here; the snapshot does not change, so nothing is written.
  - The category watcher: move the `categoryWatcher = Task { … }` block out of `start()` into a new private method `watchCategories()` (guarded by `guard categoryWatcher == nil else { return }`), called as the last statement of `init`. Its loop body becomes:

```swift
            for await _ in changes {
                guard let self else { return }
                self.categoryModel.reload()
                // Also changes imported from iCloud while the app was woken in the background, before any view.
                self.publishSnapshot()
                guard self.didStart else { continue }
                self.refresh()
                self.search.filterChanged()
            }
```

  (`changes` is taken before the loop as now: `guard let changes = self?.categoryModel.store.changes else { return }`.)
  - Launch: as the last statement of `init`, after `watchCategories()`, call `publishSnapshot()`.
  - The theme: add `func colorThemeChanged() { publishSnapshot() }`.

- [ ] **Step 3: Settings.** In `App/Settings/SettingsView.swift`, on the `Form` (after `.formStyle(.grouped)`), add `.onChange(of: theme) { model.colorThemeChanged() }`. `@AppStorage` has stored the new value by the time `onChange` runs. (`grep -rn "AppearanceSettings.themeKey" App` shows the other writers: `ThemedRoot` only reads; `DaybookApp` sets it for the demo, which has no writer.)

- [ ] **Step 4: The app.** In `App/DaybookApp.swift`, the non-demo model only:

```swift
        _model = State(initialValue: AppModel(store: EventKitCalendarStore(), categoryStore: CategoryContainer.makeStore(),
                                              calendar: calendar, snapshotWriter: VisibilitySnapshotWriter.appGroup()))
```

The demo branch stays unchanged: it passes no writer. Add one line to the comment block above `if arguments.contains("-demo")`: `// The demo never writes the visibility snapshot (no writer), so the user's widgets keep their state.`

- [ ] **Step 5: Verify.** Package tests, app tests, build both platforms Debug and Release. Expected: all pass. `grep -n "snapshotWriter:" App/DaybookApp.swift` shows exactly one line, in the non-demo branch.

- [ ] **Step 6: Commit** `App/AppModel.swift`, `App/Settings/SettingsView.swift`, `App/DaybookApp.swift`: `Share the visibility snapshot after every change of its inputs`.

---

### Task 10: Verification

Depends on: all tasks; Steps 5 and 6 only if Task 1 Part B succeeded.

- [ ] **Step 1: Tests and builds.** `swift test --package-path Packages/DaybookCore`; the app tests; `xcodegen generate`; Debug and Release builds for `platform=macOS` and `generic/platform=iOS Simulator`; `sh scripts/build-local-mac.sh` (the unsigned build still builds). Expected: all succeed.

- [ ] **Step 2: The snapshot on the iPhone simulator** (an iOS 26 device; UDIDs change after Xcode updates, so take it from `xcrun simctl list devices available`). Install the Debug simulator build, then:

```sh
xcrun simctl launch <udid> app.trim.daybook
GROUP=$(xcrun simctl get_app_container <udid> app.trim.daybook group.app.trim.daybook)
cat "$GROUP/visibility.json"
```

Expected: one line of JSON with `"version":1`, `"rule"` holding the seven keys of Task 5, `"categories"` and `"theme":"nocturne"`. (The simulator signs ad hoc with the entitlement, so the group container exists without a profile. If `get_app_container` refuses the group identifier, look for `visibility.json` under `~/Library/Developer/CoreSimulator/Devices/<udid>/data/Containers/Shared/AppGroup/`.)

- [ ] **Step 3: The stored inputs reach the file.** Terminate the simulator app (`xcrun simctl terminate <udid> app.trim.daybook`), then set the inputs in its defaults and launch again:

```sh
xcrun simctl spawn <udid> defaults write app.trim.daybook hiddenCalendarIDs -array probe-calendar
xcrun simctl spawn <udid> defaults write app.trim.daybook hidesCanceledEvents -bool YES
xcrun simctl spawn <udid> defaults write app.trim.daybook colorTheme -string slate
xcrun simctl launch <udid> app.trim.daybook
cat "$GROUP/visibility.json"
```

Expected: `"switchedOffCalendarIDs":["probe-calendar"]`, `"hidesCanceled":true`, `"theme":"slate"`. Then remove the three keys again (`defaults delete app.trim.daybook <key>`). The change paths themselves (a calendar switch, the Settings picker, the eye, which must not change the file) are checked by reading Task 9's diff against its Step 2 list; if the orchestrator can drive the simulator UI, also: switch a calendar off, choose another theme, toggle the eye, and compare `stat -f %m "$GROUP/visibility.json"` before and after each (the eye leaves it unchanged).

- [ ] **Step 4: Demo mode writes nothing.** `rm "$GROUP/visibility.json"`, terminate the app with `xcrun simctl terminate <udid> app.trim.daybook` (the simulator's process, not a Mac app), `xcrun simctl launch <udid> app.trim.daybook -demo -demo-off`, wait five seconds. Expected: `ls "$GROUP"` shows no `visibility.json`.

- [ ] **Step 5: Mac (only after Task 1 Part B).** Build with `sh scripts/build-mac-icloud.sh development` and run the probe once more as in Task 1 Step 11. Expected: exit 0 with the identifier the Task 1 commit records. Do not launch the full Mac app for this: the user may have Daybook open.

- [ ] **Step 6: USER (optional, after the next install of a signed Mac build):** open Daybook normally, then `ls ~/Library/Group\ Containers/group.app.trim.daybook/` (or `XZR6HSC88P.app.trim.daybook` if the fallback was used). Expected: `visibility.json`. On an iPhone or iPad with a TestFlight build, the file cannot be inspected; M7's widget is its check.

- [ ] **Step 7: Commit** nothing new unless a fix was needed (each fix with its own sentence). Report to the orchestrator: the Mac identifier in use, the probe output, the simulator JSON, and any step that was skipped and why.

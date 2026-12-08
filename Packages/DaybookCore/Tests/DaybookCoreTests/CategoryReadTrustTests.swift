import Foundation
import Testing
@testable import DaybookCore

/// When categories may leave the app (spec 4.3): a synced store with an iCloud account only after its first
/// import from iCloud finished on this device.
@Suite struct CategoryReadTrustTests {
    private let store = "0A2225D5-9076-415C-9A87-2C7E870ADCBA"

    private func defaults() -> UserDefaults {
        let name = "CategoryReadTrustTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func reliable(_ role: CategoryStoreRole, _ account: CloudAccount, imported: Bool,
                          readFailed: Bool = false) -> Bool {
        CategoryReadTrust.readsReliably(role: role, account: account, firstImportFinished: imported, readFailed: readFailed)
    }

    // MARK: The rule

    @Test func aNewDeviceBeforeItsFirstImportIsNotReliable() {
        #expect(!reliable(.synced, .available, imported: false))
        #expect(!reliable(.synced, .unknown, imported: false))
        #expect(!reliable(.synced, .uncertain, imported: false))
    }

    @Test func aSyncedStoreIsReliableOnceItsFirstImportFinished() {
        #expect(reliable(.synced, .available, imported: true))
        // The next launch, before the account status is known or while it cannot be determined (offline).
        #expect(reliable(.synced, .unknown, imported: true))
        #expect(reliable(.synced, .uncertain, imported: true))
    }

    @Test func aSignedOutSyncedStoreImportsNothingAndIsReliable() {
        #expect(reliable(.synced, .absent, imported: false))
        #expect(reliable(.synced, .absent, imported: true))
    }

    @Test func theChosenDeviceOnlyStoreIsReliableAndTheFallbackIsNot() {
        for account in [CloudAccount.unknown, .available, .absent, .uncertain] {
            #expect(reliable(.deviceOnly, account, imported: false))
            #expect(!reliable(.fallback, account, imported: false))
            #expect(!reliable(.fallback, account, imported: true))
        }
    }

    @Test func aFailedReadIsNeverReliable() {
        #expect(!reliable(.deviceOnly, .unknown, imported: false, readFailed: true))
        #expect(!reliable(.synced, .available, imported: true, readFailed: true))
        #expect(!reliable(.synced, .absent, imported: false, readFailed: true))
    }

    // MARK: Remembering the first import

    @Test func aSuccessfulImportOfTheOpenStoreIsRemembered() {
        let memory = FirstImportMemory(defaults: defaults())
        #expect(!memory.hasFinished(store: store))
        #expect(memory.importEnded(eventStore: store, succeeded: true, openStore: store))
        #expect(memory.hasFinished(store: store))
        // A second one changes nothing.
        #expect(!memory.importEnded(eventStore: store, succeeded: true, openStore: store))
        #expect(reliable(.synced, .available, imported: memory.hasFinished(store: store)))
    }

    @Test func aFailedImportChangesNothing() {
        let memory = FirstImportMemory(defaults: defaults())
        #expect(!memory.importEnded(eventStore: store, succeeded: false, openStore: store))
        #expect(!memory.hasFinished(store: store))
        // Once reached, reliability survives a later failure.
        memory.importEnded(eventStore: store, succeeded: true, openStore: store)
        #expect(!memory.importEnded(eventStore: store, succeeded: false, openStore: store))
        #expect(memory.hasFinished(store: store))
    }

    @Test func anImportOfAnotherStoreOrWithoutAnOpenStoreDoesNotCount() {
        let memory = FirstImportMemory(defaults: defaults())
        #expect(!memory.importEnded(eventStore: "OTHER", succeeded: true, openStore: store))
        #expect(!memory.importEnded(eventStore: store, succeeded: true, openStore: nil))
        #expect(!memory.hasFinished(store: store))
        #expect(!memory.hasFinished(store: nil))
    }

    @Test func theNextLaunchOfflineStillKnowsTheImportFinished() {
        let defaults = defaults()
        FirstImportMemory(defaults: defaults).importEnded(eventStore: store, succeeded: true, openStore: store)
        let relaunched = FirstImportMemory(defaults: defaults)
        #expect(relaunched.hasFinished(store: store))
        #expect(reliable(.synced, .unknown, imported: relaunched.hasFinished(store: store)))
    }

    @Test func aNewStoreFileNeedsItsOwnImport() {
        let memory = FirstImportMemory(defaults: defaults())
        memory.importEnded(eventStore: store, succeeded: true, openStore: store)
        #expect(!memory.hasFinished(store: "B7E1C9A0-0000-4000-8000-000000000001"))
    }

    @Test func anAccountChangeForgetsTheImport() {
        let defaults = defaults()
        let memory = FirstImportMemory(defaults: defaults)
        memory.importEnded(eventStore: store, succeeded: true, openStore: store)
        #expect(memory.forget())
        #expect(!memory.hasFinished(store: store))
        #expect(!FirstImportMemory(defaults: defaults).hasFinished(store: store))
        #expect(!reliable(.synced, .available, imported: memory.hasFinished(store: store)))
        // Nothing left to forget.
        #expect(!memory.forget())
    }
}

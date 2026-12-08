import Foundation

/// The store the categories come from, as far as trusting its reads goes.
public enum CategoryStoreRole: Sendable {
    /// The device-only file of a build that syncs nothing: it holds everything there is.
    case deviceOnly
    /// The device-only file standing in for a synced store that did not open: it may lack other devices' data.
    case fallback
    /// The store synced through the user's private iCloud database.
    case synced
}

/// The iCloud account as the synced store last learnt it (`CKAccountStatus`).
public enum CloudAccount: Sendable {
    /// Not asked yet, or the answer has not come.
    case unknown
    /// Signed in and allowed: the store imports from iCloud.
    case available
    /// No account, or iCloud restricted: nothing is imported on this device.
    case absent
    /// Temporarily unavailable or could not be determined (for example offline): it may import later.
    case uncertain
}

/// What may happen with categories read from a store (spec 4.3).
public enum CategoryReadVerdict: Sendable {
    /// Everything the user has: the snapshot is written.
    case reliable
    /// Possibly incomplete: the snapshot file is deleted.
    case unreliable
    /// Not known yet (the iCloud account status has not come): the snapshot file is left as it is.
    case undecided
}

/// Whether categories read from a store are everything the user has and may leave the app (spec 4.3).
public enum CategoryReadTrust {
    /// A failed read and the fallback store are unreliable. A synced store with an account that may import is
    /// reliable only after its first import from iCloud finished on this device (`FirstImportMemory`); before it, a
    /// new device, a reinstall or another account holds nothing or only part of what other devices synced. Without
    /// an account nothing is imported, so what the store holds is all there is. A synced store without a finished
    /// import whose account status has not come yet is undecided, so a launch without an account neither deletes
    /// nor rewrites the snapshot.
    public static func verdict(role: CategoryStoreRole, account: CloudAccount, firstImportFinished: Bool,
                               readFailed: Bool) -> CategoryReadVerdict {
        guard !readFailed else { return .unreliable }
        switch role {
        case .deviceOnly: return .reliable
        case .fallback: return .unreliable
        case .synced:
            if account == .absent || firstImportFinished { return .reliable }
            return account == .unknown ? .undecided : .unreliable
        }
    }
}

/// Remembers on this device which synced store file finished an import from iCloud, by the store's identifier
/// (`NSStoreUUIDKey`, which `NSPersistentCloudKitContainer.Event.storeIdentifier` carries). A new file has a new
/// identifier and needs its own import; a change of iCloud account forgets it (`forget()`).
public struct FirstImportMemory {
    public static let key = "categoryFirstImportStore"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Whether the store `id` finished an import here. `nil` (an unknown store) never did.
    public func hasFinished(store id: String?) -> Bool {
        guard let id else { return false }
        return defaults.string(forKey: Self.key) == id
    }

    /// An import of `eventStore` ended. Only a successful one of the open store counts; a failed one changes
    /// nothing, also not a success recorded before. Returns whether the record changed.
    @discardableResult
    public func importEnded(eventStore: String, succeeded: Bool, openStore: String?) -> Bool {
        guard succeeded, let openStore, eventStore == openStore, !hasFinished(store: openStore) else { return false }
        defaults.set(openStore, forKey: Self.key)
        return true
    }

    /// The iCloud account changed or was signed out: the next account needs its own import. Returns whether
    /// anything was forgotten.
    @discardableResult
    public func forget() -> Bool {
        guard defaults.string(forKey: Self.key) != nil else { return false }
        defaults.removeObject(forKey: Self.key)
        return true
    }
}

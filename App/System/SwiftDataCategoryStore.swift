import CloudKit
import CoreData
import DaybookCore
import Foundation
import SwiftData

/// `CategoryStore` over SwiftData. Used from the main thread only, like the calendar store.
/// Validation and the assignment rules come from DaybookCore; this class only reads and writes records.
final class SwiftDataCategoryStore: CategoryStore {
    private let context: ModelContext
    private let cloudContainerID: String?
    private(set) var syncState: CategorySyncState
    /// The device-only file opened because the synced store failed: it may lack what other devices hold.
    private let isFallback: Bool
    /// The synced store's identifier (`NSStoreUUIDKey`), which its CloudKit events carry; `nil` when unknown.
    private let storeID: String?
    /// Which synced store finished an import from iCloud on this device (spec 4.3).
    private let firstImport: FirstImportMemory
    /// The iCloud account as last learnt; only for a synced store.
    private var account = CloudAccount.unknown
    private let importEvents: CloudImportEvents?
    /// The last fetch of each kind failed (and read as empty).
    private var categoriesReadFailed = false
    private var assignmentsReadFailed = false
    let changes: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation
    private var observers: [NSObjectProtocol] = []

    /// `cloudContainerID` is set when the container syncs; its account status then decides the state.
    /// `isFallback`: this device-only store stands in for a synced one that did not open.
    /// `storeID` and `importEvents` (a synced store only): the store's identifier and its CloudKit import events,
    /// which tell when its first import finished; `defaults` remembers that.
    init(container: ModelContainer, cloudContainerID: String?, state: CategorySyncState = .syncing,
         isFallback: Bool = false, storeID: String? = nil, importEvents: CloudImportEvents? = nil,
         defaults: UserDefaults = .standard) {
        context = ModelContext(container)
        self.isFallback = isFallback
        self.storeID = storeID
        firstImport = FirstImportMemory(defaults: defaults)
        self.importEvents = importEvents
        context.autosaveEnabled = false
        self.cloudContainerID = cloudContainerID
        syncState = cloudContainerID == nil ? state : .syncing
        let (stream, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        changes = stream
        self.continuation = continuation
        guard cloudContainerID != nil else { return }
        let center = NotificationCenter.default
        // Changes imported from the user's other devices.
        observers.append(center.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main) { [weak self] _ in
            self?.continuation.yield()
        })
        observers.append(center.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            // Another account (or the same one again) needs its own first import before categories leave the app.
            self.firstImport.forget()
            self.continuation.yield()
            self.refreshAccountStatus()
        })
        importEvents?.onImportEnded = { [weak self] eventStore, succeeded in
            self?.importEnded(store: eventStore, succeeded: succeeded)
        }
        refreshAccountStatus()
    }

    /// An import from iCloud ended. The open store's first successful one makes its reads reliable; the change
    /// is announced even when the import brought nothing, so the snapshot is written then.
    func importEnded(store eventStore: String, succeeded: Bool) {
        if firstImport.importEnded(eventStore: eventStore, succeeded: succeeded, openStore: storeID) {
            continuation.yield()
        }
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    /// How long the first account status may take before it counts as `.uncertain`: until it comes, a synced store
    /// without a finished import is undecided and the snapshot is left as it is, which must not last for ever.
    static let accountStatusDeadline: DispatchTimeInterval = .seconds(10)

    /// Signed in and allowed: syncing. Anything else: kept on the device until iCloud is back.
    /// Every answer that changes the state or the account is announced, so the snapshot is decided again.
    private func refreshAccountStatus() {
        guard let cloudContainerID else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.accountStatusDeadline) { [weak self] in
            guard let self, self.account == .unknown else { return }
            self.account = .uncertain
            self.continuation.yield()
        }
        CKContainer(identifier: cloudContainerID).accountStatus { [weak self] status, error in
            DispatchQueue.main.async {
                guard let self else { return }
                let state: CategorySyncState = status == .available ? .syncing : .iCloudUnavailable
                // A failed request (it reports `.couldNotDetermine`) is uncertain, never undecided.
                let account = error == nil ? CloudAccount(status) : .uncertain
                // Signed out: whichever account signs in next needs its own first import.
                let forgot = account == .absent && self.firstImport.forget()
                if state != self.syncState || account != self.account || forgot {
                    self.syncState = state
                    self.account = account
                    self.continuation.yield()
                }
            }
        }
    }

    // MARK: Reading

    var readVerdict: CategoryReadVerdict {
        let role: CategoryStoreRole = cloudContainerID != nil ? .synced : isFallback ? .fallback : .deviceOnly
        return CategoryReadTrust.verdict(role: role, account: account,
                                         firstImportFinished: firstImport.hasFinished(store: storeID),
                                         readFailed: categoriesReadFailed || assignmentsReadFailed)
    }

    // A failed fetch still reads as empty for the app's own views; `readVerdict` reports it.
    private func categoryRecords() -> [CategoryRecord] {
        let records = try? context.fetch(FetchDescriptor<CategoryRecord>())
        categoriesReadFailed = records == nil
        return records ?? []
    }

    private func assignmentRecords() -> [CategoryAssignmentRecord] {
        let records = try? context.fetch(FetchDescriptor<CategoryAssignmentRecord>())
        assignmentsReadFailed = records == nil
        return records ?? []
    }

    func categories() -> [Category] {
        // A sync race can leave two records with one id: the first wins.
        var seen = Set<UUID>()
        let unique = categoryRecords().map(\.value).filter { seen.insert($0.id).inserted }
        return CategoryRules.sorted(unique)
    }

    func assignments() -> CategoryAssignments {
        CategoryAssignments(assignmentRecords().map(\.value))
    }

    // MARK: Categories

    @discardableResult
    func createCategory(name: String, symbol: String) throws -> Category {
        let existing = categories()
        try CategoryRules.checkName(name, among: existing)
        try CategoryRules.checkSymbol(symbol)
        let category = Category(name: CategoryName.normalized(name), symbol: symbol,
                                order: (existing.map(\.order).max() ?? -1) + 1)
        context.insert(CategoryRecord(category))
        try save()
        return category
    }

    func renameCategory(_ id: UUID, to name: String) throws {
        let records = try records(of: id)
        try CategoryRules.checkName(name, among: categories(), excluding: id)
        records.forEach { $0.name = CategoryName.normalized(name) }
        try save()
    }

    func setSymbol(_ symbol: String, ofCategory id: UUID) throws {
        let records = try records(of: id)
        try CategoryRules.checkSymbol(symbol)
        records.forEach { $0.symbol = symbol }
        try save()
    }

    func setHidden(_ isHidden: Bool, ofCategory id: UUID) throws {
        let records = try records(of: id)
        records.forEach { if $0.isHidden != isHidden { $0.isHidden = isHidden } }
        try save()
    }

    func setColor(_ color: RGBA?, ofCategory id: UUID) throws {
        let records = try records(of: id)
        let hex = color?.hexString
        records.forEach { if $0.colorHex != hex { $0.colorHex = hex } }
        try save()
    }

    func setOverridesCalendarColor(_ overrides: Bool, ofCategory id: UUID) throws {
        let records = try records(of: id)
        records.forEach { if $0.overridesCalendarColor != overrides { $0.overridesCalendarColor = overrides } }
        try save()
    }

    func setPrefixes(_ prefixes: [String], ofCategory id: UUID) throws {
        let records = try records(of: id)
        let stored = CategoryPrefixes.stored(prefixes)
        records.forEach { if $0.prefixes != stored { $0.prefixes = stored } }
        try save()
    }

    func reorderCategories(_ ids: [UUID]) throws {
        let orders = CategoryRules.reordered(categories(), first: ids)
        for record in categoryRecords() {
            if let order = orders[record.identifier], record.order != order { record.order = order }
        }
        try save()
    }

    func deleteCategory(_ id: UUID) throws {
        let records = try records(of: id)
        records.forEach { context.delete($0) }
        assignmentRecords().filter { $0.categoryID == id }.forEach { context.delete($0) }
        try save()
    }

    // MARK: Assignments

    func assign(_ categoryID: UUID, to key: EventKey, scope: CategoryScope) throws {
        _ = try records(of: categoryID)
        try changeAssignments { $0.assign(categoryID, to: key, scope: scope) }
    }

    func unassign(_ categoryID: UUID, from key: EventKey, scope: CategoryScope) throws {
        try changeAssignments { $0.unassign(categoryID, from: key, scope: scope) }
    }

    /// Applies the core rules to the current assignments, then writes only the difference.
    private func changeAssignments(_ change: (inout CategoryAssignments) -> Void) throws {
        let records = assignmentRecords()
        let before = CategoryAssignments(records.map(\.value))
        var after = before
        change(&after)
        let wanted = Set(after.all)
        var kept = Set<CategoryAssignment>()
        for record in records {
            // Records that are no longer wanted, and duplicates of kept ones, go.
            if wanted.contains(record.value) && kept.insert(record.value).inserted { continue }
            context.delete(record)
        }
        for assignment in wanted.subtracting(kept) { context.insert(CategoryAssignmentRecord(assignment)) }
        try save()
    }

    // MARK: Helpers

    private func records(of id: UUID) throws -> [CategoryRecord] {
        let found = categoryRecords().filter { $0.identifier == id }
        guard !found.isEmpty else { throw CategoryStoreError.categoryNotFound }
        return found
    }

    private func save() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw CategoryStoreError.system(error.localizedDescription)
        }
        continuation.yield()
    }
}

extension CloudAccount {
    init(_ status: CKAccountStatus) {
        switch status {
        case .available: self = .available
        case .noAccount, .restricted: self = .absent
        case .temporarilyUnavailable, .couldNotDetermine: self = .uncertain
        @unknown default: self = .uncertain
        }
    }
}

/// Reports every CloudKit import that ended, with its store's identifier, from
/// `NSPersistentCloudKitContainer.eventChangedNotification`, which SwiftData's synced container posts too
/// (each event twice: when it starts, without an end date, and when it ends). Created before the container
/// opens, so no event is missed; `onImportEnded` is set by the store on the main queue before any event is
/// delivered there.
final class CloudImportEvents {
    /// Called on the main queue with the store identifier and whether the import succeeded.
    var onImportEnded: ((String, Bool) -> Void)?
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(forName: NSPersistentCloudKitContainer.eventChangedNotification,
                                                          object: nil, queue: .main) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event,
                  event.type == .import, event.endDate != nil else { return }
            self?.onImportEnded?(event.storeIdentifier, event.succeeded)
        }
    }

    deinit { observer.map(NotificationCenter.default.removeObserver) }
}

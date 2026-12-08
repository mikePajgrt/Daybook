import DaybookCore
import Foundation
import OSLog
import CoreData
import SwiftData

/// Opens the category storage. Sync is on only when the build names a CloudKit container
/// (Info.plist `DaybookCloudKitContainer`, from the build setting `DAYBOOK_CLOUDKIT_CONTAINER`,
/// empty by default). The synced and the device-only store are separate files: when the synced one
/// opens, whatever the device-only one holds is moved into it, so nothing made before sync is lost.
/// If the synced store does not open, the device-only one is used and the sync line says so.
enum CategoryContainer {
    static let infoKey = "DaybookCloudKitContainer"
    static let environmentKey = "DaybookCloudKitEnvironment"
    private static let log = Logger(subsystem: "app.trim.daybook", category: "categories")

    static var schema: Schema { Schema([CategoryRecord.self, CategoryAssignmentRecord.self]) }

    /// The CloudKit container this build syncs with, or `nil` for device-only storage.
    static func cloudContainerID(in bundle: Bundle = .main) -> String? {
        guard let value = bundle.object(forInfoDictionaryKey: infoKey) as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        // An unexpanded "$(…)" means the build setting is missing.
        guard !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { return nil }
        return trimmed
    }

    /// The CloudKit environment this build is signed for: "Production" or "Development" (also when unset).
    static func cloudEnvironment(in bundle: Bundle = .main) -> String {
        let value = (bundle.object(forInfoDictionaryKey: environmentKey) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value == "Production" ? "Production" : "Development"
    }

    /// The synced store's file name (without extension). A store carries one environment's sync state,
    /// so each environment has its own file. Release builds in Production (TestFlight, App Store) keep
    /// the original "Categories-cloud", which installed builds already have; a locally built Debug app
    /// pointed at Production gets its own file, so it never reuses a file a Development build synced.
    static func cloudStoreName(environment: String, debugBuild: Bool) -> String {
        guard environment == "Production" else { return "Categories-cloud-development" }
        return debugBuild ? "Categories-cloud-production-debug" : "Categories-cloud"
    }

    private static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    /// The store the app uses: synced, device-only, or (when nothing can be opened) memory.
    static func makeStore(cloudContainerID: String? = cloudContainerID()) -> CategoryStore {
        if let cloudContainerID {
            do {
                // Before the container opens, so its first events are not missed.
                let importEvents = CloudImportEvents()
                let configuration = cloudConfiguration(cloudContainerID)
                let container = try ModelContainer(for: schema, configurations: configuration)
                moveDeviceOnlyCategories(into: container)
                let storeID = storeIdentifier(at: configuration.url)
                if storeID == nil { log.error("The synced category store has no identifier; categories stay in the app") }
                return SwiftDataCategoryStore(container: container, cloudContainerID: cloudContainerID,
                                              storeID: storeID, importEvents: importEvents)
            } catch {
                log.error("The synced category store did not open: \(error.localizedDescription, privacy: .public)")
            }
        }
        do {
            let container = try ModelContainer(for: schema, configurations: localConfiguration())
            let role = deviceOnlyRole(cloudContainerID: cloudContainerID)
            return SwiftDataCategoryStore(container: container, cloudContainerID: nil, state: role.state,
                                          isFallback: role.isFallback)
        } catch {
            log.error("The category store did not open: \(error.localizedDescription, privacy: .public)")
            return InMemoryCategoryStore(syncState: .notSaved)
        }
    }

    /// The device-only store is the build's choice when it syncs nothing, and a fallback when this build syncs
    /// (`cloudContainerID` set) but the synced store did not open: then it may lack categories from other devices.
    static func deviceOnlyRole(cloudContainerID: String?) -> (state: CategorySyncState, isFallback: Bool) {
        cloudContainerID == nil ? (.localOnly, false) : (.iCloudUnavailable, true)
    }

    /// The identifier of the store file at `url` (`NSStoreUUIDKey`): what the store's CloudKit events carry as
    /// `storeIdentifier`. A new file has a new one. `nil` when the file has no readable metadata.
    static func storeIdentifier(at url: URL) -> String? {
        let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        return metadata?[NSStoreUUIDKey] as? String
    }

    // MARK: Configurations

    private static var directory: URL {
        let url = URL.applicationSupportDirectory.appending(path: "Daybook", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static var localURL: URL { directory.appending(path: "Categories-local.store") }

    private static func localConfiguration() -> ModelConfiguration {
        // `.none` explicitly: with iCloud entitlements SwiftData would otherwise sync this store too.
        ModelConfiguration("Categories-local", schema: schema, url: localURL, cloudKitDatabase: .none)
    }

    private static func cloudConfiguration(_ id: String) -> ModelConfiguration {
        let environment = cloudEnvironment()
        let name = cloudStoreName(environment: environment, debugBuild: isDebugBuild)
        log.info("Synced categories: \(id, privacy: .public), \(environment, privacy: .public), \(name, privacy: .public).store")
        return ModelConfiguration(name, schema: schema, url: directory.appending(path: "\(name).store"),
                                  cloudKitDatabase: .private(id))
    }

    // MARK: Moving device-only data in

    /// Moves every category and assignment of the device-only store into `container` and empties
    /// the device-only store.
    private static func moveDeviceOnlyCategories(into container: ModelContainer) {
        guard FileManager.default.fileExists(atPath: localURL.path(percentEncoded: false)),
              let local = try? ModelContainer(for: schema, configurations: localConfiguration()) else { return }
        do {
            let moved = try moveCategories(from: local, into: container)
            if moved.categories > 0 || moved.assignments > 0 {
                log.info("Moved \(moved.categories) categories and \(moved.assignments) assignments into the synced store")
            }
        } catch {
            log.error("Moving device-only categories failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Moves everything `source` holds into `target` and then empties `source`. Same ids and same
    /// assignments are not copied twice; a category whose name the target already has joins it
    /// (see `CategoryMerge`). The source is emptied only after the target saved. Returns what was inserted.
    @discardableResult
    static func moveCategories(from source: ModelContainer, into target: ModelContainer) throws -> (categories: Int, assignments: Int) {
        let from = ModelContext(source)
        let into = ModelContext(target)
        let localCategories = try from.fetch(FetchDescriptor<CategoryRecord>())
        let localAssignments = try from.fetch(FetchDescriptor<CategoryAssignmentRecord>())
        guard !localCategories.isEmpty || !localAssignments.isEmpty else { return (0, 0) }
        let plan = CategoryMerge.plan(
            local: localCategories.map(\.value), localAssignments: localAssignments.map(\.value),
            into: try into.fetch(FetchDescriptor<CategoryRecord>()).map(\.value),
            existingAssignments: try into.fetch(FetchDescriptor<CategoryAssignmentRecord>()).map(\.value))
        plan.categories.forEach { into.insert(CategoryRecord($0)) }
        plan.assignments.forEach { into.insert(CategoryAssignmentRecord($0)) }
        try into.save()
        // Only after the synced store has them.
        localCategories.forEach { from.delete($0) }
        localAssignments.forEach { from.delete($0) }
        try from.save()
        return (plan.categories.count, plan.assignments.count)
    }
}

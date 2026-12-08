import CloudKit
import CoreData
import DaybookCore
import Foundation
import SwiftData
import Testing

/// `SwiftDataCategoryStore` and the move from device-only into synced storage, on in-memory containers.
/// CloudKit is not involved: these containers have no CloudKit database.
@MainActor
@Suite struct SwiftDataCategoryStoreTests {
    private static func container() throws -> ModelContainer {
        try ModelContainer(for: CategoryContainer.schema,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private func store(_ container: ModelContainer? = nil) throws -> SwiftDataCategoryStore {
        SwiftDataCategoryStore(container: try container ?? Self.container(), cloudContainerID: nil, state: .localOnly)
    }

    private let monday = Date(timeIntervalSince1970: 1_794_900_000)

    @Test func startsEmptyAndDeviceOnly() throws {
        let store = try store()
        #expect(store.categories().isEmpty)
        #expect(store.assignments().isEmpty)
        #expect(store.syncState == .localOnly)
    }

    @Test func createAppendsTrimmedAndRejectsBadNames() throws {
        let store = try store()
        let first = try store.createCategory(name: "  Porady ", symbol: "person.2")
        let second = try store.createCategory(name: "Děti", symbol: "figure.and.child.holdinghands")
        #expect(first.name == "Porady")
        #expect(store.categories().map(\.name) == ["Porady", "Děti"])
        #expect(second.order > first.order)
        #expect(throws: CategoryStoreError.invalidName([.duplicate])) { try store.createCategory(name: "PORADY", symbol: "tag") }
        #expect(throws: CategoryStoreError.invalidName([.empty])) { try store.createCategory(name: "  ", symbol: "tag") }
        #expect(throws: CategoryStoreError.invalidSymbol) { try store.createCategory(name: "Sport", symbol: " ") }
        #expect(store.categories().count == 2)
    }

    @Test func renameAndSymbolChange() throws {
        let store = try store()
        let category = try store.createCategory(name: "Porady", symbol: "person.2")
        _ = try store.createCategory(name: "Zdraví", symbol: "heart")
        try store.renameCategory(category.id, to: "Schůzky")
        try store.setSymbol("briefcase", ofCategory: category.id)
        let found = try #require(store.categories().first { $0.id == category.id })
        #expect(found.name == "Schůzky" && found.symbol == "briefcase")
        #expect(throws: CategoryStoreError.invalidName([.duplicate])) { try store.renameCategory(category.id, to: "zdravi") }
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.renameCategory(UUID(), to: "Nic") }
    }

    @Test func theHiddenMarkIsKeptAndReadBack() throws {
        let container = try Self.container()
        let store = try store(container)
        let children = try store.createCategory(name: "Děti", symbol: "house")
        let meetings = try store.createCategory(name: "Porady", symbol: "person.2")
        #expect(!children.isHidden && !meetings.isHidden)
        try store.setHidden(true, ofCategory: children.id)
        let again = try self.store(container)
        #expect(again.categories().map(\.isHidden) == [true, false])
        try again.setHidden(false, ofCategory: children.id)
        #expect(try self.store(container).categories().allSatisfy { !$0.isHidden })
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.setHidden(true, ofCategory: UUID()) }
        // Renaming keeps the mark.
        try store.setHidden(true, ofCategory: meetings.id)
        try store.renameCategory(meetings.id, to: "Schůzky")
        #expect(store.categories().first { $0.id == meetings.id }?.isHidden == true)
    }

    @Test func theColourIsKeptAsHexAndReadBack() throws {
        let container = try Self.container()
        let store = try store(container)
        let children = try store.createCategory(name: "Děti", symbol: "house")
        #expect(children.color == nil)
        let teal = Palette.calendarPresets[4]
        try store.setColor(teal, ofCategory: children.id)
        #expect(try self.store(container).categories().first?.color?.hexString == teal.hexString)
        try store.setColor(nil, ofCategory: children.id)
        #expect(try self.store(container).categories().first?.color == nil)
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.setColor(teal, ofCategory: UUID()) }
    }

    @Test func theOverrideIsKeptAndReadBack() throws {
        let container = try Self.container()
        let store = try store(container)
        let travel = try store.createCategory(name: "Cestování", symbol: "airplane")
        #expect(!travel.overridesCalendarColor)
        try store.setOverridesCalendarColor(true, ofCategory: travel.id)
        #expect(try self.store(container).categories().first?.overridesCalendarColor == true)
        try store.setOverridesCalendarColor(false, ofCategory: travel.id)
        #expect(try self.store(container).categories().first?.overridesCalendarColor == false)
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.setOverridesCalendarColor(true, ofCategory: UUID()) }
    }

    @Test func prefixesAreStoredNormalisedAndReadBack() throws {
        let container = try Self.container()
        let store = try store(container)
        let children = try store.createCategory(name: "Děti", symbol: "house")
        #expect(children.prefixes.isEmpty)
        try store.setPrefixes([" Kuba: ", "kuba:", "", "Ema:"], ofCategory: children.id)
        #expect(try self.store(container).categories().first?.prefixes == ["Kuba:", "Ema:"])
        try store.setPrefixes([], ofCategory: children.id)
        #expect(try self.store(container).categories().first?.prefixes == [])
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.setPrefixes(["x"], ofCategory: UUID()) }
    }

    /// A store written before `isHidden` existed (the same entities without that attribute, written by
    /// Core Data) opens with the current schema by lightweight migration and reads as not hidden.
    @Test func aStoreFromBeforeTheHiddenMarkOpensWithEverythingVisible() throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "DaybookMigration-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "Categories-local.store")

        func attribute(_ name: String, _ type: NSAttributeType, optional: Bool = false) -> NSAttributeDescription {
            let attribute = NSAttributeDescription()
            attribute.name = name
            attribute.attributeType = type
            attribute.isOptional = optional
            return attribute
        }
        let category = NSEntityDescription()
        category.name = "CategoryRecord"
        category.properties = [attribute("identifier", .UUIDAttributeType), attribute("name", .stringAttributeType),
                               attribute("symbol", .stringAttributeType), attribute("order", .integer64AttributeType)]
        let assignment = NSEntityDescription()
        assignment.name = "CategoryAssignmentRecord"
        assignment.properties = [attribute("categoryID", .UUIDAttributeType), attribute("externalID", .stringAttributeType),
                                 attribute("occurrenceStart", .dateAttributeType, optional: true)]
        let old = NSManagedObjectModel()
        old.entities = [category, assignment]

        let id = UUID()
        do {
            let coordinator = NSPersistentStoreCoordinator(managedObjectModel: old)
            let persistent = try coordinator.addPersistentStore(type: .sqlite, at: url)
            let context = NSManagedObjectContext(.mainQueue)
            context.persistentStoreCoordinator = coordinator
            let record = NSManagedObject(entity: category, insertInto: context)
            record.setValue(id, forKey: "identifier")
            record.setValue("Porady", forKey: "name")
            record.setValue("person.2", forKey: "symbol")
            record.setValue(0, forKey: "order")
            try context.save()
            try coordinator.remove(persistent)
        }

        let container = try ModelContainer(for: CategoryContainer.schema,
                                           configurations: ModelConfiguration(schema: CategoryContainer.schema, url: url,
                                                                              cloudKitDatabase: .none))
        let store = try store(container)
        #expect(store.categories() == [Category(id: id, name: "Porady", symbol: "person.2", order: 0)])
        #expect(store.categories().first?.isHidden == false)
        #expect(store.categories().first?.color == nil)
        #expect(store.categories().first?.overridesCalendarColor == false)
        #expect(store.categories().first?.prefixes == [])
        try store.setHidden(true, ofCategory: id)
        #expect(try self.store(container).categories().first?.isHidden == true)
    }

    @Test func reorderPutsTheListedFirst() throws {
        let store = try store()
        let a = try store.createCategory(name: "A", symbol: "tag")
        let b = try store.createCategory(name: "B", symbol: "tag")
        let c = try store.createCategory(name: "C", symbol: "tag")
        try store.reorderCategories([c.id, a.id])
        #expect(store.categories().map(\.id) == [c.id, a.id, b.id])
    }

    @Test func seriesAndOccurrenceAssignmentsAndLookup() throws {
        let store = try store()
        let meetings = try store.createCategory(name: "Porady", symbol: "person.2")
        let focus = try store.createCategory(name: "Soustředění", symbol: "scope")
        let week = 7 * 86_400.0
        let first = EventKey(externalID: "series", occurrenceStart: monday)
        let second = EventKey(externalID: "series", occurrenceStart: monday.addingTimeInterval(week))
        try store.assign(meetings.id, to: first, scope: .series)
        try store.assign(focus.id, to: second, scope: .occurrence)
        #expect(store.assignments().categoryIDs(for: first) == [meetings.id])
        #expect(store.assignments().categoryIDs(for: second) == [meetings.id, focus.id])
        // The occurrence's own category overrides the series' (0.2.7 added it to the series' instead).
        #expect(store.category(for: second)?.name == "Soustředění")
        #expect(store.category(for: first)?.name == "Porady")
        // Assigning to the series absorbs the occurrence's own assignment of the same category.
        try store.assign(focus.id, to: first, scope: .series)
        #expect(store.assignments().all.filter { $0.scope == .occurrence }.isEmpty)
        try store.unassign(focus.id, from: second, scope: .series)
        #expect(store.assignments().categoryIDs(for: second) == [meetings.id])
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.assign(UUID(), to: first, scope: .series) }
    }

    @Test func deleteRemovesTheCategoryAndItsAssignments() throws {
        let store = try store()
        let meetings = try store.createCategory(name: "Porady", symbol: "person.2")
        let health = try store.createCategory(name: "Zdraví", symbol: "heart")
        let key = EventKey(externalID: "e", occurrenceStart: monday)
        try store.assign(meetings.id, to: key, scope: .series)
        try store.assign(health.id, to: key, scope: .series)
        try store.deleteCategory(meetings.id)
        #expect(store.categories().map(\.name) == ["Zdraví"])
        #expect(store.assignments().categoryIDs(for: key) == [health.id])
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.deleteCategory(meetings.id) }
    }

    @Test func dataSurvivesANewContextOnTheSameContainer() throws {
        let container = try Self.container()
        let first = try store(container)
        let category = try first.createCategory(name: "Porady", symbol: "person.2")
        try first.assign(category.id, to: EventKey(externalID: "e", occurrenceStart: monday), scope: .series)
        let second = try store(container)
        #expect(second.categories().map(\.name) == ["Porady"])
        #expect(second.assignments().all.count == 1)
    }

    @Test func duplicateRecordsFromASyncRaceReadAsOne() throws {
        let container = try Self.container()
        let context = ModelContext(container)
        let category = Category(name: "Porady", symbol: "person.2", order: 0)
        context.insert(CategoryRecord(category))
        context.insert(CategoryRecord(category))
        let assignment = CategoryAssignment(categoryID: category.id, externalID: "e", occurrenceStart: nil)
        context.insert(CategoryAssignmentRecord(assignment))
        context.insert(CategoryAssignmentRecord(assignment))
        try context.save()
        let store = try store(container)
        #expect(store.categories().count == 1)
        #expect(store.assignments().all == [assignment])
        // A rename reaches both copies; an assignment change writes away the duplicate.
        try store.renameCategory(category.id, to: "Schůzky")
        #expect(try ModelContext(container).fetch(FetchDescriptor<CategoryRecord>()).allSatisfy { $0.name == "Schůzky" })
        try store.assign(category.id, to: EventKey(externalID: "f", occurrenceStart: monday), scope: .series)
        #expect(try ModelContext(container).fetch(FetchDescriptor<CategoryAssignmentRecord>()).count == 2)
    }

    @Test func everyWriteEmitsAChange() async throws {
        let store = try store()
        var iterator = store.changes.makeAsyncIterator()
        let category = try store.createCategory(name: "Porady", symbol: "person.2")
        #expect(await iterator.next() != nil)
        try store.assign(category.id, to: EventKey(externalID: "e", occurrenceStart: monday), scope: .series)
        #expect(await iterator.next() != nil)
        try store.deleteCategory(category.id)
        #expect(await iterator.next() != nil)
    }

    @Test func deviceOnlyDataMovesIntoTheSyncedStore() throws {
        let local = try Self.container()
        let synced = try Self.container()
        let localStore = try store(local)
        let syncedStore = try store(synced)
        let meetings = try localStore.createCategory(name: "Porady", symbol: "person.2")
        let travel = try localStore.createCategory(name: "Cestování", symbol: "airplane")
        let existing = try syncedStore.createCategory(name: "porady", symbol: "briefcase")
        let key = EventKey(externalID: "e", occurrenceStart: monday)
        try localStore.assign(meetings.id, to: key, scope: .series)
        try localStore.assign(travel.id, to: key, scope: .occurrence)

        let moved = try CategoryContainer.moveCategories(from: local, into: synced)

        #expect(moved.categories == 1)
        #expect(moved.assignments == 2)
        let after = try store(synced)
        // "Porady" joins the synced store's "porady"; "Cestování" moves in after it.
        #expect(after.categories().map(\.name) == ["porady", "Cestování"])
        #expect(after.assignments().categoryIDs(for: key) == [existing.id, travel.id])
        let emptied = try store(local)
        #expect(emptied.categories().isEmpty && emptied.assignments().isEmpty)
        // Moving again finds nothing to move.
        #expect(try CategoryContainer.moveCategories(from: local, into: synced) == (0, 0))
    }

    @Test func aChosenDeviceOnlyStoreReadsReliablyAFallbackDoesNot() throws {
        let chosen = SwiftDataCategoryStore(container: try Self.container(), cloudContainerID: nil, state: .localOnly)
        _ = chosen.categories()
        _ = chosen.assignments()
        #expect(chosen.readsReliably)
        let fallback = SwiftDataCategoryStore(container: try Self.container(), cloudContainerID: nil,
                                              state: .iCloudUnavailable, isFallback: true)
        _ = fallback.categories()
        _ = fallback.assignments()
        #expect(!fallback.readsReliably)
    }

    @Test func theDeviceOnlyStoreIsAFallbackOnlyWhenTheBuildSyncs() {
        let chosen = CategoryContainer.deviceOnlyRole(cloudContainerID: nil)
        #expect(chosen.state == .localOnly)
        #expect(!chosen.isFallback)
        let fallback = CategoryContainer.deviceOnlyRole(cloudContainerID: "iCloud.app.trim.daybook")
        #expect(fallback.state == .iCloudUnavailable)
        #expect(fallback.isFallback)
    }

    /// The identifier the store's CloudKit events carry (`NSStoreUUIDKey`): the same for the file every time it
    /// opens, another one for a new file, none for a missing file.
    @Test func aStoreFileKeepsItsIdentifierAndANewFileGetsAnother() throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "DaybookStoreID-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func open(_ name: String) throws -> URL {
            let url = folder.appending(path: "\(name).store")
            let container = try ModelContainer(for: CategoryContainer.schema, configurations: ModelConfiguration(
                name, schema: CategoryContainer.schema, url: url, cloudKitDatabase: .none))
            _ = SwiftDataCategoryStore(container: container, cloudContainerID: nil, state: .localOnly).categories()
            return url
        }
        let first = try #require(CategoryContainer.storeIdentifier(at: try open("A")))
        #expect(CategoryContainer.storeIdentifier(at: try open("A")) == first)
        let other = try #require(CategoryContainer.storeIdentifier(at: try open("B")))
        #expect(other != first)
        #expect(CategoryContainer.storeIdentifier(at: folder.appending(path: "missing.store")) == nil)
    }

    @Test func theAccountStatusDecidesWhetherAnImportIsAwaited() {
        #expect(CloudAccount(CKAccountStatus.available) == .available)
        #expect(CloudAccount(CKAccountStatus.noAccount) == .absent)
        #expect(CloudAccount(CKAccountStatus.restricted) == .absent)
        #expect(CloudAccount(CKAccountStatus.temporarilyUnavailable) == .uncertain)
        #expect(CloudAccount(CKAccountStatus.couldNotDetermine) == .uncertain)
    }

    @Test func anImportDoesNotMakeADeviceOnlyStoreReliableOrUnreliable() throws {
        let defaults = UserDefaults(suiteName: "SwiftDataCategoryStoreTests-\(UUID().uuidString)")!
        let fallback = SwiftDataCategoryStore(container: try Self.container(), cloudContainerID: nil,
                                              state: .iCloudUnavailable, isFallback: true, storeID: "S",
                                              defaults: defaults)
        fallback.importEnded(store: "S", succeeded: true)
        #expect(!fallback.readsReliably)
        let chosen = SwiftDataCategoryStore(container: try Self.container(), cloudContainerID: nil, state: .localOnly,
                                            storeID: "S", defaults: defaults)
        chosen.importEnded(store: "S", succeeded: false)
        #expect(chosen.readsReliably)
    }
}

import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct CategoryPrefixesTests {
    private let children = Category(name: "Děti", symbol: "house", order: 2, prefixes: ["Kuba:", "Ema:"])
    private let sport = Category(name: "Sport", symbol: "figure.run", order: 1, prefixes: ["Kuba: florbal"])
    private let meetings = Category(name: "Porady", symbol: "person.2", order: 0)

    // MARK: Normalising

    @Test func normalisingSplitsTrimsAndDropsEmpties() {
        #expect(CategoryPrefixes.normalized(" Kuba: ;; Ema:;  ; ") == ["Kuba:", "Ema:"])
        #expect(CategoryPrefixes.normalized("") == [])
        #expect(CategoryPrefixes.normalized(";;") == [])
    }

    @Test func normalisingKeepsTheFirstSpellingOfFoldedDuplicates() {
        #expect(CategoryPrefixes.normalized("Šimon:; šimon:; SIMON:; Ema:") == ["Šimon:", "Ema:"])
        #expect(CategoryPrefixes.normalized(["Ema:", "ema:"]) == ["Ema:"])
    }

    @Test func storingJoinsTheNormalisedList() {
        #expect(CategoryPrefixes.stored(["Kuba:", " kuba: ", "Ema:"]) == "Kuba:;Ema:")
        #expect(CategoryPrefixes.normalized(CategoryPrefixes.stored(["Kuba:", "Ema:"])) == ["Kuba:", "Ema:"])
        #expect(Category(name: "a", symbol: "b", order: 0, prefixes: [" x ", "X", ""]).prefixes == ["x"])
    }

    @Test func foldingIgnoresLocale() {
        #expect(CategoryPrefixes.folded("ŘÍJEN Ěé") == "rijen ee")
        // The Turkish dotted I is not treated specially, whatever the device's locale.
        #expect(CategoryPrefixes.folded("I") == "i")
    }

    // MARK: Matching

    @Test func aTitleMatchesFoldedAfterLeadingWhitespace() {
        #expect(CategoryPrefixes.matches("Kuba: florbal", prefix: "Kuba:"))
        #expect(CategoryPrefixes.matches("  kuba: florbal", prefix: "Kuba:"))
        #expect(CategoryPrefixes.matches("Šimon: kroužek", prefix: "simon:"))
        #expect(!CategoryPrefixes.matches("Jakub: florbal", prefix: "Kuba:"))
        #expect(!CategoryPrefixes.matches("Kuba florbal", prefix: "Kuba:"))
        #expect(!CategoryPrefixes.matches("Kuba:", prefix: ""))
        // A literal string: no pattern characters.
        #expect(!CategoryPrefixes.matches("Kuba: x", prefix: "K.*"))
        #expect(CategoryPrefixes.matches("K.* x", prefix: "K.*"))
    }

    @Test func theLongestPrefixWins() {
        let categories = [meetings, sport, children]
        #expect(CategoryPrefixes.category(for: "Kuba: florbal v hale", among: categories)?.name == "Sport")
        #expect(CategoryPrefixes.category(for: "Kuba: plavání", among: categories)?.name == "Děti")
        #expect(CategoryPrefixes.category(for: "Ema: lékař", among: categories)?.name == "Děti")
        #expect(CategoryPrefixes.category(for: "Porada", among: categories) == nil)
    }

    /// The same prefix on two categories (it can arrive through sync): the first in sidebar order, no crash.
    @Test func onATieTheFirstInSidebarOrderWins() {
        let first = Category(name: "A", symbol: "a", order: 5, prefixes: ["Ema:"])
        let second = Category(name: "B", symbol: "b", order: 1, prefixes: ["ema:"])
        #expect(CategoryPrefixes.category(for: "Ema: x", among: [first, second])?.name == "B")
    }

    // MARK: Deciding

    @Test func onlyAnEmptyCategoryIsFilled() {
        let categories = [meetings, children]
        func decide(_ title: String, previous: String?, current: UUID? = nil, cleared: Bool = false) -> UUID? {
            CategoryPrefixes.autoCategory(title: title, previousTitle: previous, isNew: previous == nil,
                                          current: current, clearedByUser: cleared, among: categories)
        }
        #expect(decide("Kuba: test", previous: nil) == children.id)
        #expect(decide("Kuba: test", previous: "Test") == children.id)
        // The title did not change: nothing runs.
        #expect(decide("Kuba: test", previous: "Kuba: test") == nil)
        // An existing or chosen category is never replaced.
        #expect(decide("Kuba: test", previous: nil, current: meetings.id) == nil)
        #expect(decide("Kuba: test", previous: "Test", current: meetings.id) == nil)
        // Cleared by the person in this editor: not filled in again.
        #expect(decide("Kuba: test", previous: "Test", cleared: true) == nil)
        #expect(decide("Nákup", previous: nil) == nil)
    }

    // MARK: Conflicts

    @Test func aPrefixOfAnotherCategoryConflicts() {
        let categories = [meetings, sport, children]
        let found = CategoryPrefixes.conflicts(["kuba:", "Pepa:"], editing: nil, among: categories)
        #expect(found == [CategoryPrefixes.Conflict(prefix: "kuba:", category: children)])
        // Only exact folded equality: a longer or shorter prefix is fine.
        #expect(CategoryPrefixes.conflicts(["Kuba", "Kuba: florbal v hale"], editing: nil, among: categories).isEmpty)
    }

    @Test func aCategoryDoesNotConflictWithItself() {
        let categories = [meetings, sport, children]
        #expect(CategoryPrefixes.conflicts(["Kuba:", "EMA:"], editing: children.id, among: categories).isEmpty)
        // Two others with the same prefix (arrived through sync): one conflict, naming the first in sidebar order.
        let twin = Category(name: "Dvojče", symbol: "a", order: 9, prefixes: ["Kuba:"])
        let found = CategoryPrefixes.conflicts(["Kuba:"], editing: nil, among: categories + [twin])
        #expect(found.map(\.category.name) == ["Děti"])
    }

    // MARK: Storing

    @Test func decodesCategoriesFromBeforePrefixesAsWithoutAny() throws {
        let old = #"{"id":"00000000-0000-4000-8000-000000000001","name":"Porady","symbol":"person.2","order":0}"#
        let decoded = try JSONDecoder().decode(Category.self, from: Data(old.utf8))
        #expect(decoded.prefixes.isEmpty)
        let round = try JSONDecoder().decode(Category.self, from: JSONEncoder().encode(children))
        #expect(round.prefixes == ["Kuba:", "Ema:"])
    }

    @Test func theInMemoryStoreKeepsNormalisedPrefixes() throws {
        let store = InMemoryCategoryStore()
        let made = try store.createCategory(name: "Děti", symbol: "house")
        try store.setPrefixes([" Kuba: ", "kuba:", "Ema:"], ofCategory: made.id)
        #expect(store.categories().first?.prefixes == ["Kuba:", "Ema:"])
    }

    @Test func theDemoChildrenHaveTheirPrefixes() {
        #expect(DemoData.categories.first { $0.name == "Děti" }?.prefixes == ["Kuba:", "Ema:"])
        #expect(DemoData.categories.filter { !$0.prefixes.isEmpty }.count == 1)
    }
}

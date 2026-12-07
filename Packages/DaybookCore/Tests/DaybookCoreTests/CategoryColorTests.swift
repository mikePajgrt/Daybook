import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct CategoryColorTests {
    private let red = Palette.calendarPresets[0]
    private let teal = Palette.calendarPresets[4]
    private let plain = Category(name: "Porady", symbol: "person.2", order: 0)
    private let children = Category(name: "Děti", symbol: "house", order: 1, color: Palette.calendarPresets[6])
    private let travel = Category(name: "Cestování", symbol: "airplane", order: 2, color: Palette.calendarPresets[4])

    // MARK: Which colour a title takes

    /// The event's one category decides; older data with several goes through the resolver.
    private func resolved(_ stored: [Category], order: [Category]) -> Category? {
        let key = EventKey(externalID: "e", occurrenceStart: Date(timeIntervalSince1970: 0))
        let assignments = CategoryAssignments(stored.map { CategoryAssignment(categoryID: $0.id, externalID: "e", occurrenceStart: nil) })
        let id = assignments.categoryID(for: key, order: order.map(\.id))
        return order.first { $0.id == id }
    }

    @Test func aTitleWithoutAColouredCategoryHasNoColour() {
        #expect(resolved([], order: [plain, children])?.color == nil)
        #expect(resolved([plain], order: [plain, children])?.color == nil)
    }

    @Test func theResolvedCategoryAloneDecides() {
        #expect(resolved([travel, children], order: [plain, children, travel])?.color == children.color)
        // The first in sidebar order has no colour: the title has none, a later coloured one does not count.
        #expect(resolved([plain, travel], order: [plain, children, travel])?.color == nil)
    }

    // MARK: Storing

    @Test func decodesCategoriesFromBeforeColoursAsWithoutOne() throws {
        let id = UUID()
        let old = Data(#"{"id":"\#(id.uuidString)","name":"Porady","symbol":"person.2","order":3,"isHidden":true}"#.utf8)
        let decoded = try JSONDecoder().decode(Category.self, from: old)
        #expect(decoded == Category(id: id, name: "Porady", symbol: "person.2", order: 3, isHidden: true))
        #expect(decoded.color == nil)
        let coloured = Category(id: id, name: "Děti", symbol: "house", order: 1, color: teal)
        #expect(try JSONDecoder().decode(Category.self, from: JSONEncoder().encode(coloured)) == coloured)
    }

    @Test func hexStringsReadBack() {
        #expect(RGBA(hexString: "#0e1a3a") == RGBA(hex: 0x0e1a3a))
        #expect(RGBA(hexString: "F4F1EA") == RGBA(hex: 0xf4f1ea))
        for preset in Palette.calendarPresets {
            let back = RGBA(hexString: preset.hexString)
            #expect(back?.hexString == preset.hexString)
        }
        for bad in ["", "#", "#12345", "#1234567", "#12345g", "red"] { #expect(RGBA(hexString: bad) == nil, "\(bad)") }
    }

    @Test func theInMemoryStoreKeepsTheColour() throws {
        let store = InMemoryCategoryStore()
        let made = try store.createCategory(name: "Děti", symbol: "house")
        #expect(made.color == nil)
        let before = store.emittedChanges
        try store.setColor(teal, ofCategory: made.id)
        #expect(store.categories().first?.color == teal)
        #expect(store.emittedChanges == before + 1)
        try store.setColor(nil, ofCategory: made.id)
        #expect(store.categories().first?.color == nil)
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.setColor(red, ofCategory: UUID()) }
    }

    @Test func someDemoCategoriesHaveColoursAndSomeDoNot() {
        #expect(DemoData.categories.contains { $0.color != nil })
        #expect(DemoData.categories.contains { $0.color == nil })
    }

    // MARK: Legibility

    /// Presets, extremes and colours close to each ground.
    private static let samples: [RGBA] = Palette.calendarPresets + [
        RGBA(r: 1, g: 1, b: 0), RGBA(r: 1, g: 1, b: 1), RGBA(r: 0, g: 0, b: 0), RGBA(r: 0.1, g: 0.1, b: 0.4),
        RGBA(r: 0.95, g: 0.93, b: 0.9), Palette.midnight, Palette.porcelain
    ]

    @Test func titlesHoldTextContrastOnTheGroundAndTheWeekendVeil() {
        for (name, p) in ColorThemeTests.palettes {
            let veiled = p.weekend.composited(over: p.ground)
            for increased in [false, true] {
                let minimum = increased ? 7.0 : 4.5
                for color in Self.samples {
                    let title = p.categoryTitleOnGround(color, increased: increased)
                    #expect(title.contrast(with: p.ground) >= minimum - 0.01, "\(name) \(color.hexString) ground")
                    #expect(title.contrast(with: veiled) >= minimum - 0.01, "\(name) \(color.hexString) weekend")
                }
            }
        }
    }

    @Test func titlesHoldTextContrastOnBlockFills() {
        for (name, p) in ColorThemeTests.palettes {
            for increased in [false, true] {
                let minimum = increased ? 7.0 : 4.5
                for calendar in Palette.calendarPresets {
                    for fill in [p.blockFill(calendar, increased: increased), p.passedBlockFill(calendar, increased: increased)] {
                        for color in Self.samples {
                            let title = p.categoryTitle(color, on: fill, inBlock: true, increased: increased)
                            // 7:1 is out of reach on some light fills of grey dark themes: then as close as white or black gets.
                            let reachable = max(RGBA(r: 1, g: 1, b: 1).contrast(with: fill),
                                                RGBA(r: 0, g: 0, b: 0).contrast(with: fill))
                            #expect(title.contrast(with: fill) >= min(minimum, reachable) - 0.01,
                                    "\(name) \(increased) \(color.hexString) block \(title.contrast(with: fill))")
                        }
                    }
                }
            }
        }
    }

    @Test func aColourThatAlreadyHoldsIsDrawnAsChosen() {
        let light = ColorTheme.nocturne.palette(dark: false)
        let deep = RGBA(r: 0.1, g: 0.1, b: 0.4)
        #expect(light.categoryTitle(deep, on: light.ground) == deep)
    }

    @Test func adjustmentKeepsTheHue() {
        let dark = ColorTheme.nocturne.palette(dark: true)
        for color in Palette.calendarPresets {
            let title = dark.categoryTitle(color, on: dark.ground)
            #expect(abs(Palette.hue(title) - Palette.hue(color)) < 3, "\(color.hexString)")
        }
    }

    /// A passed title keeps its hue, steps back toward the surface, and still holds 3:1 (4.5:1 under
    /// Increased Contrast).
    @Test func passedTitlesStepBackButStayLegible() {
        for (name, p) in ColorThemeTests.palettes {
            for increased in [false, true] {
                let minimum = increased ? 4.5 : 3.0
                for color in Palette.calendarPresets {
                    let full = p.categoryTitleOnGround(color, increased: increased)
                    let passed = p.categoryTitleOnGround(color, passed: true, increased: increased)
                    #expect(passed.contrast(with: p.ground) >= minimum - 0.01, "\(name) \(color.hexString)")
                    #expect(passed.contrast(with: p.ground) < full.contrast(with: p.ground), "\(name) \(color.hexString)")
                    if Palette.chroma(color) > 0.08 {
                        let shift = abs(Palette.hue(passed) - Palette.hue(color))
                        #expect(min(shift, 360 - shift) < 3, "\(name) \(color.hexString) hue")
                    }
                    for calendar in Palette.calendarPresets {
                        let fill = p.passedBlockFill(calendar, increased: increased)
                        let block = p.categoryTitle(color, on: fill, passed: true, inBlock: true, increased: increased)
                        #expect(block.contrast(with: fill) >= minimum - 0.01, "\(name) \(color.hexString) passed block")
                    }
                }
            }
        }
    }

    // MARK: The shared line

    @Test func theResolvedCategoryDecidesTheHatch() {
        let sharing = Category(name: "Cestování", symbol: "airplane", order: 2, color: teal, overridesCalendarColor: true)
        #expect(sharing.hatchColor == teal)
        #expect(travel.hatchColor == nil)
        // The first in sidebar order does not override: a later one's flag does not count.
        #expect(resolved([children, sharing], order: [children, sharing])?.hatchColor == nil)
        #expect(resolved([children, sharing], order: [sharing, children])?.hatchColor == teal)
        // The flag without a colour has no effect.
        #expect(Category(name: "Zdraví", symbol: "heart", order: 3, overridesCalendarColor: true).hatchColor == nil)
    }

    @Test func decodesCategoriesFromBeforeTheOverrideAsNotOverriding() throws {
        let id = UUID()
        let old = Data(#"{"id":"\#(id.uuidString)","name":"Porady","symbol":"person.2","order":3,"color":{"r":0,"g":0.6,"b":0.62,"a":1}}"#.utf8)
        let decoded = try JSONDecoder().decode(Category.self, from: old)
        #expect(!decoded.overridesCalendarColor && decoded.color != nil)
        let sharing = Category(id: id, name: "Cestování", symbol: "airplane", order: 1, color: teal, overridesCalendarColor: true)
        #expect(try JSONDecoder().decode(Category.self, from: JSONEncoder().encode(sharing)) == sharing)
    }

    @Test func theInMemoryStoreKeepsTheOverride() throws {
        let store = InMemoryCategoryStore()
        let made = try store.createCategory(name: "Cestování", symbol: "airplane")
        #expect(!made.overridesCalendarColor)
        try store.setOverridesCalendarColor(true, ofCategory: made.id)
        #expect(store.categories().first?.overridesCalendarColor == true)
        // Removing the colour keeps the flag, so choosing one again restores the hatch.
        try store.setColor(nil, ofCategory: made.id)
        #expect(store.categories().first?.overridesCalendarColor == true)
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.setOverridesCalendarColor(true, ofCategory: UUID()) }
    }

    @Test func exactlyOneDemoCategoryOverridesItsCalendars() {
        #expect(DemoData.categories.filter(\.overridesCalendarColor).map(\.name) == ["Děti"])
        #expect(DemoData.categories.filter(\.overridesCalendarColor).allSatisfy { $0.color != nil })
    }

    /// A hatched block's title holds on both bands' fills; its fixed secondary ink holds 4.5:1 on a preset
    /// category colour's fill, as it does on a preset calendar's.
    @Test func textHoldsOnBothBandsOfAHatchedBlock() {
        for (name, p) in ColorThemeTests.palettes {
            for increased in [false, true] {
                for passed in [false, true] {
                    let minimum = passed ? (increased ? 4.5 : 3.0) : (increased ? 7.0 : 4.5)
                    for calendar in Palette.calendarPresets {
                        for category in Self.samples {
                            let fills = [calendar, category].map {
                                passed ? p.passedBlockFill($0, increased: increased) : p.blockFill($0, increased: increased)
                            }
                            for titleColor in [category, red] {
                                let title = p.categoryTitle(titleColor, onEach: fills, passed: passed, inBlock: true,
                                                            increased: increased)
                                for fill in fills {
                                    let reachable = max(RGBA(r: 1, g: 1, b: 1).contrast(with: fill),
                                                        RGBA(r: 0, g: 0, b: 0).contrast(with: fill))
                                    #expect(title.contrast(with: fill) >= min(minimum, reachable) - 0.01,
                                            "\(name) ic \(increased) passed \(passed) \(category.hexString) on \(calendar.hexString)")
                                }
                            }
                            // Fixed ink: checked for the presets. Extreme custom colours (white, black, yellow) miss
                            // 4.5:1 in slate and graphite exactly as they already do as a calendar's fill.
                            guard Palette.calendarPresets.contains(category) else { continue }
                            let secondary = p.blockSecondaryInk(increased: increased).composited(over: fills[1])
                            #expect(secondary.contrast(with: fills[1]) >= 4.5 - 0.01,
                                    "\(name) ic \(increased) passed \(passed) secondary on \(category.hexString) \(secondary.contrast(with: fills[1]))")
                        }
                    }
                }
            }
        }
    }
}

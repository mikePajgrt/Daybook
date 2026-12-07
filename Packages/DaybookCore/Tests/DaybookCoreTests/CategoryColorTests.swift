import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct CategoryColorTests {
    private let red = Palette.calendarPresets[0]
    private let teal = Palette.calendarPresets[4]
    private let plain = Category(name: "Porady", symbol: "person.2", order: 0)
    private var children: Category { Category(name: "Děti", symbol: "house", order: 1, color: Palette.calendarPresets[6]) }
    private var travel: Category { Category(name: "Cestování", symbol: "airplane", order: 2, color: teal) }

    // MARK: Which colour a title takes

    @Test func aTitleWithoutColouredCategoriesHasNoColour() {
        #expect(Category.titleColor(of: []) == nil)
        #expect(Category.titleColor(of: [plain]) == nil)
    }

    @Test func theFirstCategoryWithAColourWins() {
        #expect(Category.titleColor(of: [children, travel]) == children.color)
        #expect(Category.titleColor(of: [travel, children]) == teal)
        // One without a colour before them is skipped, not taken as "no colour".
        #expect(Category.titleColor(of: [plain, travel, children]) == teal)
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
}

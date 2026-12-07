import DaybookCore
import Foundation
import SwiftData

/// The app's `Category` is DaybookCore's, not the Objective-C runtime's type of the same name.
typealias Category = DaybookCore.Category

// SwiftData models for categories. They follow CloudKit's rules so the same models sync:
// no unique constraints, every attribute defaulted or optional, no relationships.

@Model
final class CategoryRecord {
    /// The category's id; duplicates that a sync may produce are merged when read.
    var identifier: UUID = UUID()
    var name: String = ""
    var symbol: String = CategorySymbols.fallback
    var order: Int = 0
    /// Added after 0.2.5. Defaulted, so stores and synced records from before it read as not hidden
    /// (a lightweight migration; CloudKit gets the new CD_isHidden field the same way).
    var isHidden: Bool = false
    /// Added after 0.2.6: the colour of its events' titles as "#rrggbb", `nil` for none. Optional, so
    /// stores and synced records from before it read as without a colour (CloudKit: CD_colorHex).
    var colorHex: String? = nil
    /// Added after 0.2.7: its colour is hatched into its events' lines and fills. Defaulted, so stores and
    /// synced records from before it read as not overriding (CloudKit: CD_overridesCalendarColor).
    var overridesCalendarColor: Bool = false
    /// Added after 0.2.7: its title prefixes, normalised and joined by ";" (`CategoryPrefixes.stored`).
    /// Defaulted, so stores and synced records from before it read as without any (CloudKit: CD_prefixes).
    var prefixes: String = ""

    init(_ category: Category) {
        identifier = category.id
        name = category.name
        symbol = category.symbol
        order = category.order
        isHidden = category.isHidden
        colorHex = category.color?.hexString
        overridesCalendarColor = category.overridesCalendarColor
        prefixes = CategoryPrefixes.stored(category.prefixes)
    }

    var value: Category {
        Category(id: identifier, name: name, symbol: symbol, order: order, isHidden: isHidden,
                 color: colorHex.flatMap(RGBA.init(hexString:)), overridesCalendarColor: overridesCalendarColor,
                 prefixes: CategoryPrefixes.normalized(prefixes))
    }
}

@Model
final class CategoryAssignmentRecord {
    var categoryID: UUID = UUID()
    /// EventKit's `calendarItemExternalIdentifier`, stable across devices.
    var externalID: String = ""
    /// `nil` for the whole series; otherwise the one occurrence's start.
    var occurrenceStart: Date? = nil

    init(_ assignment: CategoryAssignment) {
        categoryID = assignment.categoryID
        externalID = assignment.externalID
        occurrenceStart = assignment.occurrenceStart
    }

    var value: CategoryAssignment {
        CategoryAssignment(categoryID: categoryID, externalID: externalID, occurrenceStart: occurrenceStart)
    }
}

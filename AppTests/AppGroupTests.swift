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

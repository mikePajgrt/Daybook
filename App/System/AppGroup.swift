import Foundation

/// The App Group the app shares with its widgets (M7): the visibility snapshot lives in its container.
/// The identifier comes from the Info.plist key `DaybookAppGroup`, set from the build setting
/// `DAYBOOK_APP_GROUP`; empty in the unsigned local Mac build, which then shares nothing.
enum AppGroup {
    static let infoKey = "DaybookAppGroup"

    /// The group's identifier, or `nil` when this build names none.
    static func identifier(info: [String: Any] = Bundle.main.infoDictionary ?? [:]) -> String? {
        guard let value = (info[infoKey] as? String)?.trimmingCharacters(in: .whitespaces),
              !value.isEmpty, !value.hasPrefix("$(") else { return nil }
        return value
    }

    /// The group's container, or `nil` when this build names no group or the system gives no container.
    static func containerURL(info: [String: Any] = Bundle.main.infoDictionary ?? [:]) -> URL? {
        identifier(info: info).flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }
    }
}

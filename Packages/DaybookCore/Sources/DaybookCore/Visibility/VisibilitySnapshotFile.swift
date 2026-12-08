import Foundation

/// `visibility.json` in a folder (the App Group container). Writes atomically, so a reader never sees half a
/// file; reading never throws.
public struct VisibilitySnapshotFile: Sendable {
    public static let fileName = "visibility.json"

    public let url: URL

    public init(directory: URL) {
        url = directory.appending(path: Self.fileName)
    }

    public func write(_ snapshot: VisibilitySnapshot) throws {
        try snapshot.encoded().write(to: url, options: .atomic)
    }

    public func read() -> SnapshotReading {
        guard FileManager.default.fileExists(atPath: url.path) else { return .unknown(.missing) }
        guard let data = try? Data(contentsOf: url) else { return .unknown(.unreadable) }
        return VisibilitySnapshot.reading(data)
    }
}

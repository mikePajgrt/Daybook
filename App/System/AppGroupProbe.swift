#if DEBUG
import Foundation
import OSLog

/// Debug only: `-probe-app-group` checks that this signed build opens its App Group container: it writes a
/// file there atomically, reads it back, deletes it, prints the outcome and quits (0 worked, 1 failed,
/// 2 timed out). On macOS 15 and later a group the provisioning profile does not authorise makes the system
/// ask the user for access to "data from other apps" instead of answering; the timeout reports that case.
enum AppGroupProbe {
    static let argument = "-probe-app-group"
    private static let log = Logger(subsystem: "app.trim.daybook", category: "snapshot")

    private final class Outcome: @unchecked Sendable { var result: Result<URL, Error>? }
    private struct Failure: Error, CustomStringConvertible { let description: String }

    /// Runs and exits the process when the argument is present; returns otherwise.
    static func runIfRequested(_ arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(argument) else { return }
        guard let identifier = AppGroup.identifier() else {
            report("App group probe: this build names no group (DaybookAppGroup is empty)", failed: true)
            exit(1)
        }
        let outcome = Outcome()
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            outcome.result = Result { try probe(identifier) }
            done.signal()
        }
        guard done.wait(timeout: .now() + 20) == .success else {
            report("App group probe: \(identifier) timed out after 20 s; macOS is probably asking for access "
                   + "(the provisioning profile does not authorise the group)", failed: true)
            exit(2)
        }
        switch outcome.result {
        case .success(let folder):
            report("App group probe: \(identifier) wrote, read back and deleted a file in \(folder.path)")
            exit(0)
        case .failure(let error):
            report("App group probe: \(identifier) failed: \(error)", failed: true)
            exit(1)
        case nil:
            exit(1)
        }
    }

    private static func probe(_ identifier: String) throws -> URL {
        guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
            throw Failure(description: "the system gives no container (the entitlement is missing)")
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "probe-\(UUID().uuidString).txt")
        let written = Data("Daybook probe \(Date())".utf8)
        try written.write(to: file, options: .atomic)
        let read = try Data(contentsOf: file)
        try FileManager.default.removeItem(at: file)
        guard read == written else { throw Failure(description: "read back different bytes") }
        return folder
    }

    private static func report(_ message: String, failed: Bool = false) {
        print(message)
        if failed { log.error("\(message, privacy: .public)") } else { log.notice("\(message, privacy: .public)") }
    }
}
#endif

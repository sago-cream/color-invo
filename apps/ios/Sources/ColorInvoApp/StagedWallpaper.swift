import Foundation

/// Prepare the bytes off the main actor. Only the current selection may replace the preview.
final class StagedWallpaper: Sendable {
    private let temporary: URL
    private let destination: URL

    init(data: Data, destination: URL) throws {
        self.destination = destination
        temporary = destination.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
        try data.write(to: temporary, options: .withoutOverwriting)
    }

    deinit {
        try? FileManager.default.removeItem(at: temporary)
    }

    func commit() throws {
        if rename(temporary.path, destination.path) != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}

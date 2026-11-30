import Foundation

/// The end time of the blocked session, shared between the app and its extensions.
public struct BlockStateStore: Sendable {
    private struct State: Codable { var sessionEnd: Date? }

    public let url: URL

    public init(url: URL) { self.url = url }

    /// Nil when no session is running. Throws when a file is there but cannot be read.
    public func read() throws -> Date? {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
        return try JSONDecoder().decode(State.self, from: data).sessionEnd
    }

    public func save(sessionEnd: Date?) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(State(sessionEnd: sessionEnd)).write(to: url, options: .atomic)
    }
}

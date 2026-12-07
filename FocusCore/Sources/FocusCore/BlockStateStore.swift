import Foundation

/// The blocked session as the app shares it with its extensions: when it ends and what it is for.
public struct BlockStateStore: Sendable {
    private struct State: Codable {
        var sessionEnd: Date?
        var task: String?
    }

    public let url: URL

    public init(url: URL) { self.url = url }

    /// Nil when no session is running. Throws when a file is there but cannot be read.
    public func read() throws -> Date? {
        try state()?.sessionEnd
    }

    /// The to-do the running session is for.
    public func task() -> String? {
        (try? state())?.task
    }

    private func state() throws -> State? {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
        return try JSONDecoder().decode(State.self, from: data)
    }

    public func save(sessionEnd: Date?, task: String? = nil) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(State(sessionEnd: sessionEnd, task: task)).write(to: url, options: .atomic)
    }
}

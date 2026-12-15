import Foundation

/// A short text diary kept in the shared folder, so the app can show what its timers did while it was closed.
public struct EventLog: Sendable {
    private let url: URL
    private let limit: Int

    public init(url: URL, limit: Int = 40) {
        self.url = url
        self.limit = limit
    }

    /// The newest lines last. Empty when nothing was written yet.
    public func lines() -> [String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").map(String.init)
    }

    /// Does nothing when the same thing was written last, so a screen drawn again and again cannot fill it.
    public func add(_ message: String, at date: Date = Date(), timeZone: TimeZone = .current) {
        let kept = lines()
        if let last = kept.last, last.dropFirst(Self.stamp.count + 1) == message[...] { return }
        let line = "\(Self.format(date, timeZone: timeZone)) \(message)"
        let text = (kept + [line]).suffix(limit).joined(separator: "\n") + "\n"
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: url, options: .atomic)
    }

    private static let stamp = "2026-12-09 09:00:00"

    private static func format(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(
            format: "%04d-%02d-%02d %02d:%02d:%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0,
            parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0)
    }
}

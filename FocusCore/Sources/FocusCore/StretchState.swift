import Foundation

public enum StretchStatus: String, Codable, Sendable {
    case pending, done, skipped
}

/// One day's stretch.
public struct StretchDay: Codable, Equatable, Sendable {
    public var id: String
    /// Every stretch shown that day, the first one and each swap, so a swap is never one already seen.
    public var shown: [String]
    public var swaps: Int
    public var status: StretchStatus
    public var note: String?
    public var doneAt: Date?
}

/// What Focus keeps about stretches. Nothing of it goes anywhere.
public struct StretchState: Codable, Equatable, Sendable {
    public var enabled: Bool
    /// By date, `YYYY-MM-DD`.
    public var days: [String: StretchDay]

    public init(enabled: Bool = true, days: [String: StretchDay] = [:]) {
        self.enabled = enabled
        self.days = days
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        days = try values.decodeIfPresent([String: StretchDay].self, forKey: .days) ?? [:]
    }

    public var completed: Int { days.values.filter { $0.status == .done }.count }

    /// Days done in a row, ending today, or yesterday while today is still to do. A skipped today ends it.
    public func streak(today: String, calendar: Calendar) -> Int {
        var day = today
        switch days[today]?.status {
        case .skipped: return 0
        case .done: break
        case .pending, nil: day = DayMath.shift(today, by: -1, calendar: calendar)
        }
        var count = 0
        while days[day]?.status == .done {
            count += 1
            day = DayMath.shift(day, by: -1, calendar: calendar)
        }
        return count
    }

    /// The stretches of the last month, to keep them from coming round again.
    var used: [(day: String, id: String)] {
        days.flatMap { day, entry in entry.shown.map { (day: day, id: $0) } }
    }
}

/// Kept in the app's own folder; no extension needs it.
public struct StretchStateStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// The fresh state when there is no file yet. Throws when a file is there but cannot be read.
    public func read() throws -> StretchState {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return StretchState()
        }
        return try JSONDecoder().decode(StretchState.self, from: data)
    }

    public func save(_ state: StretchState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: url, options: .atomic)
    }
}

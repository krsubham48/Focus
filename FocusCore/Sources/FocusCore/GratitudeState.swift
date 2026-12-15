import Foundation

public struct GratitudeEntry: Codable, Equatable, Sendable {
    public let text: String
    public let savedAt: Date
}

/// The gratitude check: whether it is on, and what was written on each date.
public struct GratitudeState: Codable, Equatable, Sendable {
    /// How many calendar days back a new entry is compared with.
    public static let lookBack = 5

    public var enabled: Bool
    /// By date, `YYYY-MM-DD`.
    public private(set) var entries: [String: GratitudeEntry]
    /// Days let through with the PIN. They are not days of gratitude.
    public private(set) var passedDays: [String]

    public init(enabled: Bool = false, entries: [String: GratitudeEntry] = [:], passedDays: [String] = []) {
        self.enabled = enabled
        self.entries = entries
        self.passedDays = passedDays
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        entries = try values.decodeIfPresent([String: GratitudeEntry].self, forKey: .entries) ?? [:]
        passedDays = try values.decodeIfPresent([String].self, forKey: .passedDays) ?? []
    }

    /// Writing again on the same date replaces what was there.
    public mutating func write(_ text: String, day: String, at date: Date) {
        entries[day] = GratitudeEntry(text: text, savedAt: date)
    }

    public mutating func pass(day: String) {
        guard !passedDays.contains(day) else { return }
        passedDays = Array((passedDays + [day]).sorted().suffix(400))
    }

    /// What was written on each of the days before `day`, back `lookBack` days. Days with nothing are skipped.
    public func recent(before day: String, calendar: Calendar) -> [(day: String, text: String)] {
        (1...Self.lookBack).compactMap { back in
            let earlier = Self.day(day, minus: back, calendar: calendar)
            return entries[earlier].map { (earlier, $0.text) }
        }
    }

    /// Days written in a row, ending today, or yesterday while today is still to write.
    public func streak(today: String, calendar: Calendar) -> Int {
        var day = entries[today] == nil ? Self.day(today, minus: 1, calendar: calendar) : today
        var count = 0
        while entries[day] != nil {
            count += 1
            day = Self.day(day, minus: 1, calendar: calendar)
        }
        return count
    }

    private static func day(_ day: String, minus days: Int, calendar: Calendar) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        guard parts.count == 3,
            let date = gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)),
            let earlier = gregorian.date(byAdding: .day, value: -days, to: date)
        else { return day }
        return TodoRules.day(earlier, calendar: calendar)
    }
}

/// Shared between the app and its extensions.
public struct GratitudeStateStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// The fresh state when there is no file yet. Throws when a file is there but cannot be read.
    public func read() throws -> GratitudeState {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return GratitudeState()
        }
        return try JSONDecoder().decode(GratitudeState.self, from: data)
    }

    public func save(_ state: GratitudeState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: url, options: .atomic)
    }
}

extension GratitudeRules {
    /// The hours handed to the system's daily timer.
    public static let start = DateComponents(hour: 12, minute: 0)
    /// Lifted just before midnight, so nothing is blocked overnight.
    public static let end = DateComponents(hour: 23, minute: 59)
    /// The system may call a moment early.
    private static let tolerance: TimeInterval = 5

    /// Still nothing written for today, and the check is on.
    public static func isPending(now: Date, state: GratitudeState, calendar: Calendar) -> Bool {
        let today = TodoRules.day(now, calendar: calendar)
        return state.enabled && state.entries[today] == nil && !state.passedDays.contains(today)
    }

    public static func shouldBlock(now: Date, state: GratitudeState, calendar: Calendar) -> Bool {
        let soon = now + tolerance
        func today(_ time: DateComponents) -> Date? {
            calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: now)
        }
        guard isPending(now: now, state: state, calendar: calendar), let from = today(start), let to = today(end)
        else { return false }
        return soon >= from && soon < to
    }
}

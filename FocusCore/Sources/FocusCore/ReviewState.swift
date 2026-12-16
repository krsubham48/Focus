import Foundation

/// One review of the day's to-do list.
public struct ReviewEntry: Codable, Equatable, Sendable {
    /// Minutes after midnight.
    public var minutes: Int
    /// When the day's page was opened from Focus for this review.
    public var opened: Date?
    /// Back in Focus after opening it.
    public var returned = false
    /// When it was acknowledged, or let through with the PIN.
    public var acknowledged: Date?
    public var passed = false

    public init(minutes: Int) { self.minutes = minutes }
}

/// How a day's reviews went.
public struct ReviewRecap: Equatable, Sendable {
    public let done: Int
    public let passed: Int
    public let missed: Int

    public init(done: Int, passed: Int, missed: Int) {
        self.done = done
        self.passed = passed
        self.missed = missed
    }
}

public enum ReviewRules {
    /// Minutes after midnight. Each review falls in its own window, so they are at least an hour apart.
    public static let windows: [ClosedRange<Int>] = [
        12 * 60...14 * 60 + 30, 15 * 60 + 30...18 * 60 + 30, 19 * 60 + 30...22 * 60 + 30,
    ]

    public static func choose<G: RandomNumberGenerator>(using generator: inout G) -> [Int] {
        windows.map { Int.random(in: $0, using: &generator) }
    }

    public static func choose() -> [Int] {
        var generator = SystemRandomNumberGenerator()
        return choose(using: &generator)
    }

    /// A timer may fire a moment before its time.
    public static let tolerance: TimeInterval = 5

    /// How many days ahead are planned, besides today, so the block can start while Focus is closed.
    public static let daysAhead = 2
}

/// What Focus keeps about the reviews.
public struct ReviewState: Codable, Equatable, Sendable {
    public var enabled: Bool
    /// By date, `YYYY-MM-DD`.
    public var days: [String: [ReviewEntry]]

    public init(enabled: Bool = false, days: [String: [ReviewEntry]] = [:]) {
        self.enabled = enabled
        self.days = days
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        days = try values.decodeIfPresent([String: [ReviewEntry]].self, forKey: .days) ?? [:]
    }

    /// Whether `entry` of `day` has begun.
    static func started(_ entry: ReviewEntry, day: String, now: Date, calendar: Calendar) -> Bool {
        DayMath.moment(day, minutes: entry.minutes, calendar: calendar).map { $0 <= now } ?? false
    }

    /// Indexes of today's reviews that have begun and are not acknowledged.
    func waiting(day: String, now: Date, calendar: Calendar) -> [Int] {
        (days[day] ?? []).indices.filter {
            let entry = days[day]![$0]
            return entry.acknowledged == nil && Self.started(entry, day: day, now: now, calendar: calendar)
        }
    }

    public func isBlocking(day: String, now: Date, calendar: Calendar) -> Bool {
        enabled && !waiting(day: day, now: now, calendar: calendar).isEmpty
    }

    public func recap(day: String, now: Date, calendar: Calendar) -> ReviewRecap {
        var done = 0, passed = 0, missed = 0
        for entry in days[day] ?? [] where Self.started(entry, day: day, now: now, calendar: calendar) {
            if entry.passed { passed += 1 } else if entry.acknowledged != nil { done += 1 } else { missed += 1 }
        }
        return ReviewRecap(done: done, passed: passed, missed: missed)
    }

    /// Moments still to come, oldest first.
    func upcoming(now: Date, calendar: Calendar) -> [Date] {
        days.flatMap { day, entries in
            entries.compactMap { DayMath.moment(day, minutes: $0.minutes, calendar: calendar) }
        }
        .filter { $0 > now }.sorted()
    }
}

/// Shared between the app and its extensions.
public struct ReviewStateStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// The fresh state when there is no file yet. Throws when a file is there but cannot be read.
    public func read() throws -> ReviewState {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return ReviewState()
        }
        return try JSONDecoder().decode(ReviewState.self, from: data)
    }

    public func save(_ state: ReviewState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: url, options: .atomic)
    }
}

import Foundation

/// One look back at a week, with the one intention that came out of it.
public struct WeekReviewEntry: Codable, Equatable, Sendable {
    /// The Monday that week began on, as `YYYY-MM-DD`.
    public let week: String
    public let intention: String
    public let savedAt: Date
}

public struct WeekReviewState: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var entries: [String: WeekReviewEntry]

    public init(enabled: Bool = true, entries: [String: WeekReviewEntry] = [:]) {
        self.enabled = enabled
        self.entries = entries
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        entries = try values.decodeIfPresent([String: WeekReviewEntry].self, forKey: .entries) ?? [:]
    }
}

public struct WeekReviewStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// The fresh state when there is no file yet. Throws when a file is there but cannot be read.
    public func read() throws -> WeekReviewState {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return WeekReviewState()
        }
        return try JSONDecoder().decode(WeekReviewState.self, from: data)
    }

    public func save(_ state: WeekReviewState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: url, options: .atomic)
    }
}

public enum WeekReviewRules {
    /// A week is looked back on from Sunday 6pm until Monday noon: a natural fresh start.
    public static let opens = 18 * 60
    public static let closes = 12 * 60
    public static let longest = 80

    private static func gregorian(_ calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }

    /// The Monday of the week that is open for review at `now`, if any.
    public static func weekToReview(at now: Date, calendar: Calendar) -> String? {
        let gregorian = gregorian(calendar)
        let weekday = gregorian.component(.weekday, from: now)
        let minutes = gregorian.component(.hour, from: now) * 60 + gregorian.component(.minute, from: now)
        let today = TodoRules.day(now, calendar: calendar)
        if weekday == 1, minutes >= opens { return DayMath.shift(today, by: -6, calendar: calendar) }
        if weekday == 2, minutes < closes { return DayMath.shift(today, by: -7, calendar: calendar) }
        return nil
    }

    /// The next Sunday at 6pm that is still ahead.
    public static func nextReminder(after now: Date, calendar: Calendar) -> Date? {
        let gregorian = gregorian(calendar)
        for ahead in 0...7 {
            guard let day = gregorian.date(byAdding: .day, value: ahead, to: now),
                gregorian.component(.weekday, from: day) == 1,
                let moment = gregorian.date(bySettingHour: opens / 60, minute: opens % 60, second: 0, of: day),
                moment > now
            else { continue }
            return moment
        }
        return nil
    }
}

/// The weekly look back as the screens see it.
@MainActor
@Observable
public final class WeekReviewGate {
    public private(set) var isEnabled = true
    public private(set) var weekKey: String?
    public private(set) var entries: [String: WeekReviewEntry] = [:]

    @ObservationIgnored private let store: WeekReviewStore
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date

    private var calendar: Calendar { currentCalendar() }

    public init(
        store: WeekReviewStore, calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        currentCalendar = calendar
        self.clock = clock
    }

    /// The week is open for review and nothing has been saved for it.
    public var isDue: Bool {
        guard isEnabled, let weekKey else { return false }
        return entries[weekKey] == nil
    }

    /// The seven days of the week under review, Monday first.
    public var days: [String] {
        guard let weekKey else { return [] }
        return (0..<7).map { DayMath.shift(weekKey, by: $0, calendar: calendar) }
    }

    /// Completed focus in the week under review.
    public func focus(history: [SessionRecord]) -> (minutes: Int, sessions: Int) {
        let days = Set(days)
        let done = history.filter { $0.outcome == .completed && days.contains(TodoRules.day($0.startedAt, calendar: calendar)) }
        return (done.reduce(0) { $0 + $1.plannedMinutes }, done.count)
    }

    public func entry(for week: String) -> WeekReviewEntry? { entries[week] }

    /// Newest first.
    public var history: [WeekReviewEntry] { entries.values.sorted { $0.week > $1.week } }

    public func refresh() {
        let state = (try? store.read()) ?? WeekReviewState()
        isEnabled = state.enabled
        entries = state.entries
        weekKey = WeekReviewRules.weekToReview(at: clock(), calendar: calendar)
    }

    @discardableResult
    public func save(intention: String) -> Bool {
        let text = intention.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let weekKey, text.count <= WeekReviewRules.longest else { return false }
        return change { $0.entries[weekKey] = WeekReviewEntry(week: weekKey, intention: text, savedAt: self.clock()) }
    }

    public func setEnabled(_ on: Bool) {
        _ = change { $0.enabled = on }
    }

    private func change(_ edit: (inout WeekReviewState) -> Void) -> Bool {
        // An unreadable file is left alone rather than overwritten.
        guard var state = try? store.read() else { return false }
        edit(&state)
        guard (try? store.save(state)) != nil else { return false }
        isEnabled = state.enabled
        entries = state.entries
        weekKey = WeekReviewRules.weekToReview(at: clock(), calendar: calendar)
        return true
    }
}

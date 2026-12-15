import Foundation

/// Everything Focus kept, by date, for the calendar.
public struct RecapSources: Sendable {
    public var gratitude: [String: GratitudeEntry]
    public var passedDays: [String]
    public var snapshots: [String: DayPage]
    public var counts: [String: DayCount]
    public var sessions: [SessionRecord]

    public init(
        gratitude: [String: GratitudeEntry] = [:], passedDays: [String] = [], snapshots: [String: DayPage] = [:],
        counts: [String: DayCount] = [:], sessions: [SessionRecord] = []
    ) {
        self.gratitude = gratitude
        self.passedDays = passedDays
        self.snapshots = snapshots
        self.counts = counts
        self.sessions = sessions
    }
}

/// One day looked back on.
public struct DayRecap: Equatable, Sendable {
    public let day: String
    public let gratitude: String?
    /// The PIN let the day through without an entry.
    public let gratitudePassed: Bool
    /// Empty when only a count was kept.
    public let todos: [ToDoItem]
    public let count: DayCount?
    /// Oldest first.
    public let sessions: [SessionRecord]
    /// Finished sessions only.
    public let focusMinutes: Int

    public var isEmpty: Bool {
        gratitude == nil && !gratitudePassed && todos.isEmpty && count == nil && sessions.isEmpty
    }
}

/// What a day shows in the month grid.
public struct DayMarks: Equatable, Sendable {
    public let grateful: Bool
    public let todos: DayCount?
    public let sessions: Int
    public let passed: Bool

    public init(grateful: Bool, todos: DayCount?, sessions: Int, passed: Bool = false) {
        self.grateful = grateful
        self.todos = todos
        self.sessions = sessions
        self.passed = passed
    }
}

public enum Recap {
    public static func day(_ day: String, in sources: RecapSources, calendar: Calendar) -> DayRecap {
        let sessions = sources.sessions
            .filter { TodoRules.day($0.startedAt, calendar: calendar) == day }
            .sorted { $0.startedAt < $1.startedAt }
        return build(day, sources, sessions)
    }

    /// Only days with something in them.
    public static func marks(for days: [String], in sources: RecapSources, calendar: Calendar) -> [String: DayMarks] {
        let wanted = Set(days)
        let byDay = Dictionary(grouping: sources.sessions) { TodoRules.day($0.startedAt, calendar: calendar) }
        var marks: [String: DayMarks] = [:]
        for day in wanted {
            let recap = build(day, sources, byDay[day] ?? [])
            guard !recap.isEmpty else { continue }
            marks[day] = DayMarks(
                grateful: recap.gratitude != nil, todos: recap.count, sessions: recap.sessions.count,
                passed: recap.gratitudePassed && recap.gratitude == nil)
        }
        return marks
    }

    private static func build(_ day: String, _ sources: RecapSources, _ sessions: [SessionRecord]) -> DayRecap {
        let items = sources.snapshots[day]?.items ?? []
        var count = sources.counts[day]
        if !items.isEmpty {
            count = DayCount(done: items.filter(\.done).count, total: items.filter { $0.done || !$0.struck }.count)
        }
        return DayRecap(
            day: day, gratitude: sources.gratitude[day]?.text, gratitudePassed: sources.passedDays.contains(day),
            todos: items, count: (count?.total ?? 0) > 0 ? count : nil, sessions: sessions,
            focusMinutes: sessions.filter { $0.outcome == .completed }.reduce(0) { $0 + $1.plannedMinutes })
    }
}

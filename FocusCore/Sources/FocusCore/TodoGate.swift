import Foundation
import Observation

/// The morning to-do check: whether it is on, and which days are not to be blocked.
public struct TodoState: Codable, Equatable, Sendable {
    /// More than a year, for the streak.
    private static let kept = 400

    public var enabled: Bool
    /// Days that are not blocked, oldest first.
    public private(set) var confirmedDays: [String]
    /// Days with a plan of the user's own, not one passed with the PIN. Oldest first.
    public private(set) var plannedDays: [String]

    public init(enabled: Bool = true, confirmedDays: [String] = [], plannedDays: [String] = []) {
        self.enabled = enabled
        self.confirmedDays = confirmedDays
        self.plannedDays = plannedDays
    }

    private enum CodingKeys: String, CodingKey { case enabled, confirmedDays, plannedDays }
    /// Written by the first version of the check, which kept only one day.
    private enum EarlierKeys: String, CodingKey { case confirmedDay }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let earlier = try decoder.container(keyedBy: EarlierKeys.self)
            .decodeIfPresent(String.self, forKey: .confirmedDay).map { [$0] } ?? []
        enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        confirmedDays = try values.decodeIfPresent([String].self, forKey: .confirmedDays) ?? earlier
        plannedDays = try values.decodeIfPresent([String].self, forKey: .plannedDays) ?? earlier
    }

    mutating func add(_ day: String, planned: Bool) {
        confirmedDays = Self.adding(day, to: confirmedDays)
        if planned { plannedDays = Self.adding(day, to: plannedDays) }
    }

    mutating func remove(where unwanted: (String) -> Bool) {
        confirmedDays.removeAll(where: unwanted)
        plannedDays.removeAll(where: unwanted)
    }

    /// Dates written year first sort in the order they happen.
    private static func adding(_ day: String, to days: [String]) -> [String] {
        days.contains(day) ? days : Array((days + [day]).sorted().suffix(kept))
    }
}

/// Shared between the app and its extensions.
public struct TodoStateStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// The fresh state when there is no file yet. Throws when a file is there but cannot be read.
    public func read() throws -> TodoState {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return TodoState()
        }
        return try JSONDecoder().decode(TodoState.self, from: data)
    }

    public func save(_ state: TodoState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: url, options: .atomic)
    }
}

public enum TodoRules {
    /// The hours handed to the system's daily timer.
    public static let start = DateComponents(hour: 9, minute: 0)
    /// Lifted just before midnight, so nothing is blocked overnight.
    public static let end = DateComponents(hour: 23, minute: 59)
    /// The system may call a moment early.
    private static let tolerance: TimeInterval = 5

    /// The date in the ordinary calendar, as Notion writes it, whatever the phone is set to.
    public static func day(_ date: Date, calendar: Calendar) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public static func isPending(now: Date, state: TodoState, calendar: Calendar) -> Bool {
        state.enabled && !state.confirmedDays.contains(day(now, calendar: calendar))
    }

    public static func shouldBlock(now: Date, state: TodoState, calendar: Calendar) -> Bool {
        let soon = now + tolerance
        func today(_ time: DateComponents) -> Date? {
            calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: now)
        }
        guard isPending(now: now, state: state, calendar: calendar), let from = today(start), let to = today(end)
        else { return false }
        return soon >= from && soon < to
    }
}

/// What iOS has to do for the check.
@MainActor public protocol DayGating: AnyObject {
    /// Registers or removes the daily timer. Safe to call again.
    func schedule(enabled: Bool)
    func setBlocked(_ blocked: Bool)
}

/// The check as the screens see it.
@MainActor
@Observable
public final class TodoGate {
    public private(set) var isEnabled = false
    /// Today's to-dos are still to be confirmed.
    public private(set) var isPending = false
    /// Pending, and late enough that other apps are blocked.
    public private(set) var isLocked = false
    /// Days with a plan, oldest first.
    public private(set) var plannedDays: [String] = []

    @ObservationIgnored private let store: TodoStateStore
    @ObservationIgnored private let platform: any DayGating
    /// Read each time, so that a change of time zone is followed.
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date

    private var calendar: Calendar { currentCalendar() }

    public init(
        store: TodoStateStore, platform: any DayGating, calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        self.platform = platform
        currentCalendar = calendar
        self.clock = clock
    }

    /// Brings iOS in line with the saved state. For app opening and settings changes.
    public func refresh() {
        guard let state = update() else { return }
        platform.schedule(enabled: state.enabled)
        platform.setBlocked(isLocked)
    }

    /// Called often while the app is open: acts only when nine o'clock or midnight passes.
    public func tick() {
        let wasLocked = isLocked
        guard update() != nil, isLocked != wasLocked else { return }
        platform.setBlocked(isLocked)
    }

    /// Today unless another day is given. `planned` is false when the PIN stood in for a plan.
    public func confirm(day: String? = nil, planned: Bool = true) {
        let day = day ?? TodoRules.day(clock(), calendar: calendar)
        change { $0.add(day, planned: planned) }
    }

    public func unconfirm(_ day: String) {
        change { $0.remove { $0 == day } }
    }

    /// Drops that day and every later one, so they have to be confirmed again.
    public func forget(from day: String) {
        change { $0.remove { $0 >= day } }
    }

    public func setEnabled(_ enabled: Bool) {
        change { $0.enabled = enabled }
    }

    private func change(_ edit: (inout TodoState) -> Void) {
        // An unreadable file is left alone rather than overwritten.
        guard var state = try? store.read() else { return }
        let before = state
        edit(&state)
        guard state != before, (try? store.save(state)) != nil else { return }
        refresh()
    }

    private func update() -> TodoState? {
        guard let state = try? store.read() else { return nil }
        let now = clock()
        let pending = TodoRules.isPending(now: now, state: state, calendar: calendar)
        let locked = TodoRules.shouldBlock(now: now, state: state, calendar: calendar)
        // Only assign changes, so screens are not redrawn for nothing.
        if isEnabled != state.enabled { isEnabled = state.enabled }
        if isPending != pending { isPending = pending }
        if isLocked != locked { isLocked = locked }
        if plannedDays != state.plannedDays { plannedDays = state.plannedDays }
        return state
    }
}

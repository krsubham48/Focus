import Foundation
import Observation

/// The morning to-do check: whether it is on, and the last day it was confirmed.
public struct TodoState: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var confirmedDay: String?

    public init(enabled: Bool = true, confirmedDay: String? = nil) {
        self.enabled = enabled
        self.confirmedDay = confirmedDay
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

    public static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public static func isPending(now: Date, state: TodoState, calendar: Calendar) -> Bool {
        state.enabled && state.confirmedDay != day(now, calendar: calendar)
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

    @ObservationIgnored private let store: TodoStateStore
    @ObservationIgnored private let platform: any DayGating
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date

    public init(
        store: TodoStateStore, platform: any DayGating, calendar: Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        self.platform = platform
        self.calendar = calendar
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

    public func confirm() {
        change { $0.confirmedDay = TodoRules.day(clock(), calendar: calendar) }
    }

    public func setEnabled(_ enabled: Bool) {
        change { $0.enabled = enabled }
    }

    private func change(_ edit: (inout TodoState) -> Void) {
        // An unreadable file is left alone rather than overwritten.
        guard var state = try? store.read() else { return }
        edit(&state)
        guard (try? store.save(state)) != nil else { return }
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
        return state
    }
}

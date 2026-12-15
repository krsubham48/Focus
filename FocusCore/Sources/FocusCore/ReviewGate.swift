import Foundation
import Observation

/// Hands the timers and the block to the system.
@MainActor public protocol ReviewPlatform: AnyObject {
    /// Registers a timer for each moment, and removes any other. Safe to call again.
    func schedule(moments: [Date])
    func setBlocked(_ blocked: Bool)
}

/// The random to-do reviews as the screens see them.
@MainActor
@Observable
public final class ReviewGate {
    public private(set) var isEnabled = false
    /// A review has begun and is not acknowledged: only essential apps work.
    public private(set) var isDue = false
    public private(set) var hasOpenedPage = false
    public private(set) var days: [String: [ReviewEntry]] = [:]
    public private(set) var today = ""

    @ObservationIgnored private let store: ReviewStateStore
    @ObservationIgnored private let platform: any ReviewPlatform
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let choose: @Sendable () -> [Int]
    @ObservationIgnored private var returned = false

    private var calendar: Calendar { currentCalendar() }

    public init(
        store: ReviewStateStore, platform: any ReviewPlatform,
        calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }, choose: @escaping @Sendable () -> [Int] = { ReviewRules.choose() }
    ) {
        self.store = store
        self.platform = platform
        currentCalendar = calendar
        self.clock = clock
        self.choose = choose
    }

    public var isLocked: Bool { isDue }

    /// Moments still to come, for the notifications.
    public var upcomingMoments: [Date] {
        guard isEnabled else { return [] }
        return ReviewState(enabled: true, days: days).upcoming(now: clock(), calendar: calendar)
    }

    /// Whether the acknowledge button may be shown.
    public func canAcknowledge(pageAvailable: Bool) -> Bool {
        isDue && (!pageAvailable || returned)
    }

    public func recap(day: String) -> ReviewRecap {
        ReviewState(enabled: true, days: days).recap(day: day, now: clock(), calendar: calendar)
    }

    /// Chooses the next days' moments, and brings iOS in line. For opening the app and settings changes.
    public func refresh() {
        guard var state = try? store.read() else { return }
        let now = clock()
        let day = TodoRules.day(now, calendar: calendar)
        if state.enabled {
            var changed = false
            for ahead in 0...ReviewRules.daysAhead where state.days[DayMath.shift(day, by: ahead, calendar: calendar)] == nil {
                let key = DayMath.shift(day, by: ahead, calendar: calendar)
                state.days[key] = choose().sorted().map { ReviewEntry(minutes: $0) }
                changed = true
            }
            if changed { try? store.save(state) }
        }
        publish(state, now: now, day: day)
        platform.schedule(moments: state.enabled ? state.upcoming(now: now, calendar: calendar) : [])
        platform.setBlocked(isDue)
    }

    /// Called often while the app is open: acts only when a review begins or the day changes.
    public func tick() {
        let now = clock()
        guard let state = try? store.read() else { return }
        let day = TodoRules.day(now, calendar: calendar)
        if day != today { return refresh() }
        let wasDue = isDue
        publish(state, now: now, day: day)
        if isDue != wasDue { refresh() }
    }

    public func setEnabled(_ enabled: Bool) {
        change { $0.enabled = enabled }
    }

    /// The button that opens the day's page was tapped.
    public func openedPage() {
        let now = clock()
        change { state in
            for index in state.waiting(day: today, now: now, calendar: calendar) {
                state.days[today]?[index].opened = now
            }
        }
    }

    /// Focus is in front again. Counts only after the page was opened.
    public func returnedFromPage() {
        change { state in
            for index in state.waiting(day: today, now: clock(), calendar: calendar)
            where state.days[today]?[index].opened != nil {
                state.days[today]?[index].returned = true
            }
        }
    }

    /// Clears every review that has begun. False when it is not allowed yet.
    @discardableResult
    public func acknowledge(pageAvailable: Bool) -> Bool {
        guard canAcknowledge(pageAvailable: pageAvailable) else { return false }
        return finish(passed: false)
    }

    /// The PIN stood in for the review.
    public func passNow() {
        finish(passed: true)
    }

    @discardableResult
    private func finish(passed: Bool) -> Bool {
        let now = clock()
        return change { state in
            for index in state.waiting(day: today, now: now, calendar: calendar) {
                state.days[today]?[index].acknowledged = now
                state.days[today]?[index].passed = passed
            }
        }
    }

    @discardableResult
    private func change(_ edit: (inout ReviewState) -> Void) -> Bool {
        // An unreadable file is left alone rather than overwritten.
        guard var state = try? store.read() else { return false }
        let before = state
        edit(&state)
        guard state != before else { return true }
        guard (try? store.save(state)) != nil else { return false }
        refresh()
        return true
    }

    private func publish(_ state: ReviewState, now: Date, day: String) {
        let due = state.isBlocking(day: day, now: now, calendar: calendar)
        let waiting = state.waiting(day: day, now: now, calendar: calendar).map { state.days[day]![$0] }
        let opened = state.enabled && waiting.contains { $0.opened != nil }
        // Only assign changes, so screens are not redrawn for nothing.
        if isEnabled != state.enabled { isEnabled = state.enabled }
        if isDue != due { isDue = due }
        if hasOpenedPage != opened { hasOpenedPage = opened }
        returned = state.enabled && waiting.contains { $0.returned }
        if days != state.days { days = state.days }
        if today != day { today = day }
    }
}

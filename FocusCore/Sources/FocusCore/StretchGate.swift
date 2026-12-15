import Foundation
import Observation

/// The daily stretch as the screens see it.
@MainActor
@Observable
public final class StretchGate {
    /// Swaps allowed in a day, so the hard one cannot be dodged for ever.
    public static let swapLimit = 2

    public private(set) var isEnabled = true
    public private(set) var today = ""
    public private(set) var days: [String: StretchDay] = [:]
    public private(set) var streak = 0
    public private(set) var completed = 0

    @ObservationIgnored private let store: StretchStateStore
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date

    private var calendar: Calendar { currentCalendar() }

    public init(
        store: StretchStateStore, calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        currentCalendar = calendar
        self.clock = clock
    }

    private var entry: StretchDay? { days[today] }
    public var stretch: Stretch? { isEnabled ? entry.flatMap { StretchLibrary.stretch(id: $0.id) } : nil }
    public var status: StretchStatus? { entry?.status }
    public var note: String? { entry?.note }
    public var swapsLeft: Int { max(0, Self.swapLimit - (entry?.swaps ?? 0)) }
    public var level: Int { StretchPicker.level(completed: completed) }

    /// Reads the saved days, and chooses today's stretch the first time it is needed.
    public func refresh() {
        guard var state = try? store.read() else { return }
        let day = TodoRules.day(clock(), calendar: calendar)
        if state.enabled, state.days[day] == nil {
            let stretch = choose(for: day, in: state, shown: [])
            state.days[day] = StretchDay(id: stretch.id, shown: [stretch.id], swaps: 0, status: .pending)
            guard (try? store.save(state)) != nil else { return publish(state, day: day) }
        }
        publish(state, day: day)
    }

    /// Cheap: only notices a new date.
    public func tick() {
        if today != TodoRules.day(clock(), calendar: calendar) { refresh() }
    }

    public func setEnabled(_ enabled: Bool) {
        change { $0.enabled = enabled }
        refresh()
    }

    public func complete(note: String) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = clock()
        change {
            guard var entry = $0.days[today], entry.status == .pending else { return }
            entry.status = .done
            entry.note = trimmed.isEmpty ? nil : trimmed
            entry.doneAt = now
            $0.days[today] = entry
        }
    }

    public func skip() {
        change {
            guard var entry = $0.days[today], entry.status == .pending else { return }
            entry.status = .skipped
            $0.days[today] = entry
        }
    }

    /// False when there are no swaps left or the day is already settled.
    @discardableResult
    public func swap() -> Bool {
        guard let entry, entry.status == .pending, entry.swaps < Self.swapLimit else { return false }
        return change { state in
            guard var entry = state.days[today] else { return }
            let next = choose(for: today, in: state, shown: entry.shown)
            entry.id = next.id
            entry.shown.append(next.id)
            entry.swaps += 1
            state.days[today] = entry
        }
    }

    private func choose(for day: String, in state: StretchState, shown: [String]) -> Stretch {
        let yesterday = DayMath.shift(day, by: -1, calendar: calendar)
        let category = state.days[yesterday].flatMap { StretchLibrary.stretch(id: $0.id)?.category }
        return StretchPicker.pick(
            day: day, level: StretchPicker.level(completed: state.completed),
            recent: state.used.filter { $0.day != day }, yesterdayCategory: category, alsoExcluding: shown)
    }

    @discardableResult
    private func change(_ edit: (inout StretchState) -> Void) -> Bool {
        // An unreadable file is left alone rather than overwritten.
        guard var state = try? store.read() else { return false }
        let before = state
        edit(&state)
        guard state != before else { return true }
        guard (try? store.save(state)) != nil else { return false }
        publish(state, day: TodoRules.day(clock(), calendar: calendar))
        return true
    }

    private func publish(_ state: StretchState, day: String) {
        // Only assign changes, so screens are not redrawn for nothing.
        if isEnabled != state.enabled { isEnabled = state.enabled }
        if today != day { today = day }
        if days != state.days { days = state.days }
        let streak = state.streak(today: day, calendar: calendar)
        if self.streak != streak { self.streak = streak }
        if completed != state.completed { completed = state.completed }
    }
}

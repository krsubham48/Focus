import Foundation
import Observation

/// An earlier line, shown after today's is written.
public struct GratitudeLookBack: Equatable, Sendable {
    public let day: String
    public let text: String
}

/// The gratitude check as the screens see it.
@MainActor
@Observable
public final class GratitudeGate {
    public private(set) var isEnabled = false
    /// Nothing written for today yet.
    public private(set) var isPending = false
    /// Pending, and late enough that other apps are blocked.
    public private(set) var isLocked = false
    public private(set) var entries: [String: GratitudeEntry] = [:]
    /// Days let through with the PIN.
    public private(set) var passedDays: [String] = []
    /// The day the screens were last told about, so they redraw at midnight.
    public private(set) var today = ""

    @ObservationIgnored private let store: GratitudeStateStore
    @ObservationIgnored private let platform: any DayGating
    /// Read each time, so that a change of time zone is followed.
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let spelling: WordCheck
    @ObservationIgnored private let language: String

    private var calendar: Calendar { currentCalendar() }

    public init(
        store: GratitudeStateStore, platform: any DayGating,
        calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }, spelling: @escaping WordCheck, language: String
    ) {
        self.store = store
        self.platform = platform
        currentCalendar = calendar
        self.clock = clock
        self.spelling = spelling
        self.language = language
    }

    public var todayText: String? { entries[today]?.text }

    /// One line from at least a week ago. The same all day, and often another tomorrow.
    public var lookBack: GratitudeLookBack? {
        guard !today.isEmpty else { return nil }
        let cutoff = DayMath.shift(today, by: -7, calendar: calendar)
        let old = entries.filter { $0.key <= cutoff }.sorted { $0.key < $1.key }
        guard !old.isEmpty else { return nil }
        let pick = old[Int(StretchPicker.hash(today) % UInt64(old.count))]
        return GratitudeLookBack(day: pick.key, text: pick.value.text)
    }

    /// Newest first.
    public var history: [(day: String, entry: GratitudeEntry)] {
        entries.sorted { $0.key > $1.key }.map { ($0.key, $0.value) }
    }

    /// Days written in a row.
    public var streak: Int {
        GratitudeState(entries: entries).streak(today: today, calendar: calendar)
    }

    /// Brings iOS in line with the saved state. For app opening and settings changes.
    public func refresh() {
        guard let state = update() else { return }
        platform.schedule(enabled: state.enabled)
        platform.setBlocked(isLocked)
    }

    /// Called often while the app is open: acts only when noon or midnight passes.
    public func tick() {
        let wasLocked = isLocked
        guard update() != nil, isLocked != wasLocked else { return }
        platform.setBlocked(isLocked)
    }

    public func setEnabled(_ enabled: Bool) {
        change { $0.enabled = enabled }
    }

    /// Nil when saved. Otherwise why not, and nothing was changed.
    public func save(_ text: String) -> GratitudeProblem? {
        guard let state = try? store.read() else { return .couldNotSave }
        let day = TodoRules.day(clock(), calendar: calendar)
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let problem = GratitudeRules.problem(
            with: text, recent: state.recent(before: day, calendar: calendar), preferredLanguage: language,
            spelling: spelling)
        {
            return problem
        }
        guard change({ $0.write(text, day: day, at: clock()) }) else { return .couldNotSave }
        return nil
    }

    /// The PIN stood in for an entry. Nothing is written.
    public func passToday() {
        let day = TodoRules.day(clock(), calendar: calendar)
        change { $0.pass(day: day) }
    }

    @discardableResult
    private func change(_ edit: (inout GratitudeState) -> Void) -> Bool {
        // An unreadable file is left alone rather than overwritten.
        guard var state = try? store.read() else { return false }
        let before = state
        edit(&state)
        guard state != before else { return true }
        guard (try? store.save(state)) != nil else { return false }
        refresh()
        return true
    }

    private func update() -> GratitudeState? {
        guard let state = try? store.read() else { return nil }
        let now = clock()
        let pending = GratitudeRules.isPending(now: now, state: state, calendar: calendar)
        let locked = GratitudeRules.shouldBlock(now: now, state: state, calendar: calendar)
        let day = TodoRules.day(now, calendar: calendar)
        // Only assign changes, so screens are not redrawn for nothing.
        if isEnabled != state.enabled { isEnabled = state.enabled }
        if isPending != pending { isPending = pending }
        if isLocked != locked { isLocked = locked }
        if entries != state.entries { entries = state.entries }
        if passedDays != state.passedDays { passedDays = state.passedDays }
        if today != day { today = day }
        return state
    }
}

import Foundation
import Observation

/// One habit being changed for a stretch of days.
public struct HabitSwap: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let text: String
    public let startedOn: String
    /// Dates, oldest first.
    public var kept: [String]
    public var missed: [String]
    public var endedOn: String?
    /// "When I ...": the moment the habit is tied to. Optional.
    public var cue: String?
}

/// What a calendar day shows of the habit.
public struct HabitDay: Equatable, Sendable {
    public let text: String
    public let kept: Bool

    public init(text: String, kept: Bool) {
        self.text = text
        self.kept = kept
    }
}

public enum HabitSuggestions {
    public static let all = [
        "No phone for the first 30 minutes of the day",
        "Water before coffee",
        "Stairs instead of the lift",
        "Say thank you out loud, at least once a day",
        "Phone in another room at meals",
        "Ten minutes outside before work",
        "Stand up and stretch every hour",
        "Message one friend every day",
        "Write down one win before bed",
        "No screens for the last 30 minutes before sleep",
    ]
}

public struct HabitState: Codable, Equatable, Sendable {
    public var active: HabitSwap?
    public var past: [HabitSwap]

    public init(active: HabitSwap? = nil, past: [HabitSwap] = []) {
        self.active = active
        self.past = past
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        active = try values.decodeIfPresent(HabitSwap.self, forKey: .active)
        past = try values.decodeIfPresent([HabitSwap].self, forKey: .past) ?? []
    }
}

/// Kept in the app's own folder; no extension needs it.
public struct HabitStateStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// The fresh state when there is no file yet. Throws when a file is there but cannot be read.
    public func read() throws -> HabitState {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return HabitState()
        }
        return try JSONDecoder().decode(HabitState.self, from: data)
    }

    public func save(_ state: HabitState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: url, options: .atomic)
    }
}

/// The habit swap as the screens see it.
@MainActor
@Observable
public final class HabitGate {
    /// How long one habit is tried before the week is done.
    public static let weekLength = 7
    private static let longest = 80

    public private(set) var active: HabitSwap?
    public private(set) var past: [HabitSwap] = []
    public private(set) var today = ""

    @ObservationIgnored private let store: HabitStateStore
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date

    private var calendar: Calendar { currentCalendar() }

    public init(
        store: HabitStateStore, calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        currentCalendar = calendar
        self.clock = clock
    }

    /// True kept, false missed, nil not yet answered.
    public var todayAnswer: Bool? {
        guard let active else { return nil }
        if active.kept.contains(today) { return true }
        return active.missed.contains(today) ? false : nil
    }

    public var dayNumber: Int {
        active.map { DayMath.days(from: $0.startedOn, to: today, calendar: calendar) + 1 } ?? 0
    }

    public var isWeekDone: Bool {
        dayNumber > Self.weekLength || (dayNumber == Self.weekLength && todayAnswer != nil)
    }

    /// Days kept in a row, ending today, or yesterday while today is still to answer.
    public var streak: Int {
        guard let active else { return 0 }
        var day = today
        switch todayAnswer {
        case false: return 0
        case nil: day = DayMath.shift(today, by: -1, calendar: calendar)
        case true?: break
        }
        var count = 0
        while active.kept.contains(day) {
            count += 1
            day = DayMath.shift(day, by: -1, calendar: calendar)
        }
        return count
    }

    /// Yesterday was part of this habit and was not kept: missed, or never answered.
    public var missedYesterday: Bool {
        guard let active, dayNumber >= 2 else { return false }
        return !active.kept.contains(DayMath.shift(today, by: -1, calendar: calendar))
    }

    /// A kind word for today, never a scolding.
    public var encouragement: String? {
        guard let active else { return nil }
        switch todayAnswer {
        case true?: return "Nice. That counts."
        case false?: return "One miss is fine. Back on tomorrow."
        case nil:
            guard missedYesterday else { return nil }
            let twice = dayNumber >= 3 && !active.kept.contains(DayMath.shift(today, by: -2, calendar: calendar))
            return twice ? "Start again today. Make it smaller if you need to." : "Never miss twice."
        }
    }

    /// Every answered day with the habit it was for, for the calendar.
    public var history: [String: HabitDay] {
        var days: [String: HabitDay] = [:]
        for swap in past + (active.map { [$0] } ?? []) {
            for day in swap.kept { days[day] = HabitDay(text: swap.text, kept: true) }
            for day in swap.missed { days[day] = HabitDay(text: swap.text, kept: false) }
        }
        return days
    }

    public func refresh() {
        guard let state = try? store.read() else { return }
        publish(state)
    }

    /// Cheap: only notices a new date.
    public func tick() {
        if today != TodoRules.day(clock(), calendar: calendar) { refresh() }
    }

    /// Any habit being tried is filed as history first. False when the text cannot be used or saved.
    @discardableResult
    public func start(_ text: String, cue: String? = nil) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let cue = cue?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= Self.longest, (cue?.count ?? 0) <= Self.longest else { return false }
        let day = TodoRules.day(clock(), calendar: calendar)
        return change { state in
            if var old = state.active {
                old.endedOn = day
                state.past.append(old)
            }
            state.active = HabitSwap(
                id: UUID(), text: text, startedOn: day, kept: [], missed: [], endedOn: nil,
                cue: cue?.isEmpty == false ? cue : nil)
        }
    }

    /// Today's answer, changeable until the day ends.
    public func answer(kept: Bool) {
        let day = TodoRules.day(clock(), calendar: calendar)
        change { state in
            guard var swap = state.active else { return }
            swap.kept.removeAll { $0 == day }
            swap.missed.removeAll { $0 == day }
            if kept { swap.kept = (swap.kept + [day]).sorted() } else { swap.missed = (swap.missed + [day]).sorted() }
            state.active = swap
        }
    }

    public func end() {
        let day = TodoRules.day(clock(), calendar: calendar)
        change { state in
            guard var old = state.active else { return }
            old.endedOn = day
            state.past.append(old)
            state.active = nil
        }
    }

    @discardableResult
    private func change(_ edit: (inout HabitState) -> Void) -> Bool {
        // An unreadable file is left alone rather than overwritten.
        guard var state = try? store.read() else { return false }
        let before = state
        edit(&state)
        if state != before {
            guard (try? store.save(state)) != nil else { return false }
        }
        publish(state)
        return true
    }

    private func publish(_ state: HabitState) {
        let day = TodoRules.day(clock(), calendar: calendar)
        // Only assign changes, so screens are not redrawn for nothing.
        if today != day { today = day }
        if active != state.active { active = state.active }
        if past != state.past { past = state.past }
    }
}

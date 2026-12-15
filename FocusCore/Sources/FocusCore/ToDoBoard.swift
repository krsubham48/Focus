import Foundation
import Observation

/// Today's to-dos as the screens see them, read from Notion and remembered on the phone.
@MainActor
@Observable
public final class ToDoBoard {
    private static let quietTime: TimeInterval = 30
    private static let countsKept = 400

    public private(set) var problem: NotionResult?
    public private(set) var isReading = false
    /// Tomorrow's entry, to open it.
    public private(set) var tomorrowURL: URL?
    private var data = ToDoData()
    /// Kept here so that screens redraw when the date changes.
    private var today = ""

    @ObservationIgnored private let store: ToDoStore
    @ObservationIgnored private let notion: NotionGate
    @ObservationIgnored private let check: TodoGate
    /// Read each time, so that a change of time zone is followed.
    @ObservationIgnored private let currentCalendar: @Sendable () -> Calendar
    @ObservationIgnored private let clock: @Sendable () -> Date
    /// False while the saved file cannot be read. Nothing is saved until it can.
    @ObservationIgnored private var isLoaded = false
    @ObservationIgnored private var lastAsked: Date?
    @ObservationIgnored private var askedAgain = false

    private var calendar: Calendar { currentCalendar() }

    public init(
        store: ToDoStore, notion: NotionGate, check: TodoGate, calendar: @autoclosure @escaping @Sendable () -> Calendar = .current,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        self.notion = notion
        self.check = check
        currentCalendar = calendar
        self.clock = clock
        tick()
    }

    private var page: DayPage? { data.page?.day == today ? data.page : nil }

    public var todos: [ToDo] { ToDoList.build(page?.items ?? [], marks: data.marks) }
    public var next: ToDo? { ToDoList.next(todos, chosen: data.chosen) }
    public var chosen: String? { data.chosen }
    public var readAt: Date? { page == nil ? nil : data.readAt }
    public var todayURL: URL? { page?.url }
    public var plannedAt: Date? {
        data.plannedAt.flatMap { TodoRules.day($0, calendar: calendar) == today ? $0 : nil }
    }
    public var tomorrowPlanned: Bool { data.plannedAhead == day(1) }
    public var isConnected: Bool { notion.isConnected }

    public var reminders: ReminderSettings {
        get { data.reminders }
        set {
            data.reminders = newValue
            save()
        }
    }

    /// Notices a new date.
    public func tick() {
        loadIfNeeded()
        let now = day(0)
        if today != now { today = now }
    }

    /// Reads Notion again. Without `force`, not more than once in half a minute.
    public func refresh(force: Bool = false) async {
        tick()
        if isReading {
            if force { askedAgain = true }
            return
        }
        if !force, let lastAsked, clock().timeIntervalSince(lastAsked) < Self.quietTime { return }
        isReading = true
        defer { isReading = false }
        repeat {
            askedAgain = false
            await read()
        } while askedAgain
    }

    public func setPriority(_ priority: Priority?, for id: String) {
        let written = page?.items.first { $0.id == id }.flatMap { ToDoList.typed($0.text).priority?.rawValue }
        data.marks[id] = PriorityMark(level: priority?.rawValue ?? 0, typed: written)
        save()
    }

    public func setEstimate(_ minutes: Int, for id: String) {
        data.estimates[id] = minutes
        save()
    }

    public func estimate(for id: String) -> Int? { data.estimates[id] }

    /// An ID to do next, "" for no to-do, or nil to go by priority again.
    public func choose(_ id: String?) {
        data.chosen = id
        save()
    }

    public func count(for day: String) -> DayCount? { data.counts[day] }

    /// Every day's list and count kept so far, for the calendar.
    public var keptLists: [String: DayPage] { data.snapshots }
    public var keptCounts: [String: DayCount] { data.counts }

    /// A day's list as Focus last saw it, if it ever did.
    public func snapshot(for day: String) -> DayPage? { data.snapshots[day] }

    /// Reads one older day from Notion, for the calendar, and keeps it.
    public func load(day: String) async -> DayLoad {
        guard let results = await notion.read(days: [day]) else { return .notConnected }
        switch results[day] {
        case .page(let page):
            remember(page)
            save()
            return .loaded(page)
        case .failed(let result):
            return .failed(result)
        case .noEntry, nil:
            return .noEntry
        }
    }

    /// Kept only when the day has an entry, so a day with no page stays empty in the calendar.
    private func remember(_ page: DayPage) {
        guard page.url != nil || !page.items.isEmpty else { return }
        data.snapshots[page.day] = page
        data.counts[page.day] = Self.count(page)
    }

    /// For a disconnected Notion. The daily counts are history, and the reminder times settings: both stay.
    public func clear() {
        let (counts, snapshots, reminders) = (data.counts, data.snapshots, data.reminders)
        data = ToDoData()
        data.counts = counts
        data.snapshots = snapshots
        data.reminders = reminders
        problem = nil
        tomorrowURL = nil
        lastAsked = nil
        save()
    }

    private func read() async {
        let (now, ahead) = (day(0), day(1))
        // The first read of a day also settles how yesterday ended.
        let days = data.page?.day == now ? [now, ahead] : [now, ahead, day(-1)]
        lastAsked = clock()
        guard let results = await notion.read(days: days) else { return }
        tick()

        switch results[now] {
        case .page(let page):
            keep(page)
        case .noEntry:
            keep(DayPage(day: now, url: nil, items: []))
        case .failed(let result):
            problem = result
        case nil:
            break
        }

        switch results[ahead] {
        case .page(let page) where Self.isPlanned(page):
            remember(page)
            data.plannedAhead = ahead
            tomorrowURL = page.url
            check.confirm(day: ahead)
        case .page(let page):
            data.plannedAhead = nil
            tomorrowURL = page.url
            check.unconfirm(ahead)
        case .noEntry:
            data.plannedAhead = nil
            tomorrowURL = nil
            check.unconfirm(ahead)
        default:
            break
        }

        if days.count > 2, case .page(let page) = results[day(-1)] {
            remember(page)
            data.counts[page.day] = Self.count(page)
        }
        save()
    }

    private func keep(_ page: DayPage) {
        // A to-do picked by hand, or "No task", was for that day.
        if data.page?.day != page.day { data.chosen = nil }
        data.page = page
        data.readAt = clock()
        problem = nil
        data.counts[page.day] = Self.count(page)
        remember(page)
        for old in data.counts.keys.sorted().dropLast(Self.countsKept) { data.counts[old] = nil }
        if Self.isPlanned(page) {
            if plannedAt == nil { data.plannedAt = clock() }
            check.confirm(day: page.day)
        }
        guard !page.items.isEmpty else { return }
        // Forget what belongs to to-dos that are gone.
        let present = Set(page.items.map(\.id))
        data.marks = data.marks.filter { present.contains($0.key) }
        data.estimates = data.estimates.filter { present.contains($0.key) }
        if let chosen = data.chosen, chosen != "", !present.contains(chosen) { data.chosen = nil }
    }

    /// At least one to-do that was not struck out unfinished.
    private static func isPlanned(_ page: DayPage) -> Bool {
        page.items.contains { $0.done || !$0.struck }
    }

    private static func count(_ page: DayPage) -> DayCount {
        DayCount(
            done: page.items.filter(\.done).count,
            total: page.items.filter { $0.done || !$0.struck }.count)
    }

    private func day(_ offset: Int) -> String {
        let date = calendar.date(byAdding: .day, value: offset, to: clock()) ?? clock()
        return TodoRules.day(date, calendar: calendar)
    }

    private func loadIfNeeded() {
        guard !isLoaded, let saved = try? store.read() else { return }
        data = saved
        isLoaded = true
    }

    private func save() {
        guard isLoaded else { return }
        try? store.save(data)
    }
}

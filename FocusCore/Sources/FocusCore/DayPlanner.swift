import Foundation

/// Keeps the day's reminders in step with what Focus knows.
@MainActor
public final class DayPlanner {
    private let model: FocusModel
    private let board: ToDoBoard
    private let check: TodoGate
    private let notifier: any Notifying
    /// Read each time, so that a change of time zone is followed.
    private let currentCalendar: @Sendable () -> Calendar
    private let clock: @Sendable () -> Date

    private var calendar: Calendar { currentCalendar() }

    public init(
        model: FocusModel, board: ToDoBoard, check: TodoGate, notifier: any Notifying,
        calendar: @autoclosure @escaping @Sendable () -> Calendar = .current, clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.model = model
        self.board = board
        self.check = check
        self.notifier = notifier
        currentCalendar = calendar
        self.clock = clock
    }

    public func reschedule() {
        // Without the saved sessions, a reminder could land in the middle of one.
        guard model.isLoaded else { return }
        notifier.cancel(ids: DayReminders.ids)
        guard board.reminders.on else { return }
        notifier.schedule(DayReminders.plan(input, calendar: calendar))
    }

    /// Reads Notion and plans again: on opening, and now and then while closed.
    public func sync() async {
        check.refresh()
        await board.refresh(force: true)
        reschedule()
    }

    private var input: DayReminderInput {
        let now = clock()
        let todos = board.todos
        let open = ToDoList.queue(todos)
        let started = model.data.history.contains { calendar.isDate($0.startedAt, inSameDayAs: now) }
        return DayReminderInput(
            now: now, times: board.reminders.times, checkOn: check.isEnabled, todayPending: check.isPending,
            connected: board.isConnected, anyDone: todos.contains(where: \.done),
            sessionToday: started || model.session != nil, tomorrowPlanned: board.tomorrowPlanned,
            open: open.map(\.title),
            important: open.filter { $0.priority == .p1 || $0.priority == .p2 }.map(\.title),
            topMinutes: board.next.flatMap { board.estimate(for: $0.id) } ?? 30,
            sessionEnd: model.session?.endsAt)
    }
}

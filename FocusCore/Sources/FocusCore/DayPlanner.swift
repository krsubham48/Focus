import Foundation

/// Keeps the day's reminders in step with what Focus knows.
@MainActor
public final class DayPlanner {
    private let model: FocusModel
    private let board: ToDoBoard
    private let check: TodoGate
    private let gratitude: GratitudeGate?
    private let stretch: StretchGate?
    private let habit: HabitGate?
    private let week: WeekReviewGate?
    private let review: ReviewGate?
    private let notifier: any Notifying
    /// Read each time, so that a change of time zone is followed.
    private let currentCalendar: @Sendable () -> Calendar
    private let clock: @Sendable () -> Date

    private var calendar: Calendar { currentCalendar() }

    public init(
        model: FocusModel, board: ToDoBoard, check: TodoGate, gratitude: GratitudeGate? = nil, stretch: StretchGate? = nil,
        habit: HabitGate? = nil, review: ReviewGate? = nil, week: WeekReviewGate? = nil, notifier: any Notifying,
        calendar: @autoclosure @escaping @Sendable () -> Calendar = .current, clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.model = model
        self.board = board
        self.check = check
        self.gratitude = gratitude
        self.stretch = stretch
        self.habit = habit
        self.week = week
        self.review = review
        self.notifier = notifier
        currentCalendar = calendar
        self.clock = clock
    }

    public func reschedule() {
        // Without the saved sessions, a reminder could land in the middle of one.
        guard model.isLoaded else { return }
        notifier.cancel(ids: DayReminders.ids + DayReminders.gratitudeIds + DayReminders.stretchIds + [DayReminders.habitId, DayReminders.weekId]
                + DayReminders.reviewIds)
        guard board.reminders.on else { return }
        notifier.schedule(DayReminders.plan(input, calendar: calendar))
    }

    /// Reads Notion and plans again: on opening, and now and then while closed.
    public func sync() async {
        check.refresh()
        gratitude?.refresh()
        stretch?.refresh()
        habit?.refresh()
        week?.refresh()
        review?.refresh()
        await board.refresh(force: true)
        reschedule()
    }

    private var input: DayReminderInput {
        let now = clock()
        let gratitudeOn = gratitude?.isEnabled ?? false
        let todos = board.todos
        let open = ToDoList.queue(todos)
        let started = model.data.history.contains { calendar.isDate($0.startedAt, inSameDayAs: now) }
        var input = DayReminderInput(
            now: now, times: board.reminders.times, checkOn: check.isEnabled, todayPending: check.isPending,
            connected: board.isConnected, anyDone: todos.contains(where: \.done),
            sessionToday: started || model.session != nil, tomorrowPlanned: board.tomorrowPlanned,
            open: open.map(\.title),
            important: open.filter { $0.priority == .p1 || $0.priority == .p2 }.map(\.title),
            topMinutes: board.next.flatMap { board.estimate(for: $0.id) } ?? 30,
            sessionEnd: model.session?.endsAt)
        input.gratitudeOn = gratitudeOn
        input.gratitudePending = gratitude?.isPending ?? false
        input.stretchOn = stretch?.isEnabled ?? false
        input.stretchPending = stretch?.status == .pending
        input.stretchText = stretch?.stretch?.text
        input.habitText = habit?.active?.text
        input.habitPending = habit?.todayAnswer == nil
        // Planned for tonight while today is open; for tomorrow night once today is answered.
        if let habit {
            input.habitMissedYesterday = habit.todayAnswer == nil ? habit.missedYesterday : habit.todayAnswer == false
        }
        input.reviewMoments = review?.upcomingMoments ?? []
        input.weekOn = week?.isEnabled ?? false
        return input
    }
}

import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int = 7) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

/// A morning with Notion connected, nothing planned and nothing done.
private func input(_ change: (inout DayReminderInput) -> Void = { _ in }) -> DayReminderInput {
    var input = DayReminderInput(
        now: at(8), times: ReminderSettings().times, checkOn: true, todayPending: true, connected: true,
        anyDone: false, sessionToday: false, tomorrowPlanned: false, open: ["Call the bank", "Review the draft"],
        important: ["Call the bank"], topMinutes: 30, sessionEnd: nil)
    change(&input)
    return input
}

private func ids(_ input: DayReminderInput) -> [String] {
    DayReminders.plan(input, calendar: calendar).map(\.id)
}

struct DayRemindersTests {
    @Test func aFreshMorningPlansAllFour() {
        let plan = DayReminders.plan(input(), calendar: calendar)
        #expect(plan.map(\.id) == DayReminders.ids)
        #expect(plan.map(\.delay) == [3600, 10800, 28800, 46800])
        #expect(plan[1].title == "Start with your top to-do")
        #expect(plan[1].body == "Call the bank, about 30 minutes.")
        #expect(plan[1].action == ReminderAction(minutes: 30, task: "Call the bank"))
    }

    @Test func nothingPastIsScheduled() {
        let plan = DayReminders.plan(input { $0.now = at(17) }, calendar: calendar)
        #expect(plan.map(\.id) == ["focus.day.plan", "focus.day.tomorrow"])
        // 9am the next morning.
        #expect(plan[0].delay == 16 * 3600)
    }

    @Test func doneWorkAndPlansSilenceTheirReminders() {
        #expect(ids(input { $0.anyDone = true; $0.important = []; $0.tomorrowPlanned = true }) == ["focus.day.plan"])
    }

    @Test func aRunningSessionIsNotInterrupted() {
        #expect(ids(input { $0.sessionEnd = at(11, 30) }) == ["focus.day.check", "focus.day.tomorrow"])
    }

    @Test func withoutNotionOnlyTheMorningIsReminded() {
        let plan = DayReminders.plan(input { $0.connected = false }, calendar: calendar)
        #expect(plan.map(\.id) == ["focus.day.plan"])
        #expect(plan[0].body == "Only essentials work until you confirm your to-dos.")
    }

    @Test func namesTheImportantOnes() {
        let plan = DayReminders.plan(
            input { $0.important = ["Call the bank", "Review the draft"] }, calendar: calendar)
        let check = plan.first { $0.id == "focus.day.check" }
        #expect(check?.title == "2 important to-dos still open")
        #expect(check?.body == "Call the bank, Review the draft.")
    }

    @Test func aReminderFromAnotherDayStartsNothing() {
        #expect(!DayReminders.mayStart(deliveredAt: at(11, day: 6), now: at(9), calendar: calendar))
        #expect(DayReminders.mayStart(deliveredAt: at(11), now: at(12), calendar: calendar))
    }
}

private func item(_ text: String, done: Bool = false) -> String {
    #"{"id":"a","type":"to_do","has_children":false,"to_do":{"rich_text":[{"plain_text":"\#(text)"}],"checked":\#(done)}}"#
}

@MainActor private final class NoDayGate: DayGating {
    func schedule(enabled: Bool) {}
    func setBlocked(_ blocked: Bool) {}
}

@MainActor struct DayPlannerTests {
    private let fake = notion(blocks([item("P1 Call the bank")]))
    private let notifier = FakeNotifier()
    private let folder = URL.temporaryDirectory.appending(path: "planner-\(UUID().uuidString)")
    private let board: ToDoBoard
    private let planner: DayPlanner

    init() throws {
        let clock: @Sendable () -> Date = { at(8) }
        let vault = NotionVault(store: MemorySecretStore())
        try vault.save(connection)
        let check = TodoGate(
            store: TodoStateStore(url: folder.appending(path: "todo.json")), platform: NoDayGate(),
            calendar: calendar, clock: clock)
        let gate = NotionGate(vault: vault, client: fake.client, calendar: calendar, clock: clock)
        board = ToDoBoard(
            store: ToDoStore(url: folder.appending(path: "todos.json")), notion: gate, check: check,
            calendar: calendar, clock: clock)
        let model = FocusModel(
            store: FocusStore(url: folder.appending(path: "focus.json")),
            vault: PINVault(store: MemorySecretStore(), iterations: 10), notifier: notifier, opener: FakeOpener(),
            activity: FakeActivity(), blocker: FakeBlocker(), clock: clock)
        planner = DayPlanner(
            model: model, board: board, check: check, notifier: notifier, calendar: calendar, clock: clock)
    }

    @Test func syncingReadsAndReschedules() async {
        await planner.sync()
        #expect(notifier.pending.map(\.id).contains("focus.day.check"))
        fake.replies["GET /v1/blocks/page/children?page_size=100"] = blocks([item("P1 Call the bank", done: true)])
        await planner.sync()
        #expect(!notifier.pending.map(\.id).contains("focus.day.check"))
    }

    @Test func switchedOffRemindersAreCancelled() async {
        await planner.sync()
        #expect(!notifier.pending.isEmpty)
        board.reminders = ReminderSettings(on: false)
        planner.reschedule()
        #expect(notifier.pending.isEmpty)
    }
}

struct GratitudeRemindersTests {
    private func plan(_ change: (inout DayReminderInput) -> Void = { _ in }) -> [Reminder] {
        DayReminders.plan(
            input {
                $0.gratitudeOn = true
                $0.gratitudePending = true
                $0.connected = false
                $0.checkOn = false
                change(&$0)
            }, calendar: calendar)
    }

    private func gratitude(_ plan: [Reminder]) -> [Reminder] { plan.filter { DayReminders.gratitudeIds.contains($0.id) } }

    @Test func aMorningWithNothingWrittenRemindsAtHalfPastNineAndHalfPastEleven() {
        let reminders = gratitude(plan())
        #expect(reminders.map(\.id) == DayReminders.gratitudeIds)
        #expect(reminders.map(\.delay) == [5400, 12600])
        #expect(reminders[1].title.contains("Noon"))
    }

    @Test func aTimeThatHasPassedMovesToTomorrow() {
        let reminders = gratitude(plan { $0.now = at(10) })
        // 9:30 tomorrow, and 11:30 today.
        let expected: [TimeInterval] = [84_600, 5_400]
        #expect(reminders.map(\.delay) == expected)
    }

    @Test func writtenTodayMeansOnlyTomorrowIsReminded() {
        let reminders = gratitude(plan { $0.gratitudePending = false })
        let expected: [TimeInterval] = [91_800, 99_000]
        #expect(reminders.map(\.delay) == expected)
    }

    @Test func switchedOffThereAreNone() {
        #expect(gratitude(plan { $0.gratitudeOn = false }).isEmpty)
    }

    @Test func aRunningSessionIsNotInterrupted() {
        let reminders = gratitude(plan { $0.sessionEnd = at(10) })
        #expect(reminders.map(\.id) == ["focus.day.gratitude.late"])
    }
}

struct StretchRemindersTests {
    private func plan(_ change: (inout DayReminderInput) -> Void = { _ in }) -> [Reminder] {
        DayReminders.plan(
            input {
                $0.connected = false
                $0.checkOn = false
                $0.stretchOn = true
                $0.stretchPending = true
                $0.stretchText = "Take a different way to somewhere you go often."
                change(&$0)
            }, calendar: calendar)
    }

    private func stretch(_ plan: [Reminder]) -> [Reminder] { plan.filter { DayReminders.stretchIds.contains($0.id) } }

    @Test func aMorningWithTheStretchToDoRemindsAtQuarterPastNineAndSevenWithItsText() {
        let reminders = stretch(plan())
        #expect(reminders.map(\.id) == DayReminders.stretchIds)
        #expect(reminders.map(\.delay) == [4500, 39_600])
        #expect(reminders[0].body == "Take a different way to somewhere you go often.")
        #expect(reminders[1].title.contains("still time"))
    }

    @Test func aTimeThatHasPassedMovesToTomorrowWithoutTheTextOfToday() {
        let reminders = stretch(plan { $0.now = at(10) })
        // 9:15 tomorrow, and 19:00 today.
        let expected: [TimeInterval] = [83_700, 32_400]
        #expect(reminders.map(\.delay) == expected)
        #expect(reminders[0].body != "Take a different way to somewhere you go often.")
    }

    @Test func settledTodayMeansOnlyTomorrowIsReminded() {
        let reminders = stretch(plan { $0.stretchPending = false })
        let expected: [TimeInterval] = [90_900, 126_000]
        #expect(reminders.map(\.delay) == expected)
    }

    @Test func switchedOffThereAreNone() {
        #expect(stretch(plan { $0.stretchOn = false }).isEmpty)
    }
}

struct HabitRemindersTests {
    private func plan(_ change: (inout DayReminderInput) -> Void = { _ in }) -> [Reminder] {
        DayReminders.plan(
            input {
                $0.connected = false
                $0.checkOn = false
                $0.habitText = "Stairs instead of the lift"
                $0.habitPending = true
                change(&$0)
            }, calendar: calendar)
    }

    private func habit(_ plan: [Reminder]) -> [Reminder] { plan.filter { $0.id == DayReminders.habitId } }

    @Test func anUnansweredDayRemindsAtEightInTheEvening() {
        let reminders = habit(plan())
        #expect(reminders.map(\.delay) == [43_200])
        #expect(reminders[0].title == "Did you keep it today?")
        #expect(reminders[0].body == "Stairs instead of the lift")
    }

    @Test func anAnsweredDayIsRemindedTomorrow() {
        #expect(habit(plan { $0.habitPending = false }).map(\.delay) == [43_200 + 86_400])
    }

    @Test func withoutAHabitThereIsNone() {
        #expect(habit(plan { $0.habitText = nil }).isEmpty)
    }

    @Test func aRunningSessionIsNotInterrupted() {
        #expect(habit(plan { $0.sessionEnd = at(21) }).isEmpty)
    }
}

struct ReviewRemindersTests {
    private func plan(_ moments: [Date], _ change: (inout DayReminderInput) -> Void = { _ in }) -> [Reminder] {
        DayReminders.plan(
            input {
                $0.connected = false
                $0.checkOn = false
                $0.reviewMoments = moments
                change(&$0)
            }, calendar: calendar)
            .filter { DayReminders.reviewIds.contains($0.id) }
    }

    @Test func eachFutureMomentGetsANotificationAtItsTime() {
        let reminders = plan([at(10), at(15, 30), at(20, day: 8)])
        #expect(reminders.map(\.delay) == [7200, 27_000, 129_600])
        #expect(reminders.map(\.id) == Array(DayReminders.reviewIds.prefix(3)))
        #expect(reminders[0].title == "Time to review your to-dos")
        #expect(reminders[0].body.contains("Open today's page"))
    }

    @Test func aMomentThatHasPassedIsLeftOut() {
        #expect(plan([at(7), at(10)]).map(\.delay) == [7200])
    }

    @Test func aRunningSessionDoesNotHideTheNotification() {
        #expect(plan([at(10)]) { $0.sessionEnd = at(11) }.map(\.delay) == [7200])
    }

    @Test func noMomentsNoNotifications() {
        #expect(plan([]).isEmpty)
    }

    @Test func thereIsAnIdForEveryMomentThatCanBePlanned() {
        #expect(DayReminders.reviewIds.count == 3 * (ReviewRules.daysAhead + 1))
    }
}

struct HabitMissReminderTests {
    private func reminder(missed: Bool) -> Reminder? {
        DayReminders.plan(
            input {
                $0.connected = false
                $0.checkOn = false
                $0.habitText = "Stairs instead of the lift"
                $0.habitPending = true
                $0.habitMissedYesterday = missed
            }, calendar: calendar
        ).first { $0.id == DayReminders.habitId }
    }

    @Test func afterAMissTheReminderSaysNeverMissTwice() {
        #expect(reminder(missed: true)?.title == "Never miss twice")
        #expect(reminder(missed: true)?.body == "Stairs instead of the lift")
    }

    @Test func otherwiseItAsksWhetherItWasKept() {
        #expect(reminder(missed: false)?.title == "Did you keep it today?")
    }
}

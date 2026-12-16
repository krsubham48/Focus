import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

/// December 2026: the 20th is a Sunday, the 21st a Monday.
private func at(_ hour: Int, _ minute: Int = 0, day: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private final class Clock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor struct WeekReviewTests {
    private let store = WeekReviewStore(
        url: URL.temporaryDirectory.appending(path: "week-\(UUID().uuidString)/week.json"))
    private let clock = Clock(at(10, day: 16))

    private func gate() -> WeekReviewGate {
        let gate = WeekReviewGate(store: store, calendar: calendar, clock: { [clock] in clock.now })
        gate.refresh()
        return gate
    }

    private func go(_ gate: WeekReviewGate, _ date: Date) {
        clock.now = date
        gate.refresh()
    }

    @Test func midweekThereIsNothingToReview() {
        let gate = gate()
        #expect(!gate.isDue && gate.weekKey == nil)
    }

    @Test func sundayBeforeSixItIsNotYetTime() {
        let gate = gate()
        go(gate, at(17, 59, day: 20))
        #expect(!gate.isDue)
    }

    @Test func fromSundaySixTheWeekThatEndedIsDue() {
        let gate = gate()
        go(gate, at(18, day: 20))
        #expect(gate.isDue)
        #expect(gate.weekKey == "2026-12-14")
        #expect(gate.days.first == "2026-12-14" && gate.days.last == "2026-12-20" && gate.days.count == 7)
    }

    @Test func mondayMorningStillOffersTheSameWeek() {
        let gate = gate()
        go(gate, at(11, 59, day: 21))
        #expect(gate.isDue)
        #expect(gate.weekKey == "2026-12-14")
    }

    @Test func mondayFromNoonTheChanceHasPassed() {
        let gate = gate()
        go(gate, at(12, day: 21))
        #expect(!gate.isDue)
    }

    @Test func savingKeepsTheIntentionTrimmedAndClosesTheReview() {
        let gate = gate()
        go(gate, at(19, day: 20))
        #expect(gate.save(intention: "  Walk after lunch  "))
        #expect(!gate.isDue)
        #expect(gate.entry(for: "2026-12-14")?.intention == "Walk after lunch")
        #expect(gate.history.map(\.week) == ["2026-12-14"])
        go(gate, at(9, day: 21))
        #expect(!gate.isDue)
    }

    @Test func aBlankIntentionStillCountsAsLookingBack() {
        let gate = gate()
        go(gate, at(19, day: 20))
        #expect(gate.save(intention: "   "))
        #expect(gate.entry(for: "2026-12-14")?.intention == "")
    }

    @Test func anOverlongIntentionIsRefused() {
        let gate = gate()
        go(gate, at(19, day: 20))
        #expect(!gate.save(intention: String(repeating: "x", count: 81)))
        #expect(gate.isDue)
    }

    @Test func savingOutsideTheWindowIsRefused() {
        let gate = gate()
        #expect(!gate.save(intention: "Anything"))
        #expect(gate.history.isEmpty)
    }

    @Test func theReviewIsRememberedAcrossLaunches() {
        let first = gate()
        go(first, at(19, day: 20))
        first.save(intention: "Read before bed")
        let second = WeekReviewGate(store: store, calendar: calendar, clock: { [clock] in clock.now })
        second.refresh()
        #expect(second.entry(for: "2026-12-14")?.intention == "Read before bed")
        #expect(!second.isDue)
    }

    @Test func turnedOffItIsNeverDue() {
        let gate = gate()
        gate.setEnabled(false)
        go(gate, at(19, day: 20))
        #expect(!gate.isEnabled && !gate.isDue)
        gate.setEnabled(true)
        #expect(gate.isDue)
    }

    private func record(_ day: Int, _ minutes: Int, _ outcome: SessionOutcome = .completed) -> SessionRecord {
        SessionRecord(
            id: UUID(), startedAt: at(10, day: day), endedAt: at(11, day: day), plannedMinutes: minutes, outcome: outcome)
    }

    @Test func theWeeksFocusCountsOnlyCompletedSessionsOfThoseSevenDays() {
        let gate = gate()
        go(gate, at(19, day: 20))
        let history = [
            record(13, 60), record(14, 25), record(17, 30), record(20, 20), record(18, 45, .quitEarly), record(21, 90),
        ]
        let focus = gate.focus(history: history)
        #expect(focus.minutes == 75 && focus.sessions == 3)
    }

    @Test func withNoWeekOpenTheFocusIsNothing() {
        let focus = gate().focus(history: [record(14, 25)])
        #expect(focus.minutes == 0 && focus.sessions == 0)
    }

    @Test func theNextReminderIsTheComingSundayAtSix() {
        #expect(WeekReviewRules.nextReminder(after: at(10, day: 16), calendar: calendar) == at(18, day: 20))
    }

    @Test func onSundayAfterSixTheReminderIsNextWeek() {
        #expect(WeekReviewRules.nextReminder(after: at(18, 1, day: 20), calendar: calendar) == at(18, day: 27))
        #expect(WeekReviewRules.nextReminder(after: at(9, day: 20), calendar: calendar) == at(18, day: 20))
    }
}

struct WeekReminderTests {
    private func plan(on: Bool) -> [Reminder] {
        var input = DayReminderInput(
            now: at(10, day: 16), times: ReminderSettings().times, checkOn: false, todayPending: false,
            connected: false, anyDone: false, sessionToday: false, tomorrowPlanned: false, open: [], important: [],
            topMinutes: 30, sessionEnd: nil)
        input.weekOn = on
        return DayReminders.plan(input, calendar: calendar)
    }

    @Test func aSundayEveningReminderWhenTheWeekReviewIsOn() {
        let reminder = plan(on: true).first { $0.id == DayReminders.weekId }
        #expect(reminder?.title == "Look back at your week")
        #expect(reminder?.delay == at(18, day: 20).timeIntervalSince(at(10, day: 16)))
    }

    @Test func nothingWhenItIsOff() {
        #expect(plan(on: false).isEmpty)
    }
}

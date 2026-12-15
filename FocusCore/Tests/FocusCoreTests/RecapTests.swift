import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func session(day: Int, hour: Int = 10, minutes: Int = 25, outcome: SessionOutcome = .completed, task: String? = nil)
    -> SessionRecord
{
    SessionRecord(
        id: UUID(), startedAt: at(hour, day: day), endedAt: at(hour, minutes, day: day), plannedMinutes: minutes,
        outcome: outcome, task: task)
}

private func item(_ id: String, done: Bool = false, struck: Bool = false) -> ToDoItem {
    ToDoItem(id: id, text: "Task \(id)", done: done, struck: struck, heading: nil)
}

private func sources() -> RecapSources {
    var gratitude = GratitudeState()
    gratitude.write("Fresh bread", day: "2026-12-10", at: at(8, day: 10))
    gratitude.pass(day: "2026-12-11")
    return RecapSources(
        gratitude: gratitude.entries, passedDays: gratitude.passedDays,
        snapshots: [
            "2026-12-10": DayPage(
                day: "2026-12-10", url: nil, items: [item("a", done: true), item("b"), item("c", struck: true)])
        ],
        counts: ["2026-12-09": DayCount(done: 2, total: 5), "2026-12-10": DayCount(done: 0, total: 0)],
        sessions: [
            session(day: 10, hour: 15, minutes: 30, task: "Write report"), session(day: 10, hour: 9, minutes: 25),
            session(day: 10, hour: 11, minutes: 20, outcome: .quitEarly), session(day: 12),
        ])
}

struct RecapTests {
    @Test func aDayCollectsEverythingKeptForIt() {
        let recap = Recap.day("2026-12-10", in: sources(), calendar: calendar)
        #expect(recap.gratitude == "Fresh bread")
        #expect(recap.todos.map(\.id) == ["a", "b", "c"])
        #expect(recap.count == DayCount(done: 1, total: 2))
        #expect(!recap.isEmpty)
    }

    @Test func sessionsAreOldestFirstAndOnlyFinishedOnesCountAsFocusTime() {
        let recap = Recap.day("2026-12-10", in: sources(), calendar: calendar)
        #expect(recap.sessions.map(\.plannedMinutes) == [25, 20, 30])
        #expect(recap.focusMinutes == 55)
        #expect(recap.sessions.last?.task == "Write report")
    }

    @Test func aDayKnownOnlyByItsCountShowsTheCount() {
        let recap = Recap.day("2026-12-09", in: sources(), calendar: calendar)
        #expect(recap.todos.isEmpty)
        #expect(recap.count == DayCount(done: 2, total: 5))
        #expect(!recap.isEmpty)
    }

    @Test func aDayLetThroughWithThePINSaysSo() {
        let recap = Recap.day("2026-12-11", in: sources(), calendar: calendar)
        #expect(recap.gratitude == nil && recap.gratitudePassed)
        #expect(!recap.isEmpty)
    }

    @Test func aDayWithNothingIsEmpty() {
        let recap = Recap.day("2026-12-13", in: sources(), calendar: calendar)
        #expect(recap.isEmpty)
        #expect(recap.count == nil && recap.sessions.isEmpty)
    }

    @Test func aCountOfNothingIsNoCount() {
        #expect(Recap.day("2026-12-10", in: RecapSources(counts: ["2026-12-10": DayCount(done: 0, total: 0)]), calendar: calendar).count == nil)
    }

    @Test func aMonthsMarksOnlyListDaysWithSomething() {
        let days = (1...31).map { String(format: "2026-12-%02d", $0) }
        let marks = Recap.marks(for: days, in: sources(), calendar: calendar)
        #expect(Set(marks.keys) == ["2026-12-09", "2026-12-10", "2026-12-11", "2026-12-12"])
        #expect(marks["2026-12-10"] == DayMarks(grateful: true, todos: DayCount(done: 1, total: 2), sessions: 3))
        #expect(marks["2026-12-11"] == DayMarks(grateful: false, todos: nil, sessions: 0, passed: true))
        #expect(marks["2026-12-12"]?.sessions == 1)
    }
}

struct RecapStretchTests {
    private func sources() -> RecapSources {
        let first = StretchLibrary.all[3]
        let second = StretchLibrary.all[20]
        return RecapSources(
            stretch: [
                "2026-12-10": StretchDay(
                    id: first.id, shown: [first.id], swaps: 0, status: .done, note: "Felt odd, then good.", doneAt: nil),
                "2026-12-11": StretchDay(id: second.id, shown: [second.id], swaps: 1, status: .skipped, note: nil, doneAt: nil),
                "2026-12-12": StretchDay(id: first.id, shown: [first.id], swaps: 0, status: .pending, note: nil, doneAt: nil),
            ],
            habits: [
                "2026-12-10": HabitDay(text: "Stairs", kept: true), "2026-12-11": HabitDay(text: "Stairs", kept: false),
            ])
    }

    @Test func aDoneStretchShowsItsTextAndNote() {
        let recap = Recap.day("2026-12-10", in: sources(), calendar: calendar)
        #expect(recap.stretch?.text == StretchLibrary.all[3].text)
        #expect(recap.stretch?.status == .done && recap.stretch?.note == "Felt odd, then good.")
        #expect(recap.habit == HabitDay(text: "Stairs", kept: true))
        #expect(!recap.isEmpty)
    }

    @Test func aSkippedStretchIsShownToo() {
        let recap = Recap.day("2026-12-11", in: sources(), calendar: calendar)
        #expect(recap.stretch?.status == .skipped)
        #expect(recap.habit?.kept == false)
    }

    @Test func aStretchNeverAnsweredIsNotAMemory() {
        let recap = Recap.day("2026-12-12", in: sources(), calendar: calendar)
        #expect(recap.stretch == nil && recap.isEmpty)
    }

    @Test func marksSayWhatWasDone() {
        let days = ["2026-12-10", "2026-12-11", "2026-12-12"]
        let marks = Recap.marks(for: days, in: sources(), calendar: calendar)
        #expect(marks["2026-12-10"]?.stretchDone == true && marks["2026-12-10"]?.habitKept == true)
        #expect(marks["2026-12-11"]?.stretchDone == false && marks["2026-12-11"]?.habitKept == false)
        #expect(marks["2026-12-12"] == nil)
    }
}

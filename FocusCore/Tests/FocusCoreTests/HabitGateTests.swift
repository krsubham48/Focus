import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, day: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
}

private final class HabitClock: @unchecked Sendable {
    var now = at(9, day: 16)
}

@MainActor struct HabitGateTests {
    private let clock = HabitClock()
    private let store = HabitStateStore(url: URL.temporaryDirectory.appending(path: "habit-\(UUID().uuidString)/habit.json"))

    private func gate() -> HabitGate {
        HabitGate(store: store, calendar: calendar, clock: { [clock] in clock.now })
    }

    private func go(_ gate: HabitGate, to day: Int) {
        clock.now = at(9, day: day)
        gate.refresh()
    }

    @Test func startingAHabitMakesItTodaysDayOne() {
        let gate = gate()
        gate.refresh()
        #expect(gate.active == nil)
        #expect(gate.start("  No phone for the first 30 minutes  "))
        #expect(gate.active?.text == "No phone for the first 30 minutes")
        #expect(gate.dayNumber == 1 && gate.todayAnswer == nil && gate.streak == 0)
    }

    @Test func aBlankOrOverlongHabitIsNotStarted() {
        let gate = gate()
        gate.refresh()
        #expect(!gate.start("   "))
        #expect(!gate.start(String(repeating: "x", count: 81)))
        #expect(gate.active == nil)
    }

    @Test func keepingAndMissingAreAnsweredForTodayAndCanBeChanged() {
        let gate = gate()
        gate.refresh()
        gate.start("Water before coffee")
        gate.answer(kept: true)
        #expect(gate.todayAnswer == true && gate.streak == 1)
        gate.answer(kept: false)
        #expect(gate.todayAnswer == false && gate.streak == 0)
        gate.answer(kept: true)
        #expect(gate.todayAnswer == true)
        #expect(gate.active?.kept == ["2026-12-16"] && gate.active?.missed == [])
    }

    @Test func theRunCountsDaysKeptInARow() {
        let gate = gate()
        gate.refresh()
        gate.start("Stairs")
        for day in 16...18 {
            go(gate, to: day)
            gate.answer(kept: true)
        }
        #expect(gate.streak == 3 && gate.dayNumber == 3)
        go(gate, to: 19)
        #expect(gate.todayAnswer == nil && gate.streak == 3)
        gate.answer(kept: false)
        #expect(gate.streak == 0)
        go(gate, to: 20)
        gate.answer(kept: true)
        #expect(gate.streak == 1)
    }

    @Test func aForgottenDayBreaksTheRun() {
        let gate = gate()
        gate.refresh()
        gate.start("Stairs")
        gate.answer(kept: true)
        go(gate, to: 18)
        #expect(gate.streak == 0)
    }

    @Test func theWeekIsDoneAfterDaySevenAnswered() {
        let gate = gate()
        gate.refresh()
        gate.start("Stairs")
        for day in 16...21 {
            go(gate, to: day)
            gate.answer(kept: true)
        }
        #expect(!gate.isWeekDone && gate.dayNumber == 6)
        go(gate, to: 22)
        #expect(gate.dayNumber == 7 && !gate.isWeekDone)
        gate.answer(kept: true)
        #expect(gate.isWeekDone)
        go(gate, to: 23)
        #expect(gate.isWeekDone && gate.dayNumber == 8)
    }

    @Test func startingANewHabitFilesTheOldOneAsHistory() {
        let gate = gate()
        gate.refresh()
        gate.start("Stairs")
        gate.answer(kept: true)
        go(gate, to: 17)
        gate.start("Water before coffee")
        #expect(gate.active?.text == "Water before coffee" && gate.dayNumber == 1)
        #expect(gate.past.map(\.text) == ["Stairs"])
        #expect(gate.past.first?.endedOn == "2026-12-17")
    }

    @Test func finishingFilesItToo() {
        let gate = gate()
        gate.refresh()
        gate.start("Stairs")
        gate.end()
        #expect(gate.active == nil && gate.past.count == 1)
    }

    @Test func theCalendarSeesEveryAnsweredDayWithItsHabit() {
        let gate = gate()
        gate.refresh()
        gate.start("Stairs")
        gate.answer(kept: true)
        go(gate, to: 17)
        gate.answer(kept: false)
        go(gate, to: 18)
        gate.start("Water")
        gate.answer(kept: true)
        #expect(gate.history["2026-12-16"] == HabitDay(text: "Stairs", kept: true))
        #expect(gate.history["2026-12-17"] == HabitDay(text: "Stairs", kept: false))
        #expect(gate.history["2026-12-18"] == HabitDay(text: "Water", kept: true))
    }

    @Test func anUnreadableFileIsLeftAlone() throws {
        let gate = gate()
        gate.refresh()
        try FileManager.default.createDirectory(at: store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("nonsense".utf8).write(to: store.url)
        #expect(!gate.start("Stairs"))
        #expect(try String(contentsOf: store.url, encoding: .utf8) == "nonsense")
    }

    @Test func suggestionsAreShortAndDistinct() {
        let all = HabitSuggestions.all
        #expect(all.count >= 8 && Set(all).count == all.count)
        #expect(all.allSatisfy { $0.count <= 80 })
    }
}

import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, day: Int = 16) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
}

private final class StretchClock: @unchecked Sendable {
    var now = at(9)
}

@MainActor struct StretchGateTests {
    private let clock = StretchClock()
    private let store = StretchStateStore(url: URL.temporaryDirectory.appending(path: "stretch-\(UUID().uuidString)/stretch.json"))

    private func gate() -> StretchGate {
        StretchGate(store: store, calendar: calendar, clock: { [clock] in clock.now })
    }

    @Test func aStretchIsChosenForTodayAndKept() throws {
        let gate = gate()
        gate.refresh()
        let first = try #require(gate.stretch)
        #expect(gate.status == .pending && gate.swapsLeft == 2)
        // Opening again, or a new gate, shows the same one.
        gate.refresh()
        #expect(gate.stretch == first)
        let reopened = self.gate()
        reopened.refresh()
        #expect(reopened.stretch == first)
    }

    @Test func doneSavesTheNoteAndCounts() throws {
        let gate = gate()
        gate.refresh()
        gate.complete(note: "  Felt odd, then good.  ")
        #expect(gate.status == .done && gate.completed == 1 && gate.streak == 1)
        #expect(gate.note == "Felt odd, then good.")
        #expect(try store.read().days["2026-12-16"]?.doneAt == at(9))
    }

    @Test func aNoteIsOptional() {
        let gate = gate()
        gate.refresh()
        gate.complete(note: "   ")
        #expect(gate.status == .done && gate.note == nil)
    }

    @Test func swappingGivesAnotherTwiceThenStops() throws {
        let gate = gate()
        gate.refresh()
        let first = try #require(gate.stretch)
        #expect(gate.swap())
        let second = try #require(gate.stretch)
        #expect(gate.swap())
        let third = try #require(gate.stretch)
        #expect(Set([first.id, second.id, third.id]).count == 3)
        #expect(gate.swapsLeft == 0)
        #expect(!gate.swap())
        #expect(gate.stretch == third)
    }

    @Test func aDoneOrSkippedDayCannotBeSwapped() {
        let gate = gate()
        gate.refresh()
        gate.complete(note: "")
        #expect(!gate.swap())
        let other = self.gate()
        clock.now = at(9, day: 17)
        other.refresh()
        other.skip()
        #expect(other.status == .skipped && !other.swap())
    }

    @Test func aSkippedDayEndsTheStreak() {
        let gate = gate()
        for day in 14...15 {
            clock.now = at(9, day: day)
            gate.refresh()
            gate.complete(note: "")
        }
        clock.now = at(9, day: 16)
        gate.refresh()
        gate.skip()
        #expect(gate.streak == 0 && gate.completed == 2)
        clock.now = at(9, day: 17)
        gate.refresh()
        gate.complete(note: "")
        #expect(gate.streak == 1)
    }

    @Test func daysInARowCountEvenWhileTodayIsStillToDo() {
        let gate = gate()
        for day in 13...15 {
            clock.now = at(9, day: day)
            gate.refresh()
            gate.complete(note: "")
        }
        clock.now = at(9, day: 16)
        gate.refresh()
        #expect(gate.status == .pending && gate.streak == 3)
    }

    @Test func aNewDayBringsANewStretchAndLevelsRiseWithDoneOnes() {
        let gate = gate()
        for day in 1...8 {
            clock.now = at(9, day: day)
            gate.refresh()
            gate.complete(note: "")
        }
        #expect(gate.level == 2)
    }

    @Test func switchedOffThereIsNothingToShow() {
        let gate = gate()
        gate.refresh()
        gate.setEnabled(false)
        #expect(!gate.isEnabled && gate.stretch == nil)
        gate.setEnabled(true)
        #expect(gate.stretch != nil)
    }

    @Test func anUnreadableFileIsLeftAlone() throws {
        let gate = gate()
        gate.refresh()
        try Data("nonsense".utf8).write(to: store.url)
        gate.complete(note: "")
        #expect(try String(contentsOf: store.url, encoding: .utf8) == "nonsense")
    }

    @Test func theCalendarCanReadEveryDay() {
        let gate = gate()
        gate.refresh()
        gate.complete(note: "Fine")
        #expect(gate.days["2026-12-16"]?.status == .done)
    }
}

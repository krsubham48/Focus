import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int = 15) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private let words: Set<String> = [
    "fresh", "bread", "and", "quiet", "evening", "at", "home", "warm", "walk", "in", "the", "sun", "with", "family",
    "coffee", "a", "good", "friend", "morning", "my", "sister's", "kind", "call",
]

@MainActor private final class FakeDayGate: DayGating {
    var scheduled: Bool?
    var blocked: [Bool] = []
    func schedule(enabled: Bool) { scheduled = enabled }
    func setBlocked(_ blocked: Bool) { self.blocked.append(blocked) }
}

private final class Clock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor struct GratitudeGateTests {
    private let platform = FakeDayGate()
    private let store = GratitudeStateStore(
        url: URL.temporaryDirectory.appending(path: "gratitude-\(UUID().uuidString)/gratitude.json"))
    private let clock = Clock(at(10))

    private func gate(enabled: Bool = true) throws -> GratitudeGate {
        try store.save(GratitudeState(enabled: enabled))
        return GratitudeGate(
            store: store, platform: platform, calendar: calendar, clock: { [clock] in clock.now },
            spelling: { word, language in language == "en" ? words.contains(word.lowercased()) : nil }, language: "en")
    }

    @Test func refreshingAfterNoonWithNothingWrittenBlocks() throws {
        clock.now = at(13)
        let gate = try gate()
        gate.refresh()
        #expect(gate.isEnabled && gate.isPending && gate.isLocked)
        #expect(platform.scheduled == true)
        #expect(platform.blocked == [true])
    }

    @Test func beforeNoonItIsPendingButNotBlocked() throws {
        let gate = try gate()
        gate.refresh()
        #expect(gate.isPending && !gate.isLocked)
        #expect(platform.blocked == [false])
    }

    @Test func offDoesNotScheduleOrBlock() throws {
        clock.now = at(13)
        let gate = try gate(enabled: false)
        gate.refresh()
        #expect(!gate.isEnabled && !gate.isPending && !gate.isLocked)
        #expect(platform.scheduled == false)
    }

    @Test func aGoodEntryIsSavedAndUnblocks() throws {
        clock.now = at(13)
        let gate = try gate()
        gate.refresh()
        #expect(gate.save("Fresh bread and quiet evening at home") == nil)
        #expect(!gate.isPending && !gate.isLocked)
        #expect(gate.todayText == "Fresh bread and quiet evening at home")
        #expect(platform.blocked.last == false)
        #expect(try store.read().entries["2026-12-15"]?.text == "Fresh bread and quiet evening at home")
    }

    @Test func aRefusedEntryChangesNothing() throws {
        clock.now = at(13)
        let gate = try gate()
        gate.refresh()
        #expect(gate.save("asdfgh qwerty zxcvbn") == .notWords)
        #expect(gate.isLocked && gate.todayText == nil)
        #expect(try store.read().entries.isEmpty)
    }

    @Test func anEntryLikeOneOfTheLastFiveDaysIsRefused() throws {
        let gate = try gate()
        clock.now = at(9, day: 13)
        gate.refresh()
        #expect(gate.save("Morning coffee with a good friend") == nil)
        clock.now = at(9, day: 15)
        gate.tick()
        #expect(gate.save("morning coffee with a good friend!") == .similar(day: "2026-12-13"))
    }

    @Test func editingTodaysEntryIsComparedWithEarlierDaysOnly() throws {
        let gate = try gate()
        gate.refresh()
        #expect(gate.save("Fresh bread and quiet evening at home") == nil)
        #expect(gate.save("Fresh bread and quiet evening at home") == nil)
        #expect(gate.save("Warm walk in the sun with family") == nil)
        #expect(gate.todayText == "Warm walk in the sun with family")
    }

    @Test func thePINLetsTheDayThroughWithoutAnEntry() throws {
        clock.now = at(13)
        let gate = try gate()
        gate.refresh()
        gate.passToday()
        #expect(!gate.isPending && !gate.isLocked)
        #expect(gate.todayText == nil)
        #expect(platform.blocked.last == false)
        #expect(gate.streak == 0)
    }

    @Test func tickingActsAtNoonOnly() throws {
        clock.now = at(11, 59)
        let gate = try gate()
        gate.refresh()
        gate.tick()
        #expect(platform.blocked == [false])
        clock.now = at(12)
        gate.tick()
        #expect(platform.blocked == [false, true])
        gate.tick()
        #expect(platform.blocked == [false, true])
    }

    @Test func turningItOffUnblocksAndRemovesTheTimer() throws {
        clock.now = at(13)
        let gate = try gate()
        gate.refresh()
        gate.setEnabled(false)
        #expect(!gate.isLocked && platform.scheduled == false && platform.blocked.last == false)
        #expect(try !store.read().enabled)
    }

    @Test func anUnreadableFileIsNotOverwrittenAndTheEntryIsNotClaimedSaved() throws {
        let gate = try gate()
        gate.refresh()
        try Data("nonsense".utf8).write(to: store.url)
        #expect(gate.save("Fresh bread and quiet evening at home") == .couldNotSave)
        #expect(try String(contentsOf: store.url, encoding: .utf8) == "nonsense")
    }

    @Test func historyIsNewestFirst() throws {
        let gate = try gate()
        clock.now = at(9, day: 13)
        gate.refresh()
        _ = gate.save("Warm walk in the sun with family")
        clock.now = at(9, day: 15)
        gate.tick()
        _ = gate.save("Fresh bread and quiet evening at home")
        #expect(gate.history.map(\.day) == ["2026-12-15", "2026-12-13"])
    }
}

@MainActor struct GratitudeLookBackTests {
    private let platform = FakeDayGate()
    private let store = GratitudeStateStore(
        url: URL.temporaryDirectory.appending(path: "gratitude-\(UUID().uuidString)/gratitude.json"))
    private let clock = Clock(at(10, day: 20))

    private func gate(entries: [String: String]) throws -> GratitudeGate {
        var state = GratitudeState(enabled: true)
        for (day, text) in entries { state.write(text, day: day, at: at(9)) }
        try store.save(state)
        let gate = GratitudeGate(
            store: store, platform: platform, calendar: calendar, clock: { [clock] in clock.now },
            spelling: { _, _ in true }, language: "en")
        gate.refresh()
        return gate
    }

    @Test func nothingIsShownWithoutAnOldEnoughEntry() throws {
        let gate = try gate(entries: ["2026-12-19": "Fresh bread", "2026-12-14": "A quiet evening"])
        #expect(gate.lookBack == nil)
    }

    @Test func anEntryAWeekOrOlderIsShown() throws {
        let gate = try gate(entries: ["2026-12-13": "A quiet evening at home", "2026-12-19": "Fresh bread"])
        #expect(gate.lookBack?.day == "2026-12-13")
        #expect(gate.lookBack?.text == "A quiet evening at home")
    }

    @Test func itIsTheSameAllDayAndMayDifferFromDayToDay() throws {
        var entries: [String: String] = [:]
        for day in 1...12 { entries[String(format: "2026-12-%02d", day)] = "Entry \(day)" }
        let gate = try gate(entries: entries)
        let first = gate.lookBack
        gate.refresh()
        #expect(gate.lookBack == first)
        var seen = Set<String>()
        for day in 20...28 {
            clock.now = at(10, day: day)
            gate.refresh()
            if let found = gate.lookBack { seen.insert(found.day) }
        }
        #expect(seen.count > 2)
    }
}

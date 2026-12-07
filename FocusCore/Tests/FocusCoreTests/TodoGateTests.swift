import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0, day: Int = 7) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second))!
}

private func temporaryStore() -> TodoStateStore {
    TodoStateStore(url: URL.temporaryDirectory.appending(path: "todo-\(UUID().uuidString)/todo.json"))
}

struct TodoRulesTests {
    private let fresh = TodoState()

    @Test(arguments: [
        (at(0), false), (at(8, 59), false), (at(8, 59, 56), true), (at(9), true), (at(18), true),
        (at(23, 58, 50), true), (at(23, 58, 56), false), (at(23, 59), false),
    ])
    func blocksFromNineUntilTheDayEnds(now: Date, blocked: Bool) {
        #expect(TodoRules.shouldBlock(now: now, state: fresh, calendar: calendar) == blocked)
    }

    @Test func confirmingCountsForThatDayOnly() {
        let state = TodoState(confirmedDays: [TodoRules.day(at(7), calendar: calendar)])
        #expect(!TodoRules.shouldBlock(now: at(10), state: state, calendar: calendar))
        #expect(TodoRules.shouldBlock(now: at(10, day: 8), state: state, calendar: calendar))
    }

    @Test func switchedOffNeverBlocks() {
        #expect(!TodoRules.shouldBlock(now: at(10), state: TodoState(enabled: false), calendar: calendar))
    }

    @Test func theCheckIsOnUntilSwitchedOffAndSurvivesSaving() throws {
        let store = temporaryStore()
        #expect(try store.read() == TodoState(enabled: true))
        try store.save(TodoState(enabled: false, confirmedDays: ["2026-12-07"]))
        #expect(try store.read() == TodoState(enabled: false, confirmedDays: ["2026-12-07"]))
    }

    @Test func aDamagedFileIsAnErrorNotAFreshState() throws {
        let store = temporaryStore()
        try store.save(TodoState())
        try Data("nonsense".utf8).write(to: store.url)
        #expect(throws: (any Error).self) { try store.read() }
    }
}

struct PlannedDayTests {
    @Test func anOlderFileKeepsItsConfirmedDay() throws {
        let store = temporaryStore()
        try store.save(TodoState())
        try Data(#"{"enabled":true,"confirmedDay":"2026-12-07"}"#.utf8).write(to: store.url)
        #expect(try store.read() == TodoState(confirmedDays: ["2026-12-07"], plannedDays: ["2026-12-07"]))
    }

    @Test func daysAreOrdinaryOnesWhateverThePhoneUses() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = calendar.timeZone
        #expect(TodoRules.day(at(10), calendar: buddhist) == "2026-12-07")
    }
}

@MainActor private final class FakeDayGate: DayGating {
    var scheduled: Bool?
    var blocked: [Bool] = []
    func schedule(enabled: Bool) { scheduled = enabled }
    func setBlocked(_ blocked: Bool) { self.blocked.append(blocked) }
}

private final class Zone: @unchecked Sendable {
    var calendar: Calendar
    init(_ calendar: Calendar) { self.calendar = calendar }
}

private final class Clock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor struct TodoGateTests {
    private let platform = FakeDayGate()
    private let store = temporaryStore()
    private let clock = Clock(at(10))

    private func gate() -> TodoGate {
        TodoGate(store: store, platform: platform, calendar: calendar, clock: { [clock] in clock.now })
    }

    @Test func refreshingAfterNineSchedulesAndBlocks() {
        let gate = gate()
        gate.refresh()
        #expect(gate.isLocked && gate.isPending)
        #expect(platform.scheduled == true)
        #expect(platform.blocked == [true])
    }

    @Test func confirmingUnblocksAndIsRemembered() throws {
        let gate = gate()
        gate.refresh()
        gate.confirm()
        #expect(!gate.isLocked && !gate.isPending)
        #expect(platform.blocked.last == false)
        #expect(try store.read().confirmedDays == ["2026-12-07"])
    }

    @Test func switchingOffRemovesTheScheduleAndUnblocks() throws {
        let gate = gate()
        gate.refresh()
        gate.setEnabled(false)
        #expect(!gate.isEnabled && !gate.isPending)
        #expect(platform.scheduled == false)
        #expect(platform.blocked.last == false)
        #expect(try !store.read().enabled)
    }

    @Test func tickingActsOnlyWhenSomethingChanges() {
        clock.now = at(8)
        let gate = gate()
        gate.refresh()
        #expect(gate.isPending && !gate.isLocked)
        gate.tick()
        #expect(platform.blocked == [false])
        clock.now = at(9)
        gate.tick()
        #expect(gate.isLocked)
        #expect(platform.blocked == [false, true])
    }

    @Test func anUnreadableFileChangesNothing() throws {
        try store.save(TodoState())
        try Data("nonsense".utf8).write(to: store.url)
        let gate = gate()
        gate.refresh()
        #expect(platform.blocked.isEmpty && platform.scheduled == nil)
        #expect(!gate.isPending)
    }

    /// Travel must not block apps by the old clock.
    @Test func aNewTimeZoneIsFollowed() {
        let zone = Zone(calendar)
        let gate = TodoGate(store: store, platform: platform, calendar: zone.calendar, clock: { at(10) })
        gate.refresh()
        #expect(gate.isLocked)
        // 10:00 in India is 04:30 in London.
        zone.calendar.timeZone = TimeZone(identifier: "Europe/London")!
        gate.tick()
        #expect(!gate.isLocked)
        #expect(platform.blocked.last == false)
    }

    @Test func confirmingTomorrowLeavesTodayOpen() {
        let gate = gate()
        gate.refresh()
        gate.confirm(day: "2026-12-08")
        #expect(gate.isPending)
        clock.now = at(10, day: 8)
        gate.refresh()
        #expect(!gate.isPending)
        gate.unconfirm("2026-12-08")
        #expect(gate.isPending)
    }

    @Test func thePINUnblocksWithoutCountingAsAPlan() {
        let gate = gate()
        gate.refresh()
        gate.confirm(planned: false)
        #expect(!gate.isPending && gate.plannedDays.isEmpty)
    }

    @Test func forgettingReopensTodayAndKeepsEarlierDays() throws {
        try store.save(TodoState(confirmedDays: ["2026-12-06", "2026-12-07"], plannedDays: ["2026-12-06", "2026-12-07"]))
        let gate = gate()
        gate.refresh()
        gate.forget(from: "2026-12-07")
        #expect(gate.isPending && gate.plannedDays == ["2026-12-06"])
    }
}

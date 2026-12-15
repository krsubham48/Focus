import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0, month: Int = 12, day: Int = 15) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute, second: second))!
}

private func temporaryStore() -> GratitudeStateStore {
    GratitudeStateStore(url: URL.temporaryDirectory.appending(path: "gratitude-\(UUID().uuidString)/gratitude.json"))
}

struct GratitudeStateTests {
    @Test func aNewStateIsOffAndEmpty() {
        let state = GratitudeState()
        #expect(!state.enabled)
        #expect(state.entries.isEmpty)
    }

    @Test func anEntryIsKeptByItsDate() {
        var state = GratitudeState()
        state.write("Fresh bread", day: "2026-12-15", at: at(8))
        #expect(state.entries["2026-12-15"]?.text == "Fresh bread")
        state.write("Fresh bread and tea", day: "2026-12-15", at: at(9))
        #expect(state.entries.count == 1)
        #expect(state.entries["2026-12-15"]?.text == "Fresh bread and tea")
    }

    @Test func theLastFiveCalendarDaysAreWhatIsComparedWith() {
        var state = GratitudeState()
        for day in ["2026-12-08", "2026-12-09", "2026-12-12", "2026-12-14", "2026-12-15"] {
            state.write("text \(day)", day: day, at: at(8))
        }
        let days = state.recent(before: "2026-12-15", calendar: calendar).map(\.day).sorted()
        // The 10th to the 14th: the 9th is six days back, and the 15th itself is not "before".
        #expect(days == ["2026-12-12", "2026-12-14"])
    }

    @Test func theLookBackCrossesTheEndOfAMonthAndYear() {
        var state = GratitudeState()
        state.write("old", day: "2026-12-30", at: at(8, day: 30))
        state.write("older", day: "2026-12-28", at: at(8, day: 28))
        #expect(state.recent(before: "2027-01-02", calendar: calendar).map(\.day).sorted() == ["2026-12-28", "2026-12-30"])
    }

    @Test func daysWrittenInARowEndingTodayOrYesterday() {
        var state = GratitudeState()
        for day in ["2026-12-12", "2026-12-13", "2026-12-14"] { state.write("x \(day)", day: day, at: at(8)) }
        #expect(state.streak(today: "2026-12-15", calendar: calendar) == 3)
        state.write("today", day: "2026-12-15", at: at(8))
        #expect(state.streak(today: "2026-12-15", calendar: calendar) == 4)
        #expect(state.streak(today: "2026-12-17", calendar: calendar) == 0)
    }

    @Test func aDayPassedWithThePINIsNotAGratitudeDay() {
        var state = GratitudeState()
        state.pass(day: "2026-12-14")
        #expect(state.entries.isEmpty)
        #expect(state.streak(today: "2026-12-15", calendar: calendar) == 0)
    }

    @Test func aMissingFileGivesAFreshStateAndAnUnreadableOneThrows() throws {
        let store = temporaryStore()
        #expect(try store.read() == GratitudeState())
        try FileManager.default.createDirectory(at: store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("nonsense".utf8).write(to: store.url)
        #expect(throws: (any Error).self) { try store.read() }
    }

    @Test func savingAndReadingGivesTheSameState() throws {
        let store = temporaryStore()
        var state = GratitudeState(enabled: true)
        state.write("Quiet evening at home", day: "2026-12-15", at: at(20))
        state.pass(day: "2026-12-14")
        try store.save(state)
        #expect(try store.read() == state)
    }
}

struct GratitudeBlockRulesTests {
    private var on: GratitudeState { GratitudeState(enabled: true) }

    @Test(arguments: [
        (at(0), false), (at(11, 59), false), (at(11, 59, 56), true), (at(12), true), (at(18), true),
        (at(23, 58, 50), true), (at(23, 59), false),
    ])
    func blocksFromNoonUntilTheDayEnds(now: Date, blocked: Bool) {
        #expect(GratitudeRules.shouldBlock(now: now, state: on, calendar: calendar) == blocked)
    }

    @Test func writingBeforeNoonMeansNoBlock() {
        var state = on
        state.write("Fresh bread", day: "2026-12-15", at: at(8))
        #expect(!GratitudeRules.shouldBlock(now: at(13), state: state, calendar: calendar))
        #expect(!GratitudeRules.isPending(now: at(13), state: state, calendar: calendar))
    }

    @Test func yesterdaysEntryDoesNotCountToday() {
        var state = on
        state.write("Fresh bread", day: "2026-12-14", at: at(8, day: 14))
        #expect(GratitudeRules.shouldBlock(now: at(13), state: state, calendar: calendar))
    }

    @Test func offMeansNothingIsPendingOrBlocked() {
        let off = GratitudeState(enabled: false)
        #expect(!GratitudeRules.isPending(now: at(13), state: off, calendar: calendar))
        #expect(!GratitudeRules.shouldBlock(now: at(13), state: off, calendar: calendar))
    }

    @Test func aDayPassedWithThePINIsNotBlocked() {
        var state = on
        state.pass(day: "2026-12-15")
        #expect(!GratitudeRules.shouldBlock(now: at(13), state: state, calendar: calendar))
    }
}

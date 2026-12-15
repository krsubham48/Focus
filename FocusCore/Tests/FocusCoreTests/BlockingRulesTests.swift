import Foundation
import Testing
@testable import FocusCore

@Suite struct BlockingRulesTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Apple needs at least 15 minutes, and a start that is already in the past.
    @Test func aShortSessionStartsItsWindowEarlier() {
        let window = BlockingRules.window(now: now, end: now + 60)
        #expect(window.end == now + 60 && window.duration >= 15 * 60 && window.start <= now - 60)
    }

    @Test func aLongSessionStartsAMinuteAgo() {
        let window = BlockingRules.window(now: now, end: now + 7200)
        #expect(window.start == now - 60 && window.end == now + 7200)
    }

    @Test func clearsOnlyWhenTheStoredSessionIsOver() {
        #expect(BlockingRules.shouldClear(now: now, sessionEnd: nil))
        #expect(BlockingRules.shouldClear(now: now, sessionEnd: now - 60))
        #expect(BlockingRules.shouldClear(now: now, sessionEnd: now + 4))
        #expect(!BlockingRules.shouldClear(now: now, sessionEnd: now + 6))
        // A late callback from an earlier session must not lift a newer one.
        #expect(!BlockingRules.shouldClear(now: now, sessionEnd: now + 600))
    }

    @Test func aWindowEndingJustAfterMidnightStartsTheDayBefore() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let justAfterMidnight = try #require(
            calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 0, minute: 0)))
        let window = BlockingRules.window(now: justAfterMidnight, end: justAfterMidnight + 60)
        let start = BlockingRules.components(window.start, calendar: calendar)
        #expect(start.year == 2026 && start.month == 12 && start.day == 31)
        #expect(start.hour == 23 && start.minute == 46 && start.second == 0)
    }

    @Test func iOSBlocksNothingAboveFiftyAllowedApps() {
        #expect(BlockingRules.selectionProblem(appCount: 1) == nil)
        #expect(BlockingRules.selectionProblem(appCount: 50) == nil)
        #expect(BlockingRules.selectionProblem(appCount: 54) == "You chose 54 apps. iOS allows 50 at most.")
        #expect(BlockingRules.selectionProblem(appCount: 0) == "No apps chosen yet.")
    }

    @Test func theLimitCoversBothListsAndCountsAnAppOnce() {
        #expect(BlockingRules.allowedProblem(essential: Set(1...7), others: Set(5...50)) == nil)
        #expect(BlockingRules.allowedProblem(essential: Set(1...7), others: Set(8...54))
            == "You chose 54 apps. iOS allows 50 at most.")
        #expect(BlockingRules.allowedProblem(essential: Set<Int>(), others: []) == "No apps chosen yet.")
    }

    let store = BlockStateStore(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/block.json"))

    @Test func noStateFileMeansNoSession() throws {
        #expect(try store.read() == nil)
    }

    @Test func theEndTimeIsSavedAndCleared() throws {
        try store.save(sessionEnd: now)
        #expect(try store.read() == now)
        try store.save(sessionEnd: nil)
        #expect(try store.read() == nil)
    }

    /// Callers must not lift blocks on the strength of a file they could not read.
    @Test func anUnreadableStateThrows() throws {
        try store.save(sessionEnd: now)
        try Data("nonsense".utf8).write(to: store.url)
        #expect(throws: (any Error).self) { try store.read() }
    }
}

/// The morning block leaves only the essential apps usable. With none chosen it can do nothing,
/// and the user has to be told rather than left believing apps are blocked.
struct MorningBlockRulesTests {
    @Test func withoutEssentialAppsTheMorningCheckCannotBlock() {
        #expect(BlockingRules.morningProblem(essentialCount: 0) != nil)
    }

    @Test func withEssentialAppsThereIsNoProblem() {
        #expect(BlockingRules.morningProblem(essentialCount: 1) == nil)
        #expect(BlockingRules.morningProblem(essentialCount: 50) == nil)
    }

    @Test func tooManyEssentialAppsIsStillAProblem() {
        #expect(BlockingRules.morningProblem(essentialCount: 51) != nil)
    }
}

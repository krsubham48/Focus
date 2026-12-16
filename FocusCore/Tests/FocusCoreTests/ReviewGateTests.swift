import Foundation
import Testing

@testable import FocusCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int = 16) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct ReviewRulesTests {
    @Test func threeTimesOneInEachWindowAndAnHourApart() {
        for seed in 1...200 {
            var generator = SeededGenerator(state: UInt64(seed))
            let times = ReviewRules.choose(using: &generator)
            #expect(times.count == 3)
            for (time, window) in zip(times, ReviewRules.windows) { #expect(window.contains(time)) }
            #expect(times == times.sorted())
            #expect(times[1] - times[0] >= 60 && times[2] - times[1] >= 60)
        }
    }

    @Test func everyReviewFallsBetweenNoonAndElevenAtNight() {
        for seed in 1...500 {
            var generator = SeededGenerator(state: UInt64(seed))
            for time in ReviewRules.choose(using: &generator) { #expect(time >= 12 * 60 && time <= 23 * 60) }
        }
        #expect(ReviewRules.windows.first!.lowerBound == 12 * 60)
        #expect(ReviewRules.windows.last!.upperBound <= 23 * 60)
    }

    @Test func differentSeedsGiveDifferentTimes() {
        let all = (1...30).map { seed -> [Int] in
            var generator = SeededGenerator(state: UInt64(seed))
            return ReviewRules.choose(using: &generator)
        }
        #expect(Set(all.map { $0.map(String.init).joined(separator: ",") }).count > 20)
    }
}

@MainActor private final class FakeReviewPlatform: ReviewPlatform {
    var blocked: [Bool] = []
    var moments: [[Date]] = []
    func schedule(moments: [Date]) { self.moments.append(moments) }
    func setBlocked(_ blocked: Bool) { self.blocked.append(blocked) }
}

private final class ReviewClock: @unchecked Sendable {
    var now = at(9, 30)
}

@MainActor struct ReviewGateTests {
    private let clock = ReviewClock()
    private let platform = FakeReviewPlatform()
    private let store = ReviewStateStore(url: URL.temporaryDirectory.appending(path: "review-\(UUID().uuidString)/review.json"))
    /// 10:00, 15:00 and 20:00, every day.
    private let times = [10 * 60, 15 * 60, 20 * 60]

    private func gate(enabled: Bool = true) -> ReviewGate {
        let gate = ReviewGate(
            store: store, platform: platform, calendar: calendar, clock: { [clock] in clock.now },
            choose: { [times] in times })
        if enabled { gate.setEnabled(true) }
        return gate
    }

    private func go(_ gate: ReviewGate, _ hour: Int, _ minute: Int = 0, day: Int = 16) {
        clock.now = at(hour, minute, day: day)
        gate.tick()
    }

    @Test func nothingIsDueOrBlockedBeforeTheFirstMoment() {
        let gate = gate()
        gate.refresh()
        #expect(!gate.isDue && !gate.isLocked)
        #expect(platform.blocked.last == false)
    }

    @Test func atTheMomentAppsAreBlockedUntilReviewed() {
        let gate = gate()
        go(gate, 10)
        #expect(gate.isDue && gate.isLocked)
        #expect(platform.blocked.last == true)
    }

    @Test func openingThePageIsNotEnoughUntilTheUserIsBackInFocus() {
        let gate = gate()
        go(gate, 10, 5)
        #expect(!gate.canAcknowledge(pageAvailable: true))
        gate.openedPage()
        #expect(gate.hasOpenedPage && !gate.canAcknowledge(pageAvailable: true))
        gate.returnedFromPage()
        #expect(gate.canAcknowledge(pageAvailable: true))
        #expect(gate.acknowledge(pageAvailable: true))
        #expect(!gate.isDue && !gate.isLocked)
        #expect(platform.blocked.last == false)
    }

    @Test func returningWithoutHavingOpenedItChangesNothing() {
        let gate = gate()
        go(gate, 10, 5)
        gate.returnedFromPage()
        #expect(!gate.canAcknowledge(pageAvailable: true))
        #expect(!gate.acknowledge(pageAvailable: true))
        #expect(gate.isLocked)
    }

    @Test func withoutAPageItCanBeAcknowledgedAtOnce() {
        let gate = gate()
        go(gate, 10, 5)
        #expect(gate.canAcknowledge(pageAvailable: false))
        #expect(gate.acknowledge(pageAvailable: false))
        #expect(!gate.isLocked)
    }

    @Test func theNextReviewNeedsAFreshVisit() {
        let gate = gate()
        go(gate, 10, 5)
        gate.openedPage()
        gate.returnedFromPage()
        gate.acknowledge(pageAvailable: true)
        go(gate, 15, 1)
        #expect(gate.isLocked && !gate.hasOpenedPage)
        #expect(!gate.canAcknowledge(pageAvailable: true))
    }

    @Test func oneAcknowledgementClearsEveryReviewThatHasStarted() throws {
        let gate = gate()
        go(gate, 10, 5)
        go(gate, 16)
        gate.openedPage()
        gate.returnedFromPage()
        gate.acknowledge(pageAvailable: true)
        #expect(!gate.isLocked)
        let day = try #require(try store.read().days["2026-12-16"])
        #expect(day.prefix(2).allSatisfy { $0.acknowledged != nil })
        #expect(day[2].acknowledged == nil)
    }

    @Test func thePINLiftsTheBlockAndIsRemembered() {
        let gate = gate()
        go(gate, 10, 5)
        gate.passNow()
        #expect(!gate.isLocked)
        #expect(gate.recap(day: "2026-12-16") == ReviewRecap(done: 0, passed: 1, missed: 0))
    }

    @Test func aMissedReviewDoesNotBlockTheNextDayAndIsCountedMissed() {
        let gate = gate()
        go(gate, 16)
        go(gate, 9, 0, day: 17)
        #expect(!gate.isLocked)
        #expect(gate.recap(day: "2026-12-16") == ReviewRecap(done: 0, passed: 0, missed: 3))
        #expect(gate.recap(day: "2026-12-17") == ReviewRecap(done: 0, passed: 0, missed: 0))
    }

    @Test func todayCountsOnlyWhatHasStarted() {
        let gate = gate()
        go(gate, 10, 5)
        gate.openedPage()
        gate.returnedFromPage()
        gate.acknowledge(pageAvailable: true)
        go(gate, 16)
        #expect(gate.recap(day: "2026-12-16") == ReviewRecap(done: 1, passed: 0, missed: 1))
    }

    @Test func todayAndTheNextTwoDaysAreChosenAndKept() throws {
        let gate = gate()
        gate.refresh()
        let days = try store.read().days
        #expect(Set(days.keys) == ["2026-12-16", "2026-12-17", "2026-12-18"])
        #expect(days["2026-12-16"]?.map(\.minutes) == times)
        // A second gate keeps the same moments.
        let other = ReviewGate(
            store: store, platform: platform, calendar: calendar, clock: { [clock] in clock.now },
            choose: { [11 * 60, 14 * 60, 19 * 60] })
        other.refresh()
        #expect(try store.read().days["2026-12-16"]?.map(\.minutes) == times)
    }

    @Test func theTimersAreToldTheMomentsStillToCome() throws {
        let gate = gate()
        go(gate, 10, 5)
        let moments = try #require(platform.moments.last)
        #expect(moments.first == at(15))
        #expect(moments.count == 2 + 3 + 3)
        #expect(moments == moments.sorted())
    }

    @Test func switchedOffNothingIsChosenOrBlocked() throws {
        let gate = gate(enabled: false)
        go(gate, 10, 5)
        #expect(!gate.isEnabled && !gate.isLocked)
        #expect(platform.moments.last == [])
        #expect(try store.read().days.isEmpty)
    }

    @Test func switchingOffLiftsABlockInPlace() {
        let gate = gate()
        go(gate, 10, 5)
        #expect(gate.isLocked)
        gate.setEnabled(false)
        #expect(!gate.isLocked && platform.blocked.last == false)
    }

    @Test func anUnreadableFileIsLeftAlone() throws {
        let gate = gate()
        gate.refresh()
        try Data("nonsense".utf8).write(to: store.url)
        gate.setEnabled(false)
        go(gate, 10, 5)
        #expect(try String(contentsOf: store.url, encoding: .utf8) == "nonsense")
    }

    @Test func theCalendarSeesEveryDay() {
        let gate = gate()
        go(gate, 16)
        #expect(gate.days["2026-12-16"]?.count == 3)
    }
}

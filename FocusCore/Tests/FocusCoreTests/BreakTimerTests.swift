import Foundation
import Testing

@testable import FocusCore

private final class BreakClock: @unchecked Sendable {
    var now = Date(timeIntervalSince1970: 1_000_000)
}

@MainActor private final class BreakNotifier: Notifying {
    var scheduled: [Reminder] = []
    var cancelled: [String] = []
    func requestPermissionIfNeeded() async {}
    func schedule(_ reminders: [Reminder]) { scheduled += reminders }
    func cancel(ids: [String]) { cancelled += ids }
}

@MainActor struct BreakTimerTests {
    private let clock = BreakClock()
    private let notifier = BreakNotifier()

    private func timer() -> BreakTimer {
        BreakTimer(notifier: notifier, clock: { [clock] in clock.now })
    }

    @Test func aBreakLastsFiveMinutesAndSaysWhenItIsOver() {
        let timer = timer()
        timer.start()
        #expect(timer.endsAt == clock.now.addingTimeInterval(300))
        #expect(timer.isOn)
        #expect(notifier.scheduled.map(\.id) == [BreakTimer.reminderId])
        #expect(notifier.scheduled.first?.delay == 300)
    }

    @Test func itEndsByItselfWhenTheTimeIsUp() {
        let timer = timer()
        timer.start()
        clock.now = clock.now.addingTimeInterval(299)
        timer.tick()
        #expect(timer.isOn)
        clock.now = clock.now.addingTimeInterval(2)
        timer.tick()
        #expect(!timer.isOn && timer.endsAt == nil)
    }

    @Test func endingEarlyCancelsTheNotification() {
        let timer = timer()
        timer.start()
        timer.end()
        #expect(!timer.isOn)
        #expect(notifier.cancelled == [BreakTimer.reminderId])
    }

    @Test func startingAgainRestartsIt() {
        let timer = timer()
        timer.start()
        clock.now = clock.now.addingTimeInterval(100)
        timer.start()
        #expect(timer.endsAt == clock.now.addingTimeInterval(300))
    }
}

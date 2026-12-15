import FocusCore
import Foundation

/// Does nothing. Stands in for iOS services in UI tests.
final class SilentPlatform: Notifying, AppOpening, ActivityPresenting, Blocking {
    func requestPermissionIfNeeded() async {}
    func schedule(_ reminders: [Reminder]) {}
    func cancel(ids: [String]) {}
    func open(_ url: URL) async -> Bool { true }
    func show(_ session: ActiveSession) {}
    func end() {}
    func block(now: Date, until end: Date, task: String?) -> Bool { false }
    func unblock() {}
}

/// Stands in for Screen Time in UI tests.
@MainActor final class StandInReview: ReviewPlatform {
    func schedule(moments: [Date]) {}
    func setBlocked(_ blocked: Bool) {}
}

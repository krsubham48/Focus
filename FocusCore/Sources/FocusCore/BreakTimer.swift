import Foundation
import Observation

/// A short rest after a session. Nothing is blocked; a notification says when it is over.
@MainActor
@Observable
public final class BreakTimer {
    public static let reminderId = "focus.break"
    public static let minutes = 5

    public private(set) var endsAt: Date?

    @ObservationIgnored private let notifier: any Notifying
    @ObservationIgnored private let clock: @Sendable () -> Date

    public init(notifier: any Notifying, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.notifier = notifier
        self.clock = clock
    }

    public var isOn: Bool { endsAt != nil }

    public func start() {
        endsAt = clock().addingTimeInterval(TimeInterval(Self.minutes * 60))
        notifier.schedule([
            Reminder(
                id: Self.reminderId, delay: TimeInterval(Self.minutes * 60), title: "Break over",
                body: "Ready for the next focus session?")
        ])
    }

    /// Called often: ends the break when its time is up.
    public func tick() {
        if let endsAt, endsAt <= clock() { self.endsAt = nil }
    }

    public func end() {
        endsAt = nil
        notifier.cancel(ids: [Self.reminderId])
    }
}

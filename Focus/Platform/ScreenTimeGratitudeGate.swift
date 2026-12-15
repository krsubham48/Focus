import DeviceActivity
import FocusCore

/// Hands the noon gratitude check to Screen Time: a daily timer, and the block itself.
@MainActor
final class ScreenTimeGratitudeGate: DayGating {
    private let center = DeviceActivityCenter()
    private let activity = DeviceActivityName(AppGroup.gratitudeActivityName)

    func schedule(enabled: Bool) {
        guard enabled else { return center.stopMonitoring([activity]) }
        // Registering again would report an end in the middle of the day.
        guard !center.activities.contains(activity) else { return }
        do {
            try center.startMonitoring(
                activity,
                during: DeviceActivitySchedule(
                    intervalStart: GratitudeRules.start, intervalEnd: GratitudeRules.end, repeats: true))
            SharedTodo.record("app: the daily noon timer was registered")
        } catch {
            SharedTodo.record("app: the daily noon timer could NOT be registered: \(error)")
        }
    }

    /// Whether iOS has the daily timer.
    var hasTimer: Bool { center.activities.contains(activity) }

    func setBlocked(_ blocked: Bool) {
        SharedGratitude.setBlocked(blocked, from: "app")
    }
}

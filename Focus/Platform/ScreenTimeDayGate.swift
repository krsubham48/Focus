import DeviceActivity
import FocusCore

/// Hands the morning check to Screen Time: a daily timer, and the block itself.
@MainActor
final class ScreenTimeDayGate: DayGating {
    private let center = DeviceActivityCenter()
    private let activity = DeviceActivityName(AppGroup.todoActivityName)

    func schedule(enabled: Bool) {
        guard enabled else { return center.stopMonitoring([activity]) }
        // Registering again would report an end in the middle of the day.
        guard !center.activities.contains(activity) else { return }
        // Fails until Screen Time access is given; tried again at the next refresh.
        do {
            try center.startMonitoring(
                activity,
                during: DeviceActivitySchedule(intervalStart: TodoRules.start, intervalEnd: TodoRules.end, repeats: true))
            SharedTodo.record("app: the daily 9am timer was registered")
        } catch {
            SharedTodo.record("app: the daily 9am timer could NOT be registered: \(error)")
        }
    }

    /// Whether iOS has the daily timer.
    var hasTimer: Bool { center.activities.contains(activity) }

    func setBlocked(_ blocked: Bool) {
        SharedTodo.setBlocked(blocked, from: "app")
    }
}

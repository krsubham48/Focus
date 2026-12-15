import DeviceActivity
import FocusCore
import Foundation

/// Hands the to-do reviews to Screen Time: one timer for each moment, and the block itself.
@MainActor
final class ScreenTimeReviewGate: ReviewPlatform {
    private let center = DeviceActivityCenter()

    private func name(for moment: Date) -> DeviceActivityName {
        var calendar = Calendar.current
        calendar.locale = Locale(identifier: "en_US_POSIX")
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: moment)
        let text = String(
            format: "%04d%02d%02d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, parts.hour ?? 0,
            parts.minute ?? 0)
        return DeviceActivityName(AppGroup.reviewActivityPrefix + text)
    }

    func schedule(moments: [Date]) {
        let calendar = Calendar.current
        let wanted = Dictionary(moments.map { (name(for: $0).rawValue, $0) }, uniquingKeysWith: { first, _ in first })
        let registered = center.activities.filter { $0.rawValue.hasPrefix(AppGroup.reviewActivityPrefix) }
        let startOfToday = calendar.startOfDay(for: .now)
        // A timer whose moment has begun today is left to finish; older ones and ones no longer wanted go.
        let stale = registered.filter { name in
            guard wanted[name.rawValue] == nil else { return false }
            let stamp = String(name.rawValue.dropFirst(AppGroup.reviewActivityPrefix.count))
            let parsed = DateComponents(
                calendar: calendar, year: Int(stamp.prefix(4)), month: Int(stamp.dropFirst(4).prefix(2)),
                day: Int(stamp.dropFirst(6).prefix(2)), hour: Int(stamp.dropFirst(8).prefix(2)),
                minute: Int(stamp.dropFirst(10).prefix(2))).date
            guard let parsed else { return true }
            return parsed < startOfToday || parsed > .now
        }
        if !stale.isEmpty { center.stopMonitoring(stale) }
        for (rawValue, moment) in wanted where !registered.contains(where: { $0.rawValue == rawValue }) {
            let start = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: moment)
            var end = calendar.dateComponents([.year, .month, .day], from: moment)
            end.hour = 23
            end.minute = 59
            end.second = 59
            do {
                try center.startMonitoring(
                    DeviceActivityName(rawValue),
                    during: DeviceActivitySchedule(intervalStart: start, intervalEnd: end, repeats: false))
            } catch {
                SharedTodo.record("app: a review timer for \(rawValue) could NOT be registered: \(error)")
            }
        }
    }

    /// How many review timers iOS has.
    var timerCount: Int { center.activities.filter { $0.rawValue.hasPrefix(AppGroup.reviewActivityPrefix) }.count }

    func setBlocked(_ blocked: Bool) {
        SharedReview.setBlocked(blocked, from: "app")
    }
}

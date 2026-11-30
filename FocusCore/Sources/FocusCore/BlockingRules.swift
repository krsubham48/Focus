import Foundation

/// When blocks start and when they may be lifted.
public enum BlockingRules {
    /// Apple refuses to schedule anything shorter.
    private static let minimumWindow: TimeInterval = 15 * 60
    /// A start equal to "now" can be booked for tomorrow.
    private static let startMargin: TimeInterval = 60
    /// The system may report the end a moment early.
    private static let endTolerance: TimeInterval = 5

    /// The window to hand to the system so that it calls back at `end`.
    public static func window(now: Date, end: Date) -> DateInterval {
        DateInterval(start: min(now - startMargin, end - minimumWindow), end: end)
    }

    /// Full date and time, so a window that crosses midnight stays unambiguous.
    public static func components(_ date: Date, calendar: Calendar) -> DateComponents {
        calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
    }

    /// `sessionEnd` is nil when no session is running.
    public static func shouldClear(now: Date, sessionEnd: Date?) -> Bool {
        guard let sessionEnd else { return true }
        return now >= sessionEnd - endTolerance
    }
}

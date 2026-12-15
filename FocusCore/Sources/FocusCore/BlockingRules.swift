import Foundation

/// When blocks start and when they may be lifted.
public enum BlockingRules {
    /// With more allowed apps than this, iOS blocks nothing and reports no error.
    public static let allowedAppLimit = 50

    /// Why a list of allowed apps cannot be used, or nil when it can.
    public static func selectionProblem(appCount: Int) -> String? {
        if appCount == 0 { return "No apps chosen yet." }
        if appCount > allowedAppLimit {
            return "You chose \(appCount) apps. iOS allows \(allowedAppLimit) at most."
        }
        return nil
    }

    /// Why the 9am check cannot block, or nil when it can. It leaves only the essential apps usable,
    /// so with none chosen it would do nothing at all.
    public static func morningProblem(essentialCount: Int) -> String? {
        if essentialCount == 0 { return "No essential apps chosen. The 9am check cannot block until you choose them." }
        return selectionProblem(appCount: essentialCount)
    }

    /// The limit applies to everything allowed: the essential apps and the others together.
    public static func allowedProblem<App: Hashable>(essential: Set<App>, others: Set<App>) -> String? {
        selectionProblem(appCount: essential.union(others).count)
    }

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

public enum TodayPhase: Equatable, Sendable {
    case plan, work, wrapUp
}

public enum TodayRules {
    /// From this hour the day is wrapped up.
    private static let evening = 20

    /// `done` and `total` count today's to-dos, without the dropped ones.
    public static func phase(planNeeded: Bool, hour: Int, done: Int, total: Int) -> TodayPhase {
        if planNeeded { return .plan }
        return hour >= evening || (total > 0 && done == total) ? .wrapUp : .work
    }
}

import Testing

@testable import FocusCore

struct TodayRulesTests {
    @Test(arguments: [
        (true, 22, 0, 0, TodayPhase.plan), (false, 10, 3, 7, .work), (false, 20, 3, 7, .wrapUp),
        (false, 11, 7, 7, .wrapUp), (false, 11, 0, 0, .work),
    ])
    func theDayDecidesTheScreen(planNeeded: Bool, hour: Int, done: Int, total: Int, phase: TodayPhase) {
        #expect(TodayRules.phase(planNeeded: planNeeded, hour: hour, done: done, total: total) == phase)
    }
}

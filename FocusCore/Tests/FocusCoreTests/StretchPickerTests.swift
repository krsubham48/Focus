import Foundation
import Testing

@testable import FocusCore

struct StretchLibraryTests {
    @Test func everyStretchHasItsOwnIDAndText() {
        let all = StretchLibrary.all
        #expect(Set(all.map(\.id)).count == all.count)
        #expect(all.allSatisfy { !$0.text.isEmpty && (1...3).contains($0.level) })
    }

    @Test func eachLevelHasEnoughOfEveryKindToChooseFrom() {
        for level in 1...3 {
            for category in StretchCategory.allCases {
                let count = StretchLibrary.all.filter { $0.level == level && $0.category == category }.count
                #expect(count >= 2, "level \(level) \(category) has \(count)")
            }
        }
    }

    @Test func aStretchCanBeLookedUpByItsID() {
        let first = StretchLibrary.all[0]
        #expect(StretchLibrary.stretch(id: first.id) == first)
        #expect(StretchLibrary.stretch(id: "nope") == nil)
    }
}

struct StretchPickerTests {
    private func pick(
        day: String = "2026-12-16", level: Int = 1, used: [(day: String, id: String)] = [], yesterday: StretchCategory? = nil,
        shown: [String] = []
    ) -> Stretch {
        StretchPicker.pick(day: day, level: level, recent: used, yesterdayCategory: yesterday, alsoExcluding: shown)
    }

    @Test func theSameDayGivesTheSameStretch() {
        #expect(pick() == pick())
    }

    @Test func differentDaysUsuallyGiveDifferentStretches() {
        let picks = (1...20).map { pick(day: String(format: "2026-12-%02d", $0)) }
        #expect(Set(picks.map(\.id)).count >= 8)
    }

    @Test func theLevelLimitsTheChoice() {
        for day in 1...20 {
            #expect(pick(day: String(format: "2026-12-%02d", day), level: 1).level == 1)
        }
        let levels = Set((1...40).map { pick(day: String(format: "2027-01-%02d", $0 % 28 + 1), level: 3).level })
        #expect(levels.count > 1)
    }

    @Test func aRecentStretchIsNotChosenAgain() {
        let first = pick()
        let again = pick(used: [(day: "2026-12-10", id: first.id)])
        #expect(again.id != first.id)
    }

    @Test func whenEverythingWasUsedItStillChoosesSomething() {
        let used = StretchLibrary.all.map { (day: "2026-12-10", id: $0.id) }
        #expect(pick(level: 3, used: used).level <= 3)
    }

    @Test func aStretchUsedLongAgoCanComeBack() {
        let level1 = StretchLibrary.all.filter { $0.level == 1 }
        let used = level1.map { (day: "2026-10-01", id: $0.id) }
        #expect(StretchPicker.pick(day: "2026-12-16", level: 1, recent: used, yesterdayCategory: nil, alsoExcluding: []).level == 1)
    }

    @Test func theKindDiffersFromYesterdaysWhenThereIsAChoice() {
        for category in StretchCategory.allCases {
            for day in 1...15 {
                #expect(pick(day: String(format: "2026-12-%02d", day), yesterday: category).category != category)
            }
        }
    }

    @Test func swappingAvoidsWhatWasShownToday() {
        var shown: [String] = []
        for _ in 0..<3 {
            let next = pick(shown: shown)
            #expect(!shown.contains(next.id))
            shown.append(next.id)
        }
    }

    @Test func levelFollowsHowManyAreDone() {
        #expect(StretchPicker.level(completed: 0) == 1)
        #expect(StretchPicker.level(completed: 6) == 1)
        #expect(StretchPicker.level(completed: 7) == 2)
        #expect(StretchPicker.level(completed: 13) == 2)
        #expect(StretchPicker.level(completed: 14) == 3)
        #expect(StretchPicker.level(completed: 500) == 3)
    }
}

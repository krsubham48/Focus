import Foundation
import Testing

@testable import FocusCore

/// A small English word list standing in for the iPhone's spell-checker.
private let english: Set<String> = [
    "i", "am", "grateful", "for", "my", "sister's", "kind", "call", "today", "the", "a", "and", "of", "to", "morning",
    "coffee", "with", "friend", "walk", "in", "sun", "warm", "home", "family", "dinner", "we", "had", "good", "health",
    "this", "was", "so", "nice", "tea", "mom", "dad", "thankful", "help", "from", "neighbour", "rain", "after", "long",
    "day", "sleep", "well", "last", "night", "great", "me", "is", "on", "that", "it", "made", "happy", "fresh", "bread",
    "at", "garden", "birds", "singing", "quiet", "evening", "book", "finished", "finally", "teacher", "who", "believed",
]

private let spelling: WordCheck = { word, language in
    language == "en" ? english.contains(word.lowercased()) : nil
}

private func check(_ text: String, recent: [(day: String, text: String)] = []) -> GratitudeProblem? {
    GratitudeRules.problem(with: text, recent: recent, preferredLanguage: "en", spelling: spelling)
}

struct GratitudeEntryChecksTests {
    @Test func aRealSentenceIsAccepted() {
        #expect(check("I am grateful for my sister's kind call today") == nil)
    }

    @Test func nameAndPlacesDoNotCountAgainstTheWriter() {
        #expect(check("Grateful for Priyanka and Tenzing this morning") == nil)
    }

    @Test(arguments: ["thanks", "so happy now", "good day", ""])
    func tooLittleIsRefused(text: String) {
        #expect(check(text) == .tooShort)
    }

    @Test func aVeryLongTextIsRefused() {
        #expect(check(String(repeating: "good coffee ", count: 40)) == .tooLong)
    }

    @Test(arguments: [
        "asdf asdfgh qwerty jklm", "sooooo gooood fooood", "zxcvbnm lkjhgf poiuyt mnbvc", "good good good good good",
        "hhhhhh aaaa bbbb cccc",
    ])
    func keyboardMashingIsRefused(text: String) {
        #expect(check(text) == .notWords)
    }

    @Test func unknownWordsAreRefused() {
        #expect(check("blorp zindle fumpa quint wexel") == .notRealWords)
    }

    @Test func aLanguageTheSpellCheckerDoesNotKnowOnlyGetsTheStructuralChecks() {
        let unsupported: WordCheck = { _, _ in nil }
        #expect(
            GratitudeRules.problem(with: "blorp zindle fumpa quint wexel", recent: [], preferredLanguage: "en", spelling: unsupported)
                == nil)
        #expect(
            GratitudeRules.problem(with: "asdf asdfgh qwerty jklm", recent: [], preferredLanguage: "en", spelling: unsupported)
                == .notWords)
    }

    @Test func aLinkIsNotAnEntry() {
        #expect(check("https://example.com is good for my morning coffee today") == .notText)
        #expect(check("www.something.com good for my morning coffee today") == .notText)
    }

    @Test func theSameLineIsRefusedWhateverTheCaseAndPunctuation() {
        let recent = [(day: "2026-12-14", text: "Morning coffee with a good friend")]
        #expect(check("morning COFFEE, with a good friend!!", recent: recent) == .similar(day: "2026-12-14"))
    }

    @Test func aRewordedLineWithMostOfTheSameWordsIsRefused() {
        let recent = [(day: "2026-12-12", text: "A warm walk in the sun with my family")]
        #expect(check("Family walk in the warm sun", recent: recent) == .similar(day: "2026-12-12"))
    }

    @Test func aDifferentLineIsAccepted() {
        let recent = [(day: "2026-12-14", text: "Morning coffee with a good friend")]
        #expect(check("Fresh bread and quiet evening at home", recent: recent) == nil)
    }

    @Test func aSharedSubjectAloneIsNotRepeating() {
        let recent = [(day: "2026-12-14", text: "Grateful for my sister's kind call today")]
        #expect(check("Grateful for my sister's help from the neighbour", recent: recent) == nil)
    }

    @Test func theNearestRepeatIsNamed() {
        let recent = [
            (day: "2026-12-10", text: "Morning coffee with a good friend"),
            (day: "2026-12-13", text: "Morning coffee with a good friend"),
        ]
        #expect(check("Morning coffee with a good friend", recent: recent) == .similar(day: "2026-12-13"))
    }

    @Test func everyRefusalHasAKindMessage() {
        let calendar = Calendar(identifier: .gregorian)
        let all: [GratitudeProblem] = [
            .tooShort, .tooLong, .notWords, .notRealWords, .notText, .couldNotSave, .similar(day: "2026-12-14"),
        ]
        for problem in all { #expect(!problem.message(calendar: calendar).isEmpty) }
        #expect(GratitudeProblem.similar(day: "2026-12-14").message(calendar: calendar).contains("Monday"))
    }
}

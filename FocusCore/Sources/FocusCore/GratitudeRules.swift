import Foundation
import NaturalLanguage

/// Whether a word is real in a language: true, false, or nil when that language cannot be checked.
public typealias WordCheck = @Sendable (_ word: String, _ language: String) -> Bool?

/// Why an entry was not accepted. The first one found is the one shown.
public enum GratitudeProblem: Equatable, Sendable {
    case tooShort, tooLong, notWords, notRealWords, notText
    /// The entry was fine but could not be written to the phone.
    case couldNotSave
    /// Too like what was written on that date (`YYYY-MM-DD`).
    case similar(day: String)

    public func message(calendar: Calendar) -> String {
        switch self {
        case .tooShort: "Write a little more: a few words about what you're grateful for."
        case .tooLong: "That's a lot. One thing, in a sentence or two."
        case .notWords: "That doesn't look like words. Try a sentence."
        case .notRealWords: "Some of those words aren't ones I know. Try plain words, or check the spelling."
        case .notText: "Use your own words rather than a link."
        case .couldNotSave: "That couldn't be saved. Please try again."
        case .similar(let day): "You wrote something very similar on \(Self.weekday(day, calendar: calendar)). What's a different thing?"
        }
    }

    private static func weekday(_ day: String, calendar: Calendar) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        guard parts.count == 3, let date = gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        else { return day }
        let formatter = DateFormatter()
        formatter.calendar = gregorian
        formatter.timeZone = gregorian.timeZone
        formatter.locale = Locale(identifier: "en")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }
}

/// Judges a line of gratitude with rules on the phone. They can be wrong, so the way out is the PIN.
public enum GratitudeRules {
    private static let minimumWords = 3
    private static let minimumLetters = 12
    private static let maximumCharacters = 280
    /// Of the words that can be checked, at least this share must be real.
    private static let knownShare = 0.6
    /// Of the meaningful words of the shorter text, this share or more in an earlier entry is a repeat.
    private static let repeatShare = 0.7
    private static let enoughToCompare = 3
    private static let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private static let boilerplate: Set<String> = [
        "i", "am", "a", "an", "the", "and", "or", "of", "to", "in", "on", "at", "for", "with", "my", "me", "is", "it", "that",
        "this", "was", "we", "so", "had", "from", "after", "who", "grateful", "thankful", "thanks", "today",
    ]

    public static func problem(
        with text: String, recent: [(day: String, text: String)], preferredLanguage: String, spelling: WordCheck
    ) -> GratitudeProblem? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = Self.words(text)
        if text.count > maximumCharacters { return .tooLong }
        if words.count < minimumWords || text.filter(\.isLetter).count < minimumLetters { return .tooShort }
        let lowered = text.lowercased()
        if lowered.contains("://") || lowered.contains("www.") { return .notText }
        if looksLikeMashing(words) { return .notWords }
        if !mostWordsAreReal(text, words: words, preferredLanguage: preferredLanguage, spelling: spelling) {
            return .notRealWords
        }
        return repeated(text, in: recent)
    }

    // MARK: Words

    private static func words(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        for character in text {
            if character.isLetter || (character == "'" || character == "’") && !current.isEmpty {
                current.append(character == "’" ? "'" : character)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty { words.append(current) }
        return words.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'")) }.filter { !$0.isEmpty }
    }

    private static func looksLikeMashing(_ words: [String]) -> Bool {
        let lowered = words.map { $0.lowercased() }
        if lowered.count >= minimumWords, Set(lowered).count == 1 { return true }
        return lowered.contains { word in
            hasRun(of: 4, in: word) || hasConsonantRun(over: 5, in: word) || onKeyboardRow(word)
        }
    }

    private static func hasRun(of length: Int, in word: String) -> Bool {
        var count = 0
        var last: Character?
        for character in word {
            count = character == last ? count + 1 : 1
            last = character
            if count >= length { return true }
        }
        return false
    }

    private static func hasConsonantRun(over limit: Int, in word: String) -> Bool {
        var count = 0
        for character in word {
            count = character.isLetter && !"aeiouy".contains(character) ? count + 1 : 0
            if count > limit { return true }
        }
        return false
    }

    /// Five keys next to each other on a keyboard row, either way along it.
    private static func onKeyboardRow(_ word: String) -> Bool {
        rows.contains { row in
            let reversed = String(row.reversed())
            return [row, reversed].contains { line in
                let characters = Array(line)
                return (0...(characters.count - 5)).contains { start in word.contains(String(characters[start..<start + 5])) }
            }
        }
    }

    // MARK: Real words

    private static func mostWordsAreReal(
        _ text: String, words: [String], preferredLanguage: String, spelling: WordCheck
    ) -> Bool {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        // Gibberish has no confident language; then the language of the phone decides.
        let detected = recognizer.languageHypotheses(withMaximum: 1).first
        let language = detected.flatMap { $0.value >= 0.6 ? $0.key.rawValue : nil } ?? preferredLanguage
        var checked = 0
        var known = 0
        for (index, word) in words.enumerated() {
            // A name or a place starts with a capital letter, except as the first word of the entry.
            if index > 0, word.first?.isUppercase == true { continue }
            guard let isReal = spelling(word, language) else { return true }
            checked += 1
            if isReal { known += 1 }
        }
        return checked == 0 || Double(known) / Double(checked) >= knownShare
    }

    // MARK: Repeats

    /// The latest earlier entry that says the same thing, if any.
    private static func repeated(_ text: String, in recent: [(day: String, text: String)]) -> GratitudeProblem? {
        let mine = normalised(text)
        let meaningful = Set(words(text).map { $0.lowercased() }.filter { !boilerplate.contains($0) })
        let match = recent.sorted { $0.day > $1.day }.first { earlier in
            if normalised(earlier.text) == mine { return true }
            let theirs = Set(words(earlier.text).map { $0.lowercased() }.filter { !boilerplate.contains($0) })
            let shorter = min(meaningful.count, theirs.count)
            guard shorter >= enoughToCompare else { return false }
            return Double(meaningful.intersection(theirs).count) / Double(shorter) >= repeatShare
        }
        return match.map { .similar(day: $0.day) }
    }

    private static func normalised(_ text: String) -> String {
        words(text).map { $0.lowercased() }.joined(separator: " ")
    }
}

import FocusCore
import UIKit

/// The iPhone's own spell-checker, for telling real words from nonsense. Nothing leaves the phone.
enum DeviceSpelling {
    /// The code to check `language` ("en") with, such as "en_GB", or nil when the iPhone has none.
    private static func code(for language: String) -> String? {
        UITextChecker.availableLanguages.first {
            $0 == language || $0.hasPrefix(language + "_") || $0.hasPrefix(language + "-")
        }
    }

    static let check: WordCheck = { word, language in
        guard let code = code(for: language) else { return nil }
        let checker = UITextChecker()
        let range = checker.rangeOfMisspelledWord(
            in: word, range: NSRange(location: 0, length: (word as NSString).length), startingAt: 0, wrap: false,
            language: code)
        return range.location == NSNotFound
    }

    /// The language of the phone, as a short code.
    static var phoneLanguage: String {
        Locale.current.language.languageCode?.identifier ?? "en"
    }
}

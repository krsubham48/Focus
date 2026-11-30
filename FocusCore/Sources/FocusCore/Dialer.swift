import Foundation

/// Turns what was typed or picked into a link iOS can call.
public enum Dialer {
    public static func url(for number: String) -> URL? {
        var dialable = number.filter { ($0.isASCII && $0.isNumber) || $0 == "*" || $0 == "#" }
        guard dialable.contains(where: \.isNumber) else { return nil }
        if number.trimmingCharacters(in: .whitespaces).hasPrefix("+") { dialable = "+" + dialable }
        return URL(string: "tel:" + dialable.replacingOccurrences(of: "#", with: "%23"))
    }
}

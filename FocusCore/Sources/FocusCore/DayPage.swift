import Foundation

/// One to-do as written on a day's page.
public struct ToDoItem: Codable, Equatable, Identifiable, Sendable {
    /// Notion's block ID, which stays the same when the text is edited.
    public let id: String
    public let text: String
    public let done: Bool
    /// Struck through by hand: not needed any more.
    public let struck: Bool
    /// The heading or toggle it sits under.
    public let heading: String?

    public init(id: String, text: String, done: Bool, struck: Bool, heading: String?) {
        self.id = id
        self.text = text
        self.done = done
        self.struck = struck
        self.heading = heading
    }
}

/// The to-dos for one date.
public struct DayPage: Codable, Equatable, Sendable {
    public let day: String
    /// The entry in Notion, to open it.
    public let url: URL?
    public let items: [ToDoItem]

    public init(day: String, url: URL?, items: [ToDoItem]) {
        self.day = day
        self.url = url
        self.items = items
    }
}

public enum DayRead: Equatable, Sendable {
    case page(DayPage)
    case noEntry
    case failed(NotionResult)
}

/// A priority written at the start of a to-do: "P1 ", "p2: ", "[P3] ".
enum PriorityTag {
    static func split(_ text: String) -> (level: Int, rest: Substring)? {
        guard let match = text.prefixMatch(of: /\s*\[?[Pp]([123])\]?\s*[:\-–.)]?\s+/),
            let level = Int(match.1)
        else { return nil }
        let rest = text[match.range.upperBound...]
        return rest.isEmpty ? nil : (level, rest)
    }
}

/// What loading one older day from Notion came to.
public enum DayLoad: Equatable, Sendable {
    case loaded(DayPage)
    case noEntry
    case notConnected
    case failed(NotionResult)
}

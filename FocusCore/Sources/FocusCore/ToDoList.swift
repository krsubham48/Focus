import Foundation

public enum Priority: Int, Codable, Comparable, CaseIterable, Sendable {
    case p1 = 1
    case p2, p3

    public var label: String { "P\(rawValue)" }

    public static func < (left: Priority, right: Priority) -> Bool { left.rawValue < right.rawValue }
}

/// A to-do as the screens show it.
public struct ToDo: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let done: Bool
    /// Struck through and never ticked: not needed any more.
    public let dropped: Bool
    /// Open, and ends in a question mark.
    public let unclear: Bool
    public let priority: Priority?
    public let group: String

    public var isOpen: Bool { !done && !dropped }
}

/// A priority chosen in Focus. Level 0 means none.
public struct PriorityMark: Codable, Equatable, Sendable {
    public let level: Int
    /// What the Notion text said when this was chosen; a later change there wins.
    public let typed: Int?

    public init(level: Int, typed: Int?) {
        self.level = level
        self.typed = typed
    }
}

public enum ToDoFilter: String, CaseIterable, Sendable {
    case all, open, p1
}

public struct ToDoSection: Equatable, Identifiable, Sendable {
    public let title: String
    public let todos: [ToDo]

    public var id: String { title }
}

public enum ToDoList {
    public static let unclearTitle = "Needs clarity"

    public static func typed(_ text: String) -> (priority: Priority?, title: String) {
        guard let tag = PriorityTag.split(text) else { return (nil, text) }
        return (Priority(rawValue: tag.level), String(tag.rest).trimmingCharacters(in: .whitespaces))
    }

    public static func build(_ items: [ToDoItem], marks: [String: PriorityMark]) -> [ToDo] {
        items.map { item in
            let (written, title) = typed(item.text)
            var priority = written
            if let mark = marks[item.id], mark.typed == written?.rawValue {
                priority = Priority(rawValue: mark.level)
            }
            let dropped = item.struck && !item.done
            return ToDo(
                id: item.id, title: title, done: item.done, dropped: dropped,
                unclear: !item.done && !dropped && (title.hasSuffix("?") || title.hasSuffix("？")),
                priority: priority, group: item.heading ?? category(title))
        }
    }

    /// The open ones in the order to do them: clear before unclear, then priority, then as written.
    public static func queue(_ todos: [ToDo]) -> [ToDo] {
        todos.enumerated()
            .filter(\.element.isOpen)
            .sorted { rank($0.element, at: $0.offset) < rank($1.element, at: $1.offset) }
            .map(\.element)
    }

    /// The one to do now. `chosen` is an ID picked by hand, or "" for no to-do at all.
    public static func next(_ todos: [ToDo], chosen: String?) -> ToDo? {
        if chosen == "" { return nil }
        return todos.first { $0.id == chosen && $0.isOpen } ?? queue(todos).first
    }

    public static func groups(_ todos: [ToDo], filter: ToDoFilter) -> [ToDoSection] {
        let shown = todos.filter { filter == .all || ($0.isOpen && (filter == .open || $0.priority == .p1)) }
        let ordered = queue(shown) + shown.filter(\.done) + shown.filter(\.dropped)
        var titles = shown.contains(where: \.unclear) ? [unclearTitle] : []
        for todo in shown where !todo.unclear && !titles.contains(todo.group) {
            titles.append(todo.group)
        }
        return titles.map { title in
            ToDoSection(title: title, todos: ordered.filter { ($0.unclear ? unclearTitle : $0.group) == title })
        }
    }

    /// The group for a to-do written under no heading. The first word says most.
    public static func category(_ title: String) -> String {
        let words = title.lowercased().split { !$0.isLetter }.map(String.init)
        if let first = words.first, let match = verbs.first(where: { $0.words.contains(first) }) {
            return match.group
        }
        return nouns.first { entry in words.contains { entry.words.contains($0) } }?.group ?? "Other"
    }

    private static func rank(_ todo: ToDo, at index: Int) -> (Int, Int, Int) {
        (todo.unclear ? 1 : 0, todo.priority?.rawValue ?? 4, index)
    }

    private static let verbs: [(group: String, words: Set<String>)] = [
        ("Calls and messages",
         ["call", "ring", "phone", "reply", "respond", "email", "mail", "message", "text", "ping", "whatsapp"]),
        ("Money", ["pay", "transfer", "invest"]),
        ("Errands", ["buy", "order", "pick", "drop", "return", "clean", "repair"]),
        ("Learning", ["read", "study", "learn", "practice", "practise", "revise"]),
        ("Health", ["run", "walk", "exercise", "meditate", "workout", "stretch"]),
    ]

    private static let nouns: [(group: String, words: Set<String>)] = [
        ("Money", ["bank", "bill", "bills", "invoice", "tax", "taxes", "rent", "insurance", "budget", "refund"]),
        ("Health", ["gym", "workout", "doctor", "dentist", "medicine", "yoga", "health", "checkup"]),
        ("Learning", ["course", "lecture", "chapter", "exam", "class", "vocab"]),
        ("Work",
         ["project", "proposal", "report", "meeting", "review", "design", "deploy", "release", "code", "deck",
          "presentation", "client", "bug", "sprint", "doc", "docs"]),
        ("Errands", ["grocery", "groceries", "laundry", "ticket", "tickets", "parcel", "courier", "shopping"]),
        ("Calls and messages", ["call", "calls", "email", "emails", "message", "messages", "whatsapp"]),
    ]
}

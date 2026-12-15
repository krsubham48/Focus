import Foundation

/// What the app and its extensions share.
public enum AppGroup {
    public static let id = "group.io.github.krsubham48.focus"
    public static let storeName = "focus"
    public static let activityName = "focus.session"
    /// The morning to-do block, kept apart from the session's so neither clears the other.
    public static let todoStoreName = "focus.todo"
    public static let todoActivityName = "focus.todo"
    /// The noon gratitude block, kept apart from the others so none clears another.
    public static let gratitudeStoreName = "focus.gratitude"
    public static let gratitudeActivityName = "focus.gratitude"

    private static var container: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }

    public static var stateURL: URL? { container?.appending(path: "block.json") }
    public static var todoURL: URL? { container?.appending(path: "todo.json") }
    public static var gratitudeURL: URL? { container?.appending(path: "gratitude.json") }
    /// What the morning block did, and why, even while the app was closed.
    public static var todoLogURL: URL? { container?.appending(path: "todo-events.log") }
    public static var essentialsURL: URL? { container?.appending(path: "essentials.plist") }
    public static var selectionURL: URL? { container?.appending(path: "allowed.plist") }
}

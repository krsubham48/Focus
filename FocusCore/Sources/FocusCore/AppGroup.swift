import Foundation

/// What the app and its extensions share.
public enum AppGroup {
    public static let id = "group.io.github.krsubham48.focus"
    public static let storeName = "focus"
    public static let activityName = "focus.session"

    private static var container: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }

    public static var stateURL: URL? { container?.appending(path: "block.json") }
    public static var essentialsURL: URL? { container?.appending(path: "essentials.plist") }
    public static var selectionURL: URL? { container?.appending(path: "allowed.plist") }
}

import FamilyControls
import FocusCore
import Foundation
import ManagedSettings

/// The morning block, applied by the app or by an extension while the app is closed.
enum SharedTodo {
    private static var store: ManagedSettingsStore { ManagedSettingsStore(named: .init(AppGroup.todoStoreName)) }

    private static var state: TodoState? {
        AppGroup.todoURL.flatMap { try? TodoStateStore(url: $0).read() }
    }

    static var log: EventLog? { AppGroup.todoLogURL.map { EventLog(url: $0) } }

    /// Written for the status screen in Settings: it shows why a block did or did not happen.
    static func record(_ message: String) { log?.add(message) }

    /// The apps that stay usable, or nil when the saved choice cannot be read.
    static var essentialApps: Set<ApplicationToken>? { readEssentials().apps }

    /// The apps, or the reason they could not be read.
    static func readEssentials() -> (apps: Set<ApplicationToken>?, why: String) {
        guard let url = AppGroup.essentialsURL else { return (nil, "the shared folder is missing") }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { return (nil, "the file cannot be opened: \(error.localizedDescription)") }
        do {
            let selection = try PropertyListDecoder().decode(FamilyActivitySelection.self, from: data)
            return (selection.applicationTokens, "")
        } catch {
            return (nil, "the file (\(data.count) bytes) cannot be decoded: \(error)")
        }
    }

    /// True while iOS holds the morning block.
    static var isApplied: Bool { store.shield.applicationCategories != nil }

    static var isBlocking: Bool {
        state.map { TodoRules.shouldBlock(now: Date(), state: $0, calendar: .current) } ?? false
    }

    /// Does nothing when the shared state cannot be read, so a block in place stays.
    static func sync(from source: String) {
        guard state != nil else { return record("\(source): the saved state cannot be read, left as it is") }
        setBlocked(isBlocking, from: source)
    }

    /// Only the essential apps stay usable.
    static func setBlocked(_ blocked: Bool, from source: String) {
        guard blocked else {
            store.clearAllSettings()
            return record("\(source): not blocking now")
        }
        // With none chosen, calls and WhatsApp would be blocked too.
        let (read, why) = readEssentials()
        guard let apps = read else {
            return record("\(source): NOT blocked, the essential apps could not be read: \(why)")
        }
        if let problem = BlockingRules.morningProblem(essentialCount: apps.count) {
            return record("\(source): NOT blocked, \(problem)")
        }
        store.shield.applicationCategories = .all(except: apps)
        // iOS can refuse a list without saying so.
        record("\(source): blocking, \(apps.count) essential apps, iOS accepted it: \(isApplied)")
    }
}

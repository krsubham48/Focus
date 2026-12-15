import FocusCore
import Foundation
import ManagedSettings

/// The noon gratitude block, applied by the app or by an extension while the app is closed.
enum SharedGratitude {
    private static var store: ManagedSettingsStore { ManagedSettingsStore(named: .init(AppGroup.gratitudeStoreName)) }

    private static var state: GratitudeState? {
        AppGroup.gratitudeURL.flatMap { try? GratitudeStateStore(url: $0).read() }
    }

    /// True while iOS holds the gratitude block.
    static var isApplied: Bool { store.shield.applicationCategories != nil }

    static var isBlocking: Bool {
        state.map { GratitudeRules.shouldBlock(now: Date(), state: $0, calendar: .current) } ?? false
    }

    /// Does nothing when the saved state cannot be read, so a block in place stays.
    static func sync(from source: String) {
        guard state != nil else {
            return SharedTodo.record("gratitude \(source): the saved state cannot be read, left as it is")
        }
        setBlocked(isBlocking, from: source)
    }

    /// Only the essential apps stay usable.
    static func setBlocked(_ blocked: Bool, from source: String) {
        guard blocked else {
            store.clearAllSettings()
            return SharedTodo.record("gratitude \(source): not blocking now")
        }
        let (read, why) = SharedTodo.readEssentials()
        guard let apps = read else {
            return SharedTodo.record("gratitude \(source): NOT blocked, the essential apps could not be read: \(why)")
        }
        if let problem = BlockingRules.morningProblem(essentialCount: apps.count) {
            return SharedTodo.record("gratitude \(source): NOT blocked, \(problem)")
        }
        store.shield.applicationCategories = .all(except: apps)
        SharedTodo.record(
            "gratitude \(source): blocking, \(apps.count) essential apps, iOS accepted it: \(isApplied)")
    }
}

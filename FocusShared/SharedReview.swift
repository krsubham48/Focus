import FocusCore
import Foundation
import ManagedSettings

/// The to-do review block, applied by the app or by an extension while the app is closed.
enum SharedReview {
    private static var store: ManagedSettingsStore { ManagedSettingsStore(named: .init(AppGroup.reviewStoreName)) }

    private static var state: ReviewState? {
        AppGroup.reviewURL.flatMap { try? ReviewStateStore(url: $0).read() }
    }

    /// True while iOS holds the review block.
    static var isApplied: Bool { store.shield.applicationCategories != nil }

    static var isBlocking: Bool {
        state.map {
            let now = Date().addingTimeInterval(ReviewRules.tolerance)
            return $0.isBlocking(day: TodoRules.day(now, calendar: .current), now: now, calendar: .current)
        } ?? false
    }

    /// Does nothing when the saved state cannot be read, so a block in place stays.
    static func sync(from source: String) {
        guard state != nil else {
            return SharedTodo.record("review \(source): the saved state cannot be read, left as it is")
        }
        setBlocked(isBlocking, from: source)
    }

    /// Only the essential apps stay usable.
    static func setBlocked(_ blocked: Bool, from source: String) {
        guard blocked else {
            // Nothing logged when there was nothing to lift, so the log is not filled with idle lines.
            if isApplied { SharedTodo.record("review \(source): not blocking now") }
            return store.clearAllSettings()
        }
        let (read, why) = SharedTodo.readEssentials()
        guard let apps = read else {
            return SharedTodo.record("review \(source): NOT blocked, the essential apps could not be read: \(why)")
        }
        if let problem = BlockingRules.morningProblem(essentialCount: apps.count) {
            return SharedTodo.record("review \(source): NOT blocked, \(problem)")
        }
        store.shield.applicationCategories = .all(except: apps)
        SharedTodo.record("review \(source): blocking, \(apps.count) essential apps, iOS accepted it: \(isApplied)")
    }
}

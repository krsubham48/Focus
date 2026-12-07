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

    static var isBlocking: Bool {
        state.map { TodoRules.shouldBlock(now: Date(), state: $0, calendar: .current) } ?? false
    }

    /// Does nothing when the shared state cannot be read, so a block in place stays.
    static func sync() {
        if state != nil { setBlocked(isBlocking) }
    }

    /// Only the essential apps stay usable.
    static func setBlocked(_ blocked: Bool) {
        guard blocked else { return store.clearAllSettings() }
        let essentials = AppGroup.essentialsURL
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: $0) }
        // With none chosen, calls and WhatsApp would be blocked too.
        guard let apps = essentials?.applicationTokens,
            BlockingRules.selectionProblem(appCount: apps.count) == nil
        else { return }
        store.shield.applicationCategories = .all(except: apps)
    }
}

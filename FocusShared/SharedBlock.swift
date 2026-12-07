import FocusCore
import Foundation
import ManagedSettings

/// The block as the extensions see it.
enum SharedBlock {
    static var sessionEnd: Date? {
        guard let url = AppGroup.stateURL else { return nil }
        return try? BlockStateStore(url: url).read()
    }

    static var task: String? {
        AppGroup.stateURL.flatMap { BlockStateStore(url: $0).task() }
    }

    /// Clears the block only when the shared file says the session is over.
    static func liftIfOver() {
        guard let url = AppGroup.stateURL, BlockStateStore(url: url).isOver(now: Date()) else { return }
        ManagedSettingsStore(named: .init(AppGroup.storeName)).clearAllSettings()
    }
}

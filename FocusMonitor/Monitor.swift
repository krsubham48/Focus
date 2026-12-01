import DeviceActivity
import FocusCore
import Foundation
import ManagedSettings

/// Lifts the block when the session's window ends, even with Focus closed.
final class Monitor: DeviceActivityMonitor {
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        SharedBlock.liftIfOver()
    }
}

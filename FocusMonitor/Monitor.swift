import DeviceActivity
import FocusCore
import Foundation
import ManagedSettings

/// Runs the timed parts of blocking, even with Focus closed.
final class Monitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        SharedTodo.sync()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        SharedBlock.liftIfOver()
        SharedTodo.sync()
    }
}

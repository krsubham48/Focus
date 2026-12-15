import DeviceActivity
import FocusCore
import Foundation
import ManagedSettings

/// Runs the timed parts of blocking, even with Focus closed.
final class Monitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        SharedTodo.record("timer: \(activity.rawValue) started")
        SharedTodo.sync(from: "timer start")
        SharedGratitude.sync(from: "timer start")
        SharedReview.sync(from: "timer start")
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        SharedBlock.liftIfOver()
        SharedTodo.record("timer: \(activity.rawValue) ended")
        SharedTodo.sync(from: "timer end")
        SharedGratitude.sync(from: "timer end")
        SharedReview.sync(from: "timer end")
    }
}

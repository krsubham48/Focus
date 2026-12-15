import BackgroundTasks
import Foundation

/// Lets iOS wake Focus now and then to read Notion, so reminders and the block follow the list.
/// iOS decides when, or whether at all; nothing depends on it.
@MainActor
enum BackgroundRead {
    nonisolated static let id = "io.github.krsubham48.focus.refresh"
    private static let soonest: TimeInterval = 30 * 60

    static func schedule() {
        guard AppEnvironment.notion.isConnected else { return }
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = Date(timeIntervalSinceNow: soonest)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        // Asked for first, so the chain goes on even if this read is cut short.
        schedule()
        AppEnvironment.gratitude.refresh()
        AppEnvironment.review.refresh()
        await AppEnvironment.planner.sync()
    }
}

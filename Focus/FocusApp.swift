import SwiftUI

@main
struct FocusApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let model = AppEnvironment.model

    init() {
        #if DEBUG
        // Each test run starts on the default look, whatever an earlier run left behind.
        if ProcessInfo.processInfo.environment["FOCUS_UITEST"] == "1" { Theme.defaults.removeObject(forKey: Theme.key) }
        #endif
    }

    var body: some Scene {
        WindowGroup { RootView(model: model) }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    model.becameActive()
                    AppEnvironment.todo.refresh()
                    AppEnvironment.gratitude.refresh()
                    AppEnvironment.stretch.refresh()
                    AppEnvironment.habit.refresh()
                    AppEnvironment.review.refresh()
                    // Forced: the list may have changed in Notion while Focus was away.
                    Task {
                        await AppEnvironment.board.refresh(force: true)
                        AppEnvironment.planner.reschedule()
                    }
                case .background:
                    model.enteredBackground(hasActiveCall: AppEnvironment.watcher.hasActiveCall)
                    AppEnvironment.planner.reschedule()
                    BackgroundRead.schedule()
                    if model.session != nil {
                        AppEnvironment.watcher.watchForLock { model.deviceLocked() }
                    }
                default:
                    break
                }
            }
            .backgroundTask(.appRefresh(BackgroundRead.id)) { await BackgroundRead.run() }
    }
}

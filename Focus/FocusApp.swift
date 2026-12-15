import SwiftUI

@main
struct FocusApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let model = AppEnvironment.model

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

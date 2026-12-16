import FocusCore
import SwiftUI

/// Chooses the screen from the app's state, and keeps the clock moving.
struct RootView: View {
    let model: FocusModel
    @AppStorage(Theme.key, store: Theme.defaults) private var lavender = false

    var body: some View {
        content
            .appBackground()
            .tint(Color.appTint)
            // Colours are looked up again when the look changes.
            .id(lavender)
            .task { await AppEnvironment.board.refresh() }
            .task {
                while !Task.isCancelled {
                    model.tick()
                    AppEnvironment.todo.tick()
                    AppEnvironment.gratitude.tick()
                    AppEnvironment.stretch.tick()
                    AppEnvironment.habit.tick()
                    AppEnvironment.week.refresh()
                    AppEnvironment.review.tick()
                    AppEnvironment.breaks.tick()
                    AppEnvironment.board.tick()
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
    }

    @ViewBuilder private var content: some View {
        if !model.isLoaded {
            // The saved file cannot be read yet. The clock loop tries again.
            Color.clear
        } else if !model.data.onboarded {
            OnboardingView(model: model)
        } else if let record = model.completedSession {
            DoneView(model: model, record: record)
        } else if model.session != nil {
            CountdownView(model: model)
        } else {
            MainTabView(model: model)
        }
    }
}

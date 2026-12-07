import FocusCore
import SwiftUI

struct MainTabView: View {
    let model: FocusModel
    @State private var tab = AppEnvironment.initialTab

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "timer", value: AppTab.today) {
                TodayView(model: model)
            }
            Tab("To-dos", systemImage: "checklist", value: AppTab.todos) {
                ToDosView(model: model)
            }
            Tab("Progress", systemImage: "chart.bar.fill", value: AppTab.progress) {
                StatsView(model: model)
            }
        }
    }
}

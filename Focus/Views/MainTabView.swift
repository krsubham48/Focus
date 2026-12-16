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
            Tab("Journey", systemImage: "chart.line.uptrend.xyaxis", value: AppTab.journey) {
                JourneyView(model: model)
            }
            Tab("Settings", systemImage: "gearshape.fill", value: AppTab.settings) {
                SettingsView(model: model)
            }
        }
        .onChange(of: tab) { _, tab in AppEnvironment.currentTab = tab }
    }
}

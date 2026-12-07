import FocusCore
import SwiftUI

struct TodayView: View {
    let model: FocusModel
    @State private var minutes: Int
    @State private var choosingCustom = false
    @State private var remindersDenied = false
    @State private var settingUpBlocking = false
    @State private var showingSettings = AppEnvironment.opensSettings
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    init(model: FocusModel) {
        self.model = model
        _minutes = State(initialValue: model.data.lastMinutes)
    }

    private var isCustom: Bool { !SessionRules.presets.contains(minutes) }

    private var startTitle: String {
        "Start " + (minutes < 60 ? FocusText.minutes(minutes) : FocusText.shortDuration(minutes))
    }

    private var todayText: String {
        let today = Stats.day(.now, history: model.data.history, calendar: .current)
        guard today.completed > 0 else { return "Today: no sessions yet" }
        return "Today: \(FocusText.sessions(today.completed)) · \(FocusText.shortDuration(today.focusMinutes))"
    }

    /// Fewer, wider columns at the largest text sizes, so labels are not cut off.
    private var columns: [GridItem] {
        typeSize.isAccessibilitySize
            ? Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)
            : [GridItem(.adaptive(minimum: 76), spacing: 12)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if remindersDenied {
                        HStack {
                            Text("Reminders are off.")
                            Spacer()
                            Button("Turn on") {
                                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                    openURL(url)
                                }
                            }
                            .frame(minHeight: 44)
                        }
                        .padding(.horizontal)
                        .background(Color.card, in: RoundedRectangle(cornerRadius: 14))
                    }
                    if !AppEnvironment.blockingSetup.isReady {
                        HStack {
                            Text("Blocking is off.")
                            Spacer()
                            Button("Turn on") { settingUpBlocking = true }
                                .frame(minHeight: 44)
                                .accessibilityIdentifier("blocking-turn-on")
                        }
                        .padding(.horizontal)
                        .background(Color.card, in: RoundedRectangle(cornerRadius: 14))
                    }
                    if AppEnvironment.blockingSetup.isReady && AppEnvironment.todo.isPending {
                        TodoCard(model: model, gate: AppEnvironment.todo)
                    }
                    Text("How long?").font(.title3.weight(.medium))
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(SessionRules.presets, id: \.self) { preset in
                            LengthButton(title: SessionRules.presetLabel(preset), selected: minutes == preset) {
                                minutes = preset
                            }
                            .accessibilityIdentifier("preset-\(preset)")
                        }
                        LengthButton(
                            title: isCustom ? FocusText.shortDuration(minutes) : "Custom", selected: isCustom
                        ) {
                            choosingCustom = true
                        }
                        .accessibilityIdentifier("preset-custom")
                    }
                    Button {
                        Task {
                            await model.requestReminderPermission()
                            try? model.start(minutes: minutes)
                        }
                    } label: {
                        Text(startTitle)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.pill)
                    .accessibilityIdentifier("start")
                    .padding(.top, 12)
                    Text(todayText)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
                .padding()
            }
            .lavenderBackground()
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "slider.horizontal.3") { showingSettings = true }
                        .accessibilityIdentifier("settings")
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView(model: model)
            }
            .task(id: scenePhase) {
                AppEnvironment.blockingSetup.refresh()
                AppEnvironment.todo.refresh()
                remindersDenied = await NotificationStatus.current() == .denied
            }
            .sheet(isPresented: $settingUpBlocking) {
                BlockingSetupView(setup: AppEnvironment.blockingSetup) {
                    settingUpBlocking = false
                    AppEnvironment.todo.refresh()
                }
            }
            .sheet(isPresented: $choosingCustom) {
                CustomDurationSheet(minutes: $minutes)
                    .presentationDetents([.medium])
            }
        }
    }
}

private struct LengthButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    selected ? Color.fill : Color.card,
                    in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

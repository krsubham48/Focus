import FocusCore
import LocalAuthentication
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @AppStorage(Theme.key, store: Theme.defaults) private var lavender = false
    let model: FocusModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var pinChange: PINChange?
    @State private var notificationsOn = false
    @State private var choosingApps = false
    @State private var askingPIN = false
    @State private var askingGratitudePIN = false
    @State private var askingReviewPIN = false
    @State private var connecting = false
    @State private var disconnecting = false

    private struct PINChange: Identifiable {
        let requireCurrent: Bool
        var id: Bool { requireCurrent }
    }

    private var hasPasscode: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Lavenderise", isOn: $lavender)
                        .accessibilityIdentifier("lavender-toggle")
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("Off, each part of Focus has its own colour. On, everything is lavender.")
                        .foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
                Section("PIN") {
                    Button("Change PIN") { pinChange = PINChange(requireCurrent: true) }
                        .accessibilityIdentifier("change-pin")
                    if hasPasscode {
                        Button("Forgot PIN") { confirmOwner() }
                    }
                }
                .listRowBackground(Color.card)
                Section("Blocking") {
                    Text(AppEnvironment.blockingSetup.isReady ? "Blocking: On" : "Blocking: Off")
                    Button("Allowed apps") { choosingApps = true }
                        .accessibilityIdentifier("allowed-apps")
                }
                .listRowBackground(Color.card)
                Section {
                    Toggle(
                        "To-do check at 9am",
                        isOn: Binding(
                            get: { AppEnvironment.todo.isEnabled },
                            set: { on in
                                // Turning it off is a way out, so it takes the PIN.
                                if on {
                                    AppEnvironment.todo.setEnabled(true)
                                } else {
                                    askingPIN = true
                                }
                            })
                    )
                    .accessibilityIdentifier("todo-toggle")
                } header: {
                    Text("Morning")
                } footer: {
                    Text("Only essential apps work from 9am until you confirm your to-dos. Needs blocking on.")
                        .foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
                Section {
                    if AppEnvironment.notion.isConnected {
                        Text("Notion: Connected")
                        Button("Disconnect") { disconnecting = true }
                            .accessibilityIdentifier("notion-disconnect")
                    } else {
                        Button("Connect Notion") { connecting = true }
                            .accessibilityIdentifier("notion-connect")
                    }
                } footer: {
                    Text("Optional. Shows today's to-dos, and unblocks once there is one.")
                        .foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
                Section("Reminders") {
                    Toggle("Daily reminders", isOn: remindersOn)
                        .accessibilityIdentifier("reminders-toggle")
                    if AppEnvironment.board.reminders.on && AppEnvironment.notion.isConnected {
                        reminderTime("Start the top to-do", 0)
                        reminderTime("Check important ones", 1)
                        reminderTime("Plan tomorrow", 2)
                    }
                    Text("Notifications: \(notificationsOn ? "On" : "Off")")
                    Button("Open iOS Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                    Text("If you use Do Not Disturb or another Focus mode, allow this app's notifications in it.")
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                    if !hasPasscode {
                        Text("Set an iPhone passcode so Focus can tell locking from leaving.")
                            .font(.footnote)
                            .foregroundStyle(Color.muted)
                    }
                }
                .listRowBackground(Color.card)
                Section {
                    Toggle(
                        "Gratitude check at 12pm",
                        isOn: Binding(
                            get: { AppEnvironment.gratitude.isEnabled },
                            set: { on in
                                // Turning it off is a way out, so it takes the PIN.
                                if on {
                                    AppEnvironment.gratitude.setEnabled(true)
                                } else {
                                    askingGratitudePIN = true
                                }
                            })
                    )
                    .accessibilityIdentifier("gratitude-toggle")
                } header: {
                    Text("Gratitude")
                } footer: {
                    Text("Write one thing you're grateful for each day. From 12pm, only essential apps work until you do. Needs blocking on.")
                        .foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
                Section {
                    Toggle(
                        "Random to-do reviews",
                        isOn: Binding(
                            get: { AppEnvironment.review.isEnabled },
                            set: { on in
                                // Turning it off is a way out, so it takes the PIN.
                                if on {
                                    AppEnvironment.review.setEnabled(true)
                                    AppEnvironment.planner.reschedule()
                                } else {
                                    askingReviewPIN = true
                                }
                            })
                    )
                    .accessibilityIdentifier("review-toggle")
                } header: {
                    Text("Reviews")
                } footer: {
                    Text("Three times a day, at random between 9am and 11pm, you must open today's Notion page and confirm. Until then only essential apps work. Needs blocking on.")
                        .foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
                Section {
                    Toggle(
                        "Daily stretch",
                        isOn: Binding(
                            get: { AppEnvironment.stretch.isEnabled },
                            set: {
                                AppEnvironment.stretch.setEnabled($0)
                                AppEnvironment.planner.reschedule()
                            })
                    )
                    .accessibilityIdentifier("stretch-toggle")
                } header: {
                    Text("Stretch")
                } footer: {
                    Text("One small, slightly uncomfortable thing each day. A nudge only: it never blocks apps.")
                        .foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
                Section {
                    NavigationLink("Morning check status") { MorningStatusView() }
                        .accessibilityIdentifier("morning-status")
                } footer: {
                    Text("Shows why apps were or were not blocked. Useful if something looks wrong.")
                        .foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
                Section {
                    Text("Your data stays on this phone. The only network use is the optional Notion connection.")
                    Text("Version \(version)").foregroundStyle(Color.muted)
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .appBackground()
            .navigationTitle("Settings")
            .sheet(isPresented: $choosingApps) {
                BlockingSetupView(setup: AppEnvironment.blockingSetup) {
                    choosingApps = false
                    AppEnvironment.todo.refresh()
                }
            }
            .sheet(isPresented: $askingPIN) {
                PINSheet { AppEnvironment.todo.setEnabled(false) }
            }
            .sheet(isPresented: $askingGratitudePIN) {
                PINSheet { AppEnvironment.gratitude.setEnabled(false) }
            }
            .sheet(isPresented: $askingReviewPIN) {
                PINSheet {
                    AppEnvironment.review.setEnabled(false)
                    AppEnvironment.planner.reschedule()
                }
            }
            .sheet(isPresented: $disconnecting) {
                PINSheet {
                    AppEnvironment.notion.disconnect()
                    AppEnvironment.board.clear()
                }
            }
            .sheet(isPresented: $connecting) {
                NotionSetupView(gate: AppEnvironment.notion)
            }
            .sheet(item: $pinChange) { change in
                ChangePINView(model: model, requireCurrent: change.requireCurrent)
            }
            .task(id: scenePhase) {
                AppEnvironment.blockingSetup.refresh()
                AppEnvironment.todo.refresh()
                AppEnvironment.gratitude.refresh()
                AppEnvironment.stretch.refresh()
                AppEnvironment.review.refresh()
                AppEnvironment.notion.refresh()
                notificationsOn = await NotificationStatus.current() == .authorized
            }
        }
    }

    private var remindersOn: Binding<Bool> {
        Binding(
            get: { AppEnvironment.board.reminders.on },
            set: { on in
                AppEnvironment.board.reminders.on = on
                AppEnvironment.planner.reschedule()
            })
    }

    private func reminderTime(_ title: String, _ index: Int) -> some View {
        DatePicker(
            title,
            selection: Binding(
                get: {
                    let minutes = AppEnvironment.board.reminders.times[index]
                    return Calendar.current.date(
                        bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
                },
                set: { date in
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                    AppEnvironment.board.reminders.times[index] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                    AppEnvironment.planner.reschedule()
                }),
            displayedComponents: .hourAndMinute)
    }

    /// Face ID or the phone passcode stands in for the forgotten PIN.
    private func confirmOwner() {
        LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Reset your Focus PIN") { success, _ in
            guard success else { return }
            Task { @MainActor in pinChange = PINChange(requireCurrent: false) }
        }
    }
}

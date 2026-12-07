import FocusCore
import LocalAuthentication
import SwiftUI
import UserNotifications

struct SettingsView: View {
    let model: FocusModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var pinChange: PINChange?
    @State private var notificationsOn = false
    @State private var choosingApps = false
    @State private var askingPIN = false
    @State private var pinMessage: String?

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
                                    pinMessage = nil
                                    askingPIN = true
                                }
                            })
                    )
                    .accessibilityIdentifier("todo-toggle")
                } header: {
                    Text("Morning")
                } footer: {
                    Text("Only essential apps work from 9am until you confirm your to-dos. Needs blocking on.")
                }
                .listRowBackground(Color.card)
                Section("Reminders") {
                    Text("Notifications: \(notificationsOn ? "On" : "Off")")
                    Button("Open iOS Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                    Text("If you use Do Not Disturb or another Focus mode, allow this app's notifications in it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if !hasPasscode {
                        Text("Set an iPhone passcode so Focus can tell locking from leaving.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(Color.card)
                Section {
                    Text("Everything stays on this phone. No network.")
                    Text("Version \(version)").foregroundStyle(.secondary)
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .lavenderBackground()
            .navigationTitle("Settings")
            .sheet(isPresented: $choosingApps) {
                BlockingSetupView(setup: AppEnvironment.blockingSetup) {
                    choosingApps = false
                    AppEnvironment.todo.refresh()
                }
            }
            .sheet(isPresented: $askingPIN) {
                PINEntryView(title: "Enter your PIN", message: pinMessage) { pin in
                    if model.vault.matches(pin) {
                        AppEnvironment.todo.setEnabled(false)
                        askingPIN = false
                    } else {
                        pinMessage = "That PIN isn't right."
                    }
                }
            }
            .sheet(item: $pinChange) { change in
                ChangePINView(model: model, requireCurrent: change.requireCurrent)
            }
            .task(id: scenePhase) {
                AppEnvironment.blockingSetup.refresh()
                AppEnvironment.todo.refresh()
                notificationsOn = await NotificationStatus.current() == .authorized
            }
        }
    }

    /// Face ID or the phone passcode stands in for the forgotten PIN.
    private func confirmOwner() {
        LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Reset your Focus PIN") { success, _ in
            guard success else { return }
            Task { @MainActor in pinChange = PINChange(requireCurrent: false) }
        }
    }
}

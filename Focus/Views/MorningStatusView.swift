import DeviceActivity
import FamilyControls
import FocusCore
import SwiftUI

/// Why the morning block did or did not happen. For checking on a real phone.
struct MorningStatusView: View {
    private var todo: TodoGate { AppEnvironment.todo }

    private var facts: [(String, String)] {
        let timer = DeviceActivityCenter().activities.contains(DeviceActivityName(AppGroup.todoActivityName))
        let noon = DeviceActivityCenter().activities.contains(DeviceActivityName(AppGroup.gratitudeActivityName))
        let access = AuthorizationCenter.shared.authorizationStatus == .approved
        let read = SharedTodo.readEssentials()
        let apps = read.apps.map { "\($0.count)" } ?? read.why
        let inApp = AppEnvironment.screenTime.essentialCount
        return [
            ("Morning check", todo.isEnabled ? "On" : "Off"),
            ("Today's to-dos", todo.isPending ? "Not confirmed yet" : "Confirmed"),
            ("Block due now", todo.isLocked ? "Yes" : "No"),
            ("Block in place in iOS", SharedTodo.isApplied ? "Yes" : "No"),
            ("Daily 9am timer in iOS", timer ? "Registered" : "Missing"),
            ("Screen Time access", access ? "Allowed" : "Not allowed"),
            ("Gratitude check", AppEnvironment.gratitude.isEnabled ? "On" : "Off"),
            ("Gratitude written today", AppEnvironment.gratitude.todayText == nil ? "No" : "Yes"),
            ("Gratitude block due now", AppEnvironment.gratitude.isLocked ? "Yes" : "No"),
            ("Gratitude block in iOS", SharedGratitude.isApplied ? "Yes" : "No"),
            ("Daily noon timer in iOS", noon ? "Registered" : "Missing"),
            ("Reviews", AppEnvironment.review.isEnabled ? "On" : "Off"),
            ("Review due now", AppEnvironment.review.isDue ? "Yes" : "No"),
            ("Review block in iOS", SharedReview.isApplied ? "Yes" : "No"),
            ("Review timers in iOS", "\(AppEnvironment.reviewTimers)"),
            ("Essential apps (saved file)", apps),
            ("Essential apps (in Focus)", "\(inApp)"),
        ]
    }

    private var events: [String] { (SharedTodo.log?.lines() ?? []).reversed() }

    var body: some View {
        List {
            Section("Now") {
                ForEach(facts, id: \.0) { fact in
                    LabeledContent(fact.0, value: fact.1)
                }
            }
            .listRowBackground(Color.card)
            Section("What happened (newest first)") {
                if events.isEmpty {
                    Text("Nothing yet.").foregroundStyle(Color.muted)
                }
                ForEach(events, id: \.self) { line in
                    Text(line).font(.footnote.monospaced())
                }
            }
            .listRowBackground(Color.card)
            Section {
                ShareLink(item: (facts.map { "\($0.0): \($0.1)" } + events).joined(separator: "\n")) {
                    Label("Share this", systemImage: "square.and.arrow.up")
                }
            }
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .lavenderBackground()
        .navigationTitle("Morning check status")
        .navigationBarTitleDisplayMode(.inline)
    }
}

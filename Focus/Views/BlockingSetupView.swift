import FamilyControls
import FocusCore
import SwiftUI

/// Screen Time access, then the apps that stay usable.
struct BlockingSetupView: View {
    let setup: any BlockingSetup
    let onDone: () -> Void

    @State private var essentials: FamilyActivitySelection
    @State private var others: FamilyActivitySelection
    @State private var pickingEssentials = false
    @State private var pickingOthers = false
    @State private var askingPIN = false
    @State private var pinAccepted = false
    @State private var pinMessage: String?
    @State private var refused = false
    /// Only the first time: later changes are made in Settings, and turning a check off takes the PIN.
    private let firstTime: Bool
    @State private var morning = false
    @State private var gratitude = false
    @State private var reviews = false

    init(setup: any BlockingSetup, onDone: @escaping () -> Void) {
        self.setup = setup
        self.onDone = onDone
        firstTime = !setup.isReady
        _essentials = State(initialValue: setup.essentials)
        _others = State(initialValue: setup.others)
    }

    private var problem: String? {
        BlockingRules.allowedProblem(essential: essentials.applicationTokens, others: others.applicationTokens)
    }

    private var summary: String {
        if let problem { return problem }
        let count = essentials.applicationTokens.union(others.applicationTokens).count
        return "\(count) of \(BlockingRules.allowedAppLimit) allowed apps used."
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Block other apps").font(.largeTitle.weight(.bold))
                Text("During a session, every app you don't choose shows \"Stay focused\" instead of opening.")
                    .font(.title3)
                    .foregroundStyle(Color.muted)
                if setup.hasAccess {
                    chooser
                } else {
                    primary("Allow Screen Time access", id: "blocking-allow") {
                        Task { refused = !(await setup.requestAccess()) }
                    }
                    if refused {
                        Text("Screen Time access wasn't given. You can try again later.")
                            .foregroundStyle(Color.muted)
                    }
                }
                Button("Not now", action: onDone)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("blocking-skip")
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .lavenderBackground()
        .sheet(isPresented: $askingPIN, onDismiss: { if pinAccepted { pickingEssentials = true } }) {
            PINEntryView(title: "Enter your PIN", message: pinMessage) { pin in
                if AppEnvironment.model.vault.matches(pin) {
                    pinAccepted = true
                    askingPIN = false
                } else {
                    pinMessage = "That PIN isn't right."
                }
            }
        }
    }

    @ViewBuilder private var chooser: some View {
        Text("Tick single apps, not categories.").font(.headline)
        section(
            "Essential apps",
            note: "Phone, Messages, WhatsApp, Safari, Camera, Spotify and Notion. They always stay usable; changing them takes your PIN.",
            selection: essentials
        )
        pickerButton(setup.essentialsLocked ? "Change essentials" : "Choose essentials", id: "change-essentials") {
            if setup.essentialsLocked {
                pinAccepted = false
                pinMessage = nil
                askingPIN = true
            } else {
                pickingEssentials = true
            }
        }
        .familyActivityPicker(isPresented: $pickingEssentials, selection: $essentials)
        section(
            "Other apps", note: "Anything else you need, such as maps, payments or sign-in codes.",
            selection: others)
        pickerButton("Choose other apps", id: "choose-others") { pickingOthers = true }
        .familyActivityPicker(isPresented: $pickingOthers, selection: $others)
        Text(summary).foregroundStyle(Color.muted)
        if firstTime { dailyChecks }
        primary("Done", id: "blocking-done") {
            setup.save(essentials: essentials, others: others)
            if firstTime {
                AppEnvironment.todo.setEnabled(morning)
                AppEnvironment.gratitude.setEnabled(gratitude)
                AppEnvironment.review.setEnabled(reviews)
                AppEnvironment.planner.reschedule()
            }
            // A morning block in place takes the new list at once.
            AppEnvironment.todo.refresh()
            onDone()
        }
        .disabled(problem != nil || essentials.applicationTokens.isEmpty)
    }

    /// All start off. Each one blocks everything but the essentials until something is done.
    @ViewBuilder private var dailyChecks: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Daily checks").font(.title3.weight(.semibold))
            Toggle("From 9am, until today's to-dos are written", isOn: $morning)
                .accessibilityIdentifier("setup-morning")
            Toggle("From 12pm, until you write one thing you're grateful for", isOn: $gratitude)
                .accessibilityIdentifier("setup-gratitude")
            Toggle("Three times a day, until you have reviewed your Notion to-dos", isOn: $reviews)
                .accessibilityIdentifier("setup-reviews")
            Text("Only essential apps work while one is due. You can change these in Settings; turning one off takes your PIN.")
                .font(.footnote)
                .foregroundStyle(Color.muted)
        }
        .multilineTextAlignment(.leading)
    }

    /// iOS shows each app's name and icon here; Focus itself cannot read them.
    private func section(_ title: String, note: String, selection: FamilyActivitySelection) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.title3.weight(.semibold))
            Text(note).font(.footnote).foregroundStyle(Color.muted)
            ForEach(Array(selection.applicationTokens), id: \.self) { token in
                Label(token).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Same shape as the main buttons. A pale fill, so the red text stays readable.
    private func pickerButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.palePill)
        .accessibilityIdentifier(id)
    }

    private func primary(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.pill)
        .accessibilityIdentifier(id)
    }
}

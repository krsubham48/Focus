import FamilyControls
import FocusCore
import SwiftUI

/// Screen Time access, then the apps that stay usable.
struct BlockingSetupView: View {
    let setup: any BlockingSetup
    let onDone: () -> Void

    @State private var selection: FamilyActivitySelection
    @State private var picking = false
    @State private var refused = false

    init(setup: any BlockingSetup, onDone: @escaping () -> Void) {
        self.setup = setup
        self.onDone = onDone
        _selection = State(initialValue: setup.selection)
    }

    private var count: Int { selection.applicationTokens.count }
    private var problem: String? { BlockingRules.selectionProblem(appCount: count) }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Block other apps").font(.largeTitle.weight(.bold))
                Text("During a session, every app you don't choose shows \"Stay focused\" instead of opening.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                if setup.hasAccess {
                    chooser
                } else {
                    primary("Allow Screen Time access", id: "blocking-allow") {
                        Task { refused = !(await setup.requestAccess()) }
                    }
                    if refused {
                        Text("Screen Time access wasn't given. You can try again later.")
                            .foregroundStyle(.secondary)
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
        .familyActivityPicker(isPresented: $picking, selection: $selection)
    }

    @ViewBuilder private var chooser: some View {
        Text(
            "Choose Phone, Messages, WhatsApp, Safari or your browser, Camera, Spotify, and anything else you need, such as maps, payments or sign-in codes."
        )
        Text("Tick single apps, not categories. \(BlockingRules.allowedAppLimit) at most.")
            .font(.headline)
        Button("Choose apps") { picking = true }
            .frame(minHeight: 44)
        Text(problem ?? "\(count) \(count == 1 ? "app stays" : "apps stay") usable.")
            .foregroundStyle(.secondary)
        primary("Done", id: "blocking-done") {
            setup.save(selection)
            onDone()
        }
        .disabled(problem != nil)
    }

    private func primary(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier(id)
    }
}

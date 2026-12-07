import FocusCore
import SwiftUI

/// Shown on Home until today's to-dos are confirmed.
struct TodoCard: View {
    let model: FocusModel
    let gate: TodoGate
    @State private var checking = false
    @State private var result: NotionResult?
    @State private var askingPIN = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Plan your day").font(.title3.weight(.semibold))
            Text(
                gate.isLocked
                    ? "Only essentials work until your to-dos are written."
                    : "Write today's to-dos before 9am, or only essentials will work after that."
            )
            .foregroundStyle(.secondary)
            Button {
                Task { await model.open(.notion) }
            } label: {
                Label("Open Notion", systemImage: QuickApp.notion.symbol)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .accessibilityIdentifier("todo-notion")
            Button(action: confirm) {
                Text(checking && AppEnvironment.notion.isConnected ? "Checking Notion…" : "My to-dos are created")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.pill)
            .disabled(checking)
            .accessibilityIdentifier("todo-confirm")
            if let result {
                Text(result.message).foregroundStyle(.red)
                if result.allowsPIN {
                    Button("Unblock with PIN") { askingPIN = true }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("todo-pin")
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        .sheet(isPresented: $askingPIN) {
            PINSheet { gate.confirm() }
        }
        .alert(
            model.openFailureMessage ?? "",
            isPresented: Binding(
                get: { model.openFailureMessage != nil },
                set: { if !$0 { model.openFailureMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        }
    }

    /// With Notion connected, today's entry has to hold a to-do first.
    private func confirm() {
        checking = true
        result = nil
        Task {
            let answer = await AppEnvironment.notion.verify()
            checking = false
            if answer == nil || answer == .ready {
                gate.confirm()
            } else {
                result = answer
            }
        }
    }
}

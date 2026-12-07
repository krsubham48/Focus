import FocusCore
import SwiftUI

/// Shown on Home until today's to-dos are confirmed.
struct TodoCard: View {
    let model: FocusModel
    let gate: TodoGate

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
            Button {
                gate.confirm()
            } label: {
                Text("My to-dos are created")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.pill)
            .accessibilityIdentifier("todo-confirm")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        .alert(
            model.openFailureMessage ?? "",
            isPresented: Binding(
                get: { model.openFailureMessage != nil },
                set: { if !$0 { model.openFailureMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        }
    }
}

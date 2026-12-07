import FocusCore
import SwiftUI

/// Shown on Today until there is a plan. With Notion connected, Focus looks for it by itself.
struct TodoCard: View {
    let model: FocusModel
    let gate: TodoGate
    @State private var askingPIN = false

    private var board: ToDoBoard { AppEnvironment.board }
    private var notion: NotionGate { AppEnvironment.notion }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Plan your day").font(.title3.weight(.semibold))
            Text(explanation).foregroundStyle(Color.muted)
            if notion.isConnected {
                checked
            } else {
                byHand
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        .sheet(isPresented: $askingPIN) {
            // The PIN lifts the block but is not a plan.
            PINSheet { gate.confirm(planned: false) }
        }
        .openFailureAlert(model)
    }

    private var explanation: String {
        let until = notion.isConnected ? "today's page has a to-do" : "your to-dos are written"
        return gate.isLocked
            ? "Only essentials work until \(until)."
            : "Write today's to-dos before 9am, or only essentials will work after that."
    }

    private var status: String {
        if board.isReading { return "Checking Notion…" }
        guard let readAt = board.readAt else { return "Not checked yet." }
        return "Checked \(readAt.formatted(date: .omitted, time: .shortened)). No to-do yet."
    }

    @ViewBuilder private var checked: some View {
        Button {
            Task { await model.openNotion(board.todayURL ?? notion.rootURL) }
        } label: {
            Text("Open today in Notion")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.pill)
        .accessibilityIdentifier("todo-notion")
        HStack {
            Text(status)
                .font(.footnote)
                .foregroundStyle(Color.muted)
                .accessibilityIdentifier("todo-status")
            Spacer()
            Button("Check again") { Task { await board.refresh(force: true) } }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .disabled(board.isReading)
                .accessibilityIdentifier("todo-check")
        }
        if let problem = board.problem {
            Text(problem.message).foregroundStyle(.red)
            if problem.allowsPIN {
                Button("Unblock with PIN") { askingPIN = true }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("todo-pin")
            }
        }
    }

    @ViewBuilder private var byHand: some View {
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
}

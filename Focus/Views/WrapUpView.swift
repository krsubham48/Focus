import FocusCore
import SwiftUI

/// The evening: how the day went, what is left, and tomorrow's plan.
struct WrapUpView: View {
    let model: FocusModel
    let board: ToDoBoard

    private var stats: DayStats {
        Stats.day(.now, history: model.data.history, calendar: .current)
    }

    var body: some View {
        let counted = board.todos.filter { !$0.dropped }
        let done = counted.filter(\.done).count
        let open = ToDoList.queue(board.todos)
        VStack(alignment: .leading, spacing: 14) {
            card {
                Text("\(done) of \(counted.count) done")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                Text("\(FocusText.shortDuration(stats.focusMinutes)) focused in \(FocusText.sessions(stats.completed))")
                    .foregroundStyle(Color.muted)
                ProgressView(value: Double(done), total: Double(max(counted.count, 1)))
                    .accessibilityHidden(true)
            }
            if !open.isEmpty {
                Text("STILL OPEN").font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
                card {
                    ForEach(open) { todo in
                        HStack {
                            Text(todo.title).frame(maxWidth: .infinity, alignment: .leading)
                            PriorityChip(todo: todo, board: board)
                        }
                    }
                }
            }
            card {
                Text("Plan tomorrow tonight").font(.title3.weight(.semibold))
                Text("Write tomorrow's to-dos now, and 9am passes without a block.")
                    .foregroundStyle(Color.muted)
                Button {
                    Task { await model.openNotion(board.tomorrowURL ?? AppEnvironment.notion.rootURL) }
                } label: {
                    Text("Open tomorrow in Notion")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.pill)
                .accessibilityIdentifier("open-tomorrow")
                Text(board.tomorrowPlanned ? "Tomorrow is planned." : "Tomorrow has no to-do yet.")
                    .font(.footnote)
                    .foregroundStyle(Color.muted)
                    .frame(maxWidth: .infinity)
            }
        }
        .openFailureAlert(model)
    }

    private func card(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8, content: content)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 20))
    }
}

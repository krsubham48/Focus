import FocusCore
import SwiftUI

/// The one to-do a session would be for.
struct NextUpCard: View {
    let board: ToDoBoard

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("NEXT UP").font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
                Spacer()
                Menu("Change") {
                    ForEach(ToDoList.queue(board.todos)) { todo in
                        Button(todo.title) { board.choose(todo.id) }
                    }
                    Button("No task") { board.choose("") }
                    if board.chosen != nil {
                        Button("By priority") { board.choose(nil) }
                    }
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .accessibilityIdentifier("next-change")
            }
            if let next = board.next {
                Text(next.title)
                    .font(.title2.weight(.semibold))
                    .accessibilityIdentifier("next-title")
                HStack(spacing: 4) {
                    PriorityChip(todo: next, board: board)
                    Text(detail(next)).font(.footnote).foregroundStyle(Color.muted)
                }
            } else {
                Text("No to-do for this session").font(.title3.weight(.medium))
            }
        }
        .padding(.horizontal)
        .padding(.top, 4)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).stroke(Color.ink(.todos).opacity(0.22), lineWidth: 1) }
        .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }

    private func detail(_ todo: ToDo) -> String {
        var parts = [todo.unclear ? ToDoList.unclearTitle : todo.group]
        if let minutes = board.estimate(for: todo.id) { parts.append("about \(FocusText.minutes(minutes))") }
        return parts.joined(separator: ", ")
    }
}

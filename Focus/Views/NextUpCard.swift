import FocusCore
import SwiftUI

/// Every open to-do, one card each, to swipe through. The highlighted one is what a session would be for.
struct NextUpCard: View {
    let board: ToDoBoard
    @State private var position: String?

    private var open: [ToDo] { ToDoList.queue(board.todos) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(open.isEmpty ? "TO-DOS" : "TO-DOS · \(open.count) OPEN")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.muted)
                Spacer()
                Menu("Change") {
                    ForEach(open) { todo in
                        Button(todo.title) { choose(todo.id) }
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
            if open.isEmpty {
                Text("No to-do for this session")
                    .font(.title3.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle(.todos)
            } else {
                carousel
                if open.count > 1 {
                    Text("Swipe for the rest. Tap one to make it next.")
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var carousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(open) { todo in
                    card(todo, selected: todo.id == board.next?.id)
                        .containerRelativeFrame(.horizontal) { width, _ in open.count > 1 ? width * 0.84 : width }
                        .id(todo.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $position)
        .scrollClipDisabled()
        .onAppear { position = board.next?.id }
        .onChange(of: board.next?.id) { _, id in withAnimation { position = id } }
    }

    private func card(_ todo: ToDo, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if selected {
                    Label("Next up", systemImage: "arrow.right.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.ink(.todos))
                } else {
                    Text(todo.group.uppercased()).font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
                        .lineLimit(1)
                }
                Spacer()
                PriorityChip(todo: todo, board: board)
            }
            Text(todo.title)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { choose(todo.id) }
                .accessibilityIdentifier(selected ? "next-title" : "todo-card-\(todo.title)")
            Spacer(minLength: 0)
            Text(detail(todo)).font(.footnote).foregroundStyle(Color.muted).lineLimit(1)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)
        .background(selected ? Color.ink(.todos).opacity(0.10) : Color.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.ink(.todos).opacity(selected ? 0.7 : 0.18), lineWidth: selected ? 2 : 1)
        }
        .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }

    private func choose(_ id: String) {
        board.choose(id)
    }

    private func detail(_ todo: ToDo) -> String {
        var parts = [todo.unclear ? ToDoList.unclearTitle : todo.group]
        if let minutes = board.estimate(for: todo.id) { parts.append("about \(FocusText.minutes(minutes))") }
        return parts.joined(separator: ", ")
    }
}

import FocusCore
import SwiftUI

/// One to-do at a time: how long it takes, and how much it matters.
struct SortView: View {
    let board: ToDoBoard
    @Environment(\.dismiss) private var dismiss
    /// Taken when the sheet opens, so sorting does not reshuffle what is left.
    @State private var queue: [String] = []
    @State private var index = 0
    @State private var minutes: Int?

    private static let lengths = [10, 20, 30, 60]
    /// More than this and "important" stops meaning anything.
    private static let manageable = 3

    private var current: ToDo? {
        queue.indices.contains(index) ? board.todos.first { $0.id == queue[index] } : nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let current {
                        question(current)
                    } else {
                        finished
                    }
                }
                .padding()
            }
            .lavenderBackground()
            .navigationTitle(current == nil ? "" : "\(index + 1) of \(queue.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("sort-close")
                }
            }
        }
        .onAppear(perform: start)
    }

    @ViewBuilder private func question(_ todo: ToDo) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(todo.unclear ? ToDoList.unclearTitle : todo.group)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Text(todo.title).font(.title2.weight(.bold))
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 24))

        Text("How long will it take?").font(.headline)
        HStack(spacing: 10) {
            ForEach(Self.lengths, id: \.self) { length in
                Button {
                    minutes = minutes == length ? nil : length
                } label: {
                    Text(SessionRules.presetLabel(length))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(minutes == length ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(
                            minutes == length ? Color.fill : Color.card, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("time-\(length)")
                .accessibilityAddTraits(minutes == length ? .isSelected : [])
            }
        }

        Text("How important is it?").font(.headline)
        ForEach(Priority.allCases, id: \.self) { priority in
            Button {
                board.setPriority(priority, for: todo.id)
                advance(from: todo)
            } label: {
                HStack(spacing: 14) {
                    Text(priority.label).fontWeight(.heavy)
                    Text(priority.meaning).fontWeight(.semibold)
                    Spacer()
                }
                .foregroundStyle(priority.ink)
                .padding(.horizontal, 20)
                .frame(minHeight: 60)
                .background(priority.paper, in: RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sort-p\(priority.rawValue)")
        }
        Button("Skip for now") { advance(from: todo) }
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityIdentifier("sort-skip")
        Text(advice)
            .font(.footnote)
            .foregroundStyle(Color.muted)
            .frame(maxWidth: .infinity)
    }

    private var finished: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 64))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text("All sorted").font(.title.weight(.bold))
            Text("Your top to-do is ready on Today.").foregroundStyle(Color.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private var advice: String {
        let important = board.todos.filter { $0.isOpen && $0.priority == .p1 }.count
        return important > Self.manageable
            ? "That's \(important) P1s. Three is plenty for one day."
            : "Up to three P1s keeps a day doable."
    }

    /// Those without a priority, or all open ones when every one has it.
    private func start() {
        guard queue.isEmpty else { return }
        let open = ToDoList.queue(board.todos)
        let unsorted = open.filter { $0.priority == nil }
        queue = (unsorted.isEmpty ? open : unsorted).map(\.id)
        minutes = current.flatMap { board.estimate(for: $0.id) }
    }

    private func advance(from todo: ToDo) {
        if let minutes { board.setEstimate(minutes, for: todo.id) }
        index += 1
        minutes = current.flatMap { board.estimate(for: $0.id) }
    }
}

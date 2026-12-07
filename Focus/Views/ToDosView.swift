import FocusCore
import SwiftUI

/// Today's page from Notion, by group. View only, apart from priorities.
struct ToDosView: View {
    let model: FocusModel
    private var board: ToDoBoard { AppEnvironment.board }
    private var notion: NotionGate { AppEnvironment.notion }

    @State private var filter = ToDoFilter.all
    /// Rows keep their places while priorities change; they re-order when the list is next read.
    @State private var order: [String] = []
    @State private var connecting = false
    @State private var sorting = false

    var body: some View {
        NavigationStack {
            content
                .lavenderBackground()
                .navigationTitle("To-dos")
                .toolbar {
                    if notion.isConnected {
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            Button("Read Notion again", systemImage: "arrow.clockwise") {
                                Task { await board.refresh(force: true) }
                            }
                            .disabled(board.isReading)
                            Button("Open today in Notion", systemImage: "arrow.up.right.square") { openToday() }
                        }
                    }
                }
                .sheet(isPresented: $connecting) { NotionSetupView(gate: notion) }
                .sheet(isPresented: $sorting, onDismiss: settle) { SortView(board: board) }
                .onAppear { settle() }
                .onChange(of: board.readAt) { settle() }
                .task { await board.refresh() }
                .openFailureAlert(model)
        }
    }

    @ViewBuilder private var content: some View {
        if !notion.isConnected {
            VStack(spacing: 16) {
                Text("Connect Notion to see your to-dos.")
                    .foregroundStyle(.secondary)
                Button {
                    connecting = true
                } label: {
                    Text("Connect Notion")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.pill)
            }
            .multilineTextAlignment(.center)
            .padding(24)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let problem = board.problem {
                        Text(problem.message).foregroundStyle(.red)
                    }
                    if board.todos.isEmpty {
                        empty
                    } else {
                        progress
                        filters
                        ForEach(ToDoList.groups(board.todos, filter: filter)) { section($0) }
                        sortButton
                    }
                }
                .padding()
            }
            .refreshable { await board.refresh(force: true) }
        }
    }

    private var empty: some View {
        VStack(spacing: 16) {
            Text(board.isReading ? "Reading Notion…" : "No to-do on today's page yet.")
                .foregroundStyle(.secondary)
            Button("Open today in Notion") { openToday() }
                .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var progress: some View {
        let counted = board.todos.filter { !$0.dropped }
        let done = counted.filter(\.done).count
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(done) of \(counted.count) done").font(.headline)
                Spacer()
                if let readAt = board.readAt {
                    Text("Read at \(readAt.formatted(date: .omitted, time: .shortened))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            ProgressView(value: Double(done), total: Double(max(counted.count, 1)))
                .accessibilityHidden(true)
        }
    }

    private var filters: some View {
        HStack(spacing: 8) {
            ForEach(ToDoFilter.allCases, id: \.self) { choice in
                Button {
                    filter = choice
                } label: {
                    Text(choice == .p1 ? "P1" : choice.rawValue.capitalized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(filter == choice ? Color.white : Color.primary)
                        .frame(minWidth: 68, minHeight: 44)
                        .background(filter == choice ? Color.fill : Color.card, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("filter-\(choice.rawValue)")
                .accessibilityAddTraits(filter == choice ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private var sortButton: some View {
        let open = board.todos.filter(\.isOpen)
        let unsorted = open.filter { $0.priority == nil }.count
        if !open.isEmpty {
            Button {
                sorting = true
            } label: {
                Text(unsorted == 0 ? "Sort priorities again" : "Sort priorities (\(unsorted) to go)")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.palePill)
            .accessibilityIdentifier("sort")
        }
    }

    private func section(_ section: ToDoSection) -> some View {
        let unclear = section.title == ToDoList.unclearTitle
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(section.title.uppercased())
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(unclear ? Priority.p2.ink : Color.secondary)
                Spacer()
                Group {
                    if unclear {
                        Button("Add detail in Notion", systemImage: "arrow.up.right.square") { openToday() }
                    } else if section.todos.contains(where: \.isOpen) {
                        Button("Focus on these", systemImage: "play.fill") { focus(on: section.title) }
                    }
                }
                .font(.footnote.weight(.semibold))
                .frame(minHeight: 44)
            }
            VStack(spacing: 0) {
                ForEach(section.todos.sorted { place($0) < place($1) }) { row($0) }
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func row(_ todo: ToDo) -> some View {
        HStack(spacing: 12) {
            status(todo)
            Text(todo.title)
                .strikethrough(!todo.isOpen)
                .foregroundStyle(todo.isOpen ? Color.primary : Color.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
            if todo.dropped {
                Text("Not needed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 8)
            }
            if todo.isOpen {
                PriorityChip(todo: todo, board: board)
            }
        }
        .frame(minHeight: 48)
    }

    private func status(_ todo: ToDo) -> some View {
        let (symbol, label, color): (String, String, Color) =
            if todo.done {
                ("checkmark.circle.fill", "Done", .accentColor)
            } else if todo.dropped {
                ("minus.circle", "Not needed", .secondary)
            } else if todo.unclear {
                ("questionmark.circle", "Needs clarity", Priority.p2.ink)
            } else {
                ("circle", "Open", .secondary)
            }
        return Image(systemName: symbol)
            .font(.title3)
            .foregroundStyle(color)
            .accessibilityLabel(label)
    }

    private func place(_ todo: ToDo) -> Int {
        order.firstIndex(of: todo.id) ?? order.count
    }

    private func settle() {
        let todos = board.todos
        order = (ToDoList.queue(todos) + todos.filter { !$0.isOpen }).map(\.id)
    }

    private func openToday() {
        Task { await model.openNotion(board.todayURL ?? notion.rootURL) }
    }

    private func focus(on group: String) {
        Task {
            await model.requestReminderPermission()
            try? model.start(minutes: model.data.lastMinutes, task: group)
        }
    }
}

extension View {
    /// Says why another app could not be opened.
    func openFailureAlert(_ model: FocusModel) -> some View {
        alert(
            model.openFailureMessage ?? "",
            isPresented: Binding(
                get: { model.openFailureMessage != nil },
                set: { if !$0 { model.openFailureMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        }
    }
}

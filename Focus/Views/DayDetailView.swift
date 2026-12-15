import FocusCore
import SwiftUI

/// One day looked back on: what was grateful, what was on the list, and the focus sessions.
struct DayDetailView: View {
    let model: FocusModel
    let day: String
    @State private var loading = false
    @State private var loaded: String?

    private var board: ToDoBoard { AppEnvironment.board }
    private var recap: DayRecap { Recap.day(day, in: RecapData.sources(model: model), calendar: .current) }
    private var isPast: Bool { day < TodoRules.day(.now, calendar: .current) }

    var body: some View {
        let recap = recap
        List {
            if recap.isEmpty && !canLoad(recap) {
                Section { Text("Nothing was kept for this day.").foregroundStyle(Color.muted) }
                    .listRowBackground(Color.card)
            }
            gratitude(recap)
            stretch(recap)
            habit(recap)
            reviews
            todos(recap)
            focus(recap)
        }
        .scrollContentBackground(.hidden)
        .lavenderBackground()
        .navigationTitle(DayLabel.long(day))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func gratitude(_ recap: DayRecap) -> some View {
        if let text = recap.gratitude {
            Section("Grateful") {
                Label {
                    Text(text).accessibilityIdentifier("day-gratitude")
                } icon: {
                    Image(systemName: "heart.fill").foregroundStyle(Color.accentColor)
                }
            }
            .listRowBackground(Color.card)
        } else if recap.gratitudePassed {
            Section("Grateful") {
                Text("Let through with the PIN. Nothing was written.").foregroundStyle(Color.muted)
            }
            .listRowBackground(Color.card)
        }
    }

    @ViewBuilder private func stretch(_ recap: DayRecap) -> some View {
        if let stretch = recap.stretch {
            Section(stretch.status == .done ? "Stretch · done" : "Stretch · skipped") {
                VStack(alignment: .leading, spacing: 4) {
                    Label(stretch.category.title, systemImage: stretch.category.symbol)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    Text(stretch.text).accessibilityIdentifier("day-stretch")
                    if let note = stretch.note {
                        Text(note).font(.footnote).foregroundStyle(Color.muted).accessibilityIdentifier("day-stretch-note")
                    }
                }
                .accessibilityElement(children: .combine)
            }
            .listRowBackground(Color.card)
        }
    }

    @ViewBuilder private var reviews: some View {
        let recap = AppEnvironment.review.recap(day: day)
        if recap.done + recap.passed + recap.missed > 0 {
            Section("To-do reviews") {
                Text(summary(recap)).accessibilityIdentifier("day-reviews")
            }
            .listRowBackground(Color.card)
        }
    }

    private func summary(_ recap: ReviewRecap) -> String {
        var parts: [String] = []
        if recap.done > 0 { parts.append("\(recap.done) done") }
        if recap.passed > 0 { parts.append("\(recap.passed) let through with the PIN") }
        if recap.missed > 0 { parts.append("\(recap.missed) missed") }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder private func habit(_ recap: DayRecap) -> some View {
        if let habit = recap.habit {
            Section("Habit · \(habit.kept ? "kept" : "missed")") {
                Text(habit.text).accessibilityIdentifier("day-habit")
            }
            .listRowBackground(Color.card)
        }
    }

    @ViewBuilder private func todos(_ recap: DayRecap) -> some View {
        if !recap.todos.isEmpty {
            Section(recap.count.map { "To-dos · \($0.done) of \($0.total) done" } ?? "To-dos") {
                ForEach(recap.todos) { item in row(item) }
            }
            .listRowBackground(Color.card)
        } else if let count = recap.count {
            Section("To-dos") {
                Text("\(count.done) of \(count.total) done. The list itself was not kept.")
                    .foregroundStyle(Color.muted)
                loadButton
            }
            .listRowBackground(Color.card)
        } else if canLoad(recap) {
            Section("To-dos") { loadButton }
                .listRowBackground(Color.card)
        }
    }

    private func canLoad(_ recap: DayRecap) -> Bool {
        isPast && recap.todos.isEmpty && AppEnvironment.notion.isConnected
    }

    @ViewBuilder private var loadButton: some View {
        if isPast && AppEnvironment.notion.isConnected {
            Button(loading ? "Loading…" : "Load from Notion") {
                loading = true
                Task {
                    loaded = message(await board.load(day: day))
                    loading = false
                }
            }
            .disabled(loading)
            .accessibilityIdentifier("day-load")
            if let loaded { Text(loaded).font(.footnote).foregroundStyle(Color.muted) }
        }
    }

    private func message(_ result: DayLoad) -> String? {
        switch result {
        case .loaded: nil
        case .noEntry: "Notion has no page for this day."
        case .notConnected: "Notion is not connected."
        case .failed(let problem): problem.message
        }
    }

    private func row(_ item: ToDoItem) -> some View {
        let notNeeded = item.struck && !item.done
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: item.done ? "checkmark.circle.fill" : notNeeded ? "minus.circle" : "circle")
                .foregroundStyle(item.done ? Color.accentColor : Color.muted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.text)
                    .strikethrough(notNeeded)
                    .foregroundStyle(notNeeded ? Color.muted : .primary)
                if notNeeded { Text("Not needed").font(.footnote).foregroundStyle(Color.muted) }
                else if let heading = item.heading { Text(heading).font(.footnote).foregroundStyle(Color.muted) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(item.done ? "Done" : notNeeded ? "Not needed" : "Open")
    }

    @ViewBuilder private func focus(_ recap: DayRecap) -> some View {
        if !recap.sessions.isEmpty {
            Section("Focus · \(FocusText.shortDuration(recap.focusMinutes))") {
                ForEach(recap.sessions) { session in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.task ?? "Focus session")
                        Text(detail(session)).font(.footnote).foregroundStyle(Color.muted)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .listRowBackground(Color.card)
        }
    }

    private func detail(_ session: SessionRecord) -> String {
        let time = session.startedAt.formatted(date: .omitted, time: .shortened)
        let outcome = session.outcome == .completed ? "finished" : "quit early"
        return "\(time) · \(FocusText.minutes(session.plannedMinutes)) · \(outcome)"
    }
}

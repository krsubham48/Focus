import FocusCore
import SwiftUI

/// Sunday evening and Monday morning: a fresh start. How last week went, and one intention for the next.
struct WeekReviewCard: View {
    let gate: WeekReviewGate
    let model: FocusModel
    @State private var intention = ""
    @FocusState private var focused: Bool

    var body: some View {
        let focus = gate.focus(history: model.data.history)
        let gratitude = gate.days.filter { AppEnvironment.gratitude.entries[$0] != nil }.count
        let habit = AppEnvironment.habit.history
        let kept = gate.days.filter { habit[$0]?.kept == true }.count
        VStack(alignment: .leading, spacing: 12) {
            FeatureTag(title: "Fresh start", symbol: "sunrise.fill", feature: .week)
            Text("Look back at your week").font(.title3.weight(.semibold))
            VStack(alignment: .leading, spacing: 6) {
                line("timer", "Focused \(FocusText.minutes(focus.minutes)) in \(focus.sessions) \(focus.sessions == 1 ? "session" : "sessions")")
                if AppEnvironment.gratitude.isEnabled {
                    line("heart.fill", "Gratitude on \(gratitude) of 7 days")
                }
                if !habit.isEmpty { line("arrow.triangle.2.circlepath", "Habit kept on \(kept) of 7 days") }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("week-numbers")
            Text("One thing to do differently next week").font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
            TextField("e.g. Walk after lunch", text: $intention)
                .focused($focused)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.done)
                .onSubmit { focused = false }
                .accessibilityIdentifier("week-intention")
            Button {
                focused = false
                gate.save(intention: intention)
            } label: {
                Text("Save and start fresh")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.pill(.week))
            .sensoryFeedback(.success, trigger: gate.isDue) { old, new in old && !new }
            .accessibilityIdentifier("week-save")
        }
        .cardStyle(.week)
    }

    private func line(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).font(.subheadline).foregroundStyle(.primary)
    }
}

/// Every week looked back on, newest first.
struct WeekReviewHistoryView: View {
    let gate: WeekReviewGate

    var body: some View {
        List {
            ForEach(gate.history, id: \.week) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text("Week of \(DayLabel.long(entry.week))").font(.footnote).foregroundStyle(Color.muted)
                    Text(entry.intention.isEmpty ? "Looked back" : entry.intention)
                        .font(.body.weight(.semibold))
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .appBackground()
        .navigationTitle("Weekly intentions")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if gate.history.isEmpty {
                Text("Your first look back is waiting on Sunday evening.")
                    .foregroundStyle(Color.muted)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
    }
}

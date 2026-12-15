import FocusCore
import SwiftUI

/// One habit changed for a week: start it, answer each day, then keep going or move on.
struct HabitCard: View {
    let gate: HabitGate
    @State private var choosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let habit = gate.active {
                active(habit)
            } else {
                Button {
                    choosing = true
                } label: {
                    Label("Change one small habit", systemImage: "arrow.triangle.2.circlepath")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("habit-start")
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        .sheet(isPresented: $choosing) { HabitPickerSheet(gate: gate) { choosing = false } }
    }

    @ViewBuilder private func active(_ habit: HabitSwap) -> some View {
        HStack {
            Label("Changing a habit", systemImage: "arrow.triangle.2.circlepath")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Spacer()
            Text(gate.isWeekDone ? "Week done" : "Day \(gate.dayNumber) of \(HabitGate.weekLength)")
                .font(.footnote)
                .foregroundStyle(Color.muted)
                .accessibilityIdentifier("habit-day")
        }
        Text(habit.text).font(.title3.weight(.semibold)).accessibilityIdentifier("habit-text")
        if let answer = gate.todayAnswer {
            Text(answer ? "Kept today. \(gate.streak) in a row." : "Missed today. Tomorrow is a new day.")
                .foregroundStyle(Color.muted)
                .accessibilityIdentifier("habit-answer")
        }
        HStack {
            Button {
                gate.answer(kept: true)
            } label: {
                Text(gate.todayAnswer == true ? "Kept it ✓" : "Kept it")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.pill)
            .accessibilityIdentifier("habit-kept")
            Button("Missed") { gate.answer(kept: false) }
                .frame(minWidth: 80, minHeight: 44)
                .accessibilityIdentifier("habit-missed")
        }
        if gate.isWeekDone {
            Text("A week of it. Keep going, pick a new one, or finish.").foregroundStyle(Color.muted)
            HStack {
                Button("New habit") { choosing = true }.accessibilityIdentifier("habit-new")
                Spacer()
                Button("Finish") { gate.end() }.accessibilityIdentifier("habit-end")
            }
            .frame(minHeight: 44)
        }
    }
}

private struct HabitPickerSheet: View {
    let gate: HabitGate
    let done: () -> Void
    @State private var custom = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Write your own") {
                    TextField("A small habit to change", text: $custom)
                        .accessibilityIdentifier("habit-custom")
                    Button("Start") {
                        if gate.start(custom) { done() }
                    }
                    .disabled(custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || custom.count > 80)
                    .accessibilityIdentifier("habit-custom-start")
                }
                .listRowBackground(Color.card)
                Section("Or pick one for a week") {
                    ForEach(HabitSuggestions.all, id: \.self) { text in
                        Button(text) {
                            if gate.start(text) { done() }
                        }
                        .frame(minHeight: 44, alignment: .leading)
                    }
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .lavenderBackground()
            .navigationTitle("Change a habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel", action: done) }
        }
    }
}

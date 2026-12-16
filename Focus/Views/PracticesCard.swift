import FocusCore
import SwiftUI

private enum Practice: String, Identifiable {
    case gratitude, stretch, habit
    var id: String { rawValue }
}

/// Gratitude, stretch and habit as one line each. Tapping a line opens the whole of it.
struct PracticesCard: View {
    @State private var opened: Practice?

    private var gratitude: GratitudeGate { AppEnvironment.gratitude }
    private var stretch: StretchGate { AppEnvironment.stretch }
    private var habit: HabitGate { AppEnvironment.habit }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Today's practices")
                .font(.headline)
                .padding(.bottom, 4)
            if gratitude.isEnabled { gratitudeRow }
            if stretch.isEnabled, stretch.stretch != nil { stretchRow }
            habitRow
        }
        .cardStyle()
        .sheet(item: $opened) { PracticeSheet(practice: $0) }
    }

    private var gratitudeRow: some View {
        let written = gratitude.todayText
        let detail =
            written
            ?? (gratitude.isLocked ? "Apps are blocked until you write one line" : "One line before noon")
        return row(
            .gratitude, symbol: "heart.fill", feature: .gratitude, title: "Gratitude", detail: detail,
            done: written != nil, urgent: gratitude.isLocked)
    }

    private var stretchRow: some View {
        let status = stretch.status
        let text = stretch.stretch?.text ?? ""
        let detail =
            switch status {
            case .done: "Done · \(text)"
            case .skipped: "Skipped today"
            default: text
            }
        return row(
            .stretch, symbol: "figure.walk", feature: .stretch, title: "Stretch", detail: detail, done: status == .done,
            urgent: false)
    }

    private var habitRow: some View {
        if let active = habit.active {
            let day = habit.isWeekDone ? "Week done" : "Day \(habit.dayNumber) of \(HabitGate.weekLength)"
            return row(
                .habit, symbol: "arrow.triangle.2.circlepath", feature: .habit, title: "Habit",
                detail: "\(active.text) · \(day)", done: habit.todayAnswer == true, urgent: false)
        }
        return row(
            .habit, symbol: "arrow.triangle.2.circlepath", feature: .habit, title: "Change one small habit",
            detail: "Pick one to try for a week", done: false, urgent: false)
    }

    private func row(
        _ practice: Practice, symbol: String, feature: Feature, title: String, detail: String, done: Bool, urgent: Bool
    ) -> some View {
        Button {
            opened = practice
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.ink(feature))
                    .frame(width: 36, height: 36)
                    .background(Color.ink(feature).opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(urgent ? Color.ink(feature) : Color.muted)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: done ? "checkmark.circle.fill" : "chevron.right")
                    .foregroundStyle(done ? Color.ink(feature) : Color.muted)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "Done" : "")
        .accessibilityIdentifier("practice-\(practice.rawValue)")
    }
}

/// The whole of one practice, in a sheet.
private struct PracticeSheet: View {
    let practice: Practice
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    switch practice {
                    case .gratitude: GratitudeCard(gate: AppEnvironment.gratitude)
                    case .stretch: StretchCard(gate: AppEnvironment.stretch)
                    case .habit: HabitCard(gate: AppEnvironment.habit)
                    }
                }
                .padding()
            }
            .appBackground()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("practice-done")
                }
            }
        }
        .presentationDetents([.large])
    }

    private var title: String {
        switch practice {
        case .gratitude: "Gratitude"
        case .stretch: "Stretch"
        case .habit: "Habit"
        }
    }
}

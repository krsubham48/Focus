import FocusCore
import SwiftUI

/// One thing to be grateful for today. Until it is written, apps are blocked from noon.
struct GratitudeCard: View {
    let gate: GratitudeGate
    @State private var text = ""
    @State private var problem: GratitudeProblem?
    @State private var editing = false
    @State private var askingPIN = false
    @FocusState private var focused: Bool

    private var writing: Bool { gate.isPending || editing }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if writing {
                field
            } else if let written = gate.todayText {
                writtenLine(written)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        .sheet(isPresented: $askingPIN) {
            // The PIN lifts the block but is not an entry.
            PINSheet { gate.passToday() }
        }
    }

    @ViewBuilder private var field: some View {
        Text("One thing you're grateful for").font(.title3.weight(.semibold))
        Text(
            gate.isLocked
                ? "Only essentials work until you write it."
                : "Write it before noon, or only essentials will work after that."
        )
        .foregroundStyle(Color.muted)
        TextField("Today I'm grateful for…", text: $text, axis: .vertical)
            .lineLimit(2...5)
            .textFieldStyle(.roundedBorder)
            .focused($focused)
            .onChange(of: text) { problem = nil }
            .accessibilityIdentifier("gratitude-field")
        if let problem {
            Text(problem.message(calendar: .current))
                .foregroundStyle(.red)
                .accessibilityIdentifier("gratitude-problem")
        }
        Button {
            problem = gate.save(text)
            if problem == nil {
                editing = false
                focused = false
            }
        } label: {
            Text("Save")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.pill)
        .accessibilityIdentifier("gratitude-save")
        if gate.isLocked {
            Button("Unblock with PIN") { askingPIN = true }
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("gratitude-pin")
        }
    }

    private func writtenLine(_ written: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "heart.fill")
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Grateful today").font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
                Text(written).accessibilityIdentifier("gratitude-written")
            }
            Spacer()
            Button("Edit") {
                text = written
                editing = true
                focused = true
            }
            .frame(minHeight: 44)
            .accessibilityIdentifier("gratitude-edit")
        }
    }
}

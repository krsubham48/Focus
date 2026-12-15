import FocusCore
import SwiftUI

/// One small uncomfortable thing for today. A nudge: it never blocks anything.
struct StretchCard: View {
    let gate: StretchGate
    @State private var note = ""
    @State private var finishing = false
    @FocusState private var focused: Bool

    var body: some View {
        if let stretch = gate.stretch, let status = gate.status {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(stretch.category.title, systemImage: stretch.category.symbol)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    Spacer()
                    if gate.streak > 0 {
                        Text("\(gate.streak) days in a row").font(.footnote).foregroundStyle(Color.muted)
                    }
                }
                Text("Today's stretch").font(.title3.weight(.semibold))
                Text(stretch.text)
                    .accessibilityIdentifier("stretch-text")
                switch status {
                case .pending: pending
                case .done: done
                case .skipped:
                    Text("Skipped today. A new one tomorrow.").foregroundStyle(Color.muted)
                        .accessibilityIdentifier("stretch-skipped")
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    @ViewBuilder private var pending: some View {
        if finishing {
            TextField("How did it feel? (optional)", text: $note, axis: .vertical)
                .lineLimit(1...4)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .accessibilityIdentifier("stretch-note")
            Button {
                gate.complete(note: note)
                finishing = false
                note = ""
            } label: {
                Text("Save")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.pill)
            .accessibilityIdentifier("stretch-save")
        } else {
            Button {
                finishing = true
                focused = true
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.pill)
            .accessibilityIdentifier("stretch-done")
            HStack {
                Button(gate.swapsLeft == 1 ? "Swap (1 left)" : "Swap (\(gate.swapsLeft) left)") { gate.swap() }
                    .disabled(gate.swapsLeft == 0)
                    .accessibilityIdentifier("stretch-swap")
                Spacer()
                Button("Not today") { gate.skip() }
                    .accessibilityIdentifier("stretch-skip")
            }
            .frame(minHeight: 44)
        }
    }

    @ViewBuilder private var done: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Done").font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
                    .accessibilityIdentifier("stretch-done-mark")
                if let note = gate.note { Text(note).accessibilityIdentifier("stretch-note-saved") }
            }
        }
    }
}

import FocusCore
import SwiftUI

/// Everything written, newest first. Kept on this phone.
struct GratitudeHistoryView: View {
    let gate: GratitudeGate

    var body: some View {
        List {
            if gate.history.isEmpty {
                Text("Nothing written yet.").foregroundStyle(Color.muted)
            }
            ForEach(gate.history, id: \.day) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(DayLabel.long(item.day)).font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
                    Text(item.entry.text)
                }
                .listRowBackground(Color.card)
            }
        }
        .scrollContentBackground(.hidden)
        .lavenderBackground()
        .navigationTitle("Gratitude")
        .navigationBarTitleDisplayMode(.inline)
    }
}

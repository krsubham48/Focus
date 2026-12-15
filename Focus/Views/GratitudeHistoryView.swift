import FocusCore
import SwiftUI

/// Everything written, newest first. Kept on this phone.
struct GratitudeHistoryView: View {
    let gate: GratitudeGate

    private func title(_ day: String) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
            let date = Calendar(identifier: .gregorian).date(
                from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        else { return day }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
    }

    var body: some View {
        List {
            if gate.history.isEmpty {
                Text("Nothing written yet.").foregroundStyle(Color.muted)
            }
            ForEach(gate.history, id: \.day) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(title(item.day)).font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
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

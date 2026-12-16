import FocusCore
import SwiftUI

/// Looking back: the calendar of days, and the week-by-week progress, behind one picker.
struct JourneyView: View {
    let model: FocusModel

    private enum Mode: String, CaseIterable, Identifiable {
        case calendar = "Calendar"
        case progress = "Progress"
        var id: String { rawValue }
    }

    @State private var mode = Mode.calendar

    var body: some View {
        NavigationStack {
            Group {
                switch mode {
                case .calendar: CalendarView(model: model)
                case .progress: StatsView(model: model)
                }
            }
            .navigationTitle("Journey")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Look back", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 240)
                    .accessibilityIdentifier("journey-picker")
                }
            }
        }
    }
}

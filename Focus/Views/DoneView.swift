import FocusCore
import SwiftUI

/// Says the session is done, then goes home by itself.
struct DoneView: View {
    let model: FocusModel
    let record: SessionRecord
    @Environment(\.scenePhase) private var scenePhase

    private var message: String {
        let length = FocusText.minutes(record.plannedMinutes)
        return record.task.map { "Done. \(length) on \($0)." } ?? "Done. You focused for \(length)."
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text(message)
                    .font(.title2.weight(.semibold))
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .padding(.top, 80)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        // Counts only while the screen can be seen.
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            model.acknowledgeCompletion()
        }
    }
}

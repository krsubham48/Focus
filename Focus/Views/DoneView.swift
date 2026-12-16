import FocusCore
import SwiftUI

/// Says the session is done, and goes home when asked (or after a while).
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
                VStack(spacing: 12) {
                    Button {
                        model.acknowledgeCompletion()
                    } label: {
                        Text("Done")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.pill)
                    .accessibilityIdentifier("done-button")
                    Button {
                        AppEnvironment.breaks.start()
                        model.acknowledgeCompletion()
                    } label: {
                        Text("Take a \(BreakTimer.minutes) minute break")
                            .font(.headline)
                            .foregroundStyle(Color.accentColor)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.palePill)
                    .accessibilityIdentifier("take-break")
                }
                .frame(maxWidth: 360)
                .padding(.top, 16)
            }
            .padding(24)
            .padding(.top, 80)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        // Counts only while the screen can be seen.
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            model.acknowledgeCompletion()
        }
    }
}

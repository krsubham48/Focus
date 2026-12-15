import FocusCore
import SwiftUI

/// A to-do review is due: open the day's page, come back, and confirm. Until then only essentials work.
struct ReviewCard: View {
    let gate: ReviewGate
    let board: ToDoBoard
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var wentAway = false
    @State private var askingPIN = false

    var body: some View {
        if gate.isDue {
            let url = board.todayURL
            VStack(alignment: .leading, spacing: 12) {
                Label("Review", systemImage: "eye")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text("Review your to-dos").font(.title3.weight(.semibold))
                Text("Only essential apps work until you have looked at today's list.")
                    .foregroundStyle(Color.muted)
                if let url {
                    Button {
                        wentAway = false
                        gate.openedPage()
                        openURL(url)
                    } label: {
                        Text("Open today's page")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.pill)
                    .accessibilityIdentifier("review-open")
                    if gate.hasOpenedPage && !gate.canAcknowledge(pageAvailable: true) {
                        Text("Come back here once you have looked at it.")
                            .foregroundStyle(Color.muted)
                            .accessibilityIdentifier("review-waiting")
                    }
                } else {
                    Text("There is no page for today in Notion yet.")
                        .foregroundStyle(Color.muted)
                        .accessibilityIdentifier("review-nopage")
                }
                if gate.canAcknowledge(pageAvailable: url != nil) {
                    Button {
                        gate.acknowledge(pageAvailable: url != nil)
                    } label: {
                        Text("I've reviewed my to-dos")
                            .font(.headline)
                            .foregroundStyle(Color.accentColor)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.palePill)
                    .accessibilityIdentifier("review-ack")
                }
                Button("Unblock with PIN") { askingPIN = true }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("review-pin")
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
            .sheet(isPresented: $askingPIN) { PINSheet { gate.passNow() } }
            // Only leaving Focus counts, not a system prompt in front of it.
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    wentAway = true
                } else if phase == .active, wentAway {
                    wentAway = false
                    gate.returnedFromPage()
                }
            }
        }
    }
}

import SwiftUI

/// Asks for the PIN, and runs the action only when it is right.
struct PINSheet: View {
    let onAccepted: () -> Void
    @State private var message: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PINEntryView(title: "Enter your PIN", message: message) { pin in
            if AppEnvironment.model.vault.matches(pin) {
                onAccepted()
                dismiss()
            } else {
                message = "That PIN isn't right."
            }
        }
    }
}

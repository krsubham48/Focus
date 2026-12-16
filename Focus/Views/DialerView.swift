import FocusCore
import SwiftUI

/// A number pad and contacts, so a call can be made without leaving the session behind.
struct DialerView: View {
    let model: FocusModel
    @Environment(\.dismiss) private var dismiss
    @State private var number = ""
    @State private var pickingContact = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Text(number.isEmpty ? "Enter a number" : number)
                        .font(.largeTitle.weight(.medium))
                        .foregroundStyle(number.isEmpty ? Color.muted : Color.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityIdentifier("dialer-number")
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 12) {
                        NumberPad(
                            onDigit: { number += String($0) },
                            onDelete: { if !number.isEmpty { number.removeLast() } })
                        HStack(spacing: 12) {
                            ForEach(["*", "+", "#"], id: \.self) { symbol in
                                Button(symbol) { number += symbol }
                                    .font(.title2)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                        }
                        .frame(maxWidth: 320)
                        Button {
                            let dialled = number
                            dismiss()
                            Task { await model.call(dialled) }
                        } label: {
                            Label("Call", systemImage: "phone.fill")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.pill)
                        .disabled(Dialer.url(for: number) == nil)
                        .accessibilityIdentifier("dialer-call")
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .appBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("dialer-close")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Contacts") { pickingContact = true }
                        .accessibilityIdentifier("dialer-contacts")
                }
            }
            .sheet(isPresented: $pickingContact) {
                ContactPicker { number = $0 }
                    .ignoresSafeArea()
            }
        }
    }
}

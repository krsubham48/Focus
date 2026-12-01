import SwiftUI

/// The lavender look. The colours themselves are in the asset catalog, with light and dark values.
extension Color {
    static let card = Color("Card")
}

extension LinearGradient {
    static let lavender = LinearGradient(
        colors: [Color("AccentSoft"), Color.accentColor], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let backdrop = LinearGradient(
        colors: [Color("BackgroundTop"), Color("BackgroundBottom")], startPoint: .top, endPoint: .bottom)
}

extension View {
    /// Fills the screen behind a view.
    func lavenderBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { LinearGradient.backdrop.ignoresSafeArea() }
    }
}

/// The full-width pill: a gradient for the main action, pale for the others.
struct PillButtonStyle: ButtonStyle {
    var pale = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(pale ? AnyShapeStyle(Color.card) : AnyShapeStyle(LinearGradient.lavender), in: Capsule())
            .contentShape(Capsule())
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.75 : 1)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static var palePill: PillButtonStyle { PillButtonStyle(pale: true) }
}

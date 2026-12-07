import SwiftUI

/// The lavender look. The colours themselves are in the asset catalog, with light and dark values.
extension Color {
    static let card = Color("Card")
    /// Behind white text. The accent colour is too pale for that in dark mode.
    static let fill = Color("Fill")
    static let backdrop = Color("Background")
    /// Secondary text. The system's grey is hard to read on lavender.
    static let muted = Color("Muted")

    /// For colours used in one place only, with light and dark values.
    static func adapting(light: Int, dark: Int) -> Color {
        Color(
            uiColor: UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(
                    red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
            })
    }
}

extension View {
    /// Fills the screen behind a view.
    func lavenderBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Color.backdrop.ignoresSafeArea() }
    }
}

/// The full-width pill: solid for the main action, pale for the others.
struct PillButtonStyle: ButtonStyle {
    var pale = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(pale ? Color.card : Color.fill, in: Capsule())
            .contentShape(Capsule())
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.75 : 1)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static var palePill: PillButtonStyle { PillButtonStyle(pale: true) }
}

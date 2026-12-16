import FocusCore
import SwiftUI

/// Which look is on. The "Lavenderise" switch makes everything lavender; off, each part of Focus has its own colour.
enum Theme {
    static let key = "lavenderise"
    /// The app group's defaults, so the blocked-app screen can read the choice too.
    nonisolated(unsafe) static let defaults = UserDefaults(suiteName: AppGroup.id) ?? .standard
    static var lavender: Bool { defaults.bool(forKey: key) }
}

/// The parts of Focus that have a colour of their own.
enum Feature {
    case focus, todos, gratitude, stretch, habit, review, week

    /// Light ink, dark ink, and the fill behind white text. All reach 4.5:1 on their cards.
    fileprivate var colors: (ink: (Int, Int), fill: Int) {
        switch self {
        case .focus: ((0x3730A3, 0xA5B4FC), 0x4F46E5)
        case .todos: ((0x166534, 0x86EFAC), 0x15803D)
        case .gratitude: ((0x9D174D, 0xF9A8D4), 0xBE185D)
        case .stretch: ((0x9A3412, 0xFDBA74), 0xC2410C)
        case .habit: ((0x0F766E, 0x5EEAD4), 0x0F766E)
        case .review: ((0x1D4ED8, 0x93C5FD), 0x1D4ED8)
        case .week: ((0x6D28D9, 0xC4B5FD), 0x6D28D9)
        }
    }
}

private func uiColor(_ hex: Int) -> UIColor {
    UIColor(
        red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1)
}

/// A colour that follows light and dark, and the Lavenderise switch (the asset catalog holds the lavender ones).
private func themed(_ lavenderName: String, light: Int, dark: Int) -> Color {
    Color(
        uiColor: UIColor { traits in
            if Theme.lavender, let named = UIColor(named: lavenderName) { return named.resolvedColor(with: traits) }
            return uiColor(traits.userInterfaceStyle == .dark ? dark : light)
        })
}

extension Color {
    static let card = themed("Card", light: 0xFFFFFF, dark: 0x1C2028)
    /// Behind white text.
    static let fill = themed("Fill", light: 0x4F46E5, dark: 0x4F46E5)
    static let backdrop = themed("Background", light: 0xF4F1EC, dark: 0x111318)
    /// Secondary text.
    static let muted = themed("Muted", light: 0x5A6472, dark: 0xA7B0BD)
    /// The tint of the whole app: buttons, selected tabs, links.
    static let appTint = themed("AccentColor", light: 0x3730A3, dark: 0xA5B4FC)

    /// A feature's colour for icons and labels, readable on cards.
    static func ink(_ feature: Feature) -> Color {
        let (ink, _) = feature.colors
        return themed("AccentColor", light: ink.0, dark: ink.1)
    }

    /// A feature's colour behind white text.
    static func fill(_ feature: Feature) -> Color {
        themed("Fill", light: feature.colors.fill, dark: feature.colors.fill)
    }

    /// For colours used in one place only, with light and dark values.
    static func adapting(light: Int, dark: Int) -> Color {
        Color(uiColor: UIColor { traits in uiColor(traits.userInterfaceStyle == .dark ? dark : light) })
    }
}

extension View {
    /// Fills the screen behind a view.
    func appBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                ZStack(alignment: .top) {
                    Color.backdrop
                    // A soft wash at the top, in the app's colour.
                    LinearGradient(
                        colors: [Color.appTint.opacity(Theme.lavender ? 0 : 0.10), .clear], startPoint: .top,
                        endPoint: .init(x: 0.5, y: 0.35)
                    )
                }
                .ignoresSafeArea()
            }
    }

    /// A rounded card, outlined in its feature's colour.
    func cardStyle(_ feature: Feature? = nil) -> some View {
        padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .stroke(feature.map { Color.ink($0).opacity(0.22) } ?? Color.muted.opacity(0.12), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }
}

/// The small label at the top of a feature's card.
struct FeatureTag: View {
    let title: String
    let symbol: String
    let feature: Feature

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.ink(feature))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.ink(feature).opacity(0.12), in: Capsule())
    }
}

/// The full-width pill: solid for the main action, pale for the others.
struct PillButtonStyle: ButtonStyle {
    var pale = false
    var feature: Feature?
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(background, in: Capsule())
            .contentShape(Capsule())
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.75 : 1)
    }

    private var background: Color {
        if pale { return feature.map { Color.ink($0).opacity(0.12) } ?? Color.card }
        return feature.map { Color.fill($0) } ?? Color.fill
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static var palePill: PillButtonStyle { PillButtonStyle(pale: true) }
    static func pill(_ feature: Feature) -> PillButtonStyle { PillButtonStyle(feature: feature) }
    static func palePill(_ feature: Feature) -> PillButtonStyle { PillButtonStyle(pale: true, feature: feature) }
}

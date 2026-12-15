import FocusCore
import Foundation
import ManagedSettings
import ManagedSettingsUI
import UIKit

/// What a blocked app shows instead of itself.
final class ShieldDataSource: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration { shield() }

    override func configuration(
        shielding application: Application, in category: ActivityCategory
    ) -> ShieldConfiguration { shield() }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { shield() }

    override func configuration(
        shielding webDomain: WebDomain, in category: ActivityCategory
    ) -> ShieldConfiguration { shield() }

    // The extension has no asset catalog, so the app's colours are repeated here.
    private static func colour(_ light: Int, _ dark: Int) -> UIColor {
        func make(_ hex: Int) -> UIColor {
            UIColor(
                red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return UIColor { traits in make(traits.userInterfaceStyle == .dark ? dark : light) }
    }

    /// The "Lavenderise" choice, shared by the app through the app group.
    private static var lavender: Bool { UserDefaults(suiteName: AppGroup.id)?.bool(forKey: "lavenderise") ?? false }
    private static var button: UIColor { lavender ? colour(0x8E50C2, 0x8E50C2) : colour(0x4F46E5, 0x4F46E5) }
    // The button colour is too dark to see on the dark backdrop.
    private static var iconColor: UIColor { lavender ? colour(0x8E50C2, 0xC89DEE) : colour(0x3730A3, 0xA5B4FC) }
    private static var muted: UIColor { lavender ? colour(0x4D3B6B, 0xB9A9D6) : colour(0x5A6472, 0xA7B0BD) }
    private static var backdrop: UIColor { lavender ? colour(0xDDC9F0, 0x1D1130) : colour(0xF4F1EC, 0x111318) }

    private func shield() -> ShieldConfiguration {
        // A block that outlived its session is lifted the next time it is seen.
        SharedBlock.liftIfOver()
        SharedTodo.sync(from: "blocked screen")
        SharedGratitude.sync(from: "blocked screen")
        SharedReview.sync(from: "blocked screen")
        let title: String
        let subtitle: String
        if let end = SharedBlock.sessionEnd, end > Date() {
            title = "Stay focused"
            let ends = "Focus session ends at \(end.formatted(date: .omitted, time: .shortened))."
            subtitle = SharedBlock.task.map { "\($0)\n\(ends)" } ?? ends
        } else if SharedTodo.isBlocking {
            title = "Plan your day"
            subtitle = "Write today's to-dos, then confirm in Focus."
        } else if SharedReview.isBlocking {
            title = "Review your to-dos"
            subtitle = "Open Focus, open today's page, then confirm you have reviewed it."
        } else if SharedGratitude.isBlocking {
            title = "One good thing first"
            subtitle = "Write one thing you're grateful for in Focus."
        } else {
            title = "Stay focused"
            subtitle = "This block has ended. Open this app again."
        }
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            backgroundColor: Self.backdrop,
            icon: UIImage(systemName: "timer")?.withTintColor(Self.iconColor, renderingMode: .alwaysOriginal),
            title: ShieldConfiguration.Label(text: title, color: .label),
            subtitle: ShieldConfiguration.Label(text: subtitle, color: Self.muted),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Return to Focus", color: .white),
            primaryButtonBackgroundColor: Self.button)
    }
}

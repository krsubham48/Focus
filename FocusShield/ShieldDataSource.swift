import FocusCore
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

    // The extension has no asset catalog, so the app's lavender is repeated here.
    private static let lavender = UIColor(red: 0x8E / 255, green: 0x50 / 255, blue: 0xC2 / 255, alpha: 1)
    // The button colour is too dark to see on the dark backdrop.
    private static let iconColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xC8 / 255, green: 0x9D / 255, blue: 0xEE / 255, alpha: 1)
            : lavender
    }
    private static let backdrop = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x1D / 255, green: 0x11 / 255, blue: 0x30 / 255, alpha: 1)
            : UIColor(red: 0xDD / 255, green: 0xC9 / 255, blue: 0xF0 / 255, alpha: 1)
    }

    private func shield() -> ShieldConfiguration {
        // A block that outlived its session is lifted the next time it is seen.
        SharedBlock.liftIfOver()
        let ends = SharedBlock.sessionEnd.map {
            "Focus session ends at \($0.formatted(date: .omitted, time: .shortened))."
        } ?? "Your focus session has ended. Open this app again."
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            backgroundColor: Self.backdrop,
            icon: UIImage(systemName: "timer")?.withTintColor(Self.iconColor, renderingMode: .alwaysOriginal),
            title: ShieldConfiguration.Label(text: "Stay focused", color: .label),
            subtitle: ShieldConfiguration.Label(text: ends, color: .secondaryLabel),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Return to Focus", color: .white),
            primaryButtonBackgroundColor: Self.lavender)
    }
}

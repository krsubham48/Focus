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

    // The extension has no asset catalog, so the app's lavender is repeated here.
    private static let lavender = UIColor(red: 0x8E / 255, green: 0x50 / 255, blue: 0xC2 / 255, alpha: 1)
    // The button colour is too dark to see on the dark backdrop.
    private static let iconColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xC8 / 255, green: 0x9D / 255, blue: 0xEE / 255, alpha: 1)
            : lavender
    }
    private static let muted = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xB9 / 255, green: 0xA9 / 255, blue: 0xD6 / 255, alpha: 1)
            : UIColor(red: 0x4D / 255, green: 0x3B / 255, blue: 0x6B / 255, alpha: 1)
    }
    private static let backdrop = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x1D / 255, green: 0x11 / 255, blue: 0x30 / 255, alpha: 1)
            : UIColor(red: 0xDD / 255, green: 0xC9 / 255, blue: 0xF0 / 255, alpha: 1)
    }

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
            primaryButtonBackgroundColor: Self.lavender)
    }
}

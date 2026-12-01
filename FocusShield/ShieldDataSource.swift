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

    private func shield() -> ShieldConfiguration {
        // A block that outlived its session is lifted the next time it is seen.
        SharedBlock.liftIfOver()
        let ends = SharedBlock.sessionEnd.map {
            "Focus session ends at \($0.formatted(date: .omitted, time: .shortened))."
        } ?? "Your focus session has ended. Open this app again."
        return ShieldConfiguration(
            backgroundBlurStyle: .systemMaterial,
            icon: UIImage(systemName: "timer"),
            title: ShieldConfiguration.Label(text: "Stay focused", color: .label),
            subtitle: ShieldConfiguration.Label(text: ends, color: .secondaryLabel),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Return to Focus", color: .white),
            primaryButtonBackgroundColor: .systemTeal)
    }
}

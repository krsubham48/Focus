import ManagedSettings

/// The blocked screen has one button, and it never unblocks.
final class ShieldActions: ShieldActionDelegate {
    override func handle(
        action: ShieldAction, for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) { completionHandler(response(to: action)) }

    override func handle(
        action: ShieldAction, for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) { completionHandler(response(to: action)) }

    override func handle(
        action: ShieldAction, for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) { completionHandler(response(to: action)) }

    private func response(to action: ShieldAction) -> ShieldActionResponse {
        action == .primaryButtonPressed ? .openParentalControlsApp : .none
    }
}

import FocusCore
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // Created now so it already knows about calls the first time the user leaves.
        _ = AppEnvironment.watcher
        return true
    }

    /// With Focus on screen, its own notifications would only repeat what the screen says.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        notification.request.identifier.hasPrefix("focus.") ? [] : [.banner]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let info = response.notification.request.content.userInfo
        guard response.actionIdentifier == UserNotifier.startAction, let task = info["task"] as? String,
            let minutes = info["minutes"] as? Int
        else { return }
        let delivered = response.notification.date
        await MainActor.run {
            guard DayReminders.mayStart(deliveredAt: delivered, now: Date(), calendar: .current) else { return }
            // Refused by the model if a session is already running.
            try? AppEnvironment.model.start(minutes: minutes, task: task)
        }
    }
}

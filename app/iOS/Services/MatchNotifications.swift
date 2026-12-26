import SwiftUI
import UserNotifications

/// Local alerts while active; remote alerts while suspended. Both respect event preferences.
@MainActor
final class MatchNotifications: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = MatchNotifications()
    /// Turned off for this app in the iPhone's own Settings.
    @Published private(set) var isBlocked = false
    var isForeground = false
    private let center = UNUserNotificationCenter.current()

    func configure() { center.delegate = self }

    func refreshPermission() async {
        let blocked = await center.notificationSettings().authorizationStatus == .denied
        if isBlocked != blocked { isBlocked = blocked }
    }

    func enable() async {
        do {
            let allowed = try await center.requestAuthorization(options: [.alert, .sound])
            AppDefaults.shared.set(allowed, forKey: "mobileMatchAlerts")
            AppAnalytics.alertPermission(allowed: allowed)
            AppAnalytics.settingChanged(.matchAlerts, enabled: allowed)
            PushRegistration.shared.start()
            PushRegistration.shared.requestSync()
            await refreshPermission()
        } catch {
            AppLog.error(.app, "notification_permission_failed", error: error)
        }
    }

    func post(_ alert: MatchAlert) {
        guard isForeground, AppDefaults.shared.bool(forKey: "mobileMatchAlerts") else { return }
        Task {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional,
                  isForeground, AppDefaults.shared.bool(forKey: "mobileMatchAlerts") else { return }
            let content = UNMutableNotificationContent()
            let moment = alert.moment
            content.title = [moment.title, alert.match.side(moment.side)?.name].compactMap { $0 }.joined(separator: " · ")
            content.subtitle = alert.summary
            content.body = [moment.at, moment.detail].compactMap { $0 }.joined(separator: " · ")
            content.sound = .default
            content.threadIdentifier = "match-\(alert.match.id)"
            content.userInfo = ["matchId": alert.match.id]
            do {
                try await center.add(UNNotificationRequest(identifier: alert.id, content: content, trigger: nil))
                AppAnalytics.eventShown(type: alert.key, presentation: "notification")
            } catch {
                AppLog.error(.app, "local_match_notification_failed", error: error)
            }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let remote = notification.request.trigger is UNPushNotificationTrigger
        Task { @MainActor in
            // Polling owns foreground alerts, so a matching server push must not double-alert.
            if remote { completionHandler([]); return }
            completionHandler(AppDefaults.shared.bool(forKey: "mobileMatchAlerts") ? [.banner, .list, .sound] : [])
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void) {
        let matchId = response.notification.request.content.userInfo["matchId"] as? Int
        let pushed = response.notification.request.trigger is UNPushNotificationTrigger
        Task { @MainActor in
            AppAnalytics.alertOpened(source: pushed ? "push" : "local")
            MobileRouter.shared.open(matchId: matchId)
            completionHandler()
        }
    }
}

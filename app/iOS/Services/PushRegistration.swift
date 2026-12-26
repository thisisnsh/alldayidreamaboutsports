import ActivityKit
import Security
import SwiftUI
import UIKit
import UserNotifications

final class MobileAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in PushRegistration.shared.setDeviceToken(deviceToken) }
    }
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Task { @MainActor in PushRegistration.shared.registrationFailed() }
    }
}

/// Tells our server what to send this phone while the app isn't open. Only copies
/// from TestFlight or the App Store can register: it takes the same pass as the scores.
@MainActor
final class PushRegistration {
    static let shared = PushRegistration()
    private var tokens: [String: String] = [:]
    private var tokenTasks: [String: Task<Void, Never>] = [:]
    private var syncTask: Task<Void, Never>?
    private var lastBody: Data?
    private var lastSync = Date.distantPast
    private var notBefore = Date.distantPast
    private var sending = false
    private var deviceToken: String? {
        get { AppDefaults.shared.string(forKey: "mobileDevicePushToken") }
        set { AppDefaults.shared.set(newValue, forKey: "mobileDevicePushToken") }
    }
    static var isConfigured: Bool { AppEnvironment.passBase != nil }

    func start() {
        guard Self.isConfigured else { return }
        UIApplication.shared.registerForRemoteNotifications()
        restoreActivities()
        requestSync()
    }
    func setDeviceToken(_ data: Data) {
        deviceToken = data.map { String(format: "%02x", $0) }.joined()
        requestSync()
    }
    func registrationFailed() {
        AppLog.error(.app, "push_token_failed")
    }
    func restoreActivities() {
        for activity in Activity<ScoreActivityAttributes>.activities where activity.activityState == .active || activity.activityState == .stale {
            observe(activity)
        }
    }
    func observe(_ activity: Activity<ScoreActivityAttributes>) {
        guard Self.isConfigured else { return }
        if let token = activity.pushToken { tokens[activity.id] = token.map { String(format: "%02x", $0) }.joined() }
        guard tokenTasks[activity.id] == nil else { return }
        tokenTasks[activity.id] = Task { [weak self] in
            for await data in activity.pushTokenUpdates {
                guard !Task.isCancelled else { return }
                self?.tokens[activity.id] = data.map { String(format: "%02x", $0) }.joined()
                self?.requestSync()
            }
        }
        requestSync()
    }
    func removeActivity(_ id: String) {
        tokens[id] = nil
        tokenTasks.removeValue(forKey: id)?.cancel()
        requestSync()
    }
    func requestSync() {
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            await self?.synchronize()
        }
    }
    /// Leaving the app: the last changes have to go out before iOS suspends it.
    func syncBeforeSuspending() {
        syncTask?.cancel()
        notBefore = .distantPast
        let end = Self.stayAwake()
        syncTask = Task { [weak self] in
            await self?.synchronize()
            end()
        }
    }
    /// Asks iOS for a few more seconds. Call what it returns when done.
    private static func stayAwake() -> @MainActor () -> Void {
        var id = UIBackgroundTaskIdentifier.invalid
        let end = { @MainActor in
            if id != .invalid { UIApplication.shared.endBackgroundTask(id) }
            id = .invalid
        }
        id = UIApplication.shared.beginBackgroundTask(withName: "Register alerts") { MainActor.assumeIsolated { end() } }
        return end
    }
    func synchronize() async {
        guard !DemoMode.isActive, let base = AppEnvironment.passBase, !sending,
              Date() >= notBefore else { return }
        let session = AppSession.shared
        let permission = await UNUserNotificationCenter.current().notificationSettings()
        let allowed = permission.authorizationStatus == .authorized || permission.authorizationStatus == .provisional
        let activities = Activity<ScoreActivityAttributes>.activities.filter {
            ($0.activityState == .active || $0.activityState == .stale) && tokens[$0.id] != nil
        }.sorted { $0.id < $1.id }.prefix(8).map {
            ["id": $0.id, "matchId": $0.attributes.matchId, "token": tokens[$0.id]!] as [String: Any]
        }
        let alerts = allowed && AppDefaults.shared.bool(forKey: "mobileMatchAlerts")
        // Someone who never wanted alerts or a pinned score has nothing to tell.
        let wanted = alerts || !activities.isEmpty
        guard wanted || AppDefaults.shared.bool(forKey: Self.registeredKey) else { return }
        let body: [String: Any] = [
            "deviceToken": alerts ? (deviceToken as Any? ?? NSNull()) : NSNull(),
            "teamIds": alerts ? Array(session.followedIds.sorted().prefix(Self.maxFollowed)) : [],
            "eventTypes": alerts ? enabledEvents(session) : [],
            "alertsEnabled": alerts,
            "activities": activities,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys]) else { return }
        guard data != lastBody || Date().timeIntervalSince(lastSync) > 3600 else { return }
        // Fetched in the background when there is none yet; the next round has it.
        guard let pass = ScorePasses.shared.current() else { return }
        sending = true; notBefore = Date().addingTimeInterval(5)
        let end = Self.stayAwake()
        defer { sending = false; end() }
        do {
            var request = URLRequest(url: base.appending(path: "v1/alerts"))
            request.httpMethod = "PUT"; request.httpBody = data
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(try installationSecret())", forHTTPHeaderField: "Authorization")
            request.setValue(pass, forHTTPHeaderField: ScorePass.header)
            let hosts: Set<String> = [base.host!.lowercased()]
            var (responseData, response) = try await RemoteData.load(request, maxBytes: 8192, hosts: hosts)
            if (response as? HTTPURLResponse)?.statusCode == 403, let next = await ScorePasses.shared.replacement(for: pass) {
                request.setValue(next, forHTTPHeaderField: ScorePass.header)
                (responseData, response) = try await RemoteData.load(request, maxBytes: 8192, hosts: hosts)
            }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            struct Reply: Decodable { let registered: Bool }
            let reply = try JSONDecoder().decode(Reply.self, from: responseData)
            guard reply.registered else { throw URLError(.badServerResponse) }
            lastBody = data; lastSync = Date()
            if wanted, !AppDefaults.shared.bool(forKey: Self.registeredKey) { AppAnalytics.alertsRegistered() }
            AppDefaults.shared.set(wanted, forKey: Self.registeredKey)
        } catch {
            notBefore = Date().addingTimeInterval(60)
            AppLog.error(.app, "push_registration_failed", error: error) // Never log tokens or the pass.
        }
    }
    /// The server may still know this phone.
    private static let registeredKey = "mobileAlertsRegistered"
    /// The service's own limit.
    private static let maxFollowed = 1000

    /// Every kind of moment to hear about, in the sports followed:
    /// "football.goal", "cricket.wicket".
    private func enabledEvents(_ session: AppSession) -> [String] {
        session.followedSports.flatMap { sport in
            sport.events.filter { session.prefs.settings.alerts(on: $0, in: sport.id) }.map { "\(sport.id).\($0.type)" }
        }.sorted()
    }
    private func installationSecret() throws -> String {
        // Made up on this phone and kept in its Keychain. The server stores only a hash of it.
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "sports-push", kSecAttrAccount as String: "installation"]
        var item: CFTypeRef?
        let result = SecItemCopyMatching(query.merging([kSecReturnData as String: true]) { _, new in new } as CFDictionary, &item)
        if result == errSecSuccess, let data = item as? Data, let text = String(data: data, encoding: .utf8) { return text }
        guard result == errSecItemNotFound else { throw URLError(.userAuthenticationRequired) }
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { throw URLError(.unknown) }
        let value = bytes.map { String(format: "%02x", $0) }.joined()
        let fields: [String: Any] = [kSecValueData as String: Data(value.utf8),
                                    kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        guard SecItemAdd(query.merging(fields) { _, new in new } as CFDictionary, nil) == errSecSuccess else { throw URLError(.cannotCreateFile) }
        return value
    }
}

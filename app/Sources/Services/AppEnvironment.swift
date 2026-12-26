import Foundation
#if os(iOS)
import UIKit
#endif

enum AppEnvironment {
    static let scoresBase = configuredURL("ScoresBaseURL")
    /// Where to get a pass for the score files. None in a build that sets no address.
    static let passBase: URL? = (Bundle.main.object(forInfoDictionaryKey: "PassBaseURL") as? String)
        .flatMap(URL.init(string:)).flatMap { RemoteData.permits($0, hosts: [$0.host?.lowercased() ?? ""]) ? $0 : nil }
    static let supportEmail = "hello@thisisnsh.com"

    static var buildNumber: Int {
        Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1") ?? 1
    }

    /// Marketing version (CFBundleShortVersionString), e.g. "1.2.0".
    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    /// Analytics/reporting version, e.g. "1.2.0.42".
    static var fullAppVersion: String {
        "\(appVersion).\(buildNumber)"
    }

    /// "mac", "iphone" or "ipad".
    @MainActor static var platform: String {
        #if os(macOS)
        "mac"
        #else
        UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        #endif
    }

    /// Build configuration name, derived from compile-time flags.
    static var profileName: String {
        #if DEBUG
        return "Debug"
        #else
        return "Release"
        #endif
    }

    private static func configuredURL(_ key: String) -> URL {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              let url = URL(string: value),
              url.scheme == "https", url.host != nil,
              url.user == nil, url.password == nil,
              url.port == nil || url.port == 443 else {
            fatalError("Missing or invalid \(key) build setting")
        }
        return url
    }
}

/// Whether a Firebase config plist is bundled. Gates Analytics + Crashlytics
/// (Debug builds have none).
enum FirebaseConfigured {
    static var isConfigured: Bool {
        Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }
}

/// Where the app keeps its preferences.
enum AppDefaults {
    static let shared: UserDefaults = .standard
}

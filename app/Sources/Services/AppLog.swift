import FirebaseCrashlytics
import Foundation
import OSLog

enum AppLog {
    enum Category: String {
        case app
        case cdn
        case catalog
        case fixtures
        case prefs
    }

    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.thisisnsh.alldaysports"

    static func debug(_ category: Category, _ message: String) {
        write(.debug, category: category, message: message)
    }

    static func info(_ category: Category, _ message: String) {
        write(.info, category: category, message: message)
    }

    static func error(_ category: Category, _ message: String, error: Error? = nil) {
        // The local os_log line keeps the full description — it never leaves
        // the user's Mac.
        let detail = error.map { "\(message) error=\($0.localizedDescription)" } ?? message
        write(.error, category: category, message: detail)
        // Non-fatals go up as well, because a non-fatal is exactly the signal a shipped app otherwise lacks. What
        // goes up is SCRUBBED: `localizedDescription` can carry the failing URL,
        // and the coarse label is enough to tell a 404 from a timeout.
        guard FirebaseConfigured.isConfigured else { return }
        let scrubbed = error.map { "\(message) error=\(errorLabel($0))" } ?? message
        let nsError = NSError(
            // Crashlytics puts errors with the same domain and code in one pile.
            domain: "\(category.rawValue).\(message.prefix { $0 != " " })",
            code: 1,
            userInfo: [
                NSLocalizedDescriptionKey: scrubbed,
                "category": category.rawValue,
            ]
        )
        Crashlytics.crashlytics().record(error: nsError)
    }

    /// A coarse, non-identifying label for an error — the ONLY form in which an
    /// error may leave the machine, whether as a Crashlytics non-fatal above or
    /// an analytics parameter (`AppAnalytics`). Never `localizedDescription`.
    static func errorLabel(_ error: Error) -> String {
        if case ScoresError.notFound = error { return "http_404" }
        if case ScoresError.notModified = error { return "http_304" }
        if let urlError = error as? URLError { return "url_\(urlError.code.rawValue)" }
        if error is DecodingError { return "decode" }
        // Apple's own name and number for it. Neither says anything about the person.
        let system = error as NSError
        return "\(system.domain)_\(system.code)"
    }

    /// One line in the Crashlytics breadcrumb trail, so a crash report carries
    /// the last few things the user did. Only analytics event names go here, not
    /// every log line: a verbose trail must not leave users' machines.
    static func breadcrumb(_ line: String) {
        guard FirebaseConfigured.isConfigured else { return }
        Crashlytics.crashlytics().log(line)
    }

    /// Crash reporting is on wherever Firebase is: in Release.
    @MainActor static func configureFirebaseCollection() {
        guard FirebaseConfigured.isConfigured else { return }
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
        Crashlytics.crashlytics().setCustomValue(AppEnvironment.platform, forKey: "platform")
        info(.app, "firebase_log_collection enabled build=\(AppEnvironment.profileName)")
    }

    private static func write(_ level: OSLogType, category: Category, message: String) {
        let line = "level=\(level.label) category=\(category.rawValue) \(message)"
        Logger(subsystem: subsystem, category: category.rawValue).log(level: level, "\(line, privacy: .public)")
    }
}

extension Duration {
    var milliseconds: Int64 {
        let components = self.components
        return components.seconds * 1_000 + Int64(components.attoseconds / 1_000_000_000_000_000)
    }
}

private extension OSLogType {
    var label: String {
        switch self {
        case .debug: "debug"
        case .info: "info"
        case .error, .fault: "error"
        default: "default"
        }
    }
}

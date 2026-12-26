#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Pre-filled support emails, so users without a GitHub account can still
/// report. Build + OS go in the body so reports arrive with the version
/// already attached.
@MainActor
enum Feedback {
    static func reportBug() {
        AppAnalytics.bugReported()
        open(supportMail(subject: "Bug report — All Day I Dream About Sports"))
    }

    static func requestFeature() {
        AppAnalytics.featureRequested()
        open(supportMail(subject: "Feature request — All Day I Dream About Sports"))
    }

    private static func open(_ url: URL) {
        #if os(macOS)
        NSWorkspace.shared.open(url)
        #else
        UIApplication.shared.open(url)
        #endif
    }

    private static func supportMail(subject: String) -> URL {
        #if os(macOS)
        let system = "macOS"
        #else
        let system = UIDevice.current.systemName
        #endif
        let body = """


        ———
        \(AppEnvironment.profileName) \(AppEnvironment.appVersion) (Build \(AppEnvironment.buildNumber))
        \(system) \(ProcessInfo.processInfo.operatingSystemVersionString)
        """
        func encode(_ s: String) -> String {
            s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s
        }
        return URL(string: "mailto:\(AppEnvironment.supportEmail)?subject=\(encode(subject))&body=\(encode(body))")!
    }
}

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Icon names come from the catalog, and an older system may not have a newer
/// symbol: it would draw nothing at all.
@MainActor
enum Symbol {
    private static var known: [String: Bool] = [:]

    static func safe(_ name: String, fallback: String = "sportscourt.fill") -> String {
        if let exists = known[name] { return exists ? name : fallback }
        #if os(macOS)
        let exists = NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        #else
        let exists = UIImage(systemName: name) != nil
        #endif
        known[name] = exists
        return exists ? name : fallback
    }
}

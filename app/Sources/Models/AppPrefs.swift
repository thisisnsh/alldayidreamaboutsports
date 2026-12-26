import Foundation

struct AppPrefs: Equatable {
    /// Teams, players and competitions followed, in the order they were picked.
    var followedIds: [Int]
    var settings: PrefSettings

    static var empty: AppPrefs {
        AppPrefs(followedIds: [], settings: PrefSettings())
    }
}

struct PrefSettings: Codable, Equatable {
    var launchAtLogin: Bool?
    /// Light, dark or whatever the system is.
    var theme: ThemeChoice?
    /// nil = glass where the system has it, plain where it doesn't; see `Look`.
    var colorTheme: ColorTheme?
    /// Live matches take the colors of both badges, in any theme. nil = on.
    var teamColors: Bool?
    /// How much to alert on, in every sport: 1 big moments, 2 key moments,
    /// 3 everything. nil = 2.
    var alertLevel: Int?
    /// Event types switched on or off by hand, as "football.yellow". Only
    /// what differs from the level is kept.
    var alertChoices: [String: Bool]?
    /// Confetti when a followed team scores or wins (its badge + paper from
    /// the bottom corners). Off = just the notch pill, like every other event.
    /// The key keeps its old "center" name so saved prefs carry over.
    var goalCenter: Bool?
    /// Size of pinned score capsules (fonts + logos). nil = medium.
    var capsuleSize: CapsuleSize?
    /// Size of the notch-drop event pills (fonts + padding). nil = medium.
    var notchDropSize: CapsuleSize?
    /// How long each set of notch alerts stays down. nil = medium.
    var alertDuration: OverlayDuration?
    /// How long confetti keeps bursting. nil = medium.
    var confettiDuration: OverlayDuration?
}

enum ThemeChoice: String, CaseIterable, Codable {
    case system, light, dark

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

/// How big pinned scores and notch alerts draw. Scales every font and logo in
/// them (see `CapsuleMetrics` in `Mac/Overlay/PinnedCapsule.swift`).
enum CapsuleSize: String, CaseIterable, Codable {
    case small, medium, large

    var label: String {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        }
    }
}

/// What the app is made of: glass, or one solid color. The colors themselves
/// are in `Look.swift`.
enum ColorTheme: String, CaseIterable, Codable {
    case glass
    /// Black or white, and nothing else.
    case plain
    case midnight, sunset, pitch, floodlight

    var label: String {
        switch self {
        case .glass: "Glass"
        case .plain: "Plain"
        case .midnight: "Midnight"
        case .sunset: "Sunset"
        case .pitch: "Pitch"
        case .floodlight: "Floodlight"
        }
    }
}

/// How long an overlay stays on screen: notch alerts and confetti each
/// get their own.
enum OverlayDuration: String, CaseIterable, Codable {
    case short, medium, long

    var label: String {
        switch self {
        case .short: "Short"
        case .medium: "Medium"
        case .long: "Long"
        }
    }

    /// Seconds a set of notch alerts stays down once the last one lands.
    var alertHoldSeconds: TimeInterval {
        switch self {
        case .short: 3
        case .medium: 5
        case .long: 7
        }
    }

    /// Confetti bursts per celebration, a couple of seconds apart. One burst is a
    /// single physical throw, so longer confetti means more throws, not
    /// slower ones. With the wave gap the shower runs about 3/5/7 seconds.
    var confettiWaves: Int {
        switch self {
        case .short: 1
        case .medium: 2
        case .long: 3
        }
    }
}


/// One-tap alert levels. Every event type in every sport has a level, so a
/// preset covers sports the user hasn't picked yet too.
enum AlertPreset: Int, CaseIterable {
    case bigMoments = 1, keyMoments, everything

    var label: String {
        switch self {
        case .bigMoments: "Big moments"
        case .keyMoments: "Key moments"
        case .everything: "Everything"
        }
    }

    var summary: String {
        switch self {
        case .bigMoments: "Goals, tries, touchdowns, wickets, sets and final results."
        case .keyMoments: "Big moments, plus starts, half-times, red cards and overtime."
        case .everything: "Every event, including yellow cards, substitutions and quarter ends."
        }
    }

    func apply(to settings: inout PrefSettings) {
        settings.alertLevel = rawValue
        settings.alertChoices = nil
    }

    /// nil when single events have been switched by hand: "Custom".
    static func matching(_ settings: PrefSettings) -> AlertPreset? {
        settings.alertChoices?.isEmpty ?? true ? AlertPreset(rawValue: settings.level) : nil
    }
}

extension PrefSettings {
    var level: Int { min(max(alertLevel ?? AlertPreset.keyMoments.rawValue, 1), 3) }

    func alerts(on event: EventType, in sport: String) -> Bool {
        alertChoices?["\(sport).\(event.type)"] ?? (event.level <= level)
    }

    mutating func setAlerts(_ on: Bool, for event: EventType, in sport: String) {
        var choices = alertChoices ?? [:]
        choices["\(sport).\(event.type)"] = on == (event.level <= level) ? nil : on
        alertChoices = choices.isEmpty ? nil : choices
    }
}

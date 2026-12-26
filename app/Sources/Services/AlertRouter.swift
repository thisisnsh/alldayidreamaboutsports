import SwiftUI

/// Decides what each new moment in a followed match becomes: a notch pill
/// (with confetti when a followed team scores or wins), a notification on
/// iPhone, or nothing if the user has switched that kind off. The pill IS the
/// notification. Pills queue, so simultaneous matches never overlap.
@MainActor
final class AlertRouter {
    static let shared = AlertRouter()

    func route(_ alert: MatchAlert) {
        // A score taken back stops its celebration even when "Goal
        // disallowed" itself is switched off.
        #if os(macOS)
        if alert.moment.type == "undone" {
            OverlayManager.shared.cancelCelebration(matchId: alert.match.id, side: alert.moment.side)
        }
        // Counted before the mute check: the team still scored.
        if alert.celebrates { ReviewPrompt.recordCelebration(alert) }
        #endif

        let settings = AppSession.shared.prefs.settings
        #if os(macOS)
        guard settings.matchAlerts ?? true else {
            AppLog.info(.fixtures, "alert_muted id=\(alert.id) all=off")
            AppAnalytics.eventDropped(reason: "alerts_off", type: alert.key)
            return
        }
        #endif
        guard settings.alerts(on: alert.event, in: alert.match.sport) else {
            AppLog.info(.fixtures, "alert_muted id=\(alert.id) type=\(alert.key)")
            AppAnalytics.eventDropped(reason: "event_disabled", type: alert.key)
            return
        }

        #if os(macOS)
        let celebrates = alert.celebrates && (settings.goalCenter ?? true)
        AppLog.info(.fixtures, "alert_shown id=\(alert.id) type=\(alert.key) celebrates=\(celebrates)")
        AppAnalytics.eventShown(type: alert.key, presentation: celebrates ? "celebration" : "pill")
        OverlayManager.shared.submit(alert)
        #elseif os(iOS)
        MatchNotifications.shared.post(alert)
        #endif
    }
}

// MARK: - Appearance

extension Color {
    /// The colors the catalog can name.
    init(eventColor name: String) {
        switch name {
        case "green": self = .green
        case "red": self = .red
        case "yellow": self = .yellow
        case "purple": self = .purple
        case "orange": self = .orange
        case "blue": self = .blue
        default: self = .primary
        }
    }
}

/// One inline piece of a pill line: plain text or a team logo.
enum PillSegment {
    case text(String, bold: Bool = false)
    case logo(url: String)
}

// Every pill follows one grammar so the eye can learn it:
//   [icon] [67′] Label — <bold detail> [team logo]
//   MCI 2 – 1 ARS
extension MatchAlert {
    /// Names fit; a whole sentence about a play doesn't.
    private static let detailLimit = 46

    var pillTitle: [PillSegment] {
        let at = moment.at.map { "\($0) " } ?? ""
        let side = match.side(moment.side)
        var segments: [PillSegment] = [.text("\(at)\(moment.title)")]
        if let detail = moment.detail ?? side?.short {
            // The dash is its own segment so the gap is the same on both sides.
            segments += [.text(" — "), .text(detail.clipped(to: Self.detailLimit), bold: true)]
        }
        if let logo = side?.logo { segments += [.text(" "), .logo(url: logo)] }
        return segments
    }

    /// The match it's about. A start has no score to show yet.
    var summary: String {
        guard moment.type == "start", match.layout == .versus else { return match.summary(at: moment) }
        return "\(match.sides[0].short) vs \(match.sides[1].short)"
    }

    @MainActor var icon: String { Symbol.safe(event.icon) }
    var color: Color { Color(eventColor: event.color) }
}

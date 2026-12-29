import SwiftUI

// The pieces of a match that every surface shares: the menu, the pinned score,
// and the iPhone app. Each passes its own font size.

// MARK: - Clock

/// The right edge of a match is always about time: the clock while it's on,
/// the start time before, the result's label after.
struct MatchClock: View {
    let match: Match
    var fontSize: CGFloat = 12
    /// Tight spots just grey the dot when scores stop coming, instead of
    /// saying so, and keep the rest short.
    var compact = false
    @EnvironmentObject private var session: AppSession

    var body: some View {
        // Whether scores are current depends on the time, not only on data.
        TimelineView(.periodic(from: .now, by: 10)) { context in
            content(at: context.date)
                .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func content(at now: Date) -> some View {
        switch match.status {
        case .live, .break:
            let status = session.liveStatus(of: match, at: now)
            if status == .delayed, !compact {
                Label("Updates delayed", systemImage: "wifi.exclamationmark").foregroundStyle(.secondary)
            } else {
                let current = status == .current
                // The dot says live. The words stay readable on any color.
                HStack(spacing: 5) {
                    Circle().fill(!current ? Color.secondary : match.status == .break ? .yellow : .live)
                        .frame(width: 6, height: 6).accessibilityHidden(true)
                    Text(match.statusText ?? "Live").foregroundStyle(current ? .primary : .secondary)
                }
            }
        case .finished:
            Text(match.statusText ?? "Final").foregroundStyle(.secondary)
        case .off:
            Text(match.statusText ?? "Called off").foregroundStyle(.secondary)
        case .scheduled:
            if !match.timeConfirmed {
                Text(compact ? "Time TBC" : "Time to be confirmed").foregroundStyle(.secondary)
                    .accessibilityLabel("Time to be confirmed")
            } else if match.startsAt <= now {
                Text("Awaiting update").foregroundStyle(.secondary)
            } else {
                Text(match.startsAt, style: .time).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Badge

/// A side's badge. A player without one shows as a person, not a shield.
struct SideLogo: View {
    let side: Match.Side
    let sport: String
    let size: CGFloat
    @EnvironmentObject private var session: AppSession

    var body: some View {
        CachedTeamLogo(url: side.logo, size: size, fallbackSymbol: Self.fallback(session.catalog.sport(sport)))
    }

    static func fallback(_ sport: Sport?) -> String {
        sport?.follow ?? "teams" == "teams" ? "shield.lefthalf.filled" : "person.crop.circle.fill"
    }
}

/// The competition, with its sport's icon: "⚽ Premier League".
struct SportLabel: View {
    let match: Match
    let text: String
    var fontSize: CGFloat = 12
    @EnvironmentObject private var session: AppSession

    var body: some View {
        HStack(spacing: 4) {
            if let sport = session.catalog.sport(match.sport) {
                Image(systemName: Symbol.safe(sport.icon)).font(.system(size: fontSize - 3)).accessibilityLabel(sport.name)
            }
            Text(text).font(.system(size: fontSize)).lineLimit(1)
        }
        .foregroundStyle(.secondary)
    }
}

// MARK: - Scoreboard

/// Two sides with the score between them: the opened-up match.
struct MatchScoreboard: View {
    let match: Match
    let badge: CGFloat
    let name: CGFloat
    let score: CGFloat
    var spacing: CGFloat = 6
    /// Give a score like "110 – 107" or "287 – 246/5" a line of its own. At
    /// the iPhone's size it doesn't fit between the badges.
    var longScoresBelow = false
    /// The most characters that do fit there.
    var longScore = 7
    /// What tapping a side does, where it does anything.
    var openTeam: (Match.Side) -> (() -> Void)? = { _ in nil }
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Group {
            if longScoresBelow, match.scoreline.count > longScore || textSize.isAccessibilitySize {
                VStack(spacing: spacing) {
                    HStack {
                        side(0).frame(maxWidth: .infinity)
                        side(1).frame(maxWidth: .infinity)
                    }
                    scoreline
                }
            } else {
                HStack(spacing: 8) {
                    side(0)
                    scoreline
                    side(1)
                }
            }
        }
        .accessibilityElement(children: opensTeams ? .contain : .combine)
    }

    private var opensTeams: Bool { match.sides.contains { openTeam($0) != nil } }

    private var scoreline: some View {
        Text(match.scoreline)
            .font(.system(size: score, weight: .bold, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(.spring, value: match.scoreline)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func side(_ index: Int) -> some View {
        if let open = openTeam(match.sides[index]) {
            Button(action: open) { badgeAndName(index).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the team")
        } else {
            badgeAndName(index)
        }
    }

    private func badgeAndName(_ index: Int) -> some View {
        let side = match.sides[index]
        return VStack(spacing: spacing) {
            SideLogo(side: side, sport: match.sport, size: badge)
            Text(side.name)
                .font(.system(size: name, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if match.status == .scheduled, let rank = side.rank {
                Text(ordinal(rank)).font(.system(size: name - 2, design: .rounded)).foregroundStyle(.secondary)
                    .padding(.top, 2 - spacing)
            }
        }
        // Narrower on a small screen, rather than pushing the score out.
        .frame(idealWidth: max(badge * 1.5, name * 6.8), maxWidth: max(badge * 1.5, name * 6.8))
        // The side that's behind reads quieter.
        .opacity(match.isBehind(index) ? 0.75 : 1)
    }
}

extension Match {
    /// Overs, sets, penalties: "IND 45.0/50 ov, target 288".
    var detailLine: String? {
        guard layout == .versus else { return nil }
        let details = sides.compactMap { side in side.detail.map { "\(side.short) \($0)" } }
        return details.isEmpty ? nil : details.joined(separator: " · ")
    }
}

// MARK: - Timeline

/// One line of a match's story: "67′ [badge] [icon] Goal  Haaland  2–1".
struct TimelineRow: Identifiable {
    let id: String
    let at: String
    let icon: String
    let color: Color
    let label: String
    let detail: String?
    let score: String?
    let side: Match.Side?
    let struck: Bool
}

extension AppSession {
    /// What happened in a match, oldest first. Kinds of moment that only make
    /// sense as an alert (a kick-off, the result itself) are left out, and so
    /// are wickets the overs and the scorecard already show.
    func timeline(for match: Match) -> [TimelineRow] {
        guard let sport = catalog.sport(match.sport) else { return [] }
        return match.moments.compactMap { moment in
            guard let event = sport.event(moment.type), event.history else { return nil }
            if moment.type == "wicket", match.cricket != nil { return nil }
            return TimelineRow(
                id: moment.id, at: moment.at ?? "", icon: Symbol.safe(event.icon), color: Color(eventColor: event.color),
                label: moment.title, detail: moment.detail, score: moment.score, side: match.side(moment.side), struck: moment.struck
            )
        }
    }
}

struct TimelineList: View {
    let rows: [TimelineRow]
    let sport: String
    let fontSize: CGFloat
    var spacing: CGFloat = 4
    /// Where the view sizes itself to its content (a pinned score), long text
    /// has to stop somewhere.
    var maxDetailWidth: CGFloat?

    var body: some View {
        // One width for the whole time column, set by its widest entry, so the
        // icons and labels line up.
        let widest = rows.map(\.at).max { $0.count < $1.count } ?? ""
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(rows) { line($0, widest: widest) }
        }
    }

    private func line(_ row: TimelineRow, widest: String) -> some View {
        HStack(spacing: 6) {
            if !widest.isEmpty {
                time(widest).hidden().overlay(alignment: .trailing) { time(row.at).foregroundStyle(.secondary) }
            }
            if let side = row.side {
                SideLogo(side: side, sport: sport, size: fontSize + 2)
            } else {
                Color.clear.frame(width: fontSize + 2, height: fontSize + 2)
            }
            Image(systemName: row.icon)
                .font(.system(size: fontSize - 1, weight: .semibold))
                .foregroundStyle(row.struck ? Color.secondary : row.color)
                .frame(width: fontSize + 4)
                .accessibilityHidden(true)
            Text(row.label)
                .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                .strikethrough(row.struck)
                .foregroundStyle(row.struck ? Color.secondary : .primary)
                .fixedSize()
            if let detail = row.detail {
                Text(detail)
                    .font(.system(size: fontSize, design: .rounded))
                    .foregroundStyle(.secondary)
                    .strikethrough(row.struck)
                    .truncationMode(.tail)
                    .frame(maxWidth: maxDetailWidth, alignment: .leading)
                    .help(detail)
            }
            Spacer(minLength: 0)
            if let score = row.score, !row.struck {
                Text(score)
                    .font(.system(size: fontSize, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func time(_ text: String) -> some View {
        Text(text).font(.system(size: fontSize, weight: .semibold, design: .rounded)).monospacedDigit().fixedSize()
    }
}

// MARK: - Leaderboard

/// The top of a race or a golf tournament.
struct Leaderboard: View {
    let match: Match
    let limit: Int
    let fontSize: CGFloat
    var spacing: CGFloat = 4
    var maxNameWidth: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(match.sides.prefix(limit).enumerated()), id: \.offset) { index, side in
                HStack(spacing: 8) {
                    // Two digits wide, so names line up past ninth.
                    Text("00").hidden().overlay(alignment: .trailing) {
                        Text("\(side.position ?? index + 1)").foregroundStyle(.secondary)
                    }
                    .fixedSize()
                    Text(side.name).fontWeight(side.position == 1 ? .bold : .medium)
                        .frame(maxWidth: maxNameWidth, alignment: .leading)
                    Spacer(minLength: 8)
                    if let score = side.score { Text(score).fontWeight(.semibold).fixedSize() }
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            }
        }
        .font(.system(size: fontSize, design: .rounded))
        .monospacedDigit()
    }
}

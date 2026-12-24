import SwiftUI

// The pieces of a match that every surface shares: the menu, the pinned score,
// the notch card and the iPhone app. Each passes its own font size.

// MARK: - Clock

/// The right edge of a match is always about time: the clock while it's on,
/// the start time before, the result's label after.
struct MatchClock: View {
    let match: Match
    var fontSize: CGFloat = 12
    /// Tight spots just grey the dot when scores stop coming, instead of
    /// saying so.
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
                let color: Color = status != .current ? .secondary : match.status == .break ? .orange : .red
                HStack(spacing: 4) {
                    Circle().fill(color).frame(width: 6, height: 6).accessibilityHidden(true)
                    Text(match.statusText ?? "Live").foregroundStyle(color)
                }
            }
        case .finished:
            Text(match.statusText ?? "Final").foregroundStyle(.green)
        case .off:
            Text(match.statusText ?? "Called off").foregroundStyle(.secondary)
        case .scheduled:
            if !match.timeConfirmed {
                Text("Time to be confirmed").foregroundStyle(.secondary)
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
    /// sense as an alert (a kick-off, the result itself) are left out.
    func timeline(for match: Match) -> [TimelineRow] {
        guard let sport = catalog.sport(match.sport) else { return [] }
        return match.moments.compactMap { moment in
            guard let event = sport.event(moment.type), event.history else { return nil }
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

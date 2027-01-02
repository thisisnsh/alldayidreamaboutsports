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

// MARK: - Long scores

// A Test match's score, "247 & 405/9 – 267 & 312", is wider than most places a
// score goes. A score is never cut short or drawn over what's beside it: it
// goes on more lines instead.

extension String {
    /// Too long to sit at the end of a row without crowding out the rest.
    var isLongScore: Bool { count > 12 }

    /// "247 & 405/9–" above "267 & 312".
    var scoreOnTwoLines: String {
        guard let dash = firstIndex(of: "–") else { return self }
        return "\(self[...dash])\n\(self[index(after: dash)...].trimmingCharacters(in: .whitespaces))"
    }
}

extension Match {
    /// Whether there's a score to give each side its own line.
    var hasScores: Bool { layout == .versus && sides.contains { $0.score != nil } }
    /// Whether a side has batted twice.
    var hasTwoInnings: Bool { layout == .versus && sides.contains { $0.score?.contains("&") == true } }
}

/// Text that may shrink to `scale` of its size. Asked how wide it would like to
/// be, it gives that smallest width, so `ViewThatFits` passes it over only when
/// even that is too wide.
struct ShrinkingText<Content: View>: View {
    let scale: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        // A little past `scale`, so rounding can't cut the text short.
        Shrinking(scale: scale) { content.lineLimit(1).minimumScaleFactor(scale * 0.9) }
    }

    private struct Shrinking: Layout {
        let scale: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let text = subviews.first else { return .zero }
            guard proposal.width == nil else { return text.sizeThatFits(proposal) }
            let full = text.sizeThatFits(.unspecified)
            return CGSize(width: (full.width * scale).rounded(.up), height: full.height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// One side's score: "247 & 405/9", with an innings to a line where it's
/// narrow.
struct SideScore: View {
    let score: String
    let fontSize: CGFloat

    var body: some View {
        let lines = score.replacingOccurrences(of: " & ", with: " &\n")
        ViewThatFits(in: .horizontal) {
            Text(score).fixedSize()
            Text(lines).fixedSize()
            Text(lines).minimumScaleFactor(0.3)
        }
        .lineLimit(2)
        .font(.system(size: fontSize, weight: .bold, design: .rounded))
        .monospacedDigit()
        .contentTransition(.numericText())
        .animation(.spring, value: score)
    }
}

/// The two sides one above the other, each with its own score: a match on one
/// line, when its score is too long for one.
struct StackedSides: View {
    let match: Match
    let text: CGFloat
    let badge: CGFloat
    let code: CGFloat
    var spacing: CGFloat = 7

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(match.sides.prefix(2).enumerated()), id: \.offset) { _, side in
                HStack(spacing: spacing) {
                    SideLogo(side: side, sport: match.sport, size: badge)
                    Text(side.short)
                        .font(.system(size: text, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(width: code, alignment: .leading)
                        .accessibilityLabel(side.name)
                    if let score = side.score { SideScore(score: score, fontSize: text + 1) }
                }
            }
        }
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
            if match.hasTwoInnings {
                scoreUnderEach
            } else if match.hasScores, !isShort {
                ViewThatFits(in: .horizontal) {
                    oneScore
                    scoreUnderEach
                }
            } else {
                oneScore
            }
        }
        // Only a lack of width may shrink anything.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: opensTeams ? .contain : .combine)
    }

    /// "2 – 1", "24 – 17", "247 v": always goes between the badges, however
    /// small the screen.
    private var isShort: Bool { match.scoreline.count <= 7 }

    @ViewBuilder private var oneScore: some View {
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

    /// For a score too long to share a line: each side's goes under its name.
    private var scoreUnderEach: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(0 ..< 2, id: \.self) { index in
                VStack(spacing: spacing) {
                    side(index, isWide: true)
                    if let own = match.sides[index].score {
                        SideScore(score: own, fontSize: (score * 0.5).rounded()).multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var opensTeams: Bool { match.sides.contains { openTeam($0) != nil } }

    private var scoreline: some View {
        ShrinkingText(scale: isShort ? 0.25 : 0.5) {
            Text(match.scoreline)
                .font(.system(size: score, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.spring, value: match.scoreline)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func side(_ index: Int, isWide: Bool = false) -> some View {
        if let open = openTeam(match.sides[index]) {
            Button(action: open) { badgeAndName(index, isWide: isWide).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the team")
        } else {
            badgeAndName(index, isWide: isWide)
        }
    }

    /// `isWide` where no score needs the room beside it.
    private func badgeAndName(_ index: Int, isWide: Bool) -> some View {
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
        .frame(idealWidth: max(badge * 1.5, name * 6.8), maxWidth: isWide ? .infinity : max(badge * 1.5, name * 6.8))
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

    @ViewBuilder private func line(_ row: TimelineRow, widest: String) -> some View {
        if let score = row.score, !row.struck, score.isLongScore {
            VStack(alignment: .trailing, spacing: 1) {
                event(row, widest: widest, score: nil)
                self.score(score)
            }
            .accessibilityElement(children: .combine)
        } else {
            event(row, widest: widest, score: row.struck ? nil : row.score)
        }
    }

    private func score(_ text: String) -> some View {
        Text(text)
            .font(.system(size: fontSize, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .fixedSize()
    }

    private func event(_ row: TimelineRow, widest: String, score: String?) -> some View {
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
            if let score { self.score(score) }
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

import SwiftUI

/// One match on its own: the score, then everything that has happened, newest
/// first.
struct MatchScreen: View {
    let matchId: Int
    @EnvironmentObject private var session: AppSession
    @ScaledMetric(relativeTo: .body) private var text: CGFloat = 16

    private var match: Match? {
        (session.matches + session.neighborMatches.values.flatMap { $0 }).first { $0.id == matchId }
    }

    var body: some View {
        Group {
            if let match { content(match) } else {
                ContentUnavailableView("Match not found", systemImage: "sportscourt",
                                       description: Text("It may have been moved, or you've stopped following it."))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppBackdrop())
        .navigationTitle(match?.league ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            AppAnalytics.screenView("match")
            if let match { AppAnalytics.matchOpened(sport: match.sport, status: match.status.rawValue) }
        }
    }

    private func content(_ match: Match) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 14) {
                    if match.layout == .versus {
                        MatchScoreboard(match: match, badge: 80, name: text + 1, score: 72, spacing: 12, longScoresBelow: true)
                    } else {
                        Text(match.name).font(.title.bold()).multilineTextAlignment(.center)
                    }
                    MatchClock(match: match, fontSize: text + 1)
                    if let event = [match.layout == .versus ? match.title : nil, match.stage].compactMap({ $0 })
                        .joined(separator: " · ").trimmedNonEmpty {
                        Text(event).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    MatchNotes(match: match)
                }
                .frame(maxWidth: .infinity)
                .padding(18)
                .cardSurface(radius: 28, tinted: true, source: WashSource(match))
                if match.layout == .field, match.status != .scheduled {
                    Leaderboard(match: match, limit: 20, fontSize: text, spacing: 14)
                        .padding(18)
                        .cardSurface(radius: 26)
                }
                if let now = match.cricket?.now {
                    CricketMiddle(now: now, fontSize: text - 1, spacing: 8)
                        .padding(18)
                        .cardSurface(radius: 26)
                }
                if match.cricket != nil {
                    CricketStory(match: match, fontSize: text - 1, spacing: 14)
                        .padding(18)
                        .cardSurface(radius: 26)
                }
                let events = Array(session.timeline(for: match).reversed())
                if !events.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(events) { event in
                            if event.id != events.first?.id { Divider() }
                            EventRow(event: event, sport: match.sport)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .cardSurface(radius: 26)
                } else if match.status == .scheduled {
                    Text("Everything that happens will show up here.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .mobileColumn()
        }
        .safeAreaInset(edge: .bottom) {
            // Only a live score can be pinned.
            if session.isOn(match) {
                MobilePinButton(matchId: match.id, prominent: true)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .mobileColumn()
            }
        }
    }
}

private struct EventRow: View {
    let event: TimelineRow
    let sport: String

    var body: some View {
        HStack(spacing: 12) {
            if !event.at.isEmpty {
                Text(event.at).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: 44, alignment: .leading)
            }
            Image(systemName: event.icon).font(.body.weight(.semibold))
                .foregroundStyle(event.struck ? Color.secondary : event.color)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.label).font(.subheadline.weight(.semibold)).strikethrough(event.struck)
                    .foregroundStyle(event.struck ? .secondary : .primary)
                if let detail = event.detail {
                    Text(detail).font(.footnote).foregroundStyle(.secondary).strikethrough(event.struck)
                }
            }
            Spacer(minLength: 4)
            if let score = event.score, !event.struck {
                Text(score).font(.system(.subheadline, design: .rounded, weight: .bold)).monospacedDigit().fixedSize()
            }
            if let side = event.side { SideLogo(side: side, sport: sport, size: 22) }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 54)
        .accessibilityElement(children: .combine)
    }
}

import SwiftUI

/// Today's matches, then tomorrow's and yesterday's; or one day picked in the
/// calendar, or the calendar itself. A live match is a card or a line, whichever
/// it was tapped into; everything else opens its own screen.
struct MatchesScreen: View {
    static let screen = "menu"
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var router = MobileRouter.shared
    @ObservedObject private var openLive = ExpandedMatches.shared

    /// What the page shows. Each starts at its top.
    private struct Showing: Hashable { let day: MatchDay, calendar: Bool }

    var body: some View {
        NavigationStack(path: $router.path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if session.prefs.followedIds.isEmpty {
                        emptyState
                    } else {
                        heading
                        if router.showsCalendar {
                            MatchCalendar(selected: router.day) { router.show($0) }
                        } else {
                            list
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .mobileColumn()
            }
            .id(Showing(day: router.day, calendar: router.showsCalendar))
            .fadesUnderHeading()
            .background(AppBackdrop())
            .readsFixtures(when: isFurtherAway && !router.showsCalendar)
            .refreshable {
                await session.refresh()
                if router.showsCalendar || isFurtherAway { await PageStore.shared.readTeams(session.fixtureTeams, olderThan: 60) }
            }
            .tabRoot("Matches")
            .navigationDestination(for: PageLink.self) { LinkedPage(link: $0) }
        }
        .environment(\.openPage, OpenPage { router.path.append($0) })
    }

    private var isFurtherAway: Bool { if case .date = router.day { true } else { false } }

    // MARK: Heading

    /// Which day it is, and the way to the others.
    private var heading: some View {
        HStack(spacing: 8) {
            dayTitle(router.showsCalendar ? "Calendar" : router.day.title)
            Spacer(minLength: 4)
            if router.day != .today, !router.showsCalendar {
                Button { router.show(.today) } label: { capsule(isOn: false) { Text("Today").fontWeight(.semibold) } }
                    .accessibilityLabel("Back to today")
            }
            Button { router.toggleCalendar() } label: { capsule(isOn: router.showsCalendar) { Image(systemName: "calendar") } }
                .accessibilityLabel("Calendar")
                .accessibilityAddTraits(router.showsCalendar ? .isSelected : [])
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func dayTitle(_ title: String) -> some View {
        Text(title).font(.title3.bold())
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private func capsule(isOn: Bool, @ViewBuilder _ label: () -> some View) -> some View {
        label()
            .font(.subheadline)
            .foregroundStyle(Color.appAccent)
            .padding(.horizontal, 12)
            .frame(minWidth: 44, minHeight: 34)
            .background(Capsule().fill(Color.appAccent.opacity(isOn ? 0.28 : 0.12)))
            .contentShape(Capsule())
            .fixedSize()
    }

    // MARK: List

    @ViewBuilder private var list: some View {
        let matches = session.matches(on: router.day)
        if router.day != .today {
            if matches.isEmpty { emptyState } else { rows(matches, row: link) }
        } else {
            let tomorrow = session.matches(on: .tomorrow), yesterday = session.matches(on: .yesterday)
            if matches.isEmpty, tomorrow.isEmpty, yesterday.isEmpty {
                emptyState
            } else {
                if matches.isEmpty {
                    Text(MatchDay.today.emptyMessage).font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 4)
                } else {
                    today(matches)
                }
                other(.tomorrow, tomorrow)
                other(.yesterday, yesterday)
            }
            if session.scheduleState != .loading { OtherDaysButton { router.toggleCalendar() } }
        }
    }

    @ViewBuilder private func today(_ matches: [Match]) -> some View {
        let now = Date()
        let live = matches.filter { session.isOn($0, at: now) }
        ForEach(runs(live)) { run in
            if run.isCard {
                LiveCard(match: run.matches[0]) { toggle(run.matches[0], in: live) }
            } else {
                rows(run.matches) { match in
                    Button { toggle(match, in: live) } label: { line(match, chevron: "chevron.down") }
                        .accessibilityHint("Opens the card")
                }
            }
        }
        section("Later", matches.filter { isUpcoming($0, at: now) })
        section("Finished", matches.filter { $0.status == .finished })
        section("Match updates", matches.filter {
            $0.status != .finished && !session.isOn($0, at: now) && !isUpcoming($0, at: now)
        })
    }

    @ViewBuilder private func other(_ day: MatchDay, _ matches: [Match]) -> some View {
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                dayTitle(day.title)
                rows(matches, row: link)
            }
            .padding(.top, 10)
        }
    }

    private func toggle(_ match: Match, in live: [Match]) {
        openLive.toggle(match, first: match.id == live.first?.id)
    }

    private struct LiveRun: Identifiable {
        var matches: [Match]
        let isCard: Bool
        var id: Int { matches[0].id }
    }

    /// Live matches keep their order whatever is open: cards stand alone, and
    /// the lines between them share one surface.
    private func runs(_ live: [Match]) -> [LiveRun] {
        var runs: [LiveRun] = []
        for match in live {
            let isCard = openLive.isExpanded(match.id, first: match.id == live.first?.id)
            if !isCard, let last = runs.last, !last.isCard {
                runs[runs.count - 1].matches.append(match)
            } else {
                runs.append(LiveRun(matches: [match], isCard: isCard))
            }
        }
        return runs
    }

    private func isUpcoming(_ match: Match, at now: Date) -> Bool {
        match.status == .scheduled && (match.startsAt > now || !match.timeConfirmed)
    }

    @ViewBuilder private func section(_ title: String, _ matches: [Match]) -> some View {
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .accessibilityAddTraits(.isHeader)
                rows(matches, row: link)
            }
        }
    }

    private func link(_ match: Match) -> some View {
        NavigationLink(value: PageLink.match(match.id)) { line(match, chevron: "chevron.right") }
    }

    /// Past this size two teams and a score can't share a line on any iPhone.
    private func line(_ match: Match, chevron: String) -> some View {
        MatchLine(match: match, chevron: chevron).dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func rows(_ matches: [Match], @ViewBuilder row: @escaping (Match) -> some View) -> some View {
        VStack(spacing: 0) {
            ForEach(matches) { match in
                if match.id != matches.first?.id { Divider().padding(.horizontal, 16) }
                row(match).buttonStyle(.plain)
            }
        }
        .cardSurface(radius: 22)
    }

    // MARK: Nothing to show

    private var emptyState: some View {
        VStack(spacing: 14) {
            if session.prefs.followedIds.isEmpty {
                Image(systemName: "star.circle").font(.system(size: 44)).foregroundStyle(.secondary)
                Text("Follow a team to see its matches").font(.headline)
                Button("Choose teams") { router.tab = .teams }.buttonStyle(.primaryPill)
            } else if session.scheduleState == .loading {
                ProgressView()
                Text("Loading matches…").foregroundStyle(.secondary)
            } else if session.scheduleState == .unavailable {
                Image(systemName: "wifi.exclamationmark").font(.system(size: 36)).foregroundStyle(.secondary)
                Text("Couldn't load matches").font(.headline)
                Button("Try again") { Task { await session.refresh() } }
                    .buttonStyle(.primaryPill)
                    .disabled(session.isRefreshing)
            } else {
                Text(router.day.emptyMessage).foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }
}

// MARK: - A line

/// One match on one line. The scores share a column, so they can be read
/// straight down.
private struct MatchLine: View {
    let match: Match
    let chevron: String
    @ObservedObject private var pins = PinnedCapsuleManager.shared
    @ScaledMetric(relativeTo: .body) private var text: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var badge: CGFloat = 28

    var body: some View {
        // Small screens close the gaps after the score. At large text sizes the
        // clock moves under it, or the line would be wider than the screen. A
        // long score gives each side a line instead.
        ViewThatFits(in: .horizontal) {
            if !match.hasTwoInnings {
                HStack(spacing: 8) {
                    teams()
                    Spacer(minLength: 2)
                    clock
                }
                HStack(spacing: 4) {
                    HStack(spacing: 6) { teams(awayCode: 2) }
                    Spacer(minLength: 0)
                    clock
                }
            }
            if match.hasScores, match.scoreline.isLongScore {
                HStack(spacing: 8) {
                    stacked.layoutPriority(1)
                    Spacer(minLength: 2)
                    clock
                }
                .padding(.vertical, 10)
            } else {
                clockBelow { HStack(spacing: 5) { teams(code: 2, awayCode: 2, scale: 0.8) } }
            }
            if match.hasScores { clockBelow { stacked } }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func clockBelow(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 6) {
                content()
                MatchClock(match: match, fontSize: text - 3, compact: true)
            }
            Spacer(minLength: 2)
            chevronMark
        }
        .padding(.vertical, 10)
    }

    private var stacked: some View {
        HStack(spacing: 8) {
            StackedSides(match: match, text: text - 1, badge: badge * 0.8, code: text * 2.6, spacing: 8)
            pin
        }
    }

    @ViewBuilder private var clock: some View {
        MatchClock(match: match, fontSize: text - 3, compact: true)
        chevronMark
    }

    private var chevronMark: some View {
        Image(systemName: chevron).font(.caption2.weight(.bold)).foregroundStyle(.secondary).accessibilityHidden(true)
    }

    /// The widths of the teams' codes are in multiples of the text size.
    /// `scale` is for the badges and the space around the score.
    @ViewBuilder private func teams(code codeWidth: CGFloat = 2.6, awayCode: CGFloat = 2.6, scale: CGFloat = 1) -> some View {
        switch match.layout {
        case .versus:
            SideLogo(side: match.sides[0], sport: match.sport, size: badge * scale)
            code(0, alignment: .leading, width: codeWidth)
            // Before the start there's no score, so say who is where in the table.
            ShrinkingText(scale: 0.7) {
                Text(match.ranksLine ?? match.scoreline)
                    .font(match.ranksLine == nil ? .system(size: text + 1, weight: .bold, design: .rounded) : .system(size: text - 3, weight: .medium, design: .rounded))
                    .foregroundStyle(match.ranksLine == nil ? .primary : .secondary)
                    .monospacedDigit()
            }
            .frame(minWidth: text * 4.2 * scale)
            .layoutPriority(1)
            code(1, alignment: .trailing, width: awayCode)
            SideLogo(side: match.sides[1], sport: match.sport, size: badge * scale)
        case .field:
            VStack(alignment: .leading, spacing: 2) {
                Text(match.name).font(.system(size: text, weight: .medium)).lineLimit(1)
                if let leader = match.leaderText {
                    Text(leader).font(.system(size: text - 2, weight: .semibold, design: .rounded))
                        .monospacedDigit().foregroundStyle(.secondary)
                }
            }
            // A long name is cut short before the clock has to move.
            .frame(idealWidth: text * 8, alignment: .leading)
        }
        pin
    }

    @ViewBuilder private var pin: some View {
        if pins.isPinned(match.id) {
            Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.secondary).accessibilityLabel("Pinned")
        }
    }

    private func code(_ index: Int, alignment: Alignment, width: CGFloat = 2.6) -> some View {
        Text(match.sides[index].short)
            .font(.system(size: text - 1, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: text * width, alignment: alignment)
            .accessibilityLabel(match.sides[index].name)
    }
}

// MARK: - Live, opened up

/// Badges either side of a big score (or the leaders), the last thing that
/// happened, and what to do next. Tapping the score folds it into a line.
private struct LiveCard: View {
    let match: Match
    let collapse: () -> Void
    @EnvironmentObject private var session: AppSession
    @ScaledMetric(relativeTo: .body) private var text: CGFloat = 15

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: collapse) { summary.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint("Shrinks to one line")
            if match.layout == .field { Leaderboard(match: match, limit: 3, fontSize: text, spacing: 8) }
            if let cricket = match.cricket {
                if let now = cricket.now { CricketMiddle(now: now, fontSize: text - 1, spacing: 6) }
                OverList(match: match, limit: 2, fontSize: text - 1, showsBatters: false)
            } else if let last = session.timeline(for: match).last { TimelineList(rows: [last], sport: match.sport, fontSize: text - 1) }
            HStack(spacing: 10) {
                MobilePinButton(matchId: match.id)
                NavigationLink(value: PageLink.match(match.id)) {
                    Text("Details").font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 18)
                        .frame(minHeight: 46)
                        .background(Capsule().fill(Color.primary.opacity(0.1)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .cardSurface(radius: 28, tinted: true, source: WashSource(match))
    }

    private var summary: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                MatchClock(match: match, fontSize: text)
                Spacer()
                SportLabel(match: match, text: match.league, fontSize: text - 1)
                Image(systemName: "chevron.up").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            switch match.layout {
            case .versus: MatchScoreboard(match: match, badge: 64, name: text, score: 56, spacing: 10, longScoresBelow: true)
            case .field:
                Text(match.name).font(.title3.bold()).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            }
            MatchNotes(match: match)
        }
    }
}

/// Whatever explains the score, where it needs explaining.
struct MatchNotes: View {
    let match: Match

    var body: some View {
        if match.note != nil || match.detailLine != nil {
            VStack(spacing: 4) {
                if let note = match.note { Text(note).fontWeight(.semibold) }
                if let detail = match.detailLine { Text(detail).monospacedDigit().foregroundStyle(.secondary) }
            }
            .font(.footnote)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }
}

struct MobilePinButton: View {
    let matchId: Int
    @ObservedObject private var pins = PinnedCapsuleManager.shared

    var body: some View {
        let pinned = pins.isPinned(matchId)
        Button { pins.toggle(matchId: matchId) } label: {
            Label(pinned ? "Unpin" : "Pin to Lock Screen", systemImage: pinned ? "pin.slash" : "pin.fill")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(Color.appAccent)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(Color.appAccent.opacity(0.16)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

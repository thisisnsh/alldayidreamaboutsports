import SwiftUI

/// Today's matches for everything followed, then tomorrow's and yesterday's; or
/// one day picked in the calendar, or the calendar itself. Live ones come first:
/// each is a card or a single line, whichever the user clicked it into. The rest
/// stay as lines, and open the match's own page.
struct HomePage: View {
    @EnvironmentObject var session: AppSession
    @ObservedObject private var router = PopoverRouter.shared
    @ObservedObject private var openLive = ExpandedMatches.shared

    var body: some View {
        VStack(spacing: 0) {
            header
            matchList
            footer
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 6) {
            if router.confirmingQuit {
                quitConfirmation
            } else {
                if !session.prefs.followedIds.isEmpty {
                    if router.day != .today, !router.showsCalendar {
                        Button { router.show(.today) } label: { HeaderPill(isOn: false) { Text("Today") } }
                            .buttonStyle(.plain)
                            .help("Back to today")
                    }
                    calendarButton
                }
                Spacer()
                ToolbarIconButton(symbol: "gearshape", help: "Settings") { router.go(.settings) }
            }
        }
        // Same height either way, so confirming never moves the list.
        .frame(height: 28)
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private var calendarButton: some View {
        Button { router.toggleCalendar() } label: {
            HeaderPill(isOn: router.showsCalendar) { Label("Calendar", systemImage: "calendar") }
        }
        .buttonStyle(.plain)
        .help(router.showsCalendar ? "Back to the matches" : "Pick a day")
        .accessibilityAddTraits(router.showsCalendar ? .isSelected : [])
    }

    private struct HeaderPill<Content: View>: View {
        let isOn: Bool
        @ViewBuilder let content: Content
        @State private var hovering = false

        var body: some View {
            content
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(Capsule().fill(isOn ? Color.appAccent.opacity(0.3) : Color.primary.opacity(hovering ? 0.12 : 0.07)))
                .contentShape(Capsule())
                .onHover { hovering = $0 }
        }
    }

    /// Replaces the header's controls until answered. Return quits, Esc
    /// cancels.
    @ViewBuilder private var quitConfirmation: some View {
        // Shared baseline: centered on its own, the smaller text sits high.
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Quit the app?").font(.system(size: 13, weight: .semibold))
            Text("Alerts will stop.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        Spacer(minLength: 4)
        Button("Cancel") {
            withAnimation(.easeOut(duration: 0.15)) { router.confirmingQuit = false }
        }
        .buttonStyle(.hoverHighlight)
        .keyboardShortcut(.cancelAction)
        Button {
            AppAnalytics.appQuit(source: "menu")
            NSApp.terminate(nil)
        } label: {
            Text("Quit").fontWeight(.semibold).foregroundStyle(.red)
        }
        .buttonStyle(.hoverHighlight)
        .keyboardShortcut(.defaultAction)
    }

    // MARK: List

    @ViewBuilder private var matchList: some View {
        let matches = session.matches(on: router.day)
        if router.showsCalendar, !session.prefs.followedIds.isEmpty {
            scrolling { MatchCalendar(selected: router.day) { router.show($0) } }
        } else if router.day != .today {
            if matches.isEmpty {
                emptyState.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                scrolling { other(router.day, matches) }
            }
        } else {
            let tomorrow = session.matches(on: .tomorrow), yesterday = session.matches(on: .yesterday)
            if matches.isEmpty, tomorrow.isEmpty, yesterday.isEmpty {
                emptyState.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                scrolling {
                    if matches.isEmpty {
                        Text(MatchDay.today.emptyMessage).font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, 12)
                    } else {
                        today(matches)
                    }
                    other(.tomorrow, tomorrow)
                    other(.yesterday, yesterday)
                    OtherDaysButton { router.toggleCalendar() }
                }
            }
        }
    }

    @ViewBuilder private func today(_ matches: [Match]) -> some View {
        let now = Date()
        liveSection(matches.filter { session.isOn($0, at: now) })
        section("Later", matches.filter { isUpcoming($0, at: now) })
        section("Finished", matches.filter { $0.status == .finished })
        section("Match updates", matches.filter {
            $0.status != .finished && !session.isOn($0, at: now) && !isUpcoming($0, at: now)
        })
    }

    /// Any day but today, under its name.
    @ViewBuilder private func other(_ day: MatchDay, _ matches: [Match]) -> some View {
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(day.title).font(.system(size: 14, weight: .bold))
                    .padding(.horizontal, 12)
                    .accessibilityAddTraits(.isHeader)
                rows(matches, row: link)
            }
            .padding(.top, 4)
        }
    }

    private func scrolling(@ViewBuilder _ content: () -> some View) -> some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 10, content: content)
                .padding(.horizontal, 12)
                .padding(.vertical, Self.fadeHeight)
        }
        .mask(
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.fadeHeight)
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.fadeHeight)
            }
        )
        .frame(maxHeight: .infinity)
    }

    private static let fadeHeight: CGFloat = 10

    private func isUpcoming(_ match: Match, at now: Date) -> Bool {
        match.status == .scheduled && (match.startsAt > now || !match.timeConfirmed)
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

    @ViewBuilder private func liveSection(_ live: [Match]) -> some View {
        ForEach(runs(live)) { run in
            if run.isCard {
                LiveCard(match: run.matches[0]) { openLive.toggle(run.matches[0], first: run.id == live.first?.id) }
            } else {
                rows(run.matches) { match in
                    MatchRow(match: match, chevron: "chevron.down") { openLive.toggle(match, first: match.id == live.first?.id) }
                }
            }
        }
    }

    @ViewBuilder private func section(_ title: String, _ matches: [Match]) -> some View {
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .accessibilityAddTraits(.isHeader)
                rows(matches, row: link)
            }
        }
    }

    private func link(_ match: Match) -> some View {
        MatchRow(match: match, chevron: "chevron.right") { router.open(.match(match.id)) }
            .accessibilityHint("Opens the match")
    }

    private func rows(_ matches: [Match], @ViewBuilder row: @escaping (Match) -> some View) -> some View {
        VStack(spacing: 0) {
            ForEach(matches) { match in
                if match.id != matches.first?.id { Divider().opacity(0.6).padding(.horizontal, 12) }
                row(match)
            }
        }
        .cardSurface()
    }

    // MARK: Nothing to show

    private var emptyState: some View {
        VStack(spacing: 10) {
            if session.prefs.followedIds.isEmpty {
                Image(systemName: "heart.circle").font(.system(size: 28)).foregroundStyle(.secondary)
                Text("Follow a team to see its matches").font(.system(size: 13, weight: .medium))
                Button("Choose teams") { router.go(.teams) }
                    .buttonStyle(.cardButton)
            } else if session.scheduleState == .loading {
                ProgressView().controlSize(.small)
                Text("Loading matches…").font(.system(size: 13)).foregroundStyle(.secondary)
            } else if session.scheduleState == .unavailable {
                Image(systemName: "wifi.exclamationmark").font(.system(size: 24)).foregroundStyle(.secondary)
                Text("Couldn't load matches").font(.system(size: 13, weight: .medium))
                Button("Try again") { Task { await session.refresh() } }
                    .buttonStyle(.cardButton)
                    .disabled(session.isRefreshing)
            } else {
                Text(router.day.emptyMessage).font(.system(size: 13)).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 4) {
            following
            if !session.prefs.followedIds.isEmpty { stats }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .overlay(alignment: .top) { Divider().opacity(0.6) }
    }

    private var stats: some View {
        Button { router.go(.stats) } label: {
            Label("Stats", systemImage: "chart.bar").font(.system(size: 12, weight: .semibold)).contentShape(Rectangle())
        }
        .buttonStyle(.hoverHighlight)
        .help("Tables and top scorers for what you follow")
    }

    /// The followed teams, doubling as the way into Teams.
    private var following: some View {
        Button { router.go(.teams) } label: {
            HStack(spacing: 8) {
                let followed = session.followedTeams
                if followed.isEmpty {
                    Image(systemName: "heart.circle.fill").font(.system(size: 16))
                    Text("Follow your teams")
                } else {
                    HStack(spacing: 3) {
                        ForEach(followed.prefix(5)) { team in
                            CachedTeamLogo(url: team.logo, size: 18)
                        }
                    }
                    Text("Following \(followed.count)")
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            }
            .font(.system(size: 12, weight: .semibold))
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.hoverHighlight)
    }
}

// MARK: - Live, opened up

/// Badges either side of a big score (or the leaders), the latest events, the
/// pin, and the way to everything else. Clicking the score folds it into a line.
private struct LiveCard: View {
    let match: Match
    let collapse: () -> Void
    @EnvironmentObject private var session: AppSession

    private static let latest = 2
    private static let leaders = 3

    var body: some View {
        let timeline = session.timeline(for: match)
        VStack(alignment: .leading, spacing: 10) {
            Button(action: collapse) { summary.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint("Shrinks to one line")
            if match.layout == .field {
                Leaderboard(match: match, limit: Self.leaders, fontSize: 13, spacing: 5)
            }
            TimelineView(.periodic(from: .now, by: 10)) { context in
                if session.liveStatus(of: match, at: context.date) == .delayed {
                    HStack {
                        Text("Showing the last known score")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                        Spacer()
                        Button("Retry") { Task { await session.refresh() } }
                            .buttonStyle(.cardButton)
                            .disabled(session.isRefreshing)
                    }
                }
            }
            if let cricket = match.cricket {
                if let now = cricket.now { CricketMiddle(now: now, fontSize: 12) }
                OverList(match: match, limit: Self.latest, fontSize: 12, spacing: 8)
            }
            // Cricket's latest is its overs.
            let shown = match.cricket == nil ? Array(timeline.suffix(Self.latest)) : []
            if !shown.isEmpty { TimelineList(rows: shown, sport: match.sport, fontSize: 12, spacing: 5) }
            HStack(spacing: 8) {
                PinButton(matchId: match.id)
                Button("Details") { PopoverRouter.shared.open(.match(match.id)) }
                    .buttonStyle(.hoverHighlight)
                    .font(.system(size: 12, weight: .medium))
            }
        }
        .padding(14)
        .cardSurface(radius: 20, tinted: true, source: WashSource(match))
    }

    private var summary: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                MatchClock(match: match)
                Spacer()
                SportLabel(match: match, text: match.league)
                Image(systemName: "chevron.up").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            }
            switch match.layout {
            case .versus:
                MatchScoreboard(match: match, badge: 44, name: 13, score: 40)
            case .field:
                // "Round 4" is often the clock too.
                Text([match.name, match.stage == match.statusText ? nil : match.stage].compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 15, weight: .bold)).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            let event = match.layout == .versus
                ? [match.title, match.stage].compactMap { $0 }.joined(separator: " · ").trimmedNonEmpty : nil
            // Left out when empty, or its spacing would still show.
            if event != nil || match.note != nil || match.detailLine != nil {
                VStack(spacing: 3) {
                    if let event { Text(event).foregroundStyle(.secondary) }
                    if let note = match.note { Text(note).fontWeight(.semibold) }
                    if let detail = match.detailLine { Text(detail).monospacedDigit().foregroundStyle(.secondary) }
                }
                .font(.system(size: 12))
                .lineLimit(2)
                .multilineTextAlignment(.center)
            }
        }
    }
}

// MARK: - A line

/// One match on one line. The scores share a column, so they can be read
/// straight down. A score too long for that gives each side a line.
private struct MatchRow: View {
    let match: Match
    let chevron: String
    let action: () -> Void
    @ObservedObject private var capsules = PinnedCapsuleManager.shared
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Group {
                switch match.layout {
                case .versus where match.hasScores:
                    ViewThatFits(in: .horizontal) {
                        if !match.hasTwoInnings { line { versus } }
                        line { StackedSides(match: match, text: 13, badge: 20, code: 38).layoutPriority(1) }
                            .padding(.vertical, 8)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                case .versus: line { versus }
                case .field:
                    line {
                        Text(match.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        if let leader = match.leaderText {
                            Text(leader).font(.system(size: 13, weight: .bold, design: .rounded)).monospacedDigit().fixedSize()
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(hovering ? 0.06 : 0)).padding(2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { over in withAnimation(.easeOut(duration: 0.12)) { hovering = over } }
    }

    /// The match, then the pin and the clock.
    private func line(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 7) {
            content()
            if capsules.isPinned(match.id) {
                Image(systemName: "pin.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .help("Pinned")
                    .accessibilityLabel("Pinned")
            }
            Spacer(minLength: 4)
            MatchClock(match: match, compact: match.status == .scheduled)
            Image(systemName: chevron).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }

    /// Short codes ("MUN"), not full names: the badge already says who it is.
    @ViewBuilder private var versus: some View {
        SideLogo(side: match.sides[0], sport: match.sport, size: 20)
        code(0, alignment: .leading)
        // Before the start there's no score, so say who is where in the table.
        Text(match.ranksLine ?? match.scoreline)
            .font(match.ranksLine == nil ? .system(size: 14, weight: .bold, design: .rounded) : .system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(match.ranksLine == nil ? .primary : .secondary)
            .monospacedDigit()
            .fixedSize()
            .frame(minWidth: 58)
            .layoutPriority(1)
        code(1, alignment: .trailing)
        SideLogo(side: match.sides[1], sport: match.sport, size: 20)
    }

    private func code(_ index: Int, alignment: Alignment) -> some View {
        Text(match.sides[index].short)
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: 38, alignment: alignment)
            .accessibilityLabel(match.sides[index].name)
    }
}

/// Keeps a match on screen: a pinned score in any corner, any number at once.
private struct PinButton: View {
    let matchId: Int
    @ObservedObject private var capsules = PinnedCapsuleManager.shared

    var body: some View {
        let pinned = capsules.isPinned(matchId)
        Button { capsules.toggle(matchId: matchId) } label: {
            Label(pinned ? "Unpin" : "Pin to screen", systemImage: pinned ? "pin.slash" : "pin.fill")
        }
        .buttonStyle(.cardButton)
        .help(pinned ? "Close the pinned score" : "Pin the score in a corner of the screen")
    }
}

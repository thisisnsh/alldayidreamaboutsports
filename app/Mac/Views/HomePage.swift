import SwiftUI

/// One day's matches for everything followed. Live ones come first: each is a
/// card or a single line, whichever the user clicked it into. What's later and
/// what's finished stay as lines.
struct HomePage: View {
    @EnvironmentObject var session: AppSession
    @ObservedObject private var router = PopoverRouter.shared
    @ObservedObject private var openLive = ExpandedMatches.shared
    /// The one upcoming or finished row showing its details.
    @State private var openRow: Int?

    var body: some View {
        VStack(spacing: 0) {
            header
            matchList
            followingFooter
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 6) {
            if router.confirmingQuit {
                quitConfirmation
            } else {
                PillPicker(options: [-1, 0, 1], selection: $router.dayOffset, label: Self.dayTitle) { day in
                    openRow = nil
                    AppAnalytics.dayViewed(offset: day)
                }
                    .accessibilityLabel("Day")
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

    static func dayTitle(_ offset: Int) -> String {
        switch offset {
        case -1: "Yesterday"
        case 1: "Tomorrow"
        default: "Today"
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

    private var shownMatches: [Match] { session.matches(dayOffset: router.dayOffset) }

    @ViewBuilder private var matchList: some View {
        if shownMatches.isEmpty {
            emptyState.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 10) {
                    let now = Date()
                    let live = shownMatches.filter { session.isOn($0, at: now) }
                    liveSection(live)
                    section("Later", shownMatches.filter { isUpcoming($0, at: now) })
                    section("Finished", shownMatches.filter { $0.status == .finished })
                    section("Match updates", shownMatches.filter {
                        $0.status != .finished && !session.isOn($0, at: now) && !isUpcoming($0, at: now)
                    })
                }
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
                    MatchRow(match: match, showsChevron: true) { openLive.toggle(match, first: match.id == live.first?.id) }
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
                rows(matches) { match in
                    let open = openRow == match.id
                    VStack(alignment: .leading, spacing: 0) {
                        MatchRow(match: match) {
                            withAnimation(.easeOut(duration: 0.15)) { openRow = open ? nil : match.id }
                            if !open { AppAnalytics.matchOpened(sport: match.sport, status: match.status.rawValue) }
                        }
                        .accessibilityHint(open ? "Hides the details" : "Shows the details")
                        if open { MatchDetail(match: match, pinnable: router.dayOffset == 0) }
                    }
                }
            }
        }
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
                Text(emptyMessage).font(.system(size: 13)).foregroundStyle(.secondary)
            }
        }
    }

    private var emptyMessage: String {
        switch router.dayOffset {
        case -1: "Nothing you follow was on yesterday"
        case 1: "Nothing you follow is on tomorrow"
        default: "Nothing you follow is on today"
        }
    }

    // MARK: Footer

    /// The followed teams, doubling as the way into Teams.
    private var followingFooter: some View {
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
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .overlay(alignment: .top) { Divider().opacity(0.6) }
    }
}

// MARK: - Live, opened up

/// Badges either side of a big score (or the leaders), the latest events, and
/// the pin. Clicking the score folds it into a line.
private struct LiveCard: View {
    let match: Match
    let collapse: () -> Void
    @EnvironmentObject private var session: AppSession
    @State private var showsAll = false

    private static let latest = 2
    private static let leaders = 3

    var body: some View {
        let timeline = session.timeline(for: match)
        VStack(alignment: .leading, spacing: 10) {
            Button(action: collapse) { summary.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint("Shrinks to one line")
            if match.layout == .field {
                Leaderboard(match: match, limit: showsAll ? 10 : Self.leaders, fontSize: 13, spacing: 5)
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
                if showsAll {
                    CricketStory(match: match, fontSize: 12)
                } else {
                    OverList(match: match, limit: Self.latest, fontSize: 12, spacing: 8)
                }
            }
            // Cricket's latest is its overs; the rest waits for Show all.
            let shown = showsAll ? timeline : match.cricket == nil ? Array(timeline.suffix(Self.latest)) : []
            if !shown.isEmpty { TimelineList(rows: shown, sport: match.sport, fontSize: 12, spacing: 5) }
            HStack(spacing: 8) {
                PinButton(matchId: match.id)
                if match.cricket != nil || timeline.count > Self.latest || (match.layout == .field && match.sides.count > Self.leaders) {
                    Button(showsAll ? "Show less" : "Show all") {
                        withAnimation(.easeOut(duration: 0.15)) { showsAll.toggle() }
                    }
                    .buttonStyle(.hoverHighlight)
                    .font(.system(size: 12))
                }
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
/// straight down.
private struct MatchRow: View {
    let match: Match
    var showsChevron = false
    let action: () -> Void
    @ObservedObject private var capsules = PinnedCapsuleManager.shared
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                switch match.layout {
                case .versus: versus
                case .field:
                    Text(match.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    if let leader = match.leaderText {
                        Text(leader).font(.system(size: 13, weight: .bold, design: .rounded)).monospacedDigit().fixedSize()
                    }
                }
                if capsules.isPinned(match.id) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .help("Pinned")
                        .accessibilityLabel("Pinned")
                }
                Spacer(minLength: 4)
                MatchClock(match: match)
                if showsChevron {
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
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

    /// Short codes ("MUN"), not full names: the badge already says who it is.
    @ViewBuilder private var versus: some View {
        SideLogo(side: match.sides[0], sport: match.sport, size: 20)
        code(0, alignment: .leading)
        Text(match.scoreline)
            .font(.system(size: 14, weight: .bold, design: .rounded))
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

/// What opens under an upcoming or finished row: who's playing, whatever
/// explains the score, the timeline, and the pin for today's matches.
private struct MatchDetail: View {
    let match: Match
    /// A pinned score reads today's list.
    let pinnable: Bool
    @EnvironmentObject private var session: AppSession

    var body: some View {
        let timeline = session.timeline(for: match)
        VStack(alignment: .leading, spacing: 6) {
            SportLabel(match: match, text: match.layout == .field
                ? [match.league, match.stage].compactMap { $0 }.joined(separator: " · ") : match.subtitle)
            if match.layout == .versus {
                ForEach(Array(match.sides.enumerated()), id: \.offset) { _, side in
                    HStack(spacing: 6) {
                        Text(side.name).fontWeight(side.won ? .semibold : .regular)
                        Spacer(minLength: 4)
                        if let detail = side.detail { Text(detail).monospacedDigit().foregroundStyle(.secondary) }
                    }
                    .font(.system(size: 12)).lineLimit(1)
                }
            } else if match.status != .scheduled {
                Leaderboard(match: match, limit: 10, fontSize: 12)
            }
            if let note {
                Text(note).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if match.cricket != nil { CricketStory(match: match, fontSize: 12).padding(.top, 4) }
            if !timeline.isEmpty { TimelineList(rows: timeline, sport: match.sport, fontSize: 12) }
            if pinnable { PinButton(matchId: match.id) }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
    }

    private var note: String? {
        if let note = match.note { return note }
        guard match.status == .scheduled else { return nil }
        if !match.timeConfirmed { return "The start time isn't confirmed yet." }
        if match.startsAt <= Date() { return "Waiting for a confirmed match update." }
        return "Starts at \(match.startsAt.formatted(date: .omitted, time: .shortened))."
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

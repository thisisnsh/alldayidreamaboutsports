import SwiftUI

/// One match in depth: the score, then what happened, who plays, the stats and
/// the table, one part at a time. The iPhone's match screen and the popover's
/// match page both show this under their own title bars.
struct MatchPageView: View {
    enum Section: Hashable { case summary, lineups, stats, players, table }

    let matchId: Int
    /// False while another page covers this one.
    var isShowing = true
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @Environment(\.openPage) private var openPage
    @State private var section = Section.summary
    @State private var width: CGFloat = 330
    @ScaledMetric(relativeTo: .body) private var text: CGFloat = touchSized ? 16 : 13

    private var page: MatchPage? { pages.match(matchId).value }
    private var match: Match? { session.match(matchId, page: page) }

    var body: some View {
        Group {
            if let match { content(match) } else if case .loading = pages.match(matchId) {
                PageMessage(kind: .loading)
            } else {
                PageMessage(kind: .empty("This match isn't available any more."))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: Reading(match: match, isShowing: isShowing)) {
            // A match that says it has no page has none to ask for.
            guard isShowing, match?.page ?? true else { return }
            await pages.keepMatch(matchId, every: match?.isActive == true ? 60 : 300)
        }
        .task(id: isShowing && section == .table) {
            guard isShowing, section == .table, let table = match.flatMap({ session.tableId(ofLeague: $0.leagueId) }) else { return }
            await pages.keepTable(table)
        }
        .onAppear {
            AppAnalytics.screenView("match")
            if let match { AppAnalytics.matchOpened(sport: match.sport, status: match.status.rawValue) }
        }
    }

    /// What decides whether, and how often, the page is read.
    private struct Reading: Equatable {
        let page: Bool?, isActive: Bool?, isShowing: Bool
        init(match: Match?, isShowing: Bool) { page = match?.page; isActive = match?.isActive; self.isShowing = isShowing }
    }

    private func sections(_ match: Match) -> [Section] {
        guard match.layout == .versus else { return session.tableId(ofLeague: match.leagueId) == nil ? [.summary] : [.summary, .table] }
        var sections: [Section] = [.summary]
        if page?.lineups.isEmpty == false { sections.append(.lineups) }
        if page?.stats.isEmpty == false { sections.append(.stats) }
        if page?.players.isEmpty == false { sections.append(.players) }
        if session.tableId(ofLeague: match.leagueId) != nil { sections.append(.table) }
        return sections
    }

    private func label(_ section: Section, _ match: Match) -> String {
        switch section {
        case .summary: match.status == .scheduled ? "Preview" : "Summary"
        case .lineups: "Line-ups"
        case .stats: "Stats"
        case .players: "Players"
        case .table: match.sport == "tennis" ? "Ranking" : "Table"
        }
    }

    private func content(_ match: Match) -> some View {
        let sections = sections(match), shown = sections.contains(section) ? section : .summary
        return PageScroll {
            scoreCard(match).padding(.bottom, PageSize.gap)
            SectionPicker(options: sections, selection: Binding { shown } set: {
                section = $0
                AppAnalytics.pageSectionViewed(page: "match", section: "\($0)", sport: match.sport)
            }) { label($0, match) }
                .padding(.bottom, sections.count > 1 ? PageSize.gap : 0)
            switch shown {
            case .summary: summary(match)
            case .lineups: LineupsView(match: match, lineups: page?.lineups ?? [])
            case .stats: StatBars(match: match, stats: page?.stats ?? [])
            case .players: PlayerStats(match: match, tables: page?.players ?? [])
            case .table:
                if let id = session.tableId(ofLeague: match.leagueId) {
                    TableSection(tableId: id, only: teams(match), marked: Set(teams(match)), width: width)
                    if let openPage {
                        Button("All of \(match.league)") { openPage(.league(match.leagueId)) }.buttonStyle(.cardButton)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        // The rest of the page comes in after the score, often while the page is
        // still sliding in.
        .animation(.easeOut(duration: 0.2), value: page == nil)
        .onGeometryChange(for: CGFloat.self) { min($0.size.width, 680) - PageSize.inset * 2 } action: { width = $0 }
    }

    private func teams(_ match: Match) -> [Int] { match.layout == .versus ? match.sides.flatMap(\.follow) : [] }

    // MARK: The score

    private func scoreCard(_ match: Match) -> some View {
        VStack(spacing: touchSized ? 14 : 9) {
            if match.layout == .versus {
                MatchScoreboard(match: match, badge: touchSized ? 72 : 48, name: text, score: touchSized ? 72 : 40,
                                spacing: touchSized ? 12 : 7, longScoresBelow: touchSized, longScore: 5, openTeam: openTeam)
            } else {
                Text(match.name).font(.system(size: text + (touchSized ? 10 : 4), weight: .bold)).multilineTextAlignment(.center)
            }
            MatchClock(match: match, fontSize: touchSized ? text + 1 : text)
            let day = match.status == .live ? nil : match.startsAt.formatted(.dateTime.weekday().day().month())
            let event = [match.layout == .versus ? match.title : nil, match.stage, day].compactMap { $0 }.joined(separator: " · ")
            if !event.isEmpty {
                Text(event).font(.system(size: text - 1)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            if match.note != nil || match.detailLine != nil {
                VStack(spacing: 4) {
                    if let note = match.note { Text(note).fontWeight(.semibold) }
                    if let detail = match.detailLine { Text(detail).monospacedDigit().foregroundStyle(.secondary) }
                }
                .font(.system(size: text - 2))
                .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(touchSized ? 18 : 14)
        .cardSurface(radius: touchSized ? 28 : 20, tinted: true, source: WashSource(match))
    }

    /// Tapping a badge opens the team, where there's a page to open.
    private func openTeam(_ side: Match.Side) -> (() -> Void)? {
        guard let openPage, let team = session.pageTeam(of: side) else { return nil }
        return { openPage(.team(team)) }
    }

    // MARK: The story

    @ViewBuilder private func summary(_ match: Match) -> some View {
        let events = Array(session.timeline(for: match).reversed())
        if match.layout == .field, match.status != .scheduled {
            Leaderboard(match: match, limit: 20, fontSize: text, spacing: touchSized ? 14 : 8).pageCard().padding(.bottom, PageSize.gap)
        }
        if let now = match.cricket?.now {
            CricketMiddle(now: now, fontSize: text - 1, spacing: touchSized ? 8 : 5).pageCard().padding(.bottom, PageSize.gap)
        }
        if match.cricket != nil {
            CricketStory(match: match, fontSize: text - 1, spacing: touchSized ? 14 : 10).pageCard().padding(.bottom, PageSize.gap)
        }
        if !events.isEmpty {
            MatchEvents(events: events, sport: match.sport)
            Color.clear.frame(height: PageSize.gap)
        }
        if let form = page?.form, !form.isEmpty, match.status == .scheduled {
            CardHeader("Last five")
            FormView(match: match, form: form).padding(.bottom, PageSize.gap)
        }
        if let meetings = page?.meetings, !meetings.isEmpty {
            CardHeader("Past meetings")
            MeetingsView(match: match, meetings: meetings)
            Color.clear.frame(height: PageSize.gap)
        }
        if let venue = page?.venue {
            Label(venue, systemImage: "mappin.and.ellipse").scaledFont(PageSize.text - 1).foregroundStyle(.secondary)
                .padding(.horizontal, 14)
        } else if match.status == .scheduled, page == nil {
            Text("Everything that happens will show up here.").scaledFont(PageSize.text).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }
}

/// A competition's table, or the part of it some teams are in.
struct TableSection: View {
    let tableId: Int
    /// Only the tables with any of these in them. Empty for every table.
    var only: [Int] = []
    let marked: Set<Int>
    let width: CGFloat
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared

    // Whoever shows this keeps the table fresh (`keepTable`). Here a `task`
    // would go to every row.
    var body: some View {
        switch pages.table(tableId) {
        case .loading: PageMessage(kind: .loading)
        case .missing: PageMessage(kind: .empty("There's no table yet."))
        case .failed: PageMessage(kind: .failed { pages.retryTable(tableId) })
        case .ready(let page):
            let wanted = Set(only)
            let within = page.tables.filter { $0.rows.contains { row in row.team.map(wanted.contains) ?? false } }
            // The first one they're in: a poll before a conference.
            let shown = within.isEmpty ? page.tables : Array(within.prefix(1))
            ForEach(Array(shown.enumerated()), id: \.offset) { index, table in
                StandingsTable(table: table, notes: page.notes, scope: "\(index)", sport: session.catalog.sport(page.sport), marked: marked, width: width)
            }
        }
    }
}

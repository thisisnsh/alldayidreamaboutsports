import SwiftUI

/// One team: where it stands, its season match by match, and who plays for it.
struct TeamPageView: View {
    enum Section: Hashable { case fixtures, results, table, squad }

    let teamId: Int
    var isShowing = true
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @Environment(\.openPage) private var openPage
    @State private var chosen: Section?
    @State private var width: CGFloat = 330
    @State private var attempt = 0

    private var team: Team? { session.catalog.team(teamId) }
    private var leagueId: Int? { session.catalog.leagueId(ofTeam: teamId) }
    private var sport: Sport? { session.catalog.sportId(ofTeam: teamId).flatMap(session.catalog.sport) }
    private var tableId: Int? { leagueId.flatMap(session.tableId(ofLeague:)) }

    var body: some View {
        PageScroll {
            header.padding(.bottom, PageSize.gap)
            switch pages.team(teamId) {
            case .loading: PageMessage(kind: .loading)
            case .missing: PageMessage(kind: .empty("Nothing here yet."))
            case .failed: PageMessage(kind: .failed { attempt += 1 })
            case .ready(let page): content(page)
            }
        }
        .onGeometryChange(for: CGFloat.self) { min($0.size.width, 680) - PageSize.inset * 2 } action: { width = $0 }
        .task(id: "\(isShowing) \(attempt)") { if isShowing { await pages.keepTeam(teamId) } }
        // For the place in the header; the Table part reads the same one.
        .task(id: isShowing) { if isShowing, let tableId { await pages.keepTable(tableId) } }
        .onAppear { AppAnalytics.screenView("team") }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: touchSized ? 12 : 8) {
            CachedTeamLogo(url: team?.logo, size: touchSized ? 84 : 52, fallbackSymbol: SideLogo.fallback(sport), neutralBacking: team?.logo != nil)
            Text(team?.name ?? pages.team(teamId).value?.name ?? "").scaledFont(touchSized ? 24 : 17, .bold)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let standing {
                Text(standing).scaledFont(PageSize.text).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            FollowButton(teamId: teamId)
        }
        .frame(maxWidth: .infinity)
        .padding(touchSized ? 20 : 14)
        .cardSurface(radius: touchSized ? 28 : 20)
    }

    /// "2nd in Premier League · 11-5-1"
    private var standing: String? {
        let league = leagueId.flatMap(session.catalog.league)?.name
        let place = tableId.flatMap { pages.table($0).value?.place(of: teamId) }
        let where_ = place.map { "\(ordinal($0.rank)) in \($0.table.name ?? league ?? "the table")" } ?? league
        return [where_, pages.team(teamId).value?.record].compactMap { $0 }.joined(separator: " · ").trimmedNonEmpty
    }

    // MARK: Parts

    private func sections(_ page: TeamPage, _ fixtures: [TeamPage.Fixture]) -> [Section] {
        var sections: [Section] = []
        if !fixtures.isEmpty { sections.append(.fixtures) }
        if !page.results.isEmpty { sections.append(.results) }
        if tableId != nil { sections.append(.table) }
        if !page.squad.isEmpty || !page.injuries.isEmpty { sections.append(.squad) }
        return sections
    }

    private func label(_ section: Section) -> String {
        switch section {
        case .fixtures: "Fixtures"
        case .results: "Results"
        case .table: "Table"
        case .squad: "Squad"
        }
    }

    @ViewBuilder private func content(_ page: TeamPage) -> some View {
        let fixtures = page.fixtures(at: Date()), sections = sections(page, fixtures)
        if let first = sections.first {
            let shown = chosen.flatMap { sections.contains($0) ? $0 : nil } ?? first
            SectionPicker(options: sections, selection: Binding { shown } set: {
                chosen = $0
                AppAnalytics.pageSectionViewed(page: "team", section: "\($0)", sport: page.sport)
            }, label: label)
                .padding(.bottom, PageSize.gap)
            switch shown {
            case .fixtures: MonthList(matches: fixtures, sport: sport)
            case .results: MonthList(matches: page.results, sport: sport)
            case .table:
                if let tableId, let leagueId {
                    TableSection(tableId: tableId, only: [teamId], marked: [teamId], width: width)
                    if let openPage {
                        Button("All of \(session.catalog.league(leagueId)?.name ?? "the league")") { openPage(.league(leagueId)) }
                            .buttonStyle(.cardButton).frame(maxWidth: .infinity)
                    }
                }
            case .squad: squad(page)
            }
        } else {
            PageMessage(kind: .empty("Nothing here yet."))
        }
    }

    @ViewBuilder private func squad(_ page: TeamPage) -> some View {
        if !page.injuries.isEmpty {
            CardHeader("Injuries")
            CardRows(Array(page.injuries.enumerated()), id: \.offset, scope: "injuries") { _, injury in
                PersonRow(lead: nil, name: injury.name, detail: [injury.position, injury.what].compactMap { $0 }.joined(separator: " · ").trimmedNonEmpty,
                          trail: injury.status, trailDetail: injury.back.map { "Back \($0.formatted(Self.day))" })
            }
            Color.clear.frame(height: PageSize.gap)
        }
        ForEach(Array(page.squad.enumerated()), id: \.offset) { _, group in
            CardHeader(group.name)
            CardRows(Array(group.players.enumerated()), id: \.offset, scope: group.name) { _, player in
                // "Goalkeeper" under "Goalkeepers" says nothing.
                let position = player.position.flatMap { group.name.hasPrefix($0) ? nil : $0 }
                PersonRow(lead: player.number, name: player.name, detail: [position, player.country].compactMap { $0 }.joined(separator: " · ").trimmedNonEmpty,
                          trail: player.age.map { "\($0)" }, trailLabel: "age")
            }
            Color.clear.frame(height: PageSize.gap)
        }
    }

    /// A date without a time is the same day everywhere.
    private static let day: Date.FormatStyle = {
        var style = Date.FormatStyle().day().month(.abbreviated)
        style.timeZone = TimeZone(identifier: "UTC")!
        return style
    }()
}

/// Follow or unfollow, on a team's own page.
struct FollowButton: View {
    let teamId: Int
    @EnvironmentObject private var session: AppSession

    var body: some View {
        let isFollowed = session.prefs.followedIds.contains(teamId)
        Button {
            let ids = session.prefs.followedIds
            session.setFollowed(isFollowed ? ids.filter { $0 != teamId } : ids + [teamId])
        } label: {
            Label(isFollowed ? "Following" : "Follow", systemImage: isFollowed ? "checkmark" : "plus")
                .scaledFont(PageSize.text, .semibold)
                .foregroundStyle(isFollowed ? Color.secondary : Color.onAccent)
                .padding(.horizontal, touchSized ? 22 : 14)
                .frame(minHeight: touchSized ? 44 : 28)
                .background(Capsule().fill(isFollowed ? Color.primary.opacity(0.08) : Color.appAccent))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint(isFollowed ? "Unfollow" : "Follow for live scores and alerts")
    }
}

/// A season's matches, a card for each month.
private struct MonthList: View {
    let matches: [TeamPage.Fixture]
    let sport: Sport?

    private struct Month: Identifiable {
        let id: DateComponents
        var matches: [TeamPage.Fixture]
        var name: String { matches[0].startsAt.formatted(.dateTime.month(.wide).year()) }
    }

    private var months: [Month] {
        matches.reduce(into: []) { months, match in
            let id = Calendar.current.dateComponents([.year, .month], from: match.startsAt)
            if months.last?.id == id { months[months.count - 1].matches.append(match) } else { months.append(Month(id: id, matches: [match])) }
        }
    }

    var body: some View {
        ForEach(months) { month in
            CardHeader(month.name)
            CardRows(month.matches) { FixtureRow(match: $0, sport: sport) }
            Color.clear.frame(height: PageSize.gap)
        }
    }
}

/// "Sat 3   [badge] Chelsea, away · Premier League   15:00", or "2–1 W".
private struct FixtureRow: View {
    let match: TeamPage.Fixture
    let sport: Sport?
    @Environment(\.openPage) private var openPage
    @ScaledMetric(relativeTo: .body) private var text = PageSize.text

    var body: some View {
        if match.page, let openPage {
            Button { openPage(.match(match.id)) } label: { line }.buttonStyle(RowButtonStyle())
        } else {
            line
        }
    }

    private var score: String? { match.status == .finished ? match.score?.joined(separator: "–") : nil }

    private var line: some View {
        HStack(spacing: touchSized ? 10 : 8) {
            VStack(spacing: 0) {
                Text(match.startsAt.formatted(.dateTime.weekday(.abbreviated))).font(.system(size: text - 4, weight: .medium)).foregroundStyle(.secondary)
                Text(match.startsAt.formatted(.dateTime.day())).font(.system(size: text, weight: .semibold, design: .rounded)).monospacedDigit()
            }
            .frame(width: text * 2.1)
            CachedTeamLogo(url: match.opponent.logo, size: touchSized ? 28 : 20, fallbackSymbol: SideLogo.fallback(sport), neutralBacking: match.opponent.logo != nil)
            VStack(alignment: .leading, spacing: 1) {
                Text(match.opponent.name).font(.system(size: text, weight: .medium)).minimumScaleFactor(0.8)
                Text([match.home ? "Home" : "Away", match.league].compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: text - 3)).foregroundStyle(.secondary)
                if let score, score.isLongScore { LongScore(score: score) }
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            outcome
            if match.page, openPage != nil {
                Image(systemName: "chevron.right").font(.system(size: text - 5, weight: .semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, PageSize.padding)
        .padding(.vertical, touchSized ? 9 : 5)
        .frame(minHeight: touchSized ? 56 : 38)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var outcome: some View {
        switch match.status {
        case .off:
            Text("Called off").font(.system(size: text - 2)).foregroundStyle(.secondary)
        case .live:
            HStack(spacing: 5) {
                Circle().fill(Color.live).frame(width: 6, height: 6)
                Text("Live")
            }
            .font(.system(size: text - 1, weight: .semibold))
        case .scheduled:
            Text(match.timeConfirmed ? match.startsAt.formatted(date: .omitted, time: .shortened) : "Time to be confirmed")
                .font(.system(size: text - 1, design: .rounded)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).fixedSize()
        case .finished:
            HStack(spacing: 7) {
                VStack(alignment: .trailing, spacing: 0) {
                    if let score, !score.isLongScore {
                        Text(score).font(.system(size: text, weight: .bold, design: .rounded)).monospacedDigit()
                    }
                    if let note = match.note { Text(note).font(.system(size: text - 4)).foregroundStyle(.secondary) }
                }
                .fixedSize()
                if let result = match.result { ResultMark(result: result) }
            }
        }
    }
}

private struct PersonRow: View {
    let lead: String?
    let name: String
    let detail: String?
    let trail: String?
    var trailLabel: String?
    var trailDetail: String?

    var body: some View {
        HStack(spacing: 10) {
            if let lead {
                Text(lead).fontWeight(.semibold).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                    .frame(minWidth: touchSized ? 28 : 22, alignment: .trailing)
                    .accessibilityLabel("Number \(lead)")
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(name).fontWeight(.medium)
                if let detail { Text(detail).scaledFont(PageSize.text - 2.5).foregroundStyle(.secondary) }
            }
            .lineLimit(2)
            Spacer(minLength: 8)
            if let trail {
                VStack(alignment: .trailing, spacing: 1) {
                    HStack(spacing: 4) {
                        if let trailLabel { Text(trailLabel).scaledFont(PageSize.text - 3) }
                        Text(trail).monospacedDigit()
                    }
                    if let trailDetail { Text(trailDetail).scaledFont(PageSize.text - 3) }
                }
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .scaledFont(PageSize.text)
        .padding(.horizontal, PageSize.padding)
        .padding(.vertical, touchSized ? 8 : 5)
        .frame(minHeight: touchSized ? 46 : 32)
        .accessibilityElement(children: .combine)
    }
}

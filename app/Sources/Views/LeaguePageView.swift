import SwiftUI

/// One competition: its table, its top scorers, and its teams to follow.
struct LeaguePageView: View {
    enum Section: Hashable { case table, scorers, teams }

    let leagueId: Int
    /// The part it opens on.
    var first = Section.table
    var isShowing = true
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @State private var chosen: Section?
    @State private var width: CGFloat = 330

    private var league: League? { session.catalog.league(leagueId) }
    private var tableId: Int? { session.tableId(ofLeague: leagueId) }

    private var sections: [Section] {
        var sections: [Section] = []
        if tableId != nil { sections.append(.table) }
        if tableId.flatMap({ pages.table($0).value })?.leaders.isEmpty == false { sections.append(.scorers) }
        if league?.teams.isEmpty == false { sections.append(.teams) }
        return sections.isEmpty ? [.teams] : sections
    }

    var body: some View {
        let sections = sections
        let shown = [chosen, first].compactMap { $0 }.first(where: sections.contains) ?? sections[0]
        VStack(spacing: 0) {
            SectionPicker(options: sections, selection: Binding { shown } set: {
                chosen = $0
                AppAnalytics.pageSectionViewed(page: "league", section: "\($0)", sport: session.catalog.sport(ofLeague: leagueId)?.id ?? "")
            }) { $0 == .table ? "Table" : $0 == .scorers ? "Scorers" : teamsLabel }
                .padding(.horizontal, PageSize.inset)
                .padding(.vertical, 8)
                .frame(maxWidth: 680)
            switch shown {
            case .table:
                PageScroll {
                    if let season = tableId.flatMap({ pages.table($0).value })?.season {
                        Text(season).scaledFont(PageSize.text - 1).foregroundStyle(.secondary).padding(.horizontal, 14).padding(.bottom, 10)
                    }
                    if let tableId {
                        TableSection(tableId: tableId, marked: session.followedIds, width: width)
                    }
                }
            case .scorers:
                PageScroll {
                    ForEach(Array((tableId.flatMap { pages.table($0).value }?.leaders ?? []).enumerated()), id: \.offset) { _, leaders in
                        LeadersList(leaders: leaders)
                    }
                }
            case .teams:
                TeamList(place: .league(leagueId), inset: PageSize.inset, isShowing: isShowing) { _ in }
                    .frame(maxWidth: 680)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { min($0.size.width, 680) - PageSize.inset * 2 } action: { width = $0 }
        .task(id: isShowing) { if isShowing, let tableId { await pages.keepTable(tableId) } }
        .onAppear { AppAnalytics.screenView("league") }
    }

    private var teamsLabel: String {
        session.catalog.sport(ofLeague: leagueId)?.follow == "players" ? "Players" : "Teams"
    }
}

extension AppSession {
    /// What a page is called in a title bar.
    func title(of link: PageLink) -> String {
        switch link {
        case .match(let id): match(id, page: PageStore.shared.match(id).value)?.league ?? ""
        case .team(let id): catalog.leagueId(ofTeam: id).flatMap(catalog.league)?.name ?? ""
        case .league(let id):
            catalog.league(id)?.name ?? tableId(ofLeague: id).flatMap { PageStore.shared.table($0).value?.name } ?? ""
        }
    }
}

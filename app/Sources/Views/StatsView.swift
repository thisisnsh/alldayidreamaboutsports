import SwiftUI

/// Where everything followed stands: the part of each table it's in, and the
/// top scorers who play for it. The iPhone's Stats tab and the popover's Stats
/// page.
struct StatsView: View {
    static let screen = "stats"

    var isShowing = true
    let chooseTeams: () -> Void
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @State private var width: CGFloat = 330

    private struct Entry: Identifiable {
        let league: League
        let tableId: Int
        var id: Int { league.id }
    }

    /// Two competitions can share a table.
    private var entries: [Entry] {
        var seen: Set<Int> = []
        return session.followedTables.compactMap { league in
            session.tableId(ofLeague: league.id).flatMap { seen.insert($0).inserted ? Entry(league: league, tableId: $0) : nil }
        }
    }

    private struct Reading: Equatable { let tables: [Int], isShowing: Bool }

    var body: some View {
        let entries = entries
        Group {
            if entries.isEmpty {
                empty
            } else {
                PageScroll(spacing: PageSize.gap) {
                    ForEach(entries) { entry in
                        LeagueStats(league: entry.league, tableId: entry.tableId, width: width)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { min($0.size.width, 680) - PageSize.inset * 2 } action: { width = $0 }
        .task(id: Reading(tables: entries.map(\.tableId), isShowing: isShowing)) {
            guard isShowing else { return }
            await withTaskGroup(of: Void.self) { group in
                for entry in entries { group.addTask { @MainActor in await pages.keepTable(entry.tableId) } }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: touchSized ? 14 : 10) {
            Image(systemName: "chart.bar").font(.system(size: touchSized ? 44 : 28)).foregroundStyle(.secondary)
            if session.prefs.followedIds.isEmpty {
                Text("Follow a team to see where it stands").fontWeight(.medium)
            } else {
                Text("What you follow has no table yet").fontWeight(.medium)
                Text("Most leagues have one, and so do the tennis rankings.").scaledFont(PageSize.text - 1).foregroundStyle(.secondary)
            }
            Button("Choose teams", action: chooseTeams).buttonStyle(.cardButton)
        }
        .scaledFont(touchSized ? 17 : 13)
        .multilineTextAlignment(.center)
        .padding(24)
    }
}

/// One league: its name, which opens all of it, and the part that's about you.
private struct LeagueStats: View {
    let league: League
    let tableId: Int
    let width: CGFloat
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @Environment(\.openPage) private var openPage

    private var sport: Sport? { session.catalog.sport(ofLeague: league.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading.padding(.bottom, touchSized ? 10 : 7)
            switch pages.table(tableId) {
            case .loading: PageMessage(kind: .loading)
            case .missing: note("There's no table yet.")
            case .failed: PageMessage(kind: .failed { pages.retryTable(tableId) })
            case .ready(let page): content(page)
            }
        }
    }

    private var heading: some View {
        Button { openPage?(.league(league.id)) } label: {
            HStack(spacing: touchSized ? 10 : 7) {
                CachedTeamLogo(url: league.logo, size: touchSized ? 28 : 20, fallbackSymbol: Symbol.safe(sport?.icon ?? "list.number"), neutralBacking: league.logo != nil)
                Text(league.name).scaledFont(touchSized ? 19 : 14, .bold).lineLimit(2).multilineTextAlignment(.leading)
                Image(systemName: "chevron.right").scaledFont(touchSized ? 13 : 10, .semibold).foregroundStyle(.tertiary).accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, touchSized ? 6 : 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isHeader)
        .accessibilityHint("Opens the whole table")
    }

    @ViewBuilder private func content(_ page: TablePage) -> some View {
        let tables = page.excerpt(around: session.followedIds, eventsOnly: sport?.isEventsOnly ?? false)
        if tables.isEmpty { note("Nobody you follow is in this table right now.") }
        ForEach(Array(tables.enumerated()), id: \.offset) { index, table in
            StandingsTable(table: table, notes: page.notes, scope: "\(tableId) \(index)", sport: sport, marked: session.followedIds, width: width)
        }
        let teams = session.followedTeams.filter { session.catalog.leagueId(ofTeam: $0.id) == league.id }
        ForEach(Array(page.leaders(from: teams.map(\.name)).enumerated()), id: \.offset) { _, leaders in
            LeadersList(leaders: leaders, scope: "\(tableId)")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).scaledFont(PageSize.text).foregroundStyle(.secondary).pageCard()
    }
}

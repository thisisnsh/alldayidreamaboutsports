import SwiftUI

/// Where everything followed stands, a line for each league under its sport.
/// A line opens into the part of the table that's about you and the top scorers
/// who play for you. The iPhone's Stats tab and the popover's Stats page.
struct StatsView: View {
    static let screen = "stats"

    var isShowing = true
    let chooseTeams: () -> Void
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @ObservedObject private var open = ExpandedLeagues.shared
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

    private struct SportEntries: Identifiable {
        let sport: Sport?
        var entries: [Entry]
        var id: String { sport?.id ?? "" }
    }

    /// Sports and leagues both in the order they were followed.
    private func bySport(_ entries: [Entry]) -> [SportEntries] {
        entries.reduce(into: []) { groups, entry in
            let sport = session.catalog.sport(ofLeague: entry.league.id)
            if let index = groups.firstIndex(where: { $0.id == sport?.id ?? "" }) {
                groups[index].entries.append(entry)
            } else {
                groups.append(SportEntries(sport: sport, entries: [entry]))
            }
        }
    }

    /// With this few there's nothing to look through, so they start open.
    private static let fewLeagues = 2

    private struct Reading: Equatable { let tables: [Int], isShowing: Bool }

    var body: some View {
        let entries = entries
        Group {
            if entries.isEmpty {
                empty
            } else {
                PageScroll(spacing: PageSize.gap) {
                    let groups = bySport(entries), few = entries.count <= Self.fewLeagues
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: touchSized ? 8 : 6) {
                            if groups.count > 1, let sport = group.sport { CardHeader(sport.name).padding(.bottom, -4) }
                            ForEach(group.entries) { entry in
                                let isOpen = open.isExpanded(entry.id, usually: few)
                                LeagueStats(league: entry.league, tableId: entry.tableId, width: width, isOpen: isOpen) {
                                    open.set(entry.id, open: !isOpen)
                                }
                            }
                        }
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

/// Which leagues are folded out: whatever was tapped, kept while the app runs.
@MainActor
private final class ExpandedLeagues: ObservableObject {
    static let shared = ExpandedLeagues()

    @Published private var choices: [Int: Bool] = [:]

    func isExpanded(_ league: Int, usually: Bool) -> Bool { choices[league] ?? usually }

    func set(_ league: Int, open: Bool) { withAnimation(.easeOut(duration: 0.18)) { choices[league] = open } }
}

/// One league: a line with your teams' places, and what it folds out into.
private struct LeagueStats: View {
    let league: League
    let tableId: Int
    let width: CGFloat
    let isOpen: Bool
    let toggle: () -> Void
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @Environment(\.openPage) private var openPage

    private static let namedPlaces = 3

    private var sport: Sport? { session.catalog.sport(ofLeague: league.id) }
    private var eventsOnly: Bool { sport?.isEventsOnly ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line
            if isOpen {
                VStack(alignment: .leading, spacing: 0) {
                    switch pages.table(tableId) {
                    case .loading: PageMessage(kind: .loading)
                    case .missing: note("There's no table yet.")
                    case .failed: PageMessage(kind: .failed { pages.retryTable(tableId) })
                    case .ready(let page): content(page)
                    }
                }
                .padding(.top, touchSized ? 10 : 7)
                .transition(.opacity)
            }
        }
    }

    private var line: some View {
        Button(action: toggle) {
            HStack(spacing: touchSized ? 12 : 9) {
                CachedTeamLogo(url: league.logo, size: touchSized ? 30 : 22, fallbackSymbol: Symbol.safe(sport?.icon ?? "list.number"), neutralBacking: league.logo != nil)
                VStack(alignment: .leading, spacing: 2) {
                    Text(league.name).scaledFont(touchSized ? 16 : 13, .semibold)
                    if let places { Text(places).scaledFont(PageSize.text - 1).foregroundStyle(.secondary) }
                }
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Image(systemName: "chevron.down").scaledFont(touchSized ? 13 : 10, .semibold).foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, PageSize.padding)
            .padding(.vertical, touchSized ? 11 : 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardSurface(radius: PageSize.radius)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOpen ? "Open" : "Closed")
    }

    /// "Arsenal 1st, Chelsea 4th and 2 more". nil until it's read.
    private var places: String? {
        guard let page = pages.table(tableId).value else { return nil }
        let places = page.places(of: session.followedIds, eventsOnly: eventsOnly)
        guard let first = places.first else { return "Not in the table right now" }
        if eventsOnly { return "\(first.name) leads" }
        let named = places.prefix(Self.namedPlaces).map { "\($0.name) \(ordinal($0.rank))" }.joined(separator: ", ")
        return places.count > Self.namedPlaces ? "\(named) and \(places.count - Self.namedPlaces) more" : named
    }

    @ViewBuilder private func content(_ page: TablePage) -> some View {
        let tables = page.excerpt(around: session.followedIds, eventsOnly: eventsOnly)
        if tables.isEmpty { note("Nobody you follow is in this table right now.") }
        ForEach(Array(tables.enumerated()), id: \.offset) { index, table in
            StandingsTable(table: table, notes: page.notes, scope: "\(tableId) \(index)", sport: sport, marked: session.followedIds, width: width)
        }
        let teams = session.followedTeams.filter { session.catalog.leagueId(ofTeam: $0.id) == league.id }
        ForEach(Array(page.leaders(from: teams.map(\.name)).enumerated()), id: \.offset) { _, leaders in
            LeadersList(leaders: leaders, scope: "\(tableId)")
        }
        Button("Full table") { openPage?(.league(league.id)) }
            .buttonStyle(.cardButton)
            .frame(maxWidth: .infinity)
            .padding(.bottom, touchSized ? 14 : 10)
            .accessibilityHint("Opens \(league.name)")
    }

    private func note(_ text: String) -> some View {
        Text(text).scaledFont(PageSize.text).foregroundStyle(.secondary).pageCard().padding(.bottom, touchSized ? 14 : 10)
    }
}

import SwiftUI

/// The next 30 days of whatever is followed, a card for each day. Each app
/// draws its own rows, the same ones its other days have.
struct UpcomingList<Rows: View>: View {
    @ViewBuilder let rows: ([Match]) -> Rows
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @State private var attempt = 0

    private struct Reading: Equatable { let teams: [Int], attempt: Int }

    var body: some View {
        let teams = session.fixtureTeams
        LazyVStack(alignment: .leading, spacing: touchSized ? 14 : 10) {
            if isLoading(teams) {
                PageMessage(kind: .loading)
            } else {
                let days = Upcoming.byDay(session.upcomingMatches)
                ForEach(days) { day in
                    VStack(alignment: .leading, spacing: touchSized ? 8 : 6) {
                        CardHeader(title(of: day.id)).padding(.bottom, -7)
                        rows(day.matches)
                    }
                }
                if teams.contains(where: failed) {
                    PageMessage(kind: .failed { attempt += 1 })
                } else if days.isEmpty {
                    PageMessage(kind: .empty(MatchDay.upcoming.emptyMessage))
                }
                notes(teams)
            }
        }
        .task(id: Reading(teams: teams, attempt: attempt)) { await pages.keepTeams(teams) }
    }

    /// All at once, or the list would jump about while it fills.
    private func isLoading(_ teams: [Int]) -> Bool {
        teams.contains { if case .loading = pages.team($0) { true } else { false } }
    }

    private func failed(_ team: Int) -> Bool { if case .failed = pages.team(team) { true } else { false } }

    private func title(of day: Date) -> String {
        Calendar.current.isDateInTomorrow(day) ? MatchDay.tomorrow.title : day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    /// What isn't here, so that nobody waits for it.
    @ViewBuilder private func notes(_ teams: [Int]) -> some View {
        let short = session.sportsWithoutFixtures.map(\.name)
        VStack(alignment: .leading, spacing: 6) {
            if !short.isEmpty {
                Text("\(short.formatted()): matches appear here a day or two before.")
            }
            if teams.count == AppSession.maxFixtureTeams {
                Text("Showing the \(teams.count) teams you followed last.")
            }
        }
        .scaledFont(PageSize.text - 1)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
    }
}

extension AppSession {
    /// Following a whole college league shouldn't mean hundreds of files.
    static let maxFixtureTeams = 60

    /// Whose season to read for what's coming up, the latest followed first.
    var fixtureTeams: [Int] { Array(prefs.followedIds.reversed().filter(hasPage(team:)).prefix(Self.maxFixtureTeams)) }

    /// Followed sports nobody knows a month of.
    var sportsWithoutFixtures: [Sport] {
        let ids = Set(prefs.followedIds.filter { !hasPage(team: $0) }.compactMap(catalog.sportId(ofTeam:)))
        return catalog.sports.filter { ids.contains($0.id) }
    }

    var upcomingMatches: [Match] {
        Upcoming.matches(known: knownMatches, pages: fixtureTeams.compactMap { PageStore.shared.team($0).value }, catalog: catalog, now: Date())
    }
}

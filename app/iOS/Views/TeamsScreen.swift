import SwiftUI

/// What's followed, then everything else: sports, their leagues, and each
/// league's teams and table.
struct TeamsScreen: View {
    static let screen = "team_picker"
    @EnvironmentObject private var session: AppSession
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            level(nil)
                .tabRoot("Teams")
                .navigationDestination(for: TeamPlace.self) { place in
                    level(place)
                        .navigationTitle(session.catalog.title(of: place))
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) { FollowAllButton(place: place) }
                        }
                }
                .navigationDestination(for: PageLink.self) { LinkedPage(link: $0) }
        }
        .environment(\.openPage, OpenPage { path.append($0) })
    }

    @ViewBuilder private func level(_ place: TeamPlace?) -> some View {
        if case .league(let id) = place, session.tableId(ofLeague: id) != nil {
            LeaguePageView(leagueId: id, first: .teams).background(AppBackdrop())
        } else {
            TeamList(place: place) { path.append($0) }
                .padding(.top, place == nil ? 8 : 0)
                .mobileColumn()
                .background(AppBackdrop())
        }
    }
}

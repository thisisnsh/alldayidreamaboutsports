import SwiftUI

/// What's followed and everything that can be: sports, then leagues, then
/// teams. Saves on every tap.
struct TeamsScreen: View {
    static let screen = "team_picker"
    @EnvironmentObject private var session: AppSession
    @State private var path: [TeamPlace] = []

    var body: some View {
        NavigationStack(path: $path) {
            level(nil)
                .navigationTitle("Teams")
                .navigationDestination(for: TeamPlace.self) { place in
                    level(place)
                        .navigationTitle(session.catalog.title(of: place))
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) { FollowAllButton(place: place) }
                        }
                }
        }
    }

    private func level(_ place: TeamPlace?) -> some View {
        TeamList(place: place) { path.append($0) }
            .mobileColumn()
            .background(AppBackdrop())
    }
}

import SwiftUI

/// The popover's Teams page: what's followed and the sports, then a sport's
/// leagues, then a league's teams. Saves on every click.
struct TeamsPage: View {
    @EnvironmentObject var session: AppSession
    @State private var path: [TeamPlace] = []
    static let screen = "team_picker"

    var body: some View {
        VStack(spacing: 8) {
            if let place = path.last {
                PageHeader(title: session.catalog.title(of: place), backTitle: "Back", goBack: {
                    withAnimation(.easeOut(duration: 0.2)) { _ = path.removeLast() }
                }) {
                    FollowAllButton(place: place)
                }
            } else {
                PageHeader(title: "Teams")
            }
            TeamPicker(path: $path, inset: 12)
        }
    }
}

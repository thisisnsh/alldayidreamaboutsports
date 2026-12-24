import SwiftUI

/// The popover's Teams page: search everything, or pick a sport and browse its
/// leagues. Saves on every toggle.
struct TeamsPage: View {
    @EnvironmentObject var session: AppSession
    @State private var query = ""
    @State private var followingOnly = false
    static let screen = "team_picker"

    var body: some View {
        VStack(spacing: 8) {
            PageHeader(title: "Teams") {
                PillPicker(options: [false, true], selection: $followingOnly) {
                    $0 ? "Following" : "All"
                }
                .accessibilityLabel("Show teams")
            }
            TeamSearchField(query: $query)
                .padding(.horizontal, 12)
            if session.catalogState == .unavailable {
                DataStatusBanner(message: "Team list couldn't update", retrying: false) {
                    Task { await session.refreshCatalog() }
                }
                .padding(.horizontal, 12)
            }
            TeamPicker(query: query, columns: 4, compact: true, followingOnly: followingOnly, inset: 12)
        }
    }
}

import SwiftUI

/// Everything that can be followed. Saves on every tap.
struct TeamsScreen: View {
    static let screen = "team_picker"
    @EnvironmentObject private var session: AppSession
    @State private var query = ""
    @State private var followingOnly = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                TeamSearchField(query: $query).padding(.horizontal, 16)
                if session.catalogState == .unavailable {
                    DataStatusBanner(message: "Team list couldn't update") {
                        Task { await session.refreshCatalog() }
                    }
                    .padding(.horizontal, 16)
                }
                TeamPicker(query: query, columns: 3, followingOnly: followingOnly, inset: 16)
            }
            .mobileColumn()
            .background(AppBackdrop())
            .navigationTitle("Teams")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Toggle(isOn: $followingOnly) {
                        Label("Following only", systemImage: followingOnly ? "star.fill" : "star")
                    }
                }
            }
        }
    }
}

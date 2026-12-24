import SwiftUI

enum MobileTab: Hashable { case matches, teams, settings }

/// Where the iPhone app is. Shared, so a notification or a pinned score can
/// open its match.
@MainActor
final class MobileRouter: ObservableObject {
    static let shared = MobileRouter()

    @Published var tab: MobileTab = .matches
    /// The matches opened on top of the list.
    @Published var path: [Int] = []
    /// -1 yesterday, 0 today, 1 tomorrow.
    @Published var dayOffset = 0

    func open(matchId: Int?) {
        tab = .matches
        dayOffset = 0
        path = matchId.map { [$0] } ?? []
    }
}

/// The iPhone and iPad app: three tabs. The Mac's popover is in `Mac/Views`,
/// and neither uses the other's screens.
struct MobileTabs: View {
    @ObservedObject private var router = MobileRouter.shared

    var body: some View {
        TabView(selection: $router.tab) {
            MatchesScreen()
                .tabItem { Label("Matches", systemImage: "soccerball") }
                .tag(MobileTab.matches)
            TeamsScreen()
                .tabItem { Label("Teams", systemImage: "star") }
                .tag(MobileTab.teams)
            SettingsScreen()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(MobileTab.settings)
        }
        .onAppear { log(router.tab) }
        .onChange(of: router.tab) { _, tab in log(tab) }
    }

    private func log(_ tab: MobileTab) {
        switch tab {
        case .matches:
            AppAnalytics.screenView(MatchesScreen.screen)
        case .teams:
            AppAnalytics.teamPickerOpened()
            AppAnalytics.screenView(TeamsScreen.screen)
            Task { await AppSession.shared.refreshCatalog() }
        case .settings:
            AppAnalytics.settingsOpened()
            AppAnalytics.screenView(SettingsScreen.screen)
        }
    }
}

extension View {
    /// Readable on an iPad, full width on an iPhone.
    func mobileColumn() -> some View {
        frame(maxWidth: 680).frame(maxWidth: .infinity)
    }
}

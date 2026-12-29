import SwiftUI

enum MobileTab: Hashable { case matches, stats, teams, settings }

/// Where the iPhone app is. Shared, so a notification or a pinned score can
/// open its match.
@MainActor
final class MobileRouter: ObservableObject {
    static let shared = MobileRouter()

    @Published var tab: MobileTab = .matches
    /// The pages opened on top of the list: a match, one of its teams, their league.
    @Published var path: [PageLink] = []
    @Published var day = MatchDay.today
    /// The Matches tab has the calendar in place of its list.
    @Published var showsCalendar = false

    func toggleCalendar() { withAnimation(.easeOut(duration: 0.15)) { showsCalendar.toggle() } }

    /// A day of matches, picked in the calendar. Today comes with the days around it.
    func show(_ day: MatchDay) {
        AppAnalytics.dayViewed(day)
        withAnimation(.easeOut(duration: 0.15)) {
            self.day = day
            showsCalendar = false
        }
    }

    func open(matchId: Int?) {
        tab = .matches
        day = .today
        showsCalendar = false
        path = matchId.map { [.match($0)] } ?? []
    }
}

/// The iPhone and iPad app: four tabs. The Mac's popover is in `Mac/Views`,
/// and neither uses the other's screens.
struct MobileTabs: View {
    @ObservedObject private var router = MobileRouter.shared

    var body: some View {
        TabView(selection: $router.tab) {
            MatchesScreen()
                .tabItem { Label("Matches", systemImage: "soccerball") }
                .tag(MobileTab.matches)
            StatsScreen()
                .tabItem { Label("Stats", systemImage: "chart.bar") }
                .tag(MobileTab.stats)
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
        case .stats:
            AppAnalytics.screenView(StatsView.screen)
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

/// A match, a team or a league, pushed on top of either tab's list.
struct LinkedPage: View {
    let link: PageLink
    @EnvironmentObject private var session: AppSession
    /// The title can come with the page itself.
    @ObservedObject private var pages = PageStore.shared

    var body: some View {
        Group {
            switch link {
            case .match(let id): MatchScreen(matchId: id)
            case .team(let id): TeamPageView(teamId: id)
            case .league(let id): LeaguePageView(leagueId: id)
            }
        }
        .background(AppBackdrop())
        .navigationTitle(session.title(of: link))
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension View {
    /// The first page of a tab. The tab bar already says which one it is, so
    /// the name is only for VoiceOver and the way back.
    func tabRoot(_ name: String) -> some View {
        navigationTitle(name).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .navigationBar)
    }

    /// Readable on an iPad, full width on an iPhone.
    func mobileColumn() -> some View {
        frame(maxWidth: 680).frame(maxWidth: .infinity)
    }
}

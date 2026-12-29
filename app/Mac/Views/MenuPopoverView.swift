import SwiftUI

/// The popover's pages. After onboarding the popover is the whole app:
/// matches, stats, teams and settings all live in it, and nothing opens a window.
enum PopoverPage {
    case home, stats, teams, settings
}

/// Which popover page is showing. A shared object rather than view state so
/// AppKit entry points (the right-click menu, ⌘,) can navigate too.
@MainActor
final class PopoverRouter: ObservableObject {
    static let shared = PopoverRouter()

    @Published private(set) var page: PopoverPage = .home
    /// Whether the last move went deeper, so the slide runs the matching way.
    @Published private(set) var forward = true
    /// The home header is asking "Quit the app?" in place of its controls.
    @Published var confirmingQuit = false
    /// What the home page lists: today with the days around it, or a day picked
    /// in the calendar. Every open starts back on today.
    @Published var day = MatchDay.today
    /// The home page has the calendar in place of its list.
    @Published var showsCalendar = false
    /// A page opened on top of the others. Two teams can lead back to the same
    /// match, so where it is counts too.
    struct Pushed: Hashable {
        let depth: Int
        let link: PageLink
    }
    @Published private(set) var pushed: [Pushed] = []

    /// Open a match, a team or a league on top of whatever is showing.
    func open(_ link: PageLink) {
        confirmingQuit = false
        withAnimation(.easeOut(duration: 0.2)) { pushed.append(Pushed(depth: pushed.count, link: link)) }
    }

    func back() {
        guard !pushed.isEmpty else { return }
        withAnimation(.easeOut(duration: 0.2)) { _ = pushed.removeLast() }
    }

    /// The popover closed: nothing should go on reading a page nobody sees.
    func stopReading() {
        pushed = []
        showsCalendar = false
        if page == .stats { page = .home }
    }

    func toggleCalendar() { withAnimation(.easeOut(duration: 0.15)) { showsCalendar.toggle() } }

    /// A day of matches, picked in the calendar.
    func show(_ day: MatchDay) {
        AppAnalytics.dayViewed(day)
        withAnimation(.easeOut(duration: 0.15)) {
            self.day = day
            showsCalendar = false
        }
    }

    func go(_ page: PopoverPage) {
        if !pushed.isEmpty { withAnimation(.easeOut(duration: 0.2)) { pushed = [] } }
        guard page != self.page else { return }
        confirmingQuit = false
        move(to: page)
    }

    private func move(to page: PopoverPage) {
        forward = page != .home
        withAnimation(.easeOut(duration: 0.2)) { self.page = page }
        switch page {
        case .home:
            AppAnalytics.screenView(MenuPopoverView.screen)
        case .stats:
            AppAnalytics.screenView(StatsView.screen)
        case .teams:
            AppAnalytics.teamPickerOpened()
            AppAnalytics.screenView(TeamsPage.screen)
            Task { await AppSession.shared.refreshCatalog() }
        case .settings:
            AppAnalytics.settingsOpened()
            AppAnalytics.screenView(SettingsPage.screen)
        }
    }

    /// Ask before quitting: brings up the home header's confirmation. Inline
    /// rather than an alert — an alert window takes focus and the transient
    /// popover would close underneath it.
    func askToQuit() {
        pushed = []
        guard page != .home else {
            withAnimation(.easeOut(duration: 0.15)) { confirmingQuit = true }
            return
        }
        // Before the move, not after: a home page that's just being put in
        // misses a change made right behind it, and shows its usual header.
        confirmingQuit = true
        move(to: .home)
    }

    /// Jump without animation — used just before the popover shows, so it
    /// never opens mid-slide.
    func reset(to page: PopoverPage = .home) {
        confirmingQuit = false
        day = .today
        showsCalendar = false
        forward = true
        pushed = []
        self.page = page
    }
}

/// The menu bar popover: a fixed-size frame that swaps between pages. One size
/// for every page: resizing a shown NSPopover shakes everything in it. Mac only:
/// the iPhone has its own screens in `iOS/Views`.
struct MenuPopoverView: View {
    @EnvironmentObject var session: AppSession
    @ObservedObject private var router = PopoverRouter.shared
    /// The analytics screen name for the home page. The `screen_view` itself is
    /// fired by `MenuPopoverController.showMenu()` — the hosting controller is
    /// built once and reused, so `.onAppear` here would only fire once a launch.
    static let screen = "menu"
    static let width: CGFloat = 360
    static let height: CGFloat = 540

    var body: some View {
        LevelStack(path: router.pushed) { pushed, isShowing in
            if let pushed {
                PushedPage(link: pushed.link, isShowing: isShowing)
            } else {
                ZStack {
                    switch router.page {
                    case .home: HomePage().transition(slide)
                    case .stats: StatsPage(isShowing: isShowing).transition(slide)
                    case .teams: TeamsPage().transition(slide)
                    case .settings: SettingsPage().transition(slide)
                    }
                }
            }
        }
        .environment(\.openPage, OpenPage { router.open($0) })
        .frame(width: Self.width, height: Self.height)
        .clipped()
        .background(AppBackdrop(overMaterial: true))
        .appTheme(session.prefs.settings)
        .respectReducedMotion()
    }

    private var slide: AnyTransition {
        .asymmetric(
            insertion: .move(edge: router.forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: router.forward ? .leading : .trailing).combined(with: .opacity)
        )
    }
}

/// A match, a team or a league under the popover's header.
private struct PushedPage: View {
    let link: PageLink
    let isShowing: Bool
    @EnvironmentObject private var session: AppSession
    /// The title can come with the page itself.
    @ObservedObject private var pages = PageStore.shared

    var body: some View {
        VStack(spacing: 4) {
            PageHeader(title: session.title(of: link), backTitle: "Back", goBack: { PopoverRouter.shared.back() }) {
                // A pinned score reads today's list.
                if case .match(let id) = link, session.matches.contains(where: { $0.id == id }) { PinIconButton(matchId: id) }
            }
            switch link {
            case .match(let id): MatchPageView(matchId: id, isShowing: isShowing)
            case .team(let id): TeamPageView(teamId: id, isShowing: isShowing)
            case .league(let id): LeaguePageView(leagueId: id, isShowing: isShowing)
            }
        }
    }
}

private struct PinIconButton: View {
    let matchId: Int
    @ObservedObject private var capsules = PinnedCapsuleManager.shared

    var body: some View {
        let pinned = capsules.isPinned(matchId)
        ToolbarIconButton(symbol: pinned ? "pin.slash" : "pin", help: pinned ? "Close the pinned score" : "Pin the score in a corner of the screen", size: 13) {
            capsules.toggle(matchId: matchId)
        }
    }
}

/// Header of a pushed page: a back button (to the matches, unless the page has
/// levels of its own), the page title centered, and an optional control on the
/// right.
struct PageHeader<Trailing: View>: View {
    let title: String
    var backTitle = "Matches"
    var goBack: () -> Void = { PopoverRouter.shared.go(.home) }
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ZStack {
            Text(title).font(.system(size: 15, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                // Clear of what's on either side.
                .padding(.horizontal, 84)
            HStack {
                Button(action: goBack) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold))
                        Text(backTitle)
                    }
                    .font(.system(size: 13))
                }
                .buttonStyle(.hoverHighlight)
                Spacer()
                // Lines up with the 16pt inset of the pages' content; the back
                // button gets its inset from its own hover pad.
                trailing.padding(.trailing, 8)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

/// A bare SF Symbol button for the popover's toolbars.
struct ToolbarIconButton: View {
    let symbol: String
    let help: String
    var size: CGFloat = 14
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: size < 14 ? .semibold : .regular))
                .frame(width: 28, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(hovering ? 0.1 : 0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

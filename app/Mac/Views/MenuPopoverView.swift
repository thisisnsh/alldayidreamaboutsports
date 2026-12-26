import SwiftUI

/// The popover's pages. After onboarding the popover is the whole app:
/// matches, teams and settings all live in it, and nothing opens a window.
enum PopoverPage {
    case home, teams, settings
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
    /// The day the home page lists: -1 yesterday, 0 today, 1 tomorrow. Every
    /// open starts back on today.
    @Published var dayOffset = 0

    func go(_ page: PopoverPage) {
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
        dayOffset = 0
        forward = true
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
        ZStack {
            switch router.page {
            case .home: HomePage().transition(slide)
            case .teams: TeamsPage().transition(slide)
            case .settings: SettingsPage().transition(slide)
            }
        }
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

/// A compact two-or-more segment switch for a header row ("All |
/// Following"). Hand-rolled rather than
/// `.pickerStyle(.segmented)`: at caption size AppKit's segmented control
/// brings chrome (and a fixed height) far too heavy for a menu row, and always
/// uses the system's accent instead of the theme's.
struct PillPicker<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String
    /// Equal segments, edge to edge.
    var stretches = false
    var onSelect: (Option) -> Void = { _ in }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                Segment(title: label(option), selected: selection == option, stretches: stretches) {
                    onSelect(option)
                    withAnimation(.easeOut(duration: 0.15)) { selection = option }
                }
            }
        }
        .padding(2)
        .background(
            Capsule().fill(Color.primary.opacity(0.07))
        )
    }

    private struct Segment: View {
        let title: String
        let selected: Bool
        let stretches: Bool
        let action: () -> Void
        @Environment(\.look) private var look
        @State private var hovering = false

        var body: some View {
            Button(action: action) {
                Text(title)
                    .lineLimit(1)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .opacity(selected ? 1 : 0.75)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .frame(maxWidth: stretches ? .infinity : nil)
                    .background(
                        Capsule()
                            .fill(selected ? look.theme.buttonFill.opacity(look.theme == .plain ? 0.15 : 0.3) : Color.primary.opacity(hovering ? 0.06 : 0))
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityValue(selected ? "Selected" : "Not selected")
        }
    }
}

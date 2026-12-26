import SwiftUI

// Choosing what to follow, one thing per screen: what's followed and the
// sports, then a sport's leagues, then a league's teams. Shared by the iPhone's
// Teams tab, the popover's Teams page and both welcome screens.

/// A level below the list of sports.
enum TeamPlace: Hashable {
    case sport(String)
    case league(Int)
}

extension CatalogIndex {
    /// Where a sport leads. With one league there's nothing to choose between.
    func place(for sport: Sport) -> TeamPlace {
        sport.leagues.count == 1 && !sport.isEventsOnly ? .league(sport.leagues[0].id) : .sport(sport.id)
    }

    func title(of place: TeamPlace) -> String {
        switch place {
        case .sport(let id): sport(id)?.name ?? ""
        case .league(let id): league(id)?.name ?? ""
        }
    }
}

struct TeamSearchField: View {
    @Binding var query: String
    var prompt = "Search teams, players and sports"

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").opacity(0.5)
            TextField(prompt, text: $query)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.leading)
                .autocorrectionDisabled()
                .accessibilityLabel("Search")
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, touchSized ? 12 : 8)
        .cardSurface(radius: touchSized ? 22 : 16)
    }
}

/// A font that follows the iPhone's text size setting. The Mac has none, so
/// there it's just the size.
private struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(_ size: CGFloat, _ weight: Font.Weight) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
    }

    func body(content: Content) -> some View { content.font(.system(size: size, weight: weight)) }
}

extension View {
    func scaledFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size, weight))
    }
}

/// Fingers need bigger targets than a pointer.
private var touchSized: Bool {
    #if os(iOS)
    true
    #else
    false
    #endif
}

/// Every level in one place, for screens without a navigation bar. The levels
/// underneath stay as they were left: their scroll position and their search.
/// Whoever shows it draws the title and the way back.
struct TeamPicker: View {
    @Binding var path: [TeamPlace]
    var inset: CGFloat = 0

    var body: some View {
        ZStack {
            level(nil, depth: 0)
            ForEach(Array(path.enumerated()), id: \.element) { index, place in
                level(place, depth: index + 1)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .clipped()
    }

    private func level(_ place: TeamPlace?, depth: Int) -> some View {
        let isTop = depth == path.count
        return TeamList(place: place, inset: inset, isShowing: isTop) { next in
            withAnimation(.easeOut(duration: 0.2)) { path.append(next) }
        }
        .opacity(isTop ? 1 : 0)
        .disabled(!isTop)
        .accessibilityHidden(!isTop)
    }
}

/// The title of a level on the welcome screens, where there's no header for it.
struct TeamPlaceBar: View {
    @EnvironmentObject private var session: AppSession
    @Binding var path: [TeamPlace]
    /// Off where the screen has its own back button.
    var showsBack = true

    var body: some View {
        if let place = path.last {
            HStack(spacing: 8) {
                if showsBack {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { _ = path.removeLast() }
                    } label: {
                        Image(systemName: "chevron.left").scaledFont(15, .semibold).contentShape(Rectangle())
                    }
                    .buttonStyle(.hoverHighlight)
                    .accessibilityLabel("Back")
                }
                Text(session.catalog.title(of: place)).scaledFont(22, .bold)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                FollowAllButton(place: place)
            }
        }
    }
}

/// One level, with a search field when there's a lot in it. A search covers
/// that level and everything below.
struct TeamList: View {
    @EnvironmentObject private var session: AppSession
    /// nil: what's followed, then every sport.
    let place: TeamPlace?
    var inset: CGFloat = 16
    /// False while another level covers this one.
    var isShowing = true
    let open: (TeamPlace) -> Void
    @State private var query = ""
    /// What was followed when this level came up, newest first. Something
    /// unfollowed here stays in the list, so a slip can be put right.
    @State private var listed: [Int] = []
    @State private var showsAllFollowed = false

    /// A search for "a" would otherwise list two thousand teams.
    private static let maxResults = 120
    /// Fewer than this and the whole list can be read at a glance.
    private static let searchable = 30
    /// The sports shouldn't end up far below a long list.
    private static let followedPreview = 5

    private var catalog: CatalogIndex { session.catalog }
    private var words: [Substring] { CatalogIndex.words(query) }

    /// The sport and leagues this level covers.
    private var sports: [Sport] {
        switch place {
        case nil: catalog.sports
        case .sport(let id): catalog.sport(id).map { [$0] } ?? []
        case .league(let id): catalog.sport(ofLeague: id).map { [$0] } ?? []
        }
    }

    private func leagues(in sport: Sport) -> [League] {
        if case .league(let id) = place { sport.leagues.filter { $0.id == id } } else { sport.leagues }
    }

    private var isSearchable: Bool {
        place == nil || sports.reduce(0) { $0 + leagues(in: $1).reduce(0) { $0 + $1.teams.count } } > Self.searchable
    }

    private var prompt: String {
        place.map { "Search \(catalog.title(of: $0))" } ?? "Search teams, players and sports"
    }

    var body: some View {
        VStack(spacing: 6) {
            if isSearchable {
                TeamSearchField(query: $query, prompt: prompt).padding(.horizontal, inset)
            }
            if place == nil, session.catalogState == .unavailable, !catalog.isEmpty {
                DataStatusBanner(message: "Team list couldn't update") { Task { await session.refreshCatalog() } }
                    .padding(.horizontal, inset)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if catalog.isEmpty { unavailable } else if words.isEmpty { browse } else { results }
                }
                .padding(.horizontal, inset)
                .padding(.top, 10)
                .padding(.bottom, 20)
            }
            #if os(iOS)
            .scrollDismissesKeyboard(.immediately)
            #endif
            // Content fades out as it slides up under the row above.
            .mask(
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 12)
                    // And runs on under the tab bar.
                    Rectangle().ignoresSafeArea(edges: .bottom)
                }
            )
        }
        .onAppear(perform: relist)
        .onChange(of: isShowing) { _, showing in if showing { relist() } }
    }

    private func relist() { listed = session.prefs.followedIds.reversed() }

    // MARK: Browsing

    @ViewBuilder private var browse: some View {
        switch place {
        case nil:
            following
            header("Sports")
            rows(catalog.sports) { sportRow($0) }
        case .sport(let id):
            if let sport = catalog.sport(id) {
                if sport.isEventsOnly {
                    let events = sport.leagues.flatMap(\.teams)
                    rows(events) { TeamRow(team: $0, sport: sport) }
                    note("Follow \(events.count == 1 ? "it" : "one") to see every event.")
                } else {
                    rows(sport.leagues) { leagueRow($0, sport: sport) }
                }
            }
        case .league(let id):
            if let league = catalog.league(id), let sport = catalog.sport(ofLeague: id) {
                if league.teams.isEmpty { note("Nothing here yet") }
                rows(league.teams) { TeamRow(team: $0, sport: sport) }
            }
        }
    }

    @ViewBuilder private var following: some View {
        let known = Set(listed)
        let teams = (session.prefs.followedIds.reversed().filter { !known.contains($0) } + listed).compactMap(catalog.team)
        if !teams.isEmpty {
            let folds = teams.count > Self.followedPreview + 1
            header("Following")
            rows(folds && !showsAllFollowed ? Array(teams.prefix(Self.followedPreview)) : teams) { teamRowWithPlace($0) }
            if folds {
                Button(showsAllFollowed ? "Show fewer" : "Show all \(teams.count)") {
                    withAnimation(.easeOut(duration: 0.15)) { showsAllFollowed.toggle() }
                }
                .scaledFont(touchSized ? 15 : 12, .medium)
                .buttonStyle(.hoverHighlight)
                .frame(maxWidth: .infinity, minHeight: touchSized ? 44 : 32)
            }
            Color.clear.frame(height: 18)
        }
    }

    private func sportRow(_ sport: Sport) -> some View {
        let count = session.prefs.followedIds.reduce(0) { $0 + (catalog.sportId(ofTeam: $1) == sport.id ? 1 : 0) }
        return PlaceRow(title: sport.name, detail: count > 0 ? "\(count) followed" : nil) {
            Image(systemName: Symbol.safe(sport.icon)).scaledFont(touchSized ? 18 : 14)
        } action: { open(catalog.place(for: sport)) }
    }

    private func leagueRow(_ league: League, sport: Sport) -> some View {
        let count = session.prefs.followedIds.reduce(0) { $0 + (catalog.leagueId(ofTeam: $1) == league.id ? 1 : 0) }
        return PlaceRow(title: league.name, detail: count > 0 ? "\(count) followed" : league.country) {
            CachedTeamLogo(url: league.logo, size: TeamRow.badge, fallbackSymbol: Symbol.safe(sport.icon), neutralBacking: league.logo != nil)
        } action: { open(.league(league.id)) }
    }

    /// Away from its league a name can be two teams: India plays more than one sport.
    @ViewBuilder private func teamRowWithPlace(_ team: Team) -> some View {
        if let sport = catalog.sportId(ofTeam: team.id).flatMap(catalog.sport) {
            let league = catalog.leagueId(ofTeam: team.id).flatMap(catalog.league)?.name
            TeamRow(team: team, sport: sport, detail: sport.isEventsOnly ? sport.name : [sport.name, league].compactMap { $0 }.joined(separator: " · "))
        }
    }

    // MARK: Searching

    @ViewBuilder private var results: some View {
        let words = words
        let named = { (name: String) in
            let name = CatalogIndex.fold(name)
            return words.allSatisfy { name.contains($0) }
        }
        let foundSports = place == nil ? catalog.sports.filter { named($0.name) } : []
        let foundLeagues = isLeague ? [] : sports.filter { !$0.isEventsOnly }.flatMap(\.leagues).filter { named($0.name) }
        let found = sports.flatMap { leagues(in: $0) }.flatMap(\.teams).filter { catalog.matches($0, query: words) }
        // "India" means India before Indiana.
        let exact = found.filter { CatalogIndex.words($0.name) == words }, exactIds = Set(exact.map(\.id))
        let teams = Array((exact + found.filter { !exactIds.contains($0.id) }).prefix(Self.maxResults))
        if foundSports.isEmpty, foundLeagues.isEmpty, teams.isEmpty {
            message(symbol: "magnifyingglass", "Nothing found", "Try another name or clear your search.")
        }
        if !foundSports.isEmpty {
            header("Sports")
            rows(foundSports) { sportRow($0) }
            Color.clear.frame(height: 18)
        }
        if !foundLeagues.isEmpty {
            header("Leagues")
            rows(foundLeagues) { league in
                if let sport = catalog.sport(ofLeague: league.id) { leagueRow(league, sport: sport) }
            }
            Color.clear.frame(height: 18)
        }
        if !teams.isEmpty {
            if !isLeague { header("Teams, players and events") }
            rows(teams) { teamRowWithPlace($0) }
            if teams.count == Self.maxResults { note("Type more to narrow this down.") }
        }
    }

    private var isLeague: Bool { if case .league = place { true } else { false } }

    // MARK: Pieces

    private func header(_ title: String) -> some View {
        Text(title)
            .scaledFont(touchSized ? 15 : 12, .semibold)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.bottom, 7)
            .accessibilityAddTraits(.isHeader)
    }

    /// One card, drawn a row at a time: a league can have hundreds of teams.
    private func rows<Item: Identifiable>(_ items: [Item], @ViewBuilder row: @escaping (Item) -> some View) -> some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            row(item).modifier(CardSlice(isFirst: index == 0, isLast: index == items.count - 1))
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).scaledFont(touchSized ? 13 : 12).foregroundStyle(.secondary)
            .padding(.horizontal, 14).padding(.vertical, 10)
    }

    @ViewBuilder private var unavailable: some View {
        if session.catalogState == .loading {
            message(progress: true, "Loading teams…")
        } else {
            VStack(spacing: 8) {
                Text("Team list unavailable").fontWeight(.semibold)
                Button("Try again") { Task { await session.refreshCatalog() } }.buttonStyle(.cardButton)
            }
            .scaledFont(13).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity).padding(.vertical, 30)
        }
    }

    private func message(symbol: String? = nil, progress: Bool = false, _ title: String, _ text: String? = nil) -> some View {
        VStack(spacing: 8) {
            if progress { ProgressView().controlSize(.small) }
            if let symbol { Image(systemName: symbol).scaledFont(24) }
            Text(title).fontWeight(.semibold)
            if let text { Text(text) }
        }
        .scaledFont(13)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }
}

/// Follows a whole league, or unfollows it once all of it is followed. Empty
/// for anything but a league, and for one too big to mean it.
struct FollowAllButton: View {
    @EnvironmentObject private var session: AppSession
    let place: TeamPlace

    /// Following 365 college teams is never what someone meant to tap.
    private static let limit = 60

    var body: some View {
        if case .league(let id) = place, let league = session.catalog.league(id), (2 ... Self.limit).contains(league.teams.count) {
            let followed = session.followedIds
            let missing = league.teams.map(\.id).filter { !followed.contains($0) }
            Button(missing.isEmpty ? "Unfollow all" : "Follow all") {
                // One `setFollowed` call, not one per team: each one saves,
                // logs and reads scores.
                if missing.isEmpty {
                    let ids = Set(league.teams.map(\.id))
                    AppAnalytics.leagueUnfollowAll(leagueId: league.id, count: ids.count)
                    session.setFollowed(session.prefs.followedIds.filter { !ids.contains($0) })
                } else {
                    AppAnalytics.leagueFollowAll(leagueId: league.id, count: missing.count)
                    session.setFollowed(session.prefs.followedIds + missing)
                }
            }
            #if os(macOS)
            .font(.system(size: 12, weight: .medium))
            .buttonStyle(.hoverHighlight)
            #endif
            .fixedSize()
        }
    }
}

// MARK: - Rows

/// A row's share of the card it's in.
private struct CardSlice: ViewModifier {
    let isFirst: Bool
    let isLast: Bool
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let radius: CGFloat = touchSized ? 24 : 16
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isFirst ? radius : 0, bottomLeadingRadius: isLast ? radius : 0,
            bottomTrailingRadius: isLast ? radius : 0, topTrailingRadius: isFirst ? radius : 0, style: .continuous
        )
        content
            .background(shape.fill(look.card(scheme)))
            .overlay(alignment: .bottom) {
                // Starts under the name, not the badge.
                if !isLast { Divider().opacity(0.6).padding(.leading, TeamRow.badge + 26).padding(.trailing, 14) }
            }
            .clipShape(shape)
    }
}

/// A sport or a league: opens what's in it.
private struct PlaceRow<Icon: View>: View {
    let title: String
    let detail: String?
    @ViewBuilder let icon: Icon
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon.frame(width: TeamRow.badge, height: TeamRow.badge).accessibilityHidden(true)
                Text(title).scaledFont(touchSized ? 17 : 13, .medium).lineLimit(2)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail).scaledFont(touchSized ? 14 : 11).foregroundStyle(.secondary).lineLimit(1)
                }
                Image(systemName: "chevron.right").scaledFont(touchSized ? 12 : 10, .semibold).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14)
            .padding(.vertical, touchSized ? 8 : 5)
            .frame(minHeight: touchSized ? 54 : 40)
            .background(Color.primary.opacity(hovering ? 0.05 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Something to follow. The whole row is the switch.
private struct TeamRow: View {
    static let badge: CGFloat = touchSized ? 34 : 26

    @EnvironmentObject private var session: AppSession
    let team: Team
    let sport: Sport
    var detail: String?
    @Environment(\.look) private var look
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var hovering = false

    var body: some View {
        let isFollowed = session.prefs.followedIds.contains(team.id)
        Button {
            let ids = session.prefs.followedIds
            session.setFollowed(isFollowed ? ids.filter { $0 != team.id } : ids + [team.id])
        } label: {
            HStack(spacing: 12) {
                // The white backing is for badges drawn in black.
                CachedTeamLogo(url: team.logo, size: Self.badge, fallbackSymbol: SideLogo.fallback(sport), neutralBacking: team.logo != nil)
                VStack(alignment: .leading, spacing: 2) {
                    Text(team.name).scaledFont(touchSized ? 17 : 13, .medium).lineLimit(2)
                    if let detail {
                        Text(detail).scaledFont(touchSized ? 13 : 11).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                pill(isFollowed)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14)
            .padding(.vertical, touchSized ? 9 : 6)
            .frame(minHeight: touchSized ? 56 : 42)
            .background(Color.primary.opacity(hovering ? 0.05 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([team.name, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityValue(isFollowed ? "Following" : "Not followed")
        .accessibilityHint(isFollowed ? "Unfollow" : "Follow for live scores and alerts")
        .accessibilityAddTraits(isFollowed ? [.isButton, .isSelected] : .isButton)
    }

    private func pill(_ isFollowed: Bool) -> some View {
        HStack(spacing: 4) {
            // Names in very large text need the room.
            if textSize.isAccessibilitySize {
                Image(systemName: isFollowed ? "checkmark" : "plus")
            } else {
                if isFollowed { Image(systemName: "checkmark").scaledFont(touchSized ? 11 : 9, .bold) }
                Text(isFollowed ? "Following" : "Follow")
            }
        }
        .scaledFont(touchSized ? 14 : 11, .semibold)
        .foregroundStyle(isFollowed ? Color.secondary : look.theme.accent)
        .padding(.horizontal, touchSized ? 13 : 10)
        .padding(.vertical, touchSized ? 7 : 4)
        .background(Capsule().fill(isFollowed ? Color.primary.opacity(0.07) : look.theme.accent.opacity(0.16)))
        .fixedSize()
    }
}

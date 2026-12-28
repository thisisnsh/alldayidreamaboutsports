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

/// Every level in one place, for screens without a navigation bar. Whoever
/// shows it draws the title and the way back.
struct TeamPicker: View {
    @Binding var path: [TeamPlace]
    var inset: CGFloat = 0
    @EnvironmentObject private var session: AppSession
    @Environment(\.openPage) private var openPage

    var body: some View {
        LevelStack(path: path) { place, isShowing in
            if openPage != nil, case .league(let id) = place, session.tableId(ofLeague: id) != nil {
                LeaguePageView(leagueId: id, first: .teams, isShowing: isShowing)
            } else {
                TeamList(place: place, inset: inset, isShowing: isShowing) { next in
                    withAnimation(.easeOut(duration: 0.2)) { path.append(next) }
                }
            }
        }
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
    @Environment(\.openPage) private var openPage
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
            .fadesUnderHeading()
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
            tables
            CardHeader("Sports")
            CardRows(catalog.sports) { sportRow($0) }
        case .sport(let id):
            if let sport = catalog.sport(id) {
                if sport.isEventsOnly {
                    let events = sport.leagues.flatMap(\.teams)
                    CardRows(events) { TeamRow(team: $0, sport: sport) }
                    note("Follow \(events.count == 1 ? "it" : "one") to see every event.")
                } else {
                    CardRows(sport.leagues) { leagueRow($0, sport: sport) }
                }
            }
        case .league(let id):
            if let league = catalog.league(id), let sport = catalog.sport(ofLeague: id) {
                if league.teams.isEmpty { note("Nothing here yet") }
                CardRows(league.teams) { TeamRow(team: $0, sport: sport) }
            }
        }
    }

    @ViewBuilder private var following: some View {
        let known = Set(listed)
        let teams = (session.prefs.followedIds.reversed().filter { !known.contains($0) } + listed).compactMap(catalog.team)
        if !teams.isEmpty {
            let folds = teams.count > Self.followedPreview + 1
            CardHeader("Following")
            CardRows(folds && !showsAllFollowed ? Array(teams.prefix(Self.followedPreview)) : teams) { teamRowWithPlace($0) }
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

    /// The tables of the leagues you follow something in, a tap away.
    @ViewBuilder private var tables: some View {
        let leagues = Array(session.followedTables.prefix(Self.followedPreview))
        if let openPage, !leagues.isEmpty {
            CardHeader("Tables")
            CardRows(leagues) { league in
                let sport = catalog.sport(ofLeague: league.id)
                PlaceRow(title: league.name, detail: sport?.name) {
                    CachedTeamLogo(url: league.logo, size: rowBadge, fallbackSymbol: Symbol.safe(sport?.icon ?? "list.number"), neutralBacking: league.logo != nil)
                } action: { openPage(.league(league.id)) }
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
            CachedTeamLogo(url: league.logo, size: rowBadge, fallbackSymbol: Symbol.safe(sport.icon), neutralBacking: league.logo != nil)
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
            CardHeader("Sports")
            CardRows(foundSports) { sportRow($0) }
            Color.clear.frame(height: 18)
        }
        if !foundLeagues.isEmpty {
            CardHeader("Leagues")
            CardRows(foundLeagues) { league in
                if let sport = catalog.sport(ofLeague: league.id) { leagueRow(league, sport: sport) }
            }
            Color.clear.frame(height: 18)
        }
        if !teams.isEmpty {
            if !isLeague { CardHeader("Teams, players and events") }
            CardRows(teams) { teamRowWithPlace($0) }
            if teams.count == Self.maxResults { note("Type more to narrow this down.") }
        }
    }

    private var isLeague: Bool { if case .league = place { true } else { false } }

    // MARK: Pieces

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

/// Something to follow. The whole row is the switch, until there's a page to
/// open: then the row opens it and the pill is the switch.
private struct TeamRow: View {
    @EnvironmentObject private var session: AppSession
    let team: Team
    let sport: Sport
    var detail: String?
    @Environment(\.look) private var look
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.openPage) private var openPage
    @State private var hovering = false

    var body: some View {
        let isFollowed = session.prefs.followedIds.contains(team.id)
        if let openPage, session.hasPage(team: team.id) {
            HStack(spacing: 0) {
                Button { openPage(.team(team.id)) } label: { row(isFollowed: nil) }
                    .buttonStyle(.plain)
                    .accessibilityLabel([team.name, detail].compactMap { $0 }.joined(separator: ", "))
                    .accessibilityHint("Opens the team")
                Button { toggle(isFollowed) } label: {
                    pill(isFollowed).padding(.trailing, 14).frame(minHeight: touchSized ? 56 : 42).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFollowed ? "Unfollow \(team.name)" : "Follow \(team.name)")
            }
            .background(Color.primary.opacity(hovering ? 0.05 : 0))
            .onHover { hovering = $0 }
        } else {
            Button { toggle(isFollowed) } label: { row(isFollowed: isFollowed).background(Color.primary.opacity(hovering ? 0.05 : 0)) }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([team.name, detail].compactMap { $0 }.joined(separator: ", "))
                .accessibilityValue(isFollowed ? "Following" : "Not followed")
                .accessibilityHint(isFollowed ? "Unfollow" : "Follow for live scores and alerts")
                .accessibilityAddTraits(isFollowed ? [.isButton, .isSelected] : .isButton)
        }
    }

    private func toggle(_ isFollowed: Bool) {
        let ids = session.prefs.followedIds
        session.setFollowed(isFollowed ? ids.filter { $0 != team.id } : ids + [team.id])
    }

    /// `isFollowed` is nil where the pill is a button of its own.
    private func row(isFollowed: Bool?) -> some View {
        HStack(spacing: 12) {
            // The white backing is for badges drawn in black.
            CachedTeamLogo(url: team.logo, size: rowBadge, fallbackSymbol: SideLogo.fallback(sport), neutralBacking: team.logo != nil)
            VStack(alignment: .leading, spacing: 2) {
                Text(team.name).scaledFont(touchSized ? 17 : 13, .medium).lineLimit(2)
                if let detail {
                    Text(detail).scaledFont(touchSized ? 13 : 11).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let isFollowed { pill(isFollowed) }
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 14)
        .padding(.vertical, touchSized ? 9 : 6)
        .frame(minHeight: touchSized ? 56 : 42)
        .contentShape(Rectangle())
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

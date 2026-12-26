import SwiftUI

struct TeamSearchField: View {
    @Binding var query: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").opacity(0.5)
            TextField("Search teams, players and sports", text: $query)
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

/// A row of sports, then the chosen one's leagues. Searching (or showing only
/// what's followed) covers every sport at once. Shared by the popover's Teams
/// page (4 compact columns), onboarding (5) and the iPhone app (3).
struct TeamPicker: View {
    @EnvironmentObject var session: AppSession
    let query: String
    let columns: Int
    /// Smaller logos and labels, to fit four tiles across the popover.
    var compact = false
    var followingOnly = false
    var inset: CGFloat = 0
    @State private var chosen: String?
    /// Leagues opened or folded by hand; the rest follow `opensByDefault`.
    @State private var toggled: Set<Int> = []

    /// A search for "a" would otherwise build two thousand tiles.
    private static let maxResults = 120
    /// More teams than this and a league starts folded.
    private static let largeLeague = 60

    private var words: [Substring] { CatalogIndex.words(query) }
    private var isBrowsing: Bool { words.isEmpty && !followingOnly }
    private var sport: Sport? { chosen.flatMap(session.catalog.sport) ?? session.catalog.sports.first }

    var body: some View {
        VStack(spacing: 6) {
            if isBrowsing, session.catalog.sports.count > 1 { sportRow }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if isBrowsing { browse } else { results }
                }
                .padding(.horizontal, max(inset, 2))
                .padding(.vertical, 10)
            }
            // A new sport starts from the top of its list.
            .id(isBrowsing ? sport?.id ?? "" : "results")
            // Content fades out as it slides up under the row above.
            .mask(
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 12)
                    Rectangle()
                }
            )
        }
    }

    // MARK: Sports

    private var sportRow: some View {
        let followed = Set(session.followedSports.map(\.id))
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(session.catalog.sports) { item in
                    SportChip(sport: item, selected: item.id == sport?.id, followed: followed.contains(item.id)) {
                        chosen = item.id
                    }
                }
            }
            .padding(.horizontal, inset)
        }
    }

    // MARK: One sport

    @ViewBuilder private var browse: some View {
        if let sport {
            if sport.isEventsOnly {
                // Nothing under these leagues but themselves.
                TeamGrid(teams: sport.leagues.flatMap(\.teams), columns: columns, compact: compact, fallback: Symbol.safe(sport.icon))
                Text("Follow \(sport.leagues.count == 1 ? "it" : "one") to see every event.")
                    .scaledFont(12).foregroundStyle(.secondary)
            } else {
                ForEach(sport.leagues) { league in
                    section(league, sport: sport, teams: league.teams, folded: isFolded(league, in: sport))
                }
            }
        } else if session.catalogState == .loading {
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

    private func isFolded(_ league: League, in sport: Sport) -> Bool {
        let opens = league.teams.count <= Self.largeLeague && (sport.leagues.count <= 5 || league.id == sport.leagues.first?.id)
        return opens == toggled.contains(league.id)
    }

    private func section(_ league: League, sport: Sport, teams: [Team], folded: Bool?) -> some View {
        LeagueSection(league: league, sport: sport, teams: teams, columns: columns, compact: compact, folded: folded) {
            withAnimation(.easeOut(duration: 0.15)) {
                if toggled.remove(league.id) == nil { toggled.insert(league.id) }
            }
        }
    }

    // MARK: Search and following

    private struct Group: Identifiable {
        let league: League
        let sport: Sport
        let teams: [Team]
        var id: Int { league.id }
    }

    /// Every league with something to show, best kept short.
    private var groups: [Group] {
        let words = words, followed = session.followedIds
        var left = Self.maxResults
        var groups: [Group] = []
        for sport in session.catalog.sports {
            // "tennis" lists what there is in tennis.
            let sportNamed = !words.isEmpty && words.allSatisfy { CatalogIndex.fold(sport.name).contains($0) }
            for league in sport.leagues where left > 0 {
                let whole = sportNamed || (!words.isEmpty && words.allSatisfy { CatalogIndex.fold(league.name).contains($0) })
                let teams = league.teams.filter {
                    (!followingOnly || followed.contains($0.id)) && (words.isEmpty || whole || session.catalog.matches($0, query: words))
                }
                guard !teams.isEmpty else { continue }
                // What's followed is always listed in full.
                let shown = followingOnly ? teams : Array(teams.prefix(left))
                left -= shown.count
                groups.append(Group(league: league, sport: sport, teams: shown))
            }
        }
        return groups
    }

    @ViewBuilder private var results: some View {
        let groups = groups
        if groups.isEmpty {
            if words.isEmpty {
                message(symbol: "heart.circle", "You're not following anything yet", "Choose All to find your teams.")
            } else {
                message(symbol: "magnifyingglass", "Nothing found", "Try another name or clear your search.")
            }
        }
        ForEach(groups) { group in
            section(group.league, sport: group.sport, teams: group.teams, folded: nil)
        }
        if !followingOnly, groups.reduce(0, { $0 + $1.teams.count }) >= Self.maxResults {
            Text("Type more to narrow this down.").scaledFont(12).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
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

/// One sport in the row across the top of the picker.
private struct SportChip: View {
    let sport: Sport
    let selected: Bool
    let followed: Bool
    let action: () -> Void
    @Environment(\.look) private var look
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: Symbol.safe(sport.icon)).scaledFont(touchSized ? 14 : 11)
                Text(sport.name).scaledFont(touchSized ? 15 : 12, selected ? .semibold : .medium)
                if followed {
                    Circle().fill(look.theme.accent).frame(width: 5, height: 5)
                }
            }
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, touchSized ? 15 : 10)
            .frame(minHeight: touchSized ? 44 : 28)
            .background(Capsule().fill(selected ? look.theme.buttonFill.opacity(look.theme == .plain ? 0.16 : 0.28) : Color.primary.opacity(hovering ? 0.1 : 0.05)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(sport.name)
        .accessibilityValue(followed ? "Following something here" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One league: a header that folds it (logo + name + how many are followed)
/// with its bulk follow control, then its teams.
private struct LeagueSection: View {
    @EnvironmentObject var session: AppSession
    let league: League
    let sport: Sport
    let teams: [Team]
    let columns: Int
    let compact: Bool
    /// nil = always open (search results).
    let folded: Bool?
    let toggleFolded: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    /// Following 365 college teams is never what someone meant to tap.
    private static let bulkLimit = 60

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if let folded {
                    Button(action: toggleFolded) { title(folded: folded) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(league.name)
                        .accessibilityValue(folded ? "Collapsed" : "Expanded")
                } else {
                    title(folded: nil)
                }
                if folded != true { bulkButton }
            }
            if folded != true {
                TeamGrid(teams: teams, columns: columns, compact: compact, fallback: SideLogo.fallback(sport))
            }
        }
    }

    private func title(folded: Bool?) -> some View {
        HStack(spacing: 7) {
            if let folded {
                Image(systemName: "chevron.down")
                    .scaledFont(9, .bold)
                    .rotationEffect(.degrees(folded ? -90 : 0))
                    .opacity(0.5)
            }
            if let logo = league.logo {
                CachedTeamLogo(url: logo, size: 24, fallbackSymbol: Symbol.safe(sport.icon), neutralBacking: true)
            } else {
                Image(systemName: Symbol.safe(sport.icon)).scaledFont(13).frame(width: 24, height: 24)
            }
            Text(league.name)
                .scaledFont(touchSized ? 16 : 13, .bold)
                .lineLimit(textSize.isAccessibilitySize ? 2 : 1)
            let followed = followedCount
            if textSize.isAccessibilitySize {
                // The name needs the whole line.
            } else if followed > 0 {
                Text("\(followed) followed")
                    .scaledFont(12, .medium)
                    .foregroundStyle(.secondary)
                    .fixedSize()
            } else if folded == true {
                Text(league.country ?? "\(league.teams.count)")
                    .scaledFont(12)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }

    private var followedCount: Int {
        let followed = session.followedIds
        return league.teams.reduce(0) { $0 + (followed.contains($1.id) ? 1 : 0) }
    }

    // MARK: Follow all / unfollow all

    /// Acts on whatever the section is showing: under a search that's the
    /// matching teams only. One control at a time, to fit the narrow popover.
    @ViewBuilder private var bulkButton: some View {
        if teams.count > 1, teams.count <= Self.bulkLimit {
            let followed = session.followedIds
            let missing = teams.map(\.id).filter { !followed.contains($0) }
            Button(missing.isEmpty ? "Unfollow all" : "Follow all") {
                // One `setFollowed` call, not one per team: each one saves,
                // logs and reads scores.
                if missing.isEmpty {
                    let shown = Set(teams.map(\.id))
                    AppAnalytics.leagueUnfollowAll(leagueId: league.id, count: shown.count)
                    session.setFollowed(session.prefs.followedIds.filter { !shown.contains($0) })
                } else {
                    AppAnalytics.leagueFollowAll(leagueId: league.id, count: missing.count)
                    session.setFollowed(session.prefs.followedIds + missing)
                }
            }
            .scaledFont(touchSized ? 14 : 11, .medium)
            .buttonStyle(.hoverHighlight)
            .fixedSize()
        }
    }
}

private struct TeamGrid: View {
    @EnvironmentObject var session: AppSession
    let teams: [Team]
    let columns: Int
    let compact: Bool
    let fallback: String
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let followed = session.followedIds
        // Names in very large text need the room.
        let columns = textSize.isAccessibilitySize ? min(columns, 2) : columns
        let gap: CGFloat = compact ? 6 : 8
        if teams.isEmpty {
            Text("Nothing here yet").scaledFont(12).opacity(0.6)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: columns), spacing: gap) {
                ForEach(teams) { team in
                    TeamTile(team: team, selected: followed.contains(team.id), compact: compact, fallback: fallback) {
                        toggle(team)
                    }
                }
            }
        }
    }

    private func toggle(_ team: Team) {
        var ids = session.prefs.followedIds
        if let index = ids.firstIndex(of: team.id) {
            ids.remove(at: index)
        } else {
            ids.append(team.id)
        }
        session.setFollowed(ids)
    }
}

private struct TeamTile: View {
    let team: Team
    let selected: Bool
    let compact: Bool
    let fallback: String
    let action: () -> Void
    @Environment(\.look) private var look

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: compact ? 4 : 5) {
                    // The white backing is for badges drawn in black.
                    CachedTeamLogo(url: team.logo, size: compact ? 30 : 36, fallbackSymbol: fallback, neutralBacking: team.logo != nil)
                    Text(team.name)
                        .scaledFont(compact ? 11 : touchSized ? 13 : 12)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                // Room for a two-line name; shorter ones sit centred in it.
                .frame(maxWidth: .infinity, minHeight: compact ? 62 : 71)
                .padding(.vertical, compact ? 7 : 9)
                .padding(.horizontal, 3)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(selected ? look.theme.accent.opacity(0.2) : Color.primary.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? look.theme.accent : .clear, lineWidth: 1.5)
                )

                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .scaledFont(compact ? 12 : 14)
                        .foregroundStyle(look.theme.onButtonFill, look.theme.accent)
                        .padding(compact ? 3 : 5)
                }
            }
        }
        .buttonStyle(.plain)
        .hoverLift()
        .help(team.name)
        .accessibilityLabel(team.name)
        .accessibilityValue(selected ? "Following" : "Not followed")
        .accessibilityHint(selected ? "Unfollow" : "Follow for live scores and alerts")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

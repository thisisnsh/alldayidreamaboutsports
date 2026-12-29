import SwiftUI

/// Two weeks back to a month ahead, with how many followed matches each day has.
/// Picking a day opens it in the list.
struct MatchCalendar: View {
    let selected: MatchDay
    let pick: (MatchDay) -> Void
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var pages = PageStore.shared
    @State private var attempt = 0

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        let teams = session.fixtureTeams, counts = counts
        VStack(alignment: .leading, spacing: touchSized ? 14 : 10) {
            VStack(alignment: .leading, spacing: touchSized ? 18 : 12) {
                ForEach(Upcoming.months(now: Date())) { month in
                    VStack(alignment: .leading, spacing: touchSized ? 8 : 5) {
                        Text(month.id.formatted(.dateTime.month(.wide).year()))
                            .scaledFont(touchSized ? 17 : 13, .bold)
                            .padding(.horizontal, 6)
                            .accessibilityAddTraits(.isHeader)
                        weekdays
                        LazyVGrid(columns: Self.columns, spacing: 2) {
                            ForEach(0 ..< month.blanks, id: \.self) { _ in Color.clear.accessibilityHidden(true) }
                            ForEach(month.days, id: \.self) { day in
                                DayCell(day: day, count: counts[day] ?? 0, isSelected: MatchDay(day) == selected) { pick(MatchDay(day)) }
                            }
                        }
                    }
                }
            }
            .padding(touchSized ? 12 : 8)
            .cardSurface(radius: PageSize.radius)
            notes(teams)
        }
        // Seven across has no room for the largest sizes.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .readsFixtures(attempt: attempt)
    }

    private var weekdays: some View {
        let calendar = Calendar.current, names = calendar.shortStandaloneWeekdaySymbols
        return HStack(spacing: 2) {
            ForEach(0 ..< 7, id: \.self) { index in
                Text(names[(index + calendar.firstWeekday - 1) % 7]).frame(maxWidth: .infinity)
            }
        }
        .scaledFont(touchSized ? 12 : 10, .medium)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    /// The near days as their own lists have them, called off and all.
    private var counts: [Date: Int] {
        let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
        var counts = Dictionary(session.calendarMatches.map { (calendar.startOfDay(for: $0.startsAt), 1) }, uniquingKeysWith: +)
        for day in MatchDay.near {
            if let date = calendar.date(byAdding: .day, value: day.offset(), to: today) { counts[date] = session.matches(on: day).count }
        }
        return counts
    }

    /// What isn't counted yet, or never will be, so that nobody waits for it.
    private func notes(_ teams: [Int]) -> some View {
        let short = session.sportsWithoutFixtures.map(\.name)
        return VStack(alignment: .leading, spacing: 6) {
            if teams.contains(where: { if case .loading = pages.team($0) { true } else { false } }) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Counting matches…")
                }
            } else if teams.contains(where: { if case .failed = pages.team($0) { true } else { false } }) {
                HStack(spacing: 8) {
                    Text("Some matches couldn't be loaded.")
                    Button("Try again") { attempt += 1 }.buttonStyle(.cardButton)
                }
            } else {
                Text("The number under a date is how many matches you have.")
            }
            if !short.isEmpty {
                Text("\(short.formatted()): only yesterday to a day or two ahead.")
            }
            if teams.count == AppSession.maxFixtureTeams {
                Text("Counting the \(teams.count) teams you followed last.")
            }
        }
        .scaledFont(PageSize.text - 1)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
    }
}

/// The end of the list: where the rest of the days are.
struct OtherDaysButton: View {
    let open: () -> Void

    var body: some View {
        Button("See other days in the calendar", action: open)
            .buttonStyle(.cardButton)
            .frame(maxWidth: .infinity)
            .padding(.top, touchSized ? 8 : 4)
    }
}

private struct DayCell: View {
    let day: Date
    let count: Int
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let isToday = Calendar.current.isDateInToday(day)
        Button(action: action) {
            VStack(spacing: touchSized ? 3 : 2) {
                Text(day.formatted(.dateTime.day()))
                    .scaledFont(touchSized ? 17 : 13, isToday ? .bold : .regular)
                    .foregroundStyle(isToday ? Color.appAccent : count == 0 ? Color.secondary : Color.primary)
                // Kept when empty, so the dates of a week stay in line.
                Text(count == 0 ? " " : "\(count)")
                    .scaledFont(touchSized ? 12 : 10, .semibold)
                    .monospacedDigit()
                    .foregroundStyle(Color.appAccent)
                    .padding(.horizontal, touchSized ? 7 : 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.appAccent.opacity(count == 0 ? 0 : 0.16)))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, touchSized ? 6 : 4)
            .background(
                RoundedRectangle(cornerRadius: touchSized ? 12 : 8)
                    .fill(isSelected ? Color.appAccent.opacity(0.2) : Color.primary.opacity(hovering ? 0.08 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(count == 0 ? "No matches" : count == 1 ? "1 match" : "\(count) matches")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ReadsFixtures: ViewModifier {
    let active: Bool
    let attempt: Int
    @EnvironmentObject private var session: AppSession

    private struct Reading: Equatable { let teams: [Int], attempt: Int }

    func body(content: Content) -> some View {
        content.task(id: Reading(teams: active ? session.fixtureTeams : [], attempt: attempt)) {
            guard active else { return }
            await PageStore.shared.keepTeams(session.fixtureTeams)
        }
    }
}

extension View {
    /// Keeps the seasons of the followed teams at hand while this shows.
    func readsFixtures(when active: Bool = true, attempt: Int = 0) -> some View {
        modifier(ReadsFixtures(active: active, attempt: attempt))
    }
}

extension AppSession {
    /// Following a whole college league shouldn't mean hundreds of files.
    static let maxFixtureTeams = 60

    /// Whose season to read for the calendar, the latest followed first.
    var fixtureTeams: [Int] { Array(prefs.followedIds.reversed().filter(hasPage(team:)).prefix(Self.maxFixtureTeams)) }

    /// Followed sports nobody knows a month of.
    var sportsWithoutFixtures: [Sport] {
        let ids = Set(prefs.followedIds.filter { !hasPage(team: $0) }.compactMap(catalog.sportId(ofTeam:)))
        return catalog.sports.filter { ids.contains($0.id) }
    }

    /// The calendar's matches: every day it has but today.
    var calendarMatches: [Match] {
        Upcoming.matches(known: knownMatches, pages: fixtureTeams.compactMap { PageStore.shared.team($0).value }, catalog: catalog, now: Date())
    }
}

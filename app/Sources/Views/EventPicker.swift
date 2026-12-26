import SwiftUI

// Choosing what to be alerted about, the way teams are chosen: the sports, then
// one sport's events, each with its own switch. Everything starts on. This is
// about alerts only: a match always lists all that has happened in it.

enum EventPlace: Hashable {
    case sports
    case sport(String)
}

extension CatalogIndex {
    func title(of place: EventPlace) -> String {
        switch place {
        case .sports: "Choose events"
        case .sport(let id): sport(id)?.name ?? ""
        }
    }
}

struct EventList: View {
    @EnvironmentObject private var session: AppSession
    let place: EventPlace
    var inset: CGFloat = 16
    let open: (EventPlace) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                switch place {
                case .sports: sports
                case .sport(let id):
                    if let sport = session.catalog.sport(id) {
                        CardRows(sport.events, id: \.type) { EventSwitchRow(event: $0, sport: sport) }
                    }
                }
            }
            .padding(.horizontal, inset)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .fadesUnderHeading()
    }

    /// The ones that can alert today come first.
    @ViewBuilder private var sports: some View {
        let followed = session.followedSports, ids = Set(followed.map(\.id))
        let others = session.catalog.sports.filter { !ids.contains($0.id) }
        if !followed.isEmpty {
            CardHeader("Sports you follow")
            CardRows(followed) { row($0) }
            Color.clear.frame(height: 18)
        }
        if !others.isEmpty {
            CardHeader(followed.isEmpty ? "Sports" : "Other sports")
            CardRows(others) { row($0) }
        }
    }

    private func row(_ sport: Sport) -> some View {
        let off = sport.events.filter { !session.prefs.settings.alerts(on: $0, in: sport.id) }.count
        return PlaceRow(title: sport.name, detail: off == 0 ? "All on" : off == sport.events.count ? "All off" : "\(off) off") {
            Image(systemName: Symbol.safe(sport.icon)).scaledFont(touchSized ? 18 : 14)
        } action: { open(.sport(sport.id)) }
    }
}

/// Every event of one sport at once. Empty on the list of sports.
struct AllEventsButton: View {
    @EnvironmentObject private var session: AppSession
    let place: EventPlace

    var body: some View {
        if case .sport(let id) = place, let sport = session.catalog.sport(id) {
            let allOn = sport.events.allSatisfy { session.prefs.settings.alerts(on: $0, in: id) }
            Button(allOn ? "Turn all off" : "Turn all on") {
                session.updateSettings { settings in
                    for event in sport.events { settings.setAlerts(!allOn, for: event, in: id) }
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

private struct EventSwitchRow: View {
    @EnvironmentObject private var session: AppSession
    let event: EventType
    let sport: Sport

    var body: some View {
        let isOn = Binding(
            get: { session.prefs.settings.alerts(on: event, in: sport.id) },
            set: { on in session.updateSettings { $0.setAlerts(on, for: event, in: sport.id) } }
        )
        HStack(spacing: 12) {
            Image(systemName: Symbol.safe(event.icon))
                .scaledFont(touchSized ? 17 : 13, .semibold)
                .foregroundStyle(Color(eventColor: event.color))
                .frame(width: rowBadge, height: rowBadge)
                .accessibilityHidden(true)
            Text(event.label).scaledFont(touchSized ? 17 : 13, .medium).lineLimit(2)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            Toggle(event.label, isOn: isOn)
                .labelsHidden()
                #if os(macOS)
                .toggleStyle(.accentSwitch)
                #endif
        }
        .padding(.horizontal, 14)
        .padding(.vertical, touchSized ? 8 : 5)
        .frame(minHeight: touchSized ? 54 : 40)
    }
}

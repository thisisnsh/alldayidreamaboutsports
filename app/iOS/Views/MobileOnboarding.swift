import SwiftUI

/// Three steps: hello, teams, alerts.
struct MobileOnboarding: View {
    @EnvironmentObject private var session: AppSession
    let finish: () -> Void
    @ObservedObject private var notifications = MatchNotifications.shared
    @State private var step = 0
    /// Where the teams step is: a sport, a league, or neither.
    @State private var path: [TeamPlace] = []
    @State private var asking = false

    var body: some View {
        VStack(spacing: 0) {
            if step > 0 { header }
            switch step {
            case 0: hello
            case 1: teams
            default: alerts
            }
        }
        .mobileColumn()
        .task { await session.refreshCatalog() }
        // The same names as the Mac's steps.
        .onAppear { AppAnalytics.screenView(Self.screens[step]) }
        .onChange(of: step) { _, step in AppAnalytics.screenView(Self.screens[step]) }
    }

    private static let screens = ["onboarding_hello", "onboarding_teams", "onboarding_alerts"]

    private func done() {
        AppAnalytics.onboardingCompleted(followed: session.prefs.followedIds.count, sports: session.followedSports.count)
        finish()
    }

    private func go(to step: Int) { withAnimation(.easeOut(duration: 0.25)) { self.step = step } }

    private var header: some View {
        HStack {
            Button {
                if step == 1, !path.isEmpty {
                    withAnimation(.easeOut(duration: 0.2)) { _ = path.removeLast() }
                } else {
                    go(to: step - 1)
                }
            } label: {
                Image(systemName: "chevron.left").font(.body.weight(.semibold)).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            Spacer()
            HStack(spacing: 6) {
                ForEach(0 ..< 3, id: \.self) { index in
                    Capsule().fill(Color.primary.opacity(index == step ? 0.9 : 0.2)).frame(width: index == step ? 18 : 6, height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(step + 1) of 3")
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 12)
    }

    // MARK: Hello

    private var hello: some View {
        VStack(spacing: 0) {
            LogoMarquee(logos: session.catalog.showcaseLogos(), fadeTo: 0.95, strength: 0.8)
                .frame(maxHeight: .infinity)
            VStack(spacing: 14) {
                Text("All Day I Dream\nAbout Sports").font(.largeTitle.bold())
                Text("Live scores and alerts from \(session.catalog.sports.count) sports, for the teams you follow.")
                    .font(.body).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .padding(.bottom, 32)
            BigButton("Get started") { go(to: 1) }
            HStack(spacing: 20) {
                Text("No account needed").foregroundStyle(.secondary)
                Link("Privacy policy", destination: URL(string: "https://alldayidreamaboutsports.com/privacy/")!)
            }
            .font(.footnote)
            .padding(.vertical, 18)
        }
    }

    // MARK: Teams

    private var teams: some View {
        let count = session.prefs.followedIds.count
        return VStack(spacing: 14) {
            if path.isEmpty {
                VStack(spacing: 6) {
                    Text("What do you follow?").font(.title.bold())
                    Text("Teams, players or events. Change them any time.").font(.subheadline).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            } else {
                TeamPlaceBar(path: $path, showsBack: false).padding(.horizontal, 24)
            }
            TeamPicker(path: $path, inset: 16)
            BigButton(count == 0 ? "Pick at least one" : "Continue with \(count)") { go(to: 2) }
                .disabled(count == 0)
                .opacity(count == 0 ? 0.4 : 1)
                .padding(.bottom, 12)
        }
        .padding(.top, 8)
    }

    // MARK: Alerts

    private var alerts: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(systemName: "bell.badge").font(.system(size: 56, weight: .medium)).symbolRenderingMode(.hierarchical)
                .accessibilityHidden(true)
            VStack(spacing: 14) {
                Text("Keep the score close").font(.title.bold())
                Text("Pin a live match to your Lock Screen, and get an alert when something big happens.")
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 28)
            Spacer()
            Text("To send alerts while the app is closed, our server gets the IDs of what you follow and your alert choices.")
                .font(.footnote).foregroundStyle(.secondary)
                .padding(.bottom, 16)
            BigButton("Turn on alerts") {
                guard !asking else { return }
                asking = true
                Task {
                    await notifications.enable()
                    asking = false
                    done()
                }
            }
            .padding(.horizontal, -32)
            Button("Not now", action: done)
                .font(.body.weight(.semibold))
                .buttonStyle(.plain)
                .frame(minHeight: 48)
                .padding(.bottom, 8)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)
    }
}

private struct BigButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.look) private var look

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title).font(.body.weight(.semibold))
                .foregroundStyle(look.theme.onButtonFill)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Capsule().fill(look.theme.buttonFill))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 24)
    }
}

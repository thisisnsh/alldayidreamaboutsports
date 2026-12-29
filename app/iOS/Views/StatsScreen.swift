import SwiftUI

/// Tables and top scorers for whatever is followed.
struct StatsScreen: View {
    @State private var path: [PageLink] = []

    var body: some View {
        NavigationStack(path: $path) {
            StatsView { MobileRouter.shared.tab = .teams }
                .background(AppBackdrop())
                .navigationTitle("Stats")
                .navigationDestination(for: PageLink.self) { LinkedPage(link: $0) }
        }
        .environment(\.openPage, OpenPage { path.append($0) })
    }
}

import SwiftUI

/// The popover's Stats page: tables and top scorers for whatever is followed.
struct StatsPage: View {
    /// False while a team or a league is open on top.
    let isShowing: Bool

    var body: some View {
        VStack(spacing: 4) {
            PageHeader(title: "Stats")
            StatsView(isShowing: isShowing) { PopoverRouter.shared.go(.teams) }
        }
    }
}

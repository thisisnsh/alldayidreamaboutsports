import SwiftUI

/// A compact two-or-more segment switch for a header row ("All |
/// Following"). Hand-rolled rather than
/// `.pickerStyle(.segmented)`: at caption size AppKit's segmented control
/// brings chrome (and a fixed height) far too heavy for a menu row, and always
/// uses the system's accent instead of ours.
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
                Segment(title: label(option), selected: selection == option, stretches: stretches, padding: options.count > 3 ? 8 : 10) {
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
        /// Four have to fit next to a button.
        let padding: CGFloat
        let action: () -> Void
        @State private var hovering = false

        var body: some View {
            Button(action: action) {
                Text(title)
                    .lineLimit(1)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .opacity(selected ? 1 : 0.75)
                    .padding(.horizontal, padding)
                    .padding(.vertical, 4)
                    .frame(maxWidth: stretches ? .infinity : nil)
                    .background(
                        Capsule()
                            .fill(selected ? Color.appAccent.opacity(0.3) : Color.primary.opacity(hovering ? 0.06 : 0))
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

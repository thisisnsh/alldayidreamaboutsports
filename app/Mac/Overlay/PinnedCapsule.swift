import AppKit
import SwiftUI

// MARK: - Shared overlay-window configuration

/// The window level + collection behavior shared by EVERY floating overlay —
/// the notch notification stack, confetti, and pinned score
/// capsules. `.screenSaver` sits above full-screen window content, and
/// `.canJoinAllSpaces` + `.fullScreenAuxiliary` let this accessory
/// (`LSUIElement`) app draw over another app's full-screen space. Kept in one
/// place so all overlays float above everything, including full screen.
enum OverlayWindow {
    static let level = NSWindow.Level.screenSaver
    static let collectionBehavior: NSWindow.CollectionBehavior =
        [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
}

/// Geometry shared by the passive notch notifications and pinned
/// capsules. Callers pass the display they actually occupy; using
/// `NSScreen.main` for pinned content makes windows jump when focus changes.
enum OverlayLayout {
    static let fallbackMenuBarHeight: CGFloat = 26
    static let topGap: CGFloat = 6
    static let shadowInset: CGFloat = 6
    static let expandedShadowInset: CGFloat = 16
    static let stackSpacing: CGFloat = 8

    static func topInset(on screen: NSScreen?) -> CGFloat {
        let inset = screen?.safeAreaInsets.top ?? 0
        return inset > 0 ? inset : fallbackMenuBarHeight
    }

    static func topMargin(on screen: NSScreen?) -> CGFloat {
        topInset(on: screen) + topGap
    }
}

/// Every capsule's corner radius, whatever its surface (`floatingSurface`).
let capsuleCorner: CGFloat = 18

// MARK: - Size metrics

/// Every dimension in the capsule, scaled by the user's `CapsuleSize` setting.
/// Medium is the baseline; small/large step it down/up proportionally. The
/// corner radius is NOT here — it's `capsuleCorner`, fixed to match the pills.
struct CapsuleMetrics {
    let nameFont: CGFloat
    let scoreFont: CGFloat
    let headerLogo: CGFloat
    let timeFont: CGFloat
    let eventFont: CGFloat
    let hPad: CGFloat
    let vPad: CGFloat
    let rowSpacing: CGFloat

    init(_ size: CapsuleSize) {
        switch size {
        case .small:
            nameFont = 11; scoreFont = 12; headerLogo = 16; timeFont = 10
            eventFont = 10
            hPad = 12; vPad = 8; rowSpacing = 4
        case .medium:
            nameFont = 13; scoreFont = 15; headerLogo = 20; timeFont = 12
            eventFont = 12
            hPad = 16; vPad = 11; rowSpacing = 6
        case .large:
            nameFont = 16; scoreFont = 19; headerLogo = 26; timeFont = 14
            eventFont = 15
            hPad = 20; vPad = 14; rowSpacing = 8
        }
    }
}

// MARK: - Manager

/// A screen corner a pinned capsule snaps to. Capsules in the same corner
/// stack away from it, so two never overlap.
enum CapsuleCorner: CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight

    var isTop: Bool { self == .topLeft || self == .topRight }
    var isLeft: Bool { self == .topLeft || self == .bottomLeft }

    /// The corner whose quadrant of `area` holds `point`.
    static func nearest(to point: CGPoint, in area: CGRect) -> CapsuleCorner {
        switch (point.y >= area.midY, point.x < area.midX) {
        case (true, true): .topLeft
        case (true, false): .topRight
        case (false, true): .bottomLeft
        case (false, false): .bottomRight
        }
    }
}

/// Owns one small panel per pinned match, all on the display selected in
/// Settings. A new pin opens top-right; the user can drag it anywhere and on
/// release it snaps to the nearest corner, stacking with whatever is there.
/// A click expands or collapses it and a right-click offers Unpin. All
/// panels float above every app, including full screen (`OverlayWindow`).
@MainActor
final class PinnedCapsuleManager: ObservableObject {
    static let shared = PinnedCapsuleManager()

    /// Which matches are pinned — the menu observes this to swap a match row
    /// into its "shown in capsule" state.
    @Published private(set) var pinnedMatchIds: Set<Int> = []
    /// Capsules showing full names and the timeline.
    @Published private(set) var expandedMatchIds: Set<Int> = []

    /// Each corner's capsules, nearest the corner first.
    private var stacks: [CapsuleCorner: [Int]] = [:]
    private var panels: [Int: NSPanel] = [:]
    /// Each capsule's SwiftUI size (shadow margin included), as last measured.
    private var sizes: [Int: CGSize] = [:]
    /// The capsule being dragged — out of every stack until it's dropped.
    private var dragging: Int?
    private var displayObserver: NSObjectProtocol?

    /// Gap between a capsule and the screen edge, and between stacked capsules.
    static let edgeGap: CGFloat = 12
    /// Transparent margin around each capsule so its shadow isn't clipped.
    static let shadowMargin: CGFloat = 8

    private init() {
        displayObserver = NotificationCenter.default.addObserver(
            forName: .overlayDisplayTargetDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.moveCapsulesToSelectedDisplay() }
        }
    }

    func isPinned(_ matchId: Int) -> Bool { pinnedMatchIds.contains(matchId) }
    func isExpanded(_ matchId: Int) -> Bool { expandedMatchIds.contains(matchId) }

    /// A click only toggles when there's more to show — or to hide.
    func canToggleExpanded(_ matchId: Int) -> Bool {
        if isExpanded(matchId) { return true }
        guard let match = AppSession.shared.matches.first(where: { $0.id == matchId }) else { return false }
        return Self.hasMore(match)
    }

    static func hasMore(_ match: Match) -> Bool {
        match.status != .scheduled && (match.layout == .field || match.note != nil || match.cricket != nil
            || match.sides.contains { $0.detail != nil } || !AppSession.shared.timeline(for: match).isEmpty)
    }

    /// The one place both the menu row's pin affordance and any other caller
    /// funnel through, so the analytics live here rather than at each call site.
    func toggle(matchId: Int) {
        let pinning = !isPinned(matchId)
        let sport = AppSession.shared.matches.first { $0.id == matchId }?.sport ?? ""
        if pinning { AppAnalytics.capsulePinned(sport: sport) } else { AppAnalytics.capsuleUnpinned(sport: sport) }
        if pinning { pin(matchId: matchId) } else { unpin(matchId: matchId) }
    }

    func pin(matchId: Int) {
        guard !isPinned(matchId), let screen = OverlayDisplayTarget.shared.selectedScreen else { return }
        pinnedMatchIds.insert(matchId)
        stacks[.topRight, default: []].append(matchId)
        let panel = makePanel(for: matchId)
        panels[matchId] = panel
        sizes[matchId] = panel.contentView?.fittingSize
        layout(on: screen, animated: false)
        panel.orderFrontRegardless()
        AppLog.info(.app, "capsule_pinned match_id=\(matchId)")
    }

    func unpin(matchId: Int) {
        guard isPinned(matchId) else { return }
        pinnedMatchIds.remove(matchId)
        expandedMatchIds.remove(matchId)
        for corner in CapsuleCorner.allCases { stacks[corner]?.removeAll { $0 == matchId } }
        panels[matchId]?.orderOut(nil)
        panels[matchId] = nil
        sizes[matchId] = nil
        if dragging == matchId { dragging = nil }
        relayout(animated: true)
        AppLog.info(.app, "capsule_unpinned match_id=\(matchId)")
    }

    func toggleExpanded(_ matchId: Int) {
        guard canToggleExpanded(matchId) else { return }
        if expandedMatchIds.contains(matchId) {
            expandedMatchIds.remove(matchId)
        } else {
            expandedMatchIds.insert(matchId)
        }
    }

    // MARK: Layout

    /// The SwiftUI content reports its size; the panel follows, anchored to
    /// its corner so it grows away from the screen edge.
    func contentSizeChanged(_ matchId: Int, to size: CGSize) {
        guard isPinned(matchId), sizes[matchId] != size else { return }
        sizes[matchId] = size
        if dragging == matchId, let panel = panels[matchId] {
            panel.setFrame(CGRect(origin: panel.frame.origin, size: size), display: true)
            return
        }
        relayout(animated: true)
    }

    private func relayout(animated: Bool) {
        guard let screen = OverlayDisplayTarget.shared.selectedScreen else { return }
        layout(on: screen, animated: animated)
    }

    /// Place every stacked capsule. A capsule only animates when it moves
    /// without changing size: animating a resize would show the new content
    /// centered in a frame that's still catching up.
    private func layout(on screen: NSScreen, animated: Bool) {
        let area = screen.visibleFrame
        let margin = Self.shadowMargin
        for corner in CapsuleCorner.allCases {
            var offset: CGFloat = 0
            for matchId in stacks[corner] ?? [] {
                guard let panel = panels[matchId] else { continue }
                let size = sizes[matchId] ?? panel.frame.size
                let x = corner.isLeft
                    ? area.minX + Self.edgeGap - margin
                    : area.maxX - Self.edgeGap + margin - size.width
                let y = corner.isTop
                    ? area.maxY - Self.edgeGap + margin - offset - size.height
                    : area.minY + Self.edgeGap - margin + offset
                let frame = CGRect(x: x, y: y, width: size.width, height: size.height).integral
                offset += size.height - 2 * margin + Self.edgeGap
                if frame == panel.frame { continue }
                if animated, frame.size == panel.frame.size, panel.isVisible {
                    NSAnimationContext.runAnimationGroup { context in
                        context.duration = 0.22
                        context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                        panel.animator().setFrame(frame, display: true)
                    }
                } else {
                    panel.setFrame(frame, display: true)
                }
            }
        }
    }

    // MARK: Dragging

    /// The capsule leaves its stack while it's carried, so the rest close up.
    func beginDrag(_ matchId: Int) {
        dragging = matchId
        for corner in CapsuleCorner.allCases { stacks[corner]?.removeAll { $0 == matchId } }
        relayout(animated: true)
    }

    /// Snap to the corner whose quadrant the capsule was dropped in, slotted
    /// among that corner's capsules by where it landed.
    func endDrag(_ matchId: Int) {
        guard dragging == matchId else { return }
        dragging = nil
        guard let panel = panels[matchId],
              let screen = OverlayDisplayTarget.shared.selectedScreen else { return }
        let center = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        let corner = CapsuleCorner.nearest(to: center, in: screen.visibleFrame)
        var stack = stacks[corner] ?? []
        let index = stack.filter { other in
            guard let otherFrame = panels[other]?.frame else { return false }
            return corner.isTop ? otherFrame.midY > center.y : otherFrame.midY < center.y
        }.count
        stack.insert(matchId, at: min(index, stack.count))
        stacks[corner] = stack
        AppLog.info(.app, "capsule_moved match_id=\(matchId) corner=\(corner)")
        // Animate the snap: the dragged panel keeps its size, only its origin moves.
        layout(on: screen, animated: true)
    }

    // MARK: Theme

    /// Re-apply the user's theme to every open capsule (Appearance can change
    /// while capsules are up). Mirrors `OverlayManager.applyOverlayTheme`.
    func applyTheme() {
        let appearance = overlayAppearance
        for panel in panels.values { panel.appearance = appearance }
    }

    // MARK: Panels

    /// Move every capsule when the user changes the screen setting or macOS
    /// removes the selected display. Corners and order carry over.
    private func moveCapsulesToSelectedDisplay() {
        guard let screen = OverlayDisplayTarget.shared.selectedScreen else {
            for panel in panels.values { panel.orderOut(nil) }
            return
        }
        layout(on: screen, animated: false)
        for panel in panels.values { panel.orderFrontRegardless() }
    }

    private var overlayAppearance: NSAppearance? {
        switch AppSession.shared.prefs.settings.theme ?? .system {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    private func makePanel(for matchId: Int) -> NSPanel {
        let panel = NSPanel(
            contentRect: CGRect(x: 0, y: 0, width: 200, height: 60),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // No AppKit shadow: it hugs the rectangular FRAME, not the rounded
        // capsule, and reads as a visible window boundary. The SwiftUI shadow
        // (inside `shadowMargin`) is the only shadow.
        panel.hasShadow = false
        panel.level = OverlayWindow.level
        panel.collectionBehavior = OverlayWindow.collectionBehavior
        panel.sharingType = .readOnly
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        // Dragging is ours (`CapsuleInteractionView`): AppKit's own window
        // drag can't tell a click from a drag or snap on release.
        panel.isMovableByWindowBackground = false
        panel.appearance = overlayAppearance

        let hostingView = NSHostingView(rootView: PinnedCapsuleView(matchId: matchId)
            .padding(Self.shadowMargin)
            .fixedSize()
            .onGeometryChange(for: CGSize.self, of: \.size) { size in
                DispatchQueue.main.async {
                    PinnedCapsuleManager.shared.contentSizeChanged(matchId, to: size)
                }
            }
            .environmentObject(AppSession.shared)
            .environmentObject(self))
        // The panel's frame is ours; never let the hosting view drive window
        // constraints (a re-measuring root loops AppKit's constraint passes).
        hostingView.sizingOptions = []
        panel.contentView = CapsuleInteractionView(matchId: matchId, content: hostingView)
        return panel
    }
}

/// The capsule panel's content view: takes every mouse event itself (the
/// capsule has no controls of its own) to tell a click from a drag.
private final class CapsuleInteractionView: NSView {
    let matchId: Int
    private var dragStartMouse: CGPoint = .zero
    private var dragStartOrigin: CGPoint = .zero
    private var isDragging = false

    init(matchId: Int, content: NSView) {
        self.matchId = matchId
        super.init(frame: content.frame)
        content.autoresizingMask = [.width, .height]
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var fittingSize: NSSize { subviews.first?.fittingSize ?? super.fittingSize }

    /// Only the capsule itself is solid; the shadow margin lets clicks fall
    /// through to whatever is behind.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let margin = PinnedCapsuleManager.shadowMargin
        return bounds.insetBy(dx: margin, dy: margin).contains(local) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragStartMouse = NSEvent.mouseLocation
        dragStartOrigin = window?.frame.origin ?? .zero
        isDragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - dragStartMouse.x, dy = mouse.y - dragStartMouse.y
        if !isDragging {
            // A few points of wobble is still a click.
            guard hypot(dx, dy) > 3 else { return }
            isDragging = true
            PinnedCapsuleManager.shared.beginDrag(matchId)
        }
        window?.setFrameOrigin(CGPoint(x: dragStartOrigin.x + dx, y: dragStartOrigin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        if isDragging {
            isDragging = false
            PinnedCapsuleManager.shared.endDrag(matchId)
        } else {
            PinnedCapsuleManager.shared.toggleExpanded(matchId)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        let manager = PinnedCapsuleManager.shared
        let menu = NSMenu()
        if manager.canToggleExpanded(matchId) {
            let expand = NSMenuItem(
                title: manager.isExpanded(matchId) ? "Collapse" : "Show timeline",
                action: #selector(toggleExpanded), keyEquivalent: ""
            )
            expand.target = self
            menu.addItem(expand)
        }
        let unpin = NSMenuItem(title: "Unpin", action: #selector(unpin), keyEquivalent: "")
        unpin.target = self
        menu.addItem(unpin)
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func toggleExpanded() { PinnedCapsuleManager.shared.toggleExpanded(matchId) }
    @objc private func unpin() { PinnedCapsuleManager.shared.toggle(matchId: matchId) }
}

// MARK: - View

/// The capsule content. Collapsed it's the tightest possible scoreline
/// (`logo MCI score MUN logo time`, or `event leader time` for a race) in the
/// surface the user chose. Clicking expands it: full names, the competition, and
/// the timeline or leaderboard. Reads live from `AppSession`.
struct PinnedCapsuleView: View {
    let matchId: Int
    @EnvironmentObject var session: AppSession
    @EnvironmentObject var manager: PinnedCapsuleManager

    /// A Test match has forty wickets. The menu has them all.
    private static let eventLimit = 12
    private static let overLimit = 3

    private var metrics: CapsuleMetrics { CapsuleMetrics(session.prefs.settings.capsuleSize ?? .medium) }
    private var match: Match? { session.matches.first { $0.id == matchId } }
    private var expanded: Bool { manager.isExpanded(matchId) }

    var body: some View {
        Group {
            if let match {
                capsuleBody(match)
            } else {
                // Rolled out of today's list / cache cleared — retire it.
                Color.clear.frame(width: 1, height: 1).onAppear {
                    manager.unpin(matchId: matchId)
                }
            }
        }
        .fixedSize()
        .respectReducedMotion()
    }

    /// The visible capsule chrome + content. No SwiftUI animation on expand:
    /// the panel snaps to the new size, and an animated body would be clipped
    /// mid-way.
    private func capsuleBody(_ match: Match) -> some View {
        let hasMore = PinnedCapsuleManager.hasMore(match)
        return VStack(alignment: .leading, spacing: metrics.rowSpacing) {
            header(match, hasMore: hasMore)
            if expanded { more(match) }
        }
        .padding(.horizontal, metrics.hPad)
        .padding(.vertical, metrics.vPad)
        // The colors come out when it's opened up; closed, it stays quiet.
        .floatingSurface(radius: capsuleCorner, tinted: expanded, source: WashSource(match))
        .contentShape(RoundedRectangle(cornerRadius: capsuleCorner, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint(!hasMore ? "Drag to move." : expanded ? "Click to collapse. Drag to move." : "Click for more. Drag to move.")
    }

    /// The scoreline row, plus a chevron when there's more to expand into.
    private func header(_ match: Match, hasMore: Bool) -> some View {
        HStack(spacing: 6) {
            // The scoreline hugs its content on ONE line (the inner
            // `.fixedSize`). Keeping it as its own group lets it sit flush-left
            // while the clock is pushed to the trailing edge by the Spacer — so
            // when the capsule expands to the timeline's width the clock stays
            // pinned right instead of drifting in beside the score.
            HStack(spacing: 6) {
                switch match.layout {
                case .versus:
                    SideLogo(side: match.sides[0], sport: match.sport, size: metrics.headerLogo)
                    name(match.sides[0])
                    score(match.scoreline)
                    name(match.sides[1])
                    SideLogo(side: match.sides[1], sport: match.sport, size: metrics.headerLogo)
                case .field:
                    Image(systemName: Symbol.safe(session.catalog.sport(match.sport)?.icon ?? ""))
                        .font(.system(size: metrics.nameFont, weight: .semibold))
                    text(match.name.clipped(to: expanded ? 60 : 22))
                    if let leader = match.leaderText { score(leader) }
                }
            }
            .fixedSize()
            if expanded {
                Spacer(minLength: 8)
            }
            MatchClock(match: match, fontSize: metrics.timeFont)
                .padding(.leading, 2)
            if hasMore {
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: metrics.timeFont - 2, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// The short code collapsed, the full name expanded.
    private func name(_ side: Match.Side) -> some View {
        text(expanded ? side.name.clipped(to: 28) : side.short)
    }

    private func text(_ text: String) -> some View {
        Text(text)
            .font(.system(size: metrics.nameFont, weight: .medium, design: .rounded))
            .lineLimit(1)
    }

    private func score(_ text: String) -> some View {
        Text(text)
            .font(.system(size: metrics.scoreFont, weight: .bold, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(.spring, value: text)
            .fixedSize().layoutPriority(1)
    }

    /// Under the scoreline: competition, whatever explains the score, then
    /// what has happened.
    @ViewBuilder private func more(_ match: Match) -> some View {
        let detailWidth = metrics.eventFont * 17
        let rows = Array(session.timeline(for: match).suffix(Self.eventLimit))
        secondary(match.subtitle.clipped(to: 70))
        if match.layout == .versus {
            ForEach(Array(match.sides.enumerated()), id: \.offset) { _, side in
                if let detail = side.detail { secondary("\(side.short)  \(detail)") }
            }
        }
        if let note = match.note {
            Text(note.clipped(to: 70))
                .font(.system(size: metrics.eventFont, weight: .semibold, design: .rounded))
        }
        if match.layout == .field, match.status != .scheduled {
            Divider().padding(.vertical, metrics.rowSpacing / 2)
            Leaderboard(match: match, limit: 10, fontSize: metrics.eventFont, spacing: metrics.rowSpacing, maxNameWidth: detailWidth)
        }
        if let cricket = match.cricket {
            // The capsule fits its content, and these fill whatever they get:
            // this much, or as far as a longer line above them reaches.
            VStack(alignment: .leading, spacing: metrics.rowSpacing * 1.5) {
                Divider()
                if let now = cricket.now { CricketMiddle(now: now, fontSize: metrics.eventFont, spacing: metrics.rowSpacing * 0.7) }
                OverList(match: match, limit: Self.overLimit, fontSize: metrics.eventFont, spacing: metrics.rowSpacing * 1.3)
            }
            .frame(minWidth: metrics.eventFont * 26, idealWidth: metrics.eventFont * 26, maxWidth: .infinity)
            .padding(.vertical, metrics.rowSpacing / 2)
        } else if !rows.isEmpty {
            Divider().padding(.vertical, metrics.rowSpacing / 2)
            TimelineList(rows: rows, sport: match.sport, fontSize: metrics.eventFont, spacing: metrics.rowSpacing, maxDetailWidth: detailWidth)
        }
    }

    private func secondary(_ text: String) -> some View {
        Text(text)
            .font(.system(size: metrics.eventFont, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

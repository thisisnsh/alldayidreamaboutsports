import AppKit
import Combine
import SwiftUI

// MARK: - Geometry

/// Where the hardware notch sits on a screen — or, on a display without one,
/// the virtual notch the drops come out of: top-center, menu-bar tall.
struct NotchGeometry {
    let hasNotch: Bool
    /// The camera housing's width; 0 on a notchless display.
    let notchWidth: CGFloat
    /// Height of the band under the screen's top edge that content stays
    /// below: the notch's height, or the menu bar's.
    let bandHeight: CGFloat

    init(screen: NSScreen?) {
        guard let screen else {
            hasNotch = false
            notchWidth = 0
            bandHeight = OverlayLayout.fallbackMenuBarHeight
            return
        }
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            hasNotch = true
            notchWidth = screen.frame.width - left.width - right.width
            bandHeight = screen.safeAreaInsets.top
        } else {
            hasNotch = false
            notchWidth = 0
            // 0 when the menu bar auto-hides.
            let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
            bandHeight = menuBar > 0 ? menuBar : OverlayLayout.fallbackMenuBarHeight
        }
    }

    /// Drops emerge from and disappear into the bottom center of the camera
    /// housing. Without a notch, they use the screen's top-center edge.
    func dropOrigin(centerX: CGFloat) -> CGPoint {
        CGPoint(x: centerX, y: hasNotch ? bandHeight : 0)
    }
}

/// The notch outline: square top edge flush with the screen, concave
/// "shoulders" flaring into the top edge at both top corners (the way the
/// hardware notch meets the bezel), and rounded bottom corners. The shoulders
/// draw OUTSIDE `rect` so the rect stays the island's body.
struct NotchIslandShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set {
            topRadius = newValue.first
            bottomRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let top = max(0, min(topRadius, rect.height / 2))
        let bottom = max(0, min(bottomRadius, rect.height - top, rect.width / 2))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX - top, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY + top),
                          control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - bottom))
        path.addQuadCurve(to: CGPoint(x: rect.minX + bottom, y: rect.maxY),
                          control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - bottom, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY - bottom),
                          control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + top))
        path.addQuadCurve(to: CGPoint(x: rect.maxX + top, y: rect.minY),
                          control: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Controller

/// The notch island: alerts drop out of the notch as separate bars, in one
/// panel laid over it.
///
/// One panel, fixed size, at the top-center of the display chosen in
/// Settings; everything inside it animates. The panel only takes the mouse
/// while the pointer is over a settled notification — everywhere else, clicks
/// fall through to whatever is underneath.
@MainActor
final class NotchIsland: ObservableObject {
    static let shared = NotchIsland()

    @Published private(set) var hoveredNotificationID: String?

    /// Fixed panel size: room for a full set of long drops plus their
    /// shadow.
    static let panelSize = CGSize(width: 760, height: 600)
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.8)

    private var panel: NSPanel?
    private var dropsShowing = false
    /// Settled notification slots in panel coordinates, from the SwiftUI view.
    private var notificationFrames: [String: CGRect] = [:]
    private var pointerTimer: Timer?
    private var cancellables: Set<AnyCancellable> = []
    private var hideWork: DispatchWorkItem?
    private var displayObserver: NSObjectProtocol?

    private init() {
        OverlayManager.shared.$activeSet
            .map { !$0.isEmpty }
            .removeDuplicates()
            .sink { [weak self] showing in
                MainActor.assumeIsolated { self?.dropsChanged(showing) }
            }
            .store(in: &cancellables)
        displayObserver = NotificationCenter.default.addObserver(
            forName: .overlayDisplayTargetDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.displayTargetDidChange() }
        }
    }

    /// Prepare the hosting view before publishing the first drop. Creating
    /// it inside `@Published`'s will-set callback can miss that first update.
    func setWillShow() {
        hideWork?.cancel()
        showPanel()
    }

    func notificationFramesChanged(_ frames: [String: CGRect]) {
        notificationFrames = frames
        trackPointer()
    }

    // MARK: State

    private func dropsChanged(_ showing: Bool) {
        dropsShowing = showing
        refresh()
    }

    /// Show the panel while there are drops; hide it once the last one is back
    /// in the notch.
    private func refresh() {
        hideWork?.cancel()
        if !dropsShowing {
            panel?.ignoresMouseEvents = true
            stopPointerPolling()
            setHoveredNotification(nil)
            let work = DispatchWorkItem { [weak self] in
                guard let self, !self.dropsShowing else { return }
                self.panel?.orderOut(nil)
            }
            hideWork = work
            // Long enough for the last drop to settle back into the notch.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
        } else {
            showPanel()
        }
    }

    // MARK: Pointer

    /// Poll the pointer while drops are showing. The panel ignores the mouse
    /// until the pointer is over one, so it gets no tracking events — and
    /// mouse-moved monitors miss moves whenever no window takes them (e.g.
    /// while this app is active).
    private func startPointerPolling() {
        guard pointerTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.trackPointer() }
        }
        RunLoop.main.add(timer, forMode: .common)
        pointerTimer = timer
    }

    private func stopPointerPolling() {
        pointerTimer?.invalidate()
        pointerTimer = nil
    }

    private func trackPointer() {
        guard let panel, panel.isVisible, dropsShowing else {
            setHoveredNotification(nil)
            return
        }
        let pointer = CGPoint(x: NSEvent.mouseLocation.x - panel.frame.minX,
                              y: panel.frame.maxY - NSEvent.mouseLocation.y)
        let notification = notificationFrames.first { $0.value.contains(pointer) }?.key
        let interactive = notification != nil
        if panel.ignoresMouseEvents == interactive { panel.ignoresMouseEvents = !interactive }
        setHoveredNotification(notification)
    }

    private func setHoveredNotification(_ id: String?) {
        guard hoveredNotificationID != id else { return }
        hoveredNotificationID = id
    }

    // MARK: Panel

    private func showPanel() {
        guard let screen = OverlayDisplayTarget.shared.selectedScreen else { return }
        if panel == nil { panel = makePanel() }
        guard let panel else { return }
        startPointerPolling()
        let frame = frame(on: screen)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    private func frame(on screen: NSScreen) -> CGRect {
        let size = Self.panelSize
        return CGRect(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height,
                      width: size.width, height: size.height).integral
    }

    private func displayTargetDidChange() {
        guard let panel else { return }
        guard let screen = OverlayDisplayTarget.shared.selectedScreen else {
            panel.orderOut(nil)
            return
        }
        panel.setFrame(frame(on: screen), display: true)
        if dropsShowing { panel.orderFrontRegardless() }
    }

    private func makePanel() -> NSPanel {
        let panel = IslandPanel(
            contentRect: CGRect(origin: .zero, size: Self.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The island draws its own shadow; AppKit's would outline the panel.
        panel.hasShadow = false
        panel.level = OverlayWindow.level
        panel.collectionBehavior = OverlayWindow.collectionBehavior
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true
        panel.sharingType = .readOnly
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        // The island is the notch: always dark, whatever the app's theme.
        panel.appearance = NSAppearance(named: .darkAqua)

        let hostingView = IslandHostingView(rootView: NotchIslandRoot().environmentObject(AppSession.shared))
        // The panel's frame is ours and fixed; never let the hosting view
        // drive window constraints off the animating island.
        hostingView.sizingOptions = []
        // The panel overlaps the notch, so macOS gives it a top safe-area
        // inset the notch's height — and SwiftUI would push the island down
        // below the notch. The island must start at the screen's top edge.
        hostingView.safeAreaRegions = []
        panel.contentView = hostingView
        return panel
    }
}

/// AppKit may nudge a window's frame off the menu bar / notch area; the
/// island has to sit flush with the screen's top edge.
private final class IslandPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Takes the first click even though the panel never becomes key, so a
/// single click on the island acts.
private final class IslandHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - Views

private struct NotchIslandRoot: View {
    var body: some View {
        ZStack(alignment: .top) {
            NotchDropsLayer()
            RestingNotch()
        }
        .frame(width: NotchIsland.panelSize.width, height: NotchIsland.panelSize.height, alignment: .top)
        // Hit regions and drop paths use the panel's origin, including the
        // space beside the centered content. Name the fixed frame itself.
        .coordinateSpace(name: NotchDropsLayer.space)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}

/// The notch redrawn over itself, black on black, so a drop's neck comes out
/// from behind it. Nothing at all on a display without one.
private struct RestingNotch: View {
    @ObservedObject private var displayTarget = OverlayDisplayTarget.shared

    var body: some View {
        let geometry = NotchGeometry(screen: displayTarget.selectedScreen)
        if geometry.hasNotch {
            // The hardware notch's own corners.
            NotchIslandShape(topRadius: 6, bottomRadius: 9)
                .fill(.black)
                .frame(width: geometry.notchWidth, height: geometry.bandHeight)
                .allowsHitTesting(false)
        }
    }
}

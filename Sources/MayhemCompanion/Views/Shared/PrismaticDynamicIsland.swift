import SwiftUI
import AppKit

// MARK: - Unconstrained Top-Edge Panel + First-Click Hosting View

private final class AlcoveNotchPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        return frameRect
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Ensures single clicks work immediately on the Notch Island even when Prismatic is not the active app.
private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
}

// MARK: - Alcove-Style Concave-Shoulder Notch Shape

private struct AlcoveNotchShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let topR = min(topCornerRadius, rect.width / 6, rect.height / 2)
        let botR = min(bottomCornerRadius, (rect.width - topR * 2) / 2, rect.height / 2)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR, y: rect.minY + topR),
            control: CGPoint(x: rect.minX + topR, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX + topR, y: rect.maxY - botR))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR + botR, y: rect.maxY),
            control: CGPoint(x: rect.minX + topR, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topR - botR, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topR, y: rect.maxY - botR),
            control: CGPoint(x: rect.maxX - topR, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topR, y: rect.minY + topR))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - topR, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Minimal macOS Hardware Notch Dynamic Island Controller

/// Tells the island to fold away before its window goes.
@MainActor
@Observable
final class IslandPresence {
    static let shared = IslandPresence()
    var isLeaving = false
}

@MainActor
public final class NotchDynamicIslandController {
    public static let shared = NotchDynamicIslandController()

    private var panel: AlcoveNotchPanel?
    private var screenObserver: NSObjectProtocol?
    private var currentSize: CGSize = CGSize(width: 196, height: 32)
    private var shrinking: Task<Void, Never>?
    private var leaving: Task<Void, Never>?

    private init() {}

    public var isVisible: Bool {
        panel?.isVisible == true && !IslandPresence.shared.isLeaving
    }

    public func show(appState: AppState) {
        leaving?.cancel()
        leaving = nil
        IslandPresence.shared.isLeaving = false
        if let existing = panel {
            place(existing)
            existing.orderFrontRegardless()
            return
        }

        let metrics = Self.detectNotchMetrics()
        currentSize = CGSize(width: metrics.notchWidth, height: metrics.notchHeight)

        let rootView = NotchDynamicIslandView(notchWidth: metrics.notchWidth, notchHeight: metrics.notchHeight) { [weak self] size in self?.fit(size) }
            .environment(appState)
            .environment(\.locale, InterfaceLocale.current)

        let hosting = FirstMouseHostingView(rootView: rootView)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor

        let p = AlcoveNotchPanel(
            contentRect: Self.frameFlushAtTopNotch(size: currentSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.contentView = hosting
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        p.isFloatingPanel = true
        p.hidesOnDeactivate = false
        // `ignoresMouseEvents` stays untouched: once it is set, clear parts of the window would swallow clicks meant for what lies below.
        p.isMovable = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        place(p)
        p.orderFrontRegardless()
        self.panel = p

        if screenObserver == nil {
            screenObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    guard let self, let panel = self.panel else { return }
                    self.place(panel)
                }
            }
        }
    }

    /// Folds into the notch, then takes the window and its pictures out of memory.
    public func hide() {
        guard panel != nil, leaving == nil else { return }
        IslandPresence.shared.isLeaving = true
        leaving = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            shrinking?.cancel()
            panel?.orderOut(nil)
            panel?.contentView = nil
            panel = nil
            leaving = nil
        }
    }

    /// Grows at once and shrinks only after the island has folded away.
    private func fit(_ size: CGSize) {
        guard let panel, size != currentSize else { return }
        let shrinks = size.height < currentSize.height
        currentSize = size
        shrinking?.cancel()
        guard shrinks else { return place(panel) }
        shrinking = Task {
            try? await Task.sleep(for: .milliseconds(520))
            if !Task.isCancelled { place(panel) }
        }
    }

    private func place(_ panel: AlcoveNotchPanel) {
        panel.setFrame(Self.frameFlushAtTopNotch(size: currentSize), display: true)
    }

    private static func targetScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
    }

    private static func detectNotchMetrics() -> (notchWidth: CGFloat, notchHeight: CGFloat) {
        guard let screen = targetScreen() else {
            return (150, 28)
        }
        let topInset = screen.safeAreaInsets.top
        if topInset > 0,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea {
            let physicalWidth = max(160, screen.frame.width - leftArea.width - rightArea.width)
            return (physicalWidth, topInset)
        }
        let menuBarHeight = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        return (140, min(menuBarHeight, 28))
    }

    private static func frameFlushAtTopNotch(size: CGSize) -> NSRect {
        guard let screen = targetScreen() else {
            return NSRect(x: 400, y: 800, width: size.width, height: size.height)
        }
        let x = round(screen.frame.midX - size.width / 2.0)
        let y = round(screen.frame.maxY - size.height)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }
}

/// Stays as black as the notch while it is pressed.
private struct NotchButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

// MARK: - The island

/// A black bar that belongs to the notch. A click on it lets down what matters right now, another one pulls it up again.
public struct NotchDynamicIslandView: View {
    @Environment(AppState.self) private var app
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let onPreferredFrameChange: (CGSize) -> Void

    @State private var isOpened = Self.startsOpen
    @State private var seed = SkinSeed.next()
    #if DEBUG
    static var startsOpen = false
    #else
    private static let startsOpen = false
    #endif

    /// `bench`: there is something to choose. `select`: champ select without a bench, on the other maps or before it fills.
    private enum Moment: Equatable { case readyCheck, bench, select, queue, idle }

    private var isLeaving: Bool { IslandPresence.shared.isLeaving }

    private var moment: Moment {
        if isLeaving { return .idle }
        switch app.gameflowPhase {
        case .readyCheck: return .readyCheck
        case .champSelect where app.champSelectSession != nil: return champions.count > 1 ? .bench : .select
        case .matchmaking: return .queue
        default: return .idle
        }
    }

    private var isOpen: Bool { isOpened && !isLeaving }

    /// Yours first, then what you can take.
    private var champions: [Int] {
        guard let session = app.champSelectSession else { return [] }
        var ids: [Int] = []
        for id in [session.localPlayer?.championId ?? 0] + session.dealtCardChampionIds + session.sharedBenchChampions.map(\.championId) where id > 0 && !ids.contains(id) { ids.append(id) }
        return ids
    }

    private var hasHeld: Bool { (app.champSelectSession?.localPlayer?.championId ?? 0) > 0 }

    /// The size of what hangs below, without the room for its shadow.
    private var bodySize: CGSize {
        switch moment {
        case .bench: IslandPlan(AppTheme.skin, count: champions.count, hasHeld: hasHeld).size
        case .readyCheck: CGSize(width: (app.autoReadyCheckEnabled ? 246 : 292) + (AppTheme.skin == .ionia ? 34 : 0), height: 46 + hookGap)
        default: CGSize(width: 344, height: 50 + hookGap)
        }
    }

    /// Between the notch and a plate with buttons.
    private var hookGap: CGFloat {
        switch AppTheme.skin {
        case .inGame: 4
        case .roster: 1
        default: 8
        }
    }

    // MARK: Size

    private var ears: (left: CGFloat, right: CGFloat) {
        switch moment {
        case .queue: (0, 50)
        case .bench, .select: (36, 46)
        default: (0, 0)
        }
    }

    private var barWidth: CGFloat { notchWidth + ears.left + ears.right }

    /// The window stays centred under the notch, also when only one ear sticks out. Its clear parts let clicks through.
    private var frame: CGSize {
        let bleed = IslandCraft.bleed * 2, closed = notchWidth + max(ears.left, ears.right) * 2
        return isOpen ? CGSize(width: max(closed, bodySize.width + bleed), height: notchHeight + bodySize.height + bleed) : CGSize(width: closed, height: notchHeight)
    }

    public var body: some View {
        let skin = AppTheme.skin, frame = frame
        ZStack(alignment: .top) {
            // The mask stands still while the island moves, so it comes out of the notch and never crosses the menu bar.
            ZStack(alignment: .top) {
                if isOpen {
                    Group {
                        switch moment {
                        case .readyCheck: plate { readyCheck }
                        case .bench: bench
                        default: plate { switches }
                        }
                    }
                    .frame(width: bodySize.width, height: bodySize.height)
                    .padding(.horizontal, IslandCraft.bleed)
                    .transition(skin.islandDrop)
                }
            }
            .frame(width: frame.width, height: max(0, frame.height - notchHeight), alignment: .top)
            .clipped()
            .padding(.top, notchHeight)
            bar.frame(width: barWidth, height: notchHeight).offset(x: (ears.right - ears.left) / 2)
        }
        .frame(width: frame.width, height: frame.height, alignment: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, skin.groundScheme)
        .environment(\.modeAccent, app.selectedMode.accent)
        .onAppear { onPreferredFrameChange(frame) }
        .onChange(of: frame) { onPreferredFrameChange(self.frame) }
        .onChange(of: moment) { _, new in
            // Opens by itself when there is something to decide, and gets out of the way when there is not.
            withAnimation(AppTheme.skin.arrive) { isOpened = new == .bench || new == .readyCheck }
        }
        .onChange(of: isLeaving) { if isLeaving { withAnimation(AppTheme.skin.arrive) { isOpened = false } } }
    }

    // MARK: The bar

    private var bar: some View {
        Button {
            withAnimation(AppTheme.skin.arrive) { isOpened.toggle() }
        } label: {
            AlcoveNotchShape(topCornerRadius: 7, bottomCornerRadius: 10).fill(.black)
                .overlay(alignment: .trailing) {
                    Group {
                        switch moment {
                        case .queue:
                            SkinTicker(every: 1) { time in Text(waited(time)).foregroundStyle(AppTheme.accent) }
                        case .bench, .select:
                            if let session = app.champSelectSession { SelectCountdown(session: session) { text, _, isLate in Text(text).foregroundStyle(isLate ? AppTheme.loss : AppTheme.accent) } }
                        default: EmptyView()
                        }
                    }
                    .font(AppTheme.font(13, .semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: max(0, ears.right - 6))
                    .padding(.trailing, 9)
                }
                .overlay(alignment: .leading) {
                    if ears.left > 0, let id = app.champSelectSession?.localPlayer?.championId, id > 0 {
                        ChampionAvatarView(champion: app.staticData.championsById[id], size: 20).frame(width: ears.left - 6).padding(.leading, 9)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(NotchButtonStyle())
        .environment(\.colorScheme, .dark)
        .accessibilityLabel(isOpen ? "Close the island" : "Open the island")
    }

    private func waited(_ now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(app.queueStartDate ?? now)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    // MARK: What hangs below

    /// Buttons lie on the skin's own sheet, which is hooked, chained or taped to the notch.
    private func plate<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let skin = AppTheme.skin, size = bodySize, gap = hookGap, bar = barWidth, b = IslandCraft.bleed
        return content()
            .padding(.horizontal, 14)
            .frame(width: size.width, height: size.height - gap)
            .skinPlate(AppTheme.panel, moment == .readyCheck ? AppTheme.accent : .clear)
            .environment(\.skinIsStill, true)
            .environment(\.skinGroundIsPainted, true)
            .padding(.top, gap)
            .overlay {
                Canvas { context, _ in
                    context.translateBy(x: b, y: b)
                    IslandCraft.hang(context, skin, size.width, bar: bar, gap: gap)
                }
                .padding(-b)
                .allowsHitTesting(false)
            }
    }

    private var readyCheck: some View {
        HStack(spacing: 10) {
            Text(app.autoReadyCheckEnabled ? "Accepting for you" : "Match found").font(AppTheme.title(17)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if !app.autoReadyCheckEnabled { Button("Accept") { Task { await app.acceptReadyCheckNow() } }.buttonStyle(EditorialPrimaryButtonStyle()).fixedSize() }
            Button("Decline") { Task { await app.declineReadyCheckNow() } }.buttonStyle(EditorialOutlineButtonStyle()).fixedSize()
        }
    }

    private var bench: some View {
        let ids = champions, held = app.champSelectSession?.localPlayer?.championId ?? 0
        let facts = app.champSelectSession.map { SelectFacts.make(app, $0, order: .best) }
        let options = Dictionary(uniqueKeysWithValues: ((facts?.options ?? []) + [facts?.held].compactMap { $0 }).map { ($0.id, $0) })
        let best = facts?.best.flatMap { best in ids.firstIndex(of: best.id) }
        let plan = IslandPlan(AppTheme.skin, count: ids.count, hasHeld: held > 0, rates: ids.map { options[$0]?.rate ?? 50 })
        let bar = barWidth, seed = seed
        return ZStack(alignment: .topLeading) {
            layer { IslandCraft.back($0, plan, bar: bar, best: best, seed: seed) }
            if let session = app.champSelectSession {
                SelectCountdown(session: session) { _, share, isLate in layer { IslandCraft.time($0, plan, share: share, isLate: isLate) } }
            }
            ForEach(Array(ids.enumerated()), id: \.element) { i, id in
                let box = plan.frame(i)
                Button { Task { await app.benchSwap(championId: id) } } label: {
                    IslandFace(champion: app.staticData.championsById[id], size: box.size, isHeld: id == held, isBest: i == best, place: i)
                        .opacity(app.swapInFlightChampionId == id ? 0.5 : 1)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .disabled(id == held || app.swapInFlightChampionId != nil)
                .help(id == held ? "You are holding \(app.championName(id))" : "Take \(app.championName(id))\n\(options[id].map { "\($0.value), \($0.note)" } ?? "")")
                .accessibilityLabel(id == held ? "You are holding \(app.championName(id))" : "Take \(app.championName(id))")
                .offset(x: box.minX, y: box.minY)
                .transition(.scale(scale: 0.5).combined(with: .opacity))
            }
            if let best { layer { IslandCraft.mark($0, plan, best: best) } }
        }
        .frame(width: plan.size.width, height: plan.size.height, alignment: .topLeading)
        .animation(AppTheme.skin.select, value: ids)
    }

    /// A drawing over the whole island that never catches the pointer.
    private func layer(_ draw: @escaping (GraphicsContext) -> Void) -> some View {
        let b = IslandCraft.bleed
        return Canvas { context, _ in
            context.translateBy(x: b, y: b)
            draw(context)
        }
        .padding(-b)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var switches: some View {
        HStack(spacing: 14) {
            Button("Open app") {
                AppDelegate.focusMainWindow()
                withAnimation(AppTheme.skin.arrive) { isOpened = false }
            }
            .buttonStyle(EditorialPrimaryButtonStyle())
            .fixedSize()
            Spacer(minLength: 0)
            lever("Auto accept", "Accept matches for you", app.autoReadyCheckEnabled) { app.autoReadyCheckEnabled.toggle() }
            lever("Offline", "Appear offline", app.appearOfflineEnabled) { Task { await app.setAppearOffline(!app.appearOfflineEnabled) } }
            lever("Mini panel", "The small window above the client", FloatingChampSelectController.shared.isVisible) { app.toggleFloatingChampSelect() }
        }
    }

    private func lever(_ title: String, _ help: String, _ isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(AppTheme.skin.select) { action() } } label: {
            VStack(spacing: 4) {
                Text(title).font(AppTheme.font(12.5)).foregroundStyle(isOn ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                SkinToggle(isOn: isOn, height: 14)
            }
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel("\(help), \(isOn ? "on" : "off")")
    }
}

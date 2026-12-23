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

@MainActor
public final class NotchDynamicIslandController {
    public static let shared = NotchDynamicIslandController()

    private var panel: AlcoveNotchPanel?
    private var screenObserver: NSObjectProtocol?
    private var currentSize: CGSize = CGSize(width: 196, height: 32)
    private var currentXOffset: CGFloat = 0
    private var shrinking: Task<Void, Never>?

    private init() {}

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public func show(appState: AppState) {
        if let existing = panel {
            repositionPanel(existing, size: currentSize, xOffset: currentXOffset, animated: false)
            existing.orderFrontRegardless()
            return
        }

        let metrics = Self.detectNotchMetrics()
        self.currentSize = CGSize(width: metrics.notchWidth, height: metrics.notchHeight)
        self.currentXOffset = 0

        let rootView = NotchDynamicIslandView(
            hasHardwareNotch: metrics.hasHardwareNotch,
            notchWidth: metrics.notchWidth,
            notchHeight: metrics.notchHeight,
            onPreferredFrameChange: { [weak self] size, xOffset in self?.fit(size, xOffset) }
        )
        .environment(appState)
        .environment(\.locale, InterfaceLocale.current)

        let hosting = FirstMouseHostingView(rootView: rootView)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor

        let initialFrame = Self.frameFlushAtTopNotch(size: currentSize, xOffset: 0)
        let p = AlcoveNotchPanel(
            contentRect: initialFrame,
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
        p.ignoresMouseEvents = false
        p.isMovable = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        p.setFrame(initialFrame, display: true)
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
                    self.repositionPanel(panel, size: self.currentSize, xOffset: self.currentXOffset, animated: false)
                }
            }
        }
    }

    public func hide() {
        panel?.orderOut(nil)
    }

    /// Grows at once and shrinks only after the plate has folded away.
    private func fit(_ size: CGSize, _ xOffset: CGFloat) {
        guard let panel, size != currentSize || xOffset != currentXOffset else { return }
        let shrinks = size.height < currentSize.height
        (currentSize, currentXOffset) = (size, xOffset)
        shrinking?.cancel()
        guard shrinks else { return repositionPanel(panel, size: size, xOffset: xOffset, animated: false) }
        shrinking = Task {
            try? await Task.sleep(for: .milliseconds(520))
            if !Task.isCancelled { repositionPanel(panel, size: size, xOffset: xOffset, animated: false) }
        }
    }

    private func repositionPanel(_ panel: AlcoveNotchPanel, size: CGSize, xOffset: CGFloat, animated: Bool) {
        let target = Self.frameFlushAtTopNotch(size: size, xOffset: xOffset)
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.20
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(target, display: true)
            }
        } else {
            panel.setFrame(target, display: true)
        }
    }

    private static func targetScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
    }

    private static func detectNotchMetrics() -> (hasHardwareNotch: Bool, notchWidth: CGFloat, notchHeight: CGFloat) {
        guard let screen = targetScreen() else {
            return (false, 150, 28)
        }
        let topInset = screen.safeAreaInsets.top
        if topInset > 0,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea {
            let physicalWidth = max(160, screen.frame.width - leftArea.width - rightArea.width)
            return (true, physicalWidth, topInset)
        }
        let menuBarHeight = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        return (false, 140, min(menuBarHeight, 28))
    }

    private static func frameFlushAtTopNotch(size: CGSize, xOffset: CGFloat) -> NSRect {
        guard let screen = targetScreen() else {
            return NSRect(x: 400, y: 800, width: size.width, height: size.height)
        }
        let x = round(screen.frame.midX - size.width / 2.0 + xOffset)
        let y = round(screen.frame.maxY - size.height)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }
}

// MARK: - The island

/// A black bar that belongs to the notch, with what matters right now hanging below it on the skin's own material.
public struct NotchDynamicIslandView: View {
    @Environment(AppState.self) private var app
    let hasHardwareNotch: Bool
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let onPreferredFrameChange: (CGSize, CGFloat) -> Void

    @State private var isOpened = Self.startsOpen
    #if DEBUG
    static var startsOpen = false
    #else
    private static let startsOpen = false
    #endif

    private enum Moment: Equatable { case readyCheck, champSelect, queue, idle }

    private var moment: Moment {
        switch app.gameflowPhase {
        case .readyCheck: .readyCheck
        case .champSelect where app.champSelectSession != nil: .champSelect
        case .matchmaking: .queue
        default: .idle
        }
    }

    private var isOpen: Bool { moment == .readyCheck || (moment != .queue && isOpened) }

    /// Yours first, then what you can take.
    private var champions: [Int] {
        guard let session = app.champSelectSession else { return [] }
        var ids: [Int] = []
        for id in [session.localPlayer?.championId ?? 0] + session.dealtCardChampionIds + session.sharedBenchChampions.map(\.championId) where id > 0 && !ids.contains(id) { ids.append(id) }
        return ids
    }

    private var columns: Int { champions.count <= 7 ? max(6, champions.count) : min(8, (champions.count + 1) / 2) }

    /// Room around the plate for its shadow and what sticks out of it.
    private static let margin = EdgeInsets(top: 9, leading: 20, bottom: 22, trailing: 20)

    private var plateSize: CGSize {
        switch moment {
        case .readyCheck: CGSize(width: 396, height: 76)
        case .champSelect: CGSize(width: CGFloat(columns) * 48 + 24, height: 42 + CGFloat(max(1, (champions.count + columns - 1) / columns)) * 48 + 16)
        case .idle: CGSize(width: 432, height: 76)
        case .queue: .zero
        }
    }

    private var barWidth: CGFloat {
        switch moment {
        case .queue: notchWidth + 64
        case .champSelect where !isOpen: notchWidth + 84
        default: notchWidth
        }
    }

    private var frame: CGSize {
        let margin = Self.margin
        return isOpen ? CGSize(width: max(barWidth, plateSize.width + margin.leading + margin.trailing), height: notchHeight + plateSize.height + margin.top + margin.bottom) : CGSize(width: barWidth, height: notchHeight)
    }

    /// Only the ear with the clock sticks out while you wait for a match.
    private var shift: CGFloat { moment == .queue ? 32 : 0 }

    public var body: some View {
        let skin = AppTheme.skin, frame = frame
        VStack(spacing: 0) {
            bar.frame(width: barWidth, height: notchHeight)
            if isOpen {
                Group {
                    switch moment {
                    case .readyCheck: readyCheck
                    case .champSelect: bench
                    default: switches
                    }
                }
                .frame(width: plateSize.width, height: plateSize.height)
                .skinPlate(AppTheme.panel, moment == .readyCheck ? AppTheme.accent : .clear)
                .environment(\.skinGroundIsPainted, true)
                .padding(Self.margin)
                .transition(skin.reveal)
            }
        }
        .frame(width: frame.width, height: frame.height, alignment: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, skin.groundScheme)
        .environment(\.modeAccent, app.selectedMode.accent)
        .onAppear { onPreferredFrameChange(frame, shift) }
        .onChange(of: frame) { onPreferredFrameChange(self.frame, shift) }
        .onChange(of: shift) { onPreferredFrameChange(self.frame, shift) }
        .onChange(of: moment) { old, new in
            // Opens by itself when there is something to decide.
            if new == .champSelect || old == .champSelect { withAnimation(AppTheme.skin.arrive) { isOpened = new == .champSelect } }
        }
    }

    // MARK: The bar

    private var bar: some View {
        Button {
            guard moment != .readyCheck, moment != .queue else { return }
            withAnimation(AppTheme.skin.arrive) { isOpened.toggle() }
        } label: {
            AlcoveNotchShape(topCornerRadius: 7, bottomCornerRadius: 10).fill(.black)
                .overlay(alignment: .trailing) {
                    switch moment {
                    case .queue:
                        SkinTicker(every: 1) { time in Text(waited(time)).font(AppTheme.font(13, .semibold)).monospacedDigit().foregroundStyle(AppTheme.accent) }.frame(width: 58).padding(.trailing, 6)
                    case .champSelect where !isOpen:
                        HStack(spacing: 4) {
                            SkinGlyph(.cards, size: 13)
                            Text("\(max(0, champions.count - 1))").font(AppTheme.font(13, .semibold)).monospacedDigit()
                        }
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 40)
                        .padding(.trailing, 4)
                    default: EmptyView()
                    }
                }
                .overlay(alignment: .leading) {
                    if moment == .champSelect, !isOpen, let id = app.champSelectSession?.localPlayer?.championId, id > 0 {
                        ChampionAvatarView(champion: app.staticData.championsById[id], size: 20).frame(width: 40).padding(.leading, 4)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .environment(\.colorScheme, .dark)
        .accessibilityLabel(isOpen ? "Close the island" : "Open the island")
    }

    private func waited(_ now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(app.queueStartDate ?? now)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    // MARK: What hangs below

    private var readyCheck: some View {
        HStack(spacing: 13) {
            MapGlyph(app.selectedMode).foregroundStyle(AppTheme.accent).frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text("Match found").font(AppTheme.title(20)).foregroundStyle(AppTheme.inkPrimary)
                Text(app.autoReadyCheckEnabled ? "Prismatic accepts for you" : app.selectedMode.displayName).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            Button("Accept") { Task { await app.acceptReadyCheckNow() } }.buttonStyle(EditorialPrimaryButtonStyle())
            Button("Decline") { Task { await app.declineReadyCheckNow() } }.buttonStyle(EditorialOutlineButtonStyle())
        }
        .padding(.horizontal, 16)
    }

    private var bench: some View {
        let ids = champions, held = app.champSelectSession?.localPlayer?.championId ?? 0
        let facts = app.champSelectSession.map { SelectFacts.make(app, $0, order: .best) }
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                Text(facts?.headline(app) ?? "").font(AppTheme.title(16)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                if let session = app.champSelectSession { SelectCountdown(session: session) { text, _, isLate in Text(text).font(AppTheme.title(16)).monospacedDigit().foregroundStyle(isLate ? AppTheme.loss : AppTheme.accent) } }
            }
            .frame(height: 24)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(stride(from: 0, to: ids.count, by: columns)), id: \.self) { start in
                    HStack(spacing: 8) {
                        ForEach(ids[start..<min(ids.count, start + columns)], id: \.self) { id in
                            Button { Task { await app.benchSwap(championId: id) } } label: {
                                ChampionAvatarView(champion: app.staticData.championsById[id], size: 40, borderColor: id == held ? AppTheme.accent : (id == facts?.best?.id ? AppTheme.win : nil))
                                    .opacity(app.swapInFlightChampionId == id ? 0.5 : 1)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressStyle())
                            .disabled(id == held || app.swapInFlightChampionId != nil)
                            .help(id == held ? "You are holding \(app.championName(id))" : "Take \(app.championName(id))")
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private var switches: some View {
        HStack(spacing: 16) {
            Button("Open Prismatic") {
                AppDelegate.focusMainWindow()
                withAnimation(AppTheme.skin.arrive) { isOpened = false }
            }
            .buttonStyle(EditorialPrimaryButtonStyle())
            Spacer(minLength: 0)
            lever("Auto accept", app.autoReadyCheckEnabled) { app.autoReadyCheckEnabled.toggle() }
            lever("Offline", app.appearOfflineEnabled) { Task { await app.setAppearOffline(!app.appearOfflineEnabled) } }
            lever("Mini panel", FloatingChampSelectController.shared.isVisible) { app.toggleFloatingChampSelect() }
        }
        .padding(.horizontal, 16)
    }

    private func lever(_ title: String, _ isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(AppTheme.skin.select) { action() } } label: {
            VStack(spacing: 6) {
                Text(title).font(AppTheme.font(13)).foregroundStyle(isOn ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                SkinToggle(isOn: isOn, height: 17)
            }
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(isOn ? "on" : "off")")
    }
}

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
    private weak var boundAppState: AppState?

    private init() {}

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public func show(appState: AppState) {
        self.boundAppState = appState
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
            onPreferredFrameChange: { [weak self] newSize, xOffset in
                guard let self, let panel = self.panel else { return }
                self.currentSize = newSize
                self.currentXOffset = xOffset
                self.repositionPanel(panel, size: newSize, xOffset: xOffset, animated: true)
            }
        )
        .environment(appState)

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

// MARK: - Pure-Black Minimal Alcove Notch View

public struct NotchDynamicIslandView: View {
    @Environment(AppState.self) private var appState
    let hasHardwareNotch: Bool
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let onPreferredFrameChange: (CGSize, CGFloat) -> Void

    @State private var isExpanded: Bool = false

    private let pitchBlack = Color(nsColor: .black)

    private var subtleAccent: Color {
        appState.selectedMode.accent
    }

    private enum IslandState: Equatable {
        case readyCheck
        case champSelect
        case matchmaking
        case standby
    }

    private var currentState: IslandState {
        if appState.gameflowPhase == .readyCheck { return .readyCheck }
        if appState.gameflowPhase == .champSelect, appState.champSelectSession != nil { return .champSelect }
        if appState.gameflowPhase == .matchmaking { return .matchmaking }
        return .standby
    }

    private var effectivelyExpanded: Bool {
        if currentState == .readyCheck { return true }
        if currentState == .matchmaking { return false }
        return isExpanded
    }

    private var localChampionId: Int {
        appState.champSelectSession?.localPlayer?.championId ?? 0
    }

    private var benchChampionIds: [Int] {
        guard let session = appState.champSelectSession else { return [] }
        let localId = localChampionId
        var ids: [Int] = []
        for item in (session.benchChampions ?? []) where item.championId > 0 && item.championId != localId {
            if !ids.contains(item.championId) { ids.append(item.championId) }
        }
        for cid in session.dealtCardChampionIds where cid > 0 && cid != localId {
            if !ids.contains(cid) { ids.append(cid) }
        }
        return ids
    }

    private var champSelectAllIds: [Int] {
        var all: [Int] = []
        if localChampionId > 0 { all.append(localChampionId) }
        for cid in benchChampionIds where !all.contains(cid) {
            all.append(cid)
        }
        return all
    }

    private var champGridColumns: Int {
        let count = max(champSelectAllIds.count, 1)
        if count <= 7 { return max(count, 4) }
        return min(8, Int(ceil(Double(count) / 2.0)))
    }

    private var champGridRows: Int {
        let count = champSelectAllIds.count
        if count == 0 { return 1 }
        return Int(ceil(Double(count) / Double(max(champGridColumns, 1))))
    }

    private var targetMetrics: (size: CGSize, xOffset: CGFloat) {
        switch currentState {
        case .matchmaking:
            // ONLY right side of the notch extends by +56pt for the live queue timer
            let rightEar: CGFloat = 56
            return (CGSize(width: notchWidth + rightEar, height: notchHeight), rightEar / 2.0)

        case .readyCheck:
            // Ultra-compact Accept / Decline directly below the notch
            return (CGSize(width: max(notchWidth + 56, 248), height: notchHeight + 40), 0)

        case .champSelect:
            if effectivelyExpanded {
                let cols = champGridColumns
                let rows = champGridRows
                let gridW = CGFloat(cols) * 32 + CGFloat(max(cols - 1, 0)) * 5 + 36
                let w = max(notchWidth + 60, min(gridW, 344))
                let h = notchHeight + (champSelectAllIds.isEmpty ? 34 : (CGFloat(rows) * 32 + CGFloat(max(rows - 1, 0)) * 5 + 20))
                return (CGSize(width: w, height: h), 0)
            } else {
                // Collapsed Champ Select: small selected champion icon on LEFT ear + bench count on RIGHT ear
                return (CGSize(width: notchWidth + 72, height: notchHeight), 0)
            }

        case .standby:
            if effectivelyExpanded {
                return (CGSize(width: max(notchWidth + 68, 256), height: notchHeight + 44), 0)
            } else {
                return (CGSize(width: notchWidth, height: notchHeight), 0)
            }
        }
    }

    private var notchShape: AlcoveNotchShape {
        AlcoveNotchShape(
            topCornerRadius: effectivelyExpanded ? 11 : 7,
            bottomCornerRadius: effectivelyExpanded ? 16 : 10
        )
    }

    public var body: some View {
        let metrics = targetMetrics

        VStack(spacing: 0) {
            // Top Notch Bar — reliable single-click Button to open/close even when app is inactive
            notchTopButton
                .frame(height: notchHeight)

            // Compact Expanded Content
            if effectivelyExpanded {
                expandedContent
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .padding(.top, 2)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(width: metrics.size.width, height: metrics.size.height, alignment: .top)
        .background(pitchBlack)
        .clipShape(notchShape)
        .onChange(of: metrics.size) { _, _ in
            onPreferredFrameChange(metrics.size, metrics.xOffset)
        }
        .onChange(of: metrics.xOffset) { _, _ in
            onPreferredFrameChange(metrics.size, metrics.xOffset)
        }
        .onChange(of: currentState) { oldState, newState in
            if newState == .readyCheck || newState == .champSelect {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                    isExpanded = true
                }
            } else if oldState == .champSelect || oldState == .readyCheck {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                    isExpanded = false
                }
            }
            let updated = targetMetrics
            onPreferredFrameChange(updated.size, updated.xOffset)
        }
        .onAppear {
            onPreferredFrameChange(metrics.size, metrics.xOffset)
        }
    }

    // MARK: - Top Notch Clickable Bar

    private var notchTopButton: some View {
        Button {
            guard currentState != .readyCheck && currentState != .matchmaking else { return }
            withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: 0) {
                if currentState == .matchmaking {
                    Color.clear.frame(width: notchWidth - 4)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(subtleAccent)
                            .frame(width: 4, height: 4)
                        TimelineView(.periodic(from: .now, by: 1.0)) { context in
                            Text(formattedQueueElapsed(now: context.date))
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(Color.white.opacity(0.92))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.trailing, 8)
                } else if currentState == .champSelect && !effectivelyExpanded {
                    // Left Ear: small selected champion icon
                    HStack {
                        if localChampionId > 0 {
                            ChampionAvatarView(
                                champion: appState.staticData.championsById[localChampionId],
                                size: 18,
                                borderColor: subtleAccent.opacity(0.75)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        } else {
                            Circle()
                                .fill(subtleAccent)
                                .frame(width: 5, height: 5)
                        }
                    }
                    .frame(width: 36, alignment: .center)
                    .padding(.leading, 6)

                    // Physical camera notch center
                    Color.clear.frame(maxWidth: .infinity)

                    // Right Ear: minimal bench count
                    Text("\(benchChampionIds.count)B")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(benchChampionIds.isEmpty ? Color.white.opacity(0.45) : subtleAccent.opacity(0.9))
                        .frame(width: 36, alignment: .center)
                        .padding(.trailing, 6)
                } else {
                    // Full pitch-black clickable surface across the notch (1 click opens / 1 click closes)
                    pitchBlack.opacity(0.001)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Expanded Minimal Content

    @ViewBuilder
    private var expandedContent: some View {
        switch currentState {
        case .readyCheck:
            minimalReadyCheckBar
        case .champSelect:
            minimalChampSelectGrid
        case .standby:
            minimalStandbyBar
        case .matchmaking:
            EmptyView()
        }
    }

    // 1. Ultra-Small Ready Check (Match Found + subtle accent ✓ / quiet ✕)
    private var minimalReadyCheckBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Circle()
                    .fill(subtleAccent)
                    .frame(width: 5, height: 5)
                Text("Match Found")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            Button {
                Task { await appState.acceptReadyCheckNow() }
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 34, height: 22)
                    .background(subtleAccent)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("Accept Match")

            Button {
                Task { await appState.declineReadyCheckNow() }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.75))
                    .frame(width: 30, height: 22)
                    .background(Color.white.opacity(0.10))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("Decline Match")
        }
        .padding(.top, 3)
    }

    // 2. Zero-Scroll Compact Champ Select Portrait Grid (Click notch above to collapse/expand)
    private var minimalChampSelectGrid: some View {
        let localId = localChampionId
        let allIds = champSelectAllIds

        return Group {
            if allIds.isEmpty {
                Text("No bench champions")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.45))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
            } else {
                let columns = Array(
                    repeating: GridItem(.fixed(32), spacing: 5),
                    count: champGridColumns
                )
                LazyVGrid(columns: columns, alignment: .center, spacing: 5) {
                    ForEach(allIds, id: \.self) { cid in
                        let champ = appState.staticData.championsById[cid]
                        let isHeld = (cid == localId)
                        let isTarget = !appState.targetTitleChallenges(for: cid).isEmpty
                        let tier = appState.opggMayhemById[cid]?.tierLabel

                        Button {
                            if !isHeld {
                                Task { await appState.benchSwap(championId: cid) }
                            }
                        } label: {
                            ZStack(alignment: .bottomTrailing) {
                                ChampionAvatarView(
                                    champion: champ,
                                    size: 30,
                                    borderColor: isHeld ? subtleAccent : Color.white.opacity(0.14)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .opacity(isHeld ? 1.0 : 0.90)

                                if isTarget {
                                    Circle()
                                        .fill(subtleAccent)
                                        .frame(width: 5.5, height: 5.5)
                                        .overlay(Circle().stroke(pitchBlack, lineWidth: 1))
                                        .offset(x: -1, y: -1)
                                }
                            }
                            .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.plain)
                        .help(
                            isHeld
                                ? "Holding: \(champ?.name ?? "#\(cid)")"
                                : "Swap to \(champ?.name ?? "#\(cid)")\(tier.map { " (\($0))" } ?? "")"
                        )
                    }
                }
                .padding(.top, 3)
            }
        }
    }

    // 3. Compact Pitch-Black Standby Bar (Click notch above to collapse/expand)
    private var minimalStandbyBar: some View {
        HStack(spacing: 6) {
            minimalIconPill(icon: "macwindow", label: "App", active: false) {
                AppDelegate.focusMainWindow()
                withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) { isExpanded = false }
            }
            minimalIconPill(icon: "checkmark.circle", label: "Auto", active: appState.autoReadyCheckEnabled) {
                appState.autoReadyCheckEnabled.toggle()
            }
            minimalIconPill(icon: "eye.slash", label: "Offline", active: appState.appearOfflineEnabled) {
                Task { await appState.setAppearOffline(!appState.appearOfflineEnabled) }
            }
            minimalIconPill(icon: "rectangle.on.rectangle", label: "HUD", active: FloatingChampSelectController.shared.isVisible) {
                appState.toggleFloatingChampSelect()
            }
        }
        .padding(.top, 3)
    }

    private func minimalIconPill(icon: String, label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(active ? subtleAccent : Color.white.opacity(0.75))
                Text(label)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(active ? Color.white : Color.white.opacity(0.72))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 24)
            .background(active ? subtleAccent.opacity(0.14) : Color.white.opacity(0.07))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(active ? subtleAccent.opacity(0.35) : Color.clear, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func formattedQueueElapsed(now: Date) -> String {
        let start = appState.queueStartDate ?? now
        let secs = max(0, Int(now.timeIntervalSince(start)))
        return String(format: "%02d:%02d", secs / 60, secs % 60)
    }
}

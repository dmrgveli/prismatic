import SwiftUI

// MARK: - Shared ObsidianUI Sonar Ping Indicator (`obsidian-status-bars__ping` / `obsidian-active-sessions__ping`)

public struct ObsidianPingDot: View {
    let color: Color
    let active: Bool
    @State private var pulse: Bool = false

    public init(color: Color, active: Bool = true) {
        self.color = color
        self.active = active
    }

    public var body: some View {
        ZStack {
            if active {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                    .scaleEffect(pulse ? 2.3 : 1.0)
                    .opacity(pulse ? 0.0 : 0.6)
                    .animation(.easeOut(duration: 1.8).repeatForever(autoreverses: false), value: pulse)
            }
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
        }
        .frame(width: 14, height: 14)
        .onAppear {
            if active { pulse = true }
        }
        .onChange(of: active) { _, nowActive in
            pulse = nowActive
        }
    }
}

// MARK: - 1) ObsidianUI `status-bars` — Exact Segmented Telemetry + Sonar Ping + Spring-Gliding Tooltip

public struct ObsidianMatchFormStrip: View {
    public struct BarItem: Identifiable {
        public let id: Int64
        public let label: String
        public let subtitle: String
        public let isPositive: Bool
        public let isGold: Bool
        public let intensity: Double
    }

    let title: String
    let items: [BarItem]
    let accent: Color

    @State private var hoveredIndex: Int? = nil

    public init(
        title: String = "RECENT FORM (LAST 20)",
        matches: [ArchivedMatch],
        championsById: [Int: ChampionSummary],
        isArena: Bool = false,
        accent: Color
    ) {
        self.title = title
        self.accent = accent
        let recent = Array(matches.prefix(20).reversed())
        self.items = recent.map { m in
            let champ = championsById[m.championId]?.name ?? "#\(m.championId)"
            let positive = isArena ? ((m.placement > 0 && m.placement <= 4) || m.win) : m.win
            let isFirst = isArena && m.placement == 1
            let resultTag = isArena ? (m.placement > 0 ? "#\(m.placement)" : (positive ? "TOP 4" : "BOT 4")) : (m.win ? "WIN" : "LOSS")
            let kdaNorm = min(max(m.kdaRatio / 6.0, 0.45), 1.0)
            return BarItem(
                id: m.gameId,
                label: "\(champ) · \(resultTag)",
                subtitle: "\(m.kills)/\(m.deaths)/\(m.assists) · \(m.damageToChampions.formatted()) DMG",
                isPositive: positive,
                isGold: isFirst,
                intensity: kdaNorm
            )
        }
    }

    public var body: some View {
        if items.isEmpty { EmptyView() } else {
            let wins = items.filter(\.isPositive).count
            let wr = Double(wins) / Double(max(items.count, 1)) * 100.0
            let hoveredItem = hoveredIndex.flatMap { items.indices.contains($0) ? items[$0] : nil }

            VStack(alignment: .leading, spacing: 10) {
                // Header with ObsidianUI sonar ping + NumberFlow-style rolling percentage
                HStack(spacing: 8) {
                    ObsidianPingDot(color: wr >= 50 ? accent : AppTheme.crimson, active: true)
                    EditorialLabel(title, color: accent)
                    Spacer()
                    Text(String(format: "%.1f%%", wr))
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(wr >= 50 ? accent : AppTheme.crimson)
                    Text("\(wins)W – \(items.count - wins)L")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }

                // Spring-gliding tooltip track + vertical status bars
                GeometryReader { geo in
                    let count = max(items.count, 1)
                    let step = geo.size.width / CGFloat(count)
                    let tooltipCenterX: CGFloat = {
                        guard let idx = hoveredIndex else { return geo.size.width * 0.5 }
                        let rawX = (CGFloat(idx) + 0.5) * step
                        return min(max(rawX, 115), max(geo.size.width - 115, 115))
                    }()

                    ZStack(alignment: .bottomLeading) {
                        // Bars Row
                        HStack(alignment: .bottom, spacing: 4) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                                let isHov = hoveredIndex == idx
                                let barColor: Color = item.isGold ? AppTheme.riftGold : (item.isPositive ? accent : AppTheme.crimson)
                                ZStack(alignment: .bottom) {
                                    Rectangle()
                                        .fill(AppTheme.inactiveCell.opacity(0.45))
                                        .frame(height: 30)
                                    Rectangle()
                                        .fill(barColor.opacity(isHov ? 1.0 : (hoveredIndex == nil ? 0.85 : 0.45)))
                                        .frame(height: max(10, 30 * item.intensity))
                                }
                                .overlay(
                                    Rectangle()
                                        .strokeBorder(isHov ? AppTheme.inkPrimary : Color.clear, lineWidth: 1)
                                )
                                .scaleEffect(y: isHov ? 1.1 : 1.0, anchor: .bottom)
                                .animation(.spring(response: 0.2, dampingFraction: 0.78), value: isHov)
                                .contentShape(Rectangle())
                                .onHover { hovering in
                                    withAnimation(.spring(response: 0.22, dampingFraction: 0.8)) {
                                        if hovering {
                                            hoveredIndex = idx
                                        } else if hoveredIndex == idx {
                                            hoveredIndex = nil
                                        }
                                    }
                                }
                            }
                        }
                        .frame(height: 32)

                        // ObsidianUI Spring-Tracked Floating Tooltip
                        if let hoveredItem {
                            HStack(spacing: 8) {
                                Rectangle()
                                    .fill(hoveredItem.isGold ? AppTheme.riftGold : (hoveredItem.isPositive ? accent : AppTheme.crimson))
                                    .frame(width: 4, height: 14)
                                Text(hoveredItem.label.uppercased())
                                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                Text(hoveredItem.subtitle)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(AppTheme.canvas)
                            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                            .fixedSize()
                            .position(x: tooltipCenterX, y: -14)
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                            .allowsHitTesting(false)
                        }
                    }
                }
                .frame(height: 34)
                .zIndex(20)

                HStack {
                    Text("OLDER")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                    Spacer()
                    Text("LATEST MATCH")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                }
            }
            .padding(13)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        }
    }
}

// MARK: - 2) ObsidianUI `flip-text` — Exact Per-Character Sine-Wave 3D Flip Animation

public struct ObsidianFlipText: View {
    let text: String
    let font: Font
    let color: Color
    let tracking: CGFloat

    @State private var flipped: Bool = false

    public init(
        _ text: String,
        font: Font = .system(size: 26, weight: .black),
        color: Color = AppTheme.inkPrimary,
        tracking: CGFloat = -0.5
    ) {
        self.text = text
        self.font = font
        self.color = color
        self.tracking = tracking
    }

    public var body: some View {
        let chars = Array(text)
        let total = max(chars.count, 1)

        HStack(spacing: tracking < 0 ? 0 : tracking * 0.4) {
            ForEach(Array(chars.enumerated()), id: \.offset) { idx, ch in
                // Exact ObsidianUI sine-wave stagger from flip-text.tsx:
                // sineValue = sin((charIndex / totalChars) * (pi / 2))
                let normalized = Double(idx) / Double(total)
                let staggerDelay = sin(normalized * (.pi / 2.0)) * 0.34

                Text(String(ch))
                    .font(font)
                    .foregroundStyle(color)
                    .rotation3DEffect(
                        .degrees(flipped ? 360 : 0),
                        axis: (x: 1, y: 0, z: 0),
                        perspective: 0.45
                    )
                    .animation(
                        .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.58).delay(staggerDelay),
                        value: flipped
                    )
            }
        }
        .onAppear {
            flipped = true
        }
        .onHover { hovering in
            if hovering {
                flipped.toggle()
            }
        }
        .onChange(of: text) { _, _ in
            flipped.toggle()
        }
    }
}

// MARK: - 3) ObsidianUI `hover-img` — Smooth Scale-In Borderless Floating Image Preview (Zero Popover Arrow)

public struct ObsidianHoverSplashModifier: ViewModifier {
    let champion: ChampionSummary?
    let subtitle: String?
    @State private var isHovering: Bool = false

    public func body(content: Content) -> some View {
        content
            .offset(x: isHovering ? 4 : 0)
            .animation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.25), value: isHovering)
            .onHover { hovering in
                withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                    isHovering = hovering
                }
            }
            .overlay(alignment: .leading) {
                if isHovering, let champion {
                    VStack(alignment: .leading, spacing: 0) {
                        CachedRemoteImage(url: champion.splashURL) {
                            Rectangle().fill(AppTheme.surface)
                        }
                        .frame(width: 240, height: 136)
                        .clipped()

                        HStack {
                            Text(champion.name.uppercased())
                                .font(.system(size: 11.5, weight: .black))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Spacer()
                            if let subtitle, !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(AppTheme.canvas)
                    }
                    .frame(width: 240)
                    .overlay(Rectangle().strokeBorder(AppTheme.inkPrimary.opacity(0.8), lineWidth: 1))
                    .offset(x: 48, y: -12)
                    .transition(.scale(scale: 0.86, anchor: .leading).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .zIndex(99)
                }
            }
            .zIndex(isHovering ? 50 : 0)
    }
}

public extension View {
    func obsidianHoverSplash(champion: ChampionSummary?, subtitle: String? = nil) -> some View {
        modifier(ObsidianHoverSplashModifier(champion: champion, subtitle: subtitle))
    }
}

// MARK: - 4) ObsidianUI `active-sessions` — Exact Live Session Rows with Sonar Ping & Direct Actions

public struct ObsidianActiveSessionsPanel: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ObsidianPingDot(color: appState.isConnected ? modeAccent : AppTheme.crimson, active: appState.isConnected)
                EditorialLabel("ACTIVE SESSIONS & LIVE PIPELINES", color: modeAccent)
                Spacer()
                EditorialTag(appState.isConnected ? "4 SERVICES" : "STANDBY", color: appState.isConnected ? modeAccent : AppTheme.inkSecondary)
            }

            VStack(spacing: 0) {
                sessionRow(
                    icon: "desktopcomputer",
                    name: "League Client (LCU Local HTTPS)",
                    isCurrent: appState.isConnected,
                    detail: appState.isConnected
                        ? "\(appState.currentSummoner?.riotIdDisplay ?? "Summoner") · Phase: \(appState.gameflowPhase.displayName)"
                        : "Waiting for LeagueClientUx process",
                    badge: appState.liveClientPatchVersion.isEmpty ? "LOCAL" : "PATCH \(OPGGMetaService.displayPatch(appState.liveClientPatchVersion))",
                    actionTitle: appState.isConnected ? "Reconnect" : "Connect",
                    actionDisabled: false
                ) {
                    Task { await appState.attemptConnect() }
                }

                sessionRow(
                    icon: "externaldrive.connected.to.line.below",
                    name: "Riot SGP Match Archive",
                    isCurrent: appState.isConnected || !appState.archiveStore.matches.isEmpty,
                    detail: "\(appState.archiveStore.matches.count) personal matches · \(appState.squadMembers.count) squad members cached on disk",
                    badge: appState.isSyncingHistory ? "SYNCING" : "CACHED",
                    actionTitle: appState.isSyncingHistory ? "Syncing..." : "Sync SGP",
                    actionDisabled: !appState.isConnected || appState.isSyncingHistory
                ) {
                    Task { await appState.syncHistoryFromClient() }
                }

                sessionRow(
                    icon: "chart.line.uptrend.xyaxis",
                    name: "OP.GG Global Live Meta",
                    isCurrent: !appState.opggRankedEntries.isEmpty || !appState.opggMayhemChampions.isEmpty,
                    detail: "\(appState.opggMayhemChampions.count) Mayhem · \(appState.opggAramChampions.count) ARAM · \(appState.opggRankedEntries.count) Rift · \(appState.opggArenaChampions.count) Arena",
                    badge: appState.opggMetaPatch.isEmpty ? "GLOBAL" : "v\(appState.opggMetaPatch)",
                    actionTitle: appState.isLoadingOPGGMeta ? "Syncing..." : "Refresh",
                    actionDisabled: appState.isLoadingOPGGMeta
                ) {
                    Task { await appState.refreshOPGGMeta(force: true) }
                }

                sessionRow(
                    icon: "books.vertical.fill",
                    name: "CommunityDragon & LoL Wiki",
                    isCurrent: !appState.staticData.championsById.isEmpty,
                    detail: "\(appState.staticData.championsById.count) Champions · \(appState.staticData.augmentsById.count) Augments · \(appState.staticData.aramBalancesByNameLower.count) ARAM Mods",
                    badge: "\(appState.staticData.titleCatalog.count) TITLES",
                    actionTitle: appState.isRefreshingStaticData ? "Updating..." : "Refresh",
                    actionDisabled: appState.isRefreshingStaticData,
                    isLast: true
                ) {
                    Task { await appState.refreshStaticData(force: true) }
                }
            }
            .background(AppTheme.surface)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        }
    }

    private func sessionRow(
        icon: String,
        name: String,
        isCurrent: Bool,
        detail: String,
        badge: String,
        actionTitle: String,
        actionDisabled: Bool,
        isLast: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(isCurrent ? modeAccent : AppTheme.inkMuted)
                .frame(width: 30, height: 30)
                .background(AppTheme.panel)
                .overlay(Rectangle().strokeBorder(isCurrent ? modeAccent.opacity(0.6) : AppTheme.hairline, lineWidth: 1))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.inkPrimary)
                    if isCurrent {
                        ObsidianPingDot(color: modeAccent, active: true)
                    }
                    EditorialTag(badge, color: isCurrent ? modeAccent : AppTheme.inkSecondary)
                }
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button(actionTitle, action: action)
                .buttonStyle(EditorialOutlineButtonStyle())
                .disabled(actionDisabled)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .overlay(
            Rectangle()
                .fill(isLast ? Color.clear : AppTheme.hairline)
                .frame(height: 1),
            alignment: .bottom
        )
    }
}

import SwiftUI

public struct MainShellView: View {
    private enum StageKey: String, Hashable, CaseIterable {
        case aramHub, riftHub, arenaHub
        case aramMeta, riftMeta, arenaMeta
        case aramArchive, riftArchive, arenaArchive
        case squad, challenges, profile, settings
        case playerLookup
    }

    @Environment(AppState.self) private var appState
    @Namespace private var modePillNS
    @Namespace private var tabBarNS
    @State private var transitionForward: Bool = true
    @State private var mountedStages: Set<StageKey> = [.aramHub]
    @State private var showPremadesPopover: Bool = false
    @AppStorage("prismatic.hasSeenTutorial.v1") private var hasSeenTutorial: Bool = false
    @State private var showTutorial: Bool = false
    @State private var showCommandPalette: Bool = false

    private let modeSections: [AppSection] = [.champSelect, .meta, .archive]
    private let accountSections: [AppSection] = [.squad, .challenges, .profile, .settings]

    public init() {}

    private var activeAccent: Color {
        appState.selectedMode.accent
    }

    private var activeStageKey: StageKey {
        if appState.isShowingPlayerLookup {
            return .playerLookup
        }
        switch appState.selectedSection {
        case .champSelect:
            if appState.isInspectingOtherPlayer {
                return .playerLookup
            }
            switch appState.selectedMode {
            case .aram: return .aramHub
            case .summonersRift: return .riftHub
            case .arena: return .arenaHub
            }
        case .meta:
            switch appState.selectedMode {
            case .aram: return .aramMeta
            case .summonersRift: return .riftMeta
            case .arena: return .arenaMeta
            }
        case .archive:
            switch appState.selectedMode {
            case .aram: return .aramArchive
            case .summonersRift: return .riftArchive
            case .arena: return .arenaArchive
            }
        case .squad: return .squad
        case .challenges: return .challenges
        case .profile: return .profile
        case .settings: return .settings
        }
    }

    public var body: some View {
        let currentKey = activeStageKey

        VStack(spacing: 0) {
            topMasthead

            Rectangle()
                .fill(AppTheme.hairlineStrong)
                .frame(height: 1)

            subNavigationStrip

            Rectangle()
                .fill(AppTheme.hairline)
                .frame(height: 1)

            if let banner = appState.lastStatusBanner {
                HStack(spacing: 10) {
                    Rectangle()
                        .fill(activeAccent)
                        .frame(width: 6, height: 6)
                    Text(AppTheme.cleanLabel(banner))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkPrimary)
                        .lineLimit(1)
                    Spacer()
                    Button("DISMISS") {
                        withAnimation(.easeOut(duration: 0.14)) {
                            appState.lastStatusBanner = nil
                        }
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(AppTheme.inkSecondary)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 7)
                .background(AppTheme.panel)
                .transition(.opacity)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)
            }

            if let inspected = appState.inspectedPlayerReport,
               (appState.isShowingPlayerLookup || appState.selectedSection == .champSelect || appState.selectedSection == .archive) {
                HStack(spacing: 10) {
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            appState.exitPlayerInspection()
                        }
                    } label: {
                        Text("Go Home")
                    }
                    .buttonStyle(DotMorphButtonStyle(accent: activeAccent))

                    EditorialTag("INSPECTING", color: activeAccent, filled: true)

                    Text(inspected.summoner.riotIdDisplay)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(AppTheme.inkPrimary)

                    if let solo = inspected.ranked?.soloDuo {
                        EditorialTag("SOLO \(solo.displayRank)", color: AppTheme.riftGold)
                    }
                    if let flex = inspected.ranked?.flex {
                        EditorialTag("FLEX \(flex.displayRank)", color: AppTheme.cyan)
                    }

                    Spacer()

                    Text("\(inspected.recentMatches.count) matches loaded (\(appState.selectedMode.shortLabel) view)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 7)
                .background(AppTheme.surface)

                Rectangle().fill(activeAccent.opacity(0.65)).frame(height: 1)
            }

            // Single-Active-Stage Rendering
            ZStack {
                stageView(for: currentKey)
                    .id(currentKey)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                    .animation(.easeOut(duration: 0.14), value: currentKey)
                    .clipped()
                    .background(AppTheme.canvas)
            }
        }
        .background(AppTheme.canvas)
        .environment(\.modeAccent, activeAccent)
        .ignoresSafeArea(.container, edges: .top)
        .preferredColorScheme(.dark)
        .onAppear {
            if !hasSeenTutorial {
                showTutorial = true
            }
        }
        .sheet(isPresented: $showTutorial) {
            OnboardingTutorialView {
                hasSeenTutorial = true
                showTutorial = false
            }
            .environment(\.modeAccent, activeAccent)
        }
        .motionMorphingDialog(isPresented: $showCommandPalette) {
            PrismaticCommandPaletteView {
                showCommandPalette = false
            }
            .environment(appState)
            .environment(\.modeAccent, activeAccent)
        }
    }

    @ViewBuilder
    private func stageView(for key: StageKey) -> some View {
        switch key {
        case .aramHub:
            ChampSelectView()
        case .riftHub:
            SummonersRiftHubView()
        case .arenaHub:
            ArenaHubView()
        case .aramMeta:
            MetaHubView()
        case .riftMeta:
            RiftMetaHubView()
        case .arenaMeta:
            ArenaMetaHubView()
        case .aramArchive:
            MayhemArchiveView()
        case .riftArchive:
            SummonersRiftArchiveView()
        case .arenaArchive:
            ArenaArchiveView()
        case .squad:
            SquadLeagueView()
        case .challenges:
            ChallengesView()
        case .profile:
            ProfileView()
        case .settings:
            SettingsView()
        case .playerLookup:
            PlayerLookupView()
        }
    }

    // MARK: - Top Masthead (Traffic Lights + Catalog Spectrum Brand + 3-Mode Switcher + Global Lookup + Controls)

    private var topMasthead: some View {
        HStack(alignment: .center, spacing: 7) {
            Spacer().frame(width: 68)

            HStack(spacing: 7) {
                SavilleSpectrumStrip.brandMark(activeAccent: activeAccent)
                MotionPrimitivesTextRoll(
                    "PRISMATIC",
                    font: .system(size: 11.5, weight: .bold, design: .monospaced),
                    tracking: 1.6,
                    color: AppTheme.inkPrimary,
                    hoverColor: activeAccent
                )
            }

            // Hairline 3-Mode Switcher (Archival-White Active Slot + Right-Edge Mode Color Tab)
            HStack(spacing: 0) {
                ForEach(Array(AppGameMode.allCases.enumerated()), id: \.element.id) { idx, mode in
                    let isSelected = appState.selectedMode == mode
                    Button {
                        guard mode != appState.selectedMode else { return }
                        transitionForward = mode.index > appState.selectedMode.index
                        if !appState.isShowingPlayerLookup {
                            let nextKey = stageKey(for: mode, section: appState.selectedSection)
                            if !mountedStages.contains(nextKey) {
                                mountedStages.insert(nextKey)
                            }
                        }
                        withAnimation(.spring(duration: 0.22, bounce: 0.0)) {
                            appState.selectedMode = mode
                        }
                    } label: {
                        HStack(spacing: 0) {
                            HStack(spacing: 5) {
                                if !isSelected {
                                    Rectangle()
                                        .fill(mode.accent.opacity(0.65))
                                        .frame(width: 3.5, height: 8)
                                }
                                Text(mode.shortLabel)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(0.4)
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? AppTheme.canvas : AppTheme.inkSecondary)
                            }
                            .padding(.horizontal, 8.5)
                            .padding(.vertical, 4)

                            if isSelected {
                                Rectangle()
                                    .fill(mode.accent)
                                    .frame(width: 3.5)
                            }
                        }
                        .background {
                            if isSelected {
                                Rectangle()
                                    .fill(AppTheme.inkPrimary)
                                    .matchedGeometryEffect(id: "activeModePill", in: modePillNS)
                            }
                        }
                        .overlay(alignment: .trailing) {
                            if idx < AppGameMode.allCases.count - 1 {
                                Rectangle()
                                    .fill(AppTheme.hairlineStrong)
                                    .frame(width: 1)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .fixedSize(horizontal: true, vertical: true)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

            // Unified Global Search Bar in the Center Masthead (Champions, Augments, Name#Tag, Commands · ⌘K)
            Button {
                showCommandPalette = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(activeAccent)
                    Text("Search champions, augments, Name#Tag...")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AppTheme.inkMuted)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("⌘K")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(AppTheme.surface)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                }
                .padding(.leading, 8)
                .padding(.trailing, 4)
                .frame(minWidth: 150, idealWidth: 265, maxWidth: 340)
                .frame(height: 24)
                .background(AppTheme.panel)
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut("k", modifiers: .command)
            .help("Global Search — Champions, Augments, Player Lookup (Name#Tag), and Commands (⌘K)")

            Spacer(minLength: 4)

            // Right Controls
            HStack(spacing: 6) {
                if !appState.activeSessionPremades.isEmpty {
                    let premadeCount = max(appState.activeSessionPremades.names.count, appState.activeSessionPremades.puuids.count)
                    Button {
                        showPremadesPopover.toggle()
                    } label: {
                        HStack(spacing: 4) {
                            EditorialTag("\(premadeCount) Premade", color: AppTheme.premadeColor)
                        }
                    }
                    .buttonStyle(.plain)
                    .fixedSize(horizontal: true, vertical: false)
                    .help("Click to view premade teammates")
                    .popover(isPresented: $showPremadesPopover, arrowEdge: .bottom) {
                        premadesPopoverContent
                    }
                }

                Button {
                    showTutorial = true
                } label: {
                    Image(systemName: "questionmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AppTheme.inkSecondary)
                        .frame(width: 24, height: 24)
                        .background(AppTheme.panel)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Open Prismatic Guide & Signal Bar Legend")

                Button {
                    appState.toggleFloatingChampSelect()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "macwindow.on.rectangle")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("Mini")
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(AppTheme.inkPrimary)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                }
                .fixedSize(horizontal: true, vertical: false)
                .buttonStyle(.plain)
                .help("Toggle Always-on-Top Mini Champ Select Floating Panel")

                Button {
                    Task { await appState.setAppearOffline(!appState.appearOfflineEnabled) }
                } label: {
                    HStack(spacing: 0) {
                        HStack(spacing: 4) {
                            Image(systemName: appState.appearOfflineEnabled ? "eye.slash.fill" : "eye.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(appState.appearOfflineEnabled ? "Offline" : "Online")
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(appState.appearOfflineEnabled ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 8)
                        .frame(height: 24)

                        if appState.appearOfflineEnabled {
                            Rectangle()
                                .fill(AppTheme.crimson)
                                .frame(width: 3.5, height: 24)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: true)
                    .background(appState.appearOfflineEnabled ? AppTheme.inkPrimary : AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(appState.appearOfflineEnabled ? AppTheme.inkPrimary : AppTheme.hairline, lineWidth: 1))
                }
                .fixedSize(horizontal: true, vertical: false)
                .buttonStyle(.plain)

                HStack(spacing: 5) {
                    Rectangle()
                        .fill(appState.isConnected ? activeAccent : AppTheme.crimson)
                        .frame(width: 6, height: 6)
                    Text((appState.isConnected ? appState.gameflowPhase.displayName : "Offline").uppercased())
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .lineLimit(1)
                        .foregroundStyle(appState.isConnected ? AppTheme.inkPrimary : AppTheme.inkSecondary)
                }
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(AppTheme.panel)
                .overlay(Rectangle().strokeBorder(appState.isConnected ? activeAccent.opacity(0.45) : AppTheme.hairline, lineWidth: 1))
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.trailing, 12)
        }
        .padding(.top, 2)
        .padding(.bottom, 6)
        .frame(height: 36)
        .background(AppTheme.canvas)
    }

    private var premadesPopoverContent: some View {
        let snap = appState.activeSessionPremades
        let isLiveLobby = !appState.currentPremades.isEmpty
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                EditorialLabel("Premade Party (\(max(snap.names.count, snap.puuids.count)))", color: AppTheme.premadeColor)
                Spacer()
                EditorialTag(isLiveLobby ? "ACTIVE LOBBY" : "REMEMBERED", color: isLiveLobby ? activeAccent : AppTheme.inkSecondary)
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if snap.names.isEmpty {
                Text("\(snap.puuids.count) premade player(s) detected in party.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(snap.names, id: \.self) { name in
                        HStack(spacing: 8) {
                            Rectangle()
                                .fill(AppTheme.premadeColor)
                                .frame(width: 4, height: 14)
                            PlayerNameActionMenu(name, font: .system(size: 12.5, weight: .semibold), color: AppTheme.inkPrimary)
                            Spacer()
                            Button("Profile") {
                                showPremadesPopover = false
                                mountedStages.insert(.playerLookup)
                                appState.openGlobalPlayerLookup(name)
                            }
                            .buttonStyle(EditorialOutlineButtonStyle())
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(AppTheme.surface)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                }
            }
        }
        .padding(14)
        .frame(width: 280)
        .background(AppTheme.panel)
    }

    private func stageKey(for mode: AppGameMode, section: AppSection) -> StageKey {
        switch section {
        case .champSelect:
            switch mode {
            case .aram: return .aramHub
            case .summonersRift: return .riftHub
            case .arena: return .arenaHub
            }
        case .meta:
            switch mode {
            case .aram: return .aramMeta
            case .summonersRift: return .riftMeta
            case .arena: return .arenaMeta
            }
        case .archive:
            switch mode {
            case .aram: return .aramArchive
            case .summonersRift: return .riftArchive
            case .arena: return .arenaArchive
            }
        case .squad: return .squad
        case .challenges: return .challenges
        case .profile: return .profile
        case .settings: return .settings
        }
    }

    // MARK: - Row 2: Separated Mode Tabs (Left) vs Account & Utilities (Right)

    private var subNavigationStrip: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                HStack(spacing: 5) {
                    AnimataPulseBeacon(color: activeAccent, active: appState.isConnected)
                    Text(appState.selectedMode.shortLabel)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(AppTheme.inkPrimary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(AppTheme.panel)
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                .fixedSize(horizontal: true, vertical: false)
                .padding(.trailing, 8)

                ForEach(modeSections) { section in
                    navTabButton(section: section, indicatorColor: activeAccent)
                }
            }
            .padding(.leading, 14)

            Spacer(minLength: 16)

            HStack(spacing: 4) {
                Rectangle()
                    .fill(AppTheme.hairlineStrong)
                    .frame(width: 1, height: 16)
                    .padding(.trailing, 8)

                ForEach(accountSections) { section in
                    navTabButton(section: section, indicatorColor: activeAccent)
                }
            }
            .padding(.trailing, 14)
        }
        .frame(height: 38)
        .background(AppTheme.canvas)
    }

    private func navTabButton(section: AppSection, indicatorColor: Color) -> some View {
        let isActive = !appState.isShowingPlayerLookup && appState.selectedSection == section
        let all = AppSection.allCases
        let targetIdx = all.firstIndex(of: section) ?? 0
        let currentIdx = all.firstIndex(of: appState.selectedSection) ?? 0

        return Button {
            if appState.isShowingPlayerLookup {
                withAnimation(.easeOut(duration: 0.16)) {
                    appState.isShowingPlayerLookup = false
                }
            }
            guard section != appState.selectedSection else { return }
            transitionForward = targetIdx > currentIdx
            let nextKey = stageKey(for: appState.selectedMode, section: section)
            if !mountedStages.contains(nextKey) {
                mountedStages.insert(nextKey)
            }
            withAnimation(.spring(duration: 0.22, bounce: 0.0)) {
                appState.selectedSection = section
            }
        } label: {
            HStack(spacing: 5) {
                if accountSections.contains(section) {
                    Image(systemName: section.systemImage)
                        .font(.system(size: 10.5, weight: isActive ? .semibold : .regular))
                }
                Text(section.rawValue)
                    .font(.system(size: 11.5, weight: isActive ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? AppTheme.inkPrimary : AppTheme.inkMuted)
            .padding(.horizontal, 10)
            .frame(height: 38)
            .fixedSize(horizontal: true, vertical: false)
            .overlay(alignment: .bottom) {
                if isActive {
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(AppTheme.inkPrimary)
                            .frame(height: 2)
                        Rectangle()
                            .fill(indicatorColor)
                            .frame(width: 12, height: 2)
                    }
                    .matchedGeometryEffect(id: "activeTabBar", in: tabBarNS)
                }
            }
            .fancyUnderlineSweep(accent: indicatorColor, isActive: isActive)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

public struct MenuBarStatusView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openWindow) private var openWindow

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(appState.isConnected ? appState.selectedMode.accent : AppTheme.crimson)
                    .frame(width: 7, height: 7)
                Text(appState.isConnected ? "LEAGUE CLIENT CONNECTED" : "WAITING FOR CLIENT")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(AppTheme.inkPrimary)
            }

            Text("Mode: \(appState.selectedMode.displayName) · \(appState.gameflowPhase.displayName)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.inkSecondary)

            if !appState.currentPremades.isEmpty {
                Text("Premades: \(appState.currentPremades.puuids.count)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.premadeColor)
            }

            if let honorMsg = appState.lastHonorMessage {
                Text(honorMsg)
                    .font(.caption2)
                    .foregroundStyle(appState.selectedMode.accent)
            }

            if appState.isConnected {
                Divider()
                Button(appState.appearOfflineEnabled ? "Appear Offline: ON (Switch to Online)" : "Appear Offline: OFF (Go Offline)") {
                    Task { await appState.setAppearOffline(!appState.appearOfflineEnabled) }
                }
                Button("Clear Tokens & Title") {
                    Task { await appState.clearAllChallengeTokensAndTitle() }
                }
                .disabled(appState.isApplyingPreset)
            }

            Divider()

            Button("Open Prismatic") {
                AppDelegate.focusMainWindow()
                openWindow(id: "main")
            }

            Button("Toggle Mini Champ Select Panel") {
                appState.toggleFloatingChampSelect()
            }

            Button("Reconnect Client") {
                Task { await appState.attemptConnect() }
            }

            Divider()

            Button("Quit") {
                NSApp.terminate(nil)
            }
        }
        .padding(12)
        .frame(width: 240)
    }
}

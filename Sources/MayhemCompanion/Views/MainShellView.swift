import SwiftUI

/// The window: the skin's ground, a way to get around, and the page that is open.
public struct MainShellView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("prismatic.hasSeenTutorial.v1") private var hasSeenTutorial = false
    @State private var showsGuide = false
    @State private var showsSearch = false
    @State private var noticeHeight: CGFloat = 0
    @AppStorage(ChampionTint.storageKey) private var wearsChampion = true

    public init() {}

    public var body: some View {
        let page = appState.shellPage, skin = AppTheme.skin, accent = appState.selectedMode.accent
        let _ = EntranceClock.show("\(skin.rawValue)\(page.rawValue)")

        GeometryReader { geo in
            if MatchRest.shared.putsPagesAway {
                Color(nsColor: NSColor(hex: ThemeState.shared.palette.groundHex))
            } else {
                interface(page, geo.size)
            }
        }
        .restsDuringMatches()
        .task(id: skin) { Soundscape.shared.prepare(skin) }
        .task { await DayClock.shared.run() }
        .task(id: "\(appState.archiveStore.matches.first?.championId ?? 0)|\(wearsChampion)|\(appState.staticData.championsById.count)") {
            guard !appState.staticData.championsById.isEmpty else { return }
            await ChampionTint.follow(appState.staticData.championsById[appState.archiveStore.matches.first?.championId ?? 0], isOn: wearsChampion)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { _ in
            let windows = NSApp.windows.filter { $0.canBecomeMain && !($0 is NSPanel) }
            MatchRest.shared.windowChanged(isCovered: !windows.contains { $0.occlusionState.contains(.visible) })
        }
        .environment(\.skinGroundIsPainted, true)
        .environment(\.modeAccent, accent)
        .environment(\.locale, InterfaceLocale.current)
        .environment(\.colorScheme, skin.groundScheme)
        .ignoresSafeArea(.container, edges: .top)
        .preferredColorScheme(skin.groundScheme)
        .modifier(HudKeys(isActive: skin == .inGame && !showsGuide && !showsSearch && appState.openedMatch == nil && appState.finale == nil))
        .background {
            Button("Search") { showsSearch = true }.keyboardShortcut("k", modifiers: .command).hidden()
        }
        .onAppear { if !hasSeenTutorial { showsGuide = true } }
        .onChange(of: hasSeenTutorial) { if !hasSeenTutorial { showsGuide = true } }
        .skinDialog(isPresented: Binding(get: { appState.openedMatch != nil }, set: { if !$0 { appState.openedMatch = nil } })) {
            if let match = appState.openedMatch { MatchSheet(match: match) { appState.openedMatch = nil }.environment(\.modeAccent, accent) }
        }
        .skinDialog(isPresented: Binding(get: { showsGuide }, set: { if !$0 { closeGuide() } })) {
            OnboardingTutorialView(onDismiss: closeGuide).environment(\.modeAccent, accent)
        }
        .skinDialog(isPresented: $showsSearch, top: 84) {
            PrismaticCommandPaletteView { showsSearch = false }
                .environment(appState)
                .environment(\.modeAccent, accent)
        }
    }

    private func interface(_ page: ShellPage, _ size: CGSize) -> some View {
        let skin = AppTheme.skin
        return ZStack {
            ZStack {
                SkinGround(mode: appState.selectedMode, isNear: showsWorld(page))
                    .environment(\.realmPlan, skin.realm.map { RealmPlan($0, size) })
                    .id("\(skin.rawValue)\(appState.selectedMode.rawValue)")
                    .transition(reduceMotion ? .opacity : skin.groundTurn)
            }
            .animation(reduceMotion ? .easeOut(duration: 0.15) : skin.turnTiming, value: appState.selectedMode)
            StreakLayer(isFront: false).ignoresSafeArea()
            // In the match screen the world of a hub covers the ground and brings its own weather.
            if !(skin == .inGame && page.isHub) { SkinAmbience().ignoresSafeArea() }
            if skin == .inGame { hud(page) } else if let realm = skin.realm { region(realm, page, size) } else { sheet(page) }
            StreakLayer(isFront: true).ignoresSafeArea()
        }
        .frame(width: size.width, height: size.height)
        .showsPageDialogs()
        .overlay {
            // While something else lies in front of the window the end is not told to nobody.
            if let match = appState.finale, !MatchRest.shared.isActive, !MatchRest.shared.isCovered {
                MatchFinale(match: match, close: closeFinale) {
                    closeFinale()
                    appState.openedMatch = match
                }
                .id(match.gameId)
                .transition(.opacity)
            }
        }
        .environment(\.pageWidth, size.width)
    }

    private func closeFinale() { withAnimation(.easeInOut(duration: 0.35)) { appState.finale = nil } }

    private func closeGuide() {
        hasSeenTutorial = true
        showsGuide = false
    }

    /// The bar on top, the page below it.
    private func sheet(_ page: ShellPage) -> some View {
        VStack(spacing: 0) {
            ShellBar(showsSearch: $showsSearch, showsGuide: $showsGuide)
                .zIndex(2)
            notices
                .zIndex(1)
            stage(page)
        }
    }

    /// The match screen: the world fills the window and the interface lies on top of it.
    private func hud(_ page: ShellPage) -> some View {
        stage(page)
            .environment(\.noticeHeight, noticeHeight)
            .safeAreaInset(edge: .bottom, spacing: 0) { HudConsole(showsSearch: $showsSearch, isHub: page.isHub) }
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    HudTopStrip(showsGuide: $showsGuide)
                    notices.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in withAnimation(AppTheme.skin.arrive) { noticeHeight = height } }
                }
            }
    }

    /// The regions show the whole of their world behind a hub. While champions are being chosen or played, only the camp stays as it is;
    /// a temple or a town would be in the way of what there is to read.
    private func showsWorld(_ page: ShellPage) -> Bool {
        guard page.isHub else { return false }
        return AppTheme.skin.realm == nil || AppTheme.skin.realm == .freljord || (appState.champSelectSession == nil && appState.liveGameSession == nil)
    }

    /// A region: its menu lies in the world, and the page takes what is left of the window.
    private func region(_ realm: Realm, _ page: ShellPage, _ size: CGSize) -> some View {
        let plan = RealmPlan(realm, size)
        return ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                notices.zIndex(1).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in withAnimation(AppTheme.skin.arrive) { noticeHeight = height } }
                stage(page).environment(\.realmPlan, plan.lowered(by: noticeHeight)).environment(\.pageWidth, plan.stage.width)
            }
            .padding(plan.insets)
            RealmShell(plan: plan, showsSearch: $showsSearch, showsGuide: $showsGuide)
        }
        .frame(width: size.width, height: size.height)
        .environment(\.realmPlan, plan)
    }

    private func stage(_ page: ShellPage) -> some View {
        ZStack {
            stageView(for: page)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.pageMode, page.mode)
                .id(page)
                .transition(reduceMotion ? .opacity : AppTheme.skin.turn)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : AppTheme.skin.turnTiming, value: page)
        // In the match screen pages pass behind the console.
        .clipShape(Rectangle().inset(by: AppTheme.skin == .inGame ? -200 : (AppTheme.skin.realm != nil && page.isHub ? -2000 : 0)))
    }

    @ViewBuilder private func stageView(for page: ShellPage) -> some View {
        switch page {
        case .aramHub: ChampSelectView()
        case .riftHub: SummonersRiftHubView()
        case .arenaHub: ArenaHubView()
        case .aramMeta: MetaHubView()
        case .riftMeta: RiftMetaHubView()
        case .arenaMeta: ArenaMetaHubView()
        case .aramArchive: MayhemArchiveView()
        case .riftArchive: SummonersRiftArchiveView()
        case .arenaArchive: ArenaArchiveView()
        case .squad: SquadLeagueView()
        case .challenges: ChallengesView()
        case .profile: ProfileView()
        case .settings: SettingsView()
        case .playerLookup: PlayerLookupView()
        }
    }

    // MARK: - Notices

    @ViewBuilder private var notices: some View {
        let skin = AppTheme.skin
        VStack(spacing: 8) {
            if let banner = appState.lastStatusBanner {
                HStack(spacing: 10) {
                    SkinMark(AppTheme.accent, height: 16)
                    Text(AppTheme.cleanLabel(banner))
                        .font(AppTheme.font(13, .semibold))
                        .foregroundStyle(AppTheme.inkPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button { withAnimation(skin.arrive) { appState.lastStatusBanner = nil } } label: {
                        SkinGlyph(.close, size: 11).foregroundStyle(AppTheme.inkSecondary).frame(width: 22, height: 22).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss")
                }
                .padding(.leading, 14)
                .padding(.trailing, 8)
                .padding(.vertical, 6)
                .skinPlate(AppTheme.surface)
                .transition(skin.reveal)
            }
            if let report = appState.inspectedPlayerReport {
                inspected(report).transition(skin.reveal)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, appState.lastStatusBanner == nil && appState.inspectedPlayerReport == nil ? 0 : 10)
        .animation(skin.arrive, value: appState.lastStatusBanner)
    }

    private func inspected(_ report: PlayerLookupReport) -> some View {
        HStack(spacing: 12) {
            Button("Back to you") {
                withAnimation(AppTheme.skin.select) { appState.exitPlayerInspection() }
            }
            .buttonStyle(EditorialPrimaryButtonStyle())
            Text("Looking at \(report.summoner.riotIdDisplay)")
                .font(AppTheme.font(14, .semibold))
                .foregroundStyle(AppTheme.inkPrimary)
                .lineLimit(1)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    if let solo = report.ranked?.soloDuo { EditorialTag("Solo \(solo.title)", color: AppTheme.gold) }
                    if let flex = report.ranked?.flex { EditorialTag("Flex \(flex.title)", color: AppTheme.info) }
                }
                EmptyView()
            }
            Spacer(minLength: 8)
            Text(report.recentMatches.count == 1 ? "1 match" : "\(report.recentMatches.count) matches")
                .font(AppTheme.font(12.5))
                .foregroundStyle(AppTheme.inkSecondary)
                .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .skinPlate(AppTheme.surface)
    }
}

import SwiftUI

/// What others see when they open your profile: three tokens, a title, and the picture behind them.
public struct ProfileView: View {
    private enum Tab: String, CaseIterable { case tokens = "Tokens and title", background = "Background" }

    @Environment(AppState.self) private var appState
    @Environment(\.pageWidth) private var pageWidth
    @State private var tab: Tab = .tokens
    @State private var slots: [Int64?] = [nil, nil, nil]
    @State private var place = 0
    @State private var titleId = ""
    @State private var titleName = ""
    @State private var tokenSearch = ""
    @State private var rank = "All"
    @State private var titleSearch = ""
    @State private var shownTokens = 48
    @State private var shownTitles = 90
    @State private var championSearch = ""
    @State private var championId: Int?
    @State private var skins: [ChampionSkinInfo] = []
    @State private var isLoadingSkins = false
    @State private var skinTask: Task<Void, Never>?
    @State private var shown = 0

    #if DEBUG
    static var startsWithBackground = false
    #endif

    public init() {
        #if DEBUG
        if Self.startsWithBackground { _tab = State(initialValue: .background) }
        #endif
    }

    public var body: some View {
        TabPages(scope: "profile", tabs: Tab.allCases, tab: $tab, title: { $0.rawValue }, key: tab.rawValue) {
            EmptyView()
        } extra: {
            HStack(spacing: 10) {
                if tab == .tokens {
                    Button("Take everything off") {
                        slots = [nil, nil, nil]
                        titleId = ""
                        titleName = ""
                        Task { await appState.clearAllChallengeTokensAndTitle() }
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                    .disabled(!appState.isConnected || appState.isApplyingPreset)
                    Button(appState.isApplyingPreset ? "Saving" : "Save to your profile") {
                        let ids = slots.compactMap { $0 }
                        Task { await appState.applyChallengePreset(challengeIds: ids, titleId: titleId, bannerAccent: appState.challengeSummary?.bannerId) }
                    }
                    .buttonStyle(EditorialPrimaryButtonStyle())
                    .disabled(!appState.isConnected || appState.isApplyingPreset || !isChanged)
                }
                SkinIconButton(.refresh, "Read your profile again") {
                    Task {
                        await appState.refreshChallenges()
                        await appState.refreshChallengePreferencesData()
                    }
                }
                .disabled(!appState.isConnected)
            }
        } page: {
            switch tab {
            case .tokens: tokensPage
            case .background: backgroundPage
            }
        }
        .onAppear(perform: readWorn)
        .onChange(of: appState.challengeSummary) { readWorn() }
        .onDisappear { skinTask?.cancel() }
    }

    private var isChanged: Bool {
        let worn = appState.challengeSummary
        return slots.compactMap { $0 } != Array((worn?.equippedTokenIds ?? []).prefix(3)) || titleId != (worn?.title?.preferenceValue ?? "")
    }

    private func readWorn() {
        guard let worn = appState.challengeSummary else { return }
        let ids = worn.equippedTokenIds
        slots = (0..<3).map { ids.indices.contains($0) ? ids[$0] : nil }
        titleId = worn.title?.preferenceValue ?? ""
        titleName = worn.title?.name ?? ""
    }

    // MARK: - Tokens and title

    private var tokensPage: some View {
        let known = Dictionary(appState.challenges.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let favourite = appState.archiveStore.matches.isEmpty ? nil : appState.cachedChampionStatsById.values.max { $0.games < $1.games }?.championId
        return ArchivePage(spacing: 24) {
            HeroBanner(champion: (favourite ?? appState.favoriteChampionOrder.first).flatMap { appState.staticData.championsById[$0] }, title: appState.currentSummoner?.gameName ?? "Your profile", height: pageWidth < 860 ? 278 : 322) {
                Text(titleName.isEmpty ? "No title" : titleName).font(AppTheme.label(20)).foregroundStyle(titleName.isEmpty ? AppTheme.inkSecondary : AppTheme.accent).lineLimit(1).contentTransition(.opacity)
                HStack(alignment: .top, spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        TokenPlace(number: i + 1, challenge: slots[i].flatMap { known[$0] }, isTaken: slots[i] != nil, isPicked: place == i) { withAnimation(AppTheme.skin.select) { place = i } } clear: { withAnimation(AppTheme.skin.arrive) { slots[i] = nil } }
                    }
                }
            }
            if !appState.isConnected {
                HStack(spacing: 12) {
                    SkinGlyph(.warning, size: 18).foregroundStyle(AppTheme.accent)
                    Text("The League client is closed. Open it to read your tokens and titles and to save a change.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary)
                    Spacer(minLength: 0)
                }
                .padding(14)
                .skinPlate(AppTheme.surface)
            }
            tokenPicker
            titlePicker
        }
    }

    private var tokenPicker: some View {
        let own = appState.challenges.filter { LCUChallenge.tierRank($0.currentLevel) > 0 }
        let ranks = ["All"] + ChallengeRank.all.reversed().filter { level in own.contains { ($0.currentLevel ?? "").uppercased() == level } }.map(AppTheme.sentenceCase)
        let list = own.filter { challenge in
            (rank == "All" || (challenge.currentLevel ?? "").caseInsensitiveCompare(rank) == .orderedSame) && (tokenSearch.isEmpty || challenge.name.localizedCaseInsensitiveContains(tokenSearch) || (challenge.descriptionShort ?? "").localizedCaseInsensitiveContains(tokenSearch))
        }.sorted { a, b in
            let x = LCUChallenge.tierRank(a.currentLevel), y = LCUChallenge.tierRank(b.currentLevel)
            return x != y ? x > y : a.name < b.name
        }
        return VStack(alignment: .leading, spacing: 12) {
            FilterLine(hint: "Search tokens", search: $tokenSearch, title: "A token for the \(["first", "second", "third"][place]) place") { SkinTabs(ranks, selection: $rank, padding: 9, folds: true) { $0 } }
            if list.isEmpty {
                NothingFound(title: own.isEmpty ? "No tokens here yet" : "No such token", hint: own.isEmpty ? "Your challenges are read from the League client." : "None of your tokens fits these filters.", action: own.isEmpty ? nil : ("Show every token", { tokenSearch = ""; rank = "All" }))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 236), spacing: 14)], spacing: 0) {
                    ForEach(list.prefix(shownTokens)) { challenge in
                        PickTile(title: challenge.name, note: ChallengeRank.title(challenge.currentLevel), isPicked: slots.contains(challenge.id)) { withAnimation(AppTheme.skin.arrive) { wear(challenge.id) } } face: { ChallengeCrest(level: challenge.currentLevel, size: 42) }
                    }
                }
                .padding(10)
                .skinPlate(AppTheme.panel, clips: false, isLong: true)
                if list.count > shownTokens { Button("Show all \(list.count) tokens") { withAnimation(AppTheme.skin.arrive) { shownTokens = .max } }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity) }
            }
        }
    }

    /// Puts a token into the chosen place. One that is already worn changes places with it.
    private func wear(_ id: Int64) {
        if let other = slots.firstIndex(of: id), other != place { slots[other] = slots[place] }
        slots[place] = id
        if let empty = slots.firstIndex(of: nil) { place = empty }
    }

    private var titlePicker: some View {
        let list = appState.unlockedTitles.filter { titleSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(titleSearch) }.sorted { $0.name < $1.name }
        return VStack(alignment: .leading, spacing: 12) {
            FilterLine(hint: "Search titles", search: $titleSearch, title: "A title under your name") { EmptyView() }
            if appState.unlockedTitles.isEmpty {
                NothingFound(title: "No titles here yet", hint: "The titles you have earned are read from the League client.", action: nil)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 204), spacing: 14)], spacing: 0) {
                    if titleSearch.isEmpty { PickTile(title: "No title", isPicked: titleId.isEmpty) { withAnimation(AppTheme.skin.arrive) { titleId = ""; titleName = "" } } }
                    ForEach(list.prefix(shownTitles)) { title in
                        PickTile(title: title.name, isPicked: !title.preferenceValue.isEmpty && titleId == title.preferenceValue) { withAnimation(AppTheme.skin.arrive) { titleId = title.preferenceValue; titleName = title.name } }
                    }
                }
                .padding(10)
                .skinPlate(AppTheme.panel, clips: false, isLong: true)
                if list.count > shownTitles { Button("Show all \(list.count) titles") { withAnimation(AppTheme.skin.arrive) { shownTitles = .max } }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity) }
            }
        }
    }

    // MARK: - Background

    private var champions: [ChampionSummary] {
        let stats = appState.cachedChampionStatsById
        return appState.staticData.allChampionsSorted.filter { championSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(championSearch) }.sorted { a, b in
            let x = stats[a.id]?.games ?? 0, y = stats[b.id]?.games ?? 0
            return x != y ? x > y : a.name < b.name
        }
    }

    private var backgroundPage: some View {
        let list = champions, current = appState.staticData.championsById[championId ?? list.first?.id ?? 0]
        return GeometryReader { geo in
            let isNarrow = geo.size.width < 780
            Group {
                if isNarrow {
                    VStack(spacing: 0) {
                        VStack(spacing: 10) {
                            SkinField("Search champions", text: $championSearch)
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 8) { ForEach(list) { champion in Button { pick(champion.id) } label: { ChampionAvatarView(champion: champion, size: 48, borderColor: champion.id == current?.id ? AppTheme.accent : nil) }.buttonStyle(PressStyle()).help(champion.name) } }.padding(4)
                            }
                            .frame(height: 58)
                        }
                        .padding(14)
                        skinsPage(current, room: geo.size.width)
                    }
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(spacing: 10) {
                            SkinField("Search champions", text: $championSearch)
                            ScrollView {
                                LazyVStack(spacing: 0) { ForEach(list) { champion in PickTile(title: champion.name, isPicked: champion.id == current?.id) { pick(champion.id) } face: { ChampionAvatarView(champion: champion, size: 34) } } }
                            }
                            .padding(.vertical, 5)
                            .skinPlate(AppTheme.panel)
                        }
                        .frame(width: 244)
                        .padding(EdgeInsets(top: 8, leading: 20, bottom: 20, trailing: 0))
                        skinsPage(current, room: geo.size.width - 264)
                    }
                }
            }
        }
        .onAppear { if skins.isEmpty, let first = current { pick(first.id) } }
    }

    private func skinsPage(_ champion: ChampionSummary?, room: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if skins.isEmpty {
                    if isLoadingSkins {
                        SkinSpinner(size: 40).frame(maxWidth: .infinity, minHeight: 320)
                    } else {
                        NothingFound(title: "No pictures came back", hint: "The splash art of \(champion?.name ?? "this champion") could not be loaded.", action: champion.map { one in ("Try again", { pick(one.id) }) })
                    }
                } else {
                    let i = min(max(shown, 0), skins.count - 1), skin = skins[i]
                    VStack(alignment: .leading, spacing: 14) {
                        SkinArt(champion: nil, framing: .scene, url: skin.splashURL, isPlain: true)
                            .id(skin.id)
                            .transition(AppTheme.skin.reveal)
                            .frame(height: min(430, room * 0.46))
                            .frame(maxWidth: .infinity)
                            .clipped()
                            .cardEdge(AppTheme.accent)
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(skin.name).font(AppTheme.title(27)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.6)
                                Text("Picture \(i + 1) of \(skins.count). It also works with skins you do not own.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            SkinIconButton(.left, "The one before", size: 34) { step(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
                            SkinIconButton(.right, "The next one", size: 34) { step(1) }.keyboardShortcut(.rightArrow, modifiers: [])
                            Button(appState.isApplyingPreset ? "Saving" : "Put it behind your profile") { Task { await appState.setProfileBackground(skinId: skin.id, skinName: skin.name) } }
                                .buttonStyle(EditorialPrimaryButtonStyle())
                                .disabled(!appState.isConnected || appState.isApplyingPreset)
                                .help(appState.isConnected ? "Change the background of your profile" : "Open the League client first")
                        }
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 212), spacing: 16)], spacing: 16) {
                        ForEach(Array(skins.enumerated()), id: \.element.id) { n, one in SplashTile(skin: one, isPicked: n == i) { withAnimation(AppTheme.skin.arrive) { shown = n } } }
                    }
                }
            }
            .padding(EdgeInsets(top: 8, leading: 20, bottom: 28, trailing: 20))
        }
    }

    private func step(_ by: Int) {
        guard !skins.isEmpty else { return }
        withAnimation(AppTheme.skin.arrive) { shown = (shown + by + skins.count) % skins.count }
    }

    private func pick(_ id: Int) {
        championId = id
        skinTask?.cancel()
        isLoadingSkins = true
        skinTask = Task {
            let loaded = await appState.fetchChampionSkins(championId: id)
            guard !Task.isCancelled else { return }
            withAnimation(AppTheme.skin.arrive) {
                shown = 0
                skins = loaded
                isLoadingSkins = false
            }
        }
    }
}

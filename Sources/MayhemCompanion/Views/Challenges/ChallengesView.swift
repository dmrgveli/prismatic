import SwiftUI

/// Challenges, the champions they still ask for, and the titles they pay.
public struct ChallengesView: View {
    private enum Tab: String, CaseIterable { case challenges = "Challenges", champions = "By champion", titles = "Titles" }
    private enum Place: Hashable { case challenge(Int64), champion(Int), title(Int64) }
    private enum Only: String, CaseIterable { case all = "All", champions = "By champion", other = "Everything else" }
    private enum TitlePart: String, CaseIterable { case locked = "To earn", unlocked = "Yours", event = "Events", all = "All" }
    private enum Order: String, CaseIterable { case fewest = "Nearly done", most = "Most to do", name = "Name" }

    @Environment(AppState.self) private var appState
    @State private var tab: Tab = .challenges
    /// What was opened on top of the tab, one after another.
    @State private var path: [Place] = []
    @State private var challengeSearch = ""
    @State private var category = "All"
    @State private var only: Only = .all
    @State private var championSearch = ""
    @State private var order: Order = .fewest
    @State private var titleSearch = ""
    @State private var titlePart: TitlePart = .locked
    @State private var shownTitles = 40

    // Worked out once per change of the data, not with every keystroke.
    @State private var cachedChallengeById: [Int64: LCUChallenge] = [:]
    @State private var cachedChampionProgress: [Int: (done: Int, total: Int)] = [:]
    @State private var cachedResolvedTitles: [ResolvedTitle] = []

    #if DEBUG
    /// Opens an inner page at once, so that it can be drawn without a click.
    enum Preview { case challenge(Int64), champion(Int), title(Int64), champions, titles }
    static var preview: Preview?
    #endif

    public init() {
        #if DEBUG
        switch Self.preview {
        case .challenge(let id): _path = State(initialValue: [.challenge(id)])
        case .champion(let id): _path = State(initialValue: [.champion(id)])
        case .title(let id): _path = State(initialValue: [.title(id)])
        case .champions: _tab = State(initialValue: .champions)
        case .titles: _tab = State(initialValue: .titles)
        case nil: break
        }
        #endif
    }

    private var fingerprint: String {
        let sum = appState.challenges.reduce(into: 0) { $0 &+= Int($1.currentValue ?? 0) }
        return "\(appState.challenges.count)-\(sum)-\(appState.unlockedTitles.count)-\(appState.allClientTitles.count)-\(appState.staticData.championsById.count)-\(appState.staticData.titleCatalog.count)-\(appState.challengeSummary?.title?.itemId ?? -1)"
    }

    private func rebuildCaches() {
        let byId = Dictionary(appState.challenges.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let tracked = appState.challenges.filter(\.isChampionTracked).map { (challenge: $0, done: $0.completedChampionSet, allowed: $0.eligibleChampionIdSet) }
        var progress: [Int: (done: Int, total: Int)] = [:]
        for champion in appState.staticData.allChampionsSorted {
            let asked = tracked.filter { $0.allowed?.contains(champion.id) ?? true }
            progress[champion.id] = (asked.filter { $0.done.contains(champion.id) }.count, asked.count)
        }
        cachedChallengeById = byId
        cachedChampionProgress = progress
        cachedResolvedTitles = buildResolvedTitles(challengeById: byId)
    }

    public var body: some View {
        TabPages(scope: "challenges", tabs: Tab.allCases, tab: Binding { tab } set: { tab = $0; path = [] }, title: { $0.rawValue }, key: "\(tab.rawValue)-\(path.count)-\(path.last.map { "\($0)" } ?? "")-\(appState.challenges.isEmpty)") {
            EmptyView()
        } extra: {
            if appState.isLoadingChallenges {
                SkinSpinner(size: 24).frame(width: 28, height: 28)
            } else {
                SkinIconButton(.refresh, "Read your challenges again") { Task { await appState.refreshChallenges() } }.disabled(!appState.isConnected)
            }
        } page: {
            if appState.challenges.isEmpty {
                EmptyStage("Your challenges live in the client", message: "Open League of Legends. Prismatic then shows which challenges are close, and which champions they still need.") {
                    Button("Read them from the client") { Task { await appState.refreshChallenges() } }.buttonStyle(EditorialPrimaryButtonStyle()).disabled(!appState.isConnected)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                switch path.last {
                case .challenge(let id): if let challenge = challengeById[id] { challengePage(challenge) } else { overview }
                case .champion(let id): championPage(id)
                case .title(let id): if let title = titles.first(where: { $0.itemId == id }) { titlePage(title) } else { overview }
                case nil:
                    switch tab {
                    case .challenges: overview
                    case .champions: championsPage
                    case .titles: titlesPage
                    }
                }
            }
        }
        .task(id: fingerprint) { rebuildCaches() }
    }

    private var challengeById: [Int64: LCUChallenge] { cachedChallengeById.isEmpty ? Dictionary(appState.challenges.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }) : cachedChallengeById }
    private var titles: [ResolvedTitle] { cachedResolvedTitles.isEmpty ? buildResolvedTitles(challengeById: challengeById) : cachedResolvedTitles }

    private var backTitle: String {
        guard path.count > 1 else { return tab == .challenges ? "Every challenge" : (tab == .champions ? "Every champion" : "Every title") }
        switch path[path.count - 2] {
        case .challenge(let id): return "Back to \(challengeById[id]?.name ?? "the challenge")"
        case .champion(let id): return "Back to \(appState.championName(id))"
        case .title(let id): return "Back to \(titles.first { $0.itemId == id }?.name ?? "the title")"
        }
    }

    private var backButton: some View {
        Button { _ = path.popLast() } label: {
            HStack(spacing: 7) {
                SkinGlyph(.left, size: 12)
                Text(backTitle)
            }
        }
        .buttonStyle(EditorialOutlineButtonStyle())
        .keyboardShortcut(.cancelAction)
    }

    /// Champions a challenge still needs, the ones you play most first.
    private func missing(_ challenge: LCUChallenge) -> [Int] {
        guard challenge.isChampionTracked else { return [] }
        let done = challenge.completedChampionSet, stats = appState.cachedChampionStatsById
        return challenge.eligibleChampions(from: appState.staticData.allChampionsSorted).map(\.id).filter { !done.contains($0) }.sorted { (stats[$0]?.games ?? 0, $1) > (stats[$1]?.games ?? 0, $0) }
    }

    // MARK: - Every challenge

    private var overview: some View {
        let categories = ["All"] + Set(appState.challenges.map(\.normalizedCategory)).sorted().map(AppTheme.sentenceCase)
        let list = appState.challenges.filter { challenge in
            guard category == "All" || challenge.normalizedCategory.caseInsensitiveCompare(category) == .orderedSame else { return false }
            guard only == .all || (only == .champions) == challenge.isChampionTracked else { return false }
            return challengeSearch.isEmpty || challenge.name.localizedCaseInsensitiveContains(challengeSearch) || (challenge.descriptionShort ?? "").localizedCaseInsensitiveContains(challengeSearch)
        }.sorted { a, b in
            if a.isMaxTier != b.isMaxTier { return b.isMaxTier }
            return a.progressFraction != b.progressFraction ? a.progressFraction > b.progressFraction : a.name < b.name
        }
        let near = appState.challenges.filter { !$0.isMaxTier && $0.nextTierThreshold != nil && $0.isCapstone != true && ($0.currentValue ?? 0) > 0 }.sorted { a, b in
            a.isChampionTracked != b.isChampionTracked ? a.isChampionTracked : a.progressFraction > b.progressFraction
        }.prefix(3)
        return ArchivePage(spacing: 24) {
            standing
            if !near.isEmpty, challengeSearch.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("Closest to the next rank", size: 20)
                    EvenGrid(minimum: 320, spacing: 18) {
                        ForEach(Array(near.enumerated()), id: \.element.id) { i, challenge in ChallengeCard(challenge: challenge, next: missing(challenge), isLit: i == 0) { path.append(.challenge(challenge.id)) } }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                FilterLine(hint: "Search challenges", search: $challengeSearch) {
                    SkinTabs(categories, selection: $category, padding: 9, folds: true) { $0 }
                    SkinTabs(Only.allCases, selection: $only, padding: 9, folds: true) { $0.rawValue }
                }
                if list.isEmpty {
                    NothingFound(title: "No such challenge", hint: "None of your challenges fits these filters.", action: ("Show every challenge", { challengeSearch = ""; category = "All"; only = .all }))
                } else {
                    ListSheet { ForEach(list) { row($0) } }
                }
            }
        }
    }

    private func row(_ challenge: LCUChallenge, _ mark: Color? = nil) -> some View {
        let asked = challenge.isChampionTracked ? challenge.eligibleChampions(from: appState.staticData.allChampionsSorted).count : 0
        return ListRow(
            face: .rank(challenge.currentLevel), title: challenge.name, tags: [(ChallengeRank.title(challenge.currentLevel), ChallengeRank.color(challenge.currentLevel))], note: challenge.descriptionShort ?? challenge.description ?? "",
            cells: [
                challenge.isMaxTier ? RowCell("Highest rank", "", AppTheme.gold, width: 150) : RowCell(ChallengeRank.number(challenge.remainingToNextTier.map(ceil)), "more for \(ChallengeRank.title(challenge.nextLevel))", ChallengeRank.color(challenge.nextLevel), width: 150),
                asked > 0 ? RowCell("\(challenge.completedChampionSet.count) of \(asked)", "champions", width: 96) : RowCell(ChallengeRank.number(challenge.currentValue), "so far", width: 96)
            ],
            mark: mark, meter: (challenge.isMaxTier ? 1 : challenge.progressFraction, challenge.isMaxTier ? AppTheme.gold : ChallengeRank.color(challenge.nextLevel))
        ) { path.append(.challenge(challenge.id)) }
    }

    /// Your standing over all challenges.
    private var standing: some View {
        let summary = appState.challengeSummary, all = appState.challenges.filter { $0.isCapstone != true }, high = all.filter { LCUChallenge.tierRank($0.currentLevel) >= 7 }.count
        let tracked = appState.challenges.filter(\.isChampionTracked), top = appState.challenges.filter(\.isMaxTier).count
        return HStack(spacing: 24) {
            ChallengeCrest(level: summary?.overallChallengeLevel, size: 128)
            VStack(alignment: .leading, spacing: 3) {
                Text(ChallengeRank.title(summary?.overallChallengeLevel)).font(AppTheme.title(42)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.6)
                Text(summary?.totalChallengeScore.map { "\($0.formatted()) challenge points" } ?? "Points are read from the client").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary)
                if let title = summary?.title?.name, !title.isEmpty { Text("You wear the title \(title)").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
            }
            .frame(minWidth: 230, alignment: .leading)
            FigureStrip(minimum: 132) {
                FigureCell(label: "Challenges", value: "\(all.count)", note: "\(tracked.count) by champion")
                FigureCell(label: "Master or higher", value: "\(high)", note: top == 0 ? "none at the top yet" : "\(top) at the very top", color: AppTheme.gold)
                FigureCell(label: "Titles", value: "\(titles.filter(\.isUnlocked).count)", note: "of \(titles.count)")
            }
        }
    }

    // MARK: - One challenge

    private func challengePage(_ challenge: LCUChallenge) -> some View {
        let roster = challenge.isChampionTracked ? challenge.eligibleChampions(from: appState.staticData.allChampionsSorted) : []
        let parts = children(of: challenge), prizes = titles.filter { $0.challengeId == challenge.id }
        return ArchivePage(spacing: 22) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 24) {
                    ChallengeCrest(level: challenge.currentLevel, size: 126)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(challenge.name).font(AppTheme.name(38, challenge.name)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.55)
                        Text(challenge.description ?? challenge.descriptionShort ?? "").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
                        FlowRow(spacing: 9, lineSpacing: 7) {
                            EditorialTag(ChallengeRank.title(challenge.currentLevel), color: ChallengeRank.color(challenge.currentLevel), filled: true)
                            if !challenge.isMaxTier { EditorialTag(ChallengeRank.goal(challenge), color: ChallengeRank.color(challenge.nextLevel)) }
                            if challenge.hasRestrictedChampionPool { EditorialTag("Only for \(roster.count) champions", color: AppTheme.inkSecondary) }
                            ForEach(prizes.prefix(3)) { EditorialTag("Pays the title \($0.name)", color: AppTheme.gold) }
                        }
                        .padding(.top, 3)
                    }
                    Spacer(minLength: 0)
                    backButton
                }
                RankLadder(challenge: challenge)
            }
            .padding(22)
            .skinPlate(AppTheme.panel, clips: false)
            if !roster.isEmpty { DoneWall(champions: roster, done: challenge.completedChampionSet) { path.append(.champion($0)) } }
            if !parts.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("Made up of \(parts.count) challenges", size: 20)
                    ListSheet { ForEach(parts) { row($0) } }
                }
            }
        }
    }

    // MARK: - Champions

    private var championsPage: some View {
        let list = appState.staticData.allChampionsSorted.filter { championSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(championSearch) || $0.alias.localizedCaseInsensitiveContains(championSearch) }
        let left = { (id: Int) -> Int in cachedChampionProgress[id].map { $0.total - $0.done } ?? 0 }
        let played = { (id: Int) -> Int in appState.cachedChampionStatsById[id]?.games ?? 0 }
        let open = { (id: Int) in path.append(.champion(id)) }
        let face = { (id: Int) -> FaceShelf.Face in
            let rest = left(id), total = cachedChampionProgress[id]?.total ?? 0
            return FaceShelf.Face(id: id, value: rest == 0 ? "All \(total) done" : "\(rest) to do", note: rest == 0 ? "" : "of \(total)", color: rest == 0 ? AppTheme.win : AppTheme.inkPrimary)
        }
        // Who needs the least, and of those the ones you play anyway.
        let next = list.map(\.id).filter { left($0) > 0 }.sorted { left($0) != left($1) ? left($0) < left($1) : played($0) > played($1) }.prefix(6)
        let steps: [(title: String, range: ClosedRange<Int>)] = [("One to go", 1...1), ("Two to go", 2...2), ("Three to go", 3...3), ("Four or five to go", 4...5), ("Six to nine to go", 6...9), ("Ten and more to go", 10...9999), ("All done", 0...0)]
        return ArchivePage(spacing: 18) {
            FilterLine(hint: "Search champions", search: $championSearch, title: "What everybody still has to do") { SkinTabs(Order.allCases, selection: $order, padding: 10) { $0.rawValue } }
            if list.isEmpty {
                NothingFound(title: "No such champion", hint: "Nobody fits this search.", action: ("Show everybody", { championSearch = "" }))
            } else if !championSearch.isEmpty || order == .name {
                FaceShelf(title: championSearch.isEmpty ? "Everybody" : "Found", hint: "\(list.count) \(list.count == 1 ? "champion" : "champions")", faces: list.map { face($0.id) }, open: open)
            } else {
                if order == .fewest, !next.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SkinHeading("Play one of these next", size: 20)
                        ChampWall(width: 158) {
                            ForEach(Array(next.enumerated()), id: \.element) { i, id in
                                ChampCard(champion: appState.staticData.championsById[id], top: "\(left(id)) to do", name: appState.championName(id), note: "of \(cachedChampionProgress[id]?.total ?? 0) challenges", isLit: i == 0, seed: 20 + i) { open(id) }
                            }
                        }
                    }
                }
                ForEach(order == .most ? steps.dropLast().reversed() + [steps[steps.count - 1]] : steps, id: \.title) { step in
                    let faces = list.map(\.id).filter { step.range.contains(left($0)) }.sorted { left($0) != left($1) ? (left($0) < left($1)) == (order == .fewest) : played($0) > played($1) }.map(face)
                    FaceShelf(title: step.title, hint: faces.count == 1 ? "" : "\(faces.count) champions", faces: faces, open: open)
                }
            }
        }
    }

    private func championPage(_ id: Int) -> some View {
        let asked = appState.challenges.filter { $0.isChampionEligible(id) }.sorted { $0.progressFraction > $1.progressFraction }
        let missing = asked.filter { !$0.completedChampionSet.contains(id) }, done = asked.filter { $0.completedChampionSet.contains(id) }, own = appState.cachedChampionStatsById[id]
        return ArchivePage(spacing: 22) {
            HeroBanner(champion: appState.staticData.championsById[id], title: appState.championName(id), height: 230) {
                BannerFigures {
                    BannerFigure("\(missing.count)", missing.count == 1 ? "challenge to do" : "challenges to do")
                    BannerFigure("\(done.count)", "done", AppTheme.win)
                    if let own, own.games > 0 { BannerFigure(String(format: "%.0f%%", own.winRate), "won in \(own.games) \(own.games == 1 ? "game" : "games")", own.winRate >= 50 ? AppTheme.win : AppTheme.loss) }
                }
                backButton.padding(.top, 2)
            }
            if !missing.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("Still to do", size: 20)
                    ListSheet { ForEach(missing) { row($0) } }
                }
            }
            if !done.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("Done", size: 20)
                    ListSheet { ForEach(done) { row($0, AppTheme.win) } }
                }
            }
        }
    }

    // MARK: - Titles

    private var titlesPage: some View {
        let known = challengeById, target = titles.first { $0.itemId == appState.targetTitleId }
        let list = titles.filter { title in
            switch titlePart {
            case .locked: guard !title.isUnlocked, title.challengeId != nil else { return false }
            case .unlocked: guard title.isUnlocked else { return false }
            case .event: guard !title.isUnlocked, title.challengeId == nil else { return false }
            case .all: break
            }
            return titleSearch.isEmpty || title.name.localizedCaseInsensitiveContains(titleSearch) || (title.challengeId.flatMap { known[$0]?.name } ?? "").localizedCaseInsensitiveContains(titleSearch)
        }
        return ArchivePage(spacing: 22) {
            if let target, titleSearch.isEmpty {
                Button { path.append(.title(target.itemId)) } label: {
                    HStack(spacing: 20) {
                        ChallengeCrest(level: target.requiredLevel, size: 84)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("The title you are after").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary)
                            TitlePlate(title: target.name, size: 40)
                            SkinMeter(target.progress, color: AppTheme.accent, segments: 30).frame(height: 11).frame(maxWidth: 420)
                        }
                        Spacer(minLength: 0)
                        Figure(String(format: "%.0f%%", target.progress * 100), size: 42, color: AppTheme.accent)
                    }
                    .padding(18)
                    .skinPlate(AppTheme.panel, AppTheme.accent)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            }
            VStack(alignment: .leading, spacing: 12) {
                FilterLine(hint: "Search titles", search: $titleSearch, title: titlePart == .unlocked ? "\(list.count) titles are yours" : (titlePart == .event ? "Titles from events and past seasons" : "Titles, the closest first")) { SkinTabs(TitlePart.allCases, selection: $titlePart, padding: 10) { $0.rawValue } }
                if list.isEmpty {
                    NothingFound(title: "No such title", hint: "None of the titles fits these filters.", action: ("Show every title", { titleSearch = ""; titlePart = .all }))
                } else {
                    ListSheet {
                        ForEach(list.prefix(shownTitles)) { title in
                            ListRow(
                                face: .rank(title.requiredLevel), title: title.name, tags: title.isUnlocked ? [("Yours", AppTheme.win)] : (title.itemId == appState.targetTitleId ? [("Your goal", AppTheme.accent)] : []),
                                note: title.challengeId.flatMap { known[$0]?.name }.map { "\($0), \(ChallengeRank.title(title.requiredLevel))" } ?? "From an event or a past season",
                                cells: title.isUnlocked || title.challengeId == nil ? [] : [RowCell(String(format: "%.0f%%", title.progress * 100), title.targetValue > 0 ? "\(ChallengeRank.number(title.currentValue)) of \(ChallengeRank.number(title.targetValue))" : "", title.progress >= 0.75 ? AppTheme.win : AppTheme.inkPrimary, width: 130)],
                                meter: title.isUnlocked || title.challengeId == nil ? nil : (title.progress, title.progress >= 0.75 ? AppTheme.win : ChallengeRank.color(title.requiredLevel))
                            ) { path.append(.title(title.itemId)) }
                        }
                    }
                    if list.count > shownTitles {
                        Button("Show \(min(60, list.count - shownTitles)) more of \(list.count)") { withAnimation(AppTheme.skin.arrive) { shownTitles += 60 } }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func titlePage(_ title: ResolvedTitle) -> some View {
        let root = title.challengeId.flatMap { challengeById[$0] }, parts = root.map(children) ?? [], isGoal = appState.targetTitleId == title.itemId
        let feeding = [root?.id].compactMap { $0 } + parts.map(\.id), short = parts.filter { $0.progressFraction < 1 && !$0.isMaxTier }.sorted { $0.progressFraction > $1.progressFraction }.prefix(3)
        return ArchivePage(spacing: 22) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 24) {
                    ChallengeCrest(level: title.requiredLevel, size: 120)
                    VStack(alignment: .leading, spacing: 7) {
                        TitlePlate(title: title.name, size: 48, color: title.isUnlocked ? AppTheme.win : AppTheme.inkPrimary)
                        Text(root.map { "Paid by \($0.name) at \(ChallengeRank.title(title.requiredLevel))." } ?? "This title comes from an event or a past season.").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary)
                        if let text = root?.description ?? root?.descriptionShort { Text(text).font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary).fixedSize(horizontal: false, vertical: true) }
                        HStack(spacing: 10) {
                            if !feeding.isEmpty, !title.isUnlocked {
                                if isGoal {
                                    Button("Stop working on it") { appState.clearTargetTitle() }.buttonStyle(EditorialOutlineButtonStyle())
                                } else {
                                    Button("Make it my goal") { appState.pinTargetTitle(itemId: title.itemId, name: title.name, feedingChallengeIds: feeding) }.buttonStyle(EditorialPrimaryButtonStyle())
                                }
                            }
                            backButton
                        }
                        .padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 0) {
                        Figure(title.isUnlocked ? "Yours" : String(format: "%.0f%%", title.progress * 100), size: 44, color: title.isUnlocked ? AppTheme.win : AppTheme.accent)
                        if title.targetValue > 0 { Text("\(ChallengeRank.number(title.currentValue)) of \(ChallengeRank.number(title.targetValue))").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
                    }
                }
                SkinMeter(title.progress, color: title.isUnlocked ? AppTheme.win : AppTheme.accent, segments: 40).frame(height: 13)
            }
            .padding(22)
            .skinPlate(AppTheme.panel, isGoal ? AppTheme.accent : .clear, clips: false)
            if !short.isEmpty, !title.isUnlocked {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("The shortest way there", size: 20)
                    EvenGrid(minimum: 320, spacing: 18) { ForEach(Array(short.enumerated()), id: \.element.id) { i, challenge in ChallengeCard(challenge: challenge, next: missing(challenge), isLit: i == 0) { path.append(.challenge(challenge.id)) } } }
                }
            }
            if !parts.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("All \(parts.count) challenges that count", size: 20)
                    ListSheet { ForEach(parts) { row($0) } }
                }
            } else if let root, root.isChampionTracked {
                DoneWall(champions: root.eligibleChampions(from: appState.staticData.allChampionsSorted), done: root.completedChampionSet) { path.append(.champion($0)) }
            }
        }
    }

    private func children(of challenge: LCUChallenge) -> [LCUChallenge] { collectChildChallenges(for: challenge, from: challengeById) }

    // MARK: - Where titles come from

    private struct ResolvedTitle: Identifiable, Hashable {
        let itemId: Int64
        let name: String
        let challengeId: Int64?
        let requiredLevel: String?
        let requiredThreshold: Double?
        let isUnlocked: Bool
        let progress: Double
        let currentValue: Double
        let targetValue: Double

        var id: Int64 { itemId }
    }

    private func buildResolvedTitles(challengeById: [Int64: LCUChallenge]) -> [ResolvedTitle] {
        // Unlocked lookup from LCU local-player titles + currently equipped title
        var unlockedItemIds = Set(appState.unlockedTitles.compactMap(\.itemId))
        var unlockedNames = Set(appState.unlockedTitles.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        if let equipped = appState.challengeSummary?.title {
            if let eid = equipped.itemId, eid > 0 { unlockedItemIds.insert(eid) }
            if !equipped.name.isEmpty { unlockedNames.insert(equipped.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) }
        }
        for t in appState.allClientTitles where t.isUnlocked == true {
            if let id = t.itemId, id > 0 { unlockedItemIds.insert(id) }
            unlockedNames.insert(t.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
        }

        // Lookup from LCU challenges' threshold rewards (titleId -> (challengeId, level, threshold))
        var lcuRewardMap: [Int64: (challengeId: Int64, level: String, threshold: Double?)] = [:]
        for ch in appState.challenges {
            guard let thresholds = ch.thresholds else { continue }
            for (level, thresh) in thresholds {
                for reward in (thresh.rewards ?? []) where (reward.category ?? "").uppercased() == "TITLE" {
                    if let ridStr = reward.id, let rid = Int64(ridStr) {
                        lcuRewardMap[rid] = (ch.id, level.uppercased(), thresh.value)
                    }
                }
            }
        }

        let cdragonById = Dictionary(
            appState.staticData.titleCatalog.map { ($0.itemId, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let cdragonByName = Dictionary(
            appState.staticData.titleCatalog.map { ($0.name.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        // Merge sources: LCU allClientTitles + unlockedTitles + CommunityDragon titleCatalog
        var mergedById: [Int64: (name: String, cid: Int64?, level: String?, threshold: Double?, explicitUnlocked: Bool)] = [:]

        for entry in appState.staticData.titleCatalog {
            mergedById[entry.itemId] = (entry.name, entry.challengeId, entry.requiredLevel, entry.requiredThreshold, false)
        }

        for clientTitle in (appState.allClientTitles + appState.unlockedTitles) {
            let itemId = clientTitle.itemId ?? cdragonByName[clientTitle.name.lowercased()]?.itemId ?? Int64(abs(clientTitle.name.hashValue))
            let existing = mergedById[itemId]
            let cid = clientTitle.challengeTitleData?.challengeId
                ?? existing?.cid
                ?? lcuRewardMap[itemId]?.challengeId
                ?? cdragonById[itemId]?.challengeId
            let level = clientTitle.challengeTitleData?.level?.uppercased()
                ?? existing?.level
                ?? lcuRewardMap[itemId]?.level
                ?? cdragonById[itemId]?.requiredLevel
            let threshold = existing?.threshold
                ?? lcuRewardMap[itemId]?.threshold
                ?? cdragonById[itemId]?.requiredThreshold
            let isExplicit = (clientTitle.isUnlocked == true) || (existing?.explicitUnlocked == true)
            mergedById[itemId] = (clientTitle.name, cid, level, threshold, isExplicit)
        }

        var results: [ResolvedTitle] = []
        for (itemId, info) in mergedById {
            let normName = info.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let rewardFallback = lcuRewardMap[itemId]
            let cid = info.cid ?? rewardFallback?.challengeId
            let reqLevel = info.level ?? rewardFallback?.level
            let challenge = cid.flatMap { challengeById[$0] }

            let unlocked = info.explicitUnlocked
                || unlockedItemIds.contains(itemId)
                || unlockedNames.contains(normName)
                || (challenge?.meetsTier(reqLevel) == true)

            let currentVal = challenge?.currentValue ?? 0
            let targetVal = challenge?.thresholdValue(for: reqLevel)
                ?? info.threshold
                ?? rewardFallback?.threshold
                ?? challenge?.nextThreshold
                ?? challenge?.currentThreshold
                ?? 0

            let progress: Double
            if unlocked {
                progress = 1.0
            } else if targetVal > 0 {
                progress = min(max(currentVal / targetVal, 0.0), 1.0)
            } else {
                progress = 0.0
            }

            results.append(ResolvedTitle(
                itemId: itemId,
                name: info.name,
                challengeId: cid,
                requiredLevel: reqLevel,
                requiredThreshold: info.threshold,
                isUnlocked: unlocked,
                progress: progress,
                currentValue: currentVal,
                targetValue: targetVal
            ))
        }

        return results.sorted { lhs, rhs in
            if lhs.isUnlocked != rhs.isUnlocked { return lhs.isUnlocked }
            if abs(lhs.progress - rhs.progress) > 0.001 { return lhs.progress > rhs.progress }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func collectChildChallenges(for root: LCUChallenge, from map: [Int64: LCUChallenge]) -> [LCUChallenge] {
        var result: [LCUChallenge] = []
        var visited: Set<Int64> = [root.id]

        func visit(_ parent: LCUChallenge) {
            let directChildren: [LCUChallenge]
            if let ids = parent.childrenIds, !ids.isEmpty {
                directChildren = ids.compactMap { map[$0] }
            } else {
                directChildren = map.values.filter { $0.parentId == parent.id }
            }
            for child in directChildren where visited.insert(child.id).inserted {
                result.append(child)
                if child.isCapstone == true || !(child.childrenIds ?? []).isEmpty {
                    visit(child)
                }
            }
        }

        visit(root)
        return result.sorted { lhs, rhs in
            if lhs.isChampionTracked != rhs.isChampionTracked { return lhs.isChampionTracked }
            return lhs.progressFraction > rhs.progressFraction
        }
    }
}

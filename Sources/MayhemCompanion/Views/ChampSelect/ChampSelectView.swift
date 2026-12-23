import SwiftUI

/// The bridge: the hub between games, the bench in champ select, the two teams during a game.
public struct ChampSelectView: View {
    public enum BenchSortMode: String, CaseIterable, Identifiable {
        case best = "BEST"
        case benchOrder = "BENCH"
        case priority = "PRIORITY"
        case compFix = "FIX COMP"
        case myWinRate = "MY WR"
        case challenges = "CHALLENGES"
        case lobbyMeta = "META WR"
        public var id: String { rawValue }
        static let storageKey = "prismatic.benchOrder.v1"

        var title: String {
            switch self {
            case .best: "Best pick"
            case .benchOrder: "As they came"
            case .priority: "Your swap order"
            case .compFix: "What the team lacks"
            case .myWinRate: "Your win rate"
            case .challenges: "Open challenges"
            case .lobbyMeta: "Win rate on this patch"
            }
        }
    }

    private enum PickOrder: String, CaseIterable { case swap = "Swap order", winRate = "Best win rate", recent = "Played last" }
    private enum AugmentSource: String, CaseIterable { case own = "Your games", patch = "This patch" }

    private struct Snapshot {
        var matches: [ArchivedMatch] = []
        var overview = MatchArchiveService.computeOverviewMetrics([])
        var champions: [Int: ChampionArchiveStat] = [:]
        var augments: [Int: AugmentArchiveStat] = [:]
    }

    @Environment(AppState.self) private var appState
    @Environment(\.pageWidth) private var pageWidth
    @AppStorage(BenchSortMode.storageKey) private var benchOrder: BenchSortMode = .best
    @State private var pickOrder: PickOrder = .swap
    /// Nil until you choose: your own games in the hub, the patch while you hold a champion.
    @State private var augmentSource: AugmentSource?
    @State private var challengeId: Int64?
    @State private var showsTitleChampions = false
    @State private var detail: OPGGAramMayhemDetail?
    @State private var snapshot = Snapshot()
    @State private var challengeById: [Int64: LCUChallenge] = [:]

    public init() {}

    private var archiveKey: String {
        let matches = appState.archiveStore.matches
        return "\(appState.archiveStore.revision):\(matches.count):\(matches.first?.gameId ?? 0):\(appState.staticData.championsById.count)"
    }

    private var challengeKey: String { "\(appState.challenges.count):\(appState.targetTitleId):\(appState.lastMatchChallengeUpdatedAt?.timeIntervalSince1970 ?? 0)" }

    /// The champion the augments are for: the one in hand, else the one you played last.
    private var featuredId: Int {
        if let id = appState.champSelectSession?.localPlayer?.championId, id > 0 { return id }
        if let id = appState.liveGameSession?.localChampionId, id > 0 { return id }
        return snapshot.matches.first?.championId ?? appState.championMasteryById.values.max { $0.points < $1.points }?.championId ?? 0
    }

    public var body: some View {
        GeometryReader { geo in
            Group {
                if let session = appState.champSelectSession {
                    SelectPage(session: session, order: benchOrder) { selectNotes(session) }
                } else if let game = appState.liveGameSession {
                    LivePage(game: game) { gameNotes(game) }
                } else {
                    HubPage { hubNotes }
                }
            }
            .environment(\.pageWidth, geo.size.width - 48)
        }
        .skinGround()
        .task(id: featuredId) { detail = featuredId > 0 ? await appState.loadOPGGAramMayhemDetail(championId: featuredId) : nil }
        .task(id: archiveKey) { readArchive() }
        .task(id: challengeKey) { challengeById = Dictionary(appState.challenges.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }) }
        .onChange(of: appState.targetTitleId) { challengeId = nil }
    }

    private func readArchive() {
        let all = appState.archiveStore.matches, mayhem = all.filter(\.isMayhem), used = mayhem.isEmpty ? all : mayhem
        snapshot = Snapshot(
            matches: used,
            overview: appState.analyticsSnapshot(for: used, filterKey: mayhem.isEmpty ? "hub_all" : "hub_working").overview,
            champions: appState.analyticsSnapshot(for: all, filterKey: "hub_all").championStatsById,
            augments: Dictionary(MatchArchiveService.aggregateByAugment(used).map { ($0.augmentId, $0) }, uniquingKeysWith: { first, _ in first })
        )
    }

    // MARK: - Between games

    @ViewBuilder private var hubNotes: some View {
        titleWork
        picks
        sideBySide { augmentSheet(isForHeld: false) } and: { damageSheet }
    }

    /// Two sheets next to each other, or one above the other where the window is narrow.
    private func sideBySide<A: View, B: View>(@ViewBuilder _ a: () -> A, @ViewBuilder and b: () -> B) -> some View {
        let layout = pageWidth > 880 ? AnyLayout(HStackLayout(alignment: .top, spacing: 18)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 22))
        return layout { a().frame(maxWidth: .infinity); b().frame(maxWidth: .infinity) }.fixedSize(horizontal: false, vertical: true)
    }

    private var picks: some View {
        let ids = pickIds
        return VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    SkinHeading("Your picks", size: 20)
                    Spacer(minLength: 8)
                    SkinTabs(PickOrder.allCases, selection: $pickOrder, padding: 10) { $0.rawValue }
                }
                VStack(alignment: .leading, spacing: 9) {
                    SkinHeading("Your picks", size: 20)
                    SkinTabs(PickOrder.allCases, selection: $pickOrder, padding: 10, folds: true) { $0.rawValue }
                }
            }
            if ids.isEmpty {
                NothingFound(title: "Nobody here yet", hint: "Put champions into your swap order in Settings, or fetch your matches.", action: ("Open Settings", { appState.open(.settings) }))
            } else {
                ChampWall(width: 156) {
                    ForEach(Array(ids.enumerated()), id: \.element) { i, id in
                        let stat = snapshot.champions[id], tier = appState.opggMayhemById[id]
                        ChampCard(
                            champion: appState.staticData.championsById[id],
                            top: stat.map { String(format: "%.0f%% won", $0.winRate) } ?? (tier.map { "Tier \($0.tierLabel)" } ?? "New"),
                            name: appState.championName(id),
                            note: [appState.favoriteRank(for: id).map { "No. \($0)" } ?? "", stat.map { $0.games == 1 ? "1 game" : "\($0.games) games" } ?? "never played"].filter { !$0.isEmpty }.joined(separator: ", "),
                            color: stat.map { $0.winRate >= 50 ? AppTheme.win : AppTheme.loss } ?? AppTheme.inkPrimary,
                            isLit: i == 0, seed: id
                        ) { appState.openMetaChampionDetail(id) }
                    }
                }
                .animation(AppTheme.skin.arrive, value: ids)
                Text(appState.autoSwapFavoritesEnabled ? "Prismatic takes these from the bench for you, the first one first." : "Prismatic can take them from the bench for you. Switch that on in Settings.").font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkSecondary)
            }
        }
    }

    /// Six champions. Where one list runs out, the ones you play most fill it up.
    private var pickIds: [Int] {
        let stats = Array(snapshot.champions.values)
        var ids: [Int] = []
        func add(_ more: [Int]) { for id in more where id > 0 && ids.count < 6 && !ids.contains(id) { ids.append(id) } }
        switch pickOrder {
        case .swap: add(appState.favoriteChampionOrder)
        case .winRate:
            func worth(_ s: ChampionArchiveStat) -> Double { (Double(s.wins) + 2.5) / Double(s.games + 5) }
            add(stats.filter { $0.games >= 3 }.sorted { worth($0) != worth($1) ? worth($0) > worth($1) : $0.games > $1.games }.map(\.championId))
        case .recent: add(snapshot.matches.prefix(60).map(\.championId))
        }
        add(stats.sorted { $0.games != $1.games ? $0.games > $1.games : $0.championId < $1.championId }.map(\.championId))
        add(appState.opggMayhemChampions.map(\.championId))
        return ids
    }

    private var damageSheet: some View {
        let recent = snapshot.matches.prefix(20).reversed()
        let points = recent.map { match in
            TrendChart.Point(id: "\(match.gameId)", value: Double(match.damageToChampions) / max(Double(match.durationSeconds) / 60, 1), isWin: match.win, name: appState.championName(match.championId), note: "\(match.damageToChampions.formatted()) in all, \(match.ago)")
        }
        return VStack(alignment: .leading, spacing: 12) {
            if points.count > 1 {
                TrendChart(title: "Damage a minute", unit: "a minute", points: points, height: 168)
                FigureStrip(minimum: 118) {
                    FigureCell(label: "KDA", value: String(format: "%.2f", snapshot.overview.avgKDA), note: "over \(snapshot.overview.totalGames.formatted()) games")
                    FigureCell(label: "Win rate", value: String(format: "%.1f%%", snapshot.overview.winRate), note: "\(snapshot.overview.wins.formatted()) won", color: snapshot.overview.winRate >= 50 ? AppTheme.win : AppTheme.loss)
                    FigureCell(label: "Pentakills", value: snapshot.overview.totalPentas.formatted(), note: "\(snapshot.overview.totalQuadras) quadrakills", color: AppTheme.gold)
                }
            } else {
                NothingFound(title: "No games yet", hint: "Fetch your matches and your damage over the last twenty games is drawn here.", action: ("Fetch matches", { Task { await appState.syncHistoryFromClient() } }))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel, clips: false)
    }

    // MARK: - Augments

    private struct Suggestion: Identifiable {
        let id: Int
        let name: String
        let icon: URL?
        let rarity: AugmentRarity?
        let value: String
        let note: String
        let color: Color
    }

    private func suggestions(_ source: AugmentSource) -> [Suggestion] {
        var out: [Suggestion] = []
        func isNew(_ id: Int) -> Bool { out.count < 6 && !out.contains { $0.id == id } }
        if source == .patch {
            let order = ["OP", "S", "A", "B"]
            let picks = (detail?.augments ?? []).enumerated().sorted { a, b in
                let x = order.firstIndex(of: a.element.tierBadge.uppercased()) ?? 9, y = order.firstIndex(of: b.element.tierBadge.uppercased()) ?? 9
                return x != y ? x < y : a.offset < b.offset
            }
            for (_, pick) in picks where isNew(pick.augmentId) {
                let known = appState.staticData.augmentsById[pick.augmentId], own = snapshot.augments[pick.augmentId]
                out.append(Suggestion(id: pick.augmentId, name: known?.title ?? pick.name, icon: pick.iconURL ?? known?.iconURL, rarity: known?.rarity, value: "Tier \(pick.tierBadge)", note: own.map { String(format: "%.0f%% in yours", $0.winRate) } ?? "new to you", color: AppTheme.accent))
            }
        }
        func worth(_ s: AugmentArchiveStat) -> Double { (Double(s.wins) + 2.5) / Double(s.games + 5) }
        for stat in snapshot.augments.values.filter({ $0.games >= 3 }).sorted(by: { worth($0) != worth($1) ? worth($0) > worth($1) : $0.games > $1.games }) where isNew(stat.augmentId) {
            guard let known = appState.staticData.augmentsById[stat.augmentId], !known.title.contains("???") else { continue }
            out.append(Suggestion(id: known.id, name: known.title, icon: known.iconURL, rarity: known.rarity, value: String(format: "%.0f%% won", stat.winRate), note: stat.games == 1 ? "1 game" : "\(stat.games) games", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss))
        }
        return out
    }

    private func augmentSheet(isForHeld: Bool) -> some View {
        let source = augmentSource ?? (isForHeld ? .patch : .own), list = suggestions(source), name = appState.staticData.championsById[featuredId]?.name
        let title = source == .patch ? (name.map { "Augments for \($0)" } ?? "Augments of this patch") : "Your best augments"
        let choice = Binding(get: { source }, set: { augmentSource = $0 })
        return VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    SkinHeading(title, size: 18)
                    Spacer(minLength: 6)
                    SkinTabs(AugmentSource.allCases, selection: choice, padding: 9) { $0.rawValue }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SkinHeading(title, size: 18)
                    SkinTabs(AugmentSource.allCases, selection: choice, padding: 9) { $0.rawValue }
                }
            }
            if list.isEmpty {
                NothingFound(title: "No augments yet", hint: "After a few games of Mayhem you see here which ones win for you.", action: nil)
            } else {
                VStack(spacing: 0) {
                    ForEach(list) { one in
                        ListRow(
                            face: .badge(one.icon, SkinBadgeColor.fill(one.rarity)), title: one.name, note: one.rarity.map { AppTheme.sentenceCase($0.rawValue) } ?? "",
                            cells: [RowCell(one.value, one.note, one.color, width: 104)], inset: pageWidth > 880 ? pageWidth / 2 : 0
                        ) {
                            appState.requestedMetaSubTab = "AUGMENTS"
                            appState.open(.meta)
                        }
                        .help(appState.staticData.augmentsById[one.id]?.description ?? "")
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel, clips: false)
    }

    // MARK: - Champ select

    @ViewBuilder private func selectNotes(_ session: ChampSelectSession) -> some View {
        HStack(spacing: 12) {
            Text("The bench is in this order:").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary).fixedSize()
            SkinTabs(BenchSortMode.allCases, selection: $benchOrder, padding: 9, folds: true) { $0.title }
            Spacer(minLength: 0)
        }
        if let coverage = appState.champSelectCompCoverage {
            sideBySide { TeamBalance(coverage: coverage).padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).skinPlate(AppTheme.panel) } and: { augmentSheet(isForHeld: true) }
        } else {
            augmentSheet(isForHeld: true)
        }
        titleWork
    }

    // MARK: - During a game

    @ViewBuilder private func gameNotes(_ game: LiveGameSession) -> some View {
        let advice = appState.liveEnemyCounterAdvice
        if !advice.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Items against this team", size: 20)
                ListSheet {
                    ForEach(advice) { one in
                        ListRow(face: .glyph(one.kind.glyph), title: one.kind.title, note: one.items, faces: Array(one.triggerChampionIds.prefix(5)), mark: one.priority == 1 ? AppTheme.accent : AppTheme.hairlineStrong)
                    }
                }
            }
        }
        LiveMatchOpggCard(liveGame: game)
        if game.localChampionId > 0 {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("How the best play \(appState.championName(game.localChampionId))", size: 20)
                OPGGAramChampionDetailView(championId: game.localChampionId, isMayhemMode: game.queueId != 450, onBack: nil, embedded: true)
            }
        } else {
            NothingFound(title: "Which champion is yours?", hint: "The client has not said it yet.", action: ("Ask again", {
                Task {
                    await appState.refreshLiveGameSession()
                    await appState.refreshOPGGMeta(force: false)
                }
            }))
        }
        damageSheet
    }

    // MARK: - The title you are working on

    private var parts: [LCUChallenge] { appState.targetTitleChallengeIds.compactMap { challengeById[$0] } }

    /// The part of the title that is won champion by champion.
    private var tracked: [LCUChallenge] {
        let main = appState.staticData.titleCatalog.first { $0.itemId == appState.targetTitleId }?.challengeId.flatMap { challengeById[$0] }
        return ((main.map { [$0] } ?? []) + parts).filter(\.isChampionTracked).reduce(into: []) { out, one in if !out.contains(where: { $0.id == one.id }) { out.append(one) } }
    }

    @ViewBuilder private var titleWork: some View {
        if appState.targetTitleId > 0, !appState.targetTitleName.isEmpty {
            let entry = appState.staticData.titleCatalog.first { $0.itemId == appState.targetTitleId }
            let main = entry?.challengeId.flatMap { challengeById[$0] } ?? parts.first
            let goal = entry?.requiredThreshold ?? main.flatMap { $0.thresholdValue(for: entry?.requiredLevel ?? $0.nextLevel ?? "MASTER") ?? $0.nextTierThreshold } ?? 0
            let current = main?.currentValue ?? 0
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("The title you are working on").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                        TitlePlate(title: appState.targetTitleName, size: 32)
                    }
                    .fixedSize()
                    if goal > 0 {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(ChallengeRank.number(current)) of \(ChallengeRank.number(goal))\(main.map { " in \($0.name)" } ?? "")").font(AppTheme.font(15, .semibold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
                            SkinMeter(min(max(current / goal, 0), 1), color: AppTheme.accent).frame(height: 14)
                        }
                        .frame(minWidth: 140)
                    } else {
                        Spacer(minLength: 0)
                    }
                    Button(showsTitleChampions ? "Hide" : (tracked.isEmpty ? "What it takes" : "Who is missing")) { withAnimation(AppTheme.skin.arrive) { showsTitleChampions.toggle() } }.buttonStyle(EditorialOutlineButtonStyle()).fixedSize()
                }
                if showsTitleChampions { titleParts.transition(AppTheme.skin.reveal) }
            }
            .padding(20)
            .skinPlate(AppTheme.panel, clips: false)
        }
    }

    @ViewBuilder private var titleParts: some View {
        if let shown = tracked.first(where: { $0.id == challengeId }) ?? tracked.first {
            VStack(alignment: .leading, spacing: 12) {
                if tracked.count > 1 {
                    SkinTabs(tracked.map(\.id), selection: Binding(get: { shown.id }, set: { challengeId = $0 }), padding: 10, folds: true) { id in tracked.first { $0.id == id }?.name ?? "" }
                }
                DoneWall(champions: shown.eligibleChampions(from: appState.staticData.allChampionsSorted), done: shown.completedChampionSet) { appState.openMetaChampionDetail($0) }.id(shown.id)
            }
        } else if parts.isEmpty {
            Text("The client has not said yet what this title takes. You find it in Challenges.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary)
        } else {
            VStack(spacing: 0) {
                ForEach(parts.prefix(6)) { one in
                    ListRow(face: .rank(one.currentLevel), title: one.name, note: ChallengeRank.goal(one), cells: [RowCell(ChallengeRank.number(one.currentValue), "so far", width: 90)]) { appState.open(.challenges) }
                }
            }
        }
    }
}

// MARK: - What a team can and cannot do

extension CompHoleTag {
    var title: String {
        switch self {
        case .needsFrontline: "Nobody stands in front"
        case .allAP: "Nearly all magic damage"
        case .allAD: "Nearly all physical damage"
        case .lowCC: "Little that holds the enemy"
        case .lowEngage: "Nobody starts the fight"
        case .lowWaveclear: "Slow against the wave"
        }
    }
}

extension CounterAdviceKind {
    var title: String {
        switch self {
        case .grievousWounds: "Cut their healing"
        case .magicResist: "Magic resistance"
        case .armorPen: "Armour penetration"
        case .tenacityOrQSS: "Get out of their holds"
        case .hpShred: "Damage by maximum health"
        }
    }

    var glyph: SkinGlyph.Kind {
        switch self {
        case .grievousWounds: .heart
        case .magicResist: .moon
        case .armorPen: .sword
        case .tenacityOrQSS: .lock
        case .hpShred: .flame
        }
    }
}

extension LiveCounterAdvice {
    var items: String { itemExamples.replacingOccurrences(of: " · ", with: ", ") }
}

/// Where the team's damage comes from, and what it lacks.
struct TeamBalance: View {
    let coverage: DraftCompCoverage
    var isSmall = false

    var body: some View {
        let sum = max(coverage.adSharePct + coverage.apSharePct, 1), physical = min(max(coverage.adSharePct / sum, 0), 1)
        VStack(alignment: .leading, spacing: isSmall ? 6 : 12) {
            if !isSmall { SkinHeading("Your team", size: 18) }
            HStack {
                Text("\(Int((physical * 100).rounded()))% physical").foregroundStyle(AppTheme.physicalDamage)
                Spacer(minLength: 6)
                Text("\(100 - Int((physical * 100).rounded()))% magic").foregroundStyle(AppTheme.magicDamage)
            }
            .font(AppTheme.font(isSmall ? 13.5 : 16, .semibold))
            .lineLimit(1)
            SkinMeter(parts: [(physical, AppTheme.physicalDamage), (1 - physical, AppTheme.magicDamage)]).frame(height: isSmall ? 9 : 15)
            if coverage.holes.isEmpty {
                line(.check, "A bit of everything. Take what you play best.", AppTheme.win)
            } else if isSmall {
                line(.warning, coverage.holes.prefix(2).map(\.title).joined(separator: ", ").lowercasedAfterFirst, AppTheme.loss)
            } else {
                VStack(alignment: .leading, spacing: 9) { ForEach(coverage.holes) { line(.warning, $0.title, AppTheme.loss) } }.padding(.top, 4)
            }
        }
    }

    private func line(_ glyph: SkinGlyph.Kind, _ text: String, _ color: Color) -> some View {
        HStack(spacing: isSmall ? 6 : 10) {
            SkinGlyph(glyph, size: isSmall ? 12 : 17).foregroundStyle(color)
            Text(text).font(AppTheme.font(isSmall ? 13.5 : 16)).foregroundStyle(AppTheme.inkPrimary).lineLimit(isSmall ? 1 : 2).minimumScaleFactor(0.8)
        }
    }
}

private extension String {
    /// "Nobody starts the fight, slow against the wave"
    var lowercasedAfterFirst: String {
        components(separatedBy: ", ").enumerated().map { $0.offset == 0 ? $0.element : $0.element.prefix(1).lowercased() + $0.element.dropFirst() }.joined(separator: ", ")
    }
}

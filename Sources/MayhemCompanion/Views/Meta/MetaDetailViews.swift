import SwiftUI

// MARK: - 1. OP.GG ARAM & ARAM: Mayhem Champion Detail View

public struct OPGGAramChampionDetailView: View {
    @Environment(AppState.self) private var appState

    let championId: Int
    let isMayhemMode: Bool
    let onBack: (() -> Void)?
    let embedded: Bool

    @State private var aramDetail: OPGGAramChampionDetail? = nil
    @State private var mayhemDetail: OPGGAramMayhemDetail? = nil
    @State private var isLoading: Bool = true

    public init(
        championId: Int,
        isMayhemMode: Bool = true,
        onBack: (() -> Void)? = nil,
        embedded: Bool = false
    ) {
        self.championId = championId
        self.isMayhemMode = isMayhemMode
        self.onBack = onBack
        self.embedded = embedded
    }

    public var body: some View {
        Group {
            if embedded {
                VStack(alignment: .leading, spacing: 18) { content }
            } else {
                ArchivePage(spacing: 20) {
                    banner
                    content
                }
            }
        }
        .task(id: "\(championId)-\(isMayhemMode)") { await load() }
    }

    private var name: String { appState.staticData.championsById[championId]?.name ?? appState.opggMayhemById[championId]?.name ?? "Unknown champion" }

    private func load() async {
        isLoading = true
        async let aramTask = appState.loadOPGGAramDetail(championId: championId)
        async let mayhemTask = appState.loadOPGGAramMayhemDetail(championId: championId)
        let (a, m) = await (aramTask, mayhemTask)
        guard !Task.isCancelled else { return }
        withAnimation(AppTheme.skin.arrive) {
            aramDetail = a
            mayhemDetail = m
            isLoading = false
        }
    }

    private var banner: some View {
        let champion = appState.staticData.championsById[championId], classic = appState.opggAramById[championId], mayhem = appState.opggMayhemById[championId]
        let tier = (isMayhemMode ? mayhem?.tier : nil) ?? classic?.tier, rank = (isMayhemMode ? mayhem?.rank : nil) ?? classic?.rank ?? 0
        let mine = appState.cachedChampionStatsById[championId]
        return HeroBanner(champion: champion, title: name, height: 250) {
            let place = [(champion?.roles ?? []).map { $0.lowercased() }.joined(separator: ", "), rank > 0 ? "number \(rank) on the \(isMayhemMode ? "Mayhem" : "ARAM") tier list" : ""].filter { !$0.isEmpty }.joined(separator: ", ")
            Text(place.prefix(1).uppercased() + place.dropFirst())
                .font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
            BannerFigures {
                if let tier { BannerFigure(MetaPick.title(tier: tier), "on this patch", AppTheme.color(forOPGGTier: tier)) }
                if let classic { BannerFigure(String(format: "%.1f%%", classic.winRate * 100), "won in \(classic.play.formatted()) games", classic.winRate >= 0.5 ? AppTheme.win : AppTheme.loss) }
                if let mine, mine.games > 0 { BannerFigure(String(format: "%.0f%%", mine.winRate), "won by you in \(mine.games) \(mine.games == 1 ? "game" : "games")", mine.winRate >= 50 ? AppTheme.win : AppTheme.loss) }
            }
            if let onBack { Button("Every champion", action: onBack).buttonStyle(EditorialOutlineButtonStyle()).padding(.top, 2) }
        }
    }

    @ViewBuilder private var content: some View {
        if isLoading || (aramDetail == nil && mayhemDetail == nil) {
            MetaWaiting(name: name, isLoading: isLoading) { Task { await load() } }
        }
        if let picks = mayhemDetail?.augments, !picks.isEmpty {
            // A full row of cards: the best tier, made up to three with the next ones.
            let top = Array(picks.filter { $0.tierBadge == "S" }.prefix(4)), first = top.count < 3 ? top + picks.filter { $0.tierBadge != "S" }.prefix(3 - top.count) : top, rest = picks.filter { pick in !first.contains { $0.id == pick.id } }
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Augments worth taking", size: 20)
                EvenGrid(minimum: 220, spacing: 16) {
                    ForEach(Array(first.enumerated()), id: \.element.id) { i, pick in
                        AugmentCard(augment: appState.staticData.augmentsById[pick.augmentId], name: pick.name, iconURL: pick.iconURL, badge: "\(pick.tierBadge) tier", isLit: i == 0)
                    }
                }
                if !rest.isEmpty {
                    ListSheet {
                        ForEach(rest) { pick in
                            let known = appState.staticData.augmentsById[pick.augmentId]
                            ListRow(
                                face: .badge(pick.iconURL ?? known?.iconURL, SkinBadgeColor.fill(known?.rarity)), title: known?.title ?? pick.name, tags: known.map { [($0.rarity.rawValue, AppTheme.color(for: $0.rarity))] } ?? [], note: known?.description ?? "",
                                cells: [RowCell(pick.tierBadge, "tier", ["S", "A"].contains(pick.tierBadge) ? AppTheme.win : AppTheme.inkPrimary, width: 54)]
                            )
                        }
                    }
                }
            }
        }
        builds
        if let d = aramDetail { WinCharts(trends: d.patchTrends, lengths: d.gameLengthWinRates) }
        if let changes = appState.staticData.balance(for: championId)?.pills, !changes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Changed on the Howling Abyss", size: 17)
                FigureStrip(minimum: 150) {
                    ForEach(changes) { FigureCell(label: $0.label.replacingOccurrences(of: "DMG", with: "Damage"), value: $0.valueText, note: $0.isBuff ? "helps" : "holds back", color: $0.isBuff ? AppTheme.win : AppTheme.loss) }
                }
            }
        }
        if let counters = aramDetail?.counters {
            FaceShelf(title: "Hardest opponents", hint: "How often \(name) wins against them", faces: counters.map { .init(id: $0.championId, value: String(format: "%.1f%%", $0.winRate * 100), note: "\($0.play.formatted()) games", color: $0.winRate >= 0.5 ? AppTheme.win : AppTheme.loss) })
        }
    }

    @ViewBuilder private var builds: some View {
        let mayhem = isMayhemMode ? (mayhemDetail?.coreItemBuilds ?? []) : [], classic = aramDetail?.coreItemBuilds ?? []
        let lines = mayhem.isEmpty
            ? classic.prefix(3).enumerated().map { BuildLine(id: $0.offset, items: $0.element.itemIds, value: String(format: "%.1f%%", $0.element.winRate * 100), note: "\($0.element.play.formatted()) games", color: $0.element.winRate >= 0.5 ? AppTheme.win : AppTheme.loss) }
            : mayhem.prefix(3).enumerated().map { BuildLine(id: $0.offset, items: $0.element) }
        if !lines.isEmpty {
            let pair = aramDetail?.summonerSpells.first, own = mayhemDetail?.summonerSpells ?? []
            BuildSheet(
                title: mayhem.isEmpty ? "What to build" : "What to build in Mayhem", lines: lines,
                boots: boots,
                spells: own.isEmpty ? (pair?.spellIds ?? []) : own,
                spellNote: pair.map { String(format: "%.0f%% take them", $0.pickRate * 100) } ?? "",
                later: (aramDetail?.lastItems ?? []).prefix(8).map { BuildPiece(id: $0.itemId, url: OPGGMetaService.itemIconURL(itemId: $0.itemId), value: String(format: "%.1f%%", $0.winRate * 100), color: $0.winRate >= 0.5 ? AppTheme.win : AppTheme.loss) }
            )
        }
    }

    private var boots: [BuildPiece] {
        let known = aramDetail?.boots ?? []
        if known.isEmpty { return (mayhemDetail?.boots ?? []).prefix(3).map { BuildPiece(id: $0, url: OPGGMetaService.itemIconURL(itemId: $0)) } }
        return known.prefix(3).map { BuildPiece(id: $0.itemId, url: OPGGMetaService.itemIconURL(itemId: $0.itemId), value: String(format: "%.1f%%", $0.winRate * 100), color: $0.winRate >= 0.5 ? AppTheme.win : AppTheme.loss) }
    }
}

// MARK: - 2. Live 5v5 OP.GG Matchup Card (Zero arammeta.com Dependency)

public struct LiveMatchOpggCard: View {
    @Environment(AppState.self) private var appState

    let liveGame: LiveGameSession
    @State private var activeMayhemDetail: OPGGAramMayhemDetail? = nil
    @State private var activeAramDetail: OPGGAramChampionDetail? = nil

    public init(liveGame: LiveGameSession) {
        self.liveGame = liveGame
    }

    public var body: some View {
        let wrMap = appState.opggAramById.mapValues(\.winRate)
        let myEval = OPGGMetaService.evaluateTeamComp(
            championIds: liveGame.myTeamChampionIds,
            championsById: appState.staticData.championsById,
            opggWinRateById: wrMap
        )
        let enemyEval = OPGGMetaService.evaluateTeamComp(
            championIds: liveGame.enemyTeamChampionIds,
            championsById: appState.staticData.championsById,
            opggWinRateById: wrMap
        )

        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    leftMatchupPanel(myEval: myEval, enemyEval: enemyEval).frame(minWidth: 360)
                    rightLiveShowcasePanel.frame(minWidth: 360)
                }
                .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 16) {
                    leftMatchupPanel(myEval: myEval, enemyEval: enemyEval)
                    rightLiveShowcasePanel
                }
            }
        }
        .task(id: liveGame.localChampionId) {
            guard liveGame.localChampionId > 0 else { return }
            async let mTask = appState.loadOPGGAramMayhemDetail(championId: liveGame.localChampionId)
            async let aTask = appState.loadOPGGAramDetail(championId: liveGame.localChampionId)
            let (m, a) = await (mTask, aTask)
            self.activeMayhemDetail = m
            self.activeAramDetail = a
        }
    }

    private func leftMatchupPanel(myEval: TeamCompEvaluation, enemyEval: TeamCompEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            SkinHeading("Damage of both teams", size: 16)
            damageBar("Yours", myEval)
            if !liveGame.enemyTeamChampionIds.isEmpty { damageBar("Theirs", enemyEval) }
            FlowRow(spacing: 7, lineSpacing: 7) {
                if myEval.lacks.isEmpty {
                    EditorialTag("Your team lacks nothing", color: AppTheme.win)
                } else {
                    ForEach(myEval.lacks, id: \.self) { EditorialTag("Low on \($0.lowercased())", color: AppTheme.loss) }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private func damageBar(_ title: String, _ eval: TeamCompEvaluation) -> some View {
        let sum = max(1, eval.adSharePct + eval.apSharePct), magic = eval.apSharePct / sum
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(AppTheme.font(14, .semibold))
                Spacer()
                Text("\(Int((magic * 100).rounded()))% magic, \(100 - Int((magic * 100).rounded()))% physical").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
            }
            .foregroundStyle(AppTheme.inkPrimary)
            SkinMeter(parts: [(magic, AppTheme.magicDamage), (1 - magic, AppTheme.physicalDamage)]).frame(height: 13)
        }
    }

    private var rightLiveShowcasePanel: some View {
        let augs = Array((activeMayhemDetail?.augments ?? []).prefix(3))
        let coreItems: [Int] = activeMayhemDetail?.coreItemBuilds.first ?? activeAramDetail?.coreItemBuilds.first?.itemIds ?? []
        return VStack(alignment: .leading, spacing: 14) {
            SkinHeading("Best augments and items", size: 16)
            if augs.isEmpty && coreItems.isEmpty {
                HStack(spacing: 9) {
                    SkinSpinner(size: 18)
                    Text("Asking OP.GG").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                }
                .padding(.vertical, 20)
            } else {
                if !augs.isEmpty {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(augs) { a in
                            let local = appState.staticData.augmentsById[a.augmentId]
                            VStack(spacing: 6) {
                                SkinBadge(url: a.iconURL ?? local?.iconURL, size: 52, color: SkinBadgeColor.fill(local?.rarity))
                                Text(a.name).font(AppTheme.font(13.5, .semibold)).foregroundStyle(AppTheme.inkPrimary).multilineTextAlignment(.center).lineLimit(2)
                                EditorialTag("Tier \(a.tierBadge)", color: a.tierBadge == "S" ? AppTheme.accent : AppTheme.gold)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                if !coreItems.isEmpty {
                    SkinRule()
                    HStack(spacing: 10) {
                        ForEach(coreItems.prefix(5), id: \.self) { SkinBadge(url: OPGGMetaService.itemIconURL(itemId: $0), size: 44, isLineArt: false) }
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }
}

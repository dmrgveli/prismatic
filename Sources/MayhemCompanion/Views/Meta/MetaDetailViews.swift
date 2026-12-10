import SwiftUI

// MARK: - 1. OP.GG ARAM & ARAM: Mayhem Champion Detail View

public struct OPGGAramChampionDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent

    let championId: Int
    let isMayhemMode: Bool
    let onBack: (() -> Void)?
    let embedded: Bool

    @State private var aramDetail: OPGGAramChampionDetail? = nil
    @State private var mayhemDetail: OPGGAramMayhemDetail? = nil
    @State private var isLoading: Bool = true
    @State private var inspectedAugmentId: Int? = nil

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
        let localSummary = appState.staticData.championsById[championId]
        let mayhemRow = appState.opggMayhemById[championId]
        let classicRow = appState.opggAramById[championId]
        let champName = localSummary?.name ?? mayhemRow?.name ?? "Champion #\(championId)"
        let tier = isMayhemMode ? (mayhemRow?.tier ?? classicRow?.tier ?? 3) : (classicRow?.tier ?? 3)
        let rank = isMayhemMode ? (mayhemRow?.rank ?? classicRow?.rank ?? 0) : (classicRow?.rank ?? 0)
        let tierColor = AppTheme.color(forOPGGTier: tier, accent: modeAccent)

        let badges: [(String, Color)] = {
            var b: [(String, Color)] = []
            b.append((OPGGMetaService.tierLabel(for: tier), tierColor))
            if rank > 0 { b.append(("Rank #\(rank)", AppTheme.inkPrimary)) }
            if let wr = classicRow?.winRate {
                let pct = wr * 100.0
                b.append((String(format: "%.1f%% ARAM WR", pct), pct >= 50 ? modeAccent : AppTheme.crimson))
            }
            if let bal = appState.staticData.balance(for: championId), let pill = bal.pills.first {
                b.append(("\(pill.valueText) \(pill.label)", pill.isBuff ? AppTheme.cyan : AppTheme.crimson))
            }
            return b
        }()

        let content = VStack(alignment: .leading, spacing: 16) {
            if !embedded {
                HextechSplashHeroBanner(
                    champion: localSummary,
                    title: champName,
                    badges: badges,
                    subtitle: (localSummary?.roles ?? []).joined(separator: " · ") + (classicRow.map { " · \($0.play.formatted()) OP.GG Games" } ?? ""),
                    height: 150
                ) {
                    if let onBack {
                        Button("All Champions") { onBack() }
                            .buttonStyle(EditorialOutlineButtonStyle())
                    }
                }
            }

            if isLoading {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    EditorialLabel("LOADING OP.GG BUILDS & AUGMENTS FOR \(champName.uppercased())...", color: modeAccent)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .editorialPanel()
            }

            // 1) Recommended OP.GG ARAM: Mayhem Augments
            if let mayhemDetail, !mayhemDetail.augments.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        EditorialLabel("OP.GG Recommended ARAM: Mayhem Augments (\(mayhemDetail.augments.count))", color: modeAccent)
                        Spacer()
                        if !mayhemDetail.patch.isEmpty {
                            EditorialTag("PATCH \(mayhemDetail.patch)", color: AppTheme.cyan)
                        }
                    }

                    if let selId = inspectedAugmentId,
                       let selPick = mayhemDetail.augments.first(where: { $0.augmentId == selId }) {
                        let localAug = appState.staticData.augmentsById[selId]
                        let rColor = localAug.map { AppTheme.color(for: $0.rarity) } ?? modeAccent
                        HStack(alignment: .top, spacing: 12) {
                            MetaRemoteIcon(url: selPick.iconURL ?? localAug?.iconURL, size: 42, borderColor: rColor, fallbackText: "AU")
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(selPick.name.uppercased())
                                        .font(.system(size: 13, weight: .black))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    EditorialTag("TIER \(selPick.tierBadge)", color: selPick.tierBadge == "S" ? modeAccent : AppTheme.riftGold, filled: selPick.tierBadge == "S")
                                    if let r = localAug?.rarity {
                                        EditorialTag(r.rawValue, color: rColor)
                                    }
                                }
                                if let desc = localAug?.description, !desc.isEmpty {
                                    Text(desc)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                            }
                            Spacer()
                            Button("×") { inspectedAugmentId = nil }
                                .buttonStyle(EditorialOutlineButtonStyle())
                        }
                        .padding(12)
                        .editorialPanel(background: AppTheme.surface, border: rColor.opacity(0.75))
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 10)], spacing: 10) {
                        ForEach(mayhemDetail.augments) { pick in
                            let localAug = appState.staticData.augmentsById[pick.augmentId]
                            let rColor = localAug.map { AppTheme.color(for: $0.rarity) } ?? (pick.tierBadge == "S" ? modeAccent : AppTheme.riftGold)
                            let isSel = inspectedAugmentId == pick.augmentId
                            Button {
                                inspectedAugmentId = isSel ? nil : pick.augmentId
                            } label: {
                                HStack(spacing: 10) {
                                    MetaRemoteIcon(url: pick.iconURL ?? localAug?.iconURL, size: 36, borderColor: rColor, fallbackText: "AU")
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pick.name)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(AppTheme.inkPrimary)
                                            .lineLimit(1)
                                        if let desc = localAug?.description, !desc.isEmpty {
                                            Text(desc)
                                                .font(.system(size: 10))
                                                .foregroundStyle(AppTheme.inkSecondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer(minLength: 4)
                                    EditorialTag(pick.tierBadge, color: pick.tierBadge == "S" ? modeAccent : AppTheme.riftGold, filled: pick.tierBadge == "S")
                                }
                                .padding(10)
                                .background(isSel ? rColor.opacity(0.14) : AppTheme.surface)
                                .overlay(Rectangle().strokeBorder(isSel ? rColor : AppTheme.hairline, lineWidth: isSel ? 1.5 : 1))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
                .editorialPanel()
            }

            // 2) Core Item Builds + Boots + Summoner Spells
            buildsAndSpellsPanel

            // 2b) Last 5 Patch Trends & Win Rate by Match Duration (OP.GG)
            if let d = aramDetail, (!d.patchTrends.isEmpty || !d.gameLengthWinRates.isEmpty) {
                OPGGTrendsAndDurationPanel(
                    trends: d.patchTrends,
                    gameLengths: d.gameLengthWinRates,
                    accent: modeAccent
                )
            }

            // 3) ARAM Balance Modifiers (Wiki / CommunityDragon)
            if let bal = appState.staticData.balance(for: championId), !bal.pills.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    EditorialLabel("Howling Abyss Balance Modifiers", color: AppTheme.cyan)
                    HStack(spacing: 8) {
                        ForEach(bal.pills) { pill in
                            EditorialMetricPill(
                                label: pill.label,
                                value: pill.valueText,
                                valueColor: pill.isBuff ? modeAccent : AppTheme.crimson
                            )
                        }
                        Spacer()
                    }
                }
                .padding(14)
                .editorialPanel()
            }

            // 4) Toughest ARAM Matchups / Counters (OP.GG Classic ARAM JSON)
            if let counters = aramDetail?.counters, !counters.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    EditorialLabel("Toughest ARAM Opponents (OP.GG)", color: AppTheme.crimson)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 10)], spacing: 10) {
                        ForEach(counters, id: \.championId) { c in
                            let enemy = appState.staticData.championsById[c.championId]
                            let wrPct = c.winRate * 100.0
                            HStack(spacing: 10) {
                                ChampionAvatarView(champion: enemy, size: 34, borderColor: wrPct < 48 ? AppTheme.crimson : AppTheme.hairlineStrong)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(enemy?.name ?? "#\(c.championId)")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .lineLimit(1)
                                    Text("\(c.play.formatted()) games")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkMuted)
                                }
                                Spacer()
                                Text(String(format: "%.1f%%", wrPct))
                                    .font(.system(size: 12.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(wrPct >= 50 ? modeAccent : AppTheme.crimson)
                            }
                            .padding(10)
                            .editorialPanel(background: AppTheme.surface, border: AppTheme.hairline)
                        }
                    }
                }
                .padding(14)
                .editorialPanel()
            }
        }

        return Group {
            if embedded {
                content
            } else {
                ScrollView {
                    content.padding(18)
                }
            }
        }
        .task(id: "\(championId)-\(isMayhemMode)") {
            isLoading = true
            inspectedAugmentId = nil
            async let aramTask = appState.loadOPGGAramDetail(championId: championId)
            async let mayhemTask = appState.loadOPGGAramMayhemDetail(championId: championId)
            let (a, m) = await (aramTask, mayhemTask)
            self.aramDetail = a
            self.mayhemDetail = m
            self.isLoading = false
        }
    }

    @ViewBuilder
    private var buildsAndSpellsPanel: some View {
        let hasMayhemBuilds = isMayhemMode && !(mayhemDetail?.coreItemBuilds.isEmpty ?? true)
        let hasClassicBuilds = !(aramDetail?.coreItemBuilds.isEmpty ?? true)

        if hasMayhemBuilds || hasClassicBuilds {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    coreBuildsColumn(useMayhem: hasMayhemBuilds)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Rectangle().fill(AppTheme.hairline).frame(width: 1)
                    bootsAndSpellsColumn
                        .frame(width: 240, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 14) {
                    coreBuildsColumn(useMayhem: hasMayhemBuilds)
                    Rectangle().fill(AppTheme.hairline).frame(height: 1)
                    bootsAndSpellsColumn
                }
            }
            .padding(16)
            .editorialPanel()
        }
    }

    private func coreBuildsColumn(useMayhem: Bool) -> some View {
        let lateItems = aramDetail?.lastItems ?? []
        return VStack(alignment: .leading, spacing: 10) {
            EditorialLabel(useMayhem ? "OP.GG ARAM: Mayhem Full Builds (Core + Late)" : "OP.GG Classic ARAM Full Builds (Core + Late)", color: modeAccent)
            if useMayhem, let builds = mayhemDetail?.coreItemBuilds {
                ForEach(Array(builds.prefix(3).enumerated()), id: \.offset) { idx, ids in
                    let coreSet = Set(ids)
                    let extras = lateItems.map(\.itemId).filter { !coreSet.contains($0) }.prefix(3)
                    HStack(spacing: 8) {
                        EditorialTag("#\(idx + 1)", color: idx == 0 ? modeAccent : AppTheme.inkSecondary, filled: idx == 0)
                        ForEach(ids, id: \.self) { iid in
                            MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 38, borderColor: modeAccent.opacity(0.75), fallbackText: "IT")
                        }
                        if !extras.isEmpty {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(AppTheme.inkMuted)
                            ForEach(Array(extras), id: \.self) { iid in
                                MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 34, borderColor: AppTheme.hairlineStrong, fallbackText: "IT")
                            }
                        }
                        Spacer()
                    }
                    .padding(10)
                    .editorialPanel(background: AppTheme.surface, border: AppTheme.hairline)
                }
            } else if let builds = aramDetail?.coreItemBuilds {
                ForEach(Array(builds.prefix(3).enumerated()), id: \.offset) { idx, b in
                    let coreSet = Set(b.itemIds)
                    let extras = lateItems.map(\.itemId).filter { !coreSet.contains($0) }.prefix(3)
                    HStack(spacing: 8) {
                        EditorialTag("#\(idx + 1)", color: idx == 0 ? modeAccent : AppTheme.inkSecondary, filled: idx == 0)
                        ForEach(b.itemIds, id: \.self) { iid in
                            MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 38, borderColor: modeAccent.opacity(0.75), fallbackText: "IT")
                        }
                        if !extras.isEmpty {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(AppTheme.inkMuted)
                            ForEach(Array(extras), id: \.self) { iid in
                                MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 34, borderColor: AppTheme.hairlineStrong, fallbackText: "IT")
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(String(format: "%.1f%% WR", b.winRate * 100.0))
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(b.winRate >= 0.5 ? modeAccent : AppTheme.crimson)
                            Text("\(b.play.formatted())G · \(String(format: "%.1f%%", b.pickRate * 100.0))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(AppTheme.inkMuted)
                        }
                    }
                    .padding(10)
                    .editorialPanel(background: AppTheme.surface, border: AppTheme.hairline)
                }
            }

            if !lateItems.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    EditorialLabel("4th / 5th / 6th & Situational Items")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(lateItems.prefix(8).enumerated()), id: \.offset) { _, item in
                                VStack(spacing: 3) {
                                    MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: item.itemId), size: 34, borderColor: AppTheme.hairlineStrong, fallbackText: "IT")
                                    Text(String(format: "%.1f%%", item.winRate * 100.0))
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundStyle(item.winRate >= 0.50 ? modeAccent : AppTheme.crimson)
                                }
                                .padding(5)
                                .background(AppTheme.surface)
                                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private var bootsAndSpellsColumn: some View {
        VStack(alignment: .leading, spacing: 14) {
            let bootIds: [(Int, Double?)] = {
                if let classicBoots = aramDetail?.boots, !classicBoots.isEmpty {
                    return classicBoots.prefix(3).map { ($0.itemId, $0.winRate) }
                }
                return (mayhemDetail?.boots ?? []).prefix(3).map { ($0, nil) }
            }()

            if !bootIds.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    EditorialLabel("BOOTS")
                    HStack(spacing: 10) {
                        ForEach(Array(bootIds.enumerated()), id: \.offset) { _, entry in
                            VStack(spacing: 4) {
                                MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: entry.0), size: 38, borderColor: AppTheme.hairlineStrong, fallbackText: "BT")
                                if let wr = entry.1 {
                                    Text(String(format: "%.1f%%", wr * 100.0))
                                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                                        .foregroundStyle(wr >= 0.5 ? modeAccent : AppTheme.crimson)
                                }
                            }
                        }
                    }
                }
            }

            let spellIds: [Int] = {
                if let ms = mayhemDetail?.summonerSpells, !ms.isEmpty { return ms }
                return aramDetail?.summonerSpells.first?.spellIds ?? [4, 32]
            }()

            if !spellIds.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    EditorialLabel("SUMMONER SPELLS")
                    HStack(spacing: 8) {
                        ForEach(spellIds, id: \.self) { sid in
                            MetaRemoteIcon(url: OPGGMetaService.spellIconURL(spellId: sid), size: 36, borderColor: AppTheme.hairlineStrong, fallbackText: "SP")
                        }
                        if let sp = aramDetail?.summonerSpells.first {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(format: "%.1f%% WR", sp.winRate * 100.0))
                                    .font(.system(size: 11, weight: .black, design: .monospaced))
                                    .foregroundStyle(modeAccent)
                                Text(String(format: "%.0f%% PICK", sp.pickRate * 100.0))
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkMuted)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 2. Live 5v5 OP.GG Matchup Card (Zero arammeta.com Dependency)

public struct LiveMatchOpggCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent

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
                    leftMatchupPanel(myEval: myEval, enemyEval: enemyEval)
                        .frame(maxWidth: .infinity)
                    rightLiveShowcasePanel
                        .frame(maxWidth: .infinity)
                }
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
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                EditorialLabel("Live 5v5 Matchup (OP.GG)", color: modeAccent)
                Spacer()
                Text(String(format: "AD %.0f%% · AP %.0f%%", myEval.adSharePct, myEval.apSharePct))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(liveGame.myTeamChampionIds.prefix(5), id: \.self) { cid in
                        rosterRow(cid: cid, isLocal: cid == liveGame.localChampionId)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 8) {
                    if liveGame.enemyTeamChampionIds.isEmpty {
                        Text("Waiting for enemy lineup...")
                            .font(.system(size: 11.5))
                            .foregroundStyle(AppTheme.inkSecondary)
                    } else {
                        ForEach(liveGame.enemyTeamChampionIds.prefix(5), id: \.self) { cid in
                            rosterRow(cid: cid, isLocal: false)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 6) {
                if myEval.lacks.isEmpty {
                    EditorialTag("Balanced Composition", color: modeAccent)
                } else {
                    ForEach(myEval.lacks, id: \.self) { lack in
                        EditorialTag("Low \(lack)", color: AppTheme.crimson)
                    }
                }
                Spacer()
                if !liveGame.enemyTeamChampionIds.isEmpty {
                    Text(String(format: "Enemy AD %.0f%% / AP %.0f%%", enemyEval.adSharePct, enemyEval.apSharePct))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }

    private func rosterRow(cid: Int, isLocal: Bool) -> some View {
        let champ = appState.staticData.championsById[cid]
        let mayhem = appState.opggMayhemById[cid]
        let classic = appState.opggAramById[cid]
        let tierLabel = mayhem?.tierLabel ?? classic?.tierLabel

        return Button {
            appState.openMetaChampionDetail(cid)
        } label: {
            HStack(spacing: 9) {
                ChampionAvatarView(champion: champ, size: 34, borderColor: isLocal ? modeAccent : AppTheme.hairlineStrong)
                VStack(alignment: .leading, spacing: 1) {
                    Text(champ?.name ?? "#\(cid)")
                        .font(.system(size: 12.5, weight: isLocal ? .bold : .semibold))
                        .foregroundStyle(isLocal ? modeAccent : AppTheme.inkPrimary)
                        .lineLimit(1)
                    if let tierLabel {
                        let wrText = classic.map { String(format: " · %.1f%%", $0.winRate * 100.0) } ?? ""
                        Text("\(tierLabel)\(wrText)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var rightLiveShowcasePanel: some View {
        let augs = Array((activeMayhemDetail?.augments ?? []).prefix(3))
        let coreItems: [Int] = activeMayhemDetail?.coreItemBuilds.first
            ?? activeAramDetail?.coreItemBuilds.first?.itemIds
            ?? []

        return VStack(alignment: .leading, spacing: 14) {
            EditorialLabel("Live OP.GG Recommended Augments & Core Build", color: modeAccent)

            if augs.isEmpty && coreItems.isEmpty {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Loading OP.GG Mayhem build...")
                        .font(.system(size: 11.5))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
                .padding(.vertical, 20)
            } else {
                if !augs.isEmpty {
                    HStack(spacing: 12) {
                        ForEach(augs) { a in
                            let local = appState.staticData.augmentsById[a.augmentId]
                            let rColor = local.map { AppTheme.color(for: $0.rarity) } ?? modeAccent
                            VStack(spacing: 6) {
                                MetaRemoteIcon(url: a.iconURL ?? local?.iconURL, size: 46, borderColor: rColor, fallbackText: "AU")
                                Text(a.name)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                EditorialTag("Tier \(a.tierBadge)", color: a.tierBadge == "S" ? modeAccent : AppTheme.riftGold)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }

                if !coreItems.isEmpty {
                    Rectangle().fill(AppTheme.hairline).frame(height: 1)
                    HStack(spacing: 12) {
                        ForEach(coreItems.prefix(4), id: \.self) { iid in
                            MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 44, borderColor: modeAccent.opacity(0.6), fallbackText: "IT")
                        }
                        Spacer()
                    }
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }
}


/// Reusable Saville-styled panel showing OP.GG Last 5 Patch Win Rate Trends & Win Rate by Match Duration.
public struct OPGGTrendsAndDurationPanel: View {
    let trends: [OPGGPatchTrend]
    let gameLengths: [OPGGGameLengthWR]
    let accent: Color

    public init(trends: [OPGGPatchTrend], gameLengths: [OPGGGameLengthWR], accent: Color) {
        self.trends = trends
        self.gameLengths = gameLengths
        self.accent = accent
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 14) {
                if !trends.isEmpty {
                    patchTrendsCard.frame(maxWidth: .infinity)
                }
                if !gameLengths.isEmpty {
                    gameLengthCard.frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 12) {
                if !trends.isEmpty { patchTrendsCard }
                if !gameLengths.isEmpty { gameLengthCard }
            }
        }
    }

    private var patchTrendsCard: some View {
        let firstWR = trends.first?.winRate ?? 0.5
        let lastWR = trends.last?.winRate ?? 0.5
        let deltaPct = (lastWR - firstWR) * 100.0

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                EditorialLabel("LAST 5 PATCH WIN RATE TREND", color: accent)
                Spacer()
                if trends.count >= 2 {
                    EditorialTag(
                        String(format: "%+.1f%% OVER %d PATCHES", deltaPct, trends.count),
                        color: deltaPct >= 0 ? accent : AppTheme.crimson
                    )
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(trends) { item in
                    let wrPct = item.winRate * 100.0
                    let norm = min(max((wrPct - 44.0) / 12.0, 0.12), 1.0)
                    let barColor: Color = wrPct >= 50.5 ? accent : (wrPct < 48.5 ? AppTheme.crimson : AppTheme.inkPrimary)
                    VStack(spacing: 4) {
                        Text(String(format: "%.1f%%", wrPct))
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(barColor)
                        ZStack(alignment: .bottom) {
                            Rectangle()
                                .fill(AppTheme.inactiveCell)
                                .frame(height: 54)
                            Rectangle()
                                .fill(barColor)
                                .frame(height: 54 * norm)
                        }
                        Text("v\(item.patch)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .editorialPanel()
    }

    private var gameLengthCard: some View {
        let peak = gameLengths.max(by: { $0.winRate < $1.winRate })

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                EditorialLabel("WIN RATE BY MATCH DURATION", color: AppTheme.cyan)
                Spacer()
                if let peak {
                    EditorialTag("PEAK: \(peak.bucketLabel) (\(String(format: "%.1f%%", peak.winRate * 100.0)))", color: AppTheme.cyan)
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(gameLengths) { bucket in
                    let wrPct = bucket.winRate * 100.0
                    let norm = min(max((wrPct - 44.0) / 12.0, 0.12), 1.0)
                    let isPeak = bucket.id == peak?.id
                    let barColor: Color = isPeak ? accent : (wrPct >= 50.0 ? AppTheme.cyan : AppTheme.crimson)
                    VStack(spacing: 4) {
                        Text(String(format: "%.1f%%", wrPct))
                            .font(.system(size: 10.5, weight: isPeak ? .black : .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(barColor)
                        ZStack(alignment: .bottom) {
                            Rectangle()
                                .fill(AppTheme.inactiveCell)
                                .frame(height: 54)
                            Rectangle()
                                .fill(barColor)
                                .frame(height: 54 * norm)
                        }
                        Text(bucket.bucketLabel)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .editorialPanel()
    }
}

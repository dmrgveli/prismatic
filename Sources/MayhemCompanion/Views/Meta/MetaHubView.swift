import SwiftUI

public struct MetaHubView: View {
    public enum MetaSubTab: String, CaseIterable, Identifiable {
        case champions = "Tier list"
        case augments = "Augments"
        case balance = "Buffs and nerfs"
        public var id: String { rawValue }
    }

    public enum AramMetaVariant: String, CaseIterable, Identifiable {
        case mayhem = "Mayhem"
        case classic = "Classic ARAM"
        public var id: String { rawValue }
    }

    public enum BalanceSentimentFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case buffed = "Buffed"
        case nerfed = "Nerfed"
        case mixed = "Both"
        public var id: String { rawValue }
    }

    public enum BalanceStatFilter: String, CaseIterable, Identifiable {
        case all = "Every stat"
        case dmgDealt = "Damage dealt"
        case dmgTaken = "Damage taken"
        case abilityHaste = "Ability haste"
        case tenacity = "Tenacity"
        case healing = "Healing"
        case shielding = "Shielding"
        public var id: String { rawValue }
    }

    public enum BalanceSortOrder: String, CaseIterable, Identifiable {
        case biggestBuff = "Helped most"
        case biggestNerf = "Held back most"
        case dmgDealt = "Damage dealt"
        case dmgTaken = "Damage taken"
        case alphabetical = "Name"
        public var id: String { rawValue }
    }

    private struct BalanceExplorerRow: Identifiable {
        let champion: ChampionSummary
        let modifier: AramBalanceModifier
        let pills: [AramBalanceModifier.Pill]
        let netScore: Double
        let hasBuff: Bool
        let hasNerf: Bool

        var id: Int { champion.id }
        var isMixed: Bool { hasBuff && hasNerf }
        var isNetBuffed: Bool { netScore > 0.05 || (abs(netScore) <= 0.05 && modifier.overallSentiment > 0) }
        var isNetNerfed: Bool { netScore < -0.05 || (abs(netScore) <= 0.05 && modifier.overallSentiment < 0) }
    }

    @Environment(AppState.self) private var appState

    @State private var selectedTab: MetaSubTab = .champions
    @State private var variant: AramMetaVariant = .mayhem
    @State private var selectedChampionId: Int? = nil
    @State private var detailOriginTab: MetaSubTab = .champions

    // Champions Tier List filters
    @State private var champSearch: String = ""
    @State private var champRoleFilter = "All"

    // Augments Codex filters & cached personal stats
    @State private var augmentRarityFilter: AugmentRarity? = nil
    @State private var augmentSearch: String = ""
    @State private var shownAugments = 30
    @State private var cachedPersonalAugmentStats: [Int: AugmentArchiveStat] = [:]

    // ARAM Balance Modifiers Explorer state
    @State private var balanceSearch: String = ""
    @State private var balanceSentiment: BalanceSentimentFilter = .all
    @State private var balanceStatFilter: BalanceStatFilter = .all
    @State private var balanceSort: BalanceSortOrder = .biggestBuff
    @State private var cachedBalanceRows: [BalanceExplorerRow] = []

    private let championRoles = ["All", "Assassin", "Fighter", "Mage", "Marksman", "Support", "Tank"]

    public init() {}

    private var hasData: Bool {
        !appState.opggMayhemChampions.isEmpty || !appState.opggAramChampions.isEmpty
    }

    private var archiveFingerprint: String {
        let m = appState.archiveStore.matches
        return "\(m.count)-\(m.first?.gameId ?? 0)-\(m.last?.gameId ?? 0)"
    }

    private var staticBalanceFingerprint: String {
        "\(appState.staticData.championsById.count)-\(appState.staticData.aramBalanceById.count)-\(appState.staticData.lastUpdated.timeIntervalSinceReferenceDate)"
    }

    public var body: some View {
        MetaPages(tabs: MetaSubTab.allCases, tab: Binding { selectedTab } set: { selectedTab = $0; selectedChampionId = nil }, title: { $0.rawValue }, key: "\(selectedTab.rawValue)-\(variant.rawValue)-\(selectedChampionId ?? -1)") {
            if selectedTab == .champions { SkinTabs(AramMetaVariant.allCases, selection: $variant, padding: 10) { $0.rawValue } }
        } page: {
            if let champId = selectedChampionId {
                OPGGAramChampionDetailView(championId: champId, isMayhemMode: variant == .mayhem) {
                    selectedChampionId = nil
                    selectedTab = detailOriginTab
                }
            } else {
                switch selectedTab {
                case .champions: if hasData { championsTierListView } else { MetaMissing() }
                case .augments: augmentsCodexView
                case .balance: balanceExplorerView
                }
            }
        }
        .onAppear {
            applyNavigationRequests()
            if !hasData && !appState.isLoadingOPGGMeta {
                Task { await appState.refreshOPGGMeta(force: false) }
            }
        }
        .onChange(of: appState.requestedMetaSubTab) { _, _ in
            applyNavigationRequests()
        }
        .onChange(of: appState.requestedMetaChampionId) { _, _ in
            applyNavigationRequests()
        }
        .task(id: archiveFingerprint) {
            let stats = MatchArchiveService.aggregateByAugment(
                appState.archiveStore.matches.filter(\.isMayhem)
            )
            cachedPersonalAugmentStats = Dictionary(
                stats.map { ($0.augmentId, $0) },
                uniquingKeysWith: { first, _ in first }
            )
        }
        .task(id: staticBalanceFingerprint) {
            cachedBalanceRows = buildBalanceExplorerRows()
        }
    }

    private func applyNavigationRequests() {
        if let reqTab = appState.requestedMetaSubTab {
            switch reqTab.uppercased() {
            case "CHAMPIONS":
                selectedTab = .champions
                selectedChampionId = nil
            case "AUGMENTS":
                selectedTab = .augments
                selectedChampionId = nil
            case "BALANCE", "ARAM BALANCE":
                selectedTab = .balance
                selectedChampionId = nil
            default: break
            }
            appState.requestedMetaSubTab = nil
        }
        if let reqChamp = appState.requestedMetaChampionId {
            detailOriginTab = .champions
            selectedChampionId = reqChamp
            selectedTab = .champions
            appState.requestedMetaChampionId = nil
        }
    }

    // MARK: - Sub-Tab 1: Champions Tier List (ARAM: Mayhem | Classic ARAM)

    private struct UnifiedAramRow: Identifiable {
        let championId: Int
        let name: String
        let alias: String
        let roles: [String]
        let tier: Int
        let rank: Int
        let winRate: Double? // 0.0...1.0
        let pickRate: Double?
        let play: Int
        var id: Int { championId }
        var tierLabel: String { OPGGMetaService.tierLabel(for: tier) }
    }

    private var unifiedRows: [UnifiedAramRow] {
        if variant == .mayhem && !appState.opggMayhemChampions.isEmpty {
            return appState.opggMayhemChampions.map { m in
                let local = appState.staticData.championsById[m.championId]
                let classic = appState.opggAramById[m.championId]
                return UnifiedAramRow(
                    championId: m.championId,
                    name: local?.name ?? m.name,
                    alias: local?.alias ?? m.key,
                    roles: local?.roles ?? [],
                    tier: m.tier,
                    rank: m.rank,
                    winRate: classic?.winRate,
                    pickRate: classic?.pickRate,
                    play: classic?.play ?? 0
                )
            }
        } else {
            return appState.opggAramChampions.map { a in
                let local = appState.staticData.championsById[a.championId]
                return UnifiedAramRow(
                    championId: a.championId,
                    name: local?.name ?? "#\(a.championId)",
                    alias: local?.alias ?? "",
                    roles: local?.roles ?? [],
                    tier: a.tier,
                    rank: a.rank,
                    winRate: a.winRate,
                    pickRate: a.pickRate,
                    play: a.play
                )
            }
        }
    }

    private var championsTierListView: some View {
        let rows = unifiedRows.filter { row in
            let matchesSearch = champSearch.isEmpty || row.name.localizedCaseInsensitiveContains(champSearch) || row.alias.localizedCaseInsensitiveContains(champSearch)
            return matchesSearch && (champRoleFilter == "All" || row.roles.contains { $0.caseInsensitiveCompare(champRoleFilter) == .orderedSame })
        }
        let picks = rows.map { row in
            MetaPick(
                id: "\(row.championId)", championId: row.championId, tier: row.tier, rank: row.rank, rate: row.winRate.map { $0 * 100 },
                note: [row.roles.first.map(AppTheme.sentenceCase) ?? "", row.play > 0 ? "\(formatCompactGames(row.play)) games" : ""].filter { !$0.isEmpty }.joined(separator: ", "),
                role: row.roles.first.map(AppTheme.sentenceCase) ?? ""
            )
        }.sorted { $0.rank < $1.rank }
        let grouped = Dictionary(grouping: picks, by: \.tier), tiers = grouped.keys.sorted()
        let held = appState.champSelectSession?.localPlayer.flatMap { me in rows.first { $0.championId == me.championId } }

        return ArchivePage(spacing: 22) {
            FilterLine(hint: "Search champions", search: $champSearch) { SkinTabs(championRoles, selection: $champRoleFilter, padding: 9, folds: true) { $0 } }
            if let held {
                HStack(spacing: 14) {
                    ChampionAvatarView(champion: appState.staticData.championsById[held.championId], size: 46, borderColor: AppTheme.accent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("You are holding \(held.name)").font(AppTheme.title(19)).foregroundStyle(AppTheme.inkPrimary)
                        Text("\(MetaPick.title(tier: held.tier)), number \(held.rank) on this patch").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                    }
                    Spacer()
                    Button("Build and augments") { open(held.championId, from: .champions) }.buttonStyle(EditorialPrimaryButtonStyle())
                }
                .padding(14)
                .skinPlate(AppTheme.panel, AppTheme.accent)
            }
            if picks.isEmpty {
                NothingFound(title: "No such champion", hint: "Nobody on the tier list fits this search.", action: ("Show everybody", { champSearch = ""; champRoleFilter = "All" }))
            } else if picks.count <= 12 {
                TierWall(title: champRoleFilter == "All" ? "Found" : "\(champRoleFilter)s", picks: picks) { open($0.championId, from: .champions) }
            } else {
                ForEach(tiers, id: \.self) { tier in
                    let list = grouped[tier] ?? []
                    if tier == tiers.first, list.count <= 14 {
                        TierWall(title: MetaPick.title(tier: tier), picks: list) { open($0.championId, from: .champions) }
                    } else {
                        TierShelf(tier: tier, picks: list) { open($0.championId, from: .champions) }
                    }
                }
            }
        }
    }

    private func open(_ champion: Int, from tab: MetaSubTab) {
        detailOriginTab = tab
        selectedChampionId = champion
    }

    // MARK: - Sub-Tab 2: Augments Codex (CommunityDragon + Your Personal Mayhem Stats)

    private var augmentsCodexView: some View {
        let personalByAug = cachedPersonalAugmentStats

        let filtered = appState.staticData.mayhemAugmentsSorted.filter { aug in
            if let r = augmentRarityFilter, aug.rarity != r { return false }
            if !augmentSearch.isEmpty {
                return aug.name.localizedCaseInsensitiveContains(augmentSearch)
                    || aug.description.localizedCaseInsensitiveContains(augmentSearch)
            }
            return true
        }.sorted { lhs, rhs in
            let lg = personalByAug[lhs.id]?.games ?? 0
            let rg = personalByAug[rhs.id]?.games ?? 0
            if lg != rg { return lg > rg }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        let best = personalByAug.values.filter { $0.games >= 5 }.sorted { ($0.winRate, Double($0.games), $1.augmentId) > ($1.winRate, Double($1.games), $0.augmentId) }.prefix(3)
        return ArchivePage(spacing: 22) {
            if !best.isEmpty, augmentSearch.isEmpty, augmentRarityFilter == nil {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("The three that win you the most", size: 20)
                    EvenGrid(minimum: 210, spacing: 18) {
                        ForEach(Array(best.enumerated()), id: \.element.id) { i, stat in
                            AugmentCard(augment: appState.staticData.augmentsById[stat.augmentId], figure: String(format: "%.0f%% won", stat.winRate), figureNote: "in \(stat.games) of your games", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0)
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                FilterLine(hint: "Search augments", search: $augmentSearch, title: "Every augment") {
                    SkinTabs([nil, AugmentRarity.prismatic, .gold, .silver], selection: $augmentRarityFilter, padding: 10) { $0?.rawValue ?? "All" }
                }
                if appState.staticData.mayhemAugmentsSorted.isEmpty {
                    NothingFound(title: "The augments are not here yet", hint: "Prismatic reads them from the game files once per patch.", action: (appState.isRefreshingStaticData ? "Loading" : "Load them", { Task { await appState.refreshStaticData(force: true) } }))
                } else if filtered.isEmpty {
                    NothingFound(title: "No such augment", hint: "Clear the search to see all of them.", action: ("Show every augment", { augmentSearch = ""; augmentRarityFilter = nil }))
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 312), spacing: 14, alignment: .top)], spacing: 14) {
                        ForEach(filtered.prefix(shownAugments)) { aug in
                            let mine = personalByAug[aug.id]
                            AugmentNote(id: aug.id, value: mine.map { String(format: "%.0f%% won", $0.winRate) } ?? "", note: mine.map { "\(aug.rarity.rawValue), yours in \($0.games) \($0.games == 1 ? "game" : "games")" } ?? "", color: (mine?.winRate ?? 50) >= 50 ? AppTheme.win : AppTheme.loss)
                        }
                    }
                    if filtered.count > shownAugments {
                        Button("Show \(min(45, filtered.count - shownAugments)) more of \(filtered.count)") { withAnimation(AppTheme.skin.arrive) { shownAugments += 45 } }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    // MARK: - Sub-Tab 3: ARAM Balance Modifiers Explorer

    private func buildBalanceExplorerRows() -> [BalanceExplorerRow] {
        var rows: [BalanceExplorerRow] = []
        let balanceMap = appState.staticData.aramBalanceById
        rows.reserveCapacity(balanceMap.count)

        for (champId, mod) in balanceMap {
            let pills = mod.pills
            guard !pills.isEmpty else { continue }

            let champ = appState.staticData.championsById[champId]
                ?? ChampionSummary(id: champId, name: mod.championName, alias: "", squarePortraitPath: nil, roles: nil)

            let dmgDealtScore = (mod.damageDealt - 1.0) * 100.0
            let dmgTakenScore = (1.0 - mod.damageTaken) * 100.0
            let healScore = ((mod.healing ?? 1.0) - 1.0) * 60.0
            let shieldScore = ((mod.shielding ?? 1.0) - 1.0) * 60.0
            let ahScore = (mod.abilityHaste ?? 0.0) * 0.5
            let tenacityScore = ((mod.tenacity ?? 1.0) - 1.0) * 50.0
            let asScore = ((mod.attackSpeed ?? 1.0) - 1.0) * 50.0
            let energyScore = ((mod.energyRegen ?? 1.0) - 1.0) * 50.0
            let netScore = dmgDealtScore + dmgTakenScore + healScore + shieldScore + ahScore + tenacityScore + asScore + energyScore

            let hasBuff = pills.contains(where: \.isBuff)
            let hasNerf = pills.contains(where: { !$0.isBuff })

            rows.append(BalanceExplorerRow(
                champion: champ,
                modifier: mod,
                pills: pills,
                netScore: netScore,
                hasBuff: hasBuff,
                hasNerf: hasNerf
            ))
        }
        return rows
    }

    private func matchesBalanceStatFilter(_ row: BalanceExplorerRow) -> Bool {
        switch balanceStatFilter {
        case .all:
            return true
        case .dmgDealt:
            return abs(row.modifier.damageDealt - 1.0) > 0.001
        case .dmgTaken:
            return abs(row.modifier.damageTaken - 1.0) > 0.001
        case .abilityHaste:
            return abs(row.modifier.abilityHaste ?? 0) > 0.1
        case .tenacity:
            return abs((row.modifier.tenacity ?? 1.0) - 1.0) > 0.001
        case .healing:
            return abs((row.modifier.healing ?? 1.0) - 1.0) > 0.001
        case .shielding:
            return abs((row.modifier.shielding ?? 1.0) - 1.0) > 0.001
        }
    }

    private var balanceExplorerView: some View {
        let allRows = cachedBalanceRows
        let buffedCount = allRows.filter(\.isNetBuffed).count
        let nerfedCount = allRows.filter(\.isNetNerfed).count

        let filtered = allRows.filter { row in
            switch balanceSentiment {
            case .all: break
            case .buffed: guard row.isNetBuffed else { return false }
            case .nerfed: guard row.isNetNerfed else { return false }
            case .mixed: guard row.isMixed else { return false }
            }
            guard matchesBalanceStatFilter(row) else { return false }
            if !balanceSearch.isEmpty {
                let matchesName = row.champion.name.localizedCaseInsensitiveContains(balanceSearch)
                    || row.champion.alias.localizedCaseInsensitiveContains(balanceSearch)
                guard matchesName else { return false }
            }
            return true
        }.sorted { lhs, rhs in
            switch balanceSort {
            case .biggestBuff:
                if abs(lhs.netScore - rhs.netScore) > 0.01 { return lhs.netScore > rhs.netScore }
                return lhs.champion.name < rhs.champion.name
            case .biggestNerf:
                if abs(lhs.netScore - rhs.netScore) > 0.01 { return lhs.netScore < rhs.netScore }
                return lhs.champion.name < rhs.champion.name
            case .dmgDealt:
                if abs(lhs.modifier.damageDealt - rhs.modifier.damageDealt) > 0.001 {
                    return lhs.modifier.damageDealt > rhs.modifier.damageDealt
                }
                return lhs.netScore > rhs.netScore
            case .dmgTaken:
                if abs(lhs.modifier.damageTaken - rhs.modifier.damageTaken) > 0.001 {
                    return lhs.modifier.damageTaken < rhs.modifier.damageTaken
                }
                return lhs.netScore > rhs.netScore
            case .alphabetical:
                return lhs.champion.name.localizedCaseInsensitiveCompare(rhs.champion.name) == .orderedAscending
            }
        }

        let ends = balanceSearch.isEmpty ? Array(allRows.sorted { $0.netScore > $1.netScore }.prefix(3)) + Array(allRows.sorted { $0.netScore < $1.netScore }.prefix(3)) : []
        return ArchivePage(spacing: 20) {
            if allRows.isEmpty {
                EmptyStage("No changes loaded yet", message: "On the Howling Abyss most champions deal or take a little more or less damage. Prismatic reads the current numbers from the League wiki.") {
                    Button(appState.isRefreshingStaticData ? "Loading" : "Load the changes") { Task { await appState.refreshStaticData(force: true) } }.buttonStyle(EditorialPrimaryButtonStyle()).disabled(appState.isRefreshingStaticData)
                }
            } else {
                if ends.count == 6, balanceStatFilter == .all, balanceSentiment == .all {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            SkinHeading("Helped and held back the most", size: 20)
                            Text("\(buffedCount) buffed, \(nerfedCount) nerfed on the Howling Abyss").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                        }
                        ChampWall(width: 168) {
                            ForEach(Array(ends.enumerated()), id: \.element.id) { i, row in
                                let pill = row.pills.max { Self.weight($0) < Self.weight($1) }
                                ChampCard(champion: row.champion, top: pill?.valueText ?? "", name: row.champion.name, note: pill.map(Self.words) ?? "", color: i < 3 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: row.id) { open(row.id, from: .balance) }
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    FilterLine(hint: "Search champions", search: $balanceSearch) {
                        SkinTabs(BalanceSentimentFilter.allCases, selection: $balanceSentiment, padding: 10) { $0.rawValue }
                        SkinTabs(BalanceStatFilter.allCases, selection: $balanceStatFilter, padding: 8, folds: true) { $0.rawValue }
                        balanceSortStrip
                    }
                    if filtered.isEmpty {
                        NothingFound(title: "No such champion", hint: "Nobody is changed in this way.", action: ("Show everybody", { balanceSearch = ""; balanceSentiment = .all; balanceStatFilter = .all }))
                    } else {
                        ListSheet {
                            ForEach(filtered) { row in
                                ListRow(
                                    face: .champion(row.champion, nil), title: row.champion.name,
                                    tags: appState.champSelectSession?.localPlayer?.championId == row.id ? [("You hold this one", AppTheme.accent)] : [],
                                    note: (row.champion.roles ?? []).map(AppTheme.sentenceCase).joined(separator: ", "),
                                    cells: Self.columns.map { column in
                                        let pill = row.pills.first { $0.id == column.id }
                                        return RowCell(pill?.valueText ?? "", pill == nil ? "" : column.name, pill?.isBuff == true ? AppTheme.win : AppTheme.loss, width: column.width)
                                    },
                                    mark: row.isNetBuffed ? AppTheme.win : (row.isNetNerfed ? AppTheme.loss : AppTheme.info)
                                ) { open(row.id, from: .balance) }
                            }
                        }
                    }
                }
            }
        }
    }

    private static let columns: [(id: String, name: String, width: CGFloat)] = [("dmg_dealt", "damage dealt", 92), ("dmg_taken", "damage taken", 92), ("healing", "healing", 66), ("shielding", "shielding", 70), ("ah", "ability haste", 88), ("tenacity", "tenacity", 68), ("as", "attack speed", 90), ("energy", "energy", 60)]

    private static func words(_ pill: AramBalanceModifier.Pill) -> String { columns.first { $0.id == pill.id }?.name ?? pill.label.lowercased() }

    private static func weight(_ pill: AramBalanceModifier.Pill) -> Double {
        (Double(pill.valueText.filter { $0.isNumber || $0 == "." }) ?? 0) * (pill.id.hasPrefix("dmg") ? 2 : 1)
    }

    private var balanceSortStrip: some View {
        Menu {
            Picker("Sort by", selection: $balanceSort) { ForEach(BalanceSortOrder.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.inline)
        } label: {
            SkinMenuLabel(text: balanceSort.rawValue)
        }
        .skinMenu()
        .help("Sorts the list")
    }

    // MARK: - Helpers

    private func formatCompactGames(_ games: Int) -> String {
        if games >= 1000 {
            return String(format: "%.1fk", Double(games) / 1000.0)
        }
        return "\(games)"
    }
}

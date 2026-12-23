import SwiftUI

// MARK: - Arena (2v2v2v2) Hub, Live Duo Cockpit & Arena Champ Select

public struct ArenaHubView: View {
    @Environment(AppState.self) private var appState
    @State private var augmentSearch: String = ""
    @State private var selectedRarity: AugmentRarity? = nil
    @State private var shownAugments = 12
    @State private var place: Int?

    private struct HubDashCache {
        let metrics: ArenaOverviewMetrics
        let duos: [ArenaDuoStat]
    }
    private struct AugLookupKey: Equatable {
        let count: Int
        let rarity: AugmentRarity?
        let search: String
    }
    @State private var hubMetricsCache = ArchiveViewCacheBox<MatchFingerprint, ArenaOverviewMetrics>()
    @State private var hubDashCache = ArchiveViewCacheBox<MatchFingerprint, HubDashCache>()
    @State private var hubAugCache = ArchiveViewCacheBox<AugLookupKey, [MayhemAugment]>()

    public init() {}

    private var arenaMatches: [ArchivedMatch] {
        appState.activeArchiveMatches.filter(\.isArena)
    }

    private func cachedArenaMetrics() -> ArenaOverviewMetrics {
        hubMetricsCache.get(for: MatchFingerprint(arenaMatches)) {
            MatchArchiveService.computeArenaOverviewMetrics(arenaMatches)
        }
    }

    public var body: some View {
        Group {
            if let session = appState.champSelectSession {
                SelectPage(session: session) {
                    arenaDuo(session)
                    arenaAugmentQuickLookup
                }
            } else {
                HubPage {
                    SyncLine(title: "Your Arena record")
                    arenaKPITopStrip
                    arenaDashboardBody
                }
            }
        }
        .skinGround()
    }

    private var arenaKPITopStrip: some View {
        let m = cachedArenaMetrics(), isKnown = m.totalGames > 0
        return FigureStrip(minimum: 190) {
            FigureCell(label: "Average place", value: isKnown ? String(format: "%.2f", m.avgPlacement) : "Not yet", note: isKnown ? "over \(m.totalGames) \(m.totalGames == 1 ? "game" : "games")" : "Fetch your matches to see it")
            FigureCell(label: ArenaFormat.halfTitle(arenaMatches), value: isKnown ? String(format: "%.1f%%", m.top4Rate) : "Not yet", note: "\(m.top4Count) times", color: !isKnown ? AppTheme.inkPrimary : (m.top4Rate >= 50 ? AppTheme.win : AppTheme.loss))
            FigureCell(label: "First place", value: "\(m.firstPlaces)", note: isKnown ? String(format: "%.1f%% of your games", m.firstRate) : "Still to come", color: AppTheme.gold)
            FigureCell(label: "Damage a game", value: isKnown ? m.avgDamage.formatted() : "Not yet", note: String(format: "%.2f KDA", m.avgKDA))
        }
    }

    /// You and your partner, with how both champions place on this patch.
    private func arenaDuo(_ session: ChampSelectSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SkinHeading("The two of you", size: 17)
            EvenGrid(minimum: 300, spacing: 14) {
                ForEach(Array(session.myTeam.prefix(2).enumerated()), id: \.offset) { _, member in
                    let champ = appState.staticData.championsById[member.championId], isMe = member.cellId == session.localPlayerCellId
                    let meta = appState.opggArenaChampions.first { $0.championId == member.championId }
                    HStack(spacing: 14) {
                        ChampionAvatarView(champion: champ, size: 58, borderColor: isMe ? AppTheme.accent : nil)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(isMe ? "You" : "Your partner").font(AppTheme.font(13, .semibold)).foregroundStyle(isMe ? AppTheme.accent : AppTheme.inkSecondary)
                            Text(champ?.name ?? "Still choosing").font(AppTheme.title(22)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                            if let meta { Text(String(format: "%@ on this patch, %@ in %.1f%% of games, place %.2f on average", MetaPick.title(tier: meta.tier), ArenaFormat.half(averagePlace: meta.avgPlacement), meta.top4Rate * 100, meta.avgPlacement)).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(2) }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .skinPlate(AppTheme.panel, isMe ? AppTheme.accent : .clear)
                }
            }
        }
    }

    @ViewBuilder private var arenaDashboardBody: some View {
        let dash = hubDashCache.get(for: MatchFingerprint(arenaMatches, extra: appState.staticData.championsById.count)) {
            HubDashCache(metrics: cachedArenaMetrics(), duos: Array(MatchArchiveService.aggregateArenaDuos(arenaMatches).prefix(6)))
        }
        ArenaPlaces(metrics: dash.metrics, matches: arenaMatches, place: $place)
        if !dash.duos.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Who you fight beside", size: 18)
                ArenaPartners(duos: dash.duos, half: ArenaFormat.half(arenaMatches))
            }
        }
        arenaAugmentQuickLookup
    }

    private var arenaAugmentQuickLookup: some View {
        let augKey = AugLookupKey(
            count: appState.arenaAugmentsSorted.count,
            rarity: selectedRarity,
            search: augmentSearch
        )
        let allAugs = hubAugCache.get(for: augKey) {
            appState.arenaAugmentsSorted.filter { aug in
                if let r = selectedRarity, aug.rarity != r { return false }
                if !augmentSearch.isEmpty {
                    return aug.name.localizedCaseInsensitiveContains(augmentSearch)
                        || aug.description.localizedCaseInsensitiveContains(augmentSearch)
                }
                return true
            }
        }

        return VStack(alignment: .leading, spacing: 12) {
            FilterLine(hint: "Search augments", search: $augmentSearch, title: "Every Arena augment") {
                SkinTabs([nil, AugmentRarity.prismatic, .gold, .silver], selection: $selectedRarity, padding: 10) { $0?.rawValue ?? "All" }
            }
            if allAugs.isEmpty {
                NothingFound(title: "No such augment", hint: "Clear the search to see all of them.", action: ("Show every augment", { augmentSearch = ""; selectedRarity = nil }))
            } else {
                EvenGrid(minimum: 300, spacing: 12) { ForEach(allAugs.prefix(shownAugments)) { AugmentNote(id: $0.id) } }
                if allAugs.count > shownAugments {
                    Button("Show \(min(24, allAugs.count - shownAugments)) more of \(allAugs.count)") { withAnimation(AppTheme.skin.arrive) { shownAugments += 24 } }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity)
                }
            }
        }
    }

}

// MARK: - Arena Full-Depth Match Archive (Overview · By Champion · By Augment · Combos · Duo & Rivals)

public struct ArenaArchiveView: View {
    public enum SubTab: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case dna = "Playstyle"
        case byChampion = "Champions"
        case byAugment = "Augments"
        case combos = "Augment pairs"
        case duoRivals = "People"
        public var id: String { rawValue }
    }

    public enum PlacementFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case first = "First place"
        case top4 = "Upper half"
        case bot4 = "Lower half"
        public var id: String { rawValue }
    }

    public enum MatchSortKey: String, CaseIterable, Identifiable {
        case newest = "Newest"
        case placement = "Best place"
        case damage = "Damage"
        case kills = "Kills"
        public var id: String { rawValue }
    }

    public enum ChampSortKey: String, CaseIterable, Identifiable {
        case games = "Games"
        case top4Rate = "Upper half"
        case firstRate = "First places"
        case avgPlace = "Place"
        case kda = "KDA"
        case avgDamage = "Damage"
        public var id: String { rawValue }
    }

    public enum AugSortKey: String, CaseIterable, Identifiable {
        case games = "Games"
        case top4Rate = "Upper half"
        case avgPlace = "Place"
        case avgDamage = "Damage"
        case avgKDA = "KDA"
        public var id: String { rawValue }
    }

    private struct ArenaChampionRow: Identifiable {
        let stat: ChampionArchiveStat
        let firstPlaces: Int
        let top4Count: Int
        let avgPlacement: Double
        var id: Int { stat.championId }
        var top4Rate: Double { stat.games > 0 ? Double(top4Count) / Double(stat.games) * 100.0 : 0 }
        var firstRate: Double { stat.games > 0 ? Double(firstPlaces) / Double(stat.games) * 100.0 : 0 }
    }

    private struct ArenaAugmentRow: Identifiable {
        let stat: AugmentArchiveStat
        let firstPlaces: Int
        let top4Count: Int
        let avgPlacement: Double
        var id: Int { stat.augmentId }
        var top4Rate: Double { stat.games > 0 ? Double(top4Count) / Double(stat.games) * 100.0 : 0 }
    }

    @Environment(AppState.self) private var appState
    @State private var selectedSubTab: SubTab = .overview

    // Overview state
    @State private var placementFilter: PlacementFilter = .all
    @State private var matchSort: MatchSortKey = .newest
    @State private var matchSearch: String = ""
    @State private var place: Int?
    @State private var visibleMatchCount: Int = 60

    // By Champion state
    @State private var champSearch: String = ""
    @State private var champSort: ChampSortKey = .games
    @State private var champMinGames: Int = 1
    @State private var deepDiveChampionId: Int? = nil

    // By Augment state
    @State private var augSearch: String = ""
    @State private var augSort: AugSortKey = .games
    @State private var augMinGames: Int = 1
    @State private var augRarityFilter: AugmentRarity? = nil

    // Combos state
    @State private var comboSearch: String = ""

    private struct OverviewDerived {
        let arenaMetrics: ArenaOverviewMetrics
        let general: ArchiveOverviewMetrics
        let avgTanked: Int
        let avgAllySup: Int
        let avgCC: Double
        let avgSurvival: Int
        let avgSkillHits: Double
        let avgSkillDodges: Double
        let fbRate: Double
    }
    private struct OverviewFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let placementFilter: PlacementFilter
        let place: Int?
        let matchSort: MatchSortKey
        let matchSearch: String
        let augCount: Int
        let champCount: Int
    }
    private struct ChampFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let search: String
        let sort: ChampSortKey
        let minGames: Int
        let champCount: Int
    }
    private struct AugFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let search: String
        let sort: AugSortKey
        let minGames: Int
        let rarity: AugmentRarity?
        let augCount: Int
    }
    private struct ComboFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let search: String
        let augCount: Int
    }
    private struct DuoRivalsCacheData {
        let duos: [ArenaDuoStat]
        let kryptonite: [EnemyChampionStat]
        let tilt: SessionTiltMetrics
    }
    @State private var overviewDerivedCache = ArchiveViewCacheBox<MatchFingerprint, OverviewDerived>()
    @State private var filteredMatchesCache = ArchiveViewCacheBox<OverviewFilterKey, [ArchivedMatch]>()
    @State private var champRowsCache = ArchiveViewCacheBox<ChampFilterKey, [ArenaChampionRow]>()
    @State private var augRowsCache = ArchiveViewCacheBox<AugFilterKey, [ArenaAugmentRow]>()
    @State private var combosCache = ArchiveViewCacheBox<ComboFilterKey, [AugmentComboStat]>()
    @State private var duoRivalsCache = ArchiveViewCacheBox<MatchFingerprint, DuoRivalsCacheData>()

    public init() {}

    private var allArenaMatches: [ArchivedMatch] {
        appState.activeArchiveMatches.filter(\.isArena)
    }

    private func resolvedPlacement(_ m: ArchivedMatch) -> Int { m.place }

    private func isTop4(_ m: ArchivedMatch) -> Bool { m.win }

    private var half: String { ArenaFormat.half(allArenaMatches) }

    private func augmentName(_ id: Int) -> String { appState.staticData.augmentsById[id]?.title ?? "Unknown augment" }

    public var body: some View {
        ArchivePages(tabs: SubTab.allCases, tab: $selectedSubTab) { $0.rawValue } filters: {
            EmptyView()
        } page: {
            if allArenaMatches.isEmpty {
                emptyArenaArchiveState
            } else {
                switch selectedSubTab {
                case .overview: overviewSubTab
                case .dna: PlaystyleDNAView(matches: allArenaMatches)
                case .byChampion: byChampionSubTab
                case .byAugment: byAugmentSubTab
                case .combos: combosSubTab
                case .duoRivals: duoAndRivalsSubTab
                }
            }
        }
    }

    private var emptyArenaArchiveState: some View {
        EmptyStage(
            appState.isInspectingOtherPlayer ? "No Arena matches for \(appState.inspectedPlayerReport?.summoner.riotIdDisplay ?? "this player")" : "No Arena matches yet",
            message: appState.isInspectingOtherPlayer ? "Their recent history has no Arena games." : "Fetch all matches to bring in your places, augments and partners."
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 1) OVERVIEW (KPIs + Placement Histogram + Hall of Fame + Expandable Match Ledger)

    private var overviewSubTab: some View {
        let baseFP = MatchFingerprint(allArenaMatches)
        let derived = overviewDerivedCache.get(for: baseFP) {
            let arenaMetrics = MatchArchiveService.computeArenaOverviewMetrics(allArenaMatches)
            let general = MatchArchiveService.computeOverviewMetrics(allArenaMatches)
            let rich = allArenaMatches.filter(\.hasRichTelemetry)
            let richCount = max(rich.count, 1)
            let matchCount = max(allArenaMatches.count, 1)
            let avgTanked = rich.isEmpty ? 0 : rich.reduce(0) { $0 + $1.totalTanked } / richCount
            let avgAllySup = rich.isEmpty ? 0 : rich.reduce(0) { $0 + $1.totalAllySupport } / richCount
            let avgCC = rich.isEmpty ? 0 : Double(rich.reduce(0) { $0 + $1.timeCCingOthers }) / Double(richCount)
            let avgSurvival = rich.isEmpty ? 0 : rich.reduce(0) { $0 + $1.longestTimeSpentLiving } / richCount
            let avgSkillHits = rich.isEmpty ? 0 : Double(rich.reduce(0) { $0 + $1.skillshotsHit }) / Double(richCount)
            let avgSkillDodges = rich.isEmpty ? 0 : Double(rich.reduce(0) { $0 + $1.skillshotsDodged }) / Double(richCount)
            let fbRate = allArenaMatches.isEmpty ? 0 : Double(allArenaMatches.filter(\.firstBloodKill).count) / Double(matchCount) * 100.0
            return OverviewDerived(
                arenaMetrics: arenaMetrics,
                general: general,
                avgTanked: avgTanked,
                avgAllySup: avgAllySup,
                avgCC: avgCC,
                avgSurvival: avgSurvival,
                avgSkillHits: avgSkillHits,
                avgSkillDodges: avgSkillDodges,
                fbRate: fbRate
            )
        }
        let arenaMetrics = derived.arenaMetrics
        let general = derived.general

        let filterKey = OverviewFilterKey(
            matchFP: baseFP,
            placementFilter: placementFilter,
            place: place,
            matchSort: matchSort,
            matchSearch: matchSearch,
            augCount: appState.staticData.augmentsById.count,
            champCount: appState.staticData.championsById.count
        )
        let filteredMatches = filteredMatchesCache.get(for: filterKey) {
            allArenaMatches.filter { m in
                let p = resolvedPlacement(m)
                if let place, p != place + 1 { return false }
                switch placementFilter {
                case .all: break
                case .first: if p != 1 { return false }
                case .top4: if !m.win { return false }
                case .bot4: if m.win { return false }
                }
                if !matchSearch.isEmpty {
                    let cName = appState.staticData.championsById[m.championId]?.name ?? ""
                    let duoName = m.teammates.first?.displayName ?? ""
                    let augHit = m.augmentIds.contains { augmentName($0).localizedCaseInsensitiveContains(matchSearch) }
                    if !cName.localizedCaseInsensitiveContains(matchSearch)
                        && !duoName.localizedCaseInsensitiveContains(matchSearch)
                        && !augHit {
                        return false
                    }
                }
                return true
            }.sorted { lhs, rhs in
                switch matchSort {
                case .newest: return lhs.playedAt > rhs.playedAt
                case .placement:
                    let lp = resolvedPlacement(lhs), rp = resolvedPlacement(rhs)
                    if lp != rp { return lp < rp }
                    return lhs.damageToChampions > rhs.damageToChampions
                case .damage: return lhs.damageToChampions > rhs.damageToChampions
                case .kills: return lhs.kills > rhs.kills
                }
            }
        }

        return ArchivePage {
            FigureStrip {
                FigureCell(label: "Arena games", value: arenaMetrics.totalGames.formatted(), note: "\(general.totalSecondsPlayed / 3600) hours in the ring")
                FigureCell(label: "Average place", value: String(format: "%.2f", arenaMetrics.avgPlacement), note: "of \(ArenaFormat.places(allArenaMatches)) teams")
                FigureCell(label: ArenaFormat.halfTitle(allArenaMatches), value: String(format: "%.1f%%", arenaMetrics.top4Rate), note: "\(arenaMetrics.top4Count) times", color: arenaMetrics.top4Rate >= 50 ? AppTheme.win : AppTheme.loss)
                FigureCell(label: "First place", value: "\(arenaMetrics.firstPlaces)", note: String(format: "%.1f%% of your games", arenaMetrics.firstRate), color: AppTheme.gold)
                FigureCell(label: "Damage a game", value: arenaMetrics.avgDamage.formatted(), note: "\(general.avgDPM.formatted()) a minute")
                FigureCell(label: "KDA", value: String(format: "%.2f", arenaMetrics.avgKDA), note: String(format: "%.1f deaths a game", general.avgDeaths))
            }
            ArenaPlaces(metrics: arenaMetrics, matches: allArenaMatches, place: $place)
            EvenGrid(minimum: 390, spacing: 18) {
                FormStrip(title: "Your last 20 games", matches: allArenaMatches, isArena: true)
                TrendChart(title: "Damage a minute", unit: "a minute", points: allArenaMatches.sorted { $0.playedAt < $1.playedAt }.suffix(30).map { m in
                    TrendChart.Point(id: "\(m.gameId)", value: Double(m.damagePerMinute), isWin: m.isGood, name: appState.championName(m.championId), note: "\(HubFacts.ordinal(m.place)), \(m.kills)/\(m.deaths)/\(m.assists)")
                })
            }
            RecordWall(records: RecordWall.common(general)) { champion in
                withAnimation(AppTheme.skin.arrive) { champSearch = appState.championName(champion); deepDiveChampionId = champion; selectedSubTab = .byChampion }
            }
            if derived.avgTanked + derived.avgAllySup > 0 {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("What you do in the ring", size: 18)
                    FigureStrip {
                        FigureCell(label: "Taken and blocked", value: derived.avgTanked.formatted(), note: "a game")
                        FigureCell(label: "Healed and shielded", value: derived.avgAllySup.formatted(), note: "a game")
                        FigureCell(label: "Skillshots hit", value: String(format: "%.0f", derived.avgSkillHits), note: "a game")
                        FigureCell(label: "Skillshots dodged", value: String(format: "%.0f", derived.avgSkillDodges), note: "a game")
                        FigureCell(label: "Crowd control", value: String(format: "%.0f s", derived.avgCC), note: "a game")
                        FigureCell(label: "Longest life", value: String(format: "%d:%02d", derived.avgSurvival / 60, derived.avgSurvival % 60), note: "on average")
                    }
                }
            }
            MatchDeck(matches: allArenaMatches)
            VStack(alignment: .leading, spacing: 12) {
                FilterLine(hint: "Champion, partner or augment", search: $matchSearch, title: place.map { "Every \(HubFacts.ordinal($0 + 1))" } ?? "Every match") {
                    if place == nil { SkinTabs(PlacementFilter.allCases, selection: $placementFilter, padding: 9, folds: true) { $0.rawValue } }
                    SkinTabs(MatchSortKey.allCases, selection: $matchSort, padding: 9, folds: true) { $0.rawValue }
                }
                MatchLedger(matches: filteredMatches, shown: $visibleMatchCount) { placementFilter = .all; place = nil; matchSearch = "" }
            }
        }
    }

    // MARK: - 2) BY CHAMPION (Sortable Table + Click-to-Expand Champion Deep-Dive)

    private var byChampionSubTab: some View {
        let champKey = ChampFilterKey(
            matchFP: MatchFingerprint(allArenaMatches),
            search: champSearch,
            sort: champSort,
            minGames: champMinGames,
            champCount: appState.staticData.championsById.count
        )
        let rows = champRowsCache.get(for: champKey) {
            let baseStats = MatchArchiveService.aggregateByChampion(allArenaMatches)
            let grouped = Dictionary(grouping: allArenaMatches, by: \.championId)

            return baseStats.compactMap { stat in
                guard stat.games >= champMinGames else { return nil }
                let cName = appState.staticData.championsById[stat.championId]?.name ?? ""
                if !champSearch.isEmpty && !cName.localizedCaseInsensitiveContains(champSearch) { return nil }
                let ms = grouped[stat.championId] ?? []
                let firsts = ms.filter { resolvedPlacement($0) == 1 }.count
                let top4s = ms.filter { isTop4($0) }.count
                let avgP = ms.isEmpty ? 4.5 : Double(ms.map { resolvedPlacement($0) }.reduce(0, +)) / Double(ms.count)
                return ArenaChampionRow(stat: stat, firstPlaces: firsts, top4Count: top4s, avgPlacement: avgP)
            }.sorted { lhs, rhs in
                switch champSort {
                case .games: return lhs.stat.games != rhs.stat.games ? lhs.stat.games > rhs.stat.games : lhs.top4Rate > rhs.top4Rate
                case .top4Rate: return abs(lhs.top4Rate - rhs.top4Rate) > 0.05 ? lhs.top4Rate > rhs.top4Rate : lhs.stat.games > rhs.stat.games
                case .firstRate: return abs(lhs.firstRate - rhs.firstRate) > 0.05 ? lhs.firstRate > rhs.firstRate : lhs.firstPlaces > rhs.firstPlaces
                case .avgPlace: return abs(lhs.avgPlacement - rhs.avgPlacement) > 0.01 ? lhs.avgPlacement < rhs.avgPlacement : lhs.stat.games > rhs.stat.games
                case .kda: return lhs.stat.kda > rhs.stat.kda
                case .avgDamage: return lhs.stat.avgDamage > rhs.stat.avgDamage
                }
            }
        }

        return ArchivePage(spacing: 16) {
            FilterLine(hint: "Search champions", search: $champSearch) {
                SkinTabs(ChampSortKey.allCases, selection: $champSort, padding: 9, folds: true) { $0.rawValue }
                minGamesStrip($champMinGames)
            }
            if rows.isEmpty {
                NothingFound(title: "No such champion", hint: "Ask for fewer games or clear the search.", action: ("Show every champion", { champSearch = ""; champMinGames = 1 }))
            } else {
                if champSearch.isEmpty {
                    ChampWall(width: 170) {
                        ForEach(Array(rows.prefix(6).enumerated()), id: \.element.id) { i, row in
                            ChampCard(champion: appState.staticData.championsById[row.stat.championId], top: String(format: "Place %.1f", row.avgPlacement), name: appState.championName(row.stat.championId), note: "\(row.stat.games) games, \(half) in \(Int(row.top4Rate.rounded()))%", color: row.top4Rate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: row.stat.championId) { open(row.stat.championId) }
                        }
                    }
                }
                ListSheet {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                        ListRow(
                            place: i + 1, face: .champion(appState.staticData.championsById[row.stat.championId], nil), title: appState.championName(row.stat.championId),
                            tags: row.firstPlaces > 0 ? [(row.firstPlaces == 1 ? "1 first place" : "\(row.firstPlaces) first places", AppTheme.gold)] : [],
                            note: "\(row.stat.games) \(row.stat.games == 1 ? "game" : "games")",
                            cells: [
                                RowCell(String(format: "%.2f", row.avgPlacement), "average place", row.top4Rate >= 50 ? AppTheme.win : AppTheme.loss, width: 96), RowCell(String(format: "%.0f%%", row.top4Rate), "in the \(half)", width: 84),
                                RowCell(String(format: "%.1f / %.1f / %.1f", row.stat.avgKills, row.stat.avgDeaths, row.stat.avgAssists), String(format: "%.2f KDA", row.stat.kda), width: 132), RowCell(Int(row.stat.avgDamage).formatted(), "damage", width: 78)
                            ],
                            isOpen: deepDiveChampionId == row.stat.championId, action: { open(row.stat.championId) }
                        ) { ChampionNotes(championId: row.stat.championId, matches: allArenaMatches) }
                    }
                }
            }
        }
    }

    private func open(_ id: Int) {
        withAnimation(AppTheme.skin.arrive) { deepDiveChampionId = deepDiveChampionId == id ? nil : id }
    }

    // MARK: - 3) BY AUGMENT

    private var byAugmentSubTab: some View {
        let augKey = AugFilterKey(
            matchFP: MatchFingerprint(allArenaMatches),
            search: augSearch,
            sort: augSort,
            minGames: augMinGames,
            rarity: augRarityFilter,
            augCount: appState.staticData.augmentsById.count
        )
        let rows = augRowsCache.get(for: augKey) {
            let baseStats = MatchArchiveService.aggregateByAugment(allArenaMatches)
            var augMatchesMap: [Int: [ArchivedMatch]] = [:]
            for m in allArenaMatches {
                for aid in Set(m.augmentIds) {
                    augMatchesMap[aid, default: []].append(m)
                }
            }

            return baseStats.compactMap { stat in
                guard stat.games >= augMinGames else { return nil }
                let info = appState.staticData.augmentsById[stat.augmentId]
                if let r = augRarityFilter, info?.rarity != r { return nil }
                if !augSearch.isEmpty && !augmentName(stat.augmentId).localizedCaseInsensitiveContains(augSearch) { return nil }
                let ms = augMatchesMap[stat.augmentId] ?? []
                let firsts = ms.filter { resolvedPlacement($0) == 1 }.count
                let top4s = ms.filter { isTop4($0) }.count
                let avgP = ms.isEmpty ? 4.5 : Double(ms.map { resolvedPlacement($0) }.reduce(0, +)) / Double(ms.count)
                return ArenaAugmentRow(stat: stat, firstPlaces: firsts, top4Count: top4s, avgPlacement: avgP)
            }.sorted { lhs, rhs in
                switch augSort {
                case .games: return lhs.stat.games != rhs.stat.games ? lhs.stat.games > rhs.stat.games : lhs.top4Rate > rhs.top4Rate
                case .top4Rate: return abs(lhs.top4Rate - rhs.top4Rate) > 0.05 ? lhs.top4Rate > rhs.top4Rate : lhs.stat.games > rhs.stat.games
                case .avgPlace: return lhs.avgPlacement < rhs.avgPlacement
                case .avgDamage: return lhs.stat.avgDamage > rhs.stat.avgDamage
                case .avgKDA: return lhs.stat.avgKDA > rhs.stat.avgKDA
                }
            }
        }

        return ArchivePage(spacing: 16) {
            FilterLine(hint: "Search augments", search: $augSearch) {
                SkinTabs(AugSortKey.allCases, selection: $augSort, padding: 9, folds: true) { $0.rawValue }
                rarityStrip($augRarityFilter)
                minGamesStrip($augMinGames)
            }
            if rows.isEmpty {
                NothingFound(title: "No such augment", hint: "Ask for fewer games or clear the search.", action: ("Show every augment", { augSearch = ""; augMinGames = 1; augRarityFilter = nil }))
            } else {
                ListSheet {
                    ForEach(rows) { row in
                        let info = appState.staticData.augmentsById[row.stat.augmentId]
                        ListRow(
                            face: .badge(info?.iconURL, SkinBadgeColor.fill(info?.rarity)), title: augmentName(row.stat.augmentId),
                            tags: info.map { [($0.rarity.rawValue, AppTheme.color(for: $0.rarity))] } ?? [], note: info?.description ?? "",
                            cells: [
                                RowCell(String(format: "%.2f", row.avgPlacement), "average place", row.top4Rate >= 50 ? AppTheme.win : AppTheme.loss, width: 96), RowCell(String(format: "%.0f%%", row.top4Rate), "\(row.top4Count) of \(row.stat.games)", width: 72),
                                RowCell("\(row.firstPlaces)", "first", row.firstPlaces > 0 ? AppTheme.gold : AppTheme.inkPrimary, width: 48), RowCell(Int(row.stat.avgDamage).formatted(), "damage", width: 78)
                            ],
                            faces: Array(row.stat.topChampionIds.prefix(3))
                        )
                    }
                }
            }
        }
    }

    // MARK: - 4) 2-AUGMENT COMBOS

    private var combosSubTab: some View {
        let comboKey = ComboFilterKey(
            matchFP: MatchFingerprint(allArenaMatches),
            search: comboSearch,
            augCount: appState.staticData.augmentsById.count
        )
        let filtered = combosCache.get(for: comboKey) {
            let allCombos = MatchArchiveService.aggregateAugmentCombos(allArenaMatches, minGames: 1)
            let twoPlus = allCombos.filter { $0.games >= 2 }
            let baseCombos = twoPlus.isEmpty ? allCombos : twoPlus
            return baseCombos.filter { c in
                if comboSearch.isEmpty { return true }
                return augmentName(c.augA).localizedCaseInsensitiveContains(comboSearch)
                    || augmentName(c.augB).localizedCaseInsensitiveContains(comboSearch)
            }
        }

        return ArchivePage(spacing: 16) {
            FilterLine(hint: "Search augments", search: $comboSearch, title: "Augments you had together") { EmptyView() }
            if filtered.isEmpty {
                NothingFound(title: "No pairs yet", hint: "Pairs appear once you have played with the same two augments.", action: comboSearch.isEmpty ? nil : ("Show every pair", { comboSearch = "" }))
            } else {
                EvenGrid(minimum: 330, spacing: 14) {
                    ForEach(Array(filtered.prefix(6).enumerated()), id: \.element.id) { i, pair in
                        AugmentPairCard(first: pair.augA, second: pair.augB, winRate: pair.winRate, note: "\(half) in \(pair.wins) of \(pair.games)", champions: Array(pair.topChampionIds.prefix(4)), isLit: i == 0)
                    }
                }
                if filtered.count > 6 {
                    ListSheet {
                        ForEach(filtered.dropFirst(6).prefix(60)) { pair in
                            AugmentPairRow(first: pair.augA, second: pair.augB, champions: Array(pair.topChampionIds.prefix(3)), cells: [RowCell(String(format: "%.0f%%", pair.winRate), half, pair.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 64), RowCell("\(pair.games)", pair.games == 1 ? "game" : "games", width: 56)])
                        }
                    }
                }
            }
        }
    }

    // MARK: - 5) DUO & RIVALS (Arena Duo Partners + Toughest Enemy Champions + Session Tilt)

    private var duoAndRivalsSubTab: some View {
        let data = duoRivalsCache.get(for: MatchFingerprint(allArenaMatches)) {
            let duos = MatchArchiveService.aggregateArenaDuos(allArenaMatches)
            let kryptonite = MatchArchiveService.aggregateEnemyChampions(allArenaMatches)
                .filter { $0.games >= 2 }
                .sorted { $0.winRate < $1.winRate }
            let tilt = MatchArchiveService.computeSessionTiltMetrics(allArenaMatches)
            return DuoRivalsCacheData(duos: duos, kryptonite: kryptonite, tilt: tilt)
        }
        let duos = data.duos
        let kryptonite = data.kryptonite
        let tilt = data.tilt

        return ArchivePage {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Who you fight beside", size: 18)
                if duos.isEmpty { NothingFound(title: "Nobody here yet", hint: "Partners appear once you have played Arena with the same person.", action: nil) } else { ArenaPartners(duos: Array(duos.prefix(40)), half: half) }
            }
            if tilt.totalSessions > 1 {
                let bars: [(id: String, label: String, games: Int, rate: Double)] = [("first", "First game", tilt.warmUpGames, tilt.warmUpWR), ("early", "Games 1 to 3", tilt.earlySessionGames, tilt.earlySessionWR), ("late", "Game 4 on", tilt.lateSessionGames, tilt.lateSessionWR), ("losses", "After 2 low places", tilt.postTwoLossGames, tilt.postTwoLossWR)].filter { $0.games > 0 }
                let peak = bars.max { $0.rate < $1.rate }?.id
                VStack(alignment: .leading, spacing: 14) {
                    SkinHeading("\(AppTheme.sentenceCase(half)) within an evening")
                    ColumnChart(bars: bars.map { ColumnChart.Bar(id: $0.id, label: $0.label, note: "\($0.games) games", value: $0.rate, text: String(format: "%.0f%%", $0.rate), color: $0.rate >= 50 ? AppTheme.win : AppTheme.loss, isPeak: $0.id == peak) })
                }
                .padding(18)
                .skinPlate(AppTheme.panel)
            }
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Champions you lose to", size: 18)
                OpponentList(opponents: Array(kryptonite.prefix(30))) {}
            }
        }
    }

    // MARK: - Shared UI Helpers

    private func minGamesStrip(_ binding: Binding<Int>) -> some View {
        SkinTabs([1, 2, 3, 5], selection: binding, padding: 8, folds: true) { $0 == 1 ? "Any number" : "\($0)+ games" }
    }

    private func rarityStrip(_ binding: Binding<AugmentRarity?>) -> some View {
        SkinTabs([nil, AugmentRarity.prismatic, .gold, .silver], selection: binding, padding: 9, folds: true) { $0?.rawValue ?? "All rarities" }
    }

}

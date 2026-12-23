import SwiftUI

// MARK: - Summoner's Rift Hub, Live 5v5 Role Cockpit & SR Champ Select

public struct SummonersRiftHubView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedRoleFilter: String = "ALL"


    private struct HubOverviewCache {
        let overview: RiftOverviewMetrics
        let todayGames: Int
        let todayWins: Int
    }
    private struct HubDashKey: Equatable {
        let matchFP: MatchFingerprint
        let role: String
        let champCount: Int
    }
    private struct HubDashCache {
        let roleStats: [RiftRoleStat]
        let topChamps: [ChampionArchiveStat]
    }
    @State private var hubOverviewCache = ArchiveViewCacheBox<MatchFingerprint, HubOverviewCache>()
    @State private var hubDashCache = ArchiveViewCacheBox<HubDashKey, HubDashCache>()

    public init() {}

    private var srMatches: [ArchivedMatch] {
        appState.activeArchiveMatches.filter(\.isSummonersRift)
    }

    private func cachedHubOverview() -> HubOverviewCache {
        let fp = MatchFingerprint(srMatches)
        return hubOverviewCache.get(for: fp) {
            let overview = MatchArchiveService.computeRiftOverviewMetrics(srMatches)
            let todayStart = Calendar.current.startOfDay(for: Date())
            let today = srMatches.filter { $0.playedAt >= todayStart }
            return HubOverviewCache(
                overview: overview,
                todayGames: today.count,
                todayWins: today.filter(\.win).count
            )
        }
    }

    public var body: some View {
        Group {
            if let session = appState.champSelectSession {
                SelectPage(session: session) { riftLanes(session) }
            } else if let liveGame = appState.liveGameSession {
                LivePage(game: liveGame) { LiveMatchOpggCard(liveGame: liveGame) }
            } else {
                HubPage {
                    SyncLine(title: "Your season on the Rift")
                    rankedAndSessionStrip
                    riftDashboardBody
                }
            }
        }
        .skinGround()
    }

    private var rankedAndSessionStrip: some View {
        let overview = cachedHubOverview().overview, solo = appState.localRankedStats?.soloDuo, flex = appState.localRankedStats?.flex, isKnown = overview.totalGames > 0
        return FigureStrip(minimum: 200) {
            FigureCell(label: "Ranked solo", value: solo?.title ?? "Unranked", note: solo?.record ?? "Open the League client")
            FigureCell(label: "Ranked flex", value: flex?.title ?? "Unranked", note: flex?.record ?? "No flex games")
            FigureCell(label: "Minions a minute", value: isKnown ? String(format: "%.1f", overview.avgCSPerMin) : "Not yet", note: isKnown ? "\(overview.avgDamage.formatted()) damage a game" : "Fetch your matches to see it")
            FigureCell(label: "Vision a minute", value: isKnown ? String(format: "%.1f", overview.avgVisionPerMin) : "Not yet", note: isKnown ? "Mostly \(RiftLane.title(overview.primaryRole).lowercased())" : "Fetch your matches to see it")
        }
    }

    /// The five lanes with what the patch and your own games say about each pick.
    private func riftLanes(_ session: ChampSelectSession) -> some View {
        let personal = Dictionary(uniqueKeysWithValues: MatchArchiveService.aggregateByChampion(srMatches).map { ($0.championId, $0) })
        return VStack(alignment: .leading, spacing: 12) {
            SkinHeading("Your team", size: 17)
            EvenGrid(minimum: 200, spacing: 12) {
                ForEach(Array(session.myTeam.enumerated()), id: \.offset) { idx, member in
                    let champ = appState.staticData.championsById[member.championId], stat = personal[member.championId]
                    let isMe = member.cellId == session.localPlayerCellId
                    let lane = ["Top", "Jungle", "Mid", "Bottom", "Support"][idx % 5]
                    let meta = appState.opggRankedEntries.first { $0.championId == member.championId }
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 11) {
                            ChampionAvatarView(champion: champ, size: 50, borderColor: isMe ? AppTheme.accent : nil)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isMe ? "\(lane), you" : lane).font(AppTheme.font(13, .semibold)).foregroundStyle(isMe ? AppTheme.accent : AppTheme.inkSecondary)
                                Text(champ?.name ?? "Still choosing").font(AppTheme.title(19)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
                            }
                        }
                        if let meta { Text(String(format: "%@ in the %@ role, %.1f%% wins", meta.tierLabel, meta.position.lowercased(), meta.winRate * 100)).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(2) }
                        if let stat, isMe {
                            Text(String(format: "You win %.0f%% over %d games, %.2f KDA", stat.winRate, stat.games, stat.kda)).font(AppTheme.font(13, .semibold)).foregroundStyle(stat.winRate >= 50 ? AppTheme.win : AppTheme.loss).lineLimit(2)
                        } else if isMe, let mastery = appState.championMasteryById[member.championId] {
                            Text("Mastery \(mastery.level), \(mastery.points.formatted()) points").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .skinPlate(AppTheme.panel, isMe ? AppTheme.accent : .clear)
                }
            }
        }
    }

    private var riftDashboardBody: some View {
        let dashKey = HubDashKey(
            matchFP: MatchFingerprint(srMatches),
            role: selectedRoleFilter,
            champCount: appState.staticData.championsById.count
        )
        let dash = hubDashCache.get(for: dashKey) {
            let roleStats = MatchArchiveService.aggregateByRiftRole(srMatches)
            let filteredByRole = selectedRoleFilter == "ALL" ? srMatches : srMatches.filter { $0.normalizedRole == selectedRoleFilter }
            let topChamps = Array(MatchArchiveService.aggregateByChampion(filteredByRole).sorted { $0.games > $1.games }.prefix(8))
            return HubDashCache(roleStats: roleStats, topChamps: topChamps)
        }
        return VStack(alignment: .leading, spacing: 26) {
            if dash.roleStats.isEmpty {
                NothingFound(title: "No Rift matches yet", hint: "Open the League client and fetch your ranked, normal and flex games.")
            } else {
                RiftLanes(stats: dash.roleStats, champions: dash.topChamps, lane: $selectedRoleFilter)
            }
        }
    }
}

/// The map on the left, the picked lane and its champions on the right.
struct RiftLanes: View {
    let stats: [RiftRoleStat]
    /// Your most played champions on the picked lane.
    let champions: [ChampionArchiveStat]
    @Binding var lane: String
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        let stat = stats.first { $0.role == lane }
        VStack(alignment: .leading, spacing: 12) {
            SkinHeading("Lane by lane", size: 18)
            if pageWidth > 900 {
                HStack(alignment: .top, spacing: 26) {
                    RiftMap(stats: stats, lane: $lane).frame(width: min(470, pageWidth * 0.36))
                    detail(stat)
                }
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    RiftMap(stats: stats, lane: $lane).frame(maxWidth: 440).frame(maxWidth: .infinity)
                    detail(stat)
                }
            }
        }
    }

    private func detail(_ stat: RiftRoleStat?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(RiftLane.title(lane)).font(AppTheme.title(32)).foregroundStyle(AppTheme.inkPrimary)
                if let stat { Text(String(format: "%.1f%% won in %d games", stat.winRate, stat.games)).font(AppTheme.font(16, .semibold)).foregroundStyle(stat.winRate >= 50 ? AppTheme.win : AppTheme.loss) } else { Text("Press a lane on the map").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
                Spacer(minLength: 0)
                if lane != "ALL" { Button("All lanes") { withAnimation(AppTheme.skin.select) { lane = "ALL" } }.buttonStyle(EditorialOutlineButtonStyle()) }
            }
            if let stat {
                FigureStrip(minimum: 118) {
                    FigureCell(label: "KDA", value: String(format: "%.2f", stat.avgKDA), size: 22)
                    FigureCell(label: "Minions a minute", value: String(format: "%.1f", stat.avgCSPerMin), size: 22)
                    FigureCell(label: "Vision score", value: String(format: "%.0f", stat.avgVision), size: 22)
                    FigureCell(label: "Damage", value: stat.avgDamage.formatted(), size: 22)
                }
            }
            if champions.isEmpty { Text("No champion on this lane yet.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
            ChampWall(width: 150) {
                ForEach(Array(champions.prefix(4).enumerated()), id: \.element.id) { i, stat in
                    ChampCard(champion: app.staticData.championsById[stat.championId], top: String(format: "%.0f%% won", stat.winRate), name: app.championName(stat.championId), note: "\(stat.games) games, \(String(format: "%.1f", stat.kda)) KDA", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: stat.championId) { app.openMetaChampionDetail(stat.championId) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - Every match on the Rift

public struct SummonersRiftArchiveView: View {
    public enum SubTab: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case byRole = "Roles"
        case byChampion = "Champions"
        case social = "People"
        case insights = "Playstyle"
        public var id: String { rawValue }
    }

    public enum QueueFilter: String, CaseIterable, Identifiable {
        case all = "All queues"
        case ranked = "Ranked"
        case solo = "Solo"
        case flex = "Flex"
        public var id: String { rawValue }
    }

    public enum ResultFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case wins = "Won"
        case losses = "Lost"
        public var id: String { rawValue }
    }

    public enum MatchSortKey: String, CaseIterable, Identifiable {
        case newest = "Newest"
        case damage = "Damage"
        case csPerMin = "Minions"
        case vision = "Vision"
        case kills = "Kills"
        public var id: String { rawValue }
    }

    public enum ChampSortKey: String, CaseIterable, Identifiable {
        case games = "Games"
        case winRate = "Win rate"
        case kda = "KDA"
        case csPerMin = "Minions"
        case avgDamage = "Damage"
        case dpm = "Damage a minute"
        public var id: String { rawValue }
    }

    public enum SocialMode: String, CaseIterable, Identifiable {
        case friends = "Teammates"
        case kryptonite = "Champions you lose to"
        public var id: String { rawValue }
    }

    private struct RiftChampionRow: Identifiable {
        let stat: ChampionArchiveStat
        let avgCSPerMin: Double
        let avgVision: Double
        var id: Int { stat.championId }
    }

    @Environment(AppState.self) private var appState
    @State private var selectedSubTab: SubTab = .overview
    @State private var queueFilter: QueueFilter = .all
    @State private var roleFilter: String = "ALL"

    // Overview filters
    @State private var resultFilter: ResultFilter = .all
    @State private var matchSort: MatchSortKey = .newest
    @State private var matchSearch: String = ""
    @State private var visibleMatchCount: Int = 60

    // By Champion filters
    @State private var champSearch: String = ""
    @State private var champSort: ChampSortKey = .games
    @State private var champMinGames: Int = 1
    @State private var deepDiveChampionId: Int? = nil

    // Social filters
    @State private var socialMode: SocialMode = .friends
    @State private var friendsOnly: Bool = false
    @State private var socialMinGames: Int = 2
    @State private var socialSearch: String = ""


    private struct OverviewDerived {
        let riftMetrics: RiftOverviewMetrics
        let general: ArchiveOverviewMetrics
        let bestCSMatch: ArchivedMatch?
        let bestVisionMatch: ArchivedMatch?
    }
    private struct OverviewFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let resultFilter: ResultFilter
        let matchSort: MatchSortKey
        let matchSearch: String
    }
    private struct RoleMatrixKey: Equatable {
        let matchFP: MatchFingerprint
        let queueFilter: QueueFilter
        let champCount: Int
    }
    private struct RoleMatrixEntry: Identifiable {
        let roleStat: RiftRoleStat
        let topChamps: [ChampionArchiveStat]
        var id: String { roleStat.id }
    }
    private struct ChampFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let search: String
        let sort: ChampSortKey
        let minGames: Int
        let champCount: Int
    }
    private struct SocialFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let friendsCount: Int
        let friendsOnly: Bool
        let minGames: Int
        let search: String
        let champCount: Int
    }
    private struct SocialCacheData {
        let teammates: [TeammateArchiveStat]
        let kryptonite: [EnemyChampionStat]
    }
    @State private var overviewDerivedCache = ArchiveViewCacheBox<MatchFingerprint, OverviewDerived>()
    @State private var filteredMatchesCache = ArchiveViewCacheBox<OverviewFilterKey, [ArchivedMatch]>()
    @State private var roleMatrixCache = ArchiveViewCacheBox<RoleMatrixKey, [RoleMatrixEntry]>()
    @State private var champRowsCache = ArchiveViewCacheBox<ChampFilterKey, [RiftChampionRow]>()
    @State private var socialCache = ArchiveViewCacheBox<SocialFilterKey, SocialCacheData>()

    public init() {}

    private var baseRiftMatches: [ArchivedMatch] {
        appState.activeArchiveMatches.filter(\.isSummonersRift).filter { m in
            switch queueFilter {
            case .all: break
            case .ranked: if m.queueId != 420 && m.queueId != 440 { return false }
            case .solo: if m.queueId != 420 { return false }
            case .flex: if m.queueId != 440 { return false }
            }
            if roleFilter != "ALL" && m.normalizedRole != roleFilter { return false }
            return true
        }
    }

    private func filterFingerprint(_ matches: [ArchivedMatch], extra: Int = 0) -> MatchFingerprint {
        MatchFingerprint(matches, extra: extra + queueFilter.hashValue ^ roleFilter.hashValue)
    }

    public var body: some View {
        ArchivePages(tabs: SubTab.allCases, tab: $selectedSubTab, title: { $0.rawValue }) {
            SkinTabs(QueueFilter.allCases, selection: $queueFilter, padding: 9, folds: true) { $0.rawValue }
            SkinTabs(RiftLane.all, selection: $roleFilter, padding: 9, folds: true) { RiftLane.short($0) }
        } page: {
            if appState.activeArchiveMatches.filter(\.isSummonersRift).isEmpty {
                EmptyStage(
                    appState.isInspectingOtherPlayer ? "No Rift matches for \(appState.inspectedPlayerReport?.summoner.riotIdDisplay ?? "this player")" : "No Rift matches yet",
                    message: appState.isInspectingOtherPlayer ? "Their recent history has no game on Summoner's Rift." : "Start the League client and fetch your matches. Your ranked, flex and normal games land here."
                ) { FetchButton() }
            } else if baseRiftMatches.isEmpty {
                EmptyStage("No such game", message: "You have no game in this queue on this lane.") {
                    Button("Show every game") { queueFilter = .all; roleFilter = "ALL" }.buttonStyle(EditorialPrimaryButtonStyle())
                }
            } else {
                switch selectedSubTab {
                case .overview: overviewSubTab
                case .byRole: byRoleSubTab
                case .byChampion: byChampionSubTab
                case .social: socialSubTab
                case .insights: PlaystyleDNAView(matches: baseRiftMatches)
                }
            }
        }
    }

    // MARK: Overview

    private var overviewSubTab: some View {
        let baseFP = filterFingerprint(baseRiftMatches)
        let derived = overviewDerivedCache.get(for: baseFP) {
            OverviewDerived(
                riftMetrics: MatchArchiveService.computeRiftOverviewMetrics(baseRiftMatches),
                general: MatchArchiveService.computeOverviewMetrics(baseRiftMatches),
                bestCSMatch: baseRiftMatches.max(by: { $0.csPerMinute < $1.csPerMinute }),
                bestVisionMatch: baseRiftMatches.max(by: { $0.visionScore < $1.visionScore })
            )
        }
        let riftMetrics = derived.riftMetrics
        let general = derived.general
        let bestCSMatch = derived.bestCSMatch
        let bestVisionMatch = derived.bestVisionMatch

        let filterKey = OverviewFilterKey(
            matchFP: baseFP,
            resultFilter: resultFilter,
            matchSort: matchSort,
            matchSearch: matchSearch
        )
        let filteredMatches = filteredMatchesCache.get(for: filterKey) {
            baseRiftMatches.filter { m in
                switch resultFilter {
                case .all: break
                case .wins: if !m.win { return false }
                case .losses: if m.win { return false }
                }
                if !matchSearch.isEmpty {
                    let cName = appState.staticData.championsById[m.championId]?.name ?? ""
                    if !cName.localizedCaseInsensitiveContains(matchSearch)
                        && !m.queueDisplayName.localizedCaseInsensitiveContains(matchSearch)
                        && !m.normalizedRole.localizedCaseInsensitiveContains(matchSearch) {
                        return false
                    }
                }
                return true
            }.sorted { lhs, rhs in
                switch matchSort {
                case .newest: return lhs.playedAt > rhs.playedAt
                case .damage: return lhs.damageToChampions > rhs.damageToChampions
                case .csPerMin: return lhs.csPerMinute > rhs.csPerMinute
                case .vision: return lhs.visionScore > rhs.visionScore
                case .kills: return lhs.kills > rhs.kills
                }
            }
        }

        return ArchivePage {
            FigureStrip {
                FigureCell(label: "Matches", value: riftMetrics.totalGames.formatted(), note: "\(riftMetrics.wins) won, \(riftMetrics.losses) lost")
                FigureCell(label: "Win rate", value: String(format: "%.1f%%", riftMetrics.winRate), note: "Mostly \(RiftLane.title(riftMetrics.primaryRole).lowercased())", color: riftMetrics.winRate >= 50 ? AppTheme.win : AppTheme.loss)
                FigureCell(label: "KDA", value: String(format: "%.2f", riftMetrics.avgKDA), note: String(format: "%.1f deaths a game", general.avgDeaths))
                FigureCell(label: "Minions a minute", value: String(format: "%.1f", riftMetrics.avgCSPerMin), note: bestCSMatch.map { String(format: "Best %.1f", $0.csPerMinute) } ?? "")
                FigureCell(label: "Vision a minute", value: String(format: "%.2f", riftMetrics.avgVisionPerMin), note: bestVisionMatch.map { "Best score \($0.visionScore)" } ?? "")
                FigureCell(label: "Damage a game", value: riftMetrics.avgDamage.formatted(), note: "\(general.avgDPM.formatted()) a minute")
            }
            EvenGrid(minimum: 390, spacing: 18) {
                FormStrip(title: "Your last 20 games", matches: baseRiftMatches)
                TrendChart(title: "Minions a minute", unit: "a minute", points: baseRiftMatches.sorted { $0.playedAt < $1.playedAt }.suffix(30).map { m in
                    TrendChart.Point(id: "\(m.gameId)", value: m.csPerMinute * 10, isWin: m.win, name: appState.championName(m.championId), note: String(format: "%.1f a minute, %d/%d/%d", m.csPerMinute, m.kills, m.deaths, m.assists))
                }, summary: String(format: "%.1f on average", riftMetrics.avgCSPerMin))
            }
            RecordWall(records: records(general, bestCSMatch, bestVisionMatch)) { champion in
                withAnimation(AppTheme.skin.arrive) { champSearch = appState.championName(champion); deepDiveChampionId = champion; selectedSubTab = .byChampion }
            }
            MatchDeck(matches: baseRiftMatches)
            VStack(alignment: .leading, spacing: 12) {
                FilterLine(hint: "Champion, lane or queue", search: $matchSearch, title: "Every match") {
                    SkinTabs(ResultFilter.allCases, selection: $resultFilter, padding: 9) { $0.rawValue }
                    SkinTabs(MatchSortKey.allCases, selection: $matchSort, padding: 9, folds: true) { $0.rawValue }
                }
                MatchLedger(matches: filteredMatches, shown: $visibleMatchCount) { resultFilter = .all; matchSearch = "" }
            }
        }
    }

    private func records(_ m: ArchiveOverviewMetrics, _ minions: ArchivedMatch?, _ vision: ArchivedMatch?) -> [RecordWall.Record] {
        var list = RecordWall.common(m)
        if let minions, minions.cs > 0 { list.insert(.init(title: "Most minions", value: "\(minions.cs)", champion: minions.championId), at: min(2, list.count)) }
        if let vision, vision.visionScore > 0 { list.append(.init(title: "Saw the most", value: "\(vision.visionScore) vision", champion: vision.championId)) }
        if let r = m.longestGameSeconds { list.append(.init(title: "Longest game", value: String(format: "%d:%02d", r.seconds / 60, r.seconds % 60), champion: r.championId)) }
        return list
    }

    // MARK: Lanes

    private var byRoleSubTab: some View {
        let allSR = appState.activeArchiveMatches.filter(\.isSummonersRift)
        let roleKey = RoleMatrixKey(
            matchFP: MatchFingerprint(allSR),
            queueFilter: queueFilter,
            champCount: appState.staticData.championsById.count
        )
        let entries = roleMatrixCache.get(for: roleKey) {
            let allQueueMatches = allSR.filter { m in
                switch queueFilter {
                case .all: return true
                case .ranked: return m.queueId == 420 || m.queueId == 440
                case .solo: return m.queueId == 420
                case .flex: return m.queueId == 440
                }
            }
            let roleStats = MatchArchiveService.aggregateByRiftRole(allQueueMatches)
            return roleStats.map { rs in
                let laneMatches = allQueueMatches.filter { $0.normalizedRole == rs.role }
                let topLaneChamps = Array(MatchArchiveService.aggregateByChampion(laneMatches).sorted { $0.games > $1.games }.prefix(4))
                return RoleMatrixEntry(roleStat: rs, topChamps: topLaneChamps)
            }
        }

        let picked = entries.first { $0.roleStat.role == roleFilter }
        return ArchivePage {
            RiftLanes(stats: entries.map(\.roleStat), champions: picked?.topChamps ?? Array(MatchArchiveService.aggregateByChampion(baseRiftMatches).sorted { $0.games > $1.games }.prefix(6)), lane: $roleFilter)
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("All five side by side", size: 18)
                ListSheet {
                    ForEach(entries) { entry in
                        let rs = entry.roleStat
                        ListRow(
                            title: RiftLane.title(rs.role), note: "\(rs.games) \(rs.games == 1 ? "game" : "games"), \(rs.wins) won",
                            cells: [
                                RowCell(String(format: "%.1f%%", rs.winRate), "won", rs.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 76), RowCell(String(format: "%.2f", rs.avgKDA), "KDA", width: 62),
                                RowCell(String(format: "%.1f", rs.avgCSPerMin), "minions a minute", width: 116), RowCell(String(format: "%.0f", rs.avgVision), "vision", width: 62), RowCell(rs.avgDamage.formatted(), "damage", width: 78)
                            ],
                            faces: entry.topChamps.map(\.championId), mark: rs.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: rs.role == roleFilter
                        ) { withAnimation(AppTheme.skin.select) { roleFilter = roleFilter == rs.role ? "ALL" : rs.role } }
                    }
                }
            }
        }
    }

    // MARK: Champions

    private var byChampionSubTab: some View {
        let champKey = ChampFilterKey(
            matchFP: filterFingerprint(baseRiftMatches),
            search: champSearch,
            sort: champSort,
            minGames: champMinGames,
            champCount: appState.staticData.championsById.count
        )
        let rows = champRowsCache.get(for: champKey) {
            let baseStats = MatchArchiveService.aggregateByChampion(baseRiftMatches)
            let grouped = Dictionary(grouping: baseRiftMatches, by: \.championId)

            return baseStats.compactMap { stat in
                guard stat.games >= champMinGames else { return nil }
                let name = appState.staticData.championsById[stat.championId]?.name ?? ""
                if !champSearch.isEmpty && !name.localizedCaseInsensitiveContains(champSearch) { return nil }
                let ms = grouped[stat.championId] ?? []
                let avgCS = ms.isEmpty ? 0 : ms.map(\.csPerMinute).reduce(0, +) / Double(ms.count)
                let avgVis = ms.isEmpty ? 0 : Double(ms.map(\.visionScore).reduce(0, +)) / Double(ms.count)
                return RiftChampionRow(stat: stat, avgCSPerMin: avgCS, avgVision: avgVis)
            }.sorted { lhs, rhs in
                switch champSort {
                case .games: return lhs.stat.games != rhs.stat.games ? lhs.stat.games > rhs.stat.games : lhs.stat.winRate > rhs.stat.winRate
                case .winRate: return abs(lhs.stat.winRate - rhs.stat.winRate) > 0.05 ? lhs.stat.winRate > rhs.stat.winRate : lhs.stat.games > rhs.stat.games
                case .kda: return lhs.stat.kda > rhs.stat.kda
                case .csPerMin: return lhs.avgCSPerMin > rhs.avgCSPerMin
                case .avgDamage: return lhs.stat.avgDamage > rhs.stat.avgDamage
                case .dpm: return lhs.stat.avgDPM > rhs.stat.avgDPM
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
                            ChampCard(champion: appState.staticData.championsById[row.stat.championId], top: String(format: "%.1f%%", row.stat.winRate), name: appState.championName(row.stat.championId), note: "\(row.stat.games) games, \(String(format: "%.1f", row.stat.kda)) KDA", color: row.stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: row.stat.championId) { open(row.stat.championId) }
                        }
                    }
                }
                ListSheet {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                        ListRow(
                            place: i + 1, face: .champion(appState.staticData.championsById[row.stat.championId], nil), title: appState.championName(row.stat.championId),
                            note: "\(row.stat.games) \(row.stat.games == 1 ? "game" : "games"), \(row.stat.wins) won",
                            cells: [
                                RowCell(String(format: "%.1f%%", row.stat.winRate), "won", row.stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 74), RowCell(String(format: "%.2f", row.stat.kda), "KDA", width: 60),
                                RowCell(String(format: "%.1f", row.avgCSPerMin), "minions a minute", width: 114), RowCell(String(format: "%.0f", row.avgVision), "vision", width: 58), RowCell(Int(row.stat.avgDamage).formatted(), "\(Int(row.stat.avgDPM).formatted()) a minute", width: 98)
                            ],
                            isOpen: deepDiveChampionId == row.stat.championId, action: { open(row.stat.championId) }
                        ) { ChampionNotes(championId: row.stat.championId, matches: baseRiftMatches) }
                    }
                }
            }
        }
    }

    private func open(_ id: Int) { withAnimation(AppTheme.skin.arrive) { deepDiveChampionId = deepDiveChampionId == id ? nil : id } }

    // MARK: People

    private var socialSubTab: some View {
        let friendsList = appState.isInspectingOtherPlayer ? [] : appState.friends
        let sKey = SocialFilterKey(
            matchFP: filterFingerprint(baseRiftMatches),
            friendsCount: friendsList.count,
            friendsOnly: friendsOnly,
            minGames: socialMinGames,
            search: socialSearch,
            champCount: appState.staticData.championsById.count
        )
        let cachedSocial = socialCache.get(for: sKey) {
            let teammates = MatchArchiveService.aggregateByTeammate(baseRiftMatches, friends: friendsList)
                .filter { tm in
                    if friendsOnly && !tm.isFriend { return false }
                    if tm.games < socialMinGames { return false }
                    if !socialSearch.isEmpty && !tm.displayName.localizedCaseInsensitiveContains(socialSearch) { return false }
                    return true
                }
                .sorted { $0.games != $1.games ? $0.games > $1.games : $0.winRate > $1.winRate }

            let kryptonite = MatchArchiveService.aggregateEnemyChampions(baseRiftMatches)
                .filter { enemy in
                    if enemy.games < socialMinGames { return false }
                    if !socialSearch.isEmpty {
                        let cName = appState.staticData.championsById[enemy.championId]?.name ?? ""
                        if !cName.localizedCaseInsensitiveContains(socialSearch) { return false }
                    }
                    return true
                }
                .sorted { $0.winRate < $1.winRate }

            return SocialCacheData(teammates: teammates, kryptonite: kryptonite)
        }
        let teammates = cachedSocial.teammates
        let kryptonite = cachedSocial.kryptonite

        return ArchivePage(spacing: 16) {
            FilterLine(hint: socialMode == .friends ? "Search names" : "Search champions", search: $socialSearch) {
                SkinTabs(SocialMode.allCases, selection: $socialMode, padding: 11) { $0.rawValue }
                minGamesStrip($socialMinGames)
                if socialMode == .friends { Toggle("Friends only", isOn: $friendsOnly).toggleStyle(SkinToggleStyle()).fixedSize() }
            }
            if socialMode == .friends { TeammateList(teammates: Array(teammates.prefix(60))) { socialSearch = ""; socialMinGames = 1; friendsOnly = false } } else { OpponentList(opponents: Array(kryptonite.prefix(60)), showsWall: socialSearch.isEmpty) { socialSearch = ""; socialMinGames = 1 } }
        }
    }

    private func minGamesStrip(_ binding: Binding<Int>) -> some View {
        SkinTabs([1, 2, 3, 5], selection: binding, padding: 8, folds: true) { $0 == 1 ? "Any number" : "\($0)+ games" }
    }
}

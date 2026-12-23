import SwiftUI

@MainActor
internal final class ArchiveViewCacheBox<Key: Equatable, Value> {
    private var cachedKey: Key?
    private var cachedValue: Value?

    func get(for key: Key, compute: () -> Value) -> Value {
        if let cachedKey, cachedKey == key, let cachedValue {
            return cachedValue
        }
        let val = compute()
        cachedKey = key
        cachedValue = val
        return val
    }
}

internal struct MatchFingerprint: Equatable {
    let count: Int
    let firstId: Int64
    let lastId: Int64
    let extra: Int

    init(_ matches: [ArchivedMatch], extra: Int = 0) {
        self.count = matches.count
        self.firstId = matches.first?.gameId ?? 0
        self.lastId = matches.last?.gameId ?? 0
        self.extra = extra
    }
}

public struct MayhemArchiveView: View {
    public enum SubTab: String, CaseIterable, Identifiable {
        case overview = "OVERVIEW"
        case ranked = "RANKED"
        case dna = "DNA"
        case combosMeta = "COMBOS & META"
        case byChampion = "BY CHAMPION"
        case byAugment = "BY AUGMENT"
        case byFriends = "DUO & KRYPTONITE"
        case benchLog = "BENCH LOG"
        public var id: String { rawValue }
        var title: String {
            switch self {
            case .overview: "Overview"
            case .ranked: "Ranked"
            case .dna: "Playstyle"
            case .combosMeta: "Combos"
            case .byChampion: "Champions"
            case .byAugment: "Augments"
            case .byFriends: "People"
            case .benchLog: "Bench log"
            }
        }
    }

    public enum SocialSubMode: String, CaseIterable, Identifiable {
        case friends = "Teammates"
        case kryptonite = "Champions you lose to"
        public var id: String { rawValue }
    }

    public enum FriendSortKey: String, CaseIterable, Identifiable {
        case games = "GAMES"
        case winRate = "WIN RATE"
        case avgKDA = "KDA"
        case name = "NAME"
        public var id: String { rawValue }
    }

    public enum MatchSortKey: String, CaseIterable, Identifiable {
        case newest = "NEWEST"
        case damage = "DAMAGE"
        case kills = "KILLS"
        case duration = "DURATION"
        public var id: String { rawValue }
    }

    public enum MatchResultFilter: String, CaseIterable, Identifiable {
        case all = "ALL"
        case wins = "WINS"
        case losses = "LOSSES"
        public var id: String { rawValue }
    }

    public enum ChampionSortKey: String, CaseIterable, Identifiable {
        case games = "GAMES"
        case winRate = "WIN RATE"
        case kda = "KDA"
        case avgDamage = "AVG DMG"
        case dpm = "DPM"
        case goldEff = "DMG/1K G"
        case tanked = "TANKED"
        case multikills = "PENTAS"
        public var id: String { rawValue }
    }

    public enum AugmentSortKey: String, CaseIterable, Identifiable {
        case games = "GAMES"
        case winRate = "WIN RATE"
        case avgDamage = "AVG DMG"
        case avgKDA = "AVG KDA"
        case name = "NAME"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent
    private var allMatches: [ArchivedMatch] { appState.activeArchiveMatches }

    @State private var selectedSubTab: SubTab = .overview
    @State private var mayhemOnly: Bool = true

    // Overview Match Filters
    @State private var matchSearch: String = ""
    @State private var matchSort: MatchSortKey = .newest
    @State private var matchResultFilter: MatchResultFilter = .all
    @State private var expandedMatchId: Int64? = nil
    @State private var visibleMatchCount: Int = 60

    // Cached derived analytics (avoids O(N) recomputation on hover/scroll/expand)
    private struct OverviewDerivedData {
        let metrics: ArchiveOverviewMetrics
        let sessions: [GamingSession]
        let bestChamp: ChampionArchiveStat?
        let bestAug: AugmentArchiveStat?
        let cursedAug: AugmentArchiveStat?
        let bestDuo: TeammateArchiveStat?
        let cursedDuo: TeammateArchiveStat?
        let kryptoniteChamp: EnemyChampionStat?
        let sparkPoints: [TrendChart.Point]
        let winsCount: Int
    }
    private struct OverviewDisplayKey: Equatable {
        let matchFP: MatchFingerprint
        let filter: MatchResultFilter
        let sort: MatchSortKey
        let search: String
    }
    private struct ChampFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let search: String
        let sort: ChampionSortKey
        let ascending: Bool
        let minGames: Int
    }
    private struct AugFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let search: String
        let sort: AugmentSortKey
        let ascending: Bool
        let minGames: Int
        let rarity: AugmentRarity?
    }
    private struct TeammateFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let friendsCount: Int
        let search: String
        let sort: FriendSortKey
        let ascending: Bool
        let minGames: Int
        let friendsOnly: Bool
    }
    private struct KryptoniteCacheData {
        let biggestKryptonite: EnemyChampionStat?
        let favMatchup: EnemyChampionStat?
        let rows: [EnemyChampionStat]
    }
    private struct KryptoniteFilterKey: Equatable {
        let matchFP: MatchFingerprint
        let search: String
        let sort: FriendSortKey
        let ascending: Bool
        let minGames: Int
    }

    @State private var overviewDerivedCache = ArchiveViewCacheBox<MatchFingerprint, OverviewDerivedData>()
    @State private var overviewMatchesCache = ArchiveViewCacheBox<OverviewDisplayKey, [ArchivedMatch]>()
    @State private var champStatsCache = ArchiveViewCacheBox<ChampFilterKey, [ChampionArchiveStat]>()
    @State private var augStatsCache = ArchiveViewCacheBox<AugFilterKey, [AugmentArchiveStat]>()
    @State private var teammateStatsCache = ArchiveViewCacheBox<TeammateFilterKey, [TeammateArchiveStat]>()
    @State private var kryptoniteCache = ArchiveViewCacheBox<KryptoniteFilterKey, KryptoniteCacheData>()

    // Champion Sort & Filter
    @State private var champSearch: String = ""
    @State private var champSort: ChampionSortKey = .games
    @State private var champSortAscending: Bool = false
    @State private var champMinGames: Int = 1
    @State private var selectedDeepDiveChampionId: Int? = nil

    // Augment Sort & Filter
    @State private var augSearch: String = ""
    @State private var augSort: AugmentSortKey = .games
    @State private var augSortAscending: Bool = false
    @State private var augMinGames: Int = 1
    @State private var augRarityFilter: AugmentRarity? = nil

    // Friends / Duo & Rivals Sort & Filter
    @State private var socialSubMode: SocialSubMode = .friends
    @State private var friendSearch: String = ""
    @State private var friendSort: FriendSortKey = .games
    @State private var friendSortAscending: Bool = false
    @State private var friendMinGames: Int = 2
    @State private var friendsOnlyFilter: Bool = false

    public init() {}

    private var filteredMatches: [ArchivedMatch] {
        let aramOnly = allMatches.filter(\.isAramMode)
        return mayhemOnly ? aramOnly.filter(\.isMayhem) : aramOnly
    }

    public var body: some View {
        ArchivePages(tabs: SubTab.allCases, tab: $selectedSubTab, title: { $0.title }) {
            mayhemToggle
        } page: {
            if filteredMatches.isEmpty {
                let other = appState.inspectedPlayerReport?.summoner.riotIdDisplay ?? "this player"
                EmptyStage(
                    appState.isInspectingOtherPlayer ? "No matches for \(other)" : "Your archive is empty",
                    message: appState.isInspectingOtherPlayer ? "There is no \(mayhemOnly ? "ARAM: Mayhem" : "ARAM") game in this player's recent history." : "Start the League client and fetch your matches. Everything stays on this Mac."
                ) { FetchButton() }
            } else { page }
        }
        .onAppear { applyRequestedSubTab() }
        .onChange(of: appState.requestedArchiveSubTab) { _, _ in applyRequestedSubTab() }
    }

    @ViewBuilder private var page: some View {
        switch selectedSubTab {
        case .overview: overviewView
        case .ranked: MayhemRankedView(matches: filteredMatches)
        case .dna: PlaystyleDNAView(matches: filteredMatches)
        case .combosMeta: CombosAndMetaView(matches: filteredMatches)
        case .byChampion: byChampionView
        case .byAugment: byAugmentView
        case .byFriends: byFriendsView
        case .benchLog: BenchDecisionLogView(matches: filteredMatches, mayhemOnly: mayhemOnly)
        }
    }

    private func applyRequestedSubTab() {
        guard let req = appState.requestedArchiveSubTab else { return }
        if let match = SubTab.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(req) == .orderedSame }) {
            selectedSubTab = match
        }
        appState.requestedArchiveSubTab = nil
    }

    private var mayhemToggle: some View {
        Toggle("Mayhem only", isOn: $mayhemOnly)
            .toggleStyle(SkinToggleStyle())
            .font(AppTheme.font(11, .semibold))
            .foregroundStyle(AppTheme.inkSecondary)
            .fixedSize()
    }

    // MARK: - Overview and records

    private var overviewView: some View {
        let friendsList = appState.isInspectingOtherPlayer ? [] : appState.friends
        let baseFP = MatchFingerprint(
            filteredMatches,
            extra: appState.staticData.championsById.count * 31 + friendsList.count * 7 + (mayhemOnly ? 1 : 0)
        )
        let derived = overviewDerivedCache.get(for: baseFP) {
            let snap = appState.analyticsSnapshot(for: filteredMatches, filterKey: mayhemOnly ? "mayhem" : "all-aram")
            let m = snap.overview
            let champStats = snap.championStats
            let augStats = MatchArchiveService.aggregateByAugment(filteredMatches)
            let duoStats = MatchArchiveService.aggregateByTeammate(filteredMatches, friends: friendsList)
            let enemyChampStats = MatchArchiveService.aggregateEnemyChampions(filteredMatches)
            let bestChamp = champStats.filter { $0.games >= 5 }.max { $0.winRate < $1.winRate }
            let bestAug = augStats.filter { $0.games >= 5 }.max { $0.winRate < $1.winRate }
            let cursedAug = augStats.filter { $0.games >= 5 }.min { $0.winRate < $1.winRate }
            let bestDuo = duoStats.filter { $0.games >= 5 }.max { $0.winRate < $1.winRate }
            let cursedDuo = duoStats.filter { $0.games >= 5 }.min { $0.winRate < $1.winRate }
            let kryptoniteChamp = enemyChampStats.filter { $0.games >= 5 }.min {
                if abs($0.winRate - $1.winRate) > 0.01 { return $0.winRate < $1.winRate }
                return $0.losses > $1.losses
            }
            let sparkPoints: [TrendChart.Point] = filteredMatches
                .prefix(20)
                .reversed()
                .map { match in
                    let mins = max(Double(match.durationSeconds) / 60.0, 1.0)
                    let dpm = Double(match.damageToChampions) / mins
                    let cName = appState.staticData.championsById[match.championId]?.name ?? "#\(match.championId)"
                    return TrendChart.Point(id: "\(match.gameId)", value: dpm, isWin: match.win, name: cName, note: "\(Int(dpm).formatted()) a minute, \(match.kills)/\(match.deaths)/\(match.assists)")
                }
            let winsCount = filteredMatches.filter(\.win).count
            return OverviewDerivedData(
                metrics: m,
                sessions: snap.sessions,
                bestChamp: bestChamp,
                bestAug: bestAug,
                cursedAug: cursedAug,
                bestDuo: bestDuo,
                cursedDuo: cursedDuo,
                kryptoniteChamp: kryptoniteChamp,
                sparkPoints: sparkPoints,
                winsCount: winsCount
            )
        }

        let m = derived.metrics
        let bestChamp = derived.bestChamp
        let bestAug = derived.bestAug
        let cursedAug = derived.cursedAug
        let bestDuo = derived.bestDuo
        let cursedDuo = derived.cursedDuo
        let kryptoniteChamp = derived.kryptoniteChamp
        let sparkPoints = derived.sparkPoints

        let displayKey = OverviewDisplayKey(
            matchFP: baseFP,
            filter: matchResultFilter,
            sort: matchSort,
            search: matchSearch
        )
        let displayedMatches = overviewMatchesCache.get(for: displayKey) {
            filteredMatches.filter { match in
                switch matchResultFilter {
                case .all: break
                case .wins: if !match.win { return false }
                case .losses: if match.win { return false }
                }
                if !matchSearch.isEmpty {
                    let champName = appState.staticData.championsById[match.championId]?.name ?? ""
                    let augNames = match.augmentIds.compactMap { appState.staticData.augmentsById[$0]?.name }.joined(separator: " ")
                    return champName.localizedCaseInsensitiveContains(matchSearch)
                        || augNames.localizedCaseInsensitiveContains(matchSearch)
                }
                return true
            }
            .sorted { lhs, rhs in
                switch matchSort {
                case .newest: return lhs.playedAt > rhs.playedAt
                case .damage: return lhs.damageToChampions > rhs.damageToChampions
                case .kills: return lhs.kills > rhs.kills
                case .duration: return lhs.durationSeconds > rhs.durationSeconds
                }
            }
        }

        let streak = abs(m.currentStreak)
        return ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                FigureStrip {
                    FigureCell(label: "Matches", value: m.totalGames.formatted(), note: "\(m.wins) won, \(m.losses) lost")
                    FigureCell(label: "Win rate", value: String(format: "%.1f%%", m.winRate), note: mayhemOnly ? "ARAM: Mayhem" : "Every ARAM", color: m.winRate >= 50 ? AppTheme.win : AppTheme.loss)
                    FigureCell(label: "KDA", value: String(format: "%.2f", m.avgKDA), note: String(format: "%.1f deaths a game", m.avgDeaths))
                    FigureCell(label: "Damage a minute", value: m.avgDPM.formatted(), note: "\(m.avgDamage.formatted()) a game")
                    FigureCell(label: "Time on the bridge", value: "\(m.totalSecondsPlayed / 3600) h", note: "\(m.totalSecondsPlayed / max(1, m.totalGames) / 60) minutes a game")
                    FigureCell(label: "Right now", value: streak == 0 ? "Even" : "\(streak) \(m.currentStreak > 0 ? "won" : "lost")", note: "Best run \(m.bestWinStreak), worst \(m.worstLossStreak)", color: m.currentStreak >= 0 ? AppTheme.win : AppTheme.loss)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        FormStrip(title: "Your last 20 games", matches: filteredMatches).frame(minWidth: 380)
                        TrendChart(title: "Damage a minute", unit: "a minute", points: sparkPoints).frame(minWidth: 380)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 14) {
                        FormStrip(title: "Your last 20 games", matches: filteredMatches)
                        TrendChart(title: "Damage a minute", unit: "a minute", points: sparkPoints)
                    }
                }
                records(m, bestChamp: bestChamp, kryptonite: kryptoniteChamp)
                luck(bestAug: bestAug, cursedAug: cursedAug, bestDuo: bestDuo, cursedDuo: cursedDuo)
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("What you do on the bridge", size: 18)
                    FigureStrip(minimum: 138) {
                        FigureCell(label: "Pentakills", value: "\(m.totalPentas)", color: m.totalPentas > 0 ? AppTheme.accent : AppTheme.inkPrimary, size: 22)
                        FigureCell(label: "Quadra kills", value: "\(m.totalQuadras)", size: 22)
                        FigureCell(label: "Triple kills", value: "\(m.totalTriples)", size: 22)
                        FigureCell(label: "First bloods", value: "\(m.totalFirstBloods)", size: 22)
                        FigureCell(label: "Snowballs hit", value: m.totalSnowballsHit.formatted(), size: 22)
                        FigureCell(label: "Skillshots dodged", value: m.totalSkillshotsDodged.formatted(), size: 22)
                        FigureCell(label: "Part in the kills", value: String(format: "%.0f%%", m.avgKillParticipation), size: 22)
                        FigureCell(label: "Share of the damage", value: String(format: "%.0f%%", m.avgTeamDamageShare), size: 22)
                        FigureCell(label: "Taken and blocked", value: m.avgTanked.formatted(), size: 22)
                        FigureCell(label: "Healed and shielded", value: m.avgAllySupport.formatted(), size: 22)
                        FigureCell(label: "Damage per 1,000 gold", value: m.avgDamagePer1kGold.formatted(), size: 22)
                        FigureCell(label: "Crowd control", value: "\(m.totalCCSeconds / 3600) h", size: 22)
                    }
                    if m.totalSnowballsHit == 0 && m.totalPentas == 0 && m.avgKillParticipation == 0 {
                        Text("Older games have no details yet. Fetch all matches to fill them in.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                    }
                }
                MatchDeck(matches: filteredMatches)
                if !derived.sessions.isEmpty { SessionBreakdownTimelineSection(sessions: derived.sessions) }
                VStack(alignment: .leading, spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            SkinHeading("Every match", size: 18)
                            matchResultStrip(totalCount: filteredMatches.count, winsCount: derived.winsCount)
                            matchSortStrip
                            Spacer(minLength: 8)
                            searchInput(placeholder: "Champion or augment", text: $matchSearch).frame(width: 220)
                        }
                        VStack(alignment: .leading, spacing: 9) {
                            HStack {
                                SkinHeading("Every match", size: 18)
                                Spacer()
                                matchResultStrip(totalCount: filteredMatches.count, winsCount: derived.winsCount)
                            }
                            HStack {
                                matchSortStrip
                                Spacer()
                                searchInput(placeholder: "Champion or augment", text: $matchSearch).frame(maxWidth: 200)
                            }
                        }
                    }
                    if displayedMatches.isEmpty {
                        NothingFound(title: "No such game", hint: "Nothing in your archive fits this search.", action: ("Show every match", { matchResultFilter = .all; matchSearch = "" }))
                    } else {
                        ListSheet { ForEach(displayedMatches.prefix(visibleMatchCount)) { MatchRow(match: $0, opened: $expandedMatchId) } }
                        if displayedMatches.count > visibleMatchCount {
                            Button("Show \(min(60, displayedMatches.count - visibleMatchCount)) more") { visibleMatchCount += 60 }
                                .buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
        }
        .scrollIndicators(.never)
    }

    /// The best single games, each with whoever you were playing.
    private func records(_ m: ArchiveOverviewMetrics, bestChamp: ChampionArchiveStat?, kryptonite: EnemyChampionStat?) -> some View {
        typealias Record = RecordWall.Record
        var list = RecordWall.common(m)
        if let c = bestChamp { list.insert(Record(title: "Best champion", value: String(format: "%.0f%% won", c.winRate), champion: c.championId, color: AppTheme.win), at: min(2, list.count)) }
        if let r = m.mostSnowballsRecord { list.append(Record(title: "Best aim", value: "\(r.value) snowballs", champion: r.championId)) }
        if let r = m.fastestWinSeconds { list.append(Record(title: "Fastest win", value: formatDuration(r.seconds), champion: r.championId)) }
        if let r = m.longestGameSeconds { list.append(Record(title: "Longest game", value: formatDuration(r.seconds), champion: r.championId)) }
        if let k = kryptonite { list.append(Record(title: "Beats you most", value: String(format: "%.0f%% won", k.winRate), champion: k.championId, color: AppTheme.loss)) }
        return RecordWall(records: list) { champion in
            withAnimation(AppTheme.skin.arrive) {
                champSearch = appState.championName(champion)
                selectedDeepDiveChampionId = champion
                selectedSubTab = .byChampion
            }
        }
    }

    @ViewBuilder private func luck(bestAug: AugmentArchiveStat?, cursedAug: AugmentArchiveStat?, bestDuo: TeammateArchiveStat?, cursedDuo: TeammateArchiveStat?) -> some View {
        let badge: (Int) -> (url: URL?, color: Color) = { id in (appState.staticData.augmentsById[id]?.iconURL, SkinBadgeColor.fill(appState.staticData.augmentsById[id]?.rarity)) }
        let name: (Int) -> String = { appState.staticData.augmentsById[$0]?.title ?? "Unknown augment" }
        if bestAug != nil || bestDuo != nil {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Good company and bad", size: 18)
                EvenGrid(minimum: 236, spacing: 14) {
                    if let bestAug { RecordCard(title: "Your luckiest augment", value: name(bestAug.augmentId), note: String(format: "%.0f%% won over %d games", bestAug.winRate, bestAug.games), badge: badge(bestAug.augmentId), color: AppTheme.win) }
                    if let cursedAug, cursedAug.augmentId != bestAug?.augmentId { RecordCard(title: "Leave this one alone", value: name(cursedAug.augmentId), note: String(format: "%.0f%% won over %d games", cursedAug.winRate, cursedAug.games), badge: badge(cursedAug.augmentId), color: AppTheme.loss) }
                    if let bestDuo { RecordCard(title: "Best company", value: bestDuo.displayName, note: String(format: "%.0f%% won, %d to %d", bestDuo.winRate, bestDuo.wins, bestDuo.losses), color: AppTheme.win) }
                    if let cursedDuo, cursedDuo.puuid != bestDuo?.puuid { RecordCard(title: "Unlucky company", value: cursedDuo.displayName, note: String(format: "%.0f%% won, %d to %d", cursedDuo.winRate, cursedDuo.wins, cursedDuo.losses), color: AppTheme.loss) }
                }
            }
        }
    }

    private func matchResultStrip(totalCount: Int, winsCount: Int) -> some View {
        SkinTabs(MatchResultFilter.allCases, selection: $matchResultFilter) {
            switch $0 {
            case .all: "All \(totalCount)"
            case .wins: "Won \(winsCount)"
            case .losses: "Lost \(totalCount - winsCount)"
            }
        }
    }

    private var matchSortStrip: some View {
        SkinTabs(MatchSortKey.allCases, selection: $matchSort, padding: 8, folds: true) { $0.rawValue }
    }

    // MARK: - 2) By Champion (Sortable + Searchable + Min Games)

    private var byChampionView: some View {
        let fp = MatchFingerprint(filteredMatches, extra: appState.staticData.championsById.count)
        let key = ChampFilterKey(
            matchFP: fp,
            search: champSearch,
            sort: champSort,
            ascending: champSortAscending,
            minGames: champMinGames
        )
        let stats = champStatsCache.get(for: key) {
            appState.analyticsSnapshot(for: filteredMatches, filterKey: mayhemOnly ? "mayhem" : "all-aram")
                .championStats
                .filter { stat in
                    guard stat.games >= champMinGames else { return false }
                    if !champSearch.isEmpty {
                        let name = appState.staticData.championsById[stat.championId]?.name ?? ""
                        return name.localizedCaseInsensitiveContains(champSearch)
                    }
                    return true
                }
                .sorted { lhs, rhs in
                    let cmp: ComparisonResult = {
                        switch champSort {
                        case .games: return lhs.games == rhs.games ? .orderedSame : (lhs.games < rhs.games ? .orderedAscending : .orderedDescending)
                        case .winRate: return abs(lhs.winRate - rhs.winRate) <= 0.001 ? .orderedSame : (lhs.winRate < rhs.winRate ? .orderedAscending : .orderedDescending)
                        case .kda: return abs(lhs.kda - rhs.kda) <= 0.001 ? .orderedSame : (lhs.kda < rhs.kda ? .orderedAscending : .orderedDescending)
                        case .avgDamage: return abs(lhs.avgDamage - rhs.avgDamage) <= 0.1 ? .orderedSame : (lhs.avgDamage < rhs.avgDamage ? .orderedAscending : .orderedDescending)
                        case .dpm: return abs(lhs.avgDPM - rhs.avgDPM) <= 0.1 ? .orderedSame : (lhs.avgDPM < rhs.avgDPM ? .orderedAscending : .orderedDescending)
                        case .goldEff: return abs(lhs.avgDamagePer1kGold - rhs.avgDamagePer1kGold) <= 0.1 ? .orderedSame : (lhs.avgDamagePer1kGold < rhs.avgDamagePer1kGold ? .orderedAscending : .orderedDescending)
                        case .tanked: return abs(lhs.avgDamageTaken - rhs.avgDamageTaken) <= 0.1 ? .orderedSame : (lhs.avgDamageTaken < rhs.avgDamageTaken ? .orderedAscending : .orderedDescending)
                        case .multikills: return lhs.multikillsScore == rhs.multikillsScore ? .orderedSame : (lhs.multikillsScore < rhs.multikillsScore ? .orderedAscending : .orderedDescending)
                        }
                    }()
                    if cmp != .orderedSame {
                        return champSortAscending ? (cmp == .orderedAscending) : (cmp == .orderedDescending)
                    }
                    if lhs.games != rhs.games { return lhs.games > rhs.games }
                    return lhs.championId < rhs.championId
                }
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FilterLine(hint: "Search champions", search: $champSearch) {
                    championSortControls
                    minGamesStrip(selection: $champMinGames)
                }
                if stats.isEmpty {
                    NothingFound(title: "No such champion", hint: "Ask for fewer games or clear the search.", action: ("Show every champion", { champSearch = ""; champMinGames = 1 }))
                } else {
                    if champSearch.isEmpty {
                        ChampWall(width: 170) {
                            ForEach(Array(stats.prefix(6).enumerated()), id: \.element.id) { i, stat in
                                ChampCard(champion: appState.staticData.championsById[stat.championId], top: String(format: "%.1f%%", stat.winRate), name: appState.championName(stat.championId), note: "\(stat.games) games, \(String(format: "%.1f", stat.kda)) KDA", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: stat.championId) { open(stat.championId) }
                            }
                        }
                    }
                    ListSheet {
                        ForEach(Array(stats.enumerated()), id: \.element.id) { i, stat in
                            ListRow(
                                place: champSortAscending ? nil : i + 1,
                                face: .champion(appState.staticData.championsById[stat.championId], nil),
                                title: appState.championName(stat.championId),
                                tags: stat.totalPentas > 0 ? [("\(stat.totalPentas) penta\(stat.totalPentas == 1 ? "" : "s")", AppTheme.accent)] : (stat.totalQuadras > 0 ? [("\(stat.totalQuadras) quadra\(stat.totalQuadras == 1 ? "" : "s")", AppTheme.inkSecondary)] : []),
                                note: "\(stat.games) \(stat.games == 1 ? "game" : "games"), \(stat.wins) won",
                                cells: [
                                    RowCell(String(format: "%.1f%%", stat.winRate), "won", stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 74),
                                    RowCell(String(format: "%.1f / %.1f / %.1f", stat.avgKills, stat.avgDeaths, stat.avgAssists), String(format: "%.2f KDA", stat.kda), width: 132),
                                    RowCell(Int(stat.avgDamage).formatted(), "\(Int(stat.avgDPM).formatted()) a minute", width: 104),
                                    RowCell(Int(stat.avgDamageTaken).formatted(), "taken", width: 78),
                                    RowCell(Int(stat.avgDamagePer1kGold).formatted(), "per 1,000 gold", width: 98)
                                ],
                                isOpen: selectedDeepDiveChampionId == stat.championId,
                                action: { open(stat.championId) }
                            ) { championDeepDiveDrawer(championId: stat.championId) }
                        }
                    }
                }
            }
            .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
        }
        .scrollIndicators(.never)
    }

    private func open(_ championId: Int) {
        withAnimation(AppTheme.skin.arrive) { selectedDeepDiveChampionId = selectedDeepDiveChampionId == championId ? nil : championId }
    }

    private func championDeepDiveDrawer(championId: Int) -> some View { ChampionNotes(championId: championId, matches: filteredMatches) }

    private var championSortControls: some View {
        SkinSort(ChampionSortKey.allCases, selection: $champSort, ascending: $champSortAscending) { $0.rawValue }
    }

    // MARK: - 3) By Augment (Resolved Names + Icons + Sortable + Filterable)

    private var byAugmentView: some View {
        let fp = MatchFingerprint(filteredMatches, extra: appState.staticData.augmentsById.count)
        let key = AugFilterKey(
            matchFP: fp,
            search: augSearch,
            sort: augSort,
            ascending: augSortAscending,
            minGames: augMinGames,
            rarity: augRarityFilter
        )
        let stats = augStatsCache.get(for: key) {
            MatchArchiveService.aggregateByAugment(filteredMatches)
                .filter { stat in
                    guard stat.games >= augMinGames else { return false }
                    let aug = appState.staticData.augmentsById[stat.augmentId]
                    if let rarity = augRarityFilter, aug?.rarity != rarity { return false }
                    if !augSearch.isEmpty {
                        let name = aug?.name ?? "Augment #\(stat.augmentId)"
                        let desc = aug?.description ?? ""
                        return name.localizedCaseInsensitiveContains(augSearch) || desc.localizedCaseInsensitiveContains(augSearch)
                    }
                    return true
                }
                .sorted { lhs, rhs in
                    let cmp: ComparisonResult = {
                        switch augSort {
                        case .games: return lhs.games == rhs.games ? .orderedSame : (lhs.games < rhs.games ? .orderedAscending : .orderedDescending)
                        case .winRate: return abs(lhs.winRate - rhs.winRate) <= 0.001 ? .orderedSame : (lhs.winRate < rhs.winRate ? .orderedAscending : .orderedDescending)
                        case .avgDamage: return abs(lhs.avgDamage - rhs.avgDamage) <= 0.1 ? .orderedSame : (lhs.avgDamage < rhs.avgDamage ? .orderedAscending : .orderedDescending)
                        case .avgKDA: return abs(lhs.avgKDA - rhs.avgKDA) <= 0.001 ? .orderedSame : (lhs.avgKDA < rhs.avgKDA ? .orderedAscending : .orderedDescending)
                        case .name:
                            let lName = appState.staticData.augmentsById[lhs.augmentId]?.name ?? "Augment #\(lhs.augmentId)"
                            let rName = appState.staticData.augmentsById[rhs.augmentId]?.name ?? "Augment #\(rhs.augmentId)"
                            return lName.localizedCaseInsensitiveCompare(rName)
                        }
                    }()
                    if cmp != .orderedSame {
                        return augSortAscending ? (cmp == .orderedAscending) : (cmp == .orderedDescending)
                    }
                    if lhs.games != rhs.games { return lhs.games > rhs.games }
                    return lhs.augmentId < rhs.augmentId
                }
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FilterLine(hint: "Search augments", search: $augSearch) {
                    augmentSortControls
                    augmentRarityStrip
                    minGamesStrip(selection: $augMinGames)
                }
                if stats.isEmpty {
                    NothingFound(title: "No such augment", hint: "Ask for fewer games or clear the search. Names come from the game data, which you can refresh in Settings.", action: ("Show every augment", { augSearch = ""; augMinGames = 1; augRarityFilter = nil }))
                } else {
                    ListSheet {
                        ForEach(stats) { stat in
                            let aug = appState.staticData.augmentsById[stat.augmentId], name = aug?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            ListRow(
                                face: .badge(aug?.iconURL, SkinBadgeColor.fill(aug?.rarity)),
                                title: name.isEmpty ? "Unknown augment" : name,
                                tags: aug.map { [($0.rarity.rawValue, AppTheme.color(for: $0.rarity))] } ?? [],
                                note: aug?.description ?? "",
                                cells: [
                                    RowCell(String(format: "%.1f%%", stat.winRate), "\(stat.wins) of \(stat.games)", stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 86),
                                    RowCell(Int(stat.avgDamage).formatted(), "damage", width: 84),
                                    RowCell(String(format: "%.2f", stat.avgKDA), "KDA", width: 62)
                                ],
                                faces: Array(stat.topChampionIds.prefix(4)), inset: 260
                            )
                            .help(aug?.description ?? "")
                        }
                    }
                }
            }
            .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
        }
        .scrollIndicators(.never)
    }

    private var augmentSortControls: some View {
        SkinSort(AugmentSortKey.allCases, selection: $augSort, ascending: $augSortAscending, startsAscending: { $0 == .name }) { $0.rawValue }
    }

    private var augmentRarityStrip: some View {
        SkinTabs([nil, AugmentRarity.prismatic, .gold, .silver], selection: $augRarityFilter, padding: 8, folds: true) { $0?.rawValue ?? "All rarities" }
    }

    // MARK: - 4) Duo & Rivals (Teammates/Friends + Nemesis/Rivalry Tracker)

    private var byFriendsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FilterLine(hint: socialSubMode == .friends ? "Search names" : "Search champions", search: $friendSearch) {
                    SkinTabs(SocialSubMode.allCases, selection: $socialSubMode, padding: 11) { $0.rawValue }
                    friendSortControls
                    minGamesStrip(selection: $friendMinGames)
                    if socialSubMode == .friends { Toggle("Friends only", isOn: $friendsOnlyFilter).toggleStyle(SkinToggleStyle()).fixedSize() }
                }
                if socialSubMode == .friends { teammatesLedgerView } else { kryptoniteChampsLedgerView }
            }
            .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
        }
        .scrollIndicators(.never)
    }

    private var teammatesLedgerView: some View {
        let friendsList = appState.isInspectingOtherPlayer ? [] : appState.friends
        let fp = MatchFingerprint(filteredMatches)
        let key = TeammateFilterKey(
            matchFP: fp,
            friendsCount: friendsList.count,
            search: friendSearch,
            sort: friendSort,
            ascending: friendSortAscending,
            minGames: friendMinGames,
            friendsOnly: friendsOnlyFilter
        )
        let stats = teammateStatsCache.get(for: key) {
            MatchArchiveService.aggregateByTeammate(filteredMatches, friends: friendsList)
                .filter { stat in
                    guard stat.games >= friendMinGames else { return false }
                    if friendsOnlyFilter && !stat.isFriend { return false }
                    if !friendSearch.isEmpty {
                        return stat.displayName.localizedCaseInsensitiveContains(friendSearch)
                    }
                    return true
                }
                .sorted { lhs, rhs in
                    let cmp: ComparisonResult = {
                        switch friendSort {
                        case .games: return lhs.games == rhs.games ? .orderedSame : (lhs.games < rhs.games ? .orderedAscending : .orderedDescending)
                        case .winRate: return abs(lhs.winRate - rhs.winRate) <= 0.001 ? .orderedSame : (lhs.winRate < rhs.winRate ? .orderedAscending : .orderedDescending)
                        case .avgKDA: return abs(lhs.avgKDA - rhs.avgKDA) <= 0.001 ? .orderedSame : (lhs.avgKDA < rhs.avgKDA ? .orderedAscending : .orderedDescending)
                        case .name: return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
                        }
                    }()
                    if cmp != .orderedSame {
                        return friendSortAscending ? (cmp == .orderedAscending) : (cmp == .orderedDescending)
                    }
                    if lhs.games != rhs.games { return lhs.games > rhs.games }
                    return lhs.puuid < rhs.puuid
                }
        }

        return TeammateList(teammates: stats) { friendSearch = ""; friendMinGames = 1; friendsOnlyFilter = false }
    }

    private var kryptoniteChampsLedgerView: some View {
        let fp = MatchFingerprint(filteredMatches, extra: appState.staticData.championsById.count)
        let key = KryptoniteFilterKey(
            matchFP: fp,
            search: friendSearch,
            sort: friendSort,
            ascending: friendSortAscending,
            minGames: friendMinGames
        )
        let kData = kryptoniteCache.get(for: key) {
            let allEnemies = MatchArchiveService.aggregateEnemyChampions(filteredMatches)
            let biggestKryptonite = allEnemies.filter { $0.games >= 3 }.min {
                if abs($0.winRate - $1.winRate) > 0.01 { return $0.winRate < $1.winRate }
                return $0.losses > $1.losses
            }
            let favMatchup = allEnemies.filter { $0.games >= 3 }.max {
                if abs($0.winRate - $1.winRate) > 0.01 { return $0.winRate < $1.winRate }
                return $0.wins < $1.wins
            }
            let filtered = allEnemies
                .filter { stat in
                    guard stat.games >= friendMinGames else { return false }
                    if !friendSearch.isEmpty {
                        let name = appState.staticData.championsById[stat.championId]?.name ?? ""
                        return name.localizedCaseInsensitiveContains(friendSearch)
                    }
                    return true
                }
                .sorted { lhs, rhs in
                    let cmp: ComparisonResult = {
                        switch friendSort {
                        case .games, .avgKDA: return lhs.games == rhs.games ? .orderedSame : (lhs.games < rhs.games ? .orderedAscending : .orderedDescending)
                        case .winRate: return abs(lhs.winRate - rhs.winRate) <= 0.001 ? .orderedSame : (lhs.winRate < rhs.winRate ? .orderedAscending : .orderedDescending)
                        case .name:
                            let lName = appState.staticData.championsById[lhs.championId]?.name ?? "#\(lhs.championId)"
                            let rName = appState.staticData.championsById[rhs.championId]?.name ?? "#\(rhs.championId)"
                            return lName.localizedCaseInsensitiveCompare(rName)
                        }
                    }()
                    if cmp != .orderedSame {
                        return friendSortAscending ? (cmp == .orderedAscending) : (cmp == .orderedDescending)
                    }
                    if lhs.games != rhs.games { return lhs.games > rhs.games }
                    return lhs.championId < rhs.championId
                }
            return KryptoniteCacheData(biggestKryptonite: biggestKryptonite, favMatchup: favMatchup, rows: filtered)
        }
        let biggestKryptonite = kData.biggestKryptonite
        let favMatchup = kData.favMatchup
        let filtered = kData.rows

        return OpponentList(opponents: filtered, showsWall: friendSearch.isEmpty) { friendSearch = ""; friendMinGames = 1 }
    }

    private var friendSortControls: some View {
        SkinSort(FriendSortKey.allCases, selection: $friendSort, ascending: $friendSortAscending, startsAscending: { $0 == .name }) { $0.rawValue }
    }

    // MARK: - Shared Components

    private func minGamesStrip(selection: Binding<Int>) -> some View {
        SkinTabs([1, 3, 5, 10], selection: selection, padding: 8) { $0 == 1 ? "All" : "\($0)+ games" }
    }

    private func searchInput(placeholder: String, text: Binding<String>) -> some View {
        SkinField(placeholder, text: text)
    }

    private func formatDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

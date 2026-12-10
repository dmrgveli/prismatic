import SwiftUI

public struct MayhemArchiveView: View {
    public enum SubTab: String, CaseIterable, Identifiable {
        case overview = "OVERVIEW"
        case dna = "DNA"
        case combosMeta = "COMBOS & META"
        case byChampion = "BY CHAMPION"
        case byAugment = "BY AUGMENT"
        case byFriends = "DUO & KRYPTONITE"
        public var id: String { rawValue }
    }

    public enum SocialSubMode: String, CaseIterable, Identifiable {
        case friends = "TEAMMATES & FRIENDS"
        case kryptonite = "KRYPTONITE CHAMPS"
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
    @Namespace private var subTabNS
    private var allMatches: [ArchivedMatch] { appState.activeArchiveMatches }

    @State private var selectedSubTab: SubTab = .overview
    @State private var mayhemOnly: Bool = true

    // Overview Match Filters
    @State private var matchSearch: String = ""
    @State private var matchSort: MatchSortKey = .newest
    @State private var matchResultFilter: MatchResultFilter = .all
    @State private var expandedMatchId: Int64? = nil

    // Champion Sort & Filter
    @State private var champSearch: String = ""
    @State private var champSort: ChampionSortKey = .games
    @State private var champSortAscending: Bool = false
    @State private var champMinGames: Int = 1
    @State private var selectedDeepDiveChampionId: Int? = nil
    @State private var hoveredChampionStat: ChampionArchiveStat? = nil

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
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    subTabStrip
                    mayhemToggle
                    Spacer(minLength: 8)
                    syncButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    subTabStrip
                    HStack {
                        mayhemToggle
                        Spacer()
                        syncButton
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if let progress = appState.syncProgressText {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(progress.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.acidLime)
                    Spacer()
                    Button("STOP") {
                        appState.cancelHistorySync()
                    }
                    .buttonStyle(EditorialOutlineButtonStyle(border: AppTheme.crimson.opacity(0.7), foreground: AppTheme.crimson))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(AppTheme.surface)
                Rectangle().fill(AppTheme.hairline).frame(height: 1)
            }

            if filteredMatches.isEmpty {
                VStack(spacing: 10) {
                    EditorialLabel("ARCHIVE EMPTY")
                    Text("SYNC FROM LEAGUE CLIENT TO IMPORT ALL AVAILABLE ARAM & MAYHEM HISTORY")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                        .multilineTextAlignment(.center)
                    syncButton
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Group {
                    switch selectedSubTab {
                    case .overview:
                        overviewView
                    case .dna:
                        PlaystyleDNAView(matches: filteredMatches)
                    case .combosMeta:
                        CombosAndMetaView(matches: filteredMatches)
                    case .byChampion:
                        byChampionView
                    case .byAugment:
                        byAugmentView
                    case .byFriends:
                        byFriendsView
                    }
                }
                .id(selectedSubTab)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.16), value: selectedSubTab)
            }
        }
        .background(AppTheme.canvas)
    }

    private var subTabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(Array(SubTab.allCases.enumerated()), id: \.element.id) { idx, tab in
                    SavilleSegmentButton(
                        tab.rawValue,
                        isSelected: selectedSubTab == tab,
                        accent: modeAccent,
                        horizontalPadding: 11,
                        verticalPadding: 6,
                        namespace: subTabNS
                    ) {
                        selectedSubTab = tab
                    }
                    .fixedSize(horizontal: true, vertical: true)
                    .overlay(alignment: .trailing) {
                        if idx < SubTab.allCases.count - 1 {
                            Rectangle().fill(AppTheme.hairline).frame(width: 1)
                        }
                    }
                }
            }
            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        }
    }

    private var mayhemToggle: some View {
        Toggle("MAYHEM ONLY", isOn: $mayhemOnly)
            .toggleStyle(.checkbox)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(AppTheme.inkSecondary)
            .fixedSize()
    }

    private var syncButton: some View {
        Button {
            Task { await appState.syncHistoryFromClient() }
        } label: {
            Text(appState.isSyncingHistory ? "SYNCING..." : "SYNC ALL HISTORY")
        }
        .buttonStyle(DotMorphButtonStyle(accent: modeAccent))
        .disabled(!appState.isConnected || appState.isSyncingHistory)
    }

    // MARK: - 1) Overview, Rich Telemetry & Hall of Fame

    private var overviewView: some View {
        let m = MatchArchiveService.computeOverviewMetrics(filteredMatches)
        let champStats = MatchArchiveService.aggregateByChampion(filteredMatches)
        let augStats = MatchArchiveService.aggregateByAugment(filteredMatches)
        let duoStats = MatchArchiveService.aggregateByTeammate(filteredMatches, friends: appState.friends)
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

        let displayedMatches = filteredMatches.filter { match in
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

        let hours = m.totalSecondsPlayed / 3600
        let mins = (m.totalSecondsPlayed % 3600) / 60
        let streakText = m.currentStreak >= 0 ? "+\(m.currentStreak)W" : "\(m.currentStreak)L"

        return ScrollView {
            VStack(spacing: 0) {
                // Core KPI Strip (Magic UI Animated Number Ticker)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 0)], spacing: 0) {
                    kpiCell(label: "MATCHES", value: "\(m.totalGames)", sub: "\(m.wins)W – \(m.losses)L")
                    kpiCell(
                        label: "WIN RATE",
                        value: String(format: "%.1f%%", m.winRate),
                        sub: mayhemOnly ? "ARAM: MAYHEM" : "ALL ARAM",
                        accent: m.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson
                    )
                    kpiCell(label: "AVG KDA", value: String(format: "%.2f", m.avgKDA), sub: "RATIO")
                    kpiCell(label: "AVG DMG / MIN", value: "\(m.avgDPM.formatted())", sub: "\(m.avgDamage.formatted()) AVG")
                    kpiCell(label: "TIME PLAYED", value: "\(hours)h \(mins)m", sub: "ON BRIDGE")
                    kpiCell(
                        label: "STREAK",
                        value: streakText,
                        sub: "BEST +\(m.bestWinStreak)W / WORST -\(m.worstLossStreak)L",
                        accent: m.currentStreak >= 0 ? AppTheme.acidLime : AppTheme.crimson
                    )
                }

                // ObsidianUI Status Bars + Animata DPM Momentum Sparkline (Last 20 Matches)
                let sparkPoints: [AnimataTelemetrySparkline.Point] = filteredMatches
                    .prefix(20)
                    .reversed()
                    .map { match in
                        let mins = max(Double(match.durationSeconds) / 60.0, 1.0)
                        let dpm = Double(match.damageToChampions) / mins
                        let cName = appState.staticData.championsById[match.championId]?.name ?? "#\(match.championId)"
                        return AnimataTelemetrySparkline.Point(
                            id: "\(match.gameId)",
                            dpm: dpm,
                            win: match.win,
                            championName: cName,
                            kdaText: "\(match.kills)/\(match.deaths)/\(match.assists)"
                        )
                    }

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        ObsidianMatchFormStrip(
                            title: "RECENT FORM (LAST 20)",
                            matches: filteredMatches,
                            championsById: appState.staticData.championsById,
                            isArena: false,
                            accent: AppTheme.acidLime
                        )
                        AnimataTelemetrySparkline(
                            title: "DPM MOMENTUM (LAST 20)",
                            points: sparkPoints,
                            accent: AppTheme.acidLime
                        )
                    }
                    VStack(spacing: 10) {
                        ObsidianMatchFormStrip(
                            title: "RECENT FORM (LAST 20)",
                            matches: filteredMatches,
                            championsById: appState.staticData.championsById,
                            isArena: false,
                            accent: AppTheme.acidLime
                        )
                        AnimataTelemetrySparkline(
                            title: "DPM MOMENTUM (LAST 20)",
                            points: sparkPoints,
                            accent: AppTheme.acidLime
                        )
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                // Combat, Multikill & ARAM Telemetry Strip
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        EditorialLabel("COMBAT, MULTIKILLS & BRIDGE TELEMETRY", color: AppTheme.acidLime)
                        Spacer()
                        if m.totalSnowballsHit == 0 && m.totalPentas == 0 && m.avgKillParticipation == 0 {
                            EditorialTag("CLICK SYNC 600 MATCHES TO ENRICH OLD GAMES", color: AppTheme.inkSecondary)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 8)], spacing: 8) {
                        microStatCard(label: "PENTAKILLS", value: "\(m.totalPentas)", accent: m.totalPentas > 0 ? AppTheme.acidLime : AppTheme.inkSecondary)
                        microStatCard(label: "QUADRA KILLS", value: "\(m.totalQuadras)", accent: m.totalQuadras > 0 ? AppTheme.acidLime : AppTheme.inkSecondary)
                        microStatCard(label: "TRIPLE KILLS", value: "\(m.totalTriples)")
                        microStatCard(label: "DOUBLE KILLS", value: "\(m.totalDoubles)")
                        microStatCard(label: "FIRST BLOODS", value: "\(m.totalFirstBloods)")
                        microStatCard(label: "SNOWBALLS HIT", value: "\(m.totalSnowballsHit.formatted())", accent: AppTheme.premadeColor)
                        microStatCard(label: "SKILLSHOTS DODGED", value: "\(m.totalSkillshotsDodged.formatted())")
                        microStatCard(label: "TOTAL CC TIME", value: formatDuration(m.totalCCSeconds))
                        microStatCard(label: "AVG KILL PART.", value: String(format: "%.1f%%", m.avgKillParticipation))
                        microStatCard(label: "AVG TEAM DMG %", value: String(format: "%.1f%%", m.avgTeamDamageShare))
                        microStatCard(label: "AVG TANKED", value: "\(m.avgTanked.formatted())")
                        microStatCard(label: "AVG ALLY HEAL/SHIELD", value: "\(m.avgAllySupport.formatted())")
                        microStatCard(label: "DMG / 1K GOLD", value: "\(m.avgDamagePer1kGold.formatted())", accent: AppTheme.acidLime)
                        microStatCard(label: "AVG DEATHS / GAME", value: String(format: "%.1f", m.avgDeaths))
                    }
                }
                .padding(18)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Personal Hall of Fame Records
                VStack(alignment: .leading, spacing: 10) {
                    EditorialLabel("PERSONAL HALL OF FAME", color: AppTheme.acidLime)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 205), spacing: 10)], spacing: 10) {
                        if let rec = m.highestDamageRecord {
                            recordCard(
                                title: "HIGHEST DAMAGE",
                                value: "\(rec.value.formatted()) DMG",
                                champId: rec.championId
                            )
                        }
                        if let rec = m.mostKillsRecord {
                            recordCard(
                                title: "MOST KILLS",
                                value: "\(rec.kills) / \(rec.deaths) / \(rec.assists)",
                                champId: rec.championId
                            )
                        }
                        if let rec = m.biggestTankRecord, rec.value > 0 {
                            recordCard(
                                title: "BIGGEST TANK GAME",
                                value: "\(rec.value.formatted()) TANKED",
                                champId: rec.championId
                            )
                        }
                        if let rec = m.highestSupportRecord {
                            recordCard(
                                title: "MOST ALLY HEAL+SHIELD",
                                value: "\(rec.value.formatted())",
                                champId: rec.championId
                            )
                        }
                        if let rec = m.longestSpreeRecord {
                            recordCard(
                                title: "LONGEST KILL SPREE",
                                value: "\(rec.value) KILLS",
                                champId: rec.championId
                            )
                        }
                        if let rec = m.mostSnowballsRecord {
                            recordCard(
                                title: "SNOWBALL SNIPER",
                                value: "\(rec.value) HITS IN 1 GAME",
                                champId: rec.championId
                            )
                        }
                        if let rec = m.fastestWinSeconds {
                            recordCard(
                                title: "FASTEST VICTORY",
                                value: formatDuration(rec.seconds),
                                champId: rec.championId
                            )
                        }
                        if let rec = m.longestGameSeconds {
                            recordCard(
                                title: "LONGEST MARATHON",
                                value: formatDuration(rec.seconds),
                                champId: rec.championId
                            )
                        }
                        if let bestChamp {
                            recordCard(
                                title: "BEST CHAMPION (5+G)",
                                value: String(format: "%.1f%% WR (%dG)", bestChamp.winRate, bestChamp.games),
                                champId: bestChamp.championId,
                                accent: AppTheme.acidLime
                            )
                        }
                        if let bestAug {
                            let augName = appState.staticData.augmentsById[bestAug.augmentId]?.name ?? "Augment #\(bestAug.augmentId)"
                            textRecordCard(
                                title: "LUCKIEST AUGMENT (5+G)",
                                value: augName.uppercased(),
                                sub: String(format: "%.1f%% WR • %d GAMES", bestAug.winRate, bestAug.games),
                                accent: AppTheme.acidLime
                            )
                        }
                        if let cursedAug, cursedAug.augmentId != bestAug?.augmentId {
                            let augName = appState.staticData.augmentsById[cursedAug.augmentId]?.name ?? "Augment #\(cursedAug.augmentId)"
                            textRecordCard(
                                title: "CURSED AUGMENT (5+G)",
                                value: augName.uppercased(),
                                sub: String(format: "%.1f%% WR • %d GAMES", cursedAug.winRate, cursedAug.games),
                                accent: AppTheme.crimson
                            )
                        }
                        if let bestDuo {
                            textRecordCard(
                                title: "BEST DUO (5+G)",
                                value: bestDuo.displayName.uppercased(),
                                sub: String(format: "%.1f%% WR • %dW-%dL", bestDuo.winRate, bestDuo.wins, bestDuo.losses),
                                accent: AppTheme.acidLime
                            )
                        }
                        if let cursedDuo, cursedDuo.puuid != bestDuo?.puuid {
                            textRecordCard(
                                title: "CURSED DUO (5+G)",
                                value: cursedDuo.displayName.uppercased(),
                                sub: String(format: "%.1f%% WR • %dW-%dL", cursedDuo.winRate, cursedDuo.wins, cursedDuo.losses),
                                accent: AppTheme.crimson
                            )
                        }
                        if let kryptoniteChamp {
                            recordCard(
                                title: "BIGGEST KRYPTONITE (5+G)",
                                value: String(format: "%.1f%% WR VS (%dG)", kryptoniteChamp.winRate, kryptoniteChamp.games),
                                champId: kryptoniteChamp.championId,
                                accent: AppTheme.crimson
                            )
                        }
                    }
                }
                .padding(18)
                .background(AppTheme.panel)

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Match History Filter & Sort Bar
                VStack(alignment: .leading, spacing: 0) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            EditorialLabel("MATCH LEDGER (\(displayedMatches.count))")
                            matchResultStrip
                            matchSortStrip
                            Spacer(minLength: 8)
                            searchInput(placeholder: "FILTER CHAMP OR AUGMENT...", text: $matchSearch).frame(width: 210)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                EditorialLabel("MATCH LEDGER (\(displayedMatches.count))")
                                Spacer()
                                matchResultStrip
                            }
                            HStack {
                                matchSortStrip
                                Spacer()
                                searchInput(placeholder: "FILTER...", text: $matchSearch).frame(maxWidth: 180)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)

                    LazyVStack(spacing: 0) {
                        ForEach(displayedMatches.prefix(100)) { match in
                            matchLedgerRow(match)
                        }
                    }
                }
            }
        }
    }

    private var matchResultStrip: some View {
        HStack(spacing: 0) {
            ForEach(MatchResultFilter.allCases) { f in
                let sel = matchResultFilter == f
                Button { matchResultFilter = f } label: {
                    Text(f.rawValue)
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(sel ? AppTheme.inkPrimary : AppTheme.surface)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var matchSortStrip: some View {
        HStack(spacing: 0) {
            ForEach(MatchSortKey.allCases) { k in
                let sel = matchSort == k
                Button { matchSort = k } label: {
                    Text(k.rawValue)
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(sel ? AppTheme.acidLime : AppTheme.surface)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    // MARK: - 2) By Champion (Sortable + Searchable + Min Games)

    private var byChampionView: some View {
        let stats = MatchArchiveService.aggregateByChampion(filteredMatches)
            .filter { stat in
                guard stat.games >= champMinGames else { return false }
                if !champSearch.isEmpty {
                    let name = appState.staticData.championsById[stat.championId]?.name ?? ""
                    return name.localizedCaseInsensitiveContains(champSearch)
                }
                return true
            }
            .sorted { lhs, rhs in
                let ordered: Bool
                switch champSort {
                case .games: ordered = lhs.games < rhs.games
                case .winRate: ordered = lhs.winRate < rhs.winRate
                case .kda: ordered = lhs.kda < rhs.kda
                case .avgDamage: ordered = lhs.avgDamage < rhs.avgDamage
                case .dpm: ordered = lhs.avgDPM < rhs.avgDPM
                case .goldEff: ordered = lhs.avgDamagePer1kGold < rhs.avgDamagePer1kGold
                case .tanked: ordered = lhs.avgDamageTaken < rhs.avgDamageTaken
                case .multikills: ordered = lhs.multikillsScore < rhs.multikillsScore
                }
                return champSortAscending ? ordered : !ordered
            }

        return VStack(spacing: 0) {
            // Sort & Filter Strip
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    championSortControls
                    minGamesStrip(selection: $champMinGames)
                    Spacer(minLength: 8)
                    searchInput(placeholder: "SEARCH CHAMPION...", text: $champSearch).frame(width: 200)
                }
                VStack(alignment: .leading, spacing: 8) {
                    championSortControls
                    HStack {
                        minGamesStrip(selection: $champMinGames)
                        Spacer()
                        searchInput(placeholder: "SEARCH...", text: $champSearch).frame(maxWidth: 180)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(stats) { stat in
                            let champ = appState.staticData.championsById[stat.championId]
                            let isExpanded = selectedDeepDiveChampionId == stat.championId
                            VStack(spacing: 0) {
                                Button {
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        selectedDeepDiveChampionId = isExpanded ? nil : stat.championId
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Rectangle()
                                            .fill(isExpanded ? AppTheme.acidLime : Color.clear)
                                            .frame(width: 3, height: 38)
                                        ChampionAvatarView(champion: champ, size: 38, borderColor: isExpanded ? AppTheme.acidLime : AppTheme.hairlineStrong)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text((champ?.name ?? "#\(stat.championId)").uppercased())
                                                .font(.system(size: 12, weight: .black))
                                                .foregroundStyle(isExpanded ? AppTheme.acidLime : AppTheme.inkPrimary)
                                                .lineLimit(1)
                                            if stat.totalPentas > 0 {
                                                ReactBitsGlitchText("\(stat.totalPentas) PENTA", font: .system(size: 10.5, weight: .black, design: .monospaced), color: AppTheme.canvas)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(AppTheme.acidLime)
                                            } else if stat.totalQuadras > 0 {
                                                EditorialTag("\(stat.totalQuadras) QUADRA", color: AppTheme.acidLime)
                                            }
                                        }
                                        Text("\(stat.games)G (\(stat.wins)W-\(stat.games - stat.wins)L)  •  \(String(format: "%.1f/%.1f/%.1f", stat.avgKills, stat.avgDeaths, stat.avgAssists)) (\(String(format: "%.2f", stat.kda)) KDA)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                    }
                                    .frame(minWidth: 160, alignment: .leading)
                                    Spacer(minLength: 10)
                                    HStack(spacing: 14) {
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text(String(format: "%.1f%% WR", stat.winRate))
                                                .font(.system(size: 13.5, weight: .black, design: .monospaced))
                                                .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                            if stat.avgKP > 0 {
                                                Text(String(format: "%.0f%% KP", stat.avgKP))
                                                    .font(.system(size: 10, design: .monospaced))
                                                    .foregroundStyle(AppTheme.inkMuted)
                                            }
                                        }
                                        .fixedSize()
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text("\(Int(stat.avgDamage).formatted()) DMG")
                                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                                .foregroundStyle(AppTheme.inkPrimary)
                                            Text("\(Int(stat.avgDPM).formatted())/m • \(Int(stat.avgDamagePer1kGold).formatted())/1kG • \(Int(stat.avgDamageTaken).formatted()) TKN")
                                                .font(.system(size: 9.5, design: .monospaced))
                                                .foregroundStyle(AppTheme.inkMuted)
                                        }
                                        .fixedSize()
                                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(isExpanded ? AppTheme.acidLime : AppTheme.inkMuted)
                                            .frame(width: 14)
                                    }
                                    .layoutPriority(1)
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background {
                                    ZStack(alignment: .trailing) {
                                        isExpanded ? AppTheme.surface : Color.clear
                                        if hoveredChampionStat?.championId == stat.championId,
                                           let hChamp = appState.staticData.championsById[stat.championId] {
                                            CachedRemoteImage(url: hChamp.splashURL) {
                                                Color.clear
                                            }
                                            .id(hChamp.id)
                                            .frame(width: 340)
                                            .clipped()
                                            .opacity(0.26)
                                            .mask(
                                                LinearGradient(
                                                    colors: [.clear, .black.opacity(0.65), .black],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .allowsHitTesting(false)
                                            .transition(.opacity)
                                        }
                                    }
                                    .clipped()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .onHover { hovering in
                                withAnimation(.easeOut(duration: 0.16)) {
                                    if hovering {
                                        hoveredChampionStat = stat
                                    } else if hoveredChampionStat?.championId == stat.championId {
                                        hoveredChampionStat = nil
                                    }
                                }
                            }

                            if isExpanded {
                                championDeepDiveDrawer(championId: stat.championId)
                                    .transition(.opacity)
                            }
                        }
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                        }
                    }
                }
            }
        }
    }

    private func championDeepDiveDrawer(championId: Int) -> some View {
        let report = MatchArchiveService.computeChampionDeepDive(championId: championId, matches: filteredMatches)

        return VStack(alignment: .leading, spacing: 12) {
            // Personal Record Strip for this Champion
            HStack(spacing: 12) {
                if let dmgRec = report.bestDamageGame {
                    EditorialTag(
                        "BEST DMG: \(dmgRec.damage.formatted()) (\(dmgRec.kills)/\(dmgRec.deaths)/\(dmgRec.assists))",
                        color: AppTheme.acidLime
                    )
                }
                if let kdaRec = report.bestKDAGame {
                    EditorialTag(
                        "BEST KDA GAME: \(kdaRec.kills)/\(kdaRec.deaths)/\(kdaRec.assists)",
                        color: AppTheme.inkPrimary
                    )
                }
                Spacer()
            }

            let bestAugsPanel = VStack(alignment: .leading, spacing: 7) {
                EditorialLabel("TOP AUGMENTS ON THIS CHAMP", color: AppTheme.acidLime)
                if report.bestAugments.isEmpty {
                    Text("No augment history yet.").font(.caption2).foregroundStyle(AppTheme.inkMuted)
                } else {
                    ForEach(report.bestAugments) { aug in
                        let name = appState.staticData.augmentsById[aug.augmentId]?.name ?? "Augment #\(aug.augmentId)"
                        HStack {
                            Text(name)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                                .lineLimit(1)
                            Spacer()
                            Text(String(format: "%.0f%% (%dG)", aug.winRate, aug.games))
                                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                .foregroundStyle(aug.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            let trapAndMatchupsPanel = VStack(alignment: .leading, spacing: 10) {
                if !report.trapAugments.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        EditorialLabel("TRAP AUGMENTS (LOW WR)", color: AppTheme.crimson)
                        ForEach(report.trapAugments) { aug in
                            let name = appState.staticData.augmentsById[aug.augmentId]?.name ?? "Augment #\(aug.augmentId)"
                            HStack {
                                Text(name)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppTheme.inkSecondary)
                                    .lineLimit(1)
                                Spacer()
                                Text(String(format: "%.0f%% (%dG)", aug.winRate, aug.games))
                                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(AppTheme.crimson)
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    EditorialLabel("HARDEST ENEMY MATCHUPS", color: AppTheme.crimson)
                    if report.hardestEnemies.isEmpty {
                        Text("No repeat counter matchups yet.").font(.caption2).foregroundStyle(AppTheme.inkMuted)
                    } else {
                        ForEach(report.hardestEnemies) { enemy in
                            let eChamp = appState.staticData.championsById[enemy.championId]
                            HStack(spacing: 6) {
                                ChampionAvatarView(champion: eChamp, size: 20)
                                Text((eChamp?.name ?? "#\(enemy.championId)").uppercased())
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(String(format: "%.0f%% WR VS (%dW-%dL)", enemy.winRate, enemy.wins, enemy.losses))
                                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(AppTheme.crimson)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(AppTheme.panel)
            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    bestAugsPanel
                    trapAndMatchupsPanel
                }
                VStack(alignment: .leading, spacing: 10) {
                    bestAugsPanel
                    trapAndMatchupsPanel
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(AppTheme.canvas)
    }

    private var championSortControls: some View {
        HStack(spacing: 6) {
            EditorialLabel("SORT:")
            HStack(spacing: 0) {
                ForEach(ChampionSortKey.allCases) { key in
                    let sel = champSort == key
                    Button {
                        if champSort == key {
                            champSortAscending.toggle()
                        } else {
                            champSort = key
                            champSortAscending = false
                        }
                    } label: {
                        Text(sel ? "\(key.rawValue) \(champSortAscending ? "↑" : "↓")" : key.rawValue)
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4.5)
                            .background(sel ? AppTheme.acidLime : AppTheme.surface)
                    }
                    .buttonStyle(.plain)
                }
            }
            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        }
    }

    // MARK: - 3) By Augment (Resolved Names + Icons + Sortable + Filterable)

    private var byAugmentView: some View {
        let stats = MatchArchiveService.aggregateByAugment(filteredMatches)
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
                let ordered: Bool
                switch augSort {
                case .games: ordered = lhs.games < rhs.games
                case .winRate: ordered = lhs.winRate < rhs.winRate
                case .avgDamage: ordered = lhs.avgDamage < rhs.avgDamage
                case .avgKDA: ordered = lhs.avgKDA < rhs.avgKDA
                case .name:
                    let lName = appState.staticData.augmentsById[lhs.augmentId]?.name ?? "Augment #\(lhs.augmentId)"
                    let rName = appState.staticData.augmentsById[rhs.augmentId]?.name ?? "Augment #\(rhs.augmentId)"
                    ordered = lName.localizedCaseInsensitiveCompare(rName) == .orderedAscending
                }
                return augSortAscending ? ordered : !ordered
            }

        return VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    augmentSortControls
                    augmentRarityStrip
                    minGamesStrip(selection: $augMinGames)
                    Spacer(minLength: 6)
                    searchInput(placeholder: "SEARCH AUGMENT...", text: $augSearch).frame(width: 185)
                }
                VStack(alignment: .leading, spacing: 8) {
                    augmentSortControls
                    HStack(spacing: 8) {
                        augmentRarityStrip
                        minGamesStrip(selection: $augMinGames)
                        Spacer()
                        searchInput(placeholder: "SEARCH...", text: $augSearch).frame(maxWidth: 165)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if stats.isEmpty {
                VStack(spacing: 8) {
                    EditorialLabel("NO MATCHING AUGMENTS")
                    Text("Try lowering the minimum games filter or click Settings → Force Refresh to update augment names.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.inkMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(stats) { stat in
                            let aug = appState.staticData.augmentsById[stat.augmentId]
                            let accent = aug.map { AppTheme.color(for: $0.rarity) } ?? AppTheme.inkSecondary

                            HStack(spacing: 12) {
                                if let iconURL = aug?.iconURL {
                                    AsyncImage(url: iconURL) { phase in
                                        if case .success(let img) = phase {
                                            img.resizable().scaledToFit()
                                        } else {
                                            Image(systemName: "bolt.shield.fill")
                                                .foregroundStyle(accent)
                                        }
                                    }
                                    .frame(width: 34, height: 34)
                                    .padding(4)
                                    .background(accent.opacity(0.12))
                                    .overlay(Rectangle().strokeBorder(accent.opacity(0.45), lineWidth: 1))
                                } else {
                                    ZStack {
                                        AppTheme.surface
                                        Text("#")
                                            .font(.system(size: 13, weight: .black, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkMuted)
                                    }
                                    .frame(width: 42, height: 42)
                                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        let rawAugName = aug?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                                        let displayAugName = rawAugName.isEmpty ? "AUGMENT #\(stat.augmentId)" : rawAugName
                                        Text(displayAugName.uppercased())
                                            .font(.system(size: 12, weight: .black))
                                            .foregroundStyle(AppTheme.inkPrimary)
                                            .lineLimit(1)
                                        if let aug {
                                            EditorialTag(aug.rarity.rawValue, color: accent)
                                        }
                                    }
                                    if let desc = aug?.description, !desc.isEmpty {
                                        Text(desc)
                                            .font(.caption2)
                                            .foregroundStyle(AppTheme.inkSecondary)
                                            .lineLimit(1)
                                    }
                                    Text("\(stat.games) GAMES (\(stat.wins)W-\(stat.games - stat.wins)L)  •  \(Int(stat.avgDamage).formatted()) AVG DMG  •  \(String(format: "%.2f", stat.avgKDA)) KDA")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkMuted)
                                }

                                Spacer(minLength: 8)

                                Text(String(format: "%.1f%% WR", stat.winRate))
                                    .font(.system(size: 14, weight: .black, design: .monospaced))
                                    .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                    .frame(width: 78, alignment: .trailing)

                                HStack(spacing: 4) {
                                    ForEach(stat.topChampionIds, id: \.self) { cid in
                                        ChampionAvatarView(champion: appState.staticData.championsById[cid], size: 28)
                                    }
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                        }
                    }
                }
            }
        }
    }

    private var augmentSortControls: some View {
        HStack(spacing: 6) {
            EditorialLabel("SORT:")
            HStack(spacing: 0) {
                ForEach(AugmentSortKey.allCases) { key in
                    let sel = augSort == key
                    Button {
                        if augSort == key {
                            augSortAscending.toggle()
                        } else {
                            augSort = key
                            augSortAscending = (key == .name)
                        }
                    } label: {
                        Text(sel ? "\(key.rawValue) \(augSortAscending ? "↑" : "↓")" : key.rawValue)
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4.5)
                            .background(sel ? AppTheme.acidLime : AppTheme.surface)
                    }
                    .buttonStyle(.plain)
                }
            }
            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        }
    }

    private var augmentRarityStrip: some View {
        HStack(spacing: 0) {
            rarityButton(label: "ALL", rarity: nil)
            rarityButton(label: "PRIS", rarity: .prismatic)
            rarityButton(label: "GOLD", rarity: .gold)
            rarityButton(label: "SILV", rarity: .silver)
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func rarityButton(label: String, rarity: AugmentRarity?) -> some View {
        let sel = augRarityFilter == rarity
        let color = rarity.map { AppTheme.color(for: $0) } ?? AppTheme.inkPrimary
        return Button {
            augRarityFilter = rarity
        } label: {
            Text(label)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 4.5)
                .background(sel ? color : AppTheme.surface)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 4) Duo & Rivals (Teammates/Friends + Nemesis/Rivalry Tracker)

    private var byFriendsView: some View {
        VStack(spacing: 0) {
            // Social Mode Toggle: Teammates vs Rivals
            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(SocialSubMode.allCases) { m in
                        let sel = socialSubMode == m
                        Button { socialSubMode = m } label: {
                            Text(m.rawValue)
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(sel ? AppTheme.acidLime : AppTheme.surface)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .background(AppTheme.panel)

            if socialSubMode == .friends {
                teammatesLedgerView
            } else {
                kryptoniteChampsLedgerView
            }
        }
    }

    private var teammatesLedgerView: some View {
        let stats = MatchArchiveService.aggregateByTeammate(filteredMatches, friends: appState.friends)
            .filter { stat in
                guard stat.games >= friendMinGames else { return false }
                if friendsOnlyFilter && !stat.isFriend { return false }
                if !friendSearch.isEmpty {
                    return stat.displayName.localizedCaseInsensitiveContains(friendSearch)
                }
                return true
            }
            .sorted { lhs, rhs in
                let ordered: Bool
                switch friendSort {
                case .games: ordered = lhs.games < rhs.games
                case .winRate: ordered = lhs.winRate < rhs.winRate
                case .avgKDA: ordered = lhs.avgKDA < rhs.avgKDA
                case .name: ordered = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
                }
                return friendSortAscending ? ordered : !ordered
            }

        return VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    friendSortControls
                    Toggle("FRIENDS ONLY", isOn: $friendsOnlyFilter)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                        .fixedSize()
                    minGamesStrip(selection: $friendMinGames)
                    Spacer(minLength: 8)
                    searchInput(placeholder: "SEARCH FRIEND / DUO...", text: $friendSearch).frame(width: 200)
                }
                VStack(alignment: .leading, spacing: 8) {
                    friendSortControls
                    HStack(spacing: 8) {
                        Toggle("FRIENDS ONLY", isOn: $friendsOnlyFilter)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                        minGamesStrip(selection: $friendMinGames)
                        Spacer()
                        searchInput(placeholder: "SEARCH...", text: $friendSearch).frame(maxWidth: 165)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if stats.isEmpty {
                VStack(spacing: 8) {
                    EditorialLabel("NO DUO / FRIEND TELEMETRY YET")
                    Text("Click SYNC ALL HISTORY to extract teammate records from your matches, or lower the minimum games filter.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.inkMuted)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(stats) { stat in
                            HStack(spacing: 12) {
                                Rectangle()
                                    .fill(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                    .frame(width: 3, height: 34)

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        PlayerNameActionMenu(stat.displayName, font: .system(size: 12, weight: .bold), color: AppTheme.inkPrimary)
                                        if stat.isFriend {
                                            EditorialTag("FRIEND", color: AppTheme.premadeColor)
                                        }
                                    }
                                    Text("\(stat.games) GAMES (\(stat.wins)W-\(stat.losses)L)  •  YOUR AVG \(String(format: "%.2f", stat.avgKDA)) KDA  •  \(Int(stat.avgDamage).formatted()) DMG")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }

                                Spacer(minLength: 8)

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(String(format: "%.1f%% WR", stat.winRate))
                                        .font(.system(size: 15, weight: .black, design: .monospaced))
                                        .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                    Text(stat.lastPlayedAt, style: .relative)
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkMuted)
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                        }
                    }
                }
            }
        }
    }

    private var kryptoniteChampsLedgerView: some View {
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
                let ordered: Bool
                switch friendSort {
                case .games, .avgKDA: ordered = lhs.games < rhs.games
                case .winRate: ordered = lhs.winRate < rhs.winRate
                case .name:
                    let lName = appState.staticData.championsById[lhs.championId]?.name ?? "#\(lhs.championId)"
                    let rName = appState.staticData.championsById[rhs.championId]?.name ?? "#\(rhs.championId)"
                    ordered = lName.localizedCaseInsensitiveCompare(rName) == .orderedAscending
                }
                return friendSortAscending ? ordered : !ordered
            }

        return VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    friendSortControls
                    minGamesStrip(selection: $friendMinGames)
                    Spacer(minLength: 8)
                    searchInput(placeholder: "SEARCH ENEMY CHAMP...", text: $friendSearch).frame(width: 200)
                }
                VStack(alignment: .leading, spacing: 8) {
                    friendSortControls
                    HStack {
                        minGamesStrip(selection: $friendMinGames)
                        Spacer()
                        searchInput(placeholder: "SEARCH...", text: $friendSearch).frame(maxWidth: 165)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if filtered.isEmpty {
                VStack(spacing: 8) {
                    EditorialLabel("NO ENEMY CHAMPION TELEMETRY YET")
                    Text("Click SYNC ALL HISTORY to index enemy team compositions from your matches, or lower the min games filter.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.inkMuted)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        if biggestKryptonite != nil || favMatchup != nil {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                                if let k = biggestKryptonite {
                                    recordCard(
                                        title: "BIGGEST KRYPTONITE (3+G)",
                                        value: String(format: "%.1f%% WR VS (%dW–%dL)", k.winRate, k.wins, k.losses),
                                        champId: k.championId,
                                        accent: AppTheme.crimson
                                    )
                                }
                                if let f = favMatchup, f.championId != biggestKryptonite?.championId {
                                    recordCard(
                                        title: "FAVORITE MATCHUP (3+G)",
                                        value: String(format: "%.1f%% WR VS (%dW–%dL)", f.winRate, f.wins, f.losses),
                                        champId: f.championId,
                                        accent: AppTheme.acidLime
                                    )
                                }
                            }
                            .padding(18)
                            .background(AppTheme.panel)

                            Rectangle().fill(AppTheme.hairline).frame(height: 1)
                        }

                        LazyVStack(spacing: 0) {
                            ForEach(filtered) { stat in
                                let champ = appState.staticData.championsById[stat.championId]
                                HStack(spacing: 12) {
                                    Rectangle()
                                        .fill(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                        .frame(width: 3, height: 38)

                                    ChampionAvatarView(champion: champ, size: 36, borderColor: AppTheme.hairlineStrong)

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 8) {
                                            Text((champ?.name ?? "#\(stat.championId)").uppercased())
                                                .font(.system(size: 12, weight: .black))
                                                .foregroundStyle(AppTheme.inkPrimary)
                                                .lineLimit(1)
                                            if stat.championId == biggestKryptonite?.championId {
                                                EditorialTag("KRYPTONITE", color: AppTheme.crimson, filled: true)
                                            } else if stat.championId == favMatchup?.championId {
                                                EditorialTag("FREE WIN", color: AppTheme.acidLime, filled: true)
                                            }
                                        }
                                        Text("ON ENEMY TEAM \(stat.games) TIMES  •  YOUR RECORD: \(stat.wins)W–\(stat.losses)L")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                    }

                                    Spacer(minLength: 8)

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(String(format: "%.1f%% WR", stat.winRate))
                                            .font(.system(size: 15, weight: .black, design: .monospaced))
                                            .foregroundStyle(stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson)
                                        Text("VS ENEMY")
                                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkMuted)
                                    }
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                            }
                        }
                    }
                }
            }
        }
    }

    private var friendSortControls: some View {
        HStack(spacing: 6) {
            EditorialLabel("SORT:")
            HStack(spacing: 0) {
                ForEach(FriendSortKey.allCases) { key in
                    let sel = friendSort == key
                    Button {
                        if friendSort == key {
                            friendSortAscending.toggle()
                        } else {
                            friendSort = key
                            friendSortAscending = (key == .name)
                        }
                    } label: {
                        Text(sel ? "\(key.rawValue) \(friendSortAscending ? "↑" : "↓")" : key.rawValue)
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4.5)
                            .background(sel ? AppTheme.acidLime : AppTheme.surface)
                    }
                    .buttonStyle(.plain)
                }
            }
            .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        }
    }

    // MARK: - Shared Components

    private func minGamesStrip(selection: Binding<Int>) -> some View {
        HStack(spacing: 0) {
            ForEach([1, 3, 5, 10], id: \.self) { count in
                let sel = selection.wrappedValue == count
                Button {
                    selection.wrappedValue = count
                } label: {
                    Text(count == 1 ? "ALL" : "\(count)+G")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4.5)
                        .background(sel ? AppTheme.inkPrimary : AppTheme.surface)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func searchInput(placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.caption2)
                .foregroundStyle(AppTheme.inkMuted)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func kpiCell(label: String, value: String, sub: String, accent: Color = AppTheme.inkPrimary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            EditorialLabel(label)
            MagicNumberTicker(
                value,
                font: .system(size: 24, weight: .black, design: .monospaced),
                color: accent
            )
            .lineLimit(1)
            Text(sub)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
    }

    private func microStatCard(label: String, value: String, accent: Color = AppTheme.inkPrimary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 16, weight: .black, design: .monospaced))
                .foregroundStyle(accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func recordCard(title: String, value: String, champId: Int, accent: Color = AppTheme.inkPrimary) -> some View {
        let champ = appState.staticData.championsById[champId]
        return HStack(spacing: 10) {
            ChampionAvatarView(champion: champ, size: 38, borderColor: AppTheme.hairlineStrong)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkMuted)
                Text(value)
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Text((champ?.name ?? "#\(champId)").uppercased())
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(AppTheme.surface)
        .cultCutoutCard(accent: AppTheme.acidLime)
        .skiperBracketFocus(accent: AppTheme.acidLime, cornerLength: 7)
    }

    private func textRecordCard(title: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
            FancyTextHighlighter(value, accent: accent, font: .system(size: 12, weight: .black))
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(AppTheme.surface)
        .cultCutoutCard(accent: accent)
        .skiperBracketFocus(accent: accent, cornerLength: 7)
    }

    private func matchLedgerRow(_ match: ArchivedMatch) -> some View {
        let champ = appState.staticData.championsById[match.championId]
        let resultColor = match.win ? AppTheme.acidLime : AppTheme.crimson
        let isExpanded = expandedMatchId == match.gameId
        let lobby = match.lobbySamples

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                expandedMatchId = isExpanded ? nil : match.gameId
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Rectangle()
                            .fill(resultColor)
                            .frame(width: 3, height: 40)

                        ChampionAvatarView(champion: champ, size: 38, borderColor: isExpanded ? AppTheme.acidLime : AppTheme.hairlineStrong)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text((champ?.name ?? "#\(match.championId)").uppercased())
                                    .font(.system(size: 12, weight: .black))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                EditorialTag(match.win ? "WIN" : "LOSS", color: resultColor, filled: match.win)
                                if match.pentaKills > 0 {
                                    EditorialTag("PENTAKILL", color: AppTheme.acidLime, filled: true)
                                } else if match.quadraKills > 0 {
                                    EditorialTag("QUADRA", color: AppTheme.acidLime)
                                }
                                if match.hasRichTelemetry && match.teamDamagePercentage >= 0.35 {
                                    EditorialTag("1v9", color: match.win ? AppTheme.acidLime : AppTheme.crimson)
                                }
                                if match.snowballsHit >= 10 {
                                    EditorialTag("❄ \(match.snowballsHit)", color: AppTheme.premadeColor)
                                }
                            }

                            HStack(spacing: 8) {
                                Text("\(match.kills) / \(match.deaths) / \(match.assists)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                Text("•").foregroundStyle(AppTheme.inkMuted)
                                Text("\(match.damageToChampions.formatted()) DMG (\(Int(match.damagePerMinute))/m)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                                if match.hasRichTelemetry && match.killParticipation > 0 {
                                    Text("• \(Int(match.killParticipation * 100))% KP")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkMuted)
                                }
                            }
                        }

                        Spacer(minLength: 8)

                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(formatDuration(match.durationSeconds))
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkSecondary)
                                if !lobby.isEmpty {
                                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(isExpanded ? AppTheme.acidLime : AppTheme.inkMuted)
                                }
                            }
                            Text(match.playedAt, style: .relative)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(AppTheme.inkMuted)
                        }
                    }

                    if !match.augmentIds.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 5) {
                                ForEach(match.augmentIds, id: \.self) { augId in
                                    if let aug = appState.staticData.augmentsById[augId] {
                                        EditorialTag(aug.name, color: AppTheme.color(for: aug.rarity))
                                    } else {
                                        EditorialTag("#\(augId)", color: AppTheme.inkMuted)
                                    }
                                }
                            }
                        }
                        .padding(.leading, 15)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(isExpanded ? AppTheme.surface : Color.clear)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // 10-Player Match Augment Breakdown Drawer
            if isExpanded {
                match10PlayerBreakdownDrawer(match: match, lobby: lobby)
            }
        }
        .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
    }

    private func match10PlayerBreakdownDrawer(match: ArchivedMatch, lobby: [LobbyPlayerSample]) -> some View {
        let allies = lobby.filter { $0.win == match.win }
        let enemies = lobby.filter { $0.win != match.win }

        return VStack(alignment: .leading, spacing: 10) {
            if lobby.isEmpty {
                Text("No 10-player lobby sample stored for this older match. Click Sync All History to enrich.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.inkMuted)
            } else {
                // Equal-Width 2-Column Team Breakdown (Fills 100% width on desktop, stacks on narrow screens)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        teamBreakdownColumn(
                            title: match.win ? "YOUR TEAM (VICTORY)" : "YOUR TEAM (DEFEAT)",
                            accent: match.win ? modeAccent : AppTheme.crimson,
                            players: allies,
                            myChampId: match.championId
                        )
                        .frame(maxWidth: .infinity)
                        teamBreakdownColumn(
                            title: match.win ? "ENEMY TEAM (DEFEAT)" : "ENEMY TEAM (VICTORY)",
                            accent: match.win ? AppTheme.crimson : modeAccent,
                            players: enemies,
                            myChampId: nil
                        )
                        .frame(maxWidth: .infinity)
                    }
                    VStack(spacing: 10) {
                        teamBreakdownColumn(
                            title: match.win ? "YOUR TEAM (VICTORY)" : "YOUR TEAM (DEFEAT)",
                            accent: match.win ? modeAccent : AppTheme.crimson,
                            players: allies,
                            myChampId: match.championId
                        )
                        teamBreakdownColumn(
                            title: match.win ? "ENEMY TEAM (DEFEAT)" : "ENEMY TEAM (VICTORY)",
                            accent: match.win ? AppTheme.crimson : modeAccent,
                            players: enemies,
                            myChampId: nil
                        )
                    }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(AppTheme.canvas)
    }

    private func teamBreakdownColumn(
        title: String,
        accent: Color,
        players: [LobbyPlayerSample],
        myChampId: Int?
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            EditorialLabel(title, color: accent)
            ForEach(Array(players.enumerated()), id: \.offset) { _, p in
                let c = appState.staticData.championsById[p.championId]
                let isMe = (myChampId == p.championId)
                HStack(alignment: .center, spacing: 8) {
                    ChampionAvatarView(champion: c, size: 24, borderColor: isMe ? AppTheme.acidLime : AppTheme.hairline)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text((c?.name ?? "#\(p.championId)").uppercased())
                                .font(.system(size: 10, weight: isMe ? .black : .bold))
                                .foregroundStyle(isMe ? AppTheme.acidLime : AppTheme.inkPrimary)
                            if isMe {
                                Text("YOU")
                                    .font(.system(size: 8, weight: .black, design: .monospaced))
                                    .foregroundStyle(AppTheme.canvas)
                                    .padding(.horizontal, 3)
                                    .background(AppTheme.acidLime)
                            }
                        }
                        if p.augmentIds.isEmpty {
                            Text("No augments")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(AppTheme.inkMuted)
                        } else {
                            let names = p.augmentIds.map { id in
                                appState.staticData.augmentsById[id]?.name ?? "#\(id)"
                            }.joined(separator: " • ")
                            Text(names)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(AppTheme.inkSecondary)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 3)
            }
        }
        .padding(10)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func formatDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

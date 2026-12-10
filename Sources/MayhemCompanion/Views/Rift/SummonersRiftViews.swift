import SwiftUI

// MARK: - Summoner's Rift Hub, Live 5v5 Role Cockpit & SR Champ Select

public struct SummonersRiftHubView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedRoleFilter: String = "ALL"

    private let roles = ["ALL", "TOP", "JUNGLE", "MID", "BOT", "SUP"]
    @Namespace private var subTabNS

    public init() {}

    private var srMatches: [ArchivedMatch] {
        appState.archiveStore.matches.filter(\.isSummonersRift)
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                riftHeroBanner
                rankedAndSessionStrip

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                if let session = appState.champSelectSession {
                    riftChampSelectSection(session: session)
                } else if let liveGame = appState.liveGameSession {
                    riftLiveMatchSection(liveGame: liveGame)
                } else {
                    riftDashboardBody
                }
            }
        }
        .background(AppTheme.canvas)
    }

    private var riftHeroBanner: some View {
        let activeChampId: Int = {
            if let cs = appState.champSelectSession?.localPlayer?.championId, cs > 0 { return cs }
            if let lg = appState.liveGameSession?.localChampionId, lg > 0 { return lg }
            if let last = srMatches.first?.championId, last > 0 { return last }
            return appState.championMasteryById.values.max(by: { $0.points < $1.points })?.championId ?? 157
        }()
        let champ = appState.staticData.championsById[activeChampId]
        let overview = MatchArchiveService.computeRiftOverviewMetrics(srMatches)
        let solo = appState.localRankedStats?.soloDuo
        let flex = appState.localRankedStats?.flex

        var badges: [(String, Color)] = []
        if let solo {
            badges.append(("Solo/Duo · \(solo.displayRank)", AppTheme.riftGold))
        }
        if let flex {
            badges.append(("Flex · \(flex.displayRank)", AppTheme.cyan))
        }
        if overview.totalGames > 0 {
            badges.append((String(format: "%.1f%% WR (%dG)", overview.winRate, overview.totalGames), overview.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson))
            badges.append((String(format: "%.1f CS/m", overview.avgCSPerMin), AppTheme.inkPrimary))
        } else if solo == nil && flex == nil {
            badges.append(("Summoner's Rift", AppTheme.riftGold))
        }

        return HextechSplashHeroBanner(
            champion: champ,
            title: appState.liveGameSession != nil ? (champ?.name ?? "In Game") : (appState.currentSummoner?.riotIdDisplay ?? "Summoner's Rift"),
            badges: badges,
            subtitle: overview.totalGames > 0
                ? String(format: "Primary Lane: %@ · %.2f KDA · %.1f Vision/m", overview.primaryRole, overview.avgKDA, overview.avgVisionPerMin)
                : "Ranked Solo/Duo, Flex & Draft intelligence · Sync Archive to import your Summoner's Rift history",
            height: 148
        ) {
            HStack(spacing: 8) {
                Button(appState.isSyncingHistory ? "Syncing..." : "Sync Rift History") {
                    Task { await appState.syncHistoryFromClient() }
                }
                .buttonStyle(EditorialPrimaryButtonStyle(accent: AppTheme.riftGold))
                .disabled(!appState.isConnected || appState.isSyncingHistory)
            }
        }
    }

    private var rankedAndSessionStrip: some View {
        let overview = MatchArchiveService.computeRiftOverviewMetrics(srMatches)
        let todayStart = Calendar.current.startOfDay(for: Date())
        let todayGames = srMatches.filter { $0.playedAt >= todayStart }
        let todayWins = todayGames.filter(\.win).count
        let solo = appState.localRankedStats?.soloDuo
        let flex = appState.localRankedStats?.flex

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                riftKpiCell(
                    label: "Ranked Solo/Duo",
                    value: solo?.displayRank ?? "Unranked",
                    sub: solo?.recordSummary ?? "Connect League Client",
                    accent: AppTheme.riftGold
                )
                riftKpiCell(
                    label: "Ranked Flex",
                    value: flex?.displayRank ?? "Unranked",
                    sub: flex?.recordSummary ?? "No Flex games",
                    accent: AppTheme.cyan
                )
                riftKpiCell(
                    label: "Today's Rift Session",
                    value: todayGames.isEmpty ? "0 Games" : "\(todayWins)W – \(todayGames.count - todayWins)L",
                    sub: overview.currentStreak == 0 ? "Ready to climb" : (overview.currentStreak > 0 ? "+\(overview.currentStreak)W streak" : "\(overview.currentStreak)L streak"),
                    accent: todayWins >= (todayGames.count - todayWins) ? AppTheme.riftEmerald : AppTheme.crimson
                )
                riftKpiCell(
                    label: "Farm & Vision",
                    value: overview.totalGames > 0 ? String(format: "%.1f CS/m", overview.avgCSPerMin) : "—",
                    sub: overview.totalGames > 0 ? String(format: "%.1f Vision/m · %@ Avg DMG", overview.avgVisionPerMin, overview.avgDamage.formatted()) : "Sync history to track",
                    accent: AppTheme.inkPrimary
                )
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    riftKpiCell(label: "Ranked Solo/Duo", value: solo?.displayRank ?? "Unranked", sub: solo?.recordSummary ?? "—", accent: AppTheme.riftGold)
                    riftKpiCell(label: "Ranked Flex", value: flex?.displayRank ?? "Unranked", sub: flex?.recordSummary ?? "—", accent: AppTheme.cyan)
                }
                HStack(spacing: 0) {
                    riftKpiCell(label: "Today's Session", value: todayGames.isEmpty ? "0 Games" : "\(todayWins)W – \(todayGames.count - todayWins)L", sub: "Primary: \(overview.primaryRole)", accent: AppTheme.riftEmerald)
                    riftKpiCell(label: "Farm & Vision", value: overview.totalGames > 0 ? String(format: "%.1f CS/m", overview.avgCSPerMin) : "—", sub: String(format: "%.1f Vis/m", overview.avgVisionPerMin), accent: AppTheme.inkPrimary)
                }
            }
        }
        .background(AppTheme.panel)
    }

    private func riftChampSelectSection(session: ChampSelectSession) -> some View {
        let myTeam = session.myTeam
        let personalByChamp = Dictionary(uniqueKeysWithValues: MatchArchiveService.aggregateByChampion(srMatches).map { ($0.championId, $0) })

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                EditorialLabel("Summoner's Rift Champ Select", color: AppTheme.riftGold)
                Spacer()
                EditorialTag("\(myTeam.count) Players Locked/Hovering", color: AppTheme.riftEmerald)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 195), spacing: 12)], spacing: 12) {
                ForEach(Array(myTeam.enumerated()), id: \.offset) { idx, member in
                    let champ = appState.staticData.championsById[member.championId]
                    let stat = personalByChamp[member.championId]
                    let isMe = member.cellId == session.localPlayerCellId
                    let laneName = ["Top", "Jungle", "Mid", "Bot", "Support"][idx % 5]
                    let opggBest = appState.opggRankedEntries.first { $0.championId == member.championId }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            ChampionAvatarView(champion: champ, size: 46, borderColor: isMe ? AppTheme.riftGold : AppTheme.hairlineStrong)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(isMe ? "\(laneName) (You)" : laneName)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(isMe ? AppTheme.riftGold : AppTheme.inkSecondary)
                                Text(champ?.name ?? (member.championId > 0 ? "#\(member.championId)" : "Selecting..."))
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                        if let opggBest {
                            Text(String(format: "Ranked Meta: %@ · %.1f%% WR (%@)", opggBest.tierLabel, opggBest.winRate * 100.0, opggBest.position))
                                .font(.system(size: 10.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.riftGold)
                        }
                        if let stat {
                            Text(String(format: "Your SR: %.0f%% WR (%dG · %.2f KDA)", stat.winRate, stat.games, stat.kda))
                                .font(.system(size: 11, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(stat.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                        } else if let mastery = appState.championMasteryById[member.championId] {
                            Text("Mastery \(mastery.level) · \(mastery.points.formatted()) pts")
                                .font(.system(size: 11, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                    }
                    .padding(14)
                    .editorialPanel(background: isMe ? AppTheme.surface : AppTheme.panel, border: isMe ? AppTheme.riftGold : AppTheme.hairline)
                }
            }
        }
        .padding(20)
    }

    private func riftLiveMatchSection(liveGame: LiveGameSession) -> some View {
        let myEval = OPGGMetaService.evaluateTeamComp(
            championIds: liveGame.myTeamChampionIds,
            championsById: appState.staticData.championsById
        )

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                EditorialLabel("Live 5v5 Summoner's Rift Matchup", color: AppTheme.riftGold)
                Spacer()
                Button("Refresh Match") {
                    Task { await appState.refreshLiveGameSession() }
                }
                .buttonStyle(EditorialOutlineButtonStyle())
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    riftTeamColumn(title: "Your Team", ids: liveGame.myTeamChampionIds, accent: AppTheme.riftEmerald, localId: liveGame.localChampionId)
                    riftTeamColumn(title: "Enemy Team", ids: liveGame.enemyTeamChampionIds, accent: AppTheme.crimson, localId: 0)
                }
                VStack(spacing: 14) {
                    riftTeamColumn(title: "Your Team", ids: liveGame.myTeamChampionIds, accent: AppTheme.riftEmerald, localId: liveGame.localChampionId)
                    riftTeamColumn(title: "Enemy Team", ids: liveGame.enemyTeamChampionIds, accent: AppTheme.crimson, localId: 0)
                }
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Damage Profile")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Text(String(format: "AD %.0f%% · AP %.0f%% · Frontline %.0f%%", myEval.adSharePct, myEval.apSharePct, myEval.tankSharePct))
                        .font(.system(size: 13, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.inkPrimary)
                }
                Spacer()
                if !myEval.lacks.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(myEval.lacks, id: \.self) { lack in
                            EditorialTag("Low \(lack)", color: AppTheme.crimson)
                        }
                    }
                } else {
                    EditorialTag("Balanced Draft", color: AppTheme.riftEmerald)
                }
            }
            .padding(14)
            .editorialPanel()
        }
        .padding(20)
    }

    private func riftTeamColumn(title: String, ids: [Int], accent: Color, localId: Int) -> some View {
        let lanes = ["TOP", "JG", "MID", "BOT", "SUP"]
        return VStack(alignment: .leading, spacing: 10) {
            EditorialLabel(title, color: accent)
            ForEach(Array(ids.prefix(5).enumerated()), id: \.offset) { idx, cid in
                let champ = appState.staticData.championsById[cid]
                let isMe = cid == localId
                HStack(spacing: 10) {
                    Text(lanes[idx % 5])
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(AppTheme.inkMuted)
                        .frame(width: 34, alignment: .leading)
                    ChampionAvatarView(champion: champ, size: 36, borderColor: isMe ? AppTheme.riftGold : accent.opacity(0.65))
                    Text(champ?.name ?? "#\(cid)")
                        .font(.system(size: 13, weight: isMe ? .bold : .semibold))
                        .foregroundStyle(isMe ? AppTheme.riftGold : AppTheme.inkPrimary)
                    Spacer()
                    if let mastery = appState.championMasteryById[cid], isMe {
                        EditorialTag("M\(mastery.level)", color: AppTheme.riftGold)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .editorialPanel(background: AppTheme.panel, border: accent.opacity(0.45))
    }

    private var riftDashboardBody: some View {
        let roleStats = MatchArchiveService.aggregateByRiftRole(srMatches)
        let filteredByRole = selectedRoleFilter == "ALL" ? srMatches : srMatches.filter { $0.normalizedRole == selectedRoleFilter }
        let topChamps = Array(MatchArchiveService.aggregateByChampion(filteredByRole).sorted { $0.games > $1.games }.prefix(8))

        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    EditorialLabel("Role Performance Breakdown", color: AppTheme.riftGold)
                    Spacer()
                    HStack(spacing: 0) {
                        ForEach(roles, id: \.self) { r in
                            let sel = selectedRoleFilter == r
                            Button(r) {
                                withAnimation(.easeInOut(duration: 0.16)) { selectedRoleFilter = r }
                            }
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(sel ? AppTheme.riftGold : AppTheme.surface)
                            .buttonStyle(.plain)
                        }
                    }
                    .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
                }

                if roleStats.isEmpty {
                    VStack(spacing: 10) {
                        Text("No Summoner's Rift matches synced yet")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(AppTheme.inkPrimary)
                        Text("Click Sync Rift History above to import your Ranked Solo, Flex, and Draft games from Riot SGP.")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    .padding(28)
                    .frame(maxWidth: .infinity)
                    .editorialPanel()
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
                        ForEach(roleStats) { rs in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(rs.role)
                                        .font(.system(size: 13, weight: .black))
                                        .foregroundStyle(AppTheme.riftGold)
                                    Spacer()
                                    Text("\(rs.games)G")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Text(String(format: "%.1f%% WR", rs.winRate))
                                    .font(.system(size: 20, weight: .black))
                                    .monospacedDigit()
                                    .foregroundStyle(rs.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                Text(String(format: "%.2f KDA · %.1f CS/m · %.0f Vis", rs.avgKDA, rs.avgCSPerMin, rs.avgVision))
                                    .font(.system(size: 11, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                            .padding(14)
                            .editorialPanel(background: AppTheme.panel, border: selectedRoleFilter == rs.role ? AppTheme.riftGold : AppTheme.hairline)
                        }
                    }
                }
            }

            if !topChamps.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    EditorialLabel("Your Champion Pool (\(selectedRoleFilter))", color: AppTheme.inkPrimary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                        ForEach(topChamps) { stat in
                            let champ = appState.staticData.championsById[stat.championId]
                            HStack(spacing: 12) {
                                ChampionAvatarView(champion: champ, size: 42, borderColor: stat.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(champ?.name ?? "#\(stat.championId)")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    Text(String(format: "%dW – %dL · %.2f KDA", stat.wins, stat.games - stat.wins, stat.kda))
                                        .font(.system(size: 11.5))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Spacer()
                                Text(String(format: "%.0f%%", stat.winRate))
                                    .font(.system(size: 15, weight: .black))
                                    .monospacedDigit()
                                    .foregroundStyle(stat.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                            }
                            .padding(12)
                            .editorialPanel()
                        }
                    }
                }
            }
        }
        .padding(20)
    }

    private func riftKpiCell(label: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.inkSecondary)
            Text(value)
                .font(.system(size: 20, weight: .black))
                .monospacedDigit()
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
    }
}

// MARK: - Summoner's Rift Full-Depth Match Archive (Overview · By Role · By Champion · Duo & Kryptonite · Insights)

public struct SummonersRiftArchiveView: View {
    public enum SubTab: String, CaseIterable, Identifiable {
        case overview = "OVERVIEW"
        case byRole = "BY ROLE"
        case byChampion = "BY CHAMPION"
        case social = "DUO & KRYPTONITE"
        case insights = "INSIGHTS & DNA"
        public var id: String { rawValue }
    }

    public enum QueueFilter: String, CaseIterable, Identifiable {
        case all = "ALL"
        case ranked = "RANKED"
        case solo = "SOLO/DUO"
        case flex = "FLEX"
        public var id: String { rawValue }
    }

    public enum ResultFilter: String, CaseIterable, Identifiable {
        case all = "ALL"
        case wins = "WINS"
        case losses = "LOSSES"
        public var id: String { rawValue }
    }

    public enum MatchSortKey: String, CaseIterable, Identifiable {
        case newest = "NEWEST"
        case damage = "DAMAGE"
        case csPerMin = "CS/M"
        case vision = "VISION"
        case kills = "KILLS"
        public var id: String { rawValue }
    }

    public enum ChampSortKey: String, CaseIterable, Identifiable {
        case games = "GAMES"
        case winRate = "WIN RATE"
        case kda = "KDA"
        case csPerMin = "CS/M"
        case avgDamage = "AVG DMG"
        case dpm = "DPM"
        public var id: String { rawValue }
    }

    public enum SocialMode: String, CaseIterable, Identifiable {
        case friends = "TEAMMATES & DUOS"
        case kryptonite = "KRYPTONITE CHAMPS"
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
    @State private var expandedMatchId: Int64? = nil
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

    private let roles = ["ALL", "TOP", "JUNGLE", "MID", "BOT", "SUP"]
    @Namespace private var subTabNS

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

    public var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    subTabStrip
                    queueFilterStrip
                    Spacer(minLength: 8)
                    syncControls
                }
                VStack(alignment: .leading, spacing: 8) {
                    ScrollView(.horizontal, showsIndicators: false) { subTabStrip }
                    HStack {
                        queueFilterStrip
                        Spacer()
                        syncControls
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if appState.activeArchiveMatches.filter(\.isSummonersRift).isEmpty {
                emptyRiftArchiveState
            } else {
                Group {
                    switch selectedSubTab {
                    case .overview:
                        overviewSubTab
                    case .byRole:
                        byRoleSubTab
                    case .byChampion:
                        byChampionSubTab
                    case .social:
                        socialSubTab
                    case .insights:
                        insightsSubTab
                    }
                }
                .id(selectedSubTab)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.16), value: selectedSubTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(AppTheme.canvas)
    }

    private var subTabStrip: some View {
        HStack(spacing: 0) {
            ForEach(Array(SubTab.allCases.enumerated()), id: \.element.id) { idx, tab in
                SavilleSegmentButton(
                    tab.rawValue,
                    isSelected: selectedSubTab == tab,
                    accent: AppTheme.riftGold,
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

    private var queueFilterStrip: some View {
        HStack(spacing: 0) {
            ForEach(QueueFilter.allCases) { q in
                let sel = queueFilter == q
                Button(q.rawValue) { queueFilter = q }
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.inkPrimary : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var syncControls: some View {
        HStack(spacing: 8) {
            EditorialTag("\(baseRiftMatches.count) GAMES", color: AppTheme.riftGold)
            Button(appState.isSyncingHistory ? "Syncing..." : "Sync SGP") {
                Task { await appState.syncHistoryFromClient() }
            }
            .buttonStyle(EditorialPrimaryButtonStyle(accent: AppTheme.riftGold))
            .disabled(!appState.isConnected || appState.isSyncingHistory)
        }
    }

    private var emptyRiftArchiveState: some View {
        VStack(spacing: 10) {
            Spacer()
            Text("No Summoner's Rift matches archived yet")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.inkPrimary)
            Text("Click Sync SGP to import your Ranked Solo/Duo, Ranked Flex, and Normal Draft match history with CS/min, Vision, Role Matrix, and Kryptonite analytics.")
                .font(.system(size: 12.5))
                .foregroundStyle(AppTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
            Spacer()
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 1) OVERVIEW

    private var overviewSubTab: some View {
        let riftMetrics = MatchArchiveService.computeRiftOverviewMetrics(baseRiftMatches)
        let general = MatchArchiveService.computeOverviewMetrics(baseRiftMatches)
        let bestCSMatch = baseRiftMatches.max(by: { $0.csPerMinute < $1.csPerMinute })
        let bestVisionMatch = baseRiftMatches.max(by: { $0.visionScore < $1.visionScore })

        let filteredMatches = baseRiftMatches.filter { m in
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

        let streakText = general.currentStreak >= 0 ? "+\(general.currentStreak)W" : "\(general.currentStreak)L"

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Role Strip + 6 KPIs
                HStack {
                    roleStrip
                    Spacer()
                    if riftMetrics.totalGames > 0 {
                        Text("Primary Lane: \(riftMetrics.primaryRole) · Best Streak +\(general.bestWinStreak)W")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(AppTheme.riftGold)
                    }
                }

                // ObsidianUI Status Bars — Last 20 Rift Matches Form Strip
                ObsidianMatchFormStrip(
                    title: "RIFT RECENT FORM (LAST 20)",
                    matches: baseRiftMatches,
                    championsById: appState.staticData.championsById,
                    isArena: false,
                    accent: AppTheme.riftGold
                )

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    riftKPI("Games", "\(riftMetrics.totalGames)", "\(riftMetrics.wins)W – \(riftMetrics.losses)L · \(streakText)", AppTheme.inkPrimary)
                    riftKPI("Win Rate", riftMetrics.totalGames > 0 ? String(format: "%.1f%%", riftMetrics.winRate) : "—", String(format: "%.1f hrs played", Double(general.totalSecondsPlayed) / 3600.0), riftMetrics.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                    riftKPI("Avg KDA", riftMetrics.totalGames > 0 ? String(format: "%.2f", riftMetrics.avgKDA) : "—", String(format: "%.1f deaths/g · %.0f%% KP", general.avgDeaths, general.avgKillParticipation * 100.0), AppTheme.cyan)
                    riftKPI("Farm Pace", riftMetrics.totalGames > 0 ? String(format: "%.1f CS/m", riftMetrics.avgCSPerMin) : "—", bestCSMatch.map { String(format: "Peak %.1f CS/m", $0.csPerMinute) } ?? "—", AppTheme.riftGold)
                    riftKPI("Vision Pace", riftMetrics.totalGames > 0 ? String(format: "%.2f /m", riftMetrics.avgVisionPerMin) : "—", bestVisionMatch.map { "Peak \($0.visionScore) vision" } ?? "—", AppTheme.inkPrimary)
                    riftKPI("Avg Damage", riftMetrics.avgDamage.formatted(), "\(general.avgDPM.formatted()) DPM · \(general.avgDamagePer1kGold.formatted())/1kG", AppTheme.inkPrimary)
                }

                // Personal Hall of Fame Row
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 10)], spacing: 10) {
                    if let rec = general.highestDamageRecord {
                        let name = appState.staticData.championsById[rec.championId]?.name ?? "#\(rec.championId)"
                        hofMiniCard("Highest Damage", "\(rec.value.formatted()) DMG", name, AppTheme.riftGold)
                    }
                    if let rec = general.mostKillsRecord {
                        let name = appState.staticData.championsById[rec.championId]?.name ?? "#\(rec.championId)"
                        hofMiniCard("Most Kills", "\(rec.kills)/\(rec.deaths)/\(rec.assists)", name, AppTheme.riftEmerald)
                    }
                    if let m = bestCSMatch, m.cs > 0 {
                        let name = appState.staticData.championsById[m.championId]?.name ?? "#\(m.championId)"
                        hofMiniCard("Best CS / Min", String(format: "%.1f CS/m (%d CS)", m.csPerMinute, m.cs), name, AppTheme.cyan)
                    }
                    if let m = bestVisionMatch, m.visionScore > 0 {
                        let name = appState.staticData.championsById[m.championId]?.name ?? "#\(m.championId)"
                        hofMiniCard("Top Vision Control", "\(m.visionScore) Vision (\(m.wardsPlaced)W)", name, AppTheme.inkPrimary)
                    }
                }

                // Match Ledger Controls
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        EditorialLabel("Match Ledger (\(filteredMatches.count))", color: AppTheme.riftGold)
                        resultFilterStrip
                        matchSortStrip
                        Spacer()
                        searchBox("Filter champion/queue...", text: $matchSearch)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            EditorialLabel("Match Ledger (\(filteredMatches.count))", color: AppTheme.riftGold)
                            Spacer()
                            searchBox("Filter champion/queue...", text: $matchSearch)
                        }
                        HStack(spacing: 8) {
                            resultFilterStrip
                            matchSortStrip
                        }
                    }
                }

                VStack(spacing: 0) {
                    ForEach(filteredMatches.prefix(visibleMatchCount)) { m in
                        riftMatchRow(m)
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))

                if filteredMatches.count > visibleMatchCount {
                    HStack {
                        Spacer()
                        Button("Load More Matches (+50)") { visibleMatchCount += 50 }
                            .buttonStyle(EditorialOutlineButtonStyle())
                        Spacer()
                    }
                }
            }
            .padding(18)
        }
    }

    private func riftMatchRow(_ m: ArchivedMatch) -> some View {
        let champ = appState.staticData.championsById[m.championId]
        let resColor = m.win ? AppTheme.riftEmerald : AppTheme.crimson
        let isExpanded = expandedMatchId == m.gameId

        return VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    expandedMatchId = isExpanded ? nil : m.gameId
                }
            } label: {
                HStack(spacing: 12) {
                    Rectangle().fill(resColor).frame(width: 3, height: 38)
                    ChampionAvatarView(champion: champ, size: 38, borderColor: resColor)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) {
                            Text(champ?.name ?? "#\(m.championId)")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            EditorialTag(m.win ? "WIN" : "LOSS", color: resColor, filled: m.win)
                            EditorialTag(m.normalizedRole, color: AppTheme.riftGold)
                            Text(m.queueDisplayName)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                        Text(String(format: "%d/%d/%d (%.2f KDA) · %d CS (%.1f/m) · %d Vis · %@ DMG · %dm",
                                    m.kills, m.deaths, m.assists, m.kdaRatio,
                                    m.cs, m.csPerMinute, m.visionScore,
                                    m.damageToChampions.formatted(), m.durationSeconds / 60))
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    Spacer()
                    Text(m.playedAt, style: .relative)
                        .font(.system(size: 10.5))
                        .foregroundStyle(AppTheme.inkMuted)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppTheme.inkMuted)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(isExpanded ? AppTheme.surface : AppTheme.panel)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 8)], spacing: 8) {
                        detailChip("DPM", "\(Int(m.damagePerMinute).formatted())")
                        detailChip("DMG / 1k Gold", "\(Int(m.damagePer1kGold).formatted())")
                        detailChip("Team DMG %", m.teamDamagePercentage > 0 ? String(format: "%.1f%%", m.teamDamagePercentage * 100.0) : "—")
                        detailChip("Kill Part.", m.killParticipation > 0 ? String(format: "%.0f%%", m.killParticipation * 100.0) : "—")
                        detailChip("Turret DMG", m.damageToTurrets.formatted())
                        detailChip("Wards Placed", "\(m.wardsPlaced)")
                        detailChip("Tanked + Mitig.", m.totalTanked.formatted())
                        detailChip("CC Score", "\(m.timeCCingOthers)s")
                    }
                    if !m.teammates.isEmpty {
                        HStack(spacing: 6) {
                            EditorialLabel("Squad:", color: AppTheme.inkSecondary)
                            ForEach(m.teammates.prefix(4), id: \.puuid) { tm in
                                EditorialTag(tm.displayName, color: AppTheme.cyan)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(AppTheme.canvas.opacity(0.65))
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)
        }
    }

    // MARK: - 2) BY ROLE (5-Lane Matrix + Top Champions per Role)

    private var byRoleSubTab: some View {
        let allQueueMatches = appState.archiveStore.matches.filter(\.isSummonersRift).filter { m in
            switch queueFilter {
            case .all: return true
            case .ranked: return m.queueId == 420 || m.queueId == 440
            case .solo: return m.queueId == 420
            case .flex: return m.queueId == 440
            }
        }
        let roleStats = MatchArchiveService.aggregateByRiftRole(allQueueMatches)

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                EditorialLabel("Summoner's Rift 5-Lane Matrix", color: AppTheme.riftGold)

                ForEach(roleStats) { rs in
                    let laneMatches = allQueueMatches.filter { $0.normalizedRole == rs.role }
                    let topLaneChamps = Array(MatchArchiveService.aggregateByChampion(laneMatches).sorted { $0.games > $1.games }.prefix(4))

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            EditorialTag(rs.role, color: AppTheme.riftGold, filled: true)
                            Text("\(rs.games) Games · \(rs.wins)W – \(rs.games - rs.wins)L")
                                .font(.system(size: 13, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.inkPrimary)
                            Spacer()
                            Text(String(format: "%.1f%% WR", rs.winRate))
                                .font(.system(size: 18, weight: .black))
                                .monospacedDigit()
                                .foregroundStyle(rs.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(AppTheme.hairline)
                                Rectangle()
                                    .fill(rs.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                    .frame(width: geo.size.width * min(max(rs.winRate / 100.0, 0), 1))
                            }
                        }
                        .frame(height: 4)

                        HStack(spacing: 18) {
                            Text(String(format: "KDA: %.2f", rs.avgKDA)).foregroundStyle(AppTheme.cyan)
                            Text(String(format: "CS/m: %.1f", rs.avgCSPerMin)).foregroundStyle(AppTheme.riftGold)
                            Text(String(format: "Avg Vision: %.1f", rs.avgVision)).foregroundStyle(AppTheme.inkPrimary)
                            Text("Avg DMG: \(rs.avgDamage.formatted())").foregroundStyle(AppTheme.inkSecondary)
                            Spacer()
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .monospacedDigit()

                        if !topLaneChamps.isEmpty {
                            HStack(spacing: 10) {
                                ForEach(topLaneChamps) { cs in
                                    let champ = appState.staticData.championsById[cs.championId]
                                    HStack(spacing: 7) {
                                        ChampionAvatarView(champion: champ, size: 26, borderColor: cs.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(champ?.name ?? "#\(cs.championId)").font(.system(size: 11, weight: .bold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                                            Text(String(format: "%.0f%% (%dG)", cs.winRate, cs.games))
                                                .font(.system(size: 10, weight: .semibold))
                                                .monospacedDigit()
                                                .foregroundStyle(cs.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                        }
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .editorialPanel(background: AppTheme.surface, border: AppTheme.hairline)
                                }
                                Spacer()
                            }
                        }
                    }
                    .padding(14)
                    .editorialPanel()
                }
            }
            .padding(18)
        }
    }

    // MARK: - 3) BY CHAMPION (Sortable Table + Deep-Dive)

    private var byChampionSubTab: some View {
        let baseStats = MatchArchiveService.aggregateByChampion(baseRiftMatches)
        let grouped = Dictionary(grouping: baseRiftMatches, by: \.championId)

        let rows: [RiftChampionRow] = baseStats.compactMap { stat in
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

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    roleStrip
                    Spacer()
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        EditorialLabel("Rift Champions (\(rows.count))", color: AppTheme.riftGold)
                        minGamesStrip($champMinGames)
                        champSortStrip
                        Spacer()
                        searchBox("Filter champion...", text: $champSearch)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            EditorialLabel("Rift Champions (\(rows.count))", color: AppTheme.riftGold)
                            Spacer()
                            searchBox("Filter champion...", text: $champSearch)
                        }
                        HStack(spacing: 8) {
                            minGamesStrip($champMinGames)
                            champSortStrip
                        }
                    }
                }

                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Text("Champion").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Games").frame(width: 56, alignment: .trailing)
                        Text("Win Rate").frame(width: 70, alignment: .trailing)
                        Text("KDA").frame(width: 56, alignment: .trailing)
                        Text("CS/m").frame(width: 56, alignment: .trailing)
                        Text("Vision").frame(width: 52, alignment: .trailing)
                        Text("Avg DMG").frame(width: 78, alignment: .trailing)
                        Text("DPM").frame(width: 58, alignment: .trailing)
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(AppTheme.surface)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

                    ForEach(rows) { row in
                        let champ = appState.staticData.championsById[row.stat.championId]
                        let expanded = deepDiveChampionId == row.stat.championId
                        VStack(spacing: 0) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    deepDiveChampionId = expanded ? nil : row.stat.championId
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    ChampionAvatarView(champion: champ, size: 32, borderColor: row.stat.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                    Text(champ?.name ?? "#\(row.stat.championId)")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text("\(row.stat.games)").font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(AppTheme.inkPrimary).frame(width: 56, alignment: .trailing)
                                    Text(String(format: "%.1f%%", row.stat.winRate)).font(.system(size: 12.5, weight: .black)).monospacedDigit().foregroundStyle(row.stat.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson).frame(width: 70, alignment: .trailing)
                                    Text(String(format: "%.2f", row.stat.kda)).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(AppTheme.cyan).frame(width: 56, alignment: .trailing)
                                    Text(String(format: "%.1f", row.avgCSPerMin)).font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(AppTheme.riftGold).frame(width: 56, alignment: .trailing)
                                    Text(String(format: "%.0f", row.avgVision)).font(.system(size: 12)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).frame(width: 52, alignment: .trailing)
                                    Text(Int(row.stat.avgDamage).formatted()).font(.system(size: 12)).monospacedDigit().foregroundStyle(AppTheme.inkPrimary).frame(width: 78, alignment: .trailing)
                                    Text("\(Int(row.stat.avgDPM))").font(.system(size: 11.5)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).frame(width: 58, alignment: .trailing)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(expanded ? AppTheme.surface : AppTheme.panel)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if expanded {
                                riftChampionDeepDive(championId: row.stat.championId)
                            }
                            Rectangle().fill(AppTheme.hairline).frame(height: 1)
                        }
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
            }
            .padding(18)
        }
    }

    private func riftChampionDeepDive(championId: Int) -> some View {
        let report = MatchArchiveService.computeChampionDeepDive(championId: championId, matches: baseRiftMatches)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 16) {
                if let bestDmg = report.bestDamageGame {
                    EditorialMetricPill(label: "Best DMG", value: "\(bestDmg.damage.formatted()) (\(bestDmg.kills)/\(bestDmg.deaths)/\(bestDmg.assists))", valueColor: AppTheme.riftGold)
                }
                if let bestKDA = report.bestKDAGame {
                    EditorialMetricPill(label: "Best KDA", value: "\(bestKDA.kills)/\(bestKDA.deaths)/\(bestKDA.assists)", valueColor: AppTheme.riftEmerald)
                }
                Spacer()
            }
            if !report.hardestEnemies.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    EditorialLabel("Toughest Enemy Matchups", color: AppTheme.crimson)
                    HStack(spacing: 10) {
                        ForEach(report.hardestEnemies.prefix(5)) { enemy in
                            let c = appState.staticData.championsById[enemy.championId]
                            HStack(spacing: 6) {
                                ChampionAvatarView(champion: c, size: 24, borderColor: AppTheme.crimson)
                                Text(c?.name ?? "#\(enemy.championId)").font(.system(size: 11, weight: .bold)).foregroundStyle(AppTheme.inkPrimary)
                                Text(String(format: "%.0f%% (%dG)", enemy.winRate, enemy.games))
                                    .font(.system(size: 10.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(AppTheme.crimson)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .editorialPanel(background: AppTheme.panel, border: AppTheme.hairline)
                        }
                        Spacer()
                    }
                }
            }
        }
        .padding(14)
        .background(AppTheme.canvas.opacity(0.65))
    }

    // MARK: - 4) DUO & KRYPTONITE

    private var socialSubTab: some View {
        let teammates = MatchArchiveService.aggregateByTeammate(baseRiftMatches, friends: appState.friends)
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

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    HStack(spacing: 0) {
                        ForEach(SocialMode.allCases) { m in
                            let sel = socialMode == m
                            Button(m.rawValue) { socialMode = m }
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(sel ? AppTheme.riftGold : AppTheme.surface)
                                .buttonStyle(.plain)
                        }
                    }
                    .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

                    minGamesStrip($socialMinGames)

                    if socialMode == .friends {
                        Toggle("Friends Only", isOn: $friendsOnly)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }

                    Spacer()
                    searchBox(socialMode == .friends ? "Search teammate..." : "Search enemy champ...", text: $socialSearch)
                }

                if socialMode == .friends {
                    if teammates.isEmpty {
                        Text("No teammates match the current filter.").font(.system(size: 12.5)).foregroundStyle(AppTheme.inkSecondary).padding(24).frame(maxWidth: .infinity).editorialPanel()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(teammates.prefix(40)) { tm in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            PlayerNameActionMenu(tm.displayName, font: .system(size: 13, weight: .bold), color: AppTheme.inkPrimary)
                                            if tm.isFriend { EditorialTag("FRIEND", color: AppTheme.cyan) }
                                        }
                                        Text(String(format: "%dW – %dL · %.2f KDA · %@ Avg DMG", tm.wins, tm.losses, tm.avgKDA, Int(tm.avgDamage).formatted()))
                                            .font(.system(size: 11))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.inkSecondary)
                                    }
                                    Spacer()
                                    Text(String(format: "%.1f%% WR (%dG)", tm.winRate, tm.games))
                                        .font(.system(size: 13, weight: .black))
                                        .monospacedDigit()
                                        .foregroundStyle(tm.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(AppTheme.panel)
                                .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                            }
                        }
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                } else {
                    if kryptonite.isEmpty {
                        Text("No enemy champions meet the minimum games filter yet.").font(.system(size: 12.5)).foregroundStyle(AppTheme.inkSecondary).padding(24).frame(maxWidth: .infinity).editorialPanel()
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10)], spacing: 10) {
                            ForEach(kryptonite.prefix(30)) { enemy in
                                let c = appState.staticData.championsById[enemy.championId]
                                HStack(spacing: 10) {
                                    ChampionAvatarView(champion: c, size: 36, borderColor: enemy.winRate < 45 ? AppTheme.crimson : AppTheme.riftEmerald)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(c?.name ?? "#\(enemy.championId)").font(.system(size: 13, weight: .bold)).foregroundStyle(AppTheme.inkPrimary)
                                        Text("\(enemy.wins)W – \(enemy.losses)L vs enemy (\(enemy.games)G)")
                                            .font(.system(size: 11))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.inkSecondary)
                                    }
                                    Spacer()
                                    Text(String(format: "%.0f%%", enemy.winRate))
                                        .font(.system(size: 14, weight: .black))
                                        .monospacedDigit()
                                        .foregroundStyle(enemy.winRate < 45 ? AppTheme.crimson : AppTheme.riftEmerald)
                                }
                                .padding(12)
                                .editorialPanel()
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    // MARK: - 5) INSIGHTS & DNA (Playstyle DNA + Class Breakdown + 1v9 Carry Index + Tilt)

    private var insightsSubTab: some View {
        let dna = MatchArchiveService.computePlaystyleDNA(baseRiftMatches)
        let classes = MatchArchiveService.computeClassBreakdown(baseRiftMatches, championsById: appState.staticData.championsById)
        let carry = MatchArchiveService.computeCarryIndex(baseRiftMatches, threshold: 0.30)

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Playstyle Archetype + Tilt
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        dnaCard(dna).frame(maxWidth: .infinity)
                        tiltAndCarryCard(tilt: dna.sessionTilt, carry: carry).frame(maxWidth: .infinity)
                    }
                    VStack(spacing: 14) {
                        dnaCard(dna)
                        tiltAndCarryCard(tilt: dna.sessionTilt, carry: carry)
                    }
                }

                // Class Breakdown
                if !classes.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        EditorialLabel("Champion Class Performance", color: AppTheme.riftGold)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 195), spacing: 10)], spacing: 10) {
                            ForEach(classes) { cls in
                                let bestChamp = cls.bestChampionId.flatMap { appState.staticData.championsById[$0]?.name }
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(cls.role).font(.system(size: 12, weight: .black)).foregroundStyle(AppTheme.riftGold)
                                        Spacer()
                                        Text("\(cls.games)G").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary)
                                    }
                                    Text(String(format: "%.1f%% WR", cls.winRate))
                                        .font(.system(size: 18, weight: .black))
                                        .monospacedDigit()
                                        .foregroundStyle(cls.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                    if let bestChamp {
                                        Text("Best: \(bestChamp)")
                                            .font(.system(size: 11))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                    }
                                }
                                .padding(12)
                                .editorialPanel()
                            }
                        }
                    }
                }

                // Game Duration Curve
                VStack(alignment: .leading, spacing: 10) {
                    EditorialLabel("Win Rate by Match Duration", color: AppTheme.cyan)
                    HStack(spacing: 10) {
                        ForEach(dna.durationBuckets) { b in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(b.label).font(.system(size: 11, weight: .bold)).foregroundStyle(AppTheme.inkSecondary)
                                Text(b.games > 0 ? String(format: "%.0f%%", b.winRate) : "—")
                                    .font(.system(size: 17, weight: .black))
                                    .monospacedDigit()
                                    .foregroundStyle(b.games == 0 ? AppTheme.inkMuted : (b.winRate >= 50 ? AppTheme.riftEmerald : AppTheme.crimson))
                                Text("\(b.games)G").font(.system(size: 10.5)).monospacedDigit().foregroundStyle(AppTheme.inkMuted)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .editorialPanel()
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private func dnaCard(_ dna: PlaystyleDNA) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditorialLabel("Rift Playstyle DNA", color: AppTheme.riftGold)
            Text(dna.archetypeTitle)
                .font(.system(size: 20, weight: .black))
                .foregroundStyle(AppTheme.inkPrimary)
            Text(dna.archetypeSubtitle)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.inkSecondary)
            ForEach(dna.axes) { ax in
                HStack(spacing: 8) {
                    Text(ax.label).font(.system(size: 11, weight: .semibold)).foregroundStyle(AppTheme.inkPrimary).frame(width: 96, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.hairline)
                            Rectangle().fill(AppTheme.riftGold).frame(width: geo.size.width * min(max(ax.score, 0), 1))
                        }
                    }
                    .frame(height: 6)
                    Text(ax.rawLabel).font(.system(size: 10.5, weight: .bold)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).frame(width: 72, alignment: .trailing)
                }
            }
        }
        .padding(14)
        .editorialPanel()
    }

    private func tiltAndCarryCard(tilt: SessionTiltMetrics, carry: CarryIndexMetrics) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                EditorialLabel("Session Fatigue & Tilt", color: tilt.isWarning ? AppTheme.crimson : AppTheme.riftEmerald)
                Text(tilt.verdictTitle).font(.system(size: 16, weight: .black)).foregroundStyle(AppTheme.inkPrimary)
                Text(tilt.verdictSubtitle).font(.system(size: 11.5)).foregroundStyle(AppTheme.inkSecondary)
                HStack(spacing: 8) {
                    EditorialMetricPill(label: "Warm-up", value: String(format: "%.0f%% (%dG)", tilt.warmUpWR, tilt.warmUpGames), valueColor: AppTheme.cyan)
                    EditorialMetricPill(label: "Late Sess.", value: String(format: "%.0f%% (%dG)", tilt.lateSessionWR, tilt.lateSessionGames), valueColor: tilt.lateSessionWR >= 50 ? AppTheme.riftEmerald : AppTheme.crimson)
                }
                .padding(.top, 4)
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            VStack(alignment: .leading, spacing: 4) {
                EditorialLabel("1v9 Carry Index (≥30% Team DMG)", color: AppTheme.riftGold)
                Text(carry.hardCarryGames > 0
                     ? String(format: "%.0f%% WR in %d Hard-Carry Games · %d Painful Team Diffs", carry.hardCarryWR, carry.hardCarryGames, carry.teamDiffLosses)
                     : "Sync more Rift matches with rich telemetry to compute Carry Index.")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.inkPrimary)
            }
        }
        .padding(14)
        .editorialPanel()
    }

    // MARK: - Helpers

    private var roleStrip: some View {
        HStack(spacing: 0) {
            ForEach(roles, id: \.self) { r in
                let sel = roleFilter == r
                Button(r) { roleFilter = r }
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.riftGold : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var resultFilterStrip: some View {
        HStack(spacing: 0) {
            ForEach(ResultFilter.allCases) { f in
                let sel = resultFilter == f
                Button(f.rawValue) { resultFilter = f }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.riftGold : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var matchSortStrip: some View {
        HStack(spacing: 0) {
            ForEach(MatchSortKey.allCases) { k in
                let sel = matchSort == k
                Button(k.rawValue) { matchSort = k }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.inkPrimary : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var champSortStrip: some View {
        HStack(spacing: 0) {
            ForEach(ChampSortKey.allCases) { k in
                let sel = champSort == k
                Button(k.rawValue) { champSort = k }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.riftGold : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func minGamesStrip(_ binding: Binding<Int>) -> some View {
        HStack(spacing: 0) {
            ForEach([1, 2, 3, 5], id: \.self) { n in
                let sel = binding.wrappedValue == n
                Button("\(n)+G") { binding.wrappedValue = n }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.inkPrimary : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func riftKPI(_ label: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11, weight: .semibold)).foregroundStyle(AppTheme.inkSecondary)
            Text(value).font(.system(size: 19, weight: .black)).monospacedDigit().foregroundStyle(color).lineLimit(1)
            Text(sub).font(.system(size: 10.5)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .editorialPanel()
    }

    private func hofMiniCard(_ label: String, _ value: String, _ champ: String, _ color: Color) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(AppTheme.inkSecondary)
                Text(value).font(.system(size: 13.5, weight: .black)).monospacedDigit().foregroundStyle(color)
                Text(champ).font(.system(size: 11, weight: .bold)).foregroundStyle(AppTheme.inkPrimary)
            }
            Spacer()
        }
        .padding(11)
        .editorialPanel()
    }

    private func detailChip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10, weight: .semibold)).foregroundStyle(AppTheme.inkMuted)
            Text(value).font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(AppTheme.inkPrimary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .editorialPanel(background: AppTheme.panel, border: AppTheme.hairline)
    }

    private func searchBox(_ placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.inkMuted).font(.caption)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 11.5))
                .frame(width: 155)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .editorialPanel(background: AppTheme.surface, border: AppTheme.hairlineStrong)
    }
}

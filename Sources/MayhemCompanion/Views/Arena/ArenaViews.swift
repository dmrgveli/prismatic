import SwiftUI

// MARK: - Arena (2v2v2v2) Hub, Live Duo Cockpit & Arena Champ Select

public struct ArenaHubView: View {
    @Environment(AppState.self) private var appState
    @State private var augmentSearch: String = ""
    @State private var selectedRarity: AugmentRarity? = nil

    public init() {}

    private var arenaMatches: [ArchivedMatch] {
        appState.archiveStore.matches.filter(\.isArena)
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                arenaHeroBanner
                arenaKPITopStrip

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                if let session = appState.champSelectSession {
                    arenaChampSelectSection(session: session)
                } else {
                    arenaDashboardBody
                }
            }
        }
        .background(AppTheme.canvas)
    }

    private var arenaHeroBanner: some View {
        let activeChampId: Int = {
            if let cs = appState.champSelectSession?.localPlayer?.championId, cs > 0 { return cs }
            if let lg = appState.liveGameSession?.localChampionId, lg > 0 { return lg }
            if let last = arenaMatches.first?.championId, last > 0 { return last }
            return appState.championMasteryById.values.max(by: { $0.points < $1.points })?.championId ?? 234
        }()
        let champ = appState.staticData.championsById[activeChampId]
        let metrics = MatchArchiveService.computeArenaOverviewMetrics(arenaMatches)

        var badges: [(String, Color)] = []
        if metrics.totalGames > 0 {
            badges.append((String(format: "Avg #%.2f", metrics.avgPlacement), AppTheme.arenaViolet))
            badges.append((String(format: "%.0f%% Top 4", metrics.top4Rate), AppTheme.cyan))
            badges.append(("\(metrics.firstPlaces) Crowns (#1)", AppTheme.riftGold))
        } else {
            badges.append(("2v2v2v2 Arena", AppTheme.arenaViolet))
            badges.append(("Prismatic Augments", AppTheme.arenaMagenta))
        }

        return HextechSplashHeroBanner(
            champion: champ,
            title: appState.liveGameSession != nil ? (champ?.name ?? "Arena Match") : "Arena · 2v2v2v2",
            badges: badges,
            subtitle: metrics.totalGames > 0
                ? String(format: "%d Arena Matches · %.1f%% 1st Place Rate · %.2f Avg KDA", metrics.totalGames, metrics.firstRate, metrics.avgKDA)
                : "Placement distribution, duo partner chemistry, and Arena Augment codex",
            height: 148
        ) {
            Button(appState.isSyncingHistory ? "Syncing..." : "Sync Arena History") {
                Task { await appState.syncHistoryFromClient() }
            }
            .buttonStyle(EditorialPrimaryButtonStyle(accent: AppTheme.arenaViolet))
            .disabled(!appState.isConnected || appState.isSyncingHistory)
        }
    }

    private var arenaKPITopStrip: some View {
        let m = MatchArchiveService.computeArenaOverviewMetrics(arenaMatches)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                arenaKpiCell("Avg Placement", m.totalGames > 0 ? String(format: "#%.2f", m.avgPlacement) : "—", "\(m.totalGames) total games", AppTheme.arenaViolet)
                arenaKpiCell("Top 4 Rate", m.totalGames > 0 ? String(format: "%.1f%%", m.top4Rate) : "—", "\(m.top4Count) top-4 finishes", AppTheme.cyan)
                arenaKpiCell("1st Place Crowns", "\(m.firstPlaces)", m.totalGames > 0 ? String(format: "%.1f%% crown rate", m.firstRate) : "Sync to track", AppTheme.riftGold)
                arenaKpiCell("Avg Combat", m.totalGames > 0 ? "\(m.avgDamage.formatted()) DMG" : "—", String(format: "%.2f KDA", m.avgKDA), AppTheme.inkPrimary)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    arenaKpiCell("Avg Placement", m.totalGames > 0 ? String(format: "#%.2f", m.avgPlacement) : "—", "\(m.totalGames)G", AppTheme.arenaViolet)
                    arenaKpiCell("Top 4 Rate", m.totalGames > 0 ? String(format: "%.1f%%", m.top4Rate) : "—", "\(m.top4Count) top-4", AppTheme.cyan)
                }
                HStack(spacing: 0) {
                    arenaKpiCell("1st Crowns", "\(m.firstPlaces)", String(format: "%.1f%%", m.firstRate), AppTheme.riftGold)
                    arenaKpiCell("Avg Combat", m.totalGames > 0 ? "\(m.avgDamage.formatted())" : "—", String(format: "%.2f KDA", m.avgKDA), AppTheme.inkPrimary)
                }
            }
        }
        .background(AppTheme.panel)
    }

    private func arenaChampSelectSection(session: ChampSelectSession) -> some View {
        let localId = session.localPlayer?.championId ?? 0
        let duoMembers = session.myTeam.prefix(2)

        return VStack(alignment: .leading, spacing: 16) {
            EditorialLabel("Arena Duo Champ Select", color: AppTheme.arenaViolet)
            HStack(spacing: 14) {
                ForEach(Array(duoMembers.enumerated()), id: \.offset) { _, member in
                    let champ = appState.staticData.championsById[member.championId]
                    let isMe = member.championId == localId && member.cellId == session.localPlayerCellId
                    let opgg = appState.opggArenaChampions.first { $0.championId == member.championId }
                    HStack(spacing: 12) {
                        ChampionAvatarView(champion: champ, size: 52, borderColor: isMe ? AppTheme.arenaViolet : AppTheme.arenaMagenta)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isMe ? "Your Pick" : "Duo Partner")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(isMe ? AppTheme.arenaViolet : AppTheme.arenaMagenta)
                            Text(champ?.name ?? (member.championId > 0 ? "#\(member.championId)" : "Selecting..."))
                                .font(.system(size: 16, weight: .black))
                                .foregroundStyle(AppTheme.inkPrimary)
                            if let opgg {
                                Text(String(format: "Meta: %@ · %.1f%% Top 4 · #%.2f Avg", opgg.tierLabel, opgg.top4Rate * 100.0, opgg.avgPlacement))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .editorialPanel(background: AppTheme.panel, border: isMe ? AppTheme.arenaViolet : AppTheme.hairlineStrong)
                }
            }

            arenaAugmentQuickLookup
        }
        .padding(20)
    }

    private var arenaDashboardBody: some View {
        let metrics = MatchArchiveService.computeArenaOverviewMetrics(arenaMatches)
        let duos = Array(MatchArchiveService.aggregateArenaDuos(arenaMatches).prefix(6))
        let topChamps = Array(MatchArchiveService.aggregateByChampion(arenaMatches).sorted { $0.games > $1.games }.prefix(6))
        let maxBucket = max(metrics.placementHistogram.max() ?? 1, 1)

        return VStack(alignment: .leading, spacing: 18) {
            // 1) Placement Distribution Chart (1st – 8th) + Best Arena Duo Partners
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    placementHistogramCard(metrics: metrics, maxBucket: maxBucket)
                        .frame(maxWidth: .infinity)
                    duoPartnersCard(duos: duos)
                        .frame(width: 340)
                }
                VStack(spacing: 14) {
                    placementHistogramCard(metrics: metrics, maxBucket: maxBucket)
                    duoPartnersCard(duos: duos)
                }
            }

            // 2) Best Arena Champions
            if !topChamps.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    EditorialLabel("Your Top Arena Champions", color: AppTheme.arenaViolet)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                        ForEach(topChamps) { stat in
                            let champ = appState.staticData.championsById[stat.championId]
                            HStack(spacing: 12) {
                                ChampionAvatarView(champion: champ, size: 42, borderColor: AppTheme.arenaViolet)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(champ?.name ?? "#\(stat.championId)")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    Text(String(format: "%dG · %.2f KDA · %@ DMG", stat.games, stat.kda, Int(stat.avgDamage).formatted()))
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Spacer()
                                Text(String(format: "%.0f%%", stat.winRate))
                                    .font(.system(size: 15, weight: .black))
                                    .monospacedDigit()
                                    .foregroundStyle(stat.winRate >= 50 ? AppTheme.arenaViolet : AppTheme.crimson)
                            }
                            .padding(12)
                            .editorialPanel()
                            .reactBitsSpotlight(color: AppTheme.arenaViolet, radius: 130)
                        }
                    }
                }
            }

            // 3) Clean Named Arena Augment Codex
            arenaAugmentQuickLookup
        }
        .padding(20)
    }

    private func placementHistogramCard(metrics: ArenaOverviewMetrics, maxBucket: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                EditorialLabel("Placement Distribution (#1 – #8)", color: AppTheme.arenaViolet)
                Spacer()
                Text(metrics.totalGames > 0 ? "Top 4 = Win" : "Sync SGP to populate")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.inkSecondary)
            }

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(0..<8, id: \.self) { idx in
                    let count = metrics.placementHistogram[idx]
                    let ratio = Double(count) / Double(maxBucket)
                    let barColor: Color = idx == 0 ? AppTheme.riftGold : (idx < 4 ? AppTheme.arenaViolet : AppTheme.hairlineStrong)

                    VStack(spacing: 6) {
                        Text("\(count)")
                            .font(.system(size: 11, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(count > 0 ? AppTheme.inkPrimary : AppTheme.inkMuted)

                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                Rectangle()
                                    .fill(barColor)
                                    .frame(height: max(geo.size.height * ratio, count > 0 ? 8 : 2))
                            }
                        }
                        .frame(height: 110)

                        Text("#\(idx + 1)")
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(idx == 0 ? AppTheme.riftGold : (idx < 4 ? AppTheme.inkPrimary : AppTheme.inkMuted))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }

    private func duoPartnersCard(duos: [ArenaDuoStat]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditorialLabel("Best Arena Duo Partners", color: AppTheme.arenaMagenta)
            if duos.isEmpty {
                Text("Play Arena with friends and click Sync Arena History to track duo placements.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .padding(.vertical, 12)
            } else {
                ForEach(duos) { duo in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            PlayerNameActionMenu(duo.displayName, font: .system(size: 12.5, weight: .bold), color: AppTheme.inkPrimary)
                            Text(String(format: "%dG · %d Crowns · %.0f%% Top 4", duo.games, duo.firstPlaces, duo.top4Rate))
                                .font(.system(size: 11))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                        Spacer()
                        Text(String(format: "#%.1f", duo.avgPlacement))
                            .font(.system(size: 14, weight: .black))
                            .monospacedDigit()
                            .foregroundStyle(duo.avgPlacement <= 3.5 ? AppTheme.riftGold : AppTheme.arenaViolet)
                    }
                    .padding(.vertical, 4)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .editorialPanel()
    }

    private var arenaAugmentQuickLookup: some View {
        let allAugs = appState.staticData.namedArenaAugmentsSorted.filter { aug in
            if let r = selectedRarity, aug.rarity != r { return false }
            if !augmentSearch.isEmpty {
                return aug.name.localizedCaseInsensitiveContains(augmentSearch)
                    || aug.description.localizedCaseInsensitiveContains(augmentSearch)
            }
            return true
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                EditorialLabel("Arena Augment Codex (\(allAugs.count))", color: AppTheme.arenaViolet)
                Spacer()
                HStack(spacing: 0) {
                    ForEach([nil, AugmentRarity.prismatic, .gold, .silver], id: \.self) { r in
                        let sel = selectedRarity == r
                        Button(r?.rawValue ?? "All") { selectedRarity = r }
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(sel ? (r.map { AppTheme.color(for: $0) } ?? AppTheme.arenaViolet) : AppTheme.surface)
                            .buttonStyle(.plain)
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.inkMuted).font(.caption)
                    TextField("Search augments...", text: $augmentSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .frame(width: 150)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .editorialPanel(background: AppTheme.surface, border: AppTheme.hairlineStrong)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 10)], spacing: 10) {
                ForEach(allAugs.prefix(18)) { aug in
                    let rColor = AppTheme.color(for: aug.rarity)
                    HStack(alignment: .top, spacing: 10) {
                        MetaRemoteIcon(url: aug.iconURL, size: 36, borderColor: rColor, fallbackText: "AU")
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(aug.name)
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(AppTheme.inkPrimary)
                                    .lineLimit(1)
                                Spacer()
                                EditorialTag(aug.rarity.rawValue, color: rColor)
                            }
                            if !aug.description.isEmpty {
                                Text(aug.description)
                                    .font(.system(size: 11))
                                    .foregroundStyle(AppTheme.inkSecondary)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .padding(10)
                    .editorialPanel(background: AppTheme.surface, border: AppTheme.hairline)
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }

    private func arenaKpiCell(_ label: String, _ value: String, _ sub: String, _ accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.inkSecondary)
            Text(value)
                .font(.system(size: 20, weight: .black))
                .monospacedDigit()
                .foregroundStyle(accent)
                .lineLimit(1)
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

// MARK: - Arena Full-Depth Match Archive (Overview · By Champion · By Augment · Combos · Duo & Rivals)

public struct ArenaArchiveView: View {
    public enum SubTab: String, CaseIterable, Identifiable {
        case overview = "OVERVIEW"
        case dna = "DNA"
        case byChampion = "BY CHAMPION"
        case byAugment = "BY AUGMENT"
        case combos = "2-AUG COMBOS"
        case duoRivals = "DUO & RIVALS"
        public var id: String { rawValue }
    }

    public enum PlacementFilter: String, CaseIterable, Identifiable {
        case all = "ALL"
        case first = "1ST ONLY"
        case top4 = "TOP 4"
        case bot4 = "BOT 4"
        public var id: String { rawValue }
    }

    public enum MatchSortKey: String, CaseIterable, Identifiable {
        case newest = "NEWEST"
        case placement = "PLACEMENT"
        case damage = "DAMAGE"
        case kills = "KILLS"
        public var id: String { rawValue }
    }

    public enum ChampSortKey: String, CaseIterable, Identifiable {
        case games = "GAMES"
        case top4Rate = "TOP 4%"
        case firstRate = "1ST%"
        case avgPlace = "AVG #"
        case kda = "KDA"
        case avgDamage = "AVG DMG"
        public var id: String { rawValue }
    }

    public enum AugSortKey: String, CaseIterable, Identifiable {
        case games = "GAMES"
        case top4Rate = "TOP 4%"
        case avgPlace = "AVG #"
        case avgDamage = "AVG DMG"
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
    @State private var expandedMatchId: Int64? = nil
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
    @Namespace private var subTabNS

    public init() {}

    private var allArenaMatches: [ArchivedMatch] {
        appState.activeArchiveMatches.filter(\.isArena)
    }

    private func resolvedPlacement(_ m: ArchivedMatch) -> Int {
        if m.placement >= 1 && m.placement <= 8 { return m.placement }
        return m.win ? 2 : 6
    }

    private func isTop4(_ m: ArchivedMatch) -> Bool {
        resolvedPlacement(m) <= 4
    }

    private func augmentName(_ id: Int) -> String {
        if let local = appState.staticData.augmentsById[id], !local.name.isEmpty {
            return local.name
        }
        return "Augment #\(id)"
    }

    private func augmentInfo(_ id: Int) -> (name: String, rarity: AugmentRarity, iconURL: URL?, description: String) {
        if let local = appState.staticData.augmentsById[id] {
            return (local.name, local.rarity, local.iconURL, local.description)
        }
        return ("Augment #\(id)", .silver, nil, "")
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top Toolbar with Sub-Tabs & Sync
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    subTabStrip
                    Spacer(minLength: 8)
                    syncControls
                }
                VStack(alignment: .leading, spacing: 8) {
                    ScrollView(.horizontal, showsIndicators: false) { subTabStrip }
                    HStack {
                        Spacer()
                        syncControls
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if allArenaMatches.isEmpty {
                emptyArenaArchiveState
            } else {
                Group {
                    switch selectedSubTab {
                    case .overview:
                        overviewSubTab
                    case .dna:
                        PlaystyleDNAView(matches: allArenaMatches)
                    case .byChampion:
                        byChampionSubTab
                    case .byAugment:
                        byAugmentSubTab
                    case .combos:
                        combosSubTab
                    case .duoRivals:
                        duoAndRivalsSubTab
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
                    accent: AppTheme.arenaViolet,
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

    private var syncControls: some View {
        HStack(spacing: 8) {
            EditorialTag("\(allArenaMatches.count) ARENA GAMES", color: AppTheme.arenaViolet)
            Button(appState.isSyncingHistory ? "Syncing..." : "Sync SGP") {
                Task { await appState.syncHistoryFromClient() }
            }
            .buttonStyle(EditorialPrimaryButtonStyle(accent: AppTheme.arenaViolet))
            .disabled(!appState.isConnected || appState.isSyncingHistory)
        }
    }

    private var emptyArenaArchiveState: some View {
        VStack(spacing: 10) {
            Spacer()
            Text("No Arena matches archived yet")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.inkPrimary)
            Text("Click Sync SGP to import your full Arena 2v2v2v2 history, placements (#1–#8), Augments, Duo chemistry, and combat telemetry.")
                .font(.system(size: 12.5))
                .foregroundStyle(AppTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
            Spacer()
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 1) OVERVIEW (KPIs + Placement Histogram + Hall of Fame + Expandable Match Ledger)

    private var overviewSubTab: some View {
        let arenaMetrics = MatchArchiveService.computeArenaOverviewMetrics(allArenaMatches)
        let general = MatchArchiveService.computeOverviewMetrics(allArenaMatches)
        let maxBucket = max(arenaMetrics.placementHistogram.max() ?? 1, 1)

        let filteredMatches: [ArchivedMatch] = allArenaMatches.filter { m in
            let p = resolvedPlacement(m)
            switch placementFilter {
            case .all: break
            case .first: if p != 1 { return false }
            case .top4: if p > 4 { return false }
            case .bot4: if p <= 4 { return false }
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

        let hoursPlayed = Double(general.totalSecondsPlayed) / 3600.0
        let bot4Count = max(arenaMetrics.totalGames - arenaMetrics.top4Count, 0)

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 6-Card KPI Grid
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    archiveKPI("Arena Games", "\(arenaMetrics.totalGames)", String(format: "%.1f hrs played", hoursPlayed), AppTheme.inkPrimary)
                    archiveKPI("Top 4 Rate", String(format: "%.1f%%", arenaMetrics.top4Rate), "\(arenaMetrics.top4Count) Top 4 · \(bot4Count) Bot 4", arenaMetrics.top4Rate >= 50 ? AppTheme.arenaViolet : AppTheme.crimson)
                    archiveKPI("1st Place Crowns", "\(arenaMetrics.firstPlaces)", String(format: "%.1f%% crown rate", arenaMetrics.firstRate), AppTheme.riftGold)
                    archiveKPI("Avg Placement", String(format: "#%.2f", arenaMetrics.avgPlacement), "Target ≤ #3.80", arenaMetrics.avgPlacement <= 4.0 ? AppTheme.cyan : AppTheme.crimson)
                    archiveKPI("Avg Damage", arenaMetrics.avgDamage.formatted(), "\(general.avgDPM.formatted()) DPM · \(general.avgDamagePer1kGold.formatted())/1kG", AppTheme.inkPrimary)
                    archiveKPI("Avg KDA", String(format: "%.2f", arenaMetrics.avgKDA), String(format: "%.1f deaths/g · %d doubles+", general.avgDeaths, general.totalDoubles + general.totalTriples + general.totalQuadras + general.totalPentas), AppTheme.cyan)
                }

                // ObsidianUI Status Bars — Last 20 Arena Matches Form Strip (Gold = #1, Violet = Top 4, Crimson = Bot 4)
                ObsidianMatchFormStrip(
                    title: "ARENA RECENT FORM (LAST 20 · GOLD = #1)",
                    matches: allArenaMatches,
                    championsById: appState.staticData.championsById,
                    isArena: true,
                    accent: AppTheme.arenaViolet
                )

                // Placement Distribution + Hall of Fame Records
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        histogramPanel(metrics: arenaMetrics, maxBucket: maxBucket)
                            .frame(maxWidth: .infinity)
                        hallOfFamePanel(general: general)
                            .frame(width: 340)
                    }
                    VStack(spacing: 14) {
                        histogramPanel(metrics: arenaMetrics, maxBucket: maxBucket)
                        hallOfFamePanel(general: general)
                    }
                }

                // Deep Arena Combat Telemetry Strip (Tanked, Ally Support, CC, Survival, Skillshots, First Blood)
                let matchCount = max(allArenaMatches.count, 1)
                let avgTanked = allArenaMatches.reduce(0) { $0 + $1.totalTanked } / matchCount
                let avgAllySup = allArenaMatches.reduce(0) { $0 + $1.totalAllySupport } / matchCount
                let avgCC = Double(allArenaMatches.reduce(0) { $0 + $1.timeCCingOthers }) / Double(matchCount)
                let avgSurvival = allArenaMatches.reduce(0) { $0 + $1.longestTimeSpentLiving } / matchCount
                let avgSkillHits = Double(allArenaMatches.reduce(0) { $0 + $1.skillshotsHit }) / Double(matchCount)
                let avgSkillDodges = Double(allArenaMatches.reduce(0) { $0 + $1.skillshotsDodged }) / Double(matchCount)
                let fbRate = Double(allArenaMatches.filter(\.firstBloodKill).count) / Double(matchCount) * 100.0

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    archiveKPI("Avg Tanked", avgTanked.formatted(), "Taken + Mitigated / G", AppTheme.cyan)
                    archiveKPI("Ally Support", avgAllySup.formatted(), "Partner Heal + Shield / G", AppTheme.riftEmerald)
                    archiveKPI("Crowd Control", String(format: "%.0fs", avgCC), "Avg CC score / game", AppTheme.arenaViolet)
                    archiveKPI("Peak Survival", "\(avgSurvival / 60)m \(avgSurvival % 60)s", "Avg longest life", AppTheme.inkPrimary)
                    archiveKPI("Skillshot Edge", String(format: "%.0f / %.0f", avgSkillHits, avgSkillDodges), "Avg Hit / Dodged", AppTheme.riftGold)
                    archiveKPI("First Blood", String(format: "%.1f%%", fbRate), "Early round opener", fbRate >= 15 ? AppTheme.arenaViolet : AppTheme.inkSecondary)
                }

                // Filter Strip for Match Ledger
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        EditorialLabel("Match Ledger (\(filteredMatches.count))", color: AppTheme.arenaViolet)
                        placementFilterStrip
                        matchSortStrip
                        Spacer()
                        searchBox("Champion, duo, augment...", text: $matchSearch)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            EditorialLabel("Match Ledger (\(filteredMatches.count))", color: AppTheme.arenaViolet)
                            Spacer()
                            searchBox("Champion, duo, augment...", text: $matchSearch)
                        }
                        HStack(spacing: 8) {
                            placementFilterStrip
                            matchSortStrip
                        }
                    }
                }

                // Expandable Match Rows
                VStack(spacing: 0) {
                    ForEach(filteredMatches.prefix(visibleMatchCount)) { m in
                        arenaMatchRow(m)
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

    private func histogramPanel(metrics: ArenaOverviewMetrics, maxBucket: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                EditorialLabel("Placement Histogram (#1 – #8)", color: AppTheme.arenaViolet)
                Spacer()
                Text(String(format: "Top 2: %d (%.0f%%)", metrics.placementHistogram[0] + metrics.placementHistogram[1], metrics.totalGames > 0 ? Double(metrics.placementHistogram[0] + metrics.placementHistogram[1]) / Double(metrics.totalGames) * 100.0 : 0))
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.riftGold)
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<8, id: \.self) { idx in
                    let count = metrics.placementHistogram[idx]
                    let ratio = Double(count) / Double(maxBucket)
                    let barColor: Color = idx == 0 ? AppTheme.riftGold : (idx < 4 ? AppTheme.arenaViolet : AppTheme.hairlineStrong)
                    VStack(spacing: 4) {
                        Text("\(count)")
                            .font(.system(size: 10.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(count > 0 ? AppTheme.inkPrimary : AppTheme.inkMuted)
                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                Rectangle()
                                    .fill(barColor)
                                    .frame(height: max(geo.size.height * ratio, count > 0 ? 6 : 2))
                            }
                        }
                        .frame(height: 92)
                        Text("#\(idx + 1)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(idx == 0 ? AppTheme.riftGold : (idx < 4 ? AppTheme.inkPrimary : AppTheme.inkMuted))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .editorialPanel()
    }

    private func hallOfFamePanel(general: ArchiveOverviewMetrics) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            EditorialLabel("Arena Hall of Fame", color: AppTheme.riftGold)
            if let rec = general.highestDamageRecord {
                let cName = appState.staticData.championsById[rec.championId]?.name ?? "#\(rec.championId)"
                recordRow("Highest Damage", "\(rec.value.formatted()) DMG", cName, AppTheme.arenaViolet)
            }
            if let rec = general.mostKillsRecord {
                let cName = appState.staticData.championsById[rec.championId]?.name ?? "#\(rec.championId)"
                recordRow("Most Kills", "\(rec.kills)/\(rec.deaths)/\(rec.assists)", cName, AppTheme.riftGold)
            }
            if let rec = general.biggestTankRecord {
                let cName = appState.staticData.championsById[rec.championId]?.name ?? "#\(rec.championId)"
                recordRow("Biggest Tank", "\(rec.value.formatted()) Mitig.", cName, AppTheme.cyan)
            }
            if let rec = general.highestSupportRecord {
                let cName = appState.staticData.championsById[rec.championId]?.name ?? "#\(rec.championId)"
                recordRow("Top Ally Support", "\(rec.value.formatted()) H/S", cName, AppTheme.arenaMagenta)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .editorialPanel()
    }

    private func recordRow(_ label: String, _ value: String, _ champ: String, _ color: Color) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(AppTheme.inkSecondary)
                Text(champ).font(.system(size: 11.5, weight: .bold)).foregroundStyle(AppTheme.inkPrimary)
            }
            Spacer()
            Text(value)
                .font(.system(size: 12.5, weight: .black))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .padding(.vertical, 4)
        .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
    }

    private func arenaMatchRow(_ m: ArchivedMatch) -> some View {
        let champ = appState.staticData.championsById[m.championId]
        let place = resolvedPlacement(m)
        let placeColor: Color = place == 1 ? AppTheme.riftGold : (place <= 4 ? AppTheme.arenaViolet : AppTheme.crimson)
        let isExpanded = expandedMatchId == m.gameId

        return VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    expandedMatchId = isExpanded ? nil : m.gameId
                }
            } label: {
                HStack(spacing: 12) {
                    Rectangle().fill(placeColor).frame(width: 3, height: 38)
                    Text("#\(place)")
                        .font(.system(size: 16, weight: .black))
                        .monospacedDigit()
                        .foregroundStyle(placeColor)
                        .frame(width: 30)
                    ChampionAvatarView(champion: champ, size: 38, borderColor: placeColor)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) {
                            Text(champ?.name ?? "#\(m.championId)")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            if let duo = m.teammates.first {
                                EditorialTag("Duo: \(duo.displayName)", color: AppTheme.arenaMagenta)
                            }
                            if place == 1 {
                                EditorialTag("1ST", color: AppTheme.riftGold, filled: true)
                            }
                        }
                        Text(String(format: "%d/%d/%d (%.2f KDA) · %@ DMG (%.0f DPM) · %dm",
                                    m.kills, m.deaths, m.assists, m.kdaRatio,
                                    m.damageToChampions.formatted(), m.damagePerMinute, m.durationSeconds / 60))
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    Spacer()
                    if !m.augmentIds.isEmpty {
                        HStack(spacing: 5) {
                            ForEach(m.augmentIds.prefix(4), id: \.self) { aid in
                                let info = augmentInfo(aid)
                                MetaRemoteIcon(url: info.iconURL, size: 26, borderColor: AppTheme.color(for: info.rarity), fallbackText: "A")
                                    .help(info.name)
                            }
                        }
                    }
                    Text(m.playedAt, style: .relative)
                        .font(.system(size: 10.5))
                        .foregroundStyle(AppTheme.inkMuted)
                        .frame(width: 72, alignment: .trailing)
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
                        detailStatChip("Gold Earned", "\(m.goldEarned.formatted()) G")
                        detailStatChip("DMG / 1k Gold", "\(Int(m.damagePer1kGold).formatted())")
                        detailStatChip("Tanked + Mitig.", m.totalTanked.formatted())
                        detailStatChip("Total Heal", m.totalHeal.formatted())
                        detailStatChip("Ally H/S", m.totalAllySupport.formatted())
                        detailStatChip("CC Score", "\(m.timeCCingOthers)s")
                    }
                    if !m.augmentIds.isEmpty {
                        HStack(spacing: 8) {
                            EditorialLabel("Picked Augments:", color: AppTheme.arenaViolet)
                            ForEach(m.augmentIds, id: \.self) { aid in
                                let info = augmentInfo(aid)
                                EditorialTag(info.name, color: AppTheme.color(for: info.rarity))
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

    // MARK: - 2) BY CHAMPION (Sortable Table + Click-to-Expand Champion Deep-Dive)

    private var byChampionSubTab: some View {
        let baseStats = MatchArchiveService.aggregateByChampion(allArenaMatches)
        let grouped = Dictionary(grouping: allArenaMatches, by: \.championId)

        let rows: [ArenaChampionRow] = baseStats.compactMap { stat in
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

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        EditorialLabel("Arena Champions (\(rows.count))", color: AppTheme.arenaViolet)
                        minGamesStrip($champMinGames)
                        champSortStrip
                        Spacer()
                        searchBox("Filter champion...", text: $champSearch)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            EditorialLabel("Arena Champions (\(rows.count))", color: AppTheme.arenaViolet)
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
                        Text("Top 4%").frame(width: 66, alignment: .trailing)
                        Text("1st #").frame(width: 58, alignment: .trailing)
                        Text("Avg #").frame(width: 56, alignment: .trailing)
                        Text("KDA").frame(width: 58, alignment: .trailing)
                        Text("Avg DMG").frame(width: 80, alignment: .trailing)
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
                                    ChampionAvatarView(champion: champ, size: 32, borderColor: row.top4Rate >= 50 ? AppTheme.arenaViolet : AppTheme.hairlineStrong)
                                    Text(champ?.name ?? "#\(row.stat.championId)")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text("\(row.stat.games)").font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(AppTheme.inkPrimary).frame(width: 56, alignment: .trailing)
                                    Text(String(format: "%.1f%%", row.top4Rate)).font(.system(size: 12.5, weight: .black)).monospacedDigit().foregroundStyle(row.top4Rate >= 50 ? AppTheme.arenaViolet : AppTheme.crimson).frame(width: 66, alignment: .trailing)
                                    Text("\(row.firstPlaces)").font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(row.firstPlaces > 0 ? AppTheme.riftGold : AppTheme.inkMuted).frame(width: 58, alignment: .trailing)
                                    Text(String(format: "#%.2f", row.avgPlacement)).font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(row.avgPlacement <= 3.8 ? AppTheme.cyan : AppTheme.inkSecondary).frame(width: 56, alignment: .trailing)
                                    Text(String(format: "%.2f", row.stat.kda)).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(AppTheme.inkPrimary).frame(width: 58, alignment: .trailing)
                                    Text(Int(row.stat.avgDamage).formatted()).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).frame(width: 80, alignment: .trailing)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(expanded ? AppTheme.surface : AppTheme.panel)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if expanded {
                                arenaChampionDeepDivePanel(championId: row.stat.championId)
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

    private func arenaChampionDeepDivePanel(championId: Int) -> some View {
        let report = MatchArchiveService.computeChampionDeepDive(championId: championId, matches: allArenaMatches)
        return VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    deepDiveAugmentColumn(title: "Your Best Augments", augs: report.bestAugments, accent: AppTheme.arenaViolet)
                    deepDiveAugmentColumn(title: "Low-WR Augments", augs: report.trapAugments, accent: AppTheme.crimson)
                }
                VStack(spacing: 12) {
                    deepDiveAugmentColumn(title: "Your Best Augments", augs: report.bestAugments, accent: AppTheme.arenaViolet)
                    deepDiveAugmentColumn(title: "Low-WR Augments", augs: report.trapAugments, accent: AppTheme.crimson)
                }
            }
            if let bestDmg = report.bestDamageGame {
                Text("Personal Best Damage: \(bestDmg.damage.formatted()) DMG (\(bestDmg.kills)/\(bestDmg.deaths)/\(bestDmg.assists))")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.riftGold)
            }
        }
        .padding(14)
        .background(AppTheme.canvas.opacity(0.65))
    }

    private func deepDiveAugmentColumn(title: String, augs: [AugmentArchiveStat], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            EditorialLabel(title, color: accent)
            if augs.isEmpty {
                Text("Not enough games yet.").font(.system(size: 11)).foregroundStyle(AppTheme.inkMuted)
            } else {
                ForEach(augs) { a in
                    let info = augmentInfo(a.augmentId)
                    HStack(spacing: 8) {
                        MetaRemoteIcon(url: info.iconURL, size: 22, borderColor: AppTheme.color(for: info.rarity), fallbackText: "A")
                        Text(info.name).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                        Spacer()
                        Text(String(format: "%.0f%% (%dG)", a.winRate, a.games))
                            .font(.system(size: 11, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 3) BY AUGMENT

    private var byAugmentSubTab: some View {
        let baseStats = MatchArchiveService.aggregateByAugment(allArenaMatches)
        var augMatchesMap: [Int: [ArchivedMatch]] = [:]
        for m in allArenaMatches {
            for aid in Set(m.augmentIds) {
                augMatchesMap[aid, default: []].append(m)
            }
        }

        let rows: [ArenaAugmentRow] = baseStats.compactMap { stat in
            guard stat.games >= augMinGames else { return nil }
            let info = augmentInfo(stat.augmentId)
            if let r = augRarityFilter, info.rarity != r { return nil }
            if !augSearch.isEmpty && !info.name.localizedCaseInsensitiveContains(augSearch) { return nil }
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

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        EditorialLabel("Arena Augments Played (\(rows.count))", color: AppTheme.arenaViolet)
                        rarityStrip($augRarityFilter)
                        minGamesStrip($augMinGames)
                        augSortStrip
                        Spacer()
                        searchBox("Filter augment...", text: $augSearch)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            EditorialLabel("Arena Augments (\(rows.count))", color: AppTheme.arenaViolet)
                            Spacer()
                            searchBox("Filter augment...", text: $augSearch)
                        }
                        HStack(spacing: 8) {
                            rarityStrip($augRarityFilter)
                            minGamesStrip($augMinGames)
                            augSortStrip
                        }
                    }
                }

                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        let info = augmentInfo(row.stat.augmentId)
                        let rColor = AppTheme.color(for: info.rarity)
                        HStack(spacing: 10) {
                            MetaRemoteIcon(url: info.iconURL, size: 32, borderColor: rColor, fallbackText: "AU")
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(info.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .lineLimit(1)
                                    EditorialTag(info.rarity.rawValue, color: rColor)
                                }
                                if !info.description.isEmpty {
                                    Text(info.description)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            Text("\(row.stat.games)G").font(.system(size: 11.5, weight: .bold)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).frame(width: 44, alignment: .trailing)
                            Text(String(format: "%.0f%% Top4", row.top4Rate)).font(.system(size: 12, weight: .black)).monospacedDigit().foregroundStyle(row.top4Rate >= 50 ? AppTheme.arenaViolet : AppTheme.crimson).frame(width: 78, alignment: .trailing)
                            Text(String(format: "#%.2f", row.avgPlacement)).font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(row.avgPlacement <= 3.8 ? AppTheme.riftGold : AppTheme.inkPrimary).frame(width: 52, alignment: .trailing)
                            Text(Int(row.stat.avgDamage).formatted()).font(.system(size: 11.5)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).frame(width: 72, alignment: .trailing)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(AppTheme.panel)
                        .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
            }
            .padding(18)
        }
    }

    // MARK: - 4) 2-AUGMENT COMBOS

    private var combosSubTab: some View {
        let twoPlus = MatchArchiveService.aggregateAugmentCombos(allArenaMatches, minGames: 2)
        let baseCombos = twoPlus.isEmpty ? MatchArchiveService.aggregateAugmentCombos(allArenaMatches, minGames: 1) : twoPlus
        let filtered = baseCombos.filter { c in
            if comboSearch.isEmpty { return true }
            return augmentName(c.augA).localizedCaseInsensitiveContains(comboSearch)
                || augmentName(c.augB).localizedCaseInsensitiveContains(comboSearch)
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    EditorialLabel("Best 2-Augment Combos in Your Arena Lobbies (\(filtered.count))", color: AppTheme.arenaViolet)
                    Spacer()
                    searchBox("Filter augment pair...", text: $comboSearch)
                }

                if filtered.isEmpty {
                    Text("Play more Arena matches and sync SGP to discover high-synergy 2-augment pairs.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(AppTheme.inkSecondary)
                        .padding(24)
                        .frame(maxWidth: .infinity)
                        .editorialPanel()
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 10)], spacing: 10) {
                        ForEach(filtered.prefix(40)) { combo in
                            let aInfo = augmentInfo(combo.augA)
                            let bInfo = augmentInfo(combo.augB)
                            HStack(spacing: 10) {
                                MetaRemoteIcon(url: aInfo.iconURL, size: 32, borderColor: AppTheme.color(for: aInfo.rarity), fallbackText: "A")
                                MagicSynergyBeam(accent: AppTheme.arenaViolet, width: 26)
                                MetaRemoteIcon(url: bInfo.iconURL, size: 32, borderColor: AppTheme.color(for: bInfo.rarity), fallbackText: "B")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(aInfo.name) + \(bInfo.name)")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .lineLimit(2)
                                    Text("\(combo.games) games · \(combo.wins) Top-4 wins")
                                        .font(.system(size: 10.5))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Spacer()
                                Text(String(format: "%.0f%%", combo.winRate))
                                    .font(.system(size: 15, weight: .black))
                                    .monospacedDigit()
                                    .foregroundStyle(combo.winRate >= 55 ? AppTheme.arenaViolet : (combo.winRate >= 45 ? AppTheme.inkPrimary : AppTheme.crimson))
                            }
                            .padding(12)
                            .editorialPanel()
                            .reactBitsSpotlight(color: AppTheme.arenaViolet, radius: 130)
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    // MARK: - 5) DUO & RIVALS (Arena Duo Partners + Toughest Enemy Champions + Session Tilt)

    private var duoAndRivalsSubTab: some View {
        let duos = MatchArchiveService.aggregateArenaDuos(allArenaMatches)
        let kryptonite = MatchArchiveService.aggregateEnemyChampions(allArenaMatches)
            .filter { $0.games >= 2 }
            .sorted { $0.winRate < $1.winRate }
        let tilt = MatchArchiveService.computeSessionTiltMetrics(allArenaMatches)

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Session Tilt Banner
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        EditorialLabel("Arena Session Momentum & Tilt", color: tilt.isWarning ? AppTheme.crimson : AppTheme.arenaViolet)
                        Text("\(tilt.verdictTitle) · \(tilt.verdictSubtitle)")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(AppTheme.inkPrimary)
                    }
                    Spacer()
                    EditorialMetricPill(label: "Warm-up Top 4%", value: String(format: "%.0f%%", tilt.warmUpWR), valueColor: AppTheme.cyan)
                    EditorialMetricPill(label: "Late Session", value: String(format: "%.0f%%", tilt.lateSessionWR), valueColor: tilt.lateSessionWR >= 50 ? AppTheme.arenaViolet : AppTheme.crimson)
                }
                .padding(14)
                .editorialPanel()

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        duoPartnersFullList(duos).frame(maxWidth: .infinity)
                        kryptoniteFullList(kryptonite).frame(maxWidth: .infinity)
                    }
                    VStack(spacing: 16) {
                        duoPartnersFullList(duos)
                        kryptoniteFullList(kryptonite)
                    }
                }
            }
            .padding(18)
        }
    }

    private func duoPartnersFullList(_ duos: [ArenaDuoStat]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditorialLabel("Arena Duo Chemistry (\(duos.count))", color: AppTheme.arenaMagenta)
            if duos.isEmpty {
                Text("No duo partner history yet.").font(.system(size: 12)).foregroundStyle(AppTheme.inkSecondary)
            } else {
                ForEach(duos.prefix(20)) { duo in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(duo.displayName)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text(String(format: "%d Games · %d Crowns (#1) · %.1f%% Top 4", duo.games, duo.firstPlaces, duo.top4Rate))
                                .font(.system(size: 11))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                        Spacer()
                        Text(String(format: "#%.2f", duo.avgPlacement))
                            .font(.system(size: 15, weight: .black))
                            .monospacedDigit()
                            .foregroundStyle(duo.avgPlacement <= 3.5 ? AppTheme.riftGold : (duo.avgPlacement <= 4.3 ? AppTheme.arenaViolet : AppTheme.crimson))
                    }
                    .padding(.vertical, 7)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                }
            }
        }
        .padding(14)
        .editorialPanel()
    }

    private func kryptoniteFullList(_ enemies: [EnemyChampionStat]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditorialLabel("Toughest Arena Enemies (Ban Suggestions)", color: AppTheme.crimson)
            if enemies.isEmpty {
                Text("Need 2+ matches facing an enemy champion to identify kryptonite matchups.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.inkSecondary)
            } else {
                ForEach(enemies.prefix(15)) { enemy in
                    let champ = appState.staticData.championsById[enemy.championId]
                    HStack(spacing: 10) {
                        ChampionAvatarView(champion: champ, size: 30, borderColor: enemy.winRate < 45 ? AppTheme.crimson : AppTheme.hairlineStrong)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(champ?.name ?? "#\(enemy.championId)")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text("\(enemy.games) games faced · \(enemy.wins) Top-4")
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                        Spacer()
                        Text(String(format: "%.0f%% Top4", enemy.winRate))
                            .font(.system(size: 12.5, weight: .black))
                            .monospacedDigit()
                            .foregroundStyle(enemy.winRate < 45 ? AppTheme.crimson : AppTheme.arenaViolet)
                    }
                    .padding(.vertical, 6)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                }
            }
        }
        .padding(14)
        .editorialPanel()
    }

    // MARK: - Shared UI Helpers

    private func archiveKPI(_ label: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11, weight: .semibold)).foregroundStyle(AppTheme.inkSecondary)
            Text(value).font(.system(size: 19, weight: .black)).monospacedDigit().foregroundStyle(color).lineLimit(1)
            Text(sub).font(.system(size: 10.5)).monospacedDigit().foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .editorialPanel()
    }

    private func detailStatChip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10, weight: .semibold)).foregroundStyle(AppTheme.inkMuted)
            Text(value).font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(AppTheme.inkPrimary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .editorialPanel(background: AppTheme.panel, border: AppTheme.hairline)
    }

    private var placementFilterStrip: some View {
        HStack(spacing: 0) {
            ForEach(PlacementFilter.allCases) { f in
                let sel = placementFilter == f
                Button(f.rawValue) { placementFilter = f }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.arenaViolet : AppTheme.surface)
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
                    .background(sel ? AppTheme.arenaViolet : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var augSortStrip: some View {
        HStack(spacing: 0) {
            ForEach(AugSortKey.allCases) { k in
                let sel = augSort == k
                Button(k.rawValue) { augSort = k }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(sel ? AppTheme.arenaViolet : AppTheme.surface)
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

    private func rarityStrip(_ binding: Binding<AugmentRarity?>) -> some View {
        HStack(spacing: 0) {
            ForEach([nil, AugmentRarity.prismatic, .gold, .silver], id: \.self) { r in
                let sel = binding.wrappedValue == r
                Button(r?.rawValue ?? "ALL") { binding.wrappedValue = r }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(sel ? AppTheme.canvas : (r.map { AppTheme.color(for: $0) } ?? AppTheme.inkSecondary))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(sel ? (r.map { AppTheme.color(for: $0) } ?? AppTheme.arenaViolet) : AppTheme.surface)
                    .buttonStyle(.plain)
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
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

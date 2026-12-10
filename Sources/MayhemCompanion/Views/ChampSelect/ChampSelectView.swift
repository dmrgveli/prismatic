import SwiftUI

public struct ChampSelectView: View {
    public enum BenchSortMode: String, CaseIterable, Identifiable {
        case benchOrder = "BENCH"
        case priority = "PRIORITY"
        case myWinRate = "MY WR"
        case challenges = "CHALLENGES"
        case lobbyMeta = "META WR"
        public var id: String { rawValue }
    }

    public enum HubTitleChampFilter: String, CaseIterable, Identifiable {
        case completed = "COMPLETED"
        case missing = "MISSING"
        case all = "ALL"
        public var id: String { rawValue }
    }

    public enum HubTitleChampSort: String, CaseIterable, Identifiable {
        case alphabetical = "A–Z"
        case mastery = "MASTERY ↓"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent
    private var archivedMatches: [ArchivedMatch] { appState.archiveStore.matches }
    @State private var benchSortMode: BenchSortMode = .benchOrder
    @State private var selectedHubTitleChallengeId: Int64?
    @State private var showHubChampionProgress: Bool = false
    @State private var hubTitleChampFilter: HubTitleChampFilter = .completed
    @State private var hubTitleChampSort: HubTitleChampSort = .mastery
    @State private var hoveredTitleChampionId: Int?

    public init() {}

    private var personalStatsByChampId: [Int: ChampionArchiveStat] {
        Dictionary(uniqueKeysWithValues: MatchArchiveService.aggregateByChampion(archivedMatches).map { ($0.championId, $0) })
    }

    private var lobbyMetaByChampId: [Int: LobbyMetaChampionStat] {
        Dictionary(uniqueKeysWithValues: MatchArchiveService.aggregateLobbyMetaChampions(archivedMatches, minGames: 3).map { ($0.championId, $0) })
    }

    public var body: some View {
        Group {
            if let session = appState.champSelectSession {
                focusedBenchOnlyView(session: session)
            } else {
                liveHubView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.canvas)
    }

    // MARK: - Focused Bench-Only Quick-Swap Screen (During Active Champ Select)

    private func focusedBenchOnlyView(session: ChampSelectSession) -> some View {
        let personalMap = personalStatsByChampId
        let metaMap = lobbyMetaByChampId
        let dealtCards = session.dealtCardChampionIds
        let sharedBenchSource = session.sharedBenchChampions
        let sortedBench: [BenchChampion] = {
            if benchSortMode == .benchOrder {
                return sharedBenchSource
            }
            return sharedBenchSource.sorted { lhs, rhs in
                let lRank = appState.favoriteRank(for: lhs.championId) ?? Int.max
                let rRank = appState.favoriteRank(for: rhs.championId) ?? Int.max
                let lChal = LCUChallenge.uncompletedEligibleCount(for: lhs.championId, in: appState.challenges)
                let rChal = LCUChallenge.uncompletedEligibleCount(for: rhs.championId, in: appState.challenges)
                let lWR = personalMap[lhs.championId]?.winRate ?? -1.0
                let rWR = personalMap[rhs.championId]?.winRate ?? -1.0
                let lMeta = metaMap[lhs.championId]?.winRate ?? -1.0
                let rMeta = metaMap[rhs.championId]?.winRate ?? -1.0

                switch benchSortMode {
                case .benchOrder:
                    return false
                case .priority:
                    if lRank != rRank { return lRank < rRank }
                    if lChal != rChal { return lChal > rChal }
                    return lhs.championId < rhs.championId
                case .myWinRate:
                    if abs(lWR - rWR) > 0.01 { return lWR > rWR }
                    if lRank != rRank { return lRank < rRank }
                    return lhs.championId < rhs.championId
                case .challenges:
                    if lChal != rChal { return lChal > rChal }
                    if lRank != rRank { return lRank < rRank }
                    return lhs.championId < rhs.championId
                case .lobbyMeta:
                    if abs(lMeta - rMeta) > 0.01 { return lMeta > rMeta }
                    if lRank != rRank { return lRank < rRank }
                    return lhs.championId < rhs.championId
                }
            }
        }()
        let localChampId = session.localPlayer?.championId ?? 0
        let localChamp = appState.staticData.championsById[localChampId]
        let localPersonal = personalMap[localChampId]
        let localMeta = metaMap[localChampId]
        let localOpenChals = LCUChallenge.uncompletedEligibleCount(for: localChampId, in: appState.challenges)

        return VStack(spacing: 0) {
            // Concept 1 Active Pick Splash Hero Header during Champ Select
            HextechSplashHeroBanner(
                champion: localChamp,
                title: localChamp?.name ?? "Selecting Champion",
                badges: champSelectHeroBadges(
                    localChampId: localChampId,
                    localPersonal: localPersonal,
                    localMeta: localMeta
                ),
                subtitle: localOpenChals > 0
                    ? "\(localOpenChals) eligible challenges open on this champion"
                    : (session.isInChampionCardPhase ? "Choose 1 of your dealt Champion Cards" : "Click any bench champion to swap"),
                height: 132
            ) {
                HStack(spacing: 8) {
                    if localChampId > 0 {
                        Button("Builds & Augs") {
                            appState.openMetaChampionDetail(localChampId)
                        }
                        .buttonStyle(EditorialPrimaryButtonStyle())
                    }
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    EditorialLabel(
                        session.isInChampionCardPhase ? "Champion Cards" : "Shared Bench",
                        color: AppTheme.hextechGold
                    )
                    benchSortStrip
                    if appState.autoSwapFavoritesEnabled {
                        EditorialTag("Auto-Priority On", color: AppTheme.cyan)
                    }
                    if appState.targetTitleId > 0 && !appState.targetTitleName.isEmpty {
                        EditorialTag("Target: \(appState.targetTitleName)", color: AppTheme.hextechGold)
                    }
                    Spacer(minLength: 8)
                    Text(session.isInChampionCardPhase ? "Cards: \(dealtCards.count)" : "Bench: \(sharedBenchSource.count)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkPrimary)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        EditorialLabel(
                            session.isInChampionCardPhase ? "Champion Cards" : "Shared Bench",
                            color: AppTheme.hextechGold
                        )
                        Spacer()
                        Text(session.isInChampionCardPhase ? "Cards: \(dealtCards.count)" : "Bench: \(sharedBenchSource.count)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkPrimary)
                    }
                    benchSortStrip
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Phase 1: Initial 2–3 Dealt ARAM Champion Cards
                    if !dealtCards.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                EditorialLabel("Your Champion Cards (\(dealtCards.count))", color: AppTheme.hextechGold)
                                Spacer()
                                Text("Unpicked cards move to the team bench")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 205, maximum: 300), spacing: 14)], spacing: 14) {
                                ForEach(dealtCards, id: \.self) { cid in
                                    dealtChampionCard(
                                        championId: cid,
                                        isSelected: cid == localChampId,
                                        personalStat: personalMap[cid],
                                        metaStat: metaMap[cid]
                                    )
                                }
                            }
                        }
                        .padding(20)
                        .background(AppTheme.surface.opacity(0.45))

                        Rectangle().fill(AppTheme.hairline).frame(height: 1)
                    }

                    // Phase 2: Shared Team Bench (Unpicked Cards from All Teammates)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            EditorialLabel("Shared Team Bench (\(sortedBench.count))")
                            Spacer()
                            if !dealtCards.isEmpty && sortedBench.isEmpty {
                                Text("Unlocks as teammates pick their cards")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(AppTheme.inkSecondary)
                            }
                        }

                        if sortedBench.isEmpty {
                            VStack(spacing: 8) {
                                EditorialLabel(session.isInChampionCardPhase ? "Card Selection in Progress" : "Bench Empty")
                                Text(
                                    session.isInChampionCardPhase
                                        ? "Unpicked champion cards from your team appear here automatically."
                                        : "Priority favorites swap automatically when they hit the bench."
                                )
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(AppTheme.inkSecondary)
                                .multilineTextAlignment(.center)
                            }
                            .padding(28)
                            .frame(maxWidth: .infinity)
                            .editorialPanel()
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 185, maximum: 260), spacing: 14)], spacing: 14) {
                                ForEach(sortedBench) { item in
                                    benchFocusCard(
                                        championId: item.championId,
                                        personalStat: personalMap[item.championId],
                                        metaStat: metaMap[item.championId]
                                    )
                                }
                            }
                        }
                    }
                    .padding(20)
                }
            }
        }
    }

    private func champSelectHeroBadges(
        localChampId: Int,
        localPersonal: ChampionArchiveStat?,
        localMeta: LobbyMetaChampionStat?
    ) -> [(text: String, color: Color)] {
        var list: [(String, Color)] = []
        if let mayhem = appState.opggMayhemById[localChampId] {
            list.append(("\(mayhem.tierLabel) · #\(mayhem.rank)", AppTheme.color(forOPGGTier: mayhem.tier)))
        }
        if let classic = appState.opggAramById[localChampId] {
            list.append((String(format: "%.1f%% ARAM WR", classic.winRate * 100.0), AppTheme.hextechGold))
        } else if let localMeta {
            list.append((String(format: "Meta %.0f%%", localMeta.winRate), AppTheme.hextechGold))
        }
        if let bal = appState.staticData.balance(for: localChampId),
           let firstPill = bal.pills.first {
            list.append(("\(firstPill.valueText) \(firstPill.label)", firstPill.isBuff ? AppTheme.cyan : AppTheme.crimson))
        }
        if let localPersonal {
            list.append((String(format: "My %.0f%% (%dG)", localPersonal.winRate, localPersonal.games), localPersonal.winRate >= 50 ? AppTheme.cyan : AppTheme.crimson))
        }
        if let rank = appState.favoriteRank(for: localChampId) {
            list.append(("Priority #\(rank)", AppTheme.hextechGold))
        }
        return list
    }

    private var benchSortStrip: some View {
        HStack(spacing: 0) {
            ForEach(Array(BenchSortMode.allCases.enumerated()), id: \.element.id) { idx, mode in
                SavilleSegmentButton(
                    mode.rawValue,
                    isSelected: benchSortMode == mode,
                    accent: modeAccent,
                    horizontalPadding: 8,
                    verticalPadding: 4.5
                ) {
                    benchSortMode = mode
                }
                .fixedSize(horizontal: true, vertical: true)
                .overlay(alignment: .trailing) {
                    if idx < BenchSortMode.allCases.count - 1 {
                        Rectangle().fill(AppTheme.hairline).frame(width: 1)
                    }
                }
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func dealtChampionCard(
        championId: Int,
        isSelected: Bool,
        personalStat: ChampionArchiveStat?,
        metaStat: LobbyMetaChampionStat?
    ) -> some View {
        let champ = appState.staticData.championsById[championId]
        let rank = appState.favoriteRank(for: championId)
        let isFav = rank != nil
        let openChallengesList = LCUChallenge.uncompletedEligibleChallenges(for: championId, in: appState.challenges)
        let targetTitleHits = appState.targetTitleChallenges(for: championId)
        let isTitleTarget = !targetTitleHits.isEmpty
        let isSwapping = appState.swapInFlightChampionId == championId

        return Button {
            guard !isSelected else { return }
            Task { await appState.benchSwap(championId: championId, isAutomatic: false) }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ChampionAvatarView(
                        champion: champ,
                        size: 58,
                        borderColor: (isSelected || isFav || isTitleTarget) ? AppTheme.acidLime : AppTheme.hairlineStrong
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            if isSelected {
                                EditorialTag("SELECTED", color: AppTheme.acidLime, filled: true)
                            }
                            if let rank {
                                EditorialTag("FAV #\(rank)", color: AppTheme.acidLime, filled: !isSelected)
                            }
                            if isTitleTarget {
                                EditorialTag("★ TITLE", color: AppTheme.acidLime, filled: true)
                            }
                        }
                        Text((champ?.name ?? "#\(championId)").uppercased())
                            .font(.system(size: 16, weight: .black))
                            .foregroundStyle(AppTheme.inkPrimary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 6) {
                    if let stat = personalStat {
                        EditorialTag(
                            String(format: "MY %.0f%% (%dG)", stat.winRate, stat.games),
                            color: stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson
                        )
                    } else {
                        EditorialTag("0 GAMES", color: AppTheme.inkMuted)
                    }
                    if let mayhem = appState.opggMayhemById[championId] {
                        let wr = appState.opggAramById[championId].map { String(format: " %.1f%%", $0.winRate * 100.0) } ?? ""
                        EditorialTag(
                            "\(mayhem.tierLabel)\(wr)",
                            color: AppTheme.color(forOPGGTier: mayhem.tier),
                            filled: mayhem.tier == 0
                        )
                    } else if let meta = metaStat {
                        EditorialTag(
                            String(format: "META %.0f%%", meta.winRate),
                            color: meta.winRate >= 52 ? AppTheme.acidLime : AppTheme.inkSecondary
                        )
                    }
                }

                if isTitleTarget {
                    titleMasteryProximityRow(championId: championId)
                }

                if let topChallenge = (targetTitleHits.first ?? openChallengesList.first) {
                    Text(topChallenge.name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isTitleTarget ? AppTheme.cyan : AppTheme.inkSecondary)
                        .lineLimit(1)
                }

                HStack(spacing: 0) {
                    Spacer()
                    Text(isSelected ? "SELECTED" : (isSwapping ? "PICKING..." : "PICK CARD"))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(isSelected ? modeAccent : AppTheme.inkPrimary)
                        .padding(.vertical, 7)
                    Spacer()
                    if !isSelected {
                        Rectangle()
                            .fill(modeAccent)
                            .frame(width: 8)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(isSelected ? AppTheme.surface : AppTheme.panel)
                .overlay(
                    Rectangle()
                        .strokeBorder(isSelected ? modeAccent : AppTheme.inkPrimary.opacity(0.75), lineWidth: 1)
                )
            }
            .padding(14)
            .editorialPanel(background: AppTheme.panel, border: isSelected ? modeAccent : AppTheme.hairlineStrong)
            .reactBitsSpotlight(color: modeAccent)
            .magicBorderBeam(color: modeAccent, secondaryColor: AppTheme.cyan, active: isSelected)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSelected || isSwapping)
    }

    private func benchFocusCard(
        championId: Int,
        personalStat: ChampionArchiveStat?,
        metaStat: LobbyMetaChampionStat?
    ) -> some View {
        let champ = appState.staticData.championsById[championId]
        let rank = appState.favoriteRank(for: championId)
        let isFav = rank != nil
        let openChallengesList = LCUChallenge.uncompletedEligibleChallenges(for: championId, in: appState.challenges)
        let openChallenges = openChallengesList.count
        let targetTitleHits = appState.targetTitleChallenges(for: championId)
        let isTitleTarget = !targetTitleHits.isEmpty
        let challengeTooltip: String = {
            var lines: [String] = []
            if isTitleTarget {
                let tNames = targetTitleHits.prefix(3).map(\.name).joined(separator: ", ")
                lines.append("★ Advances Target Title «\(appState.targetTitleName)»:\n• \(tNames)")
                if let mastery = appState.championMasteryById[championId] {
                    let until = mastery.championPointsUntilNextLevel ?? 0
                    lines.append(
                        until > 0
                            ? "Mastery Level \(mastery.level) • \(until.formatted()) pts to Level \(mastery.level + 1)"
                            : "Mastery Level \(mastery.level) • \(mastery.points.formatted()) pts"
                    )
                }
            }
            if let stat = personalStat {
                lines.append(String(format: "Your Record: %.1f%% WR (%dW-%dL, %.2f KDA)", stat.winRate, stat.wins, stat.games - stat.wins, stat.kda))
            }
            if let meta = metaStat {
                lines.append(String(format: "Your Lobby Meta: %.1f%% WR (%dG)", meta.winRate, meta.games))
            }
            if !openChallengesList.isEmpty {
                let names = openChallengesList.prefix(5).map(\.name).joined(separator: "\n• ")
                let more = openChallenges > 5 ? "\n+\(openChallenges - 5) more" : ""
                lines.append("Open Eligible Challenges (\(openChallenges)):\n• \(names)\(more)")
            }
            return lines.isEmpty ? "Click to swap" : lines.joined(separator: "\n\n")
        }()
        let isSwapping = appState.swapInFlightChampionId == championId

        return Button {
            Task { await appState.benchSwap(championId: championId, isAutomatic: false) }
        } label: {
            CultShiftCard(accent: AppTheme.acidLime) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        ChampionAvatarView(
                            champion: champ,
                            size: 56,
                            borderColor: (isFav || isTitleTarget) ? AppTheme.acidLime : AppTheme.hairlineStrong
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                if let rank {
                                    EditorialTag("FAV #\(rank)", color: AppTheme.acidLime, filled: true)
                                }
                                if isTitleTarget {
                                    EditorialTag("★ TITLE", color: AppTheme.acidLime, filled: true)
                                }
                                if openChallenges > 0 && !isTitleTarget {
                                    EditorialTag("\(openChallenges)C", color: AppTheme.inkPrimary)
                                }
                            }
                            Text((champ?.name ?? "#\(championId)").uppercased())
                                .font(.system(size: 15, weight: .black))
                                .foregroundStyle(AppTheme.inkPrimary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }

                    // Real Personal + Lobby Meta Stats Row
                    HStack(spacing: 6) {
                        if let stat = personalStat {
                            EditorialTag(
                                String(format: "MY %.0f%% (%dG)", stat.winRate, stat.games),
                                color: stat.winRate >= 50 ? AppTheme.acidLime : AppTheme.crimson
                            )
                        } else {
                            EditorialTag("NO PERSONAL DATA", color: AppTheme.inkMuted)
                        }
                        if let mayhem = appState.opggMayhemById[championId] {
                            let wr = appState.opggAramById[championId].map { String(format: " %.1f%%", $0.winRate * 100.0) } ?? ""
                            EditorialTag(
                                "\(mayhem.tierLabel)\(wr)",
                                color: AppTheme.color(forOPGGTier: mayhem.tier),
                                filled: mayhem.tier == 0
                            )
                        } else if let meta = metaStat {
                            EditorialTag(
                            String(format: "META %.0f%%", meta.winRate),
                            color: meta.winRate >= 52 ? AppTheme.acidLime : AppTheme.inkSecondary
                        )
                    }
                }

                if isTitleTarget {
                    titleMasteryProximityRow(championId: championId)
                }

                if let topChallenge = (targetTitleHits.first ?? openChallengesList.first) {
                    Text(topChallenge.name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isTitleTarget ? AppTheme.cyan : AppTheme.inkSecondary)
                        .lineLimit(1)
                }

                HStack(spacing: 0) {
                    Spacer()
                    Text(isSwapping ? "SWAPPING..." : (isFav ? "SWAP PRIORITY" : "SWAP"))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(AppTheme.inkPrimary)
                        .padding(.vertical, 7)
                    Spacer()
                    Rectangle()
                        .fill(isFav ? modeAccent : AppTheme.hairlineStrong)
                        .frame(width: isFav ? 8 : 5)
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(isFav ? AppTheme.surface : AppTheme.panel)
                .overlay(
                    Rectangle()
                        .strokeBorder(isFav ? AppTheme.inkPrimary.opacity(0.8) : AppTheme.hairlineStrong, lineWidth: 1)
                )
            }
            } reveal: {
                if let bal = appState.staticData.balance(for: championId), !bal.pills.isEmpty {
                    HStack(spacing: 5) {
                        ForEach(bal.pills.prefix(2)) { pill in
                            EditorialTag("\(pill.valueText) \(pill.label)", color: pill.isBuff ? AppTheme.cyan : AppTheme.crimson)
                        }
                        Spacer(minLength: 0)
                    }
                } else {
                    Text("ARAM: Neutral balance")
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                }
            }
            .padding(14)
            .editorialPanel(
                background: AppTheme.panel,
                border: (isFav || isTitleTarget) ? modeAccent : AppTheme.hairlineStrong,
                lineWidth: 1
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(challengeTooltip)
        .disabled(isSwapping)
    }

    // MARK: - LIVE HUB (Outside Champ Select — Adapts Automatically When In-Game)

    private var liveHubView: some View {
        let mayhemMatches = archivedMatches.filter(\.isMayhem)
        let workingMatches = mayhemMatches.isEmpty ? archivedMatches : mayhemMatches
        let todayStart = Calendar.current.startOfDay(for: Date())
        let todayMatches = workingMatches.filter { $0.playedAt >= todayStart }
        let todayWins = todayMatches.filter(\.win).count
        let todayLosses = todayMatches.count - todayWins
        let overview = MatchArchiveService.computeOverviewMetrics(workingMatches)
        let tilt = MatchArchiveService.computeSessionTiltMetrics(workingMatches)
        let streakText = overview.currentStreak >= 0 ? "+\(overview.currentStreak)W" : "\(overview.currentStreak)L"

        return ScrollView {
            VStack(spacing: 0) {
                // Concept 1 Atmospheric Splash Hero Banner (Active In-Game Champion OR Latest Match Champion)
                if let liveGame = appState.liveGameSession {
                    liveMatchHeroBanner(liveGame: liveGame)
                } else if let latestMatch = workingMatches.first {
                    idleSplashHeroBanner(match: latestMatch, overview: overview)
                } else {
                    welcomeSplashHeroBanner()
                }

                // Top Session & Pinned Title Strip
                topCockpitStrip(
                    todayMatchesCount: todayMatches.count,
                    todayWins: todayWins,
                    todayLosses: todayLosses,
                    workingMatchesCount: workingMatches.count,
                    streakText: streakText,
                    overview: overview,
                    tilt: tilt
                )

                Rectangle().fill(AppTheme.hairline).frame(height: 1)

                // Magic UI Infinite Marquee — Priority Auto-Swap Favorites Ribbon
                let favChamps = appState.favoriteChampionIds.compactMap { appState.staticData.championsById[$0] }
                if !favChamps.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            EditorialLabel("AUTO-SWAP PRIORITY (\(favChamps.count))", color: modeAccent)
                            Spacer()
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 10)

                        MagicInfiniteMarquee(items: favChamps, speed: 30) { champ in
                            let rank = appState.favoriteRank(for: champ.id) ?? 0
                            let mayhem = appState.opggMayhemById[champ.id]
                            Button {
                                appState.openMetaChampionDetail(champ.id)
                            } label: {
                                HStack(spacing: 7) {
                                    Text("#\(rank)")
                                        .font(.system(size: 9, weight: .black, design: .monospaced))
                                        .foregroundStyle(AppTheme.canvas)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 2)
                                        .background(modeAccent)
                                    ChampionAvatarView(champion: champ, size: 22, borderColor: AppTheme.hairline)
                                    Text(champ.name.uppercased())
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    if let mayhem {
                                        Text(mayhem.tierLabel)
                                            .font(.system(size: 9, weight: .black, design: .monospaced))
                                            .foregroundStyle(AppTheme.color(forOPGGTier: mayhem.tier))
                                    }
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(AppTheme.panel)
                                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(height: 36)
                        .padding(.bottom, 10)
                    }
                    .background(AppTheme.canvas.opacity(0.65))

                    Rectangle().fill(AppTheme.hairline).frame(height: 1)
                }

                // Live In-Game 5v5 Showcase + Full Champion Meta OR Idle Last Match Augment Medallions + Title Progress
                if let liveGame = appState.liveGameSession {
                    liveInGameCockpitSection(liveGame: liveGame)
                } else {
                    if let latestMatch = workingMatches.first, !latestMatch.augmentIds.isEmpty {
                        lastMatchAugmentsShowcase(match: latestMatch)
                        Rectangle().fill(AppTheme.hairline).frame(height: 1)
                    }

                    targetTitleProgressBodySection
                }
            }
        }
    }

    private func liveMatchHeroBanner(liveGame: LiveGameSession) -> some View {
        let champSummary = appState.staticData.championsById[liveGame.localChampionId]
        let mayhem = appState.opggMayhemById[liveGame.localChampionId]
        let classic = appState.opggAramById[liveGame.localChampionId]
        let champName = champSummary?.name ?? mayhem?.name ?? "Live Match"

        var badges: [(String, Color)] = []
        if let classic {
            badges.append((String(format: "%.1f%% WR", classic.winRate * 100.0), AppTheme.hextechGold))
        }
        if let bal = appState.staticData.balance(for: liveGame.localChampionId),
           let firstPill = bal.pills.first {
            badges.append(("\(firstPill.valueText) \(firstPill.label)", firstPill.isBuff ? AppTheme.cyan : AppTheme.crimson))
        }
        if let mayhem {
            badges.append((mayhem.tierLabel, AppTheme.color(forOPGGTier: mayhem.tier)))
        }

        return HextechSplashHeroBanner(
            champion: champSummary,
            title: champName,
            badges: badges,
            subtitle: "ARAM: Mayhem Live Match",
            height: 154
        ) {
            Button("Refresh Match") {
                Task { await appState.refreshLiveGameSession() }
            }
            .buttonStyle(EditorialOutlineButtonStyle())
        }
    }

    private func idleSplashHeroBanner(match: ArchivedMatch, overview: ArchiveOverviewMetrics) -> some View {
        let champ = appState.staticData.championsById[match.championId]
        let champName = champ?.name ?? "Champion #\(match.championId)"
        let winColor = match.win ? AppTheme.cyan : AppTheme.crimson

        var badges: [(String, Color)] = [
            (match.win ? "Victory" : "Defeat", winColor),
            ("\(match.kills)/\(match.deaths)/\(match.assists) · \(String(format: "%.2f", match.kdaRatio)) KDA", AppTheme.hextechGold),
            ("\(match.damageToChampions.formatted()) DMG", AppTheme.inkSecondary)
        ]
        if match.pentaKills > 0 {
            badges.append(("Pentakill", AppTheme.hextechGold))
        } else if match.quadraKills > 0 {
            badges.append(("Quadra Kill", AppTheme.cyan))
        }

        return HextechSplashHeroBanner(
            champion: champ,
            title: champName,
            badges: badges,
            subtitle: "Last ARAM: Mayhem Match · \(Int(match.damagePer1kGold).formatted()) DMG / 1k Gold",
            height: 152
        ) {
            if match.championId > 0 {
                Button("Champion Meta") {
                    appState.openMetaChampionDetail(match.championId)
                }
                .buttonStyle(EditorialOutlineButtonStyle())
            }
        }
    }

    private func welcomeSplashHeroBanner() -> some View {
        let topMasteryId = appState.championMasteryById.values.max(by: { $0.points < $1.points })?.championId ?? 222
        let champ = appState.staticData.championsById[topMasteryId]
        let summonerName = appState.currentSummoner?.riotIdDisplay ?? "Prismatic"

        return HextechSplashHeroBanner(
            champion: champ,
            title: summonerName,
            badges: [
                (appState.isConnected ? "Client Ready" : "Waiting for Client", appState.isConnected ? AppTheme.cyan : AppTheme.hextechGold),
                ("ARAM: Mayhem", AppTheme.hextechGold)
            ],
            subtitle: "Sync your Match Archive or enter a lobby to unlock live 5v5 draft & augment intelligence",
            height: 146
        ) {
            Button("Open Meta") {
                appState.selectedSection = .meta
            }
            .buttonStyle(EditorialPrimaryButtonStyle())
        }
    }

    private func lastMatchAugmentsShowcase(match: ArchivedMatch) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                EditorialLabel("Last Match Augments")
                Spacer()
                Text(match.playedAt, style: .relative)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(AppTheme.inkSecondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(match.augmentIds, id: \.self) { augId in
                        let localAug = appState.staticData.augmentsById[augId]
                        let rarity = localAug?.rarity ?? .silver
                        HextechAugmentMedallion(
                            name: localAug?.name ?? "#\(augId)",
                            subtitle: rarity.rawValue,
                            iconURL: localAug?.iconURL,
                            rarity: rarity,
                            size: 68
                        )
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(18)
        .background(AppTheme.panel.opacity(0.65))
    }

    private func topCockpitStrip(
        todayMatchesCount: Int,
        todayWins: Int,
        todayLosses: Int,
        workingMatchesCount: Int,
        streakText: String,
        overview: ArchiveOverviewMetrics,
        tilt: SessionTiltMetrics
    ) -> some View {
        let kpi1 = hubKpiCell(
            label: "TODAY'S SESSION",
            value: todayMatchesCount == 0 ? "0 GAMES" : "\(todayWins)W – \(todayLosses)L",
            sub: todayMatchesCount == 0
                ? "READY FOR BRIDGE"
                : String(format: "%.0f%% WR TODAY", Double(todayWins) / Double(todayMatchesCount) * 100.0),
            accent: todayMatchesCount == 0 ? AppTheme.inkPrimary : (todayWins >= todayLosses ? AppTheme.acidLime : AppTheme.crimson)
        )
        let kpi2 = hubKpiCell(
            label: "CURRENT STREAK",
            value: workingMatchesCount == 0 ? "—" : streakText,
            sub: "BEST +\(overview.bestWinStreak)W / WORST -\(overview.worstLossStreak)L",
            accent: overview.currentStreak >= 0 ? AppTheme.acidLime : AppTheme.crimson
        )
        let kpi3 = hubKpiCell(
            label: "MENTAL / FATIGUE",
            value: tilt.verdictTitle,
            sub: String(format: "%.1f G/SESS • %d SESSIONS", tilt.avgGamesPerSession, tilt.totalSessions),
            accent: tilt.isWarning ? AppTheme.crimson : AppTheme.acidLime
        )
        let kpi4 = hubKpiCell(
            label: "PARTY & HONOR",
            value: appState.effectivePremades.isEmpty ? "SOLO QUEUE" : "\(appState.effectivePremades.puuids.count) PREMADE",
            sub: appState.lastHonorMessage ?? (appState.autoHonorPremadesEnabled ? "AUTO HONOR ARMED" : "AUTO HONOR OFF"),
            accent: appState.effectivePremades.isEmpty ? AppTheme.inkSecondary : AppTheme.premadeColor
        )

        return ViewThatFits(in: .horizontal) {
            // Wide desktop layout: 4 equal flexible KPI cells + Compact Pinned Target Title filling the right side cleanly
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    kpi1
                    kpi2
                    kpi3
                    kpi4
                }
                .layoutPriority(1)

                compactPinnedTitleHeaderCard
                    .frame(minWidth: 280, idealWidth: 340, maxWidth: 410)
                    .motionPrismaticGlow(accent: modeAccent, active: !appState.targetTitleName.isEmpty)
            }
            .fixedSize(horizontal: false, vertical: true)

            // Narrow window fallback (740px): 2x2 KPI grid + full-width Compact Pinned Target Title
            VStack(spacing: 0) {
                HStack(spacing: 0) { kpi1; kpi2 }
                HStack(spacing: 0) { kpi3; kpi4 }
                compactPinnedTitleHeaderCard
            }
        }
        .background(AppTheme.panel)
    }

    private var compactPinnedTitleHeaderCard: some View {
        let targetId = appState.targetTitleId
        let catalogEntry = appState.staticData.titleCatalog.first { $0.itemId == targetId }
        let challengeById = Dictionary(uniqueKeysWithValues: appState.challenges.map { ($0.id, $0) })
        let mainChallenge = catalogEntry?.challengeId.flatMap { challengeById[$0] }
        let reqLevel = catalogEntry?.requiredLevel ?? mainChallenge?.nextLevel ?? "MASTER"
        let reqThreshold = catalogEntry?.requiredThreshold ?? mainChallenge?.thresholdValue(for: reqLevel) ?? mainChallenge?.nextTierThreshold ?? 0
        let currentVal = mainChallenge?.currentValue ?? 0
        let remaining = max(reqThreshold - currentVal, 0)
        let fraction = reqThreshold > 0 ? min(max(currentVal / reqThreshold, 0.0), 1.0) : 0
        let isUnlocked = mainChallenge?.meetsTier(reqLevel) == true

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                EditorialLabel("PINNED TARGET TITLE", color: AppTheme.acidLime)
                Spacer(minLength: 4)
                if targetId > 0 {
                    Button("UNPIN") {
                        appState.clearTargetTitle()
                        selectedHubTitleChallengeId = nil
                    }
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.crimson)
                    .buttonStyle(.plain)
                }
                Button(targetId > 0 ? "Change" : "Pin Title") {
                    appState.selectedSection = .challenges
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkPrimary)
                .buttonStyle(.plain)
            }

            if targetId == 0 || appState.targetTitleName.isEmpty {
                Text("NO TARGET TITLE PINNED")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("Pin a title in Challenges → BY TITLE to track progress here.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .lineLimit(2)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(appState.targetTitleName.uppercased())
                        .font(.system(size: 16, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    if reqThreshold > 0 {
                        Text("\(Int(currentVal)) / \(Int(reqThreshold))")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundStyle(isUnlocked ? AppTheme.acidLime : AppTheme.inkPrimary)
                    }
                }

                if reqThreshold > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(AppTheme.hairlineStrong)
                            Rectangle()
                                .fill(AppTheme.acidLime)
                                .frame(width: geo.size.width * fraction)
                        }
                    }
                    .frame(height: 5)
                }

                HStack(spacing: 6) {
                    Text(isUnlocked ? "UNLOCKED" : "REQ: \(reqLevel)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(isUnlocked ? AppTheme.acidLime : AppTheme.inkSecondary)
                    Spacer()
                    if reqThreshold > 0 {
                        Text(isUnlocked ? "100% COMPLETE" : "\(Int(ceil(remaining))) LEFT (\(Int(fraction * 100))%)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                }

                // Inline Contributing Challenge Progress (Click to open Champion Progress drawer)
                let contributing = appState.challenges.filter { ch in
                    if let cid = mainChallenge?.id, ch.id == cid { return true }
                    if let parentId = mainChallenge?.id, ch.parentId == parentId { return true }
                    if let kids = mainChallenge?.childrenIds, kids.contains(ch.id) { return true }
                    return false
                }.filter { $0.isChampionTracked || $0.id == mainChallenge?.id }

                if !contributing.isEmpty {
                    VStack(spacing: 5) {
                        ForEach(contributing.prefix(3)) { ch in
                            let targetVal = ch.nextTierThreshold ?? ch.currentThreshold ?? 0
                            let cur = ch.currentValue ?? 0
                            let rem = ch.remainingToNextTier
                            let isOpen = showHubChampionProgress && (selectedHubTitleChallengeId == ch.id || selectedHubTitleChallengeId == nil)
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    if showHubChampionProgress && selectedHubTitleChallengeId == ch.id {
                                        showHubChampionProgress = false
                                    } else {
                                        selectedHubTitleChallengeId = ch.id
                                        showHubChampionProgress = true
                                    }
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(ch.name)
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(isOpen ? AppTheme.acidLime : AppTheme.inkPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(Int(cur))/\(Int(targetVal))")
                                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                        if let rem, !ch.isMaxTier {
                                            Text("\(Int(ceil(rem))) LEFT")
                                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                                .foregroundStyle(AppTheme.acidLime)
                                        }
                                        Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundStyle(AppTheme.acidLime)
                                    }
                                    GeometryReader { barGeo in
                                        ZStack(alignment: .leading) {
                                            Rectangle().fill(AppTheme.hairlineStrong)
                                            Rectangle()
                                                .fill(AppTheme.acidLime)
                                                .frame(width: barGeo.size.width * ch.progressFraction)
                                        }
                                    }
                                    .frame(height: 3)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(isOpen ? AppTheme.acidLime.opacity(0.08) : AppTheme.panel)
                                .overlay(Rectangle().strokeBorder(isOpen ? AppTheme.acidLime : AppTheme.hairlineStrong, lineWidth: 1))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help("Click to toggle Champion Progress for \(ch.name)")
                        }
                    }
                    .padding(.top, 4)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(targetId > 0 ? AppTheme.surface : AppTheme.panel)
        .overlay(Rectangle().strokeBorder(targetId > 0 ? AppTheme.acidLime.opacity(0.45) : AppTheme.hairline, lineWidth: 0.75))
    }

    private func liveInGameCockpitSection(liveGame: LiveGameSession) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            LiveMatchOpggCard(liveGame: liveGame)

            if liveGame.localChampionId > 0 {
                VStack(alignment: .leading, spacing: 10) {
                    EditorialLabel("OP.GG Recommended Build & Augments")
                    OPGGAramChampionDetailView(
                        championId: liveGame.localChampionId,
                        isMayhemMode: true,
                        onBack: nil,
                        embedded: true
                    )
                }
            } else {
                HStack(spacing: 12) {
                    EditorialTag("In Game", color: AppTheme.cyan, filled: true)
                    Text("Waiting for your active champion ID from League Client...")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(AppTheme.inkSecondary)
                    Spacer()
                    Button("Sync Now") {
                        Task {
                            await appState.refreshLiveGameSession()
                            await appState.refreshOPGGMeta(force: false)
                        }
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                }
                .padding(14)
                .editorialPanel()
            }
        }
        .padding(18)
    }

    private func lastMatchRecapSection(match: ArchivedMatch, overview: ArchiveOverviewMetrics) -> some View {
        let champ = appState.staticData.championsById[match.championId]
        let resultColor = match.win ? AppTheme.acidLime : AppTheme.crimson
        let is1v9Carry = match.hasRichTelemetry && match.teamDamagePercentage >= 0.35
        let isDamageRecord = overview.highestDamageRecord.map { $0.value == match.damageToChampions && $0.championId == match.championId && match.damageToChampions > 0 } ?? false
        let isKillsRecord = overview.mostKillsRecord.map { $0.kills == match.kills && $0.championId == match.championId && match.kills > 0 } ?? false

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                EditorialLabel("LAST MATCH RECAP", color: AppTheme.acidLime)
                Text(match.playedAt, style: .relative)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(AppTheme.inkMuted)
                Spacer()
                if isDamageRecord {
                    EditorialTag("★ PERSONAL RECORD: HIGHEST DMG", color: AppTheme.acidLime, filled: true)
                } else if isKillsRecord {
                    EditorialTag("★ PERSONAL RECORD: MOST KILLS", color: AppTheme.acidLime, filled: true)
                }
                if is1v9Carry {
                    EditorialTag(match.win ? "1v9 CARRY" : "TEAM DIFF (35%+ DMG)", color: match.win ? AppTheme.acidLime : AppTheme.crimson)
                }
            }

            HStack(spacing: 14) {
                Rectangle()
                    .fill(resultColor)
                    .frame(width: 3, height: 48)

                ChampionAvatarView(champion: champ, size: 48, borderColor: resultColor)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text((champ?.name ?? "#\(match.championId)").uppercased())
                            .font(.system(size: 16, weight: .black))
                            .foregroundStyle(AppTheme.inkPrimary)
                        EditorialTag(match.win ? "VICTORY" : "DEFEAT", color: resultColor, filled: match.win)
                        if match.pentaKills > 0 {
                            EditorialTag("PENTAKILL", color: AppTheme.acidLime, filled: true)
                        } else if match.quadraKills > 0 {
                            EditorialTag("QUADRA", color: AppTheme.acidLime)
                        }
                    }

                    HStack(spacing: 10) {
                        Text("\(match.kills) / \(match.deaths) / \(match.assists) (\(String(format: "%.2f", match.kdaRatio)) KDA)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkPrimary)
                        Text("•").foregroundStyle(AppTheme.inkMuted)
                        Text("\(match.damageToChampions.formatted()) DMG")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                        if match.hasRichTelemetry && match.teamDamagePercentage > 0 {
                            Text(String(format: "(%.0f%% TEAM)", match.teamDamagePercentage * 100.0))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(is1v9Carry ? AppTheme.acidLime : AppTheme.inkMuted)
                        }
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Int(match.damagePer1kGold).formatted())")
                        .font(.system(size: 16, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.acidLime)
                    Text("DMG / 1K GOLD")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                }
            }

            if !match.augmentIds.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(match.augmentIds, id: \.self) { augId in
                            if let aug = appState.staticData.augmentsById[augId] {
                                EditorialTag(aug.name, color: AppTheme.color(for: aug.rarity))
                            } else {
                                EditorialTag("#\(augId)", color: AppTheme.inkMuted)
                            }
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(AppTheme.surface)
    }

    private var targetTitleProgressBodySection: some View {
        let targetId = appState.targetTitleId
        let catalogEntry = appState.staticData.titleCatalog.first { $0.itemId == targetId }
        let challengeById = Dictionary(uniqueKeysWithValues: appState.challenges.map { ($0.id, $0) })
        let mainChallenge = catalogEntry?.challengeId.flatMap { challengeById[$0] }
        let subChallenges: [LCUChallenge] = appState.targetTitleChallengeIds.compactMap { challengeById[$0] }
        let champTrackedSubChallenges = subChallenges.filter(\.isChampionTracked)
        let inspectedHubChallenge: LCUChallenge? = {
            if let selId = selectedHubTitleChallengeId, let found = subChallenges.first(where: { $0.id == selId && $0.isChampionTracked }) {
                return found
            }
            if let mainChallenge, mainChallenge.isChampionTracked {
                return mainChallenge
            }
            return champTrackedSubChallenges.first
        }()

        return Group {
            if targetId > 0 && !appState.targetTitleName.isEmpty && showHubChampionProgress, let inspected = inspectedHubChallenge {
                VStack(alignment: .leading, spacing: 10) {
                    // Champion Progress Grid for Selected / Active Champion-Tracked Sub-Challenge
                    if true {
                        let eligible = inspected.eligibleChampions(from: appState.staticData.allChampionsSorted)
                        let doneSet = inspected.completedChampionSet
                        let doneCount = eligible.filter { doneSet.contains($0.id) }.count
                        let missingCount = max(eligible.count - doneCount, 0)
                        let shownChamps = eligible
                            .filter { champ in
                                let isDone = doneSet.contains(champ.id)
                                switch hubTitleChampFilter {
                                case .completed: return isDone
                                case .missing: return !isDone
                                case .all: return true
                                }
                            }
                            .sorted { lhs, rhs in
                                switch hubTitleChampSort {
                                case .alphabetical:
                                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                                case .mastery:
                                    let lM = appState.championMasteryById[lhs.id]
                                    let rM = appState.championMasteryById[rhs.id]
                                    let lLvl = lM?.level ?? 0
                                    let rLvl = rM?.level ?? 0
                                    if lLvl != rLvl { return lLvl > rLvl }
                                    let lPts = lM?.points ?? 0
                                    let rPts = rM?.points ?? 0
                                    if lPts != rPts { return lPts > rPts }
                                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                                }
                            }

                        VStack(alignment: .leading, spacing: 8) {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) {
                                    EditorialLabel("CHAMPION PROGRESS · \(inspected.name.uppercased())", color: AppTheme.acidLime)
                                    Spacer()
                                    hubTitleSortStrip
                                    hubTitleFilterStrip(doneCount: doneCount, missingCount: missingCount, totalCount: eligible.count)
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    EditorialLabel("CHAMPION PROGRESS · \(inspected.name.uppercased())", color: AppTheme.acidLime)
                                    HStack(spacing: 8) {
                                        hubTitleSortStrip
                                        Spacer()
                                        hubTitleFilterStrip(doneCount: doneCount, missingCount: missingCount, totalCount: eligible.count)
                                    }
                                }
                            }

                            // Instant Hover Mastery Readout Bar (zero-delay on macOS)
                            HStack(spacing: 10) {
                                if let hoveredId = hoveredTitleChampionId,
                                   let hoveredChamp = appState.staticData.championsById[hoveredId] {
                                    let hoveredDone = doneSet.contains(hoveredId)
                                    let mastery = appState.championMasteryById[hoveredId]
                                    let lvl = mastery?.level ?? 0
                                    let pts = mastery?.points ?? 0
                                    EditorialTag(hoveredChamp.name.uppercased(), color: AppTheme.acidLime, filled: true)
                                    EditorialMetricPill(label: "MASTERY", value: "LVL \(lvl)", valueColor: lvl >= 10 ? AppTheme.acidLime : AppTheme.inkPrimary)
                                    Text("\(pts.formatted()) PTS")
                                        .font(.system(size: 11, weight: .black, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    if let untilNext = mastery?.championPointsUntilNextLevel, untilNext > 0 {
                                        Text("•  \(untilNext.formatted()) PTS TO LVL \(lvl + 1)")
                                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                    }
                                    Spacer()
                                    EditorialTag(hoveredDone ? "✓ COMPLETED" : "MISSING", color: hoveredDone ? AppTheme.acidLime : AppTheme.crimson)
                                } else {
                                    Text("HOVER ANY CHAMPION BELOW TO INSPECT MASTERY LEVEL & POINTS")
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                    Spacer()
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(AppTheme.panel)
                            .overlay(Rectangle().strokeBorder(hoveredTitleChampionId != nil ? AppTheme.acidLime.opacity(0.6) : AppTheme.hairline, lineWidth: 1))

                            if shownChamps.isEmpty {
                                Text(hubTitleChampFilter == .completed
                                     ? "No champions completed yet for this challenge."
                                     : "All eligible champions completed!")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.inkSecondary)
                                    .padding(.vertical, 6)
                            } else {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 58, maximum: 76), spacing: 8)], spacing: 10) {
                                    ForEach(shownChamps) { champ in
                                        let isDone = doneSet.contains(champ.id)
                                        let isHovered = hoveredTitleChampionId == champ.id
                                        let mastery = appState.championMasteryById[champ.id]
                                        VStack(spacing: 4) {
                                            ZStack(alignment: .bottomTrailing) {
                                                ChampionAvatarView(
                                                    champion: champ,
                                                    size: 46,
                                                    borderColor: isHovered ? AppTheme.acidLime : (isDone ? AppTheme.acidLime.opacity(0.75) : AppTheme.hairline),
                                                    monochrome: !isDone && !isHovered
                                                )
                                                if isHovered || (hubTitleChampSort == .mastery && (mastery?.level ?? 0) > 0) {
                                                    Text("M\(mastery?.level ?? 0)")
                                                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                                                        .foregroundStyle(isHovered ? AppTheme.canvas : AppTheme.inkPrimary)
                                                        .padding(.horizontal, 4)
                                                        .padding(.vertical, 1)
                                                        .background(isHovered ? AppTheme.acidLime : AppTheme.canvas.opacity(0.88))
                                                } else if isDone {
                                                    Text("✓")
                                                        .font(.system(size: 9, weight: .black, design: .monospaced))
                                                        .foregroundStyle(AppTheme.canvas)
                                                        .padding(.horizontal, 3)
                                                        .padding(.vertical, 1)
                                                        .background(AppTheme.acidLime)
                                                }
                                            }
                                            Text(champ.name)
                                                .font(.system(size: 10, weight: (isHovered || isDone) ? .bold : .regular))
                                                .foregroundStyle(isHovered ? AppTheme.acidLime : (isDone ? AppTheme.inkPrimary : AppTheme.inkSecondary))
                                                .lineLimit(1)
                                        }
                                        .contentShape(Rectangle())
                                        .onHover { hovering in
                                            if hovering {
                                                hoveredTitleChampionId = champ.id
                                            } else if hoveredTitleChampionId == champ.id {
                                                hoveredTitleChampionId = nil
                                            }
                                        }
                                        .help(pinnedTitleMasteryTooltip(for: champ, isDone: isDone))
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(AppTheme.surface)
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                }
                .padding(18)
            }
        }
    }

    private var hubTitleSortStrip: some View {
        HStack(spacing: 0) {
            ForEach(HubTitleChampSort.allCases) { mode in
                let sel = hubTitleChampSort == mode
                Button {
                    hubTitleChampSort = mode
                } label: {
                    Text(mode.rawValue)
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

    private func hubTitleFilterStrip(doneCount: Int, missingCount: Int, totalCount: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(HubTitleChampFilter.allCases) { filter in
                let sel = hubTitleChampFilter == filter
                let label: String = {
                    switch filter {
                    case .completed: return "DONE (\(doneCount))"
                    case .missing: return "MISSING (\(missingCount))"
                    case .all: return "ALL (\(totalCount))"
                    }
                }()
                Button {
                    hubTitleChampFilter = filter
                } label: {
                    Text(label)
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

    private func titleMasteryProximityRow(championId: Int) -> some View {
        let mastery = appState.championMasteryById[championId]
        let lvl = mastery?.level ?? 0
        let untilNext = mastery?.championPointsUntilNextLevel ?? 0
        let isVeryClose = untilNext > 0 && untilNext <= 2500

        let formattedRemaining: String = {
            if mastery == nil { return "M0 • NO MASTERY YET" }
            if untilNext <= 0 { return "M\(lvl) • READY / NEXT MILESTONE" }
            if untilNext >= 1000 {
                return String(format: "%.1fk PTS TO M%d", Double(untilNext) / 1000.0, lvl + 1)
            }
            return "\(untilNext) PTS TO M\(lvl + 1)"
        }()

        return HStack(spacing: 6) {
            Text("M\(lvl)")
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundStyle(AppTheme.canvas)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(isVeryClose ? AppTheme.acidLime : AppTheme.cyan)
            Text(formattedRemaining)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(isVeryClose ? AppTheme.acidLime : AppTheme.inkPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(isVeryClose ? AppTheme.acidLime.opacity(0.75) : AppTheme.cyan.opacity(0.55), lineWidth: 1))
    }

    private func pinnedTitleMasteryTooltip(for champ: ChampionSummary, isDone: Bool) -> String {
        let status = isDone ? "✓ Completed" : "Missing"
        guard let mastery = appState.championMasteryById[champ.id] else {
            return "\(champ.name) (\(status))\nMastery Level 0 • 0 pts"
        }
        var lines = [
            "\(champ.name) (\(status))",
            "Mastery Level \(mastery.level) • \(mastery.points.formatted()) pts"
        ]
        if let untilNext = mastery.championPointsUntilNextLevel, untilNext > 0 {
            lines.append("Next Level: \(untilNext.formatted()) pts left")
        }
        return lines.joined(separator: "\n")
    }

    private func hubKpiCell(label: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            EditorialLabel(label, color: AppTheme.inkSecondary)
            Text(value)
                .font(.system(size: 20, weight: .black, design: .monospaced))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 0.5))
    }
}

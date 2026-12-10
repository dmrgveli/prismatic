import SwiftUI

public struct PlayerLookupView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent

    @State private var queryText: String = ""
    @State private var isSearching: Bool = false
    @State private var isLoadingFullHistory: Bool = false
    @State private var historyProgressText: String? = nil
    @State private var historyTask: Task<Void, Never>? = nil
    @State private var visibleMatchLimit: Int = 25
    @State private var errorMessage: String? = nil
    @State private var report: PlayerLookupReport? = nil
    @State private var mayhemOnly: Bool = true
    @State private var rankedOnly: Bool = false
    @State private var recentQueries: [String] = []

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                searchHeaderPanel

                if let errorMessage {
                    HStack(spacing: 10) {
                        EditorialTag("NOT FOUND", color: AppTheme.crimson, filled: true)
                        Text(errorMessage)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkPrimary)
                        Spacer()
                    }
                    .padding(12)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(AppTheme.crimson.opacity(0.6), lineWidth: 1))
                }

                if isSearching {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        EditorialLabel("LOOKING UP PLAYER VIA LEAGUE CLIENT & SGP...", color: modeAccent)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.panel)
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                } else if let report {
                    playerReportBody(report)
                } else {
                    quickSuggestionsPanel
                }
            }
            .padding(18)
        }
        .background(AppTheme.canvas)
        .onAppear {
            if report == nil, let existing = appState.inspectedPlayerReport {
                report = existing
                queryText = existing.summoner.riotIdDisplay
            }
            consumePendingGlobalLookup()
        }
        .onChange(of: appState.pendingPlayerLookupQuery) { _, _ in
            consumePendingGlobalLookup()
        }
        .onDisappear {
            historyTask?.cancel()
            historyTask = nil
            isLoadingFullHistory = false
        }
    }

    private func consumePendingGlobalLookup() {
        guard let pending = appState.pendingPlayerLookupQuery else { return }
        let trimmed = pending.trimmingCharacters(in: .whitespacesAndNewlines)
        appState.pendingPlayerLookupQuery = nil
        guard !trimmed.isEmpty else { return }
        queryText = trimmed
        Task { await performLookup(trimmed) }
    }

    private var searchHeaderPanel: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation(.easeOut(duration: 0.16)) {
                    appState.exitPlayerInspection()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 10.5, weight: .bold))
                    Text("Go Home")
                }
            }
            .buttonStyle(EditorialPrimaryButtonStyle())

            if !recentQueries.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Text("Recent:")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.inkMuted)
                        ForEach(recentQueries, id: \.self) { q in
                            Button(q) {
                                queryText = q
                                Task { await performLookup(q) }
                            }
                            .buttonStyle(EditorialOutlineButtonStyle())
                        }
                    }
                }
            } else {
                Text("Switch ARAM / RIFT / ARENA above to inspect this player across modes.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let rep = report {
                let riotId = rep.summoner.riotIdDisplay
                let alreadyInSquad = appState.squadRiotIds.contains { $0.caseInsensitiveCompare(riotId) == .orderedSame }
                Button(alreadyInSquad ? "In Squad" : "Add to Squad") {
                    appState.addSquadMember(riotId)
                }
                .buttonStyle(EditorialOutlineButtonStyle(border: alreadyInSquad ? AppTheme.hairline : modeAccent.opacity(0.8), foreground: alreadyInSquad ? AppTheme.inkMuted : modeAccent))
                .disabled(alreadyInSquad)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .editorialPanel()
    }

    private var quickSuggestionsPanel: some View {
        let topTeammates = MatchArchiveService.aggregateByTeammate(
            appState.archiveStore.matches,
            friends: appState.friends
        )
        .filter { $0.displayName.contains("#") }
        .prefix(8)

        return VStack(alignment: .leading, spacing: 12) {
            EditorialLabel("FREQUENT TEAMMATES & FRIENDS", color: AppTheme.inkSecondary)
            if topTeammates.isEmpty {
                Text("Type any player's Riot ID (Name#Tag) above to inspect their Ranked tier, Top Masteries, recent ARAM: Mayhem stats, and your personal Head-to-Head record.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.inkSecondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190, maximum: 260), spacing: 8)], spacing: 8) {
                    ForEach(Array(topTeammates)) { tm in
                        Button {
                            queryText = tm.displayName
                            Task { await performLookup(tm.displayName) }
                        } label: {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tm.displayName)
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .lineLimit(1)
                                    Text(String(format: "%dG WITH YOU • %.0f%% WR", tm.games, tm.winRate))
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(tm.winRate >= 50 ? modeAccent : AppTheme.inkSecondary)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .background(AppTheme.surface)
                            .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!appState.isConnected)
                    }
                }
            }
        }
        .padding(16)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func playerReportBody(_ rep: PlayerLookupReport) -> some View {
        let mode = appState.selectedMode
        let modeMatches: [ArchivedMatch] = {
            switch mode {
            case .aram:
                let aramAll = rep.recentMatches.filter(\.isAramMode)
                let mayhem = aramAll.filter(\.isMayhem)
                return mayhemOnly && !mayhem.isEmpty ? mayhem : aramAll
            case .summonersRift:
                let srAll = rep.recentMatches.filter(\.isSummonersRift)
                if rankedOnly {
                    return srAll.filter { $0.queueId == 420 || $0.queueId == 440 }
                }
                return srAll
            case .arena:
                return rep.recentMatches.filter(\.isArena)
            }
        }()

        let overview = MatchArchiveService.computeOverviewMetrics(modeMatches)
        let topChamps = Array(MatchArchiveService.aggregateByChampion(modeMatches).sorted { $0.games > $1.games }.prefix(6))
        let topAugs = Array(MatchArchiveService.aggregateByAugment(modeMatches).sorted { $0.games > $1.games }.prefix(6))
        let h2h = computeHeadToHead(targetPuuid: rep.summoner.puuid)

        let signatureChampId = rep.topMasteries.first?.championId ?? topChamps.first?.championId ?? 222
        let signatureChamp = appState.staticData.championsById[signatureChampId]

        let modeSubtitle: String = {
            switch mode {
            case .aram:
                return modeMatches.isEmpty
                    ? "No ARAM matches found in scanned history"
                    : String(format: "%d %@ Games · %.1f%% WR · %.2f KDA", overview.totalGames, mayhemOnly ? "Mayhem" : "ARAM", overview.winRate, overview.avgKDA)
            case .summonersRift:
                return modeMatches.isEmpty
                    ? "No Summoner's Rift matches found in scanned history"
                    : String(format: "%d %@ Games · %.1f%% WR · %.2f KDA", overview.totalGames, rankedOnly ? "Ranked SR" : "Rift", overview.winRate, overview.avgKDA)
            case .arena:
                if modeMatches.isEmpty {
                    return "No Arena matches found in scanned history"
                }
                let placed = modeMatches.filter { $0.placement > 0 }
                let avgPlace = placed.isEmpty ? 0.0 : Double(placed.reduce(0) { $0 + $1.placement }) / Double(placed.count)
                let top4 = modeMatches.filter { ($0.placement > 0 && $0.placement <= 4) || $0.win }.count
                let top4Rate = Double(top4) / Double(max(modeMatches.count, 1)) * 100.0
                return String(format: "%d Arena Games · %.1f%% Top 4 · #%.2f Avg Place", modeMatches.count, top4Rate, avgPlace)
            }
        }()

        let snapshotLabel: String = {
            let scope = rep.reachedHistoryEnd ? "FULL" : "RECENT"
            switch mode {
            case .aram:
                return "\(scope) \(mayhemOnly ? "ARAM: MAYHEM" : "ALL ARAM") SNAPSHOT (\(modeMatches.count) GAMES • \(rep.sourceLabel))"
            case .summonersRift:
                return "\(scope) \(rankedOnly ? "RANKED RIFT" : "SUMMONER'S RIFT") SNAPSHOT (\(modeMatches.count) GAMES • \(rep.sourceLabel))"
            case .arena:
                return "\(scope) ARENA (2V2V2V2) SNAPSHOT (\(modeMatches.count) GAMES • \(rep.sourceLabel))"
            }
        }()

        return VStack(alignment: .leading, spacing: 14) {
            // 1) Persistent Player Identity Hero Banner (Stays across ARAM / RIFT / ARENA with compact Ranked Crest Icons)
            playerHeroBanner(
                rep: rep,
                signatureChamp: signatureChamp,
                subtitle: modeSubtitle,
                h2h: h2h
            )

            // 2) Mode-Specific Filter Strip + Full History Loader
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    EditorialLabel(snapshotLabel, color: modeAccent)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    fullHistoryControls(rep: rep)
                    modeSpecificToggle(mode: mode)
                }
                VStack(alignment: .leading, spacing: 8) {
                    EditorialLabel(snapshotLabel, color: modeAccent)
                    HStack(spacing: 10) {
                        fullHistoryControls(rep: rep)
                        Spacer()
                        modeSpecificToggle(mode: mode)
                    }
                }
            }

            if isLoadingFullHistory, let progress = historyProgressText {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(progress.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(modeAccent)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(AppTheme.panel)
                .overlay(Rectangle().strokeBorder(modeAccent.opacity(0.45), lineWidth: 1))
            }

            // 2b) Rift Mode Ranked Standing Breakdown (Compact Solo/Duo & Flex W-L Strip)
            if mode == .summonersRift, let ranked = rep.ranked, (ranked.soloDuo != nil || ranked.flex != nil) {
                riftRankedStandingStrip(ranked: ranked)
            }

            // 3) Mode-Specific 5 Equal-Width KPI Cards
            modeSpecificKPIRow(mode: mode, matches: modeMatches, overview: overview)

            // 3b) ObsidianUI Status Bars — Last 20 Mode-Specific Form Strip
            if !modeMatches.isEmpty {
                ObsidianMatchFormStrip(
                    title: "\(mode.shortLabel) RECENT FORM (LAST 20)",
                    matches: modeMatches,
                    championsById: appState.staticData.championsById,
                    isArena: mode == .arena,
                    accent: modeAccent
                )
            }

            // 4) Full-Width 3-Column Summary Grid (Mode-Adapted Middle Column)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                // Column 1: Top Champions in Active Mode
                VStack(alignment: .leading, spacing: 8) {
                    EditorialLabel("RECENT TOP CHAMPIONS")
                    if topChamps.isEmpty {
                        Text("No \(mode.shortLabel) matches found.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.inkSecondary)
                    } else {
                        ForEach(topChamps) { stat in
                            let champ = appState.staticData.championsById[stat.championId]
                            HStack(spacing: 8) {
                                ChampionAvatarView(champion: champ, size: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(champ?.name ?? "#\(stat.championId)")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    Text(String(format: "%.2f KDA • %dG", stat.kda, stat.games))
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Spacer()
                                Text(String(format: "%.0f%%", stat.winRate))
                                    .font(.system(size: 11.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(stat.winRate >= 50 ? modeAccent : AppTheme.crimson)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .hextechFrame(cut: 8)

                // Column 2: Mode-Specific (ARAM/Arena -> Top Augments, Rift -> Lane Breakdown)
                if mode == .summonersRift {
                    riftRoleBreakdownCard(matches: modeMatches)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        EditorialLabel(mode == .arena ? "RECENT ARENA AUGMENTS" : "RECENT TOP AUGMENTS")
                        if topAugs.isEmpty {
                            Text("No augment data in recent \(mode.shortLabel) matches.")
                                .font(.caption)
                                .foregroundStyle(AppTheme.inkSecondary)
                        } else {
                            ForEach(topAugs) { stat in
                                let aug = appState.staticData.augmentsById[stat.augmentId]
                                let rarity = aug?.rarity ?? .silver
                                let color = AppTheme.color(for: rarity)
                                HStack(spacing: 8) {
                                    MetaRemoteIcon(url: aug?.iconURL, size: 28, borderColor: color, fallbackText: "AU")
                                    Text(aug?.name ?? "#\(stat.augmentId)")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(color)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(String(format: "%.0f%% (%d)", stat.winRate, stat.games))
                                        .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                        .foregroundStyle(stat.winRate >= 50 ? modeAccent : AppTheme.crimson)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .hextechFrame(cut: 8)
                }

                // Column 3: Top Champion Mastery (Account-Wide)
                VStack(alignment: .leading, spacing: 8) {
                    EditorialLabel("TOP CHAMPION MASTERY")
                    if rep.topMasteries.isEmpty {
                        Text("Mastery data unavailable.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.inkSecondary)
                    } else {
                        ForEach(rep.topMasteries.prefix(6), id: \.championId) { m in
                            let champ = appState.staticData.championsById[m.championId]
                            HStack(spacing: 8) {
                                ChampionAvatarView(champion: champ, size: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(champ?.name ?? "#\(m.championId)")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                    Text("\(m.points.formatted()) PTS")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                }
                                Spacer()
                                EditorialTag("M\(m.level)", color: m.level >= 10 ? modeAccent : AppTheme.cyan)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .hextechFrame(cut: 8)
            }

            // 5) Mode-Specific Match History
            if !modeMatches.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        EditorialLabel("\(mode.shortLabel) MATCH HISTORY (SHOWING \(min(modeMatches.count, visibleMatchLimit)) OF \(modeMatches.count))")
                        Spacer()
                    }
                    VStack(spacing: 0) {
                        ForEach(modeMatches.prefix(visibleMatchLimit)) { match in
                            lookupMatchRow(match: match, mode: mode)
                        }
                    }
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    if modeMatches.count > visibleMatchLimit {
                        HStack {
                            Spacer()
                            Button("SHOW MORE MATCHES (+50)  [\(modeMatches.count - visibleMatchLimit) REMAINING]") {
                                visibleMatchLimit += 50
                            }
                            .buttonStyle(EditorialOutlineButtonStyle())
                            Spacer()
                        }
                        .padding(.top, 4)
                    }
                }
            }
        }
        .id(mode)
        .transition(.opacity)
        .animation(.easeOut(duration: 0.18), value: mode)
    }

    private func playerHeroBanner(
        rep: PlayerLookupReport,
        signatureChamp: ChampionSummary?,
        subtitle: String,
        h2h: (withGames: Int, withWins: Int, vsGames: Int, vsWins: Int)
    ) -> some View {
        HStack(spacing: 16) {
            ChampionAvatarView(champion: signatureChamp, size: 54, borderColor: AppTheme.hairlineStrong)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    MotionTextScramble(
                        rep.summoner.riotIdDisplay,
                        font: .system(size: 22, weight: .bold),
                        color: AppTheme.inkPrimary
                    )
                    .lineLimit(1)
                }

                // Compact Ranked Tier Badges with Tier Crest Icons + Level (Persistent across all 3 modes)
                HStack(spacing: 6) {
                    if let solo = rep.ranked?.soloDuo {
                        compactRankedCrestPill(queueLabel: "SOLO", entry: solo, accent: AppTheme.hextechGold)
                    }
                    if let flex = rep.ranked?.flex {
                        compactRankedCrestPill(queueLabel: "FLEX", entry: flex, accent: AppTheme.cyan)
                    }
                    if rep.ranked?.soloDuo == nil && rep.ranked?.flex == nil {
                        EditorialTag("UNRANKED", color: AppTheme.inkSecondary)
                    }
                    if let lvl = rep.summoner.summonerLevel, lvl > 0 {
                        EditorialTag("LVL \(lvl)", color: AppTheme.inkSecondary)
                    }
                }

                Text(subtitle)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 10)

            h2hBadges(h2h: h2h)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.canvas)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func compactRankedCrestPill(queueLabel: String, entry: RankedQueueEntry, accent: Color) -> some View {
        HStack(spacing: 5) {
            if let crestURL = CommunityDragonService.rankedTierIconURL(tier: entry.tier ?? "") {
                AsyncImage(url: crestURL) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                    } else {
                        Rectangle().fill(accent).frame(width: 3, height: 11)
                    }
                }
                .frame(width: 16, height: 16)
            } else {
                Rectangle().fill(accent).frame(width: 3, height: 11)
            }

            Text("\(queueLabel) \(entry.displayRank)")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(AppTheme.surface)
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
        .fixedSize()
    }

    @ViewBuilder
    private func modeSpecificToggle(mode: AppGameMode) -> some View {
        switch mode {
        case .aram:
            Toggle("MAYHEM ONLY", isOn: $mayhemOnly)
                .toggleStyle(.checkbox)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .fixedSize()
        case .summonersRift:
            Toggle("RANKED ONLY", isOn: $rankedOnly)
                .toggleStyle(.checkbox)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .fixedSize()
        case .arena:
            EmptyView()
        }
    }

    private func riftRankedStandingStrip(ranked: RankedStatsResponse) -> some View {
        HStack(spacing: 10) {
            if let solo = ranked.soloDuo {
                riftQueueCard(title: "RANKED SOLO / DUO", entry: solo, accent: AppTheme.hextechGold)
            }
            if let flex = ranked.flex {
                riftQueueCard(title: "RANKED FLEX 5V5", entry: flex, accent: AppTheme.cyan)
            }
        }
    }

    private func riftQueueCard(title: String, entry: RankedQueueEntry, accent: Color) -> some View {
        HStack(spacing: 10) {
            if let crestURL = CommunityDragonService.rankedTierIconURL(tier: entry.tier ?? "") {
                AsyncImage(url: crestURL) { phase in
                    if case .success(let img) = phase {
                        img.resizable().interpolation(.high).scaledToFit()
                    } else {
                        Rectangle().fill(accent.opacity(0.2))
                    }
                }
                .frame(width: 30, height: 30)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkMuted)
                Text(entry.displayRank)
                    .font(.system(size: 12.5, weight: .black, design: .monospaced))
                    .foregroundStyle(AppTheme.inkPrimary)
            }
            Spacer()
            Text(entry.recordSummary)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(entry.winRate >= 50 ? modeAccent : AppTheme.crimson)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    @ViewBuilder
    private func modeSpecificKPIRow(mode: AppGameMode, matches: [ArchivedMatch], overview: ArchiveOverviewMetrics) -> some View {
        switch mode {
        case .aram:
            kpiResponsiveGrid(cards: [
                ("RECENT GAMES", "\(overview.totalGames)", "\(overview.wins)W – \(overview.losses)L", AppTheme.inkPrimary),
                ("WIN RATE", matches.isEmpty ? "—" : String(format: "%.1f%%", overview.winRate), "RECENT SAMPLE", overview.winRate >= 50 ? modeAccent : AppTheme.crimson),
                ("AVG KDA", matches.isEmpty ? "—" : String(format: "%.2f", overview.avgKDA), String(format: "%.1f DEATHS/G", overview.avgDeaths), AppTheme.cyan),
                ("AVG DMG", matches.isEmpty ? "—" : overview.avgDamage.formatted(), "\(overview.avgDPM.formatted()) DPM", AppTheme.inkPrimary),
                ("MULTIKILLS", "\(overview.totalPentas)P / \(overview.totalQuadras)Q", "PENTAS & QUADRAS", overview.totalPentas > 0 ? modeAccent : AppTheme.inkSecondary)
            ])
        case .summonersRift:
            let avgCS = matches.isEmpty ? 0.0 : matches.reduce(0.0) { $0 + $1.csPerMinute } / Double(matches.count)
            let avgVision = matches.isEmpty ? 0.0 : Double(matches.reduce(0) { $0 + $1.visionScore }) / Double(matches.count)
            kpiResponsiveGrid(cards: [
                ("RIFT GAMES", "\(overview.totalGames)", "\(overview.wins)W – \(overview.losses)L", AppTheme.inkPrimary),
                ("WIN RATE", matches.isEmpty ? "—" : String(format: "%.1f%%", overview.winRate), rankedOnly ? "RANKED SAMPLE" : "RECENT SAMPLE", overview.winRate >= 50 ? modeAccent : AppTheme.crimson),
                ("AVG KDA", matches.isEmpty ? "—" : String(format: "%.2f", overview.avgKDA), String(format: "%.1f DEATHS/G", overview.avgDeaths), AppTheme.cyan),
                ("AVG CS/MIN", matches.isEmpty ? "—" : String(format: "%.1f", avgCS), "FARMING PACE", AppTheme.inkPrimary),
                ("AVG VISION", matches.isEmpty ? "—" : String(format: "%.1f", avgVision), "VISION SCORE", modeAccent)
            ])
        case .arena:
            let placed = matches.filter { $0.placement > 0 }
            let avgPlace = placed.isEmpty ? 0.0 : Double(placed.reduce(0) { $0 + $1.placement }) / Double(placed.count)
            let top4Count = matches.filter { ($0.placement > 0 && $0.placement <= 4) || $0.win }.count
            let firsts = matches.filter { $0.placement == 1 }.count
            let top4Rate = matches.isEmpty ? 0.0 : Double(top4Count) / Double(matches.count) * 100.0
            kpiResponsiveGrid(cards: [
                ("ARENA GAMES", "\(matches.count)", "\(top4Count) TOP 4 – \(matches.count - top4Count) BOT 4", AppTheme.inkPrimary),
                ("TOP 4 RATE", matches.isEmpty ? "—" : String(format: "%.1f%%", top4Rate), "PODIUM FINISHES", top4Rate >= 50 ? modeAccent : AppTheme.crimson),
                ("AVG PLACE", placed.isEmpty ? "—" : String(format: "#%.2f", avgPlace), "8-TEAM LOBBY", avgPlace > 0 && avgPlace <= 4.0 ? modeAccent : AppTheme.inkPrimary),
                ("1ST PLACES", "\(firsts)", "ARENA VICTORIES", firsts > 0 ? AppTheme.hextechGold : AppTheme.inkSecondary),
                ("AVG DMG", matches.isEmpty ? "—" : overview.avgDamage.formatted(), String(format: "%.2f AVG KDA", overview.avgKDA), AppTheme.cyan)
            ])
        }
    }

    private func kpiResponsiveGrid(cards: [(String, String, String, Color)]) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                ForEach(Array(cards.enumerated()), id: \.offset) { _, c in
                    lookupKPICard(c.0, c.1, c.2, c.3)
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(cards.enumerated()), id: \.offset) { _, c in
                    lookupKPICard(c.0, c.1, c.2, c.3)
                }
            }
        }
    }

    private func riftRoleBreakdownCard(matches: [ArchivedMatch]) -> some View {
        let grouped = Dictionary(grouping: matches, by: \.normalizedRole)
        let roles = grouped.map { role, list -> (role: String, games: Int, winRate: Double) in
            let wins = list.filter(\.win).count
            let wr = list.isEmpty ? 0.0 : Double(wins) / Double(list.count) * 100.0
            return (role, list.count, wr)
        }.sorted { $0.games > $1.games }

        return VStack(alignment: .leading, spacing: 8) {
            EditorialLabel("RIFT LANE BREAKDOWN")
            if roles.isEmpty {
                Text("No Summoner's Rift lane data yet.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.inkSecondary)
            } else {
                ForEach(roles, id: \.role) { item in
                    HStack(spacing: 8) {
                        EditorialTag(item.role, color: modeAccent)
                        Text("\(item.games) GAMES")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                        Spacer()
                        Text(String(format: "%.0f%% WR", item.winRate))
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(item.winRate >= 50 ? modeAccent : AppTheme.crimson)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .hextechFrame(cut: 8)
    }

    private func lookupMatchRow(match: ArchivedMatch, mode: AppGameMode) -> some View {
        let champ = appState.staticData.championsById[match.championId]
        let isPositive = mode == .arena ? ((match.placement > 0 && match.placement <= 4) || match.win) : match.win
        let resColor = isPositive ? modeAccent : AppTheme.crimson

        return HStack(spacing: 10) {
            Rectangle().fill(resColor).frame(width: 3, height: 34)
            ChampionAvatarView(champion: champ, size: 34, borderColor: resColor)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text((champ?.name ?? "#\(match.championId)").uppercased())
                        .font(.system(size: 11.5, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)

                    if mode == .arena {
                        let placeLabel = match.placement > 0 ? "#\(match.placement)" : (match.win ? "TOP 4" : "BOT 4")
                        EditorialTag(placeLabel, color: match.placement == 1 ? AppTheme.hextechGold : resColor, filled: match.placement == 1 || isPositive)
                    } else {
                        EditorialTag(match.win ? "WIN" : "LOSS", color: resColor, filled: match.win)
                    }

                    if mode == .aram && match.isMayhem {
                        EditorialTag("MAYHEM", color: AppTheme.cyan)
                    } else if mode == .summonersRift {
                        EditorialTag(match.queueDisplayName.uppercased(), color: AppTheme.inkSecondary)
                        if match.normalizedRole != "FILL" {
                            EditorialTag(match.normalizedRole, color: modeAccent)
                        }
                    }
                }

                if mode == .summonersRift {
                    Text("\(match.kills)/\(match.deaths)/\(match.assists)  •  \(match.cs) CS (\(String(format: "%.1f", match.csPerMinute))/m)  •  \(match.visionScore) VIS  •  \(match.damageToChampions.formatted()) DMG  •  \(match.durationSeconds / 60)m")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                } else {
                    Text("\(match.kills)/\(match.deaths)/\(match.assists)  •  \(match.damageToChampions.formatted()) DMG  •  \(match.durationSeconds / 60)m")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(AppTheme.inkSecondary)
                }
            }
            Spacer()
            if !match.augmentIds.isEmpty {
                HStack(spacing: 4) {
                    ForEach(match.augmentIds.prefix(4), id: \.self) { aid in
                        let aug = appState.staticData.augmentsById[aid]
                        let rarity = aug?.rarity ?? .silver
                        MetaRemoteIcon(url: aug?.iconURL, size: 22, borderColor: AppTheme.color(for: rarity), fallbackText: "A")
                            .help(aug?.name ?? "#\(aid)")
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(AppTheme.surface)
        .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
    }

    @ViewBuilder
    private func fullHistoryControls(rep: PlayerLookupReport) -> some View {
        if isLoadingFullHistory {
            Button("Stop") {
                historyTask?.cancel()
                historyTask = nil
                isLoadingFullHistory = false
                historyProgressText = nil
            }
            .buttonStyle(EditorialOutlineButtonStyle())
        } else if rep.reachedHistoryEnd {
            EditorialTag("Full History (\(rep.totalScanned) Scanned)", color: AppTheme.cyan)
        } else {
            Button("Load Full History") {
                startFullHistoryLoad(for: rep)
            }
            .buttonStyle(EditorialPrimaryButtonStyle())
            .disabled(!appState.isConnected)
        }
    }

    private func startFullHistoryLoad(for rep: PlayerLookupReport) {
        historyTask?.cancel()
        isLoadingFullHistory = true
        historyProgressText = "SGP: Paginating full match history..."
        historyTask = Task { @MainActor in
            let finalReport = await appState.loadFullHistoryForPlayer(
                report: rep,
                maxGames: 2000,
                onProgress: { updated, status in
                    self.report = updated
                    self.historyProgressText = status
                }
            )
            if !Task.isCancelled {
                self.report = finalReport
            }
            self.isLoadingFullHistory = false
            self.historyProgressText = nil
        }
    }

    private func playerIdentityLeft(rep: PlayerLookupReport, profileURL: URL?) -> some View {
        HStack(spacing: 14) {
            MetaRemoteIcon(url: profileURL, size: 54, borderColor: modeAccent, fallbackText: String(rep.summoner.riotIdDisplay.prefix(2)))
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(rep.summoner.riotIdDisplay)
                        .font(.system(size: 20, weight: .black))
                        .foregroundStyle(AppTheme.inkPrimary)
                    if let lvl = rep.summoner.summonerLevel, lvl > 0 {
                        EditorialTag("LVL \(lvl)", color: AppTheme.inkSecondary)
                    }
                }
                HStack(spacing: 6) {
                    if let solo = rep.ranked?.soloDuo {
                        EditorialMetricPill(label: "SOLO/DUO", value: solo.displayRank, valueColor: modeAccent)
                    }
                    if let flex = rep.ranked?.flex {
                        EditorialMetricPill(label: "FLEX", value: flex.displayRank, valueColor: AppTheme.cyan)
                    }
                    if rep.ranked?.soloDuo == nil && rep.ranked?.flex == nil {
                        EditorialTag("UNRANKED", color: AppTheme.inkSecondary)
                    }
                }
            }
        }
    }

    private func h2hBadges(h2h: (withGames: Int, withWins: Int, vsGames: Int, vsWins: Int)) -> some View {
        HStack(spacing: 8) {
            if h2h.withGames > 0 {
                let wr = Double(h2h.withWins) / Double(h2h.withGames) * 100.0
                EditorialMetricPill(
                    label: "WITH YOU",
                    value: String(format: "%dW–%dL (%.0f%%)", h2h.withWins, h2h.withGames - h2h.withWins, wr),
                    valueColor: wr >= 50 ? modeAccent : AppTheme.crimson
                )
            }
            if h2h.vsGames > 0 {
                let wr = Double(h2h.vsWins) / Double(h2h.vsGames) * 100.0
                EditorialMetricPill(
                    label: "VS YOU",
                    value: String(format: "%dW–%dL (%.0f%%)", h2h.vsWins, h2h.vsGames - h2h.vsWins, wr),
                    valueColor: wr >= 50 ? modeAccent : AppTheme.crimson
                )
            }
        }
    }

    private func lookupKPICard(_ label: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            EditorialLabel(label, color: AppTheme.inkSecondary)
            Text(value)
                .font(.system(size: 19, weight: .black, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundStyle(AppTheme.inkSecondary)
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
        .reactBitsSpotlight(color: color)
    }

    private func computeHeadToHead(targetPuuid: String) -> (withGames: Int, withWins: Int, vsGames: Int, vsWins: Int) {
        let lower = targetPuuid.lowercased()
        var withG = 0, withW = 0, vsG = 0, vsW = 0
        for m in appState.archiveStore.matches {
            if m.teammates.contains(where: { $0.puuid.lowercased() == lower }) {
                withG += 1
                if m.win { withW += 1 }
            }
            if m.opponents.contains(where: { $0.puuid.lowercased() == lower }) {
                vsG += 1
                if m.win { vsW += 1 }
            }
        }
        return (withG, withW, vsG, vsW)
    }

    @MainActor
    private func performLookup(_ raw: String) async {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        historyTask?.cancel()
        historyTask = nil
        isLoadingFullHistory = false
        historyProgressText = nil
        visibleMatchLimit = 25
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }

        do {
            let result = try await appState.lookupPlayer(query: trimmed)
            self.report = result
            let canonical = result.summoner.riotIdDisplay
            recentQueries.removeAll { $0.caseInsensitiveCompare(canonical) == .orderedSame }
            recentQueries.insert(canonical, at: 0)
            if recentQueries.count > 6 { recentQueries = Array(recentQueries.prefix(6)) }
        } catch {
            self.report = nil
            self.errorMessage = "Could not find \"\(trimmed)\" on your region. Make sure you include #Tag (e.g. Name#EUW)."
        }
    }
}

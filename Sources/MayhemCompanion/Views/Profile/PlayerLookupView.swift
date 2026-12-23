import SwiftUI

/// Another player: rank, form, champions and how the two of you have met.
public struct PlayerLookupView: View {
    private struct Meetings { var together = 0, wonTogether = 0, against = 0, wonAgainst = 0 }

    @Environment(AppState.self) private var appState
    @Environment(\.pageWidth) private var pageWidth
    @State private var query = ""
    @State private var isSearching = false
    @State private var isLoadingHistory = false
    @State private var progress: String?
    @State private var historyTask: Task<Void, Never>?
    @State private var shown = 25
    @State private var problem: String?
    @State private var report: PlayerLookupReport?
    @State private var mayhemOnly = true
    @State private var rankedOnly = false
    @State private var recent: [String] = []
    @State private var lookupTask: Task<Void, Never>?
    @State private var meetings: (puuid: String, count: Int, value: Meetings)?

    public init() {}

    private var key: String { isSearching ? "searching" : "\(report?.summoner.puuid ?? "start")-\(appState.selectedMode.rawValue)" }

    public var body: some View {
        let _ = EntranceClock.show(key, in: "lookup")
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    homeButton
                    field
                    recentNames
                    Spacer(minLength: 8)
                    squadButton
                }
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 12) {
                        homeButton
                        Spacer(minLength: 0)
                        squadButton
                    }
                    field
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .skinStrip()
            ZStack {
                Group {
                    if isSearching {
                        EmptyStage("Looking for \(query)", message: "Asking the League client.") { SkinSpinner(size: 36) }.frame(maxHeight: .infinity)
                    } else if let report {
                        reportPage(report)
                    } else {
                        startPage
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(key)
                .transition(AppTheme.skin.turn)
            }
            .animation(AppTheme.skin.turnTiming, value: key)
            .clipShape(Rectangle())
        }
        .skinGround()
        .onAppear {
            follow()
            takeRequest()
            countMeetings()
        }
        .onChange(of: appState.pendingPlayerLookupQuery) { takeRequest() }
        .onChange(of: appState.inspectedPlayerReport?.summoner.puuid) { follow(); countMeetings() }
        .onChange(of: appState.archiveStore.matches.count) { countMeetings() }
        .onDisappear {
            historyTask?.cancel()
            historyTask = nil
            lookupTask?.cancel()
            lookupTask = nil
            isLoadingHistory = false
        }
    }

    // MARK: - Asking

    private func follow() {
        guard let known = appState.inspectedPlayerReport, known.summoner.puuid != report?.summoner.puuid else { return }
        report = known
        query = known.summoner.riotIdDisplay
    }

    private func takeRequest() {
        guard let wish = appState.pendingPlayerLookupQuery else { return }
        appState.pendingPlayerLookupQuery = nil
        look(wish)
    }

    private func look(_ raw: String) {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        query = name
        lookupTask?.cancel()
        lookupTask = Task { await search(name) }
    }

    private func search(_ name: String) async {
        historyTask?.cancel()
        historyTask = nil
        isLoadingHistory = false
        progress = nil
        shown = 25
        isSearching = true
        problem = nil
        defer { isSearching = false }
        do {
            let found = try await appState.lookupPlayer(query: name)
            guard !Task.isCancelled else { return }
            report = found
            countMeetings()
            let known = found.summoner.riotIdDisplay
            recent.removeAll { $0.caseInsensitiveCompare(known) == .orderedSame }
            recent = Array(([known] + recent).prefix(5))
        } catch {
            guard !Task.isCancelled else { return }
            report = nil
            meetings = nil
            problem = "Nobody called \(name) was found in your region. Write the name together with the tag, for example Name#EUW."
        }
    }

    private func readHistory(of report: PlayerLookupReport) {
        historyTask?.cancel()
        isLoadingHistory = true
        progress = "Reading the match history"
        historyTask = Task { @MainActor in
            let whole = await appState.loadFullHistoryForPlayer(report: report, maxGames: .max) { updated, status in
                self.report = updated
                self.progress = status
            }
            if !Task.isCancelled { self.report = whole }
            isLoadingHistory = false
            progress = nil
        }
    }

    private func countMeetings() {
        guard let puuid = report?.summoner.puuid else { return meetings = nil }
        let count = appState.archiveStore.matches.count, wanted = puuid.lowercased()
        if let meetings, meetings.puuid == puuid, meetings.count == count { return }
        var value = Meetings()
        for match in appState.archiveStore.matches {
            if match.teammates.contains(where: { $0.puuid.lowercased() == wanted }) {
                value.together += 1
                if match.win { value.wonTogether += 1 }
            }
            if match.opponents.contains(where: { $0.puuid.lowercased() == wanted }) {
                value.against += 1
                if match.win { value.wonAgainst += 1 }
            }
        }
        meetings = (puuid, count, value)
    }

    // MARK: - The row on top

    private var homeButton: some View {
        Button { withAnimation(AppTheme.skin.turnTiming) { appState.exitPlayerInspection() } } label: {
            HStack(spacing: 7) {
                SkinGlyph(.left, size: 12)
                Text("Back to your own pages")
            }
        }
        .buttonStyle(EditorialOutlineButtonStyle())
        .fixedSize()
    }

    private var field: some View {
        HStack(spacing: 9) {
            SkinField("Player name and #tag", text: $query, glyph: .person) { look(query) }.frame(minWidth: 180, maxWidth: 260)
            Button("Look up") { look(query) }.buttonStyle(EditorialPrimaryButtonStyle()).disabled(!appState.isConnected || isSearching || query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @ViewBuilder private var recentNames: some View {
        let names = recent.filter { $0.caseInsensitiveCompare(report?.summoner.riotIdDisplay ?? "") != .orderedSame }.prefix(3)
        if !names.isEmpty { HStack(spacing: 7) { ForEach(names, id: \.self) { name in Button(name) { look(name) }.buttonStyle(EditorialOutlineButtonStyle()) } } }
    }

    @ViewBuilder private var squadButton: some View {
        if let id = report?.summoner.riotIdDisplay {
            let isFriend = appState.squadRiotIds.contains { $0.caseInsensitiveCompare(id) == .orderedSame }
            Button(isFriend ? "In your squad" : "Add to the squad") { appState.addSquadMember(id) }.buttonStyle(EditorialOutlineButtonStyle()).disabled(isFriend).fixedSize()
        }
    }

    // MARK: - Before a search

    private var startPage: some View {
        let everybody = MatchArchiveService.aggregateByTeammate(appState.archiveStore.matches, friends: appState.friends).filter { $0.displayName.contains("#") }
            .sorted { ($0.games, $0.lastPlayedAt) > ($1.games, $1.lastPlayedAt) }
        // Somebody met once is a stranger. Only a young archive has nobody else to offer.
        let known = everybody.prefix(12).filter { $0.games > 1 || everybody[0].games == 1 }
        return ArchivePage(spacing: 22) {
            if let problem {
                HStack(spacing: 13) {
                    SkinGlyph(.warning, size: 20).foregroundStyle(AppTheme.loss)
                    Text(problem).font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary)
                    Spacer(minLength: 0)
                }
                .padding(16)
                .skinPlate(AppTheme.panel, AppTheme.loss)
                .transition(AppTheme.skin.reveal)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Who are you curious about?").font(AppTheme.title(38)).foregroundStyle(AppTheme.inkPrimary)
                Text("Ranks, champions and recent matches of anybody in your region. Those you play with most are listed here.").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkSecondary)
            }
            if !known.isEmpty {
                ListSheet {
                    ForEach(Array(known.enumerated()), id: \.element.id) { i, mate in
                        ListRow(place: i + 1, face: .glyph(.person), title: mate.displayName, note: mate.games == 1 ? "1 game together" : "\(mate.games) games together", cells: [RowCell(String(format: "%.0f%%", mate.winRate), "won together", mate.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 100)]) { look(mate.displayName) }
                    }
                }
                .disabled(!appState.isConnected)
                if !appState.isConnected { Text("Open the League client to look somebody up.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
            }
        }
    }

    // MARK: - The player

    private func matches(of report: PlayerLookupReport) -> [ArchivedMatch] {
        switch appState.selectedMode {
        case .aram:
            let all = report.recentMatches.filter(\.isAramMode), mayhem = all.filter(\.isMayhem)
            return mayhemOnly && !mayhem.isEmpty ? mayhem : all
        case .summonersRift: return report.recentMatches.filter { $0.isSummonersRift && (!rankedOnly || [420, 440].contains($0.queueId)) }
        case .arena: return report.recentMatches.filter(\.isArena)
        }
    }

    private func reportPage(_ report: PlayerLookupReport) -> some View {
        let mode = appState.selectedMode, list = matches(of: report), overview = MatchArchiveService.computeOverviewMetrics(list)
        let champions = MatchArchiveService.aggregateByChampion(list).sorted { $0.games != $1.games ? $0.games > $1.games : $0.winRate > $1.winRate }
        let name = report.summoner.gameName ?? report.summoner.riotIdDisplay
        return ArchivePage(spacing: 24) {
            banner(report, name: name, champion: report.topMasteries.first?.championId ?? champions.first?.championId)
            HStack(spacing: 14) {
                switch mode {
                case .aram: Toggle("Only ARAM: Mayhem", isOn: $mayhemOnly).toggleStyle(SkinToggleStyle()).font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary).fixedSize()
                case .summonersRift: Toggle("Only ranked games", isOn: $rankedOnly).toggleStyle(SkinToggleStyle()).font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary).fixedSize()
                case .arena: EmptyView()
                }
                Spacer(minLength: 8)
                if isLoadingHistory {
                    SkinSpinner(size: 20)
                    Text(progress ?? "Reading the match history").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                    Button("Stop") {
                        historyTask?.cancel()
                        historyTask = nil
                        isLoadingHistory = false
                        progress = nil
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                } else if report.reachedHistoryEnd {
                    Text("This is the whole history, \(report.totalScanned.formatted()) games").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary)
                } else {
                    Text("Read from the latest \(max(report.totalScanned, report.recentMatches.count).formatted()) games").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary)
                    Button("Read the whole history") { readHistory(of: report) }.buttonStyle(EditorialOutlineButtonStyle()).disabled(!appState.isConnected)
                }
            }
            if list.isEmpty {
                NothingFound(title: "No games in this mode", hint: "\(name) has not played \(mode.displayName) lately. Another map may tell more.", action: nil)
            } else {
                figures(list, overview, mode)
                FormStrip(title: "The last \(min(20, list.count)) games", matches: list, isArena: mode == .arena)
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("Plays the most", size: 20)
                    ChampWall(width: 158) {
                        ForEach(Array(champions.prefix(6).enumerated()), id: \.element.id) { i, stat in
                            ChampCard(champion: appState.staticData.championsById[stat.championId], top: String(format: "%.0f%% won", stat.winRate), name: appState.championName(stat.championId), note: "\(stat.games) \(stat.games == 1 ? "game" : "games"), \(String(format: "%.1f", stat.kda)) KDA", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: stat.championId)
                        }
                    }
                }
                HStack(alignment: .top, spacing: 18) {
                    if mode == .summonersRift { lanes(list) } else { augments(list) }
                    masteries(report)
                }
            }
            if !list.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("Matches", size: 20)
                    MatchLedger(matches: list, shown: $shown) {}
                }
            }
        }
    }

    private func banner(_ report: PlayerLookupReport, name: String, champion: Int?) -> some View {
        let solo = report.ranked?.soloDuo, flex = report.ranked?.flex, met = meetings?.value ?? Meetings()
        return HeroBanner(champion: champion.flatMap { appState.staticData.championsById[$0] }, title: name, height: 250) {
            Text([report.summoner.tagLine.map { "#\($0)" } ?? "", report.summoner.summonerLevel.map { "level \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")).font(AppTheme.font(16)).foregroundStyle(AppTheme.inkSecondary)
            FlowRow(spacing: 26, lineSpacing: 10) {
                standing(solo, "ranked solo")
                if flex?.isUnranked == false { standing(flex, "ranked flex") }
                if met.together > 0 { BannerFigure("\(met.wonTogether) to \(met.together - met.wonTogether)", "with you", met.wonTogether * 2 >= met.together ? AppTheme.win : AppTheme.loss) }
                if met.against > 0 { BannerFigure("\(met.wonAgainst) to \(met.against - met.wonAgainst)", "for you against \(name)", met.wonAgainst * 2 >= met.against ? AppTheme.win : AppTheme.loss) }
            }
        }
    }

    private func standing(_ entry: RankedQueueEntry?, _ queue: String) -> some View {
        HStack(spacing: 11) {
            ChallengeCrest(level: entry?.isUnranked == false ? entry?.tier : nil, size: 54)
            BannerFigure(entry?.title ?? "Unranked", [queue, entry?.record ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
        }
    }

    private func figures(_ list: [ArchivedMatch], _ o: ArchiveOverviewMetrics, _ mode: AppGameMode) -> some View {
        let count = Double(max(1, list.count)), half = ArenaFormat.half(list), arena = MatchArchiveService.computeArenaOverviewMetrics(list)
        return FigureStrip(minimum: 150) {
            if mode == .arena {
                FigureCell(label: "Average place", value: String(format: "%.2f", arena.avgPlacement), note: "over \(list.count) games")
                FigureCell(label: ArenaFormat.halfTitle(list), value: String(format: "%.1f%%", arena.top4Rate), note: "\(arena.top4Count) times", color: arena.top4Rate >= 50 ? AppTheme.win : AppTheme.loss)
                FigureCell(label: "First place", value: "\(arena.firstPlaces)", note: String(format: "%.0f%% of the games", Double(arena.firstPlaces) / count * 100), color: AppTheme.gold)
            } else {
                FigureCell(label: "Win rate", value: String(format: "%.1f%%", o.winRate), note: "\(o.wins) won, \(o.losses) lost", color: o.winRate >= 50 ? AppTheme.win : AppTheme.loss)
            }
            FigureCell(label: "KDA", value: String(format: "%.2f", o.avgKDA), note: String(format: "%.1f deaths a game", o.avgDeaths))
            FigureCell(label: "Damage a game", value: o.avgDamage.formatted(), note: "\(o.avgDPM.formatted()) a minute")
            if mode == .summonersRift {
                FigureCell(label: "Minions a minute", value: String(format: "%.1f", list.reduce(0) { $0 + $1.csPerMinute } / count))
                FigureCell(label: "Vision score", value: String(format: "%.1f", Double(list.reduce(0) { $0 + $1.visionScore }) / count))
            } else if mode == .aram {
                FigureCell(label: "Pentakills", value: "\(o.totalPentas)", note: "\(o.totalQuadras) quadrakills", color: o.totalPentas > 0 ? AppTheme.gold : AppTheme.inkPrimary)
            }
        }
    }

    private func sheet<Lines: View>(_ title: String, @ViewBuilder _ lines: () -> Lines) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            SkinHeading(title, size: 17)
            lines()
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private func augments(_ list: [ArchivedMatch]) -> some View {
        let stats = MatchArchiveService.aggregateByAugment(list).sorted { $0.games > $1.games }.prefix(7)
        return sheet("Augments taken most") {
            if stats.isEmpty { Text("The client does not say which augments were taken.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
            ForEach(stats) { stat in
                let augment = appState.staticData.augmentsById[stat.augmentId]
                PlainLine(badge: (augment?.iconURL, SkinBadgeColor.fill(augment?.rarity)), title: augment?.title ?? "Unknown augment", value: String(format: "%.0f%% won", stat.winRate), note: "\(stat.games) \(stat.games == 1 ? "game" : "games")", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss)
            }
        }
    }

    private func lanes(_ list: [ArchivedMatch]) -> some View {
        let roles = Dictionary(grouping: list, by: \.normalizedRole).map { (name: $0.key, games: $0.value.count, won: $0.value.filter(\.win).count) }.sorted { $0.games > $1.games }
        return sheet("Lanes") {
            ForEach(roles, id: \.name) { role in
                VStack(spacing: 5) {
                    PlainLine(title: RiftLane.title(role.name), value: "\(role.won * 100 / max(1, role.games))% won", note: "\(role.games) \(role.games == 1 ? "game" : "games")", color: role.won * 2 >= role.games ? AppTheme.win : AppTheme.loss)
                    SkinMeter(Double(role.games) / Double(max(1, roles.first?.games ?? 1)), color: AppTheme.info).frame(height: 8)
                }
            }
        }
    }

    private func masteries(_ report: PlayerLookupReport) -> some View {
        sheet("Champion mastery") {
            if report.topMasteries.isEmpty { Text("The client does not say anything about mastery.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
            ForEach(report.topMasteries.prefix(7), id: \.championId) { mastery in
                PlainLine(champion: appState.staticData.championsById[mastery.championId], title: appState.championName(mastery.championId), value: "Level \(mastery.level)", note: "\(mastery.points.formatted()) points", color: mastery.level >= 10 ? AppTheme.gold : AppTheme.inkPrimary)
            }
        }
    }
}

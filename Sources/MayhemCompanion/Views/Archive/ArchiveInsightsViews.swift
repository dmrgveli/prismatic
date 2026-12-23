import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Playstyle

public struct PlaystyleDNAView: View {
    @Environment(AppState.self) private var appState
    let matches: [ArchivedMatch]

    @State private var feedback: String?
    @State private var isDrawing = false
    @State private var showsPoster = false
    @State private var poster: Poster?
    @State private var savedAt: URL?

    private struct DNACacheKey: Equatable {
        let matchFP: MatchFingerprint
        let summonerPuuid: String
        let summonerIconId: Int
        let champCount: Int
        let friendsCount: Int
        let isInspecting: Bool
    }
    private struct DNADerivedData {
        let dna: PlaystyleDNA
        let overview: ArchiveOverviewMetrics
        let recap: MayhemRecapPosterData
        let classStats: [ClassBreakdownStat]
        let carry: CarryIndexMetrics
    }
    @State private var dnaCache = ArchiveViewCacheBox<DNACacheKey, DNADerivedData>()

    public init(matches: [ArchivedMatch]) {
        self.matches = matches
    }

    private var activeSummoner: CurrentSummoner? {
        appState.inspectedPlayerReport?.summoner ?? appState.currentSummoner
    }

    private var inferredModeTitle: String {
        guard !matches.isEmpty else { return "ARAM: Mayhem" }
        if matches.allSatisfy(\.isArena) { return "Arena" }
        if matches.allSatisfy(\.isSummonersRift) { return "Summoner's Rift" }
        if matches.allSatisfy(\.isMayhem) { return "ARAM: Mayhem" }
        return "ARAM"
    }

    private var posterMode: AppGameMode { inferredModeTitle == "Arena" ? .arena : (inferredModeTitle == "Summoner's Rift" ? .summonersRift : .aram) }

    public var body: some View {
        let friendsList = appState.isInspectingOtherPlayer ? [] : appState.friends
        let key = DNACacheKey(
            matchFP: MatchFingerprint(matches),
            summonerPuuid: activeSummoner?.puuid ?? "",
            summonerIconId: activeSummoner?.profileIconId ?? 0,
            champCount: appState.staticData.championsById.count,
            friendsCount: friendsList.count,
            isInspecting: appState.isInspectingOtherPlayer
        )
        let derived = dnaCache.get(for: key) {
            let snap = appState.analyticsSnapshot(for: matches, filterKey: "dna-\(inferredModeTitle)"), dna = MatchArchiveService.computePlaystyleDNA(matches)
            return DNADerivedData(
                dna: dna,
                overview: snap.overview,
                recap: MayhemRecapPosterData.build(matches: matches, summoner: activeSummoner, friends: friendsList, championsById: appState.staticData.championsById, dna: dna, overview: snap.overview, modeTitle: inferredModeTitle),
                classStats: MatchArchiveService.computeClassBreakdown(matches, championsById: appState.staticData.championsById),
                carry: MatchArchiveService.computeCarryIndex(matches)
            )
        }
        let dna = derived.dna, overview = derived.overview, recap = derived.recap

        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                portrait(recap, dna, overview)
                PlaystylePanel(axes: dna.axes)
                totals(recap, overview)
                favourites(recap)
                rhythm(dna)
                EvenGrid(minimum: 390, spacing: 18) {
                    classes(derived.classStats)
                    carries(derived.carry)
                }
                EvenGrid(minimum: 390, spacing: 18) {
                    company(recap)
                    days(recap)
                }
            }
            .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
        }
        .scrollIndicators(.never)
        .pageDialog(isPresented: $showsPoster) { posterSheet }
    }

    // MARK: Who you are

    private func portrait(_ recap: MayhemRecapPosterData, _ dna: PlaystyleDNA, _ overview: ArchiveOverviewMetrics) -> some View {
        HeroBanner(champion: recap.mostPlayedChampion.flatMap { appState.staticData.championsById[$0.championId] }, title: AppTheme.sentenceCase(dna.archetypeTitle), height: 252) {
            Text(AppTheme.sentenceCase(dna.archetypeSubtitle)).font(AppTheme.font(16)).lineLimit(2)
            Text("\(recap.summonerName) in \(recap.modeTitle), \(recap.dateRangeLabel). \(recap.activity.totalActiveDays) days played\(recap.mostPlayedChampion.map { ", \($0.games) of \(overview.totalGames) games on \(appState.championName($0.championId))" } ?? "").")
                .font(AppTheme.font(14)).lineLimit(2).opacity(0.85)
            FlowRow(spacing: 9, lineSpacing: 8) {
                exportButtons(PosterFacts(recap, dna: dna, overview: overview, championsById: appState.staticData.championsById, mode: posterMode))
                if let feedback { EditorialTag(feedback, color: AppTheme.accent, filled: true).padding(.top, 4).transition(AppTheme.skin.reveal) }
            }
            .padding(.top, 4)
        }
        .foregroundStyle(AppTheme.skin == .roster || AppTheme.skin == .inGame ? Color(hex: 0xF4EFE0) : AppTheme.inkPrimary)
    }

    private func totals(_ recap: MayhemRecapPosterData, _ overview: ArchiveOverviewMetrics) -> some View {
        let games = max(Double(overview.totalGames), 1), each: (Int) -> String = { String(format: "%.1f a game", Double($0) / games) }, share: (Int) -> String = { "\(formatThousandsCompact(Int(Double($0) / games))) a game" }
        return VStack(alignment: .leading, spacing: 12) {
            SkinHeading("Everything so far", size: 18)
            FigureStrip(minimum: 146) {
                FigureCell(label: "Kills", value: recap.totalKills.formatted(), note: each(recap.totalKills), size: 23)
                FigureCell(label: "Deaths", value: recap.totalDeaths.formatted(), note: each(recap.totalDeaths), size: 23)
                FigureCell(label: "Assists", value: recap.totalAssists.formatted(), note: each(recap.totalAssists), size: 23)
                FigureCell(label: "Damage dealt", value: formatMillionsCompact(recap.totalDamageDealt), note: share(recap.totalDamageDealt), size: 23)
                FigureCell(label: "Damage taken", value: formatMillionsCompact(recap.totalDamageTaken), note: share(recap.totalDamageTaken), size: 23)
                FigureCell(label: "Healed and shielded", value: formatMillionsCompact(recap.totalHealingAndShield), note: share(recap.totalHealingAndShield), size: 23)
                FigureCell(label: "Gold earned", value: formatMillionsCompact(recap.totalGoldEarned), note: share(recap.totalGoldEarned), size: 23)
                FigureCell(label: "KDA", value: String(format: "%.2f", (Double(recap.totalKills + recap.totalAssists) / Double(max(1, recap.totalDeaths)))), note: String(format: "%.1f deaths a game", overview.avgDeaths), size: 23)
            }
        }
    }

    // MARK: What you play

    private func favourites(_ recap: MayhemRecapPosterData) -> some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 12) {
                SkinHeading("Your champions, \(recap.uniqueChampionsPlayed) of them", size: 18)
                ChampWall(width: 176) {
                    ForEach(Array(recap.topChampions.enumerated()), id: \.element.id) { i, stat in
                        ChampCard(champion: appState.staticData.championsById[stat.championId], top: String(format: "%.1f%%", stat.winRate), name: appState.championName(stat.championId), note: "\(stat.games) games, \(String(format: "%.1f", stat.kda)) KDA", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: stat.championId) {
                            appState.requestedMetaChampionId = stat.championId
                            withAnimation(AppTheme.skin.turnTiming) { appState.selectedSection = .meta }
                        }
                    }
                }
            }
            if !recap.topAugments.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SkinHeading("Your augments", size: 18)
                    EvenGrid(minimum: 280, spacing: 14) {
                        ForEach(recap.topAugments) { AugmentNote(id: $0.augmentId, value: String(format: "%.1f%%", $0.winRate), note: "picked \($0.games) times", color: $0.winRate >= 50 ? AppTheme.win : AppTheme.loss) }
                    }
                }
            }
        }
    }

    // MARK: When you win

    private func rhythm(_ dna: PlaystyleDNA) -> some View {
        let t = dna.sessionTilt, change = t.lateSessionWR - t.earlySessionWR, isKnown = t.earlySessionGames >= 3 && t.lateSessionGames >= 3
        let advice: String = !isKnown ? "Play a few longer evenings and this page tells you when to stop."
            : (change <= -4.5 ? String(format: "You win %.0f points less from the fourth game on. Three games are your best evening.", abs(change))
                : (change >= 3.5 ? String(format: "You need to warm up: from the fourth game on you win %.0f points more.", change) : "Short evenings and long ones go equally well for you."))
        return VStack(alignment: .leading, spacing: 12) {
            SkinHeading("When you win", size: 18)
            Text(advice).font(AppTheme.font(15.5)).foregroundStyle(AppTheme.inkPrimary)
            EvenGrid(minimum: 390, spacing: 18) {
                chart("Within an evening", note: "\(t.totalSessions) evenings, \(String(format: "%.1f", t.avgGamesPerSession)) games each", [
                    ("first", "First game", t.warmUpGames, t.warmUpWR), ("early", "Games 1 to 3", t.earlySessionGames, t.earlySessionWR), ("late", "Game 4 on", t.lateSessionGames, t.lateSessionWR), ("after", "After 2 losses", t.postTwoLossGames, t.postTwoLossWR)
                ])
                chart("Hour of the day", dna.timeBuckets.map { ($0.id, AppTheme.sentenceCase($0.label), $0.games, $0.winRate) })
            }
            chart("Length of the game", dna.durationBuckets.map { ($0.id, ["fast": "Under 14 minutes", "mid": "14 to 20 minutes", "long": "Over 20 minutes"][$0.id] ?? AppTheme.sentenceCase($0.label), $0.games, $0.winRate) }, joins: true)
        }
    }

    private func chart(_ title: String, note: String = "", _ values: [(id: String, label: String, games: Int, rate: Double)], joins: Bool = false) -> some View {
        let peak = values.filter { $0.games > 2 }.max { $0.rate < $1.rate }?.id
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SkinHeading(title)
                Spacer(minLength: 6)
                if !note.isEmpty { Text(note).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary) }
            }
            ColumnChart(bars: values.map { v in
                ColumnChart.Bar(id: v.id, label: v.label, note: v.games == 1 ? "1 game" : "\(v.games) games", value: v.games > 0 ? v.rate : 0, text: v.games > 0 ? String(format: "%.0f%%", v.rate) : "", color: v.rate >= 50 ? AppTheme.win : AppTheme.loss, isPeak: v.id == peak)
            }, height: 150, joins: joins)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    // MARK: Classes and carries

    private func classes(_ stats: [ClassBreakdownStat]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SkinHeading("Class by class").padding(.bottom, 8)
            ForEach(Array(stats.enumerated()), id: \.element.id) { i, stat in
                HStack(spacing: 12) {
                    ChampionAvatarView(champion: stat.bestChampionId.flatMap { appState.staticData.championsById[$0] }, size: 38)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(AppTheme.sentenceCase(stat.role)).font(AppTheme.label(15.5)).foregroundStyle(AppTheme.inkPrimary)
                            Text("\(stat.games) \(stat.games == 1 ? "game" : "games")\(stat.bestChampionId.map { ", best on \(appState.championName($0))" } ?? "")").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                            Spacer(minLength: 4)
                            Text(String(format: "%.1f%%", stat.winRate)).font(AppTheme.font(16, .semibold)).foregroundStyle(stat.winRate >= 50 ? AppTheme.win : AppTheme.loss)
                        }
                        .lineLimit(1)
                        SkinMeter(min(stat.winRate / 100, 1), color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, centerTick: true).frame(height: 8)
                    }
                }
                .padding(.vertical, 8)
                if i < stats.count - 1 { SkinRule() }
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private func carries(_ carry: CarryIndexMetrics) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SkinHeading("Games on your shoulders")
            Text("When 35% or more of your team's damage came from you.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
            HStack(alignment: .top, spacing: 14) {
                FigureCell(label: "You carried", value: "\(carry.hardCarryGames)", note: carry.hardCarryGames == 1 ? "game" : "games")
                FigureCell(label: "Won", value: carry.hardCarryGames > 0 ? String(format: "%.0f%%", carry.hardCarryWR) : "None yet", note: "\(carry.hardCarryWins) games", color: carry.hardCarryWR >= 50 ? AppTheme.win : AppTheme.loss)
                FigureCell(label: "Lost anyway", value: "\(carry.teamDiffLosses)", note: "it was not you", color: AppTheme.loss)
            }
            .padding(.horizontal, -14)
            if !carry.worstTeamDiffs.isEmpty {
                SkinRule()
                Text("The unluckiest losses").font(AppTheme.label(14.5)).foregroundStyle(AppTheme.inkPrimary)
                ForEach(carry.worstTeamDiffs) { item in
                    PlainLine(champion: appState.staticData.championsById[item.championId], title: "\(appState.championName(item.championId)), \(item.kills)/\(item.deaths)/\(item.assists)", value: String(format: "%.0f%%", item.teamDamagePct), note: "\(item.damage.formatted()) damage", color: AppTheme.loss)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    // MARK: Company and calendar

    private func company(_ recap: MayhemRecapPosterData) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SkinHeading("In good company").padding(.bottom, 8)
            if recap.topTeammates.isEmpty {
                Text("Fetch your matches to see who you play with most.").font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkSecondary)
            }
            ForEach(Array(recap.topTeammates.enumerated()), id: \.element.id) { i, mate in
                HStack(spacing: 11) {
                    SkinMark(mate.winRate >= 50 ? AppTheme.win : AppTheme.loss, height: 32)
                    VStack(alignment: .leading, spacing: 0) {
                        PlayerNameActionMenu(mate.displayName, font: AppTheme.title(17), color: AppTheme.inkPrimary)
                        Text("\(mate.games) games, \(mate.wins) won").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                    }
                    Spacer(minLength: 6)
                    ForEach(mate.topChampionIds, id: \.self) { ChampionAvatarView(champion: appState.staticData.championsById[$0], size: 30).help(appState.championName($0)) }
                    Text(String(format: "%.0f%%", mate.winRate)).font(AppTheme.font(17, .semibold)).foregroundStyle(mate.winRate >= 50 ? AppTheme.win : AppTheme.loss).frame(width: 52, alignment: .trailing)
                }
                .padding(.vertical, 7)
                if i < recap.topTeammates.count - 1 { SkinRule() }
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private func days(_ recap: MayhemRecapPosterData) -> some View {
        let a = recap.activity
        return VStack(alignment: .leading, spacing: 14) {
            ActivityCalendar(counts: a.gridCounts, dates: a.gridDates, months: Dictionary(a.monthLabels.map { ($0.weekIndex, $0.label) }, uniquingKeysWith: { first, _ in first }), activeDays: a.totalActiveDays, span: a.spanDays)
            SkinRule()
            EvenGrid(minimum: 130, spacing: 12) {
                SmallFigure("Busiest day", a.busiestDayLabel)
                SmallFigure("Usual hour", a.primeHourLabel)
                SmallFigure("Favourite day", AppTheme.sentenceCase(a.favoriteWeekdayLabel))
                SmallFigure("Days in a row", "\(a.longestDayStreak)")
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }

    private func formatMillionsCompact(_ val: Int) -> String {
        if val >= 1_000_000 { return String(format: "%.1fM", Double(val) / 1_000_000.0) }
        if val >= 1_000 { return String(format: "%.1fK", Double(val) / 1_000.0) }
        return "\(val)"
    }

    private func formatThousandsCompact(_ val: Int) -> String {
        if val >= 1_000 { return String(format: "%.1fK", Double(val) / 1_000.0) }
        return "\(val)"
    }

    // MARK: The poster

    @ViewBuilder private func exportButtons(_ facts: PosterFacts) -> some View {
        Button(isDrawing ? "Drawing it" : "See your poster") { Task { if await draw(facts) != nil { showsPoster = true } } }
            .buttonStyle(EditorialPrimaryButtonStyle()).disabled(isDrawing)
        Button("Copy") { Task { if let poster = await draw(facts) { copy(poster) } } }
            .buttonStyle(EditorialOutlineButtonStyle()).disabled(isDrawing).help("Copy the poster as a picture")
        Button("Save") { Task { if let poster = await draw(facts) { save(poster) } } }
            .buttonStyle(EditorialOutlineButtonStyle()).disabled(isDrawing).help("Save the poster as a picture")
        if let savedAt {
            Button("Open it") { NSWorkspace.shared.open(savedAt) }.buttonStyle(EditorialOutlineButtonStyle()).help("Open \(savedAt.lastPathComponent)")
        }
    }

    private struct Poster { let image: NSImage; let png: Data }

    private func draw(_ facts: PosterFacts) async -> Poster? {
        isDrawing = true
        defer { isDrawing = false }
        guard let picture = await PlaystylePoster.picture(facts, app: appState), let png = await PlaystylePoster.png(picture) else {
            say("That did not work")
            return nil
        }
        let drawn = Poster(image: NSImage(cgImage: picture, size: PlaystylePoster.size), png: png)
        poster = drawn
        return drawn
    }

    private func copy(_ poster: Poster) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(poster.png, forType: .png)
        say("Copied")
    }

    private func save(_ poster: Poster) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "prismatic-poster.png"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try poster.png.write(to: url, options: .atomic)
            savedAt = url
            say("Saved \(url.lastPathComponent)")
        } catch {
            say("Could not save it")
        }
    }

    private func openInPreview(_ poster: Poster) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("prismatic-poster.png")
        do {
            try poster.png.write(to: url, options: .atomic)
            NSWorkspace.shared.open(url)
        } catch {
            say("Could not open it")
        }
    }

    private var posterSheet: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SkinHeading("Your poster", size: 18)
                Spacer()
                if let feedback { EditorialTag(feedback, color: AppTheme.accent, filled: true).transition(AppTheme.skin.reveal) }
                if let poster {
                    Button("Copy") { copy(poster) }.buttonStyle(EditorialOutlineButtonStyle())
                    Button("Open in Preview") { openInPreview(poster) }.buttonStyle(EditorialOutlineButtonStyle())
                    Button("Save") { save(poster) }.buttonStyle(EditorialPrimaryButtonStyle())
                }
                SkinIconButton(.close, "Close", size: 32) { showsPoster = false }
            }
            .padding(16)
            SkinRule(.strong)
            if let poster { ZoomablePicture(image: poster.image, width: 620) }
        }
        .frame(maxWidth: 860, maxHeight: 900)
        .skinPlate(AppTheme.panel)
    }

    private func say(_ message: String) {
        withAnimation(AppTheme.skin.arrive) { feedback = message }
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if feedback == message { withAnimation(AppTheme.skin.arrive) { feedback = nil } }
        }
    }
}

// MARK: - What wins in your lobbies

public struct CombosAndMetaView: View {
    public enum Mode: String, CaseIterable, Identifiable {
        case combos = "AUGMENT COMBOS"
        case lobbyMeta = "LOBBY META CHAMPS"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    let matches: [ArchivedMatch]

    @State private var mode: Mode = .combos
    @State private var minGames: Int = 3
    @State private var sortByGames: Bool = false
    @State private var searchText: String = ""

    private struct AggKey: Equatable {
        let matchFP: MatchFingerprint
        let minGames: Int
    }
    private struct FilterKey: Equatable {
        let aggKey: AggKey
        let search: String
        let sortByGames: Bool
        let augCount: Int
        let champCount: Int
    }
    @State private var totalSamplesCache = ArchiveViewCacheBox<MatchFingerprint, Int>()
    @State private var rawCombosCache = ArchiveViewCacheBox<AggKey, [AugmentComboStat]>()
    @State private var filteredCombosCache = ArchiveViewCacheBox<FilterKey, [AugmentComboStat]>()
    @State private var rawMetaChampsCache = ArchiveViewCacheBox<AggKey, [LobbyMetaChampionStat]>()
    @State private var filteredMetaChampsCache = ArchiveViewCacheBox<FilterKey, [LobbyMetaChampionStat]>()

    public init(matches: [ArchivedMatch]) {
        self.matches = matches
    }

    public var body: some View {
        let fp = MatchFingerprint(matches)
        let totalSamples = totalSamplesCache.get(for: fp) {
            matches.reduce(0) { $0 + max($1.lobbySamples.count, 1) }
        }

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        modeStrip
                        sortToggle
                        minGamesPicker
                        Spacer(minLength: 8)
                        searchField.frame(width: 200)
                    }
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 10) { modeStrip; Spacer(minLength: 0); searchField.frame(minWidth: 120, maxWidth: 190) }
                        HStack(spacing: 10) { sortToggle; minGamesPicker }
                    }
                }
                Text("Counted over all ten players of every match you have, \(totalSamples.formatted()) in all.").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
                switch mode {
                case .combos: combosList
                case .lobbyMeta: metaChampionsList
                }
            }
            .padding(EdgeInsets(top: 8, leading: 22, bottom: 30, trailing: 22))
        }
        .scrollIndicators(.never)
    }

    private var modeStrip: some View {
        SkinTabs(Mode.allCases, selection: $mode, padding: 11) { $0 == .combos ? "Augment pairs" : "Champions" }
    }

    private var minGamesPicker: some View {
        SkinTabs([2, 3, 5, 10], selection: $minGames, padding: 8) { "\($0)+ games" }
    }

    private var sortToggle: some View {
        SkinTabs([true, false], selection: $sortByGames, padding: 8) { $0 ? "Most played" : "Best win rate" }
    }

    private var searchField: some View {
        SkinField("Search", text: $searchText)
    }

    private var combosList: some View {
        let aggKey = AggKey(matchFP: MatchFingerprint(matches), minGames: minGames)
        let baseCombos = rawCombosCache.get(for: aggKey) {
            MatchArchiveService.aggregateAugmentCombos(matches, minGames: minGames)
        }
        let filterKey = FilterKey(
            aggKey: aggKey,
            search: searchText,
            sortByGames: sortByGames,
            augCount: appState.staticData.augmentsById.count,
            champCount: appState.staticData.championsById.count
        )
        let raw = filteredCombosCache.get(for: filterKey) {
            baseCombos
                .filter { combo in
                    guard !searchText.isEmpty else { return true }
                    let nA = appState.staticData.augmentsById[combo.augA]?.name ?? "#\(combo.augA)"
                    let nB = appState.staticData.augmentsById[combo.augB]?.name ?? "#\(combo.augB)"
                    return nA.localizedCaseInsensitiveContains(searchText) || nB.localizedCaseInsensitiveContains(searchText)
                }
                .sorted { lhs, rhs in
                    if sortByGames {
                        if lhs.games != rhs.games { return lhs.games > rhs.games }
                        return lhs.winRate > rhs.winRate
                    }
                    if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                    return lhs.games > rhs.games
                }
        }

        return Group {
            if raw.isEmpty {
                NothingFound(title: "No such pair", hint: "Fetch all matches to learn everybody's augments, or ask for fewer games.", action: ("Show every pair", { searchText = ""; minGames = 2 }))
            } else {
                EvenGrid(minimum: 330, spacing: 14) { ForEach(Array(raw.prefix(6).enumerated()), id: \.element.id) { i, combo in AugmentPairCard(first: combo.augA, second: combo.augB, winRate: combo.winRate, note: "\(combo.wins) of \(combo.games) games", champions: combo.topChampionIds, isLit: i == 0) } }
                ListSheet {
                    ForEach(raw.dropFirst(6).prefix(120)) { combo in
                        AugmentPairRow(first: combo.augA, second: combo.augB, champions: combo.topChampionIds, cells: [RowCell(String(format: "%.1f%%", combo.winRate), "won", combo.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 76), RowCell("\(combo.games)", "games", width: 60)])
                    }
                }
            }
        }
    }

    private var metaChampionsList: some View {
        let aggKey = AggKey(matchFP: MatchFingerprint(matches), minGames: minGames)
        let baseMeta = rawMetaChampsCache.get(for: aggKey) {
            MatchArchiveService.aggregateLobbyMetaChampions(matches, minGames: minGames)
        }
        let filterKey = FilterKey(
            aggKey: aggKey,
            search: searchText,
            sortByGames: sortByGames,
            augCount: appState.staticData.augmentsById.count,
            champCount: appState.staticData.championsById.count
        )
        let raw = filteredMetaChampsCache.get(for: filterKey) {
            baseMeta
                .filter { stat in
                    guard !searchText.isEmpty else { return true }
                    let name = appState.staticData.championsById[stat.championId]?.name ?? ""
                    return name.localizedCaseInsensitiveContains(searchText)
                }
                .sorted { lhs, rhs in
                    if sortByGames {
                        if lhs.games != rhs.games { return lhs.games > rhs.games }
                        return lhs.winRate > rhs.winRate
                    }
                    if abs(lhs.winRate - rhs.winRate) > 0.01 { return lhs.winRate > rhs.winRate }
                    return lhs.games > rhs.games
                }
        }

        return Group {
            if raw.isEmpty {
                NothingFound(title: "No such champion", hint: "Fetch all matches to learn who wins in your lobbies, or ask for fewer games.", action: ("Show every champion", { searchText = ""; minGames = 2 }))
            } else {
                ChampWall(width: 170) {
                    ForEach(Array(raw.prefix(6).enumerated()), id: \.element.id) { i, stat in
                        ChampCard(champion: appState.staticData.championsById[stat.championId], top: String(format: "%.1f%%", stat.winRate), name: appState.championName(stat.championId), note: "\(stat.games) games", color: stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, isLit: i == 0, seed: stat.championId) { appState.openMetaChampionDetail(stat.championId) }
                    }
                }
                ListSheet {
                    ForEach(Array(raw.enumerated()).dropFirst(6), id: \.element.id) { i, stat in
                        ListRow(place: i + 1, face: .champion(appState.staticData.championsById[stat.championId], nil), title: appState.championName(stat.championId), note: "In \(stat.games) of your lobbies", cells: [RowCell(String(format: "%.1f%%", stat.winRate), "won", stat.winRate >= 50 ? AppTheme.win : AppTheme.loss, width: 78), RowCell("\(stat.wins) to \(stat.games - stat.wins)", "record", width: 88)]) { appState.openMetaChampionDetail(stat.championId) }
                    }
                }
            }
        }
    }
}

/// Two augments that belong together.
struct AugmentPairCard: View {
    let first, second: Int
    let winRate: Double
    let note: String
    var champions: [Int] = []
    var isLit = false
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        let a = app.staticData.augmentsById[first], b = app.staticData.augmentsById[second]
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 13) {
                SkinBadge(url: a?.iconURL, size: 56, color: SkinBadgeColor.fill(a?.rarity))
                SkinGlyph(.plus, size: 15).foregroundStyle(AppTheme.inkSecondary)
                SkinBadge(url: b?.iconURL, size: 56, color: SkinBadgeColor.fill(b?.rarity))
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(String(format: "%.0f%%", winRate)).font(AppTheme.number(28)).foregroundStyle(winRate >= 50 ? AppTheme.win : AppTheme.loss)
                    Text(note).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                }
                .lineLimit(1)
            }
            Text("\(a?.title ?? "Unknown") and \(b?.title ?? "unknown")").font(AppTheme.title(18)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.75)
            if !champions.isEmpty {
                HStack(spacing: 7) { ForEach(champions, id: \.self) { ChampionAvatarView(champion: app.staticData.championsById[$0], size: 32).help(app.championName($0)) } }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel, isLit ? AppTheme.accent : .clear)
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .help([a?.description, b?.description].compactMap { $0 }.joined(separator: "\n\n"))
    }
}

struct AugmentPairRow: View {
    let first, second: Int
    var champions: [Int] = []
    let cells: [RowCell]
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        let a = app.staticData.augmentsById[first], b = app.staticData.augmentsById[second]
        HStack(spacing: 11) {
            SkinBadge(url: a?.iconURL, size: 38, color: SkinBadgeColor.fill(a?.rarity))
            SkinBadge(url: b?.iconURL, size: 38, color: SkinBadgeColor.fill(b?.rarity))
            Text("\(a?.title ?? "Unknown") and \(b?.title ?? "unknown")").font(AppTheme.title(17.5)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            if pageWidth > 760 { ForEach(champions.prefix(3), id: \.self) { ChampionAvatarView(champion: app.staticData.championsById[$0], size: 30).help(app.championName($0)) } }
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                VStack(alignment: .trailing, spacing: 0) {
                    Text(cell.value).font(AppTheme.font(16, .semibold)).foregroundStyle(cell.color)
                    Text(cell.note).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: cell.width, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .skinRow()
        .help([a?.description, b?.description].compactMap { $0 }.joined(separator: "\n\n"))
    }
}

// MARK: - Evenings

/// Games played in one go, evening by evening.
public struct SessionBreakdownTimelineSection: View {
    @Environment(AppState.self) private var appState
    let sessions: [GamingSession]
    @State private var showsAll = false
    @State private var opened: String?
    @State private var openedMatch: Int64?

    public init(sessions: [GamingSession]) { self.sessions = sessions }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                SkinHeading("Evening by evening", size: 18)
                Spacer()
                if sessions.count > 6 {
                    Button(showsAll ? "Show the last 6" : "Show all \(sessions.count)") { withAnimation(AppTheme.skin.arrive) { showsAll.toggle() } }.buttonStyle(EditorialOutlineButtonStyle())
                }
            }
            if sessions.isEmpty {
                Text("No evenings yet. A break of 45 minutes starts a new one.").font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkSecondary)
            } else {
                ListSheet { ForEach(showsAll ? sessions : Array(sessions.prefix(6))) { row($0) } }
            }
        }
    }

    private func row(_ s: GamingSession) -> some View {
        let color = s.winRate >= 50 ? AppTheme.win : AppTheme.loss
        return ListRow(
            face: .champion(s.topChampionId.flatMap { appState.staticData.championsById[$0] }, nil),
            title: s.startedAt.formatted(.dateTime.weekday(.wide).day().month(.wide)),
            note: "\(s.startedAt.formatted(date: .omitted, time: .shortened)) to \(s.endedAt.formatted(date: .omitted, time: .shortened)), \(s.games) \(s.games == 1 ? "game" : "games")\(s.topChampionId.map { ", mostly \(appState.championName($0))" } ?? "")",
            cells: [
                RowCell("\(s.wins) to \(s.losses)", String(format: "%.0f%% won", s.winRate), color, width: 84),
                RowCell(String(format: "%.2f", s.avgKDA), "KDA", width: 62),
                RowCell(s.avgDPM.formatted(), "damage a minute", width: 112)
            ],
            mark: color, isOpen: opened == s.id,
            action: { withAnimation(AppTheme.skin.arrive) { opened = opened == s.id ? nil : s.id } }
        ) {
            VStack(spacing: 0) { ForEach(s.matches) { MatchRow(match: $0, opened: $openedMatch) } }
        }
    }
}

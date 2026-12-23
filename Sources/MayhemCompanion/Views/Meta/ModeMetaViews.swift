import SwiftUI

// MARK: - Summoner's Rift

/// The ranked tier list of the patch, lane by lane.
public struct RiftMetaHubView: View {
    @Environment(AppState.self) private var appState
    @State private var lane = "ALL"
    @State private var search = ""
    @State private var picked: OPGGRankedLaneEntry?

    private static let lanes = ["ALL", "TOP", "JUNGLE", "MID", "ADC", "SUPPORT"]

    public init() {}

    static func title(_ lane: String) -> String {
        switch lane {
        case "ALL": "All lanes"
        case "ADC": "Bottom"
        default: AppTheme.sentenceCase(lane)
        }
    }

    public var body: some View {
        MetaPages(tabs: Self.lanes, tab: Binding { lane } set: { lane = $0; picked = nil }, title: { Self.title($0) }, key: "\(lane)-\(picked?.id ?? "")") {
            EmptyView()
        } page: {
            if let picked {
                RiftChampionPage(entry: picked) { self.picked = nil }.id(picked.id)
            } else if appState.opggRankedEntries.isEmpty {
                MetaMissing()
            } else {
                list
            }
        }
        .onAppear {
            openRequested()
            if appState.opggRankedEntries.isEmpty && !appState.isLoadingOPGGMeta { Task { await appState.refreshOPGGMeta(force: false) } }
        }
        .onChange(of: appState.requestedMetaChampionId) { openRequested() }
        .onChange(of: appState.opggRankedEntries.count) { openRequested() }
    }

    /// Another part of the app may ask for a champion: shows it on the lane it is played most.
    private func openRequested() {
        guard let wish = appState.requestedMetaChampionId, let entry = appState.opggRankedEntries.filter({ $0.championId == wish }).max(by: { $0.play < $1.play }) else { return }
        picked = entry
        appState.requestedMetaChampionId = nil
        appState.requestedMetaSubTab = nil
    }

    private var list: some View {
        let entries = appState.opggRankedEntries.filter { entry in
            guard lane == "ALL" || entry.position == lane else { return false }
            guard !search.isEmpty else { return true }
            let champion = appState.staticData.championsById[entry.championId]
            return (champion?.name ?? "").localizedCaseInsensitiveContains(search) || (champion?.alias ?? "").localizedCaseInsensitiveContains(search)
        }
        let best = entries.min { $0.tier < $1.tier }?.tier ?? 1, first = entries.filter { $0.tier == best }, isFew = first.count < 4
        let top = search.isEmpty ? Array((isFew ? entries : first).prefix(isFew ? 6 : (lane == "ALL" ? 14 : 7))) : []
        return ArchivePage(spacing: 22) {
            if !top.isEmpty {
                TierWall(title: lane != "ALL" ? "Best on this lane" : (isFew ? "At the top of this patch" : MetaPick.title(tier: best)), picks: top.map(pick)) { choice in picked = top.first { $0.id == choice.id } }
            }
            VStack(alignment: .leading, spacing: 12) {
                FilterLine(hint: "Search champions", search: $search, title: lane == "ALL" ? "The whole tier list" : "Everybody on \(Self.title(lane).lowercased())") { EmptyView() }
                if entries.isEmpty {
                    NothingFound(title: "No such champion", hint: "Nobody on this lane fits the search.", action: ("Show every lane", { search = ""; lane = "ALL" }))
                } else {
                    ListSheet {
                        ForEach(Array(entries.prefix(140).enumerated()), id: \.element.id) { i, entry in
                            ListRow(
                                place: i + 1, face: .champion(appState.staticData.championsById[entry.championId], nil), title: appState.championName(entry.championId),
                                tags: [(MetaPick.title(tier: entry.tier), AppTheme.color(forOPGGTier: entry.tier))], note: Self.title(entry.position),
                                cells: [
                                    RowCell(String(format: "%.1f%%", entry.winRate * 100), "won", entry.winRate >= 0.5 ? AppTheme.win : AppTheme.loss, width: 68), RowCell(String(format: "%.1f%%", entry.pickRate * 100), "picked", width: 66),
                                    RowCell(String(format: "%.1f%%", entry.banRate * 100), "banned", width: 66), RowCell(String(format: "%.2f", entry.kda), "KDA", width: 52), RowCell(entry.play.formatted(), "games", width: 78)
                                ]
                            ) { picked = entry }
                        }
                    }
                }
            }
        }
    }

    private func pick(_ entry: OPGGRankedLaneEntry) -> MetaPick {
        MetaPick(id: entry.id, championId: entry.championId, tier: entry.tier, rank: entry.rank, rate: entry.winRate * 100, note: "\(Self.title(entry.position)), picked in \(String(format: "%.0f", entry.pickRate * 100))%")
    }
}

/// How a champion is played on a lane.
private struct RiftChampionPage: View {
    let entry: OPGGRankedLaneEntry
    let back: () -> Void
    @Environment(AppState.self) private var app
    @State private var detail: OPGGRankedChampionDetail?
    @State private var isLoading = true

    var body: some View {
        let champion = app.staticData.championsById[entry.championId], name = champion?.name ?? "Unknown champion"
        let mine = app.activeArchiveMatches.filter { $0.isSummonersRift && $0.championId == entry.championId }, won = mine.filter(\.win).count
        ArchivePage(spacing: 20) {
            HeroBanner(champion: champion, title: name, height: 250) {
                Text("\(RiftMetaHubView.title(entry.position)), number \(entry.rank) on the ranked tier list").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                BannerFigures {
                    BannerFigure(MetaPick.title(tier: entry.tier), "on this patch", AppTheme.color(forOPGGTier: entry.tier))
                    BannerFigure(String(format: "%.1f%%", entry.winRate * 100), "won in \(entry.play.formatted()) games", entry.winRate >= 0.5 ? AppTheme.win : AppTheme.loss)
                    BannerFigure(String(format: "%.1f%%", entry.pickRate * 100), "picked")
                    BannerFigure(String(format: "%.1f%%", entry.banRate * 100), "banned")
                    if !mine.isEmpty { BannerFigure("\(won * 100 / mine.count)%", "won by you in \(mine.count) \(mine.count == 1 ? "game" : "games")", won * 2 >= mine.count ? AppTheme.win : AppTheme.loss) }
                }
                Button("Every champion", action: back).buttonStyle(EditorialOutlineButtonStyle()).padding(.top, 2)
            }
            if let detail {
                BuildSheet(
                    lines: detail.coreItemBuilds.prefix(4).enumerated().map { BuildLine(id: $0.offset, items: $0.element.itemIds, value: String(format: "%.1f%%", $0.element.winRate * 100), note: "\($0.element.play.formatted()) games", color: $0.element.winRate >= 0.5 ? AppTheme.win : AppTheme.loss) },
                    boots: detail.boots.prefix(3).map { Self.piece($0.itemId, $0.winRate) },
                    spells: detail.summonerSpells.first?.spellIds ?? [],
                    spellNote: detail.summonerSpells.first.map { String(format: "%.0f%% take them", $0.pickRate * 100) } ?? "",
                    later: detail.lastItems.prefix(8).map { Self.piece($0.itemId, $0.winRate) }
                )
                WinCharts(trends: detail.patchTrends, lengths: detail.gameLengthWinRates)
                FaceShelf(title: "Hardest opponents on this lane", hint: "How often \(name) wins against them", faces: detail.counters.map { .init(id: $0.championId, value: String(format: "%.1f%%", $0.winRate * 100), note: "\($0.play.formatted()) games", color: $0.winRate >= 0.5 ? AppTheme.win : AppTheme.loss) })
            } else {
                MetaWaiting(name: name, isLoading: isLoading) { Task { await load() } }
            }
        }
        .task(id: entry.id) { await load() }
    }

    private static func piece(_ item: Int, _ rate: Double) -> BuildPiece {
        BuildPiece(id: item, url: OPGGMetaService.itemIconURL(itemId: item), value: String(format: "%.1f%%", rate * 100), color: rate >= 0.5 ? AppTheme.win : AppTheme.loss)
    }

    private func load() async {
        isLoading = true
        let loaded = await app.loadOPGGRankedDetail(championId: entry.championId, position: entry.position)
        guard !Task.isCancelled else { return }
        withAnimation(AppTheme.skin.arrive) {
            detail = loaded
            isLoading = false
        }
    }
}

// MARK: - Arena

/// Who places well in the Arena, and every augment you can be offered there.
public struct ArenaMetaHubView: View {
    public enum ArenaMetaTab: String, CaseIterable, Identifiable {
        case champions = "Tier list"
        case augments = "Augments"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @State private var tab: ArenaMetaTab = .champions
    @State private var search = ""
    @State private var picked: OPGGArenaChampion?
    @State private var augmentSearch = ""
    @State private var rarity: AugmentRarity?
    @State private var shown = 30

    public init() {}

    public var body: some View {
        MetaPages(tabs: ArenaMetaTab.allCases, tab: Binding { tab } set: { tab = $0; picked = nil }, title: { $0.rawValue }, key: "\(tab.rawValue)-\(picked?.championId ?? 0)") {
            EmptyView()
        } page: {
            if let picked {
                ArenaChampionPage(entry: picked) { self.picked = nil }.id(picked.championId)
            } else if tab == .augments {
                codex
            } else if appState.opggArenaChampions.isEmpty {
                MetaMissing()
            } else {
                list
            }
        }
        .onAppear {
            openRequested()
            if appState.opggArenaChampions.isEmpty && !appState.isLoadingOPGGMeta { Task { await appState.refreshOPGGMeta(force: false) } }
        }
        .onChange(of: appState.requestedMetaChampionId) { openRequested() }
        .onChange(of: appState.requestedMetaSubTab) { openRequested() }
        .onChange(of: appState.opggArenaChampions.count) { openRequested() }
    }

    private func openRequested() {
        if let wish = appState.requestedMetaChampionId, let entry = appState.opggArenaChampions.first(where: { $0.championId == wish }) {
            tab = .champions
            picked = entry
            appState.requestedMetaChampionId = nil
            appState.requestedMetaSubTab = nil
        } else if appState.requestedMetaChampionId == nil, let wish = appState.requestedMetaSubTab {
            tab = wish.uppercased() == "AUGMENTS" ? .augments : .champions
            picked = nil
            appState.requestedMetaSubTab = nil
        }
    }

    private var list: some View {
        let entries = appState.opggArenaChampions.filter { entry in
            guard !search.isEmpty else { return true }
            let champion = appState.staticData.championsById[entry.championId]
            return (champion?.name ?? "").localizedCaseInsensitiveContains(search) || (champion?.alias ?? "").localizedCaseInsensitiveContains(search)
        }
        let best = entries.map(\.tier).min() ?? 1, first = entries.filter { $0.tier == best }, isFew = first.count < 4
        let top = search.isEmpty ? Array((isFew ? entries : first).prefix(isFew ? 6 : 12)) : []
        return ArchivePage(spacing: 22) {
            if !top.isEmpty {
                TierWall(title: isFew ? "At the top of this patch" : MetaPick.title(tier: best), picks: top.map { MetaPick(id: "\($0.championId)", championId: $0.championId, tier: $0.tier, rank: $0.rank, rate: $0.top4Rate * 100, rateNote: half, note: String(format: "place %.1f, first in %.0f%%", $0.avgPlacement, $0.firstRate * 100)) }) { choice in
                    picked = top.first { $0.championId == choice.championId }
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                FilterLine(hint: "Search champions", search: $search, title: "The whole tier list") { EmptyView() }
                if entries.isEmpty {
                    NothingFound(title: "No such champion", hint: "Nobody fits the search.", action: ("Show everybody", { search = "" }))
                } else {
                    ListSheet {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { i, entry in
                            ListRow(
                                place: i + 1, face: .champion(appState.staticData.championsById[entry.championId], nil), title: appState.championName(entry.championId),
                                tags: [(MetaPick.title(tier: entry.tier), AppTheme.color(forOPGGTier: entry.tier))], note: "\(entry.play.formatted()) games",
                                cells: [
                                    RowCell(String(format: "%.1f%%", entry.top4Rate * 100), half, entry.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss, width: 66), RowCell(String(format: "%.1f%%", entry.firstRate * 100), "first", AppTheme.gold, width: 62),
                                    RowCell(String(format: "%.2f", entry.avgPlacement), "average place", width: 96), RowCell(String(format: "%.1f%%", entry.pickRate * 100), "picked", width: 66), RowCell(String(format: "%.1f%%", entry.banRate * 100), "banned", width: 66)
                                ]
                            ) { picked = entry }
                        }
                    }
                }
            }
        }
    }

    /// What counts as a win in this patch's lobbies.
    private var half: String {
        let known = appState.opggArenaChampions
        return ArenaFormat.half(averagePlace: known.map(\.avgPlacement).reduce(0, +) / Double(max(1, known.count)))
    }

    private var codex: some View {
        let found = appState.arenaAugmentsSorted.filter { augment in
            guard rarity == nil || augment.rarity == rarity else { return false }
            return augmentSearch.isEmpty || augment.name.localizedCaseInsensitiveContains(augmentSearch) || augment.description.localizedCaseInsensitiveContains(augmentSearch)
        }
        return ArchivePage(spacing: 14) {
            FilterLine(hint: "Search augments", search: $augmentSearch, title: "Every Arena augment") { SkinTabs([nil, AugmentRarity.prismatic, .gold, .silver], selection: $rarity, padding: 10) { $0?.rawValue ?? "All" } }
            if found.isEmpty {
                NothingFound(title: "No such augment", hint: "Clear the search to see all of them.", action: ("Show every augment", { augmentSearch = ""; rarity = nil }))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 312), spacing: 14, alignment: .top)], spacing: 14) { ForEach(found.prefix(shown)) { AugmentNote(id: $0.id) } }
                if found.count > shown {
                    Button("Show \(min(45, found.count - shown)) more of \(found.count)") { withAnimation(AppTheme.skin.arrive) { shown += 45 } }.buttonStyle(EditorialOutlineButtonStyle()).controlSize(.large).frame(maxWidth: .infinity)
                }
            }
        }
    }
}

/// How a champion is played in the Arena.
private struct ArenaChampionPage: View {
    let entry: OPGGArenaChampion
    let back: () -> Void
    @Environment(AppState.self) private var app
    @State private var detail: OPGGArenaChampionDetail?
    @State private var isLoading = true
    @State private var rarity: AugmentRarity = .prismatic

    private var half: String {
        let known = app.opggArenaChampions
        return ArenaFormat.half(averagePlace: known.map(\.avgPlacement).reduce(0, +) / Double(max(1, known.count)))
    }

    var body: some View {
        let champion = app.staticData.championsById[entry.championId], name = champion?.name ?? "Unknown champion"
        let mine = app.activeArchiveMatches.filter { $0.isArena && $0.championId == entry.championId }
        ArchivePage(spacing: 20) {
            HeroBanner(champion: champion, title: name, height: 250) {
                Text("Number \(entry.rank) in the Arena, \(entry.play.formatted()) games").font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                BannerFigures {
                    BannerFigure(MetaPick.title(tier: entry.tier), "on this patch", AppTheme.color(forOPGGTier: entry.tier))
                    BannerFigure(String(format: "%.1f%%", entry.top4Rate * 100), "in the \(half)", entry.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss)
                    BannerFigure(String(format: "%.1f%%", entry.firstRate * 100), "first place", AppTheme.gold)
                    BannerFigure(String(format: "%.2f", entry.avgPlacement), "average place")
                    if !mine.isEmpty { BannerFigure(String(format: "%.1f", Double(mine.map(\.place).reduce(0, +)) / Double(mine.count)), "your average in \(mine.count) \(mine.count == 1 ? "game" : "games")") }
                }
                Button("Every champion", action: back).buttonStyle(EditorialOutlineButtonStyle()).padding(.top, 2)
            }
            if let detail {
                augments(detail)
                if !detail.coreItemBuilds.isEmpty || !detail.prismItems.isEmpty {
                    BuildSheet(
                        lines: detail.coreItemBuilds.prefix(4).enumerated().map { BuildLine(id: $0.offset, items: $0.element.itemIds, value: String(format: "%.1f%% \(half)", $0.element.top4Rate * 100), note: String(format: "place %.2f", $0.element.avgPlace), color: $0.element.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss) },
                        boots: detail.boots.prefix(3).map { BuildPiece(id: $0.itemId, url: OPGGMetaService.itemIconURL(itemId: $0.itemId), value: String(format: "%.0f%%", $0.top4Rate * 100), color: $0.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss) },
                        later: detail.prismItems.prefix(10).map { BuildPiece(id: $0.itemId, url: OPGGMetaService.itemIconURL(itemId: $0.itemId), value: String(format: "%.0f%%", $0.top4Rate * 100), color: $0.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss) },
                        laterTitle: "Prismatic items and how often they reach the \(half)"
                    )
                }
                FaceShelf(title: "Best partners", hint: "How often the two reach the \(half)", faces: detail.synergies.map { .init(id: $0.partnerChampionId, value: String(format: "%.1f%%", $0.top4Rate * 100), note: String(format: "place %.1f", $0.avgPlacement), color: $0.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss) })
            } else {
                MetaWaiting(name: name, isLoading: isLoading) { Task { await load() } }
            }
        }
        .task(id: entry.championId) { await load() }
    }

    @ViewBuilder private func augments(_ detail: OPGGArenaChampionDetail) -> some View {
        let known = (detail.augmentsByRarity[rarity] ?? []).filter { app.staticData.augmentsById[$0.augmentId] != nil }
        if !detail.augmentsByRarity.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    SkinHeading("Augments worth taking", size: 20)
                    SkinTabs([AugmentRarity.prismatic, .gold, .silver], selection: $rarity, padding: 10) { $0.rawValue }
                }
                if known.isEmpty {
                    NothingFound(title: "Too few games", hint: "OP.GG has no figures for these augments yet.", action: nil)
                } else {
                    EvenGrid(minimum: 220, spacing: 16) {
                        ForEach(Array(known.prefix(4).enumerated()), id: \.element.id) { i, stat in
                            AugmentCard(augment: app.staticData.augmentsById[stat.augmentId], figure: String(format: "%.1f%%", stat.top4Rate * 100), figureNote: "\(half), place \(String(format: "%.2f", stat.avgPlacement))", color: stat.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss, isLit: i == 0)
                        }
                    }
                    if known.count > 4 {
                        ListSheet {
                            ForEach(known.dropFirst(4).prefix(8)) { stat in
                                let augment = app.staticData.augmentsById[stat.augmentId]
                                ListRow(
                                    face: .badge(augment?.iconURL, SkinBadgeColor.fill(augment?.rarity)), title: augment?.title ?? "Unknown augment", note: augment?.description ?? "",
                                    cells: [RowCell(String(format: "%.1f%%", stat.top4Rate * 100), half, stat.top4Rate >= 0.5 ? AppTheme.win : AppTheme.loss, width: 66), RowCell(String(format: "%.1f%%", stat.firstRate * 100), "first", AppTheme.gold, width: 62), RowCell(String(format: "%.2f", stat.avgPlacement), "average place", width: 96), RowCell(stat.play.formatted(), "games", width: 70)]
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        let loaded = await app.loadOPGGArenaDetail(championId: entry.championId)
        guard !Task.isCancelled else { return }
        withAnimation(AppTheme.skin.arrive) {
            detail = loaded
            isLoading = false
        }
    }
}

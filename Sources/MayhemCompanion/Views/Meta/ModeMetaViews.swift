import SwiftUI

// MARK: - Live Summoner's Rift Ranked Meta (Powered by OP.GG Public Champion API)

public struct RiftMetaHubView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent

    @State private var selectedLane: String = "ALL"
    @State private var searchText: String = ""
    @State private var selectedEntry: OPGGRankedLaneEntry? = nil
    @State private var detail: OPGGRankedChampionDetail? = nil
    @State private var isLoadingDetail: Bool = false
    @State private var hoveredEntryId: String? = nil

    private let lanes = ["ALL", "TOP", "JUNGLE", "MID", "ADC", "SUPPORT"]

    public init() {}

    private var filteredEntries: [OPGGRankedLaneEntry] {
        appState.opggRankedEntries.filter { entry in
            if selectedLane != "ALL" && entry.position != selectedLane { return false }
            if !searchText.isEmpty {
                let name = appState.staticData.championsById[entry.championId]?.name ?? ""
                if !name.localizedCaseInsensitiveContains(searchText) { return false }
            }
            return true
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            HStack(spacing: 12) {
                HStack(spacing: 0) {
                    ForEach(Array(lanes.enumerated()), id: \.element) { idx, lane in
                        SavilleSegmentButton(
                            lane,
                            isSelected: selectedLane == lane,
                            accent: modeAccent,
                            horizontalPadding: 10,
                            verticalPadding: 6
                        ) {
                            selectedLane = lane
                            selectedEntry = nil
                        }
                        .fixedSize(horizontal: true, vertical: true)
                        .overlay(alignment: .trailing) {
                            if idx < lanes.count - 1 {
                                Rectangle().fill(AppTheme.hairline).frame(width: 1)
                            }
                        }
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.inkMuted).font(.caption)
                    TextField("Search champion...", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .frame(width: 150)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .editorialPanel(background: AppTheme.surface, border: AppTheme.hairlineStrong)

                Button(appState.isLoadingOPGGMeta ? "Syncing..." : "Refresh") {
                    Task { await appState.refreshOPGGMeta(force: true) }
                }
                .buttonStyle(EditorialOutlineButtonStyle())
                .disabled(appState.isLoadingOPGGMeta)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if let entry = selectedEntry {
                rankedDetailView(entry: entry)
            } else if appState.opggRankedEntries.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    if appState.isLoadingOPGGMeta {
                        ProgressView().controlSize(.regular)
                        Text("Loading live Summoner's Rift Ranked tier list from OP.GG...")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(modeAccent)
                    } else {
                        Text("Summoner's Rift Meta unavailable")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(AppTheme.inkPrimary)
                        Button("Download Ranked Meta") {
                            Task { await appState.refreshOPGGMeta(force: true) }
                        }
                        .buttonStyle(EditorialPrimaryButtonStyle())
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("Summoner's Rift Ranked Meta")
                                .font(.system(size: 20, weight: .semibold))
                                .tracking(-0.4)
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text("\(filteredEntries.count) Entries")
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(modeAccent)
                            Spacer()
                        }

                        VStack(spacing: 0) {
                            HStack(spacing: 10) {
                                Text("#").frame(width: 34, alignment: .leading)
                                Text("Champion").frame(maxWidth: .infinity, alignment: .leading)
                                Text("Signal").frame(width: 44, alignment: .center)
                                Text("Lane").frame(width: 72, alignment: .leading)
                                Text("Tier").frame(width: 48, alignment: .center)
                                Text("Win Rate").frame(width: 90, alignment: .trailing)
                                Text("Pick Rate").frame(width: 74, alignment: .trailing)
                                Text("Ban Rate").frame(width: 74, alignment: .trailing)
                                Text("KDA").frame(width: 58, alignment: .trailing)
                                Text("Games").frame(width: 74, alignment: .trailing)
                            }
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(0.5)
                            .textCase(.uppercase)
                            .foregroundStyle(AppTheme.inkMuted)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(AppTheme.surface)
                            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

                            ForEach(Array(filteredEntries.prefix(120).enumerated()), id: \.element.id) { idx, entry in
                                let champ = appState.staticData.championsById[entry.championId]
                                let tierColor: Color = entry.tier <= 1 ? modeAccent : (entry.tier == 2 ? AppTheme.cyan : (entry.tier >= 5 ? AppTheme.crimson : AppTheme.inkSecondary))
                                let isHovered = hoveredEntryId == entry.id

                                Button {
                                    selectedEntry = entry
                                    detail = nil
                                    isLoadingDetail = true
                                    Task {
                                        detail = await appState.loadOPGGRankedDetail(championId: entry.championId, position: entry.position)
                                        isLoadingDetail = false
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Text("\(idx + 1)")
                                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(isHovered ? modeAccent : AppTheme.inkMuted)
                                            .frame(width: 34, alignment: .leading)

                                        HStack(spacing: 10) {
                                            ChampionAvatarView(champion: champ, size: 32, borderColor: isHovered ? AppTheme.inkPrimary : tierColor.opacity(0.75))
                                            Text(champ?.name ?? "#\(entry.championId)")
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(AppTheme.inkPrimary)
                                                .lineLimit(1)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                        Text(entry.position)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                            .frame(width: 72, alignment: .leading)

                                        EditorialTag(entry.tierLabel, color: tierColor, filled: entry.tier <= 1)
                                            .frame(width: 48)

                                        VStack(alignment: .trailing, spacing: 3) {
                                            Text(String(format: "%.1f%%", entry.winRate * 100.0))
                                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                                .monospacedDigit()
                                                .foregroundStyle(entry.winRate >= 0.51 ? AppTheme.riftEmerald : (entry.winRate < 0.485 ? AppTheme.crimson : AppTheme.inkPrimary))
                                            SavilleSignalReadout(
                                                fraction: min(max((entry.winRate - 0.42) / 0.16, 0.08), 1.0),
                                                segments: 10,
                                                activeColor: entry.winRate >= 0.51 ? AppTheme.riftEmerald : (entry.winRate < 0.485 ? AppTheme.crimson : modeAccent),
                                                cellHeight: 3
                                            )
                                            .help(String(format: "Win Rate Signal Meter: %.1f%% (1 cell = 42%%, 5 cells = 50%%, 10 cells = 58%%+)", entry.winRate * 100.0))
                                        }
                                        .frame(width: 90, alignment: .trailing)

                                        Text(String(format: "%.1f%%", entry.pickRate * 100.0))
                                            .font(.system(size: 12, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.inkSecondary)
                                            .frame(width: 74, alignment: .trailing)

                                        Text(String(format: "%.1f%%", entry.banRate * 100.0))
                                            .font(.system(size: 12, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.inkSecondary)
                                            .frame(width: 74, alignment: .trailing)

                                        Text(String(format: "%.2f", entry.kda))
                                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.cyan)
                                            .frame(width: 58, alignment: .trailing)

                                        Text(entry.play.formatted())
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.inkMuted)
                                            .frame(width: 74, alignment: .trailing)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8.5)
                                    .background(isHovered ? AppTheme.surfaceHover : AppTheme.panel)
                                    .overlay(Rectangle().fill(isHovered ? AppTheme.inkPrimary.opacity(0.85) : AppTheme.hairline).frame(height: 1), alignment: .bottom)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .onHover { hovering in
                                    hoveredEntryId = hovering ? entry.id : (hoveredEntryId == entry.id ? nil : hoveredEntryId)
                                }
                            }
                        }
                        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    }
                    .padding(18)
                }
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)
            HStack {
                Text("Summoner's Rift Global Ranked Meta")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.inkMuted)
                Spacer()
                Text("Data source: OP.GG Global Ranked")
                    .font(.system(size: 10.5))
                    .foregroundStyle(AppTheme.inkMuted)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(AppTheme.panel)
        }
        .background(AppTheme.canvas)
        .onAppear {
            if appState.opggRankedEntries.isEmpty && !appState.isLoadingOPGGMeta {
                Task { await appState.refreshOPGGMeta(force: false) }
            }
        }
    }

    private func rankedDetailView(entry: OPGGRankedLaneEntry) -> some View {
        let champ = appState.staticData.championsById[entry.championId]
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HextechSplashHeroBanner(
                    champion: champ,
                    title: "\(champ?.name ?? "#\(entry.championId)") · \(entry.position)",
                    badges: [
                        (entry.tierLabel, modeAccent),
                        (String(format: "%.1f%% WR", entry.winRate * 100.0), entry.winRate >= 0.50 ? AppTheme.riftEmerald : AppTheme.crimson),
                        (String(format: "%.1f%% Pick · %.1f%% Ban", entry.pickRate * 100.0, entry.banRate * 100.0), AppTheme.inkSecondary)
                    ],
                    subtitle: "\(entry.play.formatted()) Ranked games analyzed · \(String(format: "%.2f", entry.kda)) Avg KDA",
                    height: 146
                ) {
                    Button("All Champions") { selectedEntry = nil }
                        .buttonStyle(EditorialOutlineButtonStyle())
                }

                if isLoadingDetail {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Loading core builds, boots, spells & lane counters...")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(modeAccent)
                    }
                    .padding(16)
                    .editorialPanel()
                } else if let detail {
                    // Core Builds + Boots + Spells
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 14) {
                            rankedBuildsBox(detail: detail).frame(maxWidth: .infinity)
                            rankedCountersBox(detail: detail).frame(width: 340)
                        }
                        VStack(spacing: 14) {
                            rankedBuildsBox(detail: detail)
                            rankedCountersBox(detail: detail)
                        }
                    }

                    // Last 5 Patch Trends & Win Rate by Match Duration
                    if !detail.patchTrends.isEmpty || !detail.gameLengthWinRates.isEmpty {
                        OPGGTrendsAndDurationPanel(
                            trends: detail.patchTrends,
                            gameLengths: detail.gameLengthWinRates,
                            accent: modeAccent
                        )
                    }
                }
            }
            .padding(18)
        }
    }

    private func rankedBuildsBox(detail: OPGGRankedChampionDetail) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            EditorialLabel("Recommended Ranked Full Builds (Core + 4th–6th)", color: modeAccent)
            ForEach(Array(detail.coreItemBuilds.enumerated()), id: \.offset) { idx, build in
                let coreSet = Set(build.itemIds)
                let extraItems = detail.lastItems.map(\.itemId).filter { !coreSet.contains($0) }.prefix(3)
                HStack(spacing: 12) {
                    Text("#\(idx + 1)")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppTheme.inkMuted)
                        .frame(width: 22)
                    HStack(spacing: 6) {
                        ForEach(build.itemIds, id: \.self) { iid in
                            MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 38, borderColor: modeAccent.opacity(0.75), fallbackText: "IT")
                        }
                        if !extraItems.isEmpty {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(AppTheme.inkMuted)
                                .padding(.horizontal, 2)
                            ForEach(Array(extraItems), id: \.self) { iid in
                                MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 34, borderColor: AppTheme.hairlineStrong, fallbackText: "IT")
                            }
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%.1f%% WR", build.winRate * 100.0))
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(build.winRate >= 0.50 ? AppTheme.riftEmerald : AppTheme.crimson)
                        Text(String(format: "%.1f%% Pick · %@G", build.pickRate * 100.0, build.play.formatted()))
                            .font(.system(size: 11, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                }
                .padding(10)
                .editorialPanel(background: AppTheme.surface, border: AppTheme.hairline)
            }

            if !detail.lastItems.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    EditorialLabel("4th / 5th / 6th & Situational Completions")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(detail.lastItems.prefix(8).enumerated()), id: \.offset) { _, item in
                                VStack(spacing: 4) {
                                    MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: item.itemId), size: 36, borderColor: AppTheme.hairlineStrong, fallbackText: "IT")
                                    Text(String(format: "%.1f%%", item.winRate * 100.0))
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(item.winRate >= 0.50 ? AppTheme.riftEmerald : AppTheme.crimson)
                                }
                                .padding(6)
                                .background(AppTheme.surface)
                                .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                            }
                        }
                    }
                }
            }

            if !detail.boots.isEmpty || !detail.summonerSpells.isEmpty {
                HStack(alignment: .top, spacing: 20) {
                    if !detail.boots.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            EditorialLabel("Boots")
                            HStack(spacing: 10) {
                                ForEach(Array(detail.boots.enumerated()), id: \.offset) { _, b in
                                    VStack(spacing: 4) {
                                        MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: b.itemId), size: 36, fallbackText: "BT")
                                        Text(String(format: "%.1f%%", b.winRate * 100.0))
                                            .font(.system(size: 10.5, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.riftEmerald)
                                    }
                                }
                            }
                        }
                    }
                    if let sp = detail.summonerSpells.first {
                        VStack(alignment: .leading, spacing: 8) {
                            EditorialLabel("Summoner Spells")
                            HStack(spacing: 8) {
                                ForEach(sp.spellIds, id: \.self) { sid in
                                    MetaRemoteIcon(url: OPGGMetaService.spellIconURL(spellId: sid), size: 36, fallbackText: "SP")
                                }
                                Text(String(format: "%.1f%% WR · %.0f%% Pick", sp.winRate * 100.0, sp.pickRate * 100.0))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(AppTheme.inkPrimary)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }

    private func rankedCountersBox(detail: OPGGRankedChampionDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditorialLabel("Lane Matchups & Counters", color: AppTheme.crimson)
            if detail.counters.isEmpty {
                Text("No lane counter data available.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.inkSecondary)
            } else {
                ForEach(Array(detail.counters.enumerated()), id: \.offset) { _, c in
                    let enemy = appState.staticData.championsById[c.championId]
                    HStack(spacing: 10) {
                        ChampionAvatarView(champion: enemy, size: 32, borderColor: c.winRate < 0.50 ? AppTheme.crimson : AppTheme.riftEmerald)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(enemy?.name ?? "#\(c.championId)")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text("\(c.play.formatted()) games")
                                .font(.system(size: 10.5))
                                .foregroundStyle(AppTheme.inkMuted)
                        }
                        Spacer()
                        Text(String(format: "%.1f%% WR", c.winRate * 100.0))
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(c.winRate >= 0.50 ? AppTheme.riftEmerald : AppTheme.crimson)
                    }
                    .padding(.vertical, 4)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }
}

// MARK: - Live Arena Meta (OP.GG Global Arena Champions + Clean Named Arena Augments)

public struct ArenaMetaHubView: View {
    public enum ArenaMetaTab: String, CaseIterable, Identifiable {
        case champions = "Champions"
        case augments = "Arena Augments"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent

    @State private var selectedTab: ArenaMetaTab = .champions
    @State private var champSearch: String = ""
    @State private var selectedChamp: OPGGArenaChampion? = nil
    @State private var champDetail: OPGGArenaChampionDetail? = nil
    @State private var isLoadingDetail: Bool = false

    @State private var augSearch: String = ""
    @State private var augRarityFilter: AugmentRarity? = nil

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            // Toolbar (Clean 2-tab: Champions | Arena Augments — NO Weapon of Destiny, NO New This Patch)
            HStack(spacing: 12) {
                HStack(spacing: 0) {
                    ForEach(Array(ArenaMetaTab.allCases.enumerated()), id: \.element.id) { idx, tab in
                        SavilleSegmentButton(
                            tab.rawValue.uppercased(),
                            isSelected: selectedTab == tab,
                            accent: modeAccent,
                            horizontalPadding: 14,
                            verticalPadding: 6
                        ) {
                            selectedTab = tab
                            if tab != .champions { selectedChamp = nil }
                        }
                        .fixedSize(horizontal: true, vertical: true)
                        .overlay(alignment: .trailing) {
                            if idx < ArenaMetaTab.allCases.count - 1 {
                                Rectangle().fill(AppTheme.hairline).frame(width: 1)
                            }
                        }
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

                Spacer()

                Button(appState.isLoadingOPGGMeta ? "Syncing..." : "Refresh Arena Meta") {
                    Task { await appState.refreshOPGGMeta(force: true) }
                }
                .buttonStyle(EditorialOutlineButtonStyle())
                .disabled(appState.isLoadingOPGGMeta)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.panel)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            switch selectedTab {
            case .champions:
                if let c = selectedChamp {
                    arenaChampionDetailView(champ: c)
                } else {
                    arenaChampionsListView
                }
            case .augments:
                arenaAugmentsCodexView
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)
            HStack {
                Text("Arena 2v2v2v2 Global Meta & Augments")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.inkMuted)
                Spacer()
                Text("Data source: OP.GG Global Arena & CommunityDragon")
                    .font(.system(size: 10.5))
                    .foregroundStyle(AppTheme.inkMuted)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(AppTheme.panel)
        }
        .background(AppTheme.canvas)
        .onAppear {
            if appState.opggArenaChampions.isEmpty && !appState.isLoadingOPGGMeta {
                Task { await appState.refreshOPGGMeta(force: false) }
            }
        }
    }

    private var arenaChampionsListView: some View {
        let filtered = appState.opggArenaChampions.filter { c in
            guard !champSearch.isEmpty else { return true }
            let name = appState.staticData.championsById[c.championId]?.name ?? ""
            return name.localizedCaseInsensitiveContains(champSearch)
        }

        return VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Arena 2v2v2v2 Tier List")
                    .font(.system(size: 20, weight: .semibold))
                    .tracking(-0.4)
                    .foregroundStyle(AppTheme.inkPrimary)
                Text("\(filtered.count) Champions")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(modeAccent)
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.inkMuted).font(.caption)
                    TextField("Search champion...", text: $champSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .frame(width: 160)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .editorialPanel(background: AppTheme.surface, border: AppTheme.hairlineStrong)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)

            if appState.opggArenaChampions.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    if appState.isLoadingOPGGMeta {
                        ProgressView().controlSize(.regular)
                        Text("Loading live Arena tier list from OP.GG...")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(modeAccent)
                    } else {
                        Button("Download Arena Meta") {
                            Task { await appState.refreshOPGGMeta(force: true) }
                        }
                        .buttonStyle(EditorialPrimaryButtonStyle())
                    }
                    Spacer()
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        HStack(spacing: 10) {
                            Text("#").frame(width: 34, alignment: .leading)
                            Text("Champion").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Tier").frame(width: 48, alignment: .center)
                            Text("Top 4%").frame(width: 84, alignment: .trailing)
                            Text("1st%").frame(width: 66, alignment: .trailing)
                            Text("Avg Place").frame(width: 78, alignment: .trailing)
                            Text("Pick%").frame(width: 66, alignment: .trailing)
                            Text("Ban%").frame(width: 66, alignment: .trailing)
                            Text("Games").frame(width: 74, alignment: .trailing)
                        }
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(0.5)
                        .textCase(.uppercase)
                        .foregroundStyle(AppTheme.inkMuted)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(AppTheme.surface)
                        .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

                        ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, c in
                            let summary = appState.staticData.championsById[c.championId]
                            let tierColor: Color = c.tier <= 1 ? modeAccent : (c.tier == 2 ? AppTheme.cyan : (c.tier >= 5 ? AppTheme.crimson : AppTheme.inkSecondary))

                            Button {
                                selectedChamp = c
                                champDetail = nil
                                isLoadingDetail = true
                                Task {
                                    champDetail = await appState.loadOPGGArenaDetail(championId: c.championId)
                                    isLoadingDetail = false
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Text("\(idx + 1)")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkMuted)
                                        .frame(width: 34, alignment: .leading)

                                    HStack(spacing: 10) {
                                        ChampionAvatarView(champion: summary, size: 32, borderColor: tierColor.opacity(0.75))
                                        Text(summary?.name ?? "#\(c.championId)")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(AppTheme.inkPrimary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    EditorialTag(c.tierLabel, color: tierColor, filled: c.tier <= 1)
                                        .frame(width: 48)

                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text(String(format: "%.1f%%", c.top4Rate * 100.0))
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(c.top4Rate >= 0.52 ? modeAccent : (c.top4Rate < 0.47 ? AppTheme.crimson : AppTheme.inkPrimary))
                                        SavilleSignalReadout(
                                            fraction: min(max((c.top4Rate - 0.35) / 0.30, 0.08), 1.0),
                                            segments: 10,
                                            activeColor: c.top4Rate >= 0.52 ? modeAccent : (c.top4Rate < 0.47 ? AppTheme.crimson : AppTheme.inkSecondary),
                                            cellHeight: 3
                                        )
                                        .help(String(format: "Arena Top-4 Signal Meter: %.1f%% (1 cell = 35%%, 5 cells = 50%%, 10 cells = 65%%+)", c.top4Rate * 100.0))
                                    }
                                    .frame(width: 84, alignment: .trailing)

                                    Text(String(format: "%.1f%%", c.firstRate * 100.0))
                                        .font(.system(size: 12, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.riftGold)
                                        .frame(width: 66, alignment: .trailing)

                                    Text(String(format: "#%.2f", c.avgPlacement))
                                        .font(.system(size: 12, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(c.avgPlacement <= 3.35 ? AppTheme.cyan : AppTheme.inkSecondary)
                                        .frame(width: 78, alignment: .trailing)

                                    Text(String(format: "%.1f%%", c.pickRate * 100.0))
                                        .font(.system(size: 11.5))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkSecondary)
                                        .frame(width: 66, alignment: .trailing)

                                    Text(String(format: "%.1f%%", c.banRate * 100.0))
                                        .font(.system(size: 11.5))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkSecondary)
                                        .frame(width: 66, alignment: .trailing)

                                    Text(c.play.formatted())
                                        .font(.system(size: 11.5))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.inkMuted)
                                        .frame(width: 74, alignment: .trailing)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(AppTheme.panel)
                                .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
                }
            }
        }
    }

    private func arenaChampionDetailView(champ: OPGGArenaChampion) -> some View {
        let summary = appState.staticData.championsById[champ.championId]
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HextechSplashHeroBanner(
                    champion: summary,
                    title: "\(summary?.name ?? "#\(champ.championId)") · Arena",
                    badges: [
                        (champ.tierLabel, modeAccent),
                        (String(format: "%.1f%% Top 4", champ.top4Rate * 100.0), modeAccent),
                        (String(format: "%.1f%% 1st Place", champ.firstRate * 100.0), AppTheme.riftGold),
                        (String(format: "Avg #%.2f", champ.avgPlacement), AppTheme.cyan)
                    ],
                    subtitle: "\(champ.play.formatted()) Arena games analyzed · \(String(format: "%.2f", champ.avgKDA)) Avg KDA",
                    height: 146
                ) {
                    Button("All Arena Champions") { selectedChamp = nil }
                        .buttonStyle(EditorialOutlineButtonStyle())
                }

                if isLoadingDetail {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Loading Arena augments, Prismatic items & duo synergies...")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(modeAccent)
                    }
                    .padding(16)
                    .editorialPanel()
                } else if let detail = champDetail {
                    // Best Arena Augments by Rarity (Full-Width 3 Columns)
                    VStack(alignment: .leading, spacing: 10) {
                        EditorialLabel("Best Arena Augments by Rarity", color: modeAccent)
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 12) {
                                arenaRarityColumn(.silver, detail.augmentsByRarity[.silver] ?? []).frame(maxWidth: .infinity)
                                arenaRarityColumn(.gold, detail.augmentsByRarity[.gold] ?? []).frame(maxWidth: .infinity)
                                arenaRarityColumn(.prismatic, detail.augmentsByRarity[.prismatic] ?? []).frame(maxWidth: .infinity)
                            }
                            VStack(spacing: 12) {
                                arenaRarityColumn(.silver, detail.augmentsByRarity[.silver] ?? [])
                                arenaRarityColumn(.gold, detail.augmentsByRarity[.gold] ?? [])
                                arenaRarityColumn(.prismatic, detail.augmentsByRarity[.prismatic] ?? [])
                            }
                        }
                    }

                    // Duo Synergies & Core / Prismatic Items
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 14) {
                            arenaItemsBox(detail: detail).frame(maxWidth: .infinity)
                            arenaSynergiesBox(detail: detail).frame(width: 340)
                        }
                        VStack(spacing: 14) {
                            arenaItemsBox(detail: detail)
                            arenaSynergiesBox(detail: detail)
                        }
                    }
                }
            }
            .padding(18)
        }
    }

    private func arenaRarityColumn(_ rarity: AugmentRarity, _ list: [OPGGArenaAugmentStat]) -> some View {
        let rColor = AppTheme.color(for: rarity)
        let named = list.filter { stat in
            if let aug = appState.staticData.augmentsById[stat.augmentId] {
                return !aug.name.hasPrefix("Augment #") && !aug.name.contains("(#")
            }
            return false
        }
        let shown = named.isEmpty ? Array(list.prefix(6)) : Array(named.prefix(6))

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(rarity.rawValue) Augments")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(rColor)
                Spacer()
                Text("Top 4 / Avg")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.inkMuted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(AppTheme.surface)
            .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)

            ForEach(shown) { stat in
                let aug = appState.staticData.augmentsById[stat.augmentId]
                HStack(spacing: 8) {
                    MetaRemoteIcon(url: aug?.iconURL, size: 28, borderColor: rColor, fallbackText: "AU")
                    VStack(alignment: .leading, spacing: 1) {
                        Text(aug?.name ?? "Augment #\(stat.augmentId)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.inkPrimary)
                            .lineLimit(1)
                        Text(String(format: "%.1f%% 1st · %@G", stat.firstRate * 100.0, stat.play.formatted()))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.inkMuted)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(String(format: "%.1f%%", stat.top4Rate * 100.0))
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(modeAccent)
                        Text(String(format: "#%.2f", stat.avgPlacement))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.cyan)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppTheme.panel)
                .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                .help(aug?.description ?? "")
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func arenaItemsBox(detail: OPGGArenaChampionDetail) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if !detail.prismItems.isEmpty {
                EditorialLabel("Top Prismatic Items", color: AppTheme.arenaMagenta)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                    ForEach(Array(detail.prismItems.enumerated()), id: \.offset) { _, p in
                        VStack(spacing: 4) {
                            MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: p.itemId), size: 42, borderColor: AppTheme.arenaMagenta, fallbackText: "PR")
                            Text(String(format: "%.1f%% Top 4", p.top4Rate * 100.0))
                                .font(.system(size: 11, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(modeAccent)
                            Text(String(format: "Avg #%.2f", p.avgPlace))
                                .font(.system(size: 10))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.inkSecondary)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity)
                        .editorialPanel(background: AppTheme.surface, border: AppTheme.hairline)
                    }
                }
            }

            if !detail.coreItemBuilds.isEmpty {
                EditorialLabel("Core Arena Builds", color: modeAccent)
                ForEach(Array(detail.coreItemBuilds.enumerated()), id: \.offset) { idx, build in
                    HStack(spacing: 10) {
                        Text("#\(idx + 1)")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(AppTheme.inkMuted)
                            .frame(width: 22)
                        HStack(spacing: 8) {
                            ForEach(build.itemIds, id: \.self) { iid in
                                MetaRemoteIcon(url: OPGGMetaService.itemIconURL(itemId: iid), size: 36, borderColor: modeAccent.opacity(0.6), fallbackText: "IT")
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(String(format: "%.1f%% Top 4", build.top4Rate * 100.0))
                                .font(.system(size: 12, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(modeAccent)
                            Text(String(format: "Avg #%.2f · %@G", build.avgPlace, build.play.formatted()))
                                .font(.system(size: 10))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.inkSecondary)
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

    private func arenaSynergiesBox(detail: OPGGArenaChampionDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditorialLabel("Best Arena Duo Synergies", color: AppTheme.cyan)
            if detail.synergies.isEmpty {
                Text("No duo synergy data available.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.inkSecondary)
            } else {
                ForEach(detail.synergies) { syn in
                    let partner = appState.staticData.championsById[syn.partnerChampionId]
                    HStack(spacing: 10) {
                        ChampionAvatarView(champion: partner, size: 32, borderColor: modeAccent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(partner?.name ?? "#\(syn.partnerChampionId)")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Text("\(syn.play.formatted()) duo games")
                                .font(.system(size: 10.5))
                                .foregroundStyle(AppTheme.inkMuted)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(String(format: "%.1f%% Top 4", syn.top4Rate * 100.0))
                                .font(.system(size: 12, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(modeAccent)
                            Text(String(format: "Avg #%.2f", syn.avgPlacement))
                                .font(.system(size: 10))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.cyan)
                        }
                    }
                    .padding(.vertical, 4)
                    .overlay(Rectangle().fill(AppTheme.hairline).frame(height: 1), alignment: .bottom)
                }
            }
        }
        .padding(16)
        .editorialPanel()
    }

    private var arenaAugmentsCodexView: some View {
        let named = appState.staticData.namedArenaAugmentsSorted.filter { aug in
            if let r = augRarityFilter, aug.rarity != r { return false }
            if !augSearch.isEmpty {
                return aug.name.localizedCaseInsensitiveContains(augSearch)
                    || aug.description.localizedCaseInsensitiveContains(augSearch)
            }
            return true
        }

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                EditorialLabel("Arena Augments (\(named.count))", color: modeAccent)
                Spacer()
                HStack(spacing: 0) {
                    ForEach([nil, AugmentRarity.prismatic, .gold, .silver], id: \.self) { r in
                        let sel = augRarityFilter == r
                        Button(r?.rawValue ?? "All") { augRarityFilter = r }
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(sel ? AppTheme.canvas : AppTheme.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(sel ? (r.map { AppTheme.color(for: $0) } ?? modeAccent) : AppTheme.surface)
                            .buttonStyle(.plain)
                    }
                }
                .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.inkMuted).font(.caption)
                    TextField("Search Arena augments...", text: $augSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .frame(width: 170)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .editorialPanel(background: AppTheme.surface, border: AppTheme.hairlineStrong)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12)], spacing: 12) {
                    ForEach(named) { aug in
                        let rColor = AppTheme.color(for: aug.rarity)
                        HStack(alignment: .top, spacing: 10) {
                            MetaRemoteIcon(url: aug.iconURL, size: 38, borderColor: rColor, fallbackText: "AU")
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(aug.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.inkPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    EditorialTag(aug.rarity.rawValue, color: rColor)
                                }
                                if !aug.description.isEmpty {
                                    Text(aug.description)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .editorialPanel()
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
    }
}

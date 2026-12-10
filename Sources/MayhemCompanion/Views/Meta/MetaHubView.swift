import SwiftUI

public struct MetaHubView: View {
    public enum MetaSubTab: String, CaseIterable, Identifiable {
        case champions = "CHAMPIONS"
        case augments = "AUGMENTS"
        public var id: String { rawValue }
    }

    public enum AramMetaVariant: String, CaseIterable, Identifiable {
        case mayhem = "ARAM: MAYHEM"
        case classic = "CLASSIC ARAM"
        public var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modeAccent) private var modeAccent

    @State private var selectedTab: MetaSubTab = .champions
    @State private var variant: AramMetaVariant = .mayhem
    @State private var selectedChampionId: Int? = nil

    // Champions Tier List filters
    @State private var champSearch: String = ""
    @State private var champRoleFilter: String = "ALL"
    @State private var hoveredChampionId: Int? = nil

    // Augments Codex filters
    @State private var augmentRarityFilter: AugmentRarity? = nil
    @State private var augmentSearch: String = ""
    @State private var inspectedAugmentId: Int? = nil

    private let championRoles = ["ALL", "Assassin", "Fighter", "Mage", "Marksman", "Support", "Tank"]

    public init() {}

    private var hasData: Bool {
        !appState.opggMayhemChampions.isEmpty || !appState.opggAramChampions.isEmpty
    }

    public var body: some View {
        VStack(spacing: 0) {
            metaTopToolbar
            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if !hasData {
                emptyOrLoadingState
            } else {
                Group {
                    switch selectedTab {
                    case .champions:
                        if let champId = selectedChampionId {
                            OPGGAramChampionDetailView(
                                championId: champId,
                                isMayhemMode: variant == .mayhem,
                                onBack: {
                                    withAnimation(.easeOut(duration: 0.16)) { selectedChampionId = nil }
                                }
                            )
                        } else {
                            championsTierListView
                        }
                    case .augments:
                        augmentsCodexView
                    }
                }
                .id("\(selectedTab.rawValue)-\(variant.rawValue)-\(selectedChampionId ?? -1)")
                .transition(.opacity)
                .animation(.easeOut(duration: 0.16), value: selectedTab)
                .animation(.easeOut(duration: 0.16), value: variant)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Rectangle().fill(AppTheme.hairline).frame(height: 1)
            HStack(spacing: 8) {
                Text(variant == .mayhem ? "Global ARAM: Mayhem Meta" : "Global Classic ARAM Meta")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.inkMuted)
                Spacer()
                Text("OP.GG Live API & CommunityDragon")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.inkMuted)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 7)
            .background(AppTheme.panel)
        }
        .background(AppTheme.canvas)
        .onAppear {
            applyNavigationRequests()
            if !hasData && !appState.isLoadingOPGGMeta {
                Task { await appState.refreshOPGGMeta(force: false) }
            }
        }
        .onChange(of: appState.requestedMetaSubTab) { _, _ in
            applyNavigationRequests()
        }
        .onChange(of: appState.requestedMetaChampionId) { _, _ in
            applyNavigationRequests()
        }
    }

    private func applyNavigationRequests() {
        if let reqTab = appState.requestedMetaSubTab {
            switch reqTab {
            case "CHAMPIONS": selectedTab = .champions
            case "AUGMENTS": selectedTab = .augments
            default: break
            }
            appState.requestedMetaSubTab = nil
        }
        if let reqChamp = appState.requestedMetaChampionId {
            selectedChampionId = reqChamp
            selectedTab = .champions
            appState.requestedMetaChampionId = nil
        }
    }

    // MARK: - Top Navigation Bar

    private var metaTopToolbar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                subTabStrip
                if selectedTab == .champions {
                    variantStrip
                }
                Spacer(minLength: 8)
                refreshMetaControls
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    subTabStrip
                    if selectedTab == .champions {
                        variantStrip
                    }
                }
                HStack {
                    Spacer()
                    refreshMetaControls
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(AppTheme.panel)
    }

    private var subTabStrip: some View {
        HStack(spacing: 0) {
            ForEach(Array(MetaSubTab.allCases.enumerated()), id: \.element.id) { idx, tab in
                SavilleSegmentButton(
                    tab.rawValue,
                    isSelected: selectedTab == tab,
                    accent: modeAccent,
                    horizontalPadding: 11,
                    verticalPadding: 6
                ) {
                    selectedTab = tab
                    if tab != .champions { selectedChampionId = nil }
                }
                .fixedSize(horizontal: true, vertical: true)
                .overlay(alignment: .trailing) {
                    if idx < MetaSubTab.allCases.count - 1 {
                        Rectangle().fill(AppTheme.hairline).frame(width: 1)
                    }
                }
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var variantStrip: some View {
        HStack(spacing: 0) {
            ForEach(Array(AramMetaVariant.allCases.enumerated()), id: \.element.id) { idx, v in
                SavilleSegmentButton(
                    v.rawValue,
                    isSelected: variant == v,
                    accent: AppTheme.cyan,
                    horizontalPadding: 9,
                    verticalPadding: 6
                ) {
                    variant = v
                }
                .fixedSize(horizontal: true, vertical: true)
                .overlay(alignment: .trailing) {
                    if idx < AramMetaVariant.allCases.count - 1 {
                        Rectangle().fill(AppTheme.hairline).frame(width: 1)
                    }
                }
            }
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private var refreshMetaControls: some View {
        HStack(spacing: 8) {
            if !appState.opggMetaPatch.isEmpty {
                EditorialTag("PATCH \(appState.opggMetaPatch)", color: AppTheme.cyan)
            }
            Button(appState.isLoadingOPGGMeta ? "SYNCING..." : "REFRESH") {
                Task { await appState.refreshOPGGMeta(force: true) }
            }
            .buttonStyle(EditorialOutlineButtonStyle())
            .disabled(appState.isLoadingOPGGMeta)
        }
    }

    private var emptyOrLoadingState: some View {
        VStack(spacing: 14) {
            Spacer()
            if appState.isLoadingOPGGMeta {
                ProgressView()
                    .controlSize(.regular)
                EditorialLabel("LOADING LIVE OP.GG ARAM & MAYHEM META...", color: modeAccent)
            } else {
                EditorialLabel("OP.GG META NOT LOADED", color: AppTheme.crimson)
                Text("Download global OP.GG ARAM: Mayhem & Classic ARAM tier lists, builds, and recommended augments.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                Button("LOAD OP.GG META") {
                    Task { await appState.refreshOPGGMeta(force: true) }
                }
                .buttonStyle(EditorialPrimaryButtonStyle())
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    // MARK: - Sub-Tab 1: Champions Tier List (ARAM: Mayhem | Classic ARAM)

    private struct UnifiedAramRow: Identifiable {
        let championId: Int
        let name: String
        let alias: String
        let roles: [String]
        let tier: Int
        let rank: Int
        let winRate: Double? // 0.0...1.0
        let pickRate: Double?
        let play: Int
        var id: Int { championId }
        var tierLabel: String { OPGGMetaService.tierLabel(for: tier) }
    }

    private var unifiedRows: [UnifiedAramRow] {
        if variant == .mayhem && !appState.opggMayhemChampions.isEmpty {
            return appState.opggMayhemChampions.map { m in
                let local = appState.staticData.championsById[m.championId]
                let classic = appState.opggAramById[m.championId]
                return UnifiedAramRow(
                    championId: m.championId,
                    name: local?.name ?? m.name,
                    alias: local?.alias ?? m.key,
                    roles: local?.roles ?? [],
                    tier: m.tier,
                    rank: m.rank,
                    winRate: classic?.winRate,
                    pickRate: classic?.pickRate,
                    play: classic?.play ?? 0
                )
            }
        } else {
            return appState.opggAramChampions.map { a in
                let local = appState.staticData.championsById[a.championId]
                return UnifiedAramRow(
                    championId: a.championId,
                    name: local?.name ?? "#\(a.championId)",
                    alias: local?.alias ?? "",
                    roles: local?.roles ?? [],
                    tier: a.tier,
                    rank: a.rank,
                    winRate: a.winRate,
                    pickRate: a.pickRate,
                    play: a.play
                )
            }
        }
    }

    private var championsTierListView: some View {
        let filteredChamps = unifiedRows.filter { row in
            let matchesSearch = champSearch.isEmpty
                || row.name.localizedCaseInsensitiveContains(champSearch)
                || row.alias.localizedCaseInsensitiveContains(champSearch)
            let matchesRole = champRoleFilter == "ALL"
                || row.roles.contains(where: { $0.caseInsensitiveCompare(champRoleFilter) == .orderedSame })
            return matchesSearch && matchesRole
        }
        let grouped = Dictionary(grouping: filteredChamps, by: \.tier)
        let tierOrder = [0, 1, 2, 3, 4, 5]

        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(variant == .mayhem ? "ARAM: Mayhem Tier List" : "Classic ARAM Tier List")
                        .font(.system(size: 20, weight: .semibold))
                        .tracking(-0.4)
                        .foregroundStyle(AppTheme.inkPrimary)
                    Text("\(filteredChamps.count) Champions")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(modeAccent)
                    Spacer()
                    searchField(placeholder: "Search champion...", text: $champSearch)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    roleFilterStrip
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(AppTheme.surface)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let localChampId = appState.champSelectSession?.localPlayer?.championId,
                       localChampId > 0,
                       let liveRow = unifiedRows.first(where: { $0.championId == localChampId }) {
                        HStack(spacing: 12) {
                            EditorialTag("LIVE PICK", color: modeAccent, filled: true)
                            Text("CURRENTLY HOLDING \(liveRow.name.uppercased()) (\(liveRow.tierLabel) • #\(liveRow.rank))")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .foregroundStyle(AppTheme.inkPrimary)
                            Spacer()
                            Button("Open Build & Augments") {
                                selectedChampionId = localChampId
                            }
                            .buttonStyle(EditorialPrimaryButtonStyle())
                        }
                        .padding(12)
                        .background(modeAccent.opacity(0.08))
                        .overlay(Rectangle().strokeBorder(modeAccent, lineWidth: 1))
                    }

                    ForEach(tierOrder, id: \.self) { tier in
                        if let list = grouped[tier], !list.isEmpty {
                            let tierColor = AppTheme.color(forOPGGTier: tier, accent: modeAccent)
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    EditorialTag(OPGGMetaService.tierLabel(for: tier), color: tierColor, filled: tier == 0)
                                    Text("\(list.count) CHAMPIONS")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundStyle(AppTheme.inkSecondary)
                                    Rectangle().fill(AppTheme.hairline).frame(height: 1)
                                }

                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 175, maximum: 235), spacing: 10)], spacing: 10) {
                                    ForEach(list) { row in
                                        championTierCard(row, tierColor: tierColor)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(18)
            }
        }
    }

    private var roleFilterStrip: some View {
        HStack(spacing: 4) {
            ForEach(championRoles, id: \.self) { role in
                let active = champRoleFilter == role
                Button {
                    champRoleFilter = role
                } label: {
                    Text(role)
                        .font(.system(size: 11, weight: active ? .bold : .medium))
                        .foregroundStyle(active ? AppTheme.canvas : AppTheme.inkSecondary)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 4.5)
                        .background(active ? AppTheme.inkPrimary : AppTheme.panel)
                        .overlay(Rectangle().strokeBorder(active ? AppTheme.inkPrimary : AppTheme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func championTierCard(_ row: UnifiedAramRow, tierColor: Color) -> some View {
        let localSummary = appState.staticData.championsById[row.championId]
        let wrPct = (row.winRate ?? 0.5) * 100.0
        let wrColor = wrPct >= 51.5 ? modeAccent : (wrPct < 48.0 ? AppTheme.crimson : AppTheme.inkPrimary)
        let isLiveHeld = appState.champSelectSession?.localPlayer?.championId == row.championId
        let isHovered = hoveredChampionId == row.championId
        let isDecoded = isHovered || isLiveHeld

        return Button {
            selectedChampionId = row.championId
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    ChampionAvatarView(
                        champion: localSummary ?? ChampionSummary(id: row.championId, name: row.name, alias: row.alias, squarePortraitPath: nil, roles: row.roles),
                        size: 42,
                        borderColor: isDecoded ? AppTheme.inkPrimary : tierColor.opacity(0.65)
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(AppTheme.inkPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        HStack(spacing: 6) {
                            Text("#\(row.rank)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(tierColor)
                            if row.winRate != nil {
                                Text(String(format: "%.1f%%", wrPct))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(wrColor)
                            }
                            if row.play > 0 {
                                Text(formatCompactGames(row.play))
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(AppTheme.inkMuted)
                            }
                        }
                        HStack(spacing: 6) {
                            if let firstTag = row.roles.first {
                                Text(firstTag)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(AppTheme.inkMuted)
                            }
                            Spacer(minLength: 2)
                        }
                    }
                    Spacer(minLength: 0)
                }

                if let wr = row.winRate {
                    SavilleSignalReadout(
                        fraction: min(max((wr - 0.42) / 0.16, 0.08), 1.0),
                        segments: 10,
                        activeColor: wrColor,
                        cellHeight: 3
                    )
                    .help(String(format: "Win Rate Signal Meter: %.1f%% (1 cell = 42%%, 5 cells = 50%%, 10 cells = 58%%+)", wr * 100.0))
                }
            }
            .padding(10)
            .background(isDecoded ? AppTheme.surfaceHover : AppTheme.panel)
            .overlay(Rectangle().strokeBorder(isDecoded ? AppTheme.inkPrimary.opacity(0.85) : AppTheme.hairline, lineWidth: 1))
            .reactBitsSpotlight(color: modeAccent, radius: 110)
            .reactBitsChromaGrid()
            .skiperBracketFocus(accent: modeAccent, cornerLength: 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredChampionId = hovering ? row.championId : (hoveredChampionId == row.championId ? nil : hoveredChampionId)
        }
    }

    // MARK: - Sub-Tab 2: Augments Codex (CommunityDragon + Your Personal Mayhem Stats)

    private var augmentsCodexView: some View {
        let personalByAug = Dictionary(
            uniqueKeysWithValues: MatchArchiveService.aggregateByAugment(
                appState.archiveStore.matches.filter(\.isMayhem)
            ).map { ($0.augmentId, $0) }
        )

        let filtered = appState.staticData.namedArenaAugmentsSorted.filter { aug in
            if let r = augmentRarityFilter, aug.rarity != r { return false }
            if !augmentSearch.isEmpty {
                return aug.name.localizedCaseInsensitiveContains(augmentSearch)
                    || aug.description.localizedCaseInsensitiveContains(augmentSearch)
            }
            return true
        }.sorted { lhs, rhs in
            let lg = personalByAug[lhs.id]?.games ?? 0
            let rg = personalByAug[rhs.id]?.games ?? 0
            if lg != rg { return lg > rg }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                EditorialLabel("MAYHEM AUGMENTS CODEX (\(filtered.count))", color: modeAccent)
                rarityFilterStrip
                Spacer()
                searchField(placeholder: "SEARCH AUGMENTS...", text: $augmentSearch)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(AppTheme.surface)

            Rectangle().fill(AppTheme.hairline).frame(height: 1)

            if let selId = inspectedAugmentId, let aug = appState.staticData.augmentsById[selId] {
                let rColor = AppTheme.color(for: aug.rarity)
                let pStat = personalByAug[selId]
                HStack(alignment: .top, spacing: 12) {
                    MetaRemoteIcon(url: aug.iconURL, size: 44, borderColor: rColor, fallbackText: "AU")
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(aug.name.uppercased())
                                .font(.system(size: 14, weight: .black))
                                .foregroundStyle(AppTheme.inkPrimary)
                            EditorialTag(aug.rarity.rawValue, color: rColor)
                            if let pStat {
                                EditorialMetricPill(
                                    label: "YOUR WR",
                                    value: String(format: "%.0f%% (%dG)", pStat.winRate, pStat.games),
                                    valueColor: pStat.winRate >= 50 ? modeAccent : AppTheme.crimson
                                )
                            }
                        }
                        Text(aug.description.isEmpty ? "No description available." : aug.description)
                            .font(.system(size: 11.5))
                            .foregroundStyle(AppTheme.inkSecondary)
                    }
                    Spacer()
                    Button {
                        inspectedAugmentId = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(EditorialOutlineButtonStyle())
                    .accessibilityLabel("Close Augment Details")
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(AppTheme.panel)
                Rectangle().fill(AppTheme.hairline).frame(height: 1)
            }

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250, maximum: 340), spacing: 10)], spacing: 10) {
                    ForEach(filtered.prefix(160)) { aug in
                        let rColor = AppTheme.color(for: aug.rarity)
                        let pStat = personalByAug[aug.id]
                        let isSel = inspectedAugmentId == aug.id
                        Button {
                            inspectedAugmentId = isSel ? nil : aug.id
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                MetaRemoteIcon(url: aug.iconURL, size: 36, borderColor: rColor, fallbackText: "AU")
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(aug.name)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(AppTheme.inkPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        EditorialTag(aug.rarity.rawValue, color: rColor)
                                    }
                                    if !aug.description.isEmpty {
                                        Text(aug.description)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(AppTheme.inkSecondary)
                                            .lineLimit(2)
                                    }
                                    if let pStat {
                                        Text(String(format: "Your record: %.0f%% WR (%dG)", pStat.winRate, pStat.games))
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundStyle(pStat.winRate >= 50 ? modeAccent : AppTheme.crimson)
                                    }
                                }
                            }
                            .padding(10)
                            .background(isSel ? rColor.opacity(0.12) : AppTheme.panel)
                            .overlay(Rectangle().strokeBorder(isSel ? rColor : AppTheme.hairline, lineWidth: isSel ? 1.5 : 1))
                            .aceternityCanvasReveal(color: rColor)
                            .reactBitsPixelCard(color: rColor, active: aug.rarity != .silver)
                            .infernoPrismaticShimmer(active: aug.rarity == .prismatic && isSel)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(18)
            }
        }
    }

    private var rarityFilterStrip: some View {
        HStack(spacing: 0) {
            rarityFilterButton(rarity: nil, title: "ALL")
            rarityFilterButton(rarity: .prismatic, title: "PRISMATIC")
            rarityFilterButton(rarity: .gold, title: "GOLD")
            rarityFilterButton(rarity: .silver, title: "SILVER")
        }
        .overlay(Rectangle().strokeBorder(AppTheme.hairlineStrong, lineWidth: 1))
    }

    private func rarityFilterButton(rarity: AugmentRarity?, title: String) -> some View {
        let active = augmentRarityFilter == rarity
        let accent = rarity.map { AppTheme.color(for: $0) } ?? modeAccent
        return Button {
            augmentRarityFilter = rarity
        } label: {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(active ? AppTheme.canvas : (rarity.map { AppTheme.color(for: $0) } ?? AppTheme.inkSecondary))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(active ? accent : AppTheme.panel)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private func searchField(placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.caption2)
                .foregroundStyle(AppTheme.inkMuted)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
            if !text.wrappedValue.isEmpty {
                Button {
                    text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(AppTheme.inkMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: 210)
        .background(AppTheme.panel)
        .overlay(Rectangle().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func formatCompactGames(_ games: Int) -> String {
        if games >= 1000 {
            return String(format: "%.1fk", Double(games) / 1000.0)
        }
        return "\(games)"
    }
}

// MARK: - Shared Memory-Cached Remote Icon Component (Items, Spells, Augments)

public struct MetaRemoteIcon: View {
    let url: URL?
    let size: CGFloat
    let borderColor: Color
    let fallbackText: String

    public init(url: URL?, size: CGFloat = 36, borderColor: Color = AppTheme.hairlineStrong, fallbackText: String = "?") {
        self.url = url
        self.size = size
        self.borderColor = borderColor
        self.fallbackText = fallbackText
    }

    public var body: some View {
        CachedRemoteImage(url: url) {
            placeholder
        }
        .frame(width: size, height: size)
        .background(AppTheme.surface)
        .clipped()
        .overlay(
            Rectangle()
                .strokeBorder(borderColor, lineWidth: 1)
        )
    }

    private var placeholder: some View {
        ZStack {
            AppTheme.surface
            Text(String(fallbackText.prefix(2)).uppercased())
                .font(.system(size: max(size * 0.28, 8), weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
        }
    }
}

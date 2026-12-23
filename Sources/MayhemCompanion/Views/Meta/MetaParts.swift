import SwiftUI

// MARK: - The page

/// A meta page: its tabs on top, one page at a time below.
struct MetaPages<Tab: Hashable, Filters: View, Page: View>: View {
    let tabs: [Tab]
    @Binding var tab: Tab
    let title: (Tab) -> String
    /// Changes with every page, also when a champion opens inside the same tab.
    let key: String
    @ViewBuilder let filters: () -> Filters
    @ViewBuilder let page: () -> Page

    var body: some View {
        TabPages(scope: "meta", tabs: tabs, tab: $tab, title: title, key: key, filters: filters, extra: { MetaRefresh() }, page: page)
    }
}

/// The patch the figures belong to, and a button that asks for newer ones.
struct MetaRefresh: View {
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(spacing: 10) {
            if !app.opggMetaPatch.isEmpty { Text("Patch \(app.opggMetaPatch)").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary) }
            if app.isLoadingOPGGMeta { SkinSpinner(size: 24).frame(width: 28, height: 28) } else { SkinIconButton(.refresh, "Get the latest figures from OP.GG") { Task { await app.refreshOPGGMeta(force: true) } } }
        }
        .fixedSize()
    }
}

/// Before the figures are here.
struct MetaMissing: View {
    @Environment(AppState.self) private var app

    var body: some View {
        EmptyStage(app.isLoadingOPGGMeta ? "Asking OP.GG" : "The tier list is not here yet", message: app.isLoadingOPGGMeta ? "The current patch will be here in a moment." : "Prismatic reads win rates, builds and augments from OP.GG.") {
            if app.isLoadingOPGGMeta { SkinSpinner(size: 34) } else { Button("Load the tier list") { Task { await app.refreshOPGGMeta(force: true) } }.buttonStyle(EditorialPrimaryButtonStyle()) }
        }
        .frame(maxHeight: .infinity)
    }
}

// MARK: - The tier list

/// A champion's standing on the patch.
struct MetaPick: Identifiable {
    let id: String
    let championId: Int
    let tier, rank: Int
    /// Per cent.
    var rate: Double?
    var rateNote = "won"
    var good = 50.0
    var note = ""
    /// A word or two for the small portraits.
    var role = ""

    @MainActor var color: Color { rate.map { $0 >= good ? AppTheme.win : AppTheme.loss } ?? AppTheme.inkPrimary }
    var rateText: String { rate.map { String(format: "%.1f%%", $0) } ?? "" }

    static func title(tier: Int) -> String { tier == 0 ? "Overpowered" : "Tier \(min(tier, 5))" }
}

/// The best picks as large cards.
struct TierWall: View {
    let title: String
    let picks: [MetaPick]
    let open: (MetaPick) -> Void
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                SkinCrest(height: 1 - Double(picks.first?.tier ?? 1) / 5, color: AppTheme.color(forOPGGTier: picks.first?.tier ?? 1), size: 40)
                SkinHeading(title, size: 22, hasStar: false)
                Text("\(picks.count) \(picks.count == 1 ? "champion" : "champions")").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary)
            }
            ChampWall(width: 158) {
                ForEach(Array(picks.enumerated()), id: \.element.id) { i, pick in
                    ChampCard(
                        champion: app.staticData.championsById[pick.championId], top: pick.rate == nil ? AppTheme.place(pick.rank) : "\(pick.rateText) \(pick.rateNote)", name: app.championName(pick.championId), note: pick.note,
                        color: pick.color, isLit: i == 0 || app.champSelectSession?.localPlayer?.championId == pick.championId, seed: pick.championId
                    ) { open(pick) }
                }
            }
        }
    }
}

/// One tier with everybody in it, on a single sheet.
struct TierShelf: View {
    let tier: Int
    let picks: [MetaPick]
    let open: (MetaPick) -> Void
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        let isWide = pageWidth > 860, crest = SkinCrest(height: 1 - Double(tier) / 5, color: AppTheme.color(forOPGGTier: tier), size: isWide ? 66 : 38)
        Group {
            if isWide {
                HStack(alignment: .top, spacing: 0) {
                    VStack(spacing: 5) {
                        crest
                        SkinHeading(MetaPick.title(tier: tier), size: 18, hasStar: false)
                        Text("\(picks.count) of them").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                    }
                    .frame(width: 126)
                    .padding(.vertical, 18)
                    SkinRule(axis: .vertical).padding(.vertical, 12)
                    cells.padding(12)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        crest
                        SkinHeading(MetaPick.title(tier: tier), size: 18, hasStar: false)
                        Spacer(minLength: 0)
                        Text("\(picks.count) of them").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                    }
                    SkinRule()
                    cells
                }
                .padding(14)
            }
        }
        .skinPlate(AppTheme.panel, isLong: true)
    }

    private var cells: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 6)], alignment: .leading, spacing: 4) {
            ForEach(picks) { pick in
                FaceCell(champion: app.staticData.championsById[pick.championId], name: app.championName(pick.championId), value: pick.rateText.isEmpty ? AppTheme.place(pick.rank) : pick.rateText, note: pick.role, color: pick.color, isLit: app.champSelectSession?.localPlayer?.championId == pick.championId) { open(pick) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A champion on a sheet that holds many: portrait, name and one figure, without a frame of its own.
struct FaceCell: View {
    let champion: ChampionSummary?
    let name: String
    let value: String
    var note = ""
    var color: Color = AppTheme.inkPrimary
    var isLit = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ChampionAvatarView(champion: champion, size: 46, borderColor: isLit ? AppTheme.accent : nil)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(AppTheme.title(16.5)).foregroundStyle(isLit || isHovered ? AppTheme.accent : AppTheme.inkPrimary).minimumScaleFactor(0.7)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(value).font(AppTheme.font(14.5, .semibold)).foregroundStyle(color).fixedSize()
                        if !note.isEmpty { Text(note).font(AppTheme.font(12.5)).foregroundStyle(AppTheme.inkSecondary).minimumScaleFactor(0.6) }
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
    }
}

/// Champions on one sheet with a title: opponents, partners.
struct FaceShelf: View {
    struct Face: Identifiable {
        let id: Int
        let value: String
        var note = ""
        var color: Color = AppTheme.inkPrimary
    }

    let title: String
    var hint = ""
    let faces: [Face]
    /// Opens the champion's build when nothing else is asked for.
    var open: ((Int) -> Void)?
    @Environment(AppState.self) private var app

    var body: some View {
        if !faces.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    SkinHeading(title, size: 17)
                    if !hint.isEmpty { Text(hint).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary) }
                }
                if faces.count > 24 { LazyVGrid(columns: [GridItem(.adaptive(minimum: 172), spacing: 6)], alignment: .leading, spacing: 6) { cells } } else { EvenGrid(minimum: 172, spacing: 6) { cells } }
            }
            .padding(16)
            .skinPlate(AppTheme.panel, isLong: faces.count > 24)
        }
    }

    private var cells: some View {
        ForEach(faces) { face in
            FaceCell(champion: app.staticData.championsById[face.id], name: app.championName(face.id), value: face.value, note: face.note, color: face.color) { if let open { open(face.id) } else { app.openMetaChampionDetail(face.id) } }
        }
    }
}

/// A figure on a banner: the number large, what it means below.
/// The figures of a banner side by side, closer together in a narrow window.
struct BannerFigures<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.pageWidth) private var pageWidth
    var body: some View { FlowRow(spacing: pageWidth < 860 ? 15 : 26, lineSpacing: 8) { content() } }
}

struct BannerFigure: View {
    let value, note: String
    let color: Color

    init(_ value: String, _ note: String, _ color: Color = AppTheme.inkPrimary) {
        self.value = value
        self.note = note
        self.color = color
    }

    var body: some View {
        VStack(alignment: .leading, spacing: -1) {
            Figure(value, size: 27, color: color)
            Text(note).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Augments

/// An augment as the game offers it: a tall card with the icon on top.
struct AugmentCard: View {
    let augment: MayhemAugment?
    var name = ""
    var iconURL: URL?
    /// A short word above the icon, such as the tier.
    var badge = ""
    var figure = ""
    var figureNote = ""
    var color: Color = AppTheme.inkPrimary
    var isLit = false
    @State private var isHovered = false

    var body: some View {
        let title = augment?.title ?? name
        VStack(spacing: 9) {
            Text(badge.isEmpty ? (augment?.rarity.rawValue ?? "Augment") : badge).font(AppTheme.font(13.5, .semibold)).foregroundStyle(augment.map { AppTheme.color(for: $0.rarity) } ?? AppTheme.inkSecondary)
            SkinBadge(url: iconURL ?? augment?.iconURL, size: 84, color: SkinBadgeColor.fill(augment?.rarity))
            Text(title.isEmpty ? "Unknown augment" : title).font(AppTheme.title(21)).foregroundStyle(isHovered ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.7).padding(.top, 2)
            SkinRule().padding(.horizontal, 12)
            Text(augment?.description ?? "").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineLimit(6)
            Spacer(minLength: 0)
            if !figure.isEmpty {
                VStack(spacing: 0) {
                    Text(figure).font(AppTheme.number(24)).foregroundStyle(color)
                    Text(figureNote).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                }
                .lineLimit(1)
            }
        }
        .multilineTextAlignment(.center)
        .padding(EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18))
        .frame(maxWidth: .infinity, minHeight: 296, maxHeight: .infinity)
        .skinPlate(AppTheme.panel, isLit ? AppTheme.accent : .clear)
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .help(augment?.description ?? "")
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Builds

/// One way to build a champion.
struct BuildLine: Identifiable {
    let id: Int
    let items: [Int]
    var value = ""
    var note = ""
    var color: Color = AppTheme.inkPrimary
}

/// A small picture with a figure below it.
struct BuildPiece: Identifiable {
    let id: Int
    let url: URL?
    var value = ""
    var color: Color = AppTheme.inkSecondary
}

/// Everything a champion buys: whole builds, boots, spells and what comes later.
struct BuildSheet: View {
    var title = "What to build"
    let lines: [BuildLine]
    var boots: [BuildPiece] = []
    var spells: [Int] = []
    var spellNote = ""
    var later: [BuildPiece] = []
    var laterTitle = "Later in the game"
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        let hasSide = !boots.isEmpty || !spells.isEmpty
        VStack(alignment: .leading, spacing: 14) {
            if pageWidth > 860, hasSide {
                HStack(alignment: .top, spacing: 24) {
                    builds
                    SkinRule(axis: .vertical)
                    side.frame(width: 236, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                builds
                if hasSide {
                    SkinRule()
                    side
                }
            }
            if !later.isEmpty {
                SkinRule()
                pieces(laterTitle, later, 42)
            }
        }
        .padding(18)
        .skinPlate(AppTheme.panel)
    }

    private var builds: some View {
        VStack(alignment: .leading, spacing: 11) {
            SkinHeading(title, size: 17)
            ForEach(Array(lines.enumerated()), id: \.element.id) { i, line in
                HStack(spacing: 10) {
                    Text(AppTheme.place(i + 1)).font(AppTheme.number(19)).foregroundStyle(i == 0 ? AppTheme.accent : AppTheme.inkSecondary).frame(width: 26, alignment: .trailing)
                    ForEach(Array(line.items.enumerated()), id: \.offset) { n, item in
                        if n > 0 { SkinGlyph(.right, size: 9).foregroundStyle(AppTheme.inkSecondary) }
                        SkinBadge(url: OPGGMetaService.itemIconURL(itemId: item), size: i == 0 ? 54 : 44, isLineArt: false)
                    }
                    Spacer(minLength: 8)
                    if !line.value.isEmpty {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(line.value).font(AppTheme.font(17, .semibold)).foregroundStyle(line.color)
                            Text(line.note).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                        }
                        .lineLimit(1)
                    }
                }
                if i < lines.count - 1 { SkinRule() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var side: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !boots.isEmpty { pieces("Boots", boots, 44) }
            if !spells.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    SkinHeading("Summoner spells")
                    HStack(spacing: 10) {
                        ForEach(spells, id: \.self) { SkinBadge(url: OPGGMetaService.spellIconURL(spellId: $0), size: 44, isLineArt: false) }
                        Text(spellNote).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(2)
                    }
                }
            }
        }
    }

    private func pieces(_ title: String, _ list: [BuildPiece], _ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            SkinHeading(title)
            FlowRow(spacing: 13, lineSpacing: 9) {
                ForEach(list) { piece in
                    VStack(spacing: 4) {
                        SkinBadge(url: piece.url, size: size, isLineArt: false)
                        if !piece.value.isEmpty { Text(piece.value).font(AppTheme.font(13, .semibold)).foregroundStyle(piece.color).fixedSize() }
                    }
                }
            }
        }
    }
}

// MARK: - Win rates over time

/// How a champion did over the last patches and by length of the game.
struct WinCharts: View {
    let trends: [OPGGPatchTrend]
    let lengths: [OPGGGameLengthWR]

    var body: some View {
        if !trends.isEmpty || !lengths.isEmpty {
            EvenGrid(minimum: 380, spacing: 18) {
                if !trends.isEmpty {
                    let change = ((trends.last?.winRate ?? 0) - (trends.first?.winRate ?? 0)) * 100
                    sheet("Patch by patch", trends.count > 1 ? String(format: "%@ %.1f points since %@", change >= 0 ? "Up" : "Down", abs(change), trends.first?.patch ?? "") : "") {
                        ColumnChart(bars: bars(trends.map { ($0.patch, $0.patch, $0.winRate * 100) }), joins: true)
                    }
                }
                if !lengths.isEmpty {
                    sheet("Length of the game", "") { ColumnChart(bars: bars(lengths.map { ("\($0.minMinute)", Self.label($0.minMinute), $0.winRate * 100) })) }
                }
            }
        }
    }

    private static func label(_ minute: Int) -> String {
        switch minute {
        case 0: "Under 25 min"
        case 25, 30, 35: "\(minute) to \(minute + 5)"
        default: "Over \(minute)"
        }
    }

    private func bars(_ list: [(id: String, label: String, rate: Double)]) -> [ColumnChart.Bar] {
        let peak = list.max { $0.rate < $1.rate }?.id
        return list.map { ColumnChart.Bar(id: $0.id, label: $0.label, value: $0.rate, text: String(format: "%.1f%%", $0.rate), color: $0.rate >= 50 ? AppTheme.win : AppTheme.loss, isPeak: $0.id == peak) }
    }

    private func sheet(_ title: String, _ note: String, @ViewBuilder chart: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                SkinHeading(title, size: 17)
                Spacer(minLength: 6)
                Text(note).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
            }
            chart()
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .skinPlate(AppTheme.panel)
    }
}

/// While the details of a champion are on their way, or when they did not arrive.
struct MetaWaiting: View {
    let name: String
    let isLoading: Bool
    let retry: () -> Void

    var body: some View {
        HStack(spacing: 13) {
            if isLoading {
                SkinSpinner(size: 30)
                Text("Asking OP.GG how \(name) is played").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary)
            } else {
                Text("OP.GG did not answer.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary)
                Button("Try again", action: retry).buttonStyle(EditorialOutlineButtonStyle())
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .skinPlate(AppTheme.panel)
    }
}

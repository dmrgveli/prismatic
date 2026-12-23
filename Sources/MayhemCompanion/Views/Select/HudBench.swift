import SwiftUI

/// During champ select the console holds the bench: every champion you could take is a slot, and the tooltip over it is where you take it.
struct HudBench: View {
    let session: ChampSelectSession
    let isHub: Bool
    @Binding var showsSearch: Bool
    @AppStorage(ChampSelectView.BenchSortMode.storageKey) private var order: ChampSelectView.BenchSortMode = .best
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth
    /// The slot the pointer was on last. Nothing pointed at means the best one.
    @State private var pointed: Int?

    static let height: CGFloat = 146
    /// How far the tooltip reaches above the console.
    static let tip: CGFloat = 196

    var body: some View {
        let facts = SelectFacts.make(app, session, order: order)
        ViewThatFits(in: .horizontal) {
            row(facts, 60)
            row(facts, 52)
            row(facts, 45)
            row(facts, 38)
            row(facts, 30)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height, alignment: .bottom)
        .overlay(alignment: .bottomTrailing) { HudMinimap(side: HudMinimap.side(isHub, pageWidth)).fixedSize().padding(.trailing, 12).padding(.bottom, 10) }
        .background { HudConsoleShade() }
        .environment(\.colorScheme, .dark)
        .environment(\.skinDepth, 1)
        .onChange(of: facts.options.map(\.id)) { pointed = nil }
    }

    private func row(_ facts: SelectFacts, _ side: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            Spacer(minLength: 12)
            HStack(alignment: .bottom, spacing: 14) {
                portrait(facts)
                VStack(alignment: .leading, spacing: 5) {
                    bench(facts, side)
                    if let held = facts.held {
                        HudBar(share: held.pick.games > 0 ? held.pick.winRate / 100 : 0, color: AppTheme.ally, ticks: 20, text: held.pick.games > 0 ? "\(held.pick.wins) / \(held.pick.games) won with \(app.championName(held.id))" : "Your first game with \(app.championName(held.id))")
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                pages
            }
            .padding(EdgeInsets(top: 14, leading: 12, bottom: 9, trailing: 14))
            .background { HudConsolePlate(itemsWidth: 82) }
            .fixedSize()
            Spacer(minLength: 12)
            Color.clear.frame(width: (isHub ? HudMinimap.side(true, pageWidth) : 158) + 20, height: 1)
        }
    }

    private func portrait(_ facts: SelectFacts) -> some View {
        HudPortrait(champion: facts.held.flatMap { app.staticData.championsById[$0.id] }, isDown: false, badge: facts.held?.value ?? "Pick")
    }

    private func bench(_ facts: SelectFacts, _ side: CGFloat) -> some View {
        let options = facts.options, gap: CGFloat = side < 40 ? 6 : 9, shown = options.firstIndex { $0.id == (pointed ?? facts.lead?.id ?? 0) }
        return HStack(alignment: .top, spacing: gap) {
            if options.isEmpty {
                Text("Cards your team passes over land here.").font(AppTheme.font(14, .semibold)).foregroundStyle(AppTheme.inkSecondary).frame(width: 330, height: side + 24)
            }
            ForEach(Array(options.enumerated()), id: \.element.id) { i, option in
                VStack(spacing: 1) {
                    HudSlot(url: app.staticData.championsById[option.id]?.iconURL, glyph: .question, name: "\(facts.canSwap ? "Take" : "Open") \(app.championName(option.id)), \(option.value), \(option.note)", key: i < 10 ? "\((i + 1) % 10)" : "", size: side, isOn: option.id == facts.best?.id) {
                        if facts.canSwap { Task { await app.benchSwap(championId: option.id) } } else { app.openMetaChampionDetail(option.id) }
                    }
                    .saturation(option.isStrong ? 1 : 0.35)
                    .overlay(alignment: .top) { if option.id == facts.best?.id { LevelUp().frame(width: 30, height: 30).offset(y: -27) } }
                    .onHover { inside in if inside { withAnimation(AppSkin.inGame.touch) { pointed = option.id } } }
                    .disabled(facts.canSwap && app.swapInFlightChampionId != nil)
                    if side > 40 { Text(app.championName(option.id)).font(AppTheme.font(11.5, .semibold)).foregroundStyle(option.id == facts.best?.id ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.6) }
                    Text(option.value).font(AppTheme.label(side > 40 ? 13.5 : 11.5)).foregroundStyle(option.pick.games == 0 ? AppTheme.inkSecondary : (option.isStrong ? AppTheme.ally : AppTheme.loss)).lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(width: side)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(AppSkin.inGame.arrive, value: options.map(\.id))
        .overlay(alignment: .topLeading) {
            if isHub || pointed != nil, let shown {
                let width: CGFloat = 392, slot = CGFloat(shown) * (side + gap) + side / 2, total = CGFloat(options.count) * (side + gap) - gap
                let left = min(max(slot - 73, -56), max(-56, total - width + 70))
                HudTip(facts: facts, option: options[shown], pointer: slot - left)
                    .frame(width: width)
                    .fixedSize(horizontal: false, vertical: true)
                    // No height of its own, so it stands on the slots and reaches up over the world.
                    .frame(height: 0, alignment: .bottom)
                    .offset(x: left, y: -36)
                    .transition(.opacity)
            }
        }
    }

    /// The pages keep their keys while the bench is up.
    private var pages: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(27), spacing: 7), count: 2), spacing: 4) {
            ForEach(HudKeys.pages, id: \.key) { page in
                HudSlot(url: nil, glyph: page.glyph, name: AppTheme.sentenceCase(page.section.rawValue), key: page.key.uppercased(), size: 25, isOn: app.isOpen(page.section)) { app.open(page.section) }
                    .help(AppTheme.sentenceCase(page.section.rawValue))
            }
            HudSlot(url: nil, glyph: .search, name: "Search", key: "⌘K", size: 25, isOn: false) { showsSearch = true }.help("Search (⌘K)")
        }
        .frame(width: 62)
    }
}

/// The gold arrow over an ability that can be improved.
private struct LevelUp: View {
    var body: some View {
        SkinClock(fps: 24) { t in
            let glow = 0.5 + 0.5 * sin(t * 4)
            Canvas { context, size in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 3), roof = SkinPath.polyline([r.at(0.5, 0), r.at(1, 0.42), r.at(1, 1), r.at(0, 1), r.at(0, 0.42)], closed: true)
                context.stroke(roof, HudCraft.key, 5)
                context.fill(roof, Color(hex: 0xC98F1E))
                context.fill(roof, Color(hex: 0xFFE9A0, alpha: 0.45 * glow))
                context.stroke(roof, with: HudCraft.bronze(r, lit: true), lineWidth: 2)
                var plus = SkinPath.line(r.at(0.5, 0.30), r.at(0.5, 0.86))
                plus.addPath(SkinPath.line(r.at(0.20, 0.58), r.at(0.80, 0.58)))
                context.stroke(plus, Color(hex: 0xFFF6D8), 3.6)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The tooltip of a slot, with the button in it.
private struct HudTip: View {
    let facts: SelectFacts
    let option: SelectFacts.Option
    let pointer: CGFloat
    @Environment(AppState.self) private var app

    private var lines: String {
        var parts: [String] = []
        if let fix = option.fix { parts.append("\(fix).") }
        if let rank = option.pick.swapRank { parts.append("Number \(rank) in your auto-swap.") }
        if let tier = option.tier { parts.append("\(tier) on this patch.") }
        if option.isTitle { parts.append("Counts for \(app.targetTitleName).") }
        if !facts.canSwap {
            parts.append(option.id == facts.options.first?.id ? "Your best pick on this map that nobody has taken." : "Another good pick of yours on this map.")
            if let rate = option.metaRate { parts.append(String(format: "Everybody else wins %.1f%%.", rate)) }
        }
        if facts.canSwap, let held = facts.held, option.id != held.id { parts.append(held.pick.games > 0 ? "\(app.championName(held.id)), at \(held.value), goes back to the bench." : "\(app.championName(held.id)) goes back to the bench.") }
        if facts.canSwap, facts.isAutoSwapOn { parts.append(facts.isPaused ? "Auto-swap stays paused after your own swap." : "Auto-swap is on.") }
        return parts.joined(separator: " ")
    }

    var body: some View {
        let isSwapping = app.swapInFlightChampionId != nil && facts.canSwap, name = app.championName(option.id)
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 13) {
                ChampionAvatarView(champion: app.staticData.championsById[option.id], size: 56, borderColor: AppTheme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(name).foregroundStyle(Color(hex: 0xFFE9B0)).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 8)
                        Text(option.value).foregroundStyle(option.pick.games == 0 ? AppTheme.inkPrimary : (option.isStrong ? AppTheme.ally : AppTheme.loss)).fixedSize()
                    }
                    .font(AppTheme.title(27))
                    Text(option.pick.games == 0 ? "Never played, \(option.metaRate == nil ? "no record yet" : "average on this patch")" : "\(option.pick.wins) of \(option.pick.games) won\(option.pick.pentaLine.map { ", \($0)" } ?? "")").font(AppTheme.font(15.5, .semibold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1)
                }
            }
            SkinRule()
            Text(lines).font(AppTheme.font(14)).foregroundStyle(AppTheme.inkPrimary).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Button(isSwapping ? "Swapping" : (facts.canSwap ? (option.isCard ? "Take \(name)" : "Swap for \(name)") : "Open \(name)")) {
                    if facts.canSwap { Task { await app.benchSwap(championId: option.id) } } else { app.openMetaChampionDetail(option.id) }
                }
                .buttonStyle(EditorialPrimaryButtonStyle())
                .controlSize(.large)
                .disabled(isSwapping)
                KeepButton(facts: facts)
            }
        }
        .padding(15)
        .background {
            Canvas { context, size in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 14, dy: 14), foot = r.maxY - 14, x = r.minX + pointer
                let path = SkinPath.polyline([
                    CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: foot), CGPoint(x: min(x + 17, r.maxX - 2), y: foot),
                    CGPoint(x: x, y: r.maxY), CGPoint(x: max(x - 17, r.minX + 2), y: foot), CGPoint(x: r.minX, y: foot)
                ], closed: true)
                HudCraft.frame(context, path, r, metal: 3, seed: 7)
            }
            .padding(EdgeInsets(top: -14, leading: -14, bottom: -28, trailing: -14))
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
    }
}

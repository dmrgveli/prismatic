import SwiftUI

private struct NoticeHeightKey: EnvironmentKey { static let defaultValue: CGFloat = 0 }

extension EnvironmentValues {
    /// How much room the notices under the top strip take, so that the world behind them can still reach the edge of the window.
    var noticeHeight: CGFloat {
        get { self[NoticeHeightKey.self] }
        set { self[NoticeHeightKey.self] = newValue }
    }
}

// MARK: - Console

/// The bottom of the match screen: portrait, ability slots that open the pages, the record as health and mana,
/// the swap order as items, and the minimap that changes the map.
struct HudConsole: View {
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth
    @Binding var showsSearch: Bool
    let isHub: Bool
    @State private var abilities: [URL]

    static let height: CGFloat = 122

    init(showsSearch: Binding<Bool>, isHub: Bool, abilities: [URL] = []) {
        _showsSearch = showsSearch
        self.isHub = isHub
        _abilities = State(initialValue: abilities)
    }

    /// Whose portrait and abilities the console carries: the champion being played, or the last one.
    private func holder(_ facts: HubFacts) -> Int {
        if let id = app.champSelectSession?.localPlayer?.championId, id > 0 { return id }
        if let id = app.liveGameSession?.localChampionId, id > 0 { return id }
        return facts.last?.game.championId ?? facts.next?.id ?? 0
    }

    var body: some View {
        if let session = app.champSelectSession {
            HudBench(session: session, isHub: isHub, showsSearch: $showsSearch).transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            console.transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var console: some View {
        let facts = HubFactsStore.shared.facts(app), holder = holder(facts)
        return ViewThatFits(in: .horizontal) {
            row(facts, holder, hasItems: true, hasField: true)
            row(facts, holder, hasItems: false, hasField: true)
            row(facts, holder, hasItems: false, hasField: false)
            row(facts, holder, hasItems: false, hasField: false, gap: 9)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height, alignment: .bottom)
        .overlay(alignment: .bottomTrailing) { HudMinimap(side: HudMinimap.side(isHub, pageWidth)).fixedSize().padding(.trailing, 12).padding(.bottom, 10) }
        .background { HudConsoleShade() }
        .environment(\.colorScheme, .dark)
        .environment(\.skinDepth, 1)
        .task(id: holder) { abilities = await app.abilityIcons(for: holder) }
    }

    private func row(_ facts: HubFacts, _ holder: Int, hasItems: Bool, hasField: Bool, gap: CGFloat = 15) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            Group {
                if hasField {
                    HudSearchField { showsSearch = true }.frame(minWidth: 168, idealWidth: 168, maxWidth: 290)
                } else {
                    HudSlot(url: nil, glyph: .search, name: "Search", key: "⌘K", size: 40, isOn: false) { showsSearch = true }.help("Search (⌘K)")
                }
            }
            .padding(.leading, 14)
            .padding(.bottom, 16)
            Spacer(minLength: 10)
            plate(facts, holder, hasItems: hasItems, gap: gap)
            Spacer(minLength: 10)
            Color.clear.frame(width: (isHub ? HudMinimap.side(true, pageWidth) : 158) + 22, height: 1)
        }
    }

    private func plate(_ facts: HubFacts, _ holder: Int, hasItems: Bool, gap: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 14) {
            HudPortrait(champion: app.staticData.championsById[holder], isDown: app.liveGameSession == nil && facts.last.map { !$0.game.win } ?? false, badge: facts.games.formatted())
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(Array(HudKeys.pages.enumerated()), id: \.offset) { i, page in
                        let isBig = i < 4
                        VStack(spacing: 2) {
                            HudSlot(url: icon(i), glyph: page.glyph, name: AppTheme.sentenceCase(page.section.rawValue), key: page.key.uppercased(), size: isBig ? 50 : 38, isOn: app.isOpen(page.section)) { app.open(page.section) }
                            Text(AppTheme.sentenceCase(page.section.rawValue))
                                .font(AppTheme.label(gap < 12 ? 10.5 : 11.5))
                                .foregroundStyle(app.isOpen(page.section) ? AppTheme.accent : AppTheme.inkPrimary)
                                .lineLimit(1)
                                .fixedSize()
                                .contentShape(Rectangle())
                                .onTapGesture { app.open(page.section) }
                                .accessibilityHidden(true)
                                .frame(width: isBig ? 50 : 38)
                        }
                        .padding(.trailing, i == 3 ? 5 : 0)
                    }
                }
                HudBar(share: facts.games > 0 ? Double(facts.wins) / Double(facts.games) : 0, color: AppTheme.ally, ticks: 20,
                       text: facts.games > 0 ? "\(facts.wins.formatted()) / \(facts.games.formatted()) games won" : "No games on this map yet")
                HudBar(share: facts.standing?.fraction ?? 0, color: AppTheme.win, ticks: 0, text: facts.standing.map { "\($0.name), \($0.points)" } ?? "Unranked")
            }
            .fixedSize(horizontal: true, vertical: false)
            if hasItems, !facts.picks.isEmpty { items(facts) }
        }
        .padding(EdgeInsets(top: 14, leading: 12, bottom: 9, trailing: 16))
        .background { HudConsolePlate(itemsWidth: hasItems && !facts.picks.isEmpty ? 156 : 0) }
        .fixedSize()
    }

    private func icon(_ i: Int) -> URL? {
        if i < 4 { return abilities.indices.contains(i) ? abilities[i] : nil }
        return i == 4 ? OPGGMetaService.spellIconURL(spellId: 32) : (i == 5 ? OPGGMetaService.spellIconURL(spellId: 4) : nil)
    }

    private func items(_ facts: HubFacts) -> some View {
        VStack(spacing: 3) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(38), spacing: 6), count: 3), spacing: 5) {
                ForEach(Array(facts.picks.prefix(6).enumerated()), id: \.element.id) { i, pick in
                    let champion = app.staticData.championsById[pick.id]
                    HudSlot(url: champion?.iconURL, glyph: .question, name: champion?.name ?? "Unknown champion", key: "\(i + 1)", size: 38, isOn: i == 0) { app.openMetaChampionDetail(pick.id) }
                        .help(champion.map { "\($0.name), \(pick.games == 0 ? "not played yet" : "\(pick.percent) won")" } ?? "")
                }
            }
            Text(app.selectedMode == .aram ? "Auto-swap order" : "Your best picks")
                .font(AppTheme.label(12))
                .foregroundStyle(AppTheme.inkSecondary)
        }
        .frame(width: 128)
        .padding(.leading, 4)
    }
}

/// The world darkens towards the console.
struct HudConsoleShade: View {
    var body: some View {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: Color(hex: 0x05080A, alpha: 0.78), location: 0.45), .init(color: Color(hex: 0x05080A, alpha: 0.96), location: 1)], startPoint: .top, endPoint: .bottom)
            .padding(.top, -26)
            .allowsHitTesting(false)
    }
}

struct HudConsolePlate: View {
    let itemsWidth: CGFloat
    var body: some View {
        Canvas { context, size in
            let w = size.width - 28, h = size.height, o: CGFloat = 14
            // The part with the portrait steps down, the part with the items steps up.
            var points: [CGPoint] = [CGPoint(x: o, y: h + 20), CGPoint(x: o, y: 74), CGPoint(x: o + 40, y: 34)]
            if itemsWidth > 0 {
                points += [CGPoint(x: o + w - itemsWidth - 12, y: 34), CGPoint(x: o + w - itemsWidth, y: 22), CGPoint(x: o + w - 12, y: 22), CGPoint(x: o + w, y: 34)]
            } else {
                points += [CGPoint(x: o + w - 12, y: 34), CGPoint(x: o + w, y: 46)]
            }
            points.append(CGPoint(x: o + w, y: h + 20))
            let path = SkinPath.polyline(points, closed: true)
            HudCraft.frame(context, path, path.boundingRect, metal: 3.2, seed: 3)
        }
        .padding(.horizontal, -14)
        .padding(.top, -22)
        .allowsHitTesting(false)
    }
}

/// The round portrait at the left end of the console. Grey while the last match is a defeat.
struct HudPortrait: View {
    let champion: ChampionSummary?
    let isDown: Bool
    /// What stands on the small plate at its foot.
    let badge: String

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: 0x0B1114))
            CachedRemoteImage(url: champion?.iconURL) { SkinGlyph(.question, size: 26).foregroundStyle(AppTheme.inkMuted) }
                .scaleEffect(1.18)
                .saturation(isDown ? 0 : 1)
                .brightness(isDown ? -0.08 : 0)
                .clipShape(Circle())
                .padding(3)
        }
        .overlay { Canvas { context, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5), ring = Path(ellipseIn: r)
            context.stroke(ring, HudCraft.key, 9)
            context.stroke(ring, with: HudCraft.bronze(r, lit: !isDown), lineWidth: 4.4)
            context.stroke(Path(ellipseIn: r.insetBy(dx: 3.4, dy: 3.4)), HudCraft.key, 1)
        }.padding(-3) }
        .frame(width: 80, height: 80)
        .shadow(color: .black.opacity(0.7), radius: 5, y: 3)
        .overlay(alignment: .bottom) {
            Text(badge)
                .font(AppTheme.label(12.5))
                .foregroundStyle(Color(hex: 0xFFE9B0))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 1)
                .background { Canvas { context, size in
                    let r = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2), path = SkinPath.cut(r, 4)
                    context.fill(path, Color(hex: 0x0D1518))
                    context.stroke(path, HudCraft.key, 3.4)
                    context.stroke(path, with: HudCraft.bronze(r), lineWidth: 1.5)
                }.padding(-2) }
                .offset(y: 7)
        }
        .padding(.bottom, 4)
        .help(champion?.name ?? "")
    }
}

/// An ability slot. Pressing it starts a short cooldown sweep.
struct HudSlot: View {
    let url: URL?
    let glyph: SkinGlyph.Kind
    /// Said by VoiceOver. The slot itself only shows a picture and a key.
    let name: String
    let key: String
    let size: CGFloat
    let isOn: Bool
    let action: () -> Void
    @State private var isHovered = false
    @State private var sweep: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = CutShape(cut: size * 0.09)
        Button {
            action()
            guard !reduceMotion else { return }
            sweep = 0
            withAnimation(.linear(duration: 0.42)) { sweep = 1 }
        } label: {
            ZStack {
                shape.fill(LinearGradient(colors: [Color(hex: 0x24343D), Color(hex: 0x0C1317)], startPoint: .top, endPoint: .bottom))
                if let url {
                    CachedRemoteImage(url: url) { SkinGlyph(glyph, size: size * 0.42).foregroundStyle(AppTheme.accent) }.scaleEffect(1.06).clipShape(shape)
                } else {
                    // In a small slot the drawing makes room for its key.
                    SkinGlyph(glyph, size: size < 30 ? size * 0.5 : size * 0.44).foregroundStyle(isOn ? AppTheme.accent : AppTheme.inkPrimary)
                        .offset(x: size < 30 ? size * 0.13 : 0, y: size < 30 ? -size * 0.11 : 0)
                }
                LinearGradient(colors: [.white.opacity(isHovered ? 0.34 : 0.14), .clear, .black.opacity(0.3)], startPoint: .top, endPoint: .bottom).clipShape(shape)
                CooldownSweep(progress: sweep).fill(.black.opacity(0.62)).clipShape(shape)
            }
            .frame(width: size, height: size)
            .overlay { Canvas { context, box in
                let r = CGRect(origin: .zero, size: box).insetBy(dx: 3, dy: 3), path = SkinPath.cut(r, size * 0.09)
                context.stroke(path, HudCraft.key, isOn ? 6 : 4.6)
                context.stroke(path, with: HudCraft.bronze(r, lit: isOn || isHovered), lineWidth: isOn ? 3 : 1.9)
            }.padding(-3).allowsHitTesting(false) }
            .overlay(alignment: .bottomLeading) { if !key.isEmpty { keycap } }
            .shadow(color: isOn ? AppTheme.accent.opacity(0.45) : .black.opacity(0.6), radius: isOn ? 5 : 3, y: isOn ? 0 : 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(HudSlotStyle())
        .onHover { inside in withAnimation(AppSkin.inGame.touch) { isHovered = inside } }
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var keycap: some View {
        Text(key)
            .font(AppTheme.label(size > 44 ? 12.5 : (size < 30 ? 9 : 11)))
            .foregroundStyle(AppTheme.inkPrimary)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, size < 30 ? 2.5 : 3.5)
            .background { Canvas { context, box in
                let r = CGRect(origin: .zero, size: box).insetBy(dx: 1, dy: 0.5), path = SkinPath.cut(r, 2.4)
                context.fill(path, Color(hex: 0x0A0E10))
                context.stroke(path, with: HudCraft.bronze(r), lineWidth: 1)
            }.padding(-1) }
            .offset(x: size < 30 ? -3 : -2, y: size < 30 ? 3 : 2)
            .allowsHitTesting(false)
    }
}

private struct HudSlotStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.92 : 1).animation(.linear(duration: 0.07), value: configuration.isPressed)
    }
}

/// The dark wedge of a cooldown running out.
struct CooldownSweep: Shape {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in r: CGRect) -> Path {
        guard progress < 0.999 else { return Path() }
        var path = Path()
        path.move(to: CGPoint(x: r.midX, y: r.midY))
        path.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: r.width, startAngle: .degrees(-90 + progress * 360), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// A health or mana bar with its reading on it.
struct HudBar: View {
    let share: Double
    let color: Color
    var ticks = 0
    let text: String
    var height: CGFloat = 12

    var body: some View {
        let share = share, color = color, ticks = ticks
        Canvas { context, size in
            HudCraft.bar(context, CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2), [MeterPart(share: CGFloat(min(max(share, 0), 1)), color: color)], ticks: ticks)
        }
        .padding(-2)
        .frame(height: height)
        .overlay {
            Text(text).font(AppTheme.label(11.5)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                .shadow(color: .black, radius: 0.6).shadow(color: .black, radius: 1.4).shadow(color: .black.opacity(0.9), radius: 1.4, y: 1)
                .padding(.horizontal, 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

private struct HudSearchField: View {
    let action: () -> Void
    @Environment(AppState.self) private var app
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text("Search players, champions").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1)
                Spacer(minLength: 2)
                Text("⌘K").font(AppTheme.label(12.5)).foregroundStyle(AppTheme.accent)
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background { Canvas { context, size in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3)
                HudCraft.frame(context, SkinPath.cut(r, 6), r, metal: 1.8, lit: isHovered, shadow: false, seed: 8)
            }.padding(-3) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in withAnimation(AppSkin.inGame.touch) { isHovered = inside } }
        .help("Search champions, augments and players (⌘K)")
    }
}

// MARK: - Minimap

/// The map you look at. Its tabs change the mode of the whole app.
struct HudMinimap: View {
    let side: CGFloat
    static func side(_ isHub: Bool, _ width: CGFloat) -> CGFloat { isHub ? (width < 800 ? 134 : 164) : 104 }
    @Environment(AppState.self) private var app

    var body: some View {
        let isWide = side > 130, mode = app.selectedMode
        let tabs = ForEach(AppGameMode.allCases) { choice in
            let on = choice == mode
            Button { app.open(choice) } label: {
                Text(choice.tabTitle)
                    .font(AppTheme.label(side < 150 && isWide ? 11.5 : 13))
                    .foregroundStyle(on ? Color(hex: 0x1A1206) : AppTheme.inkSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { if on { LinearGradient(colors: [Color(hex: 0xF0CE7E), Color(hex: 0xC99534)], startPoint: .top, endPoint: .bottom) } }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(choice.displayName)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
        Group {
            if isWide {
                VStack(spacing: 4) {
                    HStack(spacing: 0) { tabs }.frame(height: 22)
                    map(mode)
                }
                .frame(width: side)
            } else {
                HStack(spacing: 4) {
                    VStack(spacing: 0) { tabs }.frame(width: 50)
                    map(mode)
                }
                .frame(height: side)
            }
        }
        .padding(5)
        .background { Canvas { context, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 12)
            HudCraft.frame(context, SkinPath.cut(r, 4), r, metal: 2.6, seed: 5)
        }.padding(-12) }
    }

    private func map(_ mode: AppGameMode) -> some View {
        ZStack {
            Canvas { context, size in HudCraft.map(context, CGRect(origin: .zero, size: size), mode, framed: false) }
            SkinClock(fps: 10) { t in
                Canvas { context, size in HudCraft.minions(context, CGRect(origin: .zero, size: size), mode, t == 0 ? 7 : t) }
            }
            // What the camera shows.
            GeometryReader { geo in
                Rectangle().strokeBorder(.white.opacity(0.8), lineWidth: 1).frame(width: geo.size.width * 0.46, height: geo.size.width * 0.30).position(x: geo.size.width * 0.44, y: geo.size.height * 0.58)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .id(mode)
        .transition(.opacity)
        .accessibilityHidden(true)
    }
}

// MARK: - Top strip

/// The top of the match screen: the name and the client on the left, the score on the right.
struct HudTopStrip: View {
    @Environment(AppState.self) private var app
    @Binding var showsGuide: Bool
    @Environment(\.pageWidth) private var pageWidth

    static let height: CGFloat = 40

    var body: some View {
        let facts = HubFactsStore.shared.facts(app)
        HStack(alignment: .top, spacing: 14) {
            HStack(spacing: 13) {
                Color.clear.frame(width: 64, height: 1)
                Wordmark(size: 18)
                StreakBadge()
                // The clock of champ select hangs down next to it.
                ClientButton(isWide: app.champSelectSession == nil || pageWidth > 860, showsGuide: $showsGuide)
            }
            .frame(height: 38)
            Spacer(minLength: 8)
            if !facts.isEmpty {
                ViewThatFits(in: .horizontal) {
                    score(facts, 3)
                    score(facts, 1)
                    score(facts, 0)
                }
                // The clock hangs from the middle of the screen.
                .frame(maxWidth: app.champSelectSession == nil ? .infinity : max(90, pageWidth / 2 - 100), alignment: .trailing)
            }
        }
        .frame(height: Self.height, alignment: .top)
        .overlay(alignment: .top) { if let session = app.champSelectSession { HudClock(session: session) } }
        .background {
            LinearGradient(colors: [Color(hex: 0x05080A, alpha: 0.86), .clear], startPoint: .top, endPoint: .bottom).padding(.bottom, -22).allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
        .environment(\.skinDepth, 1)
    }

    private func score(_ facts: HubFacts, _ extras: Int) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 7) {
                Text("\(facts.recentWins)").foregroundStyle(AppTheme.win)
                Swords().frame(width: 17, height: 17)
                Text("\(facts.recentLosses)").foregroundStyle(AppTheme.loss)
            }
            .font(AppTheme.label(18))
            .help("Your last \(facts.recent.count) games")
            if extras > 0 {
                divider
                Text(String(format: "%.1f / %.1f / %.1f", facts.averages.kills, facts.averages.deaths, facts.averages.assists)).help("Average kills, deaths and assists")
            }
            if extras > 1 {
                divider
                Text(facts.pentas == 1 ? "1 penta" : "\(facts.pentas) penta")
                divider
                Text("\(facts.hours) h").help("Time in these games")
            }
        }
        .font(AppTheme.font(14.5, .semibold))
        .foregroundStyle(AppTheme.inkPrimary)
        .fixedSize()
        .padding(.leading, 28)
        .padding(.trailing, 16)
        .frame(height: 32)
        .background { Canvas { context, size in
            let w = size.width, h = size.height - 12
            let path = SkinPath.polyline([CGPoint(x: 4, y: -10), CGPoint(x: w + 10, y: -10), CGPoint(x: w + 10, y: h - 3), CGPoint(x: 20, y: h - 3), CGPoint(x: 4, y: h - 18)], closed: true)
            HudCraft.frame(context, path, path.boundingRect, metal: 2.4, seed: 2)
        }.padding(.bottom, -12) }
    }

    private var divider: some View { Rectangle().fill(AppTheme.hairlineStrong).frame(width: 1, height: 18) }

    struct Swords: View {
        var color: Color = AppTheme.inkSecondary
        var body: some View {
            let color = color
            Canvas { context, size in
                let r = CGRect(origin: .zero, size: size)
                var path = SkinPath.line(r.at(0.08, 0.06), r.at(0.92, 0.94))
                path.addPath(SkinPath.line(r.at(0.92, 0.06), r.at(0.08, 0.94)))
                path.addPath(SkinPath.line(r.at(0.02, 0.68), r.at(0.32, 0.98)))
                path.addPath(SkinPath.line(r.at(0.98, 0.68), r.at(0.68, 0.98)))
                context.stroke(path, color, size.width * 0.1, cap: .round)
            }
            .accessibilityHidden(true)
        }
    }
}

/// The time left in champ select, hanging from the top edge.
private struct HudClock: View {
    let session: ChampSelectSession
    var body: some View {
        SelectCountdown(session: session) { reading, _, isUrgent in
            Text(reading)
                .font(AppTheme.title(27))
                .foregroundStyle(isUrgent ? AppTheme.loss : Color(hex: 0xFFE9B0))
                .hudOutline(0.6)
                .frame(width: 150, height: 44)
                .background { Canvas { context, size in
                    let r = CGRect(x: 14, y: -20, width: size.width - 28, height: size.height + 6)
                    let path = SkinPath.polyline([CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY - 18), CGPoint(x: r.maxX - 19, y: r.maxY), CGPoint(x: r.minX + 19, y: r.maxY), CGPoint(x: r.minX, y: r.maxY - 18)], closed: true)
                    HudCraft.frame(context, path, r, metal: 3, lit: true, seed: 4)
                }.padding(EdgeInsets(top: 0, leading: -14, bottom: -14, trailing: -14)) }
        }
        .transition(.move(edge: .top))
        .accessibilityLabel("Time left in champ select")
    }
}

// MARK: - Keys

/// Q, W, E, R, D, F and B open the pages and the numbers take a champion from the bench, as long as nobody is typing.
struct HudKeys: ViewModifier {
    struct Page { let key: String; let section: AppSection; let glyph: SkinGlyph.Kind }
    static let pages: [Page] = [
        Page(key: "q", section: .champSelect, glyph: .house), Page(key: "w", section: .meta, glyph: .chart), Page(key: "e", section: .archive, glyph: .book),
        Page(key: "r", section: .challenges, glyph: .trophy), Page(key: "d", section: .squad, glyph: .addPerson), Page(key: "f", section: .profile, glyph: .person),
        Page(key: "b", section: .settings, glyph: .gear)
    ]

    let isActive: Bool
    @Environment(AppState.self) private var app
    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onAppear { update() }
            .onDisappear { remove() }
            .onChange(of: isActive) { update() }
    }

    private func remove() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func update() {
        remove()
        guard isActive else { return }
        let app = app
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard !event.isARepeat, event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
                      let window = event.window, window.canBecomeMain, window.attachedSheet == nil, !(window.firstResponder is NSText),
                      let key = event.charactersIgnoringModifiers?.lowercased() else { return false }
                if let page = Self.pages.first(where: { $0.key == key }) {
                    app.open(page.section)
                    return true
                }
                // The numbers on the bench.
                guard let number = Int(key).map({ $0 == 0 ? 10 : $0 }), key.count == 1, let session = app.champSelectSession, app.swapInFlightChampionId == nil else { return false }
                let order = UserDefaults.standard.string(forKey: ChampSelectView.BenchSortMode.storageKey).flatMap(ChampSelectView.BenchSortMode.init) ?? .best
                let facts = SelectFacts.make(app, session, order: order)
                guard facts.canSwap, facts.options.indices.contains(number - 1) else { return false }
                Task { await app.benchSwap(championId: facts.options[number - 1].id) }
                return true
            }
            return handled ? nil : event
        }
    }
}

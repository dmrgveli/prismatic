import SwiftUI

/// How a region divides the window: what its menu takes, and what is left for the page.
struct RealmPlan: Equatable {
    let realm: Realm
    let window: CGSize
    private(set) var insets: EdgeInsets
    /// Room for the menu the way the region would build it: a signpost, a label under the contact sheet.
    let isWide: Bool

    init(_ realm: Realm, _ window: CGSize) {
        self.realm = realm
        self.window = window
        switch realm {
        case .freljord:
            isWide = window.width >= 980
            insets = isWide ? EdgeInsets(top: 46, leading: 0, bottom: 0, trailing: 204) : EdgeInsets(top: 88, leading: 0, bottom: 0, trailing: 0)
        case .ionia:
            isWide = window.width >= 980
            insets = EdgeInsets(top: 66, leading: 0, bottom: 44, trailing: 0)
        case .isles:
            isWide = window.width >= 1180
            insets = isWide ? EdgeInsets(top: 28, leading: 0, bottom: 0, trailing: min(430, window.width * 0.315)) : EdgeInsets(top: 28, leading: 0, bottom: 60, trailing: 0)
        case .star:
            isWide = window.width >= 980
            insets = EdgeInsets(top: 52, leading: 0, bottom: 0, trailing: window.width >= 980 ? 72 : 58)
        case .piltover:
            isWide = window.width >= 980
            insets = EdgeInsets(top: 30, leading: 6, bottom: 60, trailing: 6)
        }
    }

    /// The same with something above the page, like a notice.
    func lowered(by height: CGFloat) -> RealmPlan {
        var plan = self
        plan.insets.top += height
        return plan
    }

    /// The page, in the window.
    var stage: CGRect { CGRect(x: insets.leading, y: insets.top, width: max(1, window.width - insets.leading - insets.trailing), height: max(1, window.height - insets.top - insets.bottom)) }
}

private struct RealmPlanKey: EnvironmentKey { static let defaultValue: RealmPlan? = nil }
extension EnvironmentValues {
    /// Set for everything inside the window of a region.
    var realmPlan: RealmPlan? {
        get { self[RealmPlanKey.self] }
        set { self[RealmPlanKey.self] = newValue }
    }
}

/// The menu of a region, laid over the world.
struct RealmShell: View {
    let plan: RealmPlan
    @Binding var showsSearch: Bool
    @Binding var showsGuide: Bool
    @Namespace private var modes
    @Namespace private var sections
    @Environment(AppState.self) private var app

    var body: some View {
        Group {
            switch plan.realm {
            case .freljord: camp
            case .ionia: screen
            case .isles: if plan.isWide { table } else { label }
            case .star: diary
            case .piltover: poster
            }
        }
        .frame(width: plan.window.width, height: plan.window.height, alignment: .topLeading)
        .environment(\.realmPlan, plan)
    }

    private func line(_ size: CGFloat, spacing: CGFloat, hasSections: Bool = false, hasBrand: Bool = true) -> some View {
        ViewThatFits(in: .horizontal) {
            row(size, spacing, hasSections, hasBrand, 0)
            row(size, spacing * 0.75, hasSections, hasBrand, 1)
            row(size - 1, spacing * 0.6, hasSections, hasBrand, 2)
            row(size - 1.5, spacing * 0.42, hasSections, hasBrand, 3)
        }
    }

    /// Everything of the menu in one line. The tighter it gets, the less is written out.
    private func row(_ size: CGFloat, _ spacing: CGFloat, _ hasSections: Bool, _ hasBrand: Bool, _ step: Int) -> some View {
        HStack(spacing: spacing) {
            if hasBrand { Wordmark(showsName: step < 2, size: size + 5).padding(.trailing, spacing * 0.3) }
            if hasSections {
                RealmSections(size: size, spacing: spacing, namespace: sections)
                Spacer(minLength: 0)
                if plan.realm == .piltover { Canvas { c, box in c.fill(SkinPath.diamond(CGPoint(x: box.width / 2, y: box.height / 2), 4, 4), Color(hex: 0xC9622C)) }.frame(width: 9, height: 9).accessibilityHidden(true) }
            }
            RealmModes(size: size, spacing: spacing * 0.8, namespace: modes)
            if step < 2 { StreakBadge() }
            if hasSections { Spacer(minLength: 0) }
            RealmTools(size: size, spacing: spacing * 0.8, isShort: step > 0, showsSearch: $showsSearch, showsGuide: $showsGuide)
        }
        .fixedSize(horizontal: !hasSections, vertical: false)
    }

    // MARK: Freljord

    private var camp: some View {
        ZStack(alignment: .topLeading) {
            line(14.5, spacing: 20).frame(height: 40).padding(.leading, 86).padding(.top, 3).shadow(color: .black.opacity(0.7), radius: 3, y: 1)
            if plan.isWide {
                Signpost(namespace: sections)
                    .frame(width: plan.insets.trailing, height: plan.window.height - Signpost.top(plan.window))
                    .offset(x: plan.window.width - plan.insets.trailing, y: Signpost.top(plan.window))
                if app.shellPage.isHub, app.champSelectSession == nil, app.liveGameSession == nil {
                    RealmRewards(facts: HubFactsStore.shared.facts(app), size: 14).night().from(plan.window.width - plan.insets.trailing + 4, 50, width: plan.insets.trailing - 26).transition(.opacity)
                }
            } else {
                SignRow(namespace: sections).frame(width: plan.window.width - 28, height: 38).offset(x: 14, y: 44)
            }
        }
    }

    // MARK: Ionia

    /// One word on each panel of the screen, the rest on the water below.
    private var screen: some View {
        ZStack(alignment: .topLeading) {
            ScreenTabs(plan: plan, namespace: sections)
            // The screen stands in a frame of black lacquer. Its foot carries the rest of the menu.
            Canvas { c, size in
                let r = CGRect(origin: .zero, size: size), foot = plan.insets.bottom - 4, lacquer = Color(hex: 0x1A0D09)
                var frame = Path(r)
                frame.addPath(Path(CGRect(x: 5, y: 5, width: size.width - 10, height: size.height - foot - 5)))
                c.fill(frame, with: .color(lacquer), style: FillStyle(eoFill: true))
                c.stroke(Path(CGRect(x: 5, y: 5, width: size.width - 10, height: size.height - foot - 5)), IoniaCraft.gold.opacity(0.85), 1.1)
                c.fill(Path(CGRect(x: 0, y: size.height - foot, width: size.width, height: foot * 0.45)), with: .linearGradient(Gradient(colors: [.white.opacity(0.10), .clear]), startPoint: CGPoint(x: 0, y: size.height - foot), endPoint: CGPoint(x: 0, y: size.height - foot * 0.55)))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            line(14, spacing: 20)
                .frame(height: plan.insets.bottom - 4)
                .padding(.leading, plan.isWide ? 30 : 18)
                .frame(width: plan.window.width, alignment: .leading)
                .offset(y: plan.window.height - plan.insets.bottom + 4)
                .environment(\.colorScheme, .dark)
        }
    }

    // MARK: Shadow Isles

    private var table: some View {
        let w = plan.insets.trailing - 40, h: CGFloat = 158
        return ZStack(alignment: .topLeading) {
            ContactSheet()
                .frame(width: w, height: plan.window.height - h - 28 - 34)
                .offset(x: plan.window.width - w - 22, y: 28)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 14) {
                    Wordmark(size: 20)
                    Spacer(minLength: 0)
                    RealmModes(size: 14, spacing: 10, namespace: modes)
                }
                let split = [Array(AppSection.allCases.prefix(4)), Array(AppSection.allCases.dropFirst(4))]
                ForEach(0..<2, id: \.self) { i in HStack(spacing: 0) { ForEach(split[i]) { section in RealmSectionTab(section: section, size: 15, namespace: sections).frame(maxWidth: .infinity, alignment: .leading) } } }
                HStack(spacing: 12) {
                    RealmTools(size: 13.5, spacing: 14, isShort: false, showsSearch: $showsSearch, showsGuide: $showsGuide)
                    Spacer(minLength: 0)
                    StreakBadge()
                }
            }
            .padding(EdgeInsets(top: 15, leading: 24, bottom: 13, trailing: 22))
            .frame(width: w, height: h)
            .background { Canvas { c, size in IslesCraft.label(c, CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 10), seed: 4) }.padding(-10).allowsHitTesting(false) }
            .environment(\.colorScheme, .light)
            .environment(\.skinDepth, 1)
            .offset(x: plan.window.width - w - 22, y: plan.window.height - h - 18)
        }
    }

    private var label: some View {
        line(14, spacing: 18, hasSections: true)
            .padding(.horizontal, 20)
            .frame(width: plan.window.width - 28, height: 44)
            .background { Canvas { c, size in IslesCraft.label(c, CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 10), seed: 4) }.padding(-10).allowsHitTesting(false) }
            .environment(\.colorScheme, .light)
            .environment(\.skinDepth, 1)
            .offset(x: 14, y: plan.window.height - 54)
    }

    // MARK: Star Guardian

    private var diary: some View {
        ZStack(alignment: .topLeading) {
            // On the left page, as long as it is wide enough for it.
            line(14.5, spacing: 18).frame(maxWidth: max(300, (plan.window.width - plan.insets.trailing) * 0.485 - 96), alignment: .leading).frame(height: 44).padding(.leading, 86).padding(.top, 5)
            IndexTabs(plan: plan, namespace: sections)
                .frame(width: plan.insets.trailing, height: plan.window.height)
                .offset(x: plan.window.width - plan.insets.trailing)
        }
    }

    // MARK: Piltover

    private var poster: some View {
        ZStack(alignment: .topLeading) {
            // The white edge of the paper.
            Canvas { c, size in
                let r = CGRect(origin: .zero, size: size)
                var frame = Path(r)
                frame.addPath(Path(r.insetBy(dx: 8, dy: 8)))
                c.fill(frame, with: .color(AppTheme.inkPrimary), style: FillStyle(eoFill: true))
                let y = size.height - 57
                for k in [CGFloat(0), 4] { c.stroke(SkinPath.line(CGPoint(x: 34, y: y + k), CGPoint(x: size.width - 34, y: y + k)), PiltoverCraft.rust, 1.4) }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            line(14.5, spacing: 22, hasSections: true)
                .padding(.horizontal, 34)
                .frame(width: plan.window.width, height: 40)
                .offset(y: plan.window.height - 51)
        }
    }
}

// MARK: - Words that can be pressed

/// ARAM, Rift and Arena.
struct RealmModes: View {
    let size: CGFloat
    let spacing: CGFloat
    let namespace: Namespace.ID
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(AppGameMode.allCases) { mode in
                RealmWord(title: mode.tabTitle, size: size, isSelected: app.selectedMode == mode, isMode: true, namespace: namespace, id: "mode") { app.open(mode) }
            }
        }
    }
}

struct RealmSections: View {
    let size: CGFloat
    let spacing: CGFloat
    let namespace: Namespace.ID

    var body: some View {
        HStack(spacing: spacing) { ForEach(AppSection.allCases) { RealmSectionTab(section: $0, size: size, namespace: namespace) } }
    }
}

struct RealmSectionTab: View {
    let section: AppSection
    let size: CGFloat
    let namespace: Namespace.ID
    @Environment(AppState.self) private var app

    var body: some View {
        RealmWord(title: AppTheme.sentenceCase(section.rawValue), size: size, isSelected: app.isOpen(section), isMode: false, namespace: namespace, id: "section") { app.open(section) }
    }
}

/// One word of the menu. The region marks the chosen one: a line, a red seal, a pencil going round it.
private struct RealmWord: View {
    let title: String
    let size: CGFloat
    let isSelected: Bool
    let isMode: Bool
    let namespace: Namespace.ID
    let id: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        let skin = AppTheme.skin, realm = skin.realm ?? .ionia
        Button(action: action) {
            Text(title)
                .font(AppTheme.label(size))
                .foregroundStyle(ink(realm))
                .lineLimit(1)
                .fixedSize()
                .frame(minHeight: 26)
                .background {
                    if isSelected {
                        Canvas { c, box in RealmMarks.chosen(c, CGRect(origin: .zero, size: box).insetBy(dx: 18, dy: 12), realm, isMode: isMode) }
                            .padding(.horizontal, -18).padding(.vertical, -12)
                            .matchedGeometryEffect(id: id, in: namespace)
                            .allowsHitTesting(false)
                    } else if isHovered {
                        Capsule().fill(AppTheme.accent.opacity(0.65)).frame(height: 1.5).offset(y: size * 0.80).transition(.opacity)
                    }
                }
                .padding(.horizontal, 3)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in withAnimation(skin.touch) { isHovered = inside } }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func ink(_ realm: Realm) -> Color {
        switch realm {
        case .ionia: return isSelected && !isMode ? IoniaCraft.ivory : AppTheme.inkPrimary
        case .isles, .star: return isSelected && isMode ? AppTheme.accent : AppTheme.inkPrimary
        case .piltover, .freljord: return isSelected ? AppTheme.accent : AppTheme.inkPrimary
        }
    }
}

/// Search, and whether the client is there.
struct RealmTools: View {
    let size: CGFloat
    let spacing: CGFloat
    let isShort: Bool
    @Binding var showsSearch: Bool
    @Binding var showsGuide: Bool
    @Environment(AppState.self) private var app
    @State private var isOpen = false

    var body: some View {
        HStack(spacing: spacing) {
            Button { showsSearch = true } label: {
                HStack(spacing: 5) {
                    SkinGlyph(.search, size: size - 1)
                    if !isShort { Text("Search") }
                }
                .modifier(QuietWord(size: size))
            }
            .buttonStyle(.plain)
            .help("Search champions, augments and players (⌘K)")
            .accessibilityLabel("Search")
            Button { isOpen.toggle() } label: {
                HStack(spacing: 6) {
                    SkinLamp(isOn: app.isConnected, size: size - 3)
                    if !isShort {
                        if let session = app.champSelectSession {
                            SelectCountdown(session: session) { reading, _, isUrgent in Text("Champ select \(reading)").monospacedDigit().foregroundStyle(isUrgent ? AppTheme.loss : AppTheme.inkPrimary) }
                        } else { Text(app.clientStatus) }
                        if app.premadeCount > 0 { Text("+\(app.premadeCount)").foregroundStyle(AppTheme.premadeColor) }
                        if app.appearOfflineEnabled { SkinGlyph(.moon, size: 11) }
                    }
                }
                .modifier(QuietWord(size: size))
            }
            .buttonStyle(.plain)
            .help("League client: \(app.clientStatus)")
            .accessibilityLabel("League client, \(app.clientStatus)")
            .popover(isPresented: $isOpen, arrowEdge: .bottom) { ClientPanel(showsGuide: $showsGuide) { isOpen = false }.skinPopover() }
        }
    }
}

private struct QuietWord: ViewModifier {
    let size: CGFloat
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .font(AppTheme.label(size))
            .foregroundStyle(isHovered ? AppTheme.accent : AppTheme.inkPrimary)
            .lineLimit(1)
            .fixedSize()
            .frame(minHeight: 26)
            .contentShape(Rectangle())
            .onHover { inside in withAnimation(AppTheme.skin.touch) { isHovered = inside } }
    }
}

// MARK: - The signpost

/// Seven boards on a post in the snow. The one you follow is painted red.
private struct Signpost: View {
    let namespace: Namespace.ID
    @Environment(AppState.self) private var app

    static func top(_ window: CGSize) -> CGFloat { min(max(150, window.height * 0.205), 210) }

    var body: some View {
        GeometryReader { geo in
            let list = AppSection.allCases, w = geo.size.width - 30, room = min(66, (geo.size.height - 80) / CGFloat(list.count)), h = min(44, room * 0.70)
            ZStack(alignment: .topLeading) {
                Canvas { c, size in
                    let post = CGRect(x: size.width * 0.50 - 9, y: 0, width: 19, height: min(size.height - 34, 26 + room * CGFloat(list.count) + 74)), path = Path(post)
                    c.shadow(path, .black.opacity(0.6), blur: 5, y: 5)
                    var up = c
                    up.translateBy(x: post.midX, y: post.midY)
                    up.rotate(by: .degrees(90))
                    let lying = CGRect(x: -post.height / 2, y: -post.width / 2, width: post.height, height: post.width)
                    FreljordCraft.planks(up, Path(lying), lying, board: 100, texture: "beam", seed: 5, calm: 0)
                    c.fill(path, with: .linearGradient(Gradient(colors: [.black.opacity(0.30), .white.opacity(0.10), .black.opacity(0.45)]), startPoint: post.origin, endPoint: post.at(1, 0)))
                    c.stroke(path, FreljordCraft.char, 1.4)
                    FreljordCraft.snowCap(c, post.at(-0.1, 0.01), post.at(1.1, 0.01), 8, seed: 8)
                    // Snow against the foot.
                    let foot = post.at(0.5, 1), rise: [(CGFloat, CGFloat)] = [(-52, 9), (-38, 1), (-24, -9), (-10, -14), (6, -12), (20, -13), (34, -4), (54, 9)]
                    var mound = SkinPath.smooth(rise.map { foot + CGPoint(x: $0.0, y: $0.1) })
                    mound.addQuadCurve(to: foot + CGPoint(x: -52, y: 9), control: foot + CGPoint(x: 0, y: 20))
                    c.shadow(mound, .black.opacity(0.4), blur: 4, y: 3)
                    c.fill(mound, with: .linearGradient(Gradient(colors: [Color(hex: 0xDCE8FA), Color(hex: 0x8FAAD6), Color(hex: 0x5872A4)]), startPoint: foot + CGPoint(x: 0, y: -14), endPoint: foot + CGPoint(x: 0, y: 14)))
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                ForEach(Array(list.enumerated()), id: \.element.id) { i, section in
                    SignBoard(title: AppTheme.sentenceCase(section.rawValue), points: i % 2 == 0 ? -1 : 1, isSelected: app.isOpen(section), seed: 20 + i * 3) { app.open(section) }
                        .frame(width: w, height: h)
                        .position(x: geo.size.width * 0.5 + (i % 2 == 0 ? -7 : 7), y: 26 + room * (CGFloat(i) + 0.5))
                }
            }
        }
    }
}

/// The same boards in one row, for a small window.
private struct SignRow: View {
    let namespace: Namespace.ID
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(AppSection.allCases.enumerated()), id: \.element.id) { i, section in
                SignBoard(title: AppTheme.sentenceCase(section.rawValue), points: 0, isSelected: app.isOpen(section), size: 13, seed: 20 + i * 3) { app.open(section) }.frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct SignBoard: View {
    let title: String
    let points: CGFloat
    let isSelected: Bool
    var size: CGFloat = 16.5
    let seed: Int
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        let on = isSelected, lit = isHovered, points = points, seed = seed
        Button(action: action) {
            Text(title)
                .font(AppTheme.title(size))
                .foregroundStyle(FreljordCraft.cream)
                .shadow(color: .black.opacity(0.75), radius: 0.5, y: 1.2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .offset(x: points * -5, y: 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    Canvas { c, box in FreljordCraft.sign(c, CGRect(origin: .zero, size: box).insetBy(dx: 10, dy: 10), points: points, paint: on ? AppTheme.accentFill : nil, isLit: lit && !on, snow: size > 14 ? 6 : 4, seed: seed) }
                        .padding(-10)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // It hangs on one nail and swings a little when it is touched.
        .rotationEffect(.degrees(lit && !on ? Double(points == 0 ? 1.2 : -points * 1.6) : 0))
        .onHover { inside in withAnimation(.spring(response: 0.35, dampingFraction: 0.45)) { isHovered = inside } }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - The folding screen

private struct ScreenTabs: View {
    let plan: RealmPlan
    let namespace: Namespace.ID

    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 0) {
                ForEach(AppSection.allCases) { section in
                    RealmSectionTab(section: section, size: plan.isWide ? 16.5 : 14, namespace: namespace).frame(maxWidth: .infinity)
                }
            }
            .frame(height: 34)
            .padding(.top, 28)
        }
    }
}

/// The panels of the screen stand at an angle to each other: every other one in the light.
struct Folds: View {
    var body: some View {
        Canvas { c, size in
            let n = AppSection.allCases.count, w = size.width / CGFloat(n)
            for i in 0..<n {
                let r = CGRect(x: CGFloat(i) * w, y: 0, width: w + 0.5, height: size.height)
                let stops: [Gradient.Stop] = i % 2 == 1
                    ? [.init(color: .black.opacity(0.21), location: 0), .init(color: .black.opacity(0.04), location: 0.09), .init(color: .white.opacity(0.05), location: 0.6), .init(color: .white.opacity(0.09), location: 1)]
                    : [.init(color: .white.opacity(0.08), location: 0), .init(color: .clear, location: 0.4), .init(color: .black.opacity(0.06), location: 0.88), .init(color: .black.opacity(0.28), location: 1)]
                c.fill(Path(r), with: .linearGradient(Gradient(stops: stops), startPoint: r.origin, endPoint: r.at(1, 0)))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Index tabs of the diary

private struct IndexTabs: View {
    let plan: RealmPlan
    let namespace: Namespace.ID
    @Environment(AppState.self) private var app
    @State private var hovered: AppSection?
    static let colors: [UInt32] = [0xF47BAA, 0xF6A04E, 0xF7CF45, 0x7ED08A, 0x63CDBF, 0x6FB4EE, 0xA594EC]

    var body: some View {
        let list = AppSection.allCases, room = min(112, (plan.window.height - 92) / CGFloat(list.count)), w = plan.insets.trailing
        ZStack(alignment: .topLeading) {
            ForEach(Array(list.enumerated()), id: \.element.id) { i, section in
                let on = app.isOpen(section), out: CGFloat = on ? 0 : (hovered == section ? 5 : 10), color = Color(hex: Self.colors[i % Self.colors.count])
                Button { app.open(section) } label: {
                    Text(AppTheme.sentenceCase(section.rawValue))
                        .font(AppTheme.label(plan.isWide ? 14.5 : 13.5))
                        .foregroundStyle(StarlightCraft.ink)
                        .fixedSize()
                        .rotationEffect(.degrees(90))
                        .frame(width: w - out, height: room - 9)
                        .background {
                            UnevenRoundedRectangle(bottomTrailingRadius: 7, topTrailingRadius: 7, style: .continuous)
                                .fill(color)
                                .overlay { UnevenRoundedRectangle(bottomTrailingRadius: 7, topTrailingRadius: 7, style: .continuous).fill(LinearGradient(colors: [.black.opacity(on ? 0.02 : 0.16), .clear, .white.opacity(0.22)], startPoint: .leading, endPoint: .trailing)) }
                                .shadow(color: .black.opacity(0.22), radius: 2.5, x: 1, y: 2)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { inside in withAnimation(AppTheme.skin.touch) { hovered = inside ? section : (hovered == section ? nil : hovered) } }
                .help(section.rawValue)
                .accessibilityLabel(section.rawValue)
                .accessibilityAddTraits(on ? .isSelected : [])
                .offset(x: -3, y: 60 + room * CGFloat(i))
                .animation(AppTheme.skin.select, value: on)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

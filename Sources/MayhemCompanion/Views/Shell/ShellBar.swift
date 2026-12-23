import SwiftUI

// MARK: - Pages

/// Every page the window can show. The map and the section together decide which one it is.
enum ShellPage: String, Hashable {
    case aramHub, riftHub, arenaHub
    case aramMeta, riftMeta, arenaMeta
    case aramArchive, riftArchive, arenaArchive
    case squad, challenges, profile, settings
    case playerLookup

    var isHub: Bool { self == .aramHub || self == .riftHub || self == .arenaHub }

    /// The map a page is about, if it is about one.
    var mode: AppGameMode? {
        switch self {
        case .aramHub, .aramMeta, .aramArchive: .aram
        case .riftHub, .riftMeta, .riftArchive: .summonersRift
        case .arenaHub, .arenaMeta, .arenaArchive: .arena
        case .squad, .challenges, .profile, .settings, .playerLookup: nil
        }
    }
}

extension AppState {
    var shellPage: ShellPage {
        if isShowingPlayerLookup { return .playerLookup }
        switch selectedSection {
        case .champSelect:
            if isInspectingOtherPlayer, champSelectSession == nil { return .playerLookup }
            return [.aramHub, .riftHub, .arenaHub][selectedMode.index]
        case .meta: return [.aramMeta, .riftMeta, .arenaMeta][selectedMode.index]
        case .archive: return [.aramArchive, .riftArchive, .arenaArchive][selectedMode.index]
        case .squad: return .squad
        case .challenges: return .challenges
        case .profile: return .profile
        case .settings: return .settings
        }
    }

    func isOpen(_ section: AppSection) -> Bool {
        // A picture of a theme shows its hub, whatever is open while it is drawn.
        if ArtLedger.current != nil { return section == .champSelect }
        return !isShowingPlayerLookup && selectedSection == section
    }

    func open(_ section: AppSection) {
        withAnimation(AppTheme.skin.select) {
            isShowingPlayerLookup = false
            selectedSection = section
        }
    }

    func open(_ mode: AppGameMode) {
        guard mode != selectedMode else { return }
        withAnimation(AppTheme.skin.select) { selectedMode = mode }
    }

    /// "In lobby", "Champ select" or "Client closed"
    var clientStatus: String { isConnected ? gameflowPhase.displayName.prefix(1) + gameflowPhase.displayName.dropFirst().lowercased() : "Client closed" }
    var premadeCount: Int { activeSessionPremades.isEmpty ? 0 : max(activeSessionPremades.names.count, activeSessionPremades.puuids.count) }
}

extension AppGameMode {
    var tabTitle: String { self == .aram ? "ARAM" : rawValue }
}

// MARK: - Bar

/// The top of the window in every skin but In Game, which has a console at the bottom instead.
struct ShellBar: View {
    @Environment(AppState.self) private var app
    @Binding var showsSearch: Bool
    @Binding var showsGuide: Bool
    @Namespace private var modes
    @Namespace private var sections

    enum Room { case wide, full, medium, tight }
    static let height: CGFloat = 54

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(.wide)
            row(.full)
            row(.medium)
            row(.tight)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
    }

    private func row(_ room: Room) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: 78, height: 1)
            Wordmark(showsName: room == .wide || room == .full)
            if room != .tight { StreakBadge().padding(.leading, 10) }
            Spacer(minLength: room == .tight ? 8 : 14)
            strip(room)
            Spacer(minLength: room == .tight ? 8 : 14)
            HStack(spacing: room == .tight ? 7 : 11) {
                SearchButton(isWide: room == .wide) { showsSearch = true }
                ClientButton(isWide: room == .wide, showsGuide: $showsGuide)
            }
        }
        .padding(.trailing, 16)
    }

    @ViewBuilder private func strip(_ room: Room) -> some View {
        let isMayhem = AppTheme.skin == .mayhem, gap: CGFloat = room == .tight ? (isMayhem ? 3 : 0) : (isMayhem ? 7 : 2)
        let maps = HStack(spacing: gap) {
            ForEach(AppGameMode.allCases) { mode in
                ShellTab(title: mode.tabTitle, mode: mode, showsTitle: room != .tight, isTight: room == .tight, isSelected: app.selectedMode == mode, namespace: modes) { app.open(mode) }
            }
        }
        let pages = HStack(spacing: gap) {
            ForEach(AppSection.allCases) { section in
                ShellTab(title: AppTheme.sentenceCase(section.rawValue), isTight: room == .tight, isSelected: app.isOpen(section), namespace: sections) { app.open(section) }
            }
        }
        switch AppTheme.skin {
        case .stainedGlass:
            HStack(spacing: room == .tight ? 8 : 16) { maps.skinTabStrip(); pages }
        case .bountyBoard:
            HStack(spacing: room == .tight ? 4 : 8) {
                maps
                SkinRule(axis: .vertical).frame(height: 18)
                pages
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background { SkinMaterial(spec: PlateSpec(kind: .panel, onGround: true, seed: 12)).environment(\.colorScheme, .light) }
            .overlay { Canvas { context, size in
                for x in [6.5, size.width - 6.5] { BountyCraft.nail(context, CGPoint(x: x, y: size.height / 2), 3.2) }
            }.allowsHitTesting(false) }
            .environment(\.colorScheme, .light)
        default:
            HStack(spacing: room == .tight ? 8 : 18) { maps; pages }
        }
    }
}

struct Wordmark: View {
    var showsName = true
    var size: CGFloat = 20

    var body: some View {
        let skin = AppTheme.skin
        HStack(spacing: 8) {
            PrismMark(size: size)
            if showsName {
                Text("Prismatic")
                    .font(AppTheme.title(size))
                    .foregroundStyle(AppTheme.inkPrimary)
                    .fixedSize()
                    .rotationEffect(.degrees(skin == .mayhem ? -3 : 0))
                    .overlay(alignment: .bottom) { if skin == .mayhem { SkinRule(.strong, color: MayhemCraft.cyan).offset(y: 5) } }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Prismatic")
    }
}

// MARK: - Tabs

private struct ShellTab: View {
    let title: String
    var mode: AppGameMode?
    var showsTitle = true
    var isTight = false
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var isHovered = false
    @State private var seed = SkinSeed.next()

    var body: some View {
        let skin = AppTheme.skin
        Button(action: action) {
            HStack(spacing: 6) {
                if let mode { MapGlyph(mode).frame(width: 14, height: 14) }
                if showsTitle { Text(title).lineLimit(1).fixedSize() }
            }
            .font(AppTheme.label(isTight ? 13 : 14))
            .foregroundStyle(ink(skin))
            .padding(.horizontal, mode == nil ? (isTight ? 6 : 10) : (isTight ? 7 : 11))
            .frame(height: skin == .stainedGlass && mode == nil ? 26 : 28)
            .background { ground(skin) }
            .rotationEffect(.degrees(skin == .mayhem ? Double(seed % 5) * 0.7 - 1.4 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in withAnimation(skin.touch) { isHovered = inside } }
        .modifier(TouchMotion(skin: skin, isHovered: isHovered && !isSelected, isPressed: false))
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func ink(_ skin: AppSkin) -> Color {
        let isMap = mode != nil
        switch skin {
        case .stainedGlass: return isSelected ? Color(hex: 0x17120C) : (isHovered ? AppTheme.accent : AppTheme.inkPrimary)
        case .arcana: return isSelected ? (isMap ? ArcanaCraft.ink : AppTheme.accent) : (isHovered ? AppTheme.accent : AppTheme.inkPrimary)
        case .bountyBoard: return isSelected ? BountyCraft.paper : BountyCraft.ink
        case .inGame: return isSelected ? AppTheme.accent : AppTheme.inkPrimary
        case .mayhem: return isSelected || isMap ? MayhemCraft.ink : MayhemCraft.white
        case .roster: return isSelected ? (isMap ? Color(hex: 0xFBF7EC) : AppTheme.inkPrimary) : (isHovered ? AppTheme.inkPrimary : AppTheme.inkSecondary)
        case .ionia: return isSelected ? (isMap ? Color(hex: 0xFFF7F0) : AppTheme.accent) : (isHovered ? AppTheme.accent : AppTheme.inkPrimary)
        case .piltover, .starGuardian: return isSelected ? (isMap ? .white : AppTheme.accent) : (isHovered ? AppTheme.accent : AppTheme.inkPrimary)
        case .shadowIsles, .freljord: return isSelected ? (isMap ? AppTheme.onAccent : AppTheme.accent) : (isHovered ? AppTheme.accent : AppTheme.inkPrimary)
        }
    }

    @ViewBuilder private func ground(_ skin: AppSkin) -> some View {
        let slides = skin == .arcana || skin == .roster || skin.realm != nil
        if isSelected, slides {
            canvas(skin).matchedGeometryEffect(id: "ground", in: namespace)
        } else if isSelected || isHovered || (skin == .mayhem && mode == nil) {
            canvas(skin).transition(.opacity)
        }
    }

    private func canvas(_ skin: AppSkin) -> some View {
        let isMap = mode != nil, on = isSelected, seed = seed
        return Canvas { context, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 10)
            switch skin {
            case .stainedGlass:
                guard on else { return }
                skin.craft.plate(context, isMap ? r.insetBy(dx: 0, dy: 1) : r, PlateSpec(kind: isMap ? .selected : .panel, onGround: !isMap, seed: seed))
            case .arcana:
                if isMap, on {
                    skin.craft.plate(context, r, PlateSpec(kind: .selected, onGround: true, seed: seed))
                } else {
                    // A star between two pen strokes.
                    let y = r.maxY - 1, m = r.midX, reach = min(r.width * 0.36, 26), gold = AppTheme.accent
                    context.stroke(SkinPath.line(CGPoint(x: m - reach, y: y), CGPoint(x: m - 6, y: y)), gold.opacity(on ? 1 : 0.6), 1.1)
                    context.stroke(SkinPath.line(CGPoint(x: m + 6, y: y), CGPoint(x: m + reach, y: y)), gold.opacity(on ? 1 : 0.6), 1.1)
                    if on { context.fill(SkinPath.star(CGPoint(x: m, y: y), 4.6), gold) }
                }
            case .bountyBoard:
                let block = r.insetBy(dx: 1, dy: 2)
                if on {
                    let paint = isMap ? (AppTheme.isTinted ? AppTheme.accentFill : BountyCraft.red) : BountyCraft.ink
                    context.worn(.stamp, in: block) { $0.fill(SkinPath.torn(block, seed: seed, rough: 0.6, step: 6), paint) }
                    context.fill(Path(block.insetBy(dx: 1, dy: 1)), paint.opacity(0.86))
                } else {
                    context.fill(Path(CGRect(x: r.minX + 8, y: r.maxY - 4.4, width: r.width - 16, height: 1.4)), BountyCraft.ink)
                }
            case .inGame:
                break
            case .mayhem:
                if on {
                    MayhemCraft.tape(context, r.insetBy(dx: 1, dy: 1), isMap ? (AppTheme.isTinted ? AppTheme.accentFill : MayhemCraft.yellow) : MayhemCraft.pink, seed: seed)
                } else if isMap {
                    context.stroke(SkinPath.freehand(r.at(0.12, 0.92), r.at(0.88, 0.90), seed: seed, wobble: 1.2), MayhemCraft.pink, 2.4, cap: .round)
                } else {
                    MayhemCraft.tape(context, r.insetBy(dx: 1, dy: 2), MayhemCraft.ink, seed: seed)
                }
            case .roster:
                if isMap, on {
                    skin.craft.plate(context, r, PlateSpec(kind: .selected, onGround: true, seed: seed))
                } else {
                    context.fill(Path(CGRect(x: r.minX + 9, y: r.maxY - (on ? 4 : 2.4), width: r.width - 18, height: on ? 4 : 1.4)), AppTheme.inkPrimary)
                }
            default:
                if let realm = skin.realm { RealmMarks.shellTab(context, r, isMap: isMap, on: on, seed: seed, realm, craft: skin.craft) }
            }
        }
        .padding(-10)
        .environment(\.colorScheme, skin == .stainedGlass || skin == .bountyBoard || skin == .mayhem ? .light : skin.groundScheme)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Search and client

struct SearchButton: View {
    let isWide: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                SkinGlyph(.search, size: 13)
                if isWide {
                    Text("Search")
                    Text("⌘K").foregroundStyle(AppTheme.inkMuted)
                }
            }
            .frame(minHeight: 15)
        }
        .buttonStyle(EditorialOutlineButtonStyle())
        .fixedSize()
        .help("Search champions, augments and players (⌘K)")
        .accessibilityLabel("Search")
    }
}

/// Says whether League is running. Opens the switches that belong to the client.
struct ClientButton: View {
    let isWide: Bool
    @Binding var showsGuide: Bool
    @Environment(AppState.self) private var app
    @State private var isOpen = false

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 7) {
                SkinLamp(isOn: app.isConnected, size: 11)
                if isWide {
                    if AppTheme.skin != .inGame, let session = app.champSelectSession {
                        SelectCountdown(session: session) { reading, _, isUrgent in Text("Champ select \(reading)").lineLimit(1).monospacedDigit().foregroundStyle(isUrgent ? AppTheme.loss : AppTheme.inkPrimary) }
                    } else {
                        Text(app.clientStatus).lineLimit(1)
                    }
                    if app.premadeCount > 0 { Text("+\(app.premadeCount)").foregroundStyle(AppTheme.premadeColor) }
                    if app.appearOfflineEnabled { SkinGlyph(.moon, size: 11) }
                }
            }
            .frame(minHeight: 15)
        }
        .buttonStyle(EditorialOutlineButtonStyle())
        .fixedSize()
        .help("League client: \(app.clientStatus)")
        .accessibilityLabel("League client, \(app.clientStatus)")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            ClientPanel(showsGuide: $showsGuide) { isOpen = false }.skinPopover()
        }
    }
}

/// A small light: glass with the sun behind it, sun or moon, a coin or the black spot, a gem, a scribble, a block.
struct SkinLamp: View {
    let isOn: Bool
    var color: Color = AppTheme.ally
    var size: CGFloat = 10

    var body: some View {
        let skin = AppTheme.skin, isOn = isOn, color = color
        Canvas { context, box in
            let r = CGRect(origin: .zero, size: box).insetBy(dx: 1, dy: 1), p = r.center, k = r.width / 2
            switch skin {
            case .stainedGlass:
                context.fill(Path(ellipseIn: r), GlassCraft.lead)
                context.fill(SkinPath.circle(p, k - 1.6), isOn ? AppTheme.fill(color) : Color(hex: 0x8C98B8))
                if isOn { context.fill(SkinPath.circle(CGPoint(x: p.x - k * 0.25, y: p.y - k * 0.3), k * 0.3), .white.opacity(0.75)) }
            case .arcana:
                if isOn { ArcanaCraft.sun(context, p, k, face: false, rays: 8, line: 0.8) } else { ArcanaCraft.moon(context, CGPoint(x: p.x + k * 0.2, y: p.y), k * 0.9, line: 0.8) }
            case .bountyBoard:
                if isOn { BountyCraft.coinRim(context, p, k - 0.6) } else { BountyCraft.spot(context, p, k - 1, seed: 4) }
            case .inGame:
                let gem = SkinPath.diamond(p, k, k)
                context.fill(gem, HudCraft.key)
                context.fill(SkinPath.diamond(p, k - 1.8, k - 1.8), isOn ? AppTheme.fill(color) : Color(hex: 0x56605F))
                context.stroke(gem, with: HudCraft.bronze(r, lit: isOn), lineWidth: 1)
            case .mayhem:
                context.stroke(SkinPath.ragged(p, k - 1.4, seed: 3, rough: 0.7, points: 12), AppTheme.inkPrimary, 1.6, join: .round)
                if isOn { context.fill(SkinPath.ragged(p, k - 1.6, seed: 5, rough: 1, points: 10), AppTheme.fill(color)) }
            case .roster:
                context.stroke(Path(r.insetBy(dx: 0.8, dy: 0.8)), AppTheme.inkPrimary, 1.6)
                if isOn { context.fill(Path(r.insetBy(dx: 1.6, dy: 1.6)), AppTheme.fill(color)) }
            default:
                if let realm = skin.realm { RealmMarks.lamp(context, r, isOn: isOn, color: color, realm) }
            }
        }
        .frame(width: size + 2, height: size + 2)
        .accessibilityHidden(true)
    }
}

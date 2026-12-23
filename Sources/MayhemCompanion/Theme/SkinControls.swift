import SwiftUI

private struct SkinFrameModifier: ViewModifier {
    let color: Color
    let width: CGFloat
    @State private var seed = SkinSeed.next()

    func body(content: Content) -> some View {
        let craft = AppTheme.skin.craft
        let isNeutral = color == .clear || color == AppTheme.hairline || color == AppTheme.hairlineStrong
        content
            .clipShape(PictureShape(skin: AppTheme.skin))
            .overlay {
                Canvas { context, size in
                    craft.pictureFrame(context, CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4), isNeutral ? nil : color, isLit: color == AppTheme.accent, seed: seed)
                }
                .padding(-4)
                .allowsHitTesting(false)
            }
    }
}

private struct PictureShape: Shape {
    let skin: AppSkin
    func path(in rect: CGRect) -> Path { skin.craft.pictureShape(rect) }
}

public extension View {
    /// Frames a picture the way the skin frames pictures. For plates of material use `skinPlate`.
    func cardEdge(_ color: Color = .clear, _ lineWidth: CGFloat = 1) -> some View {
        modifier(SkinFrameModifier(color: color, width: lineWidth))
    }

}

// MARK: - Empty pages

/// Shown when a page has nothing yet: a drawing from the skin, what is missing and how to get it.
public struct EmptyStage<Action: View>: View {
    let title: String
    let message: String
    @ViewBuilder let action: () -> Action
    @Environment(AppState.self) private var appState

    public init(_ title: String, message: String, @ViewBuilder action: @escaping () -> Action = { EmptyView() }) {
        self.title = title
        self.message = message
        self.action = action
    }

    public var body: some View {
        let craft = AppTheme.skin.craft, mode = appState.selectedMode
        VStack(spacing: 10) {
            Canvas { context, size in craft.emblem(context, CGRect(origin: .zero, size: size).insetBy(dx: 14, dy: 14), mode) }
                .frame(width: 214, height: 196)
                .accessibilityHidden(true)
            Text(title)
                .font(AppTheme.title(28))
                .foregroundStyle(AppTheme.inkPrimary)
            Text(message)
                .font(AppTheme.font(14))
                .foregroundStyle(AppTheme.inkSecondary)
                .frame(maxWidth: 420)
            action().padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 40)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
    }
}

/// The brand mark: one beam split into the three augment rarities, in the skin's own line.
public struct PrismMark: View {
    var size: CGFloat = 18
    public init() {}
    init(size: CGFloat) { self.size = size }

    public var body: some View {
        let skin = AppTheme.skin
        Canvas { context, box in
            let w = box.width, h = box.height
            func facet(_ points: [(CGFloat, CGFloat)], _ color: Color) {
                let path = SkinPath.polyline(points.map { CGPoint(x: w * $0.0, y: h * $0.1) }, closed: true)
                context.fill(path, with: .color(color))
                switch skin {
                case .stainedGlass: context.stroke(path, GlassCraft.lead, w * 0.09, join: .round)
                case .arcana: context.stroke(path, ArcanaCraft.ink, w * 0.07, join: .round)
                case .mayhem: context.stroke(path, MayhemCraft.ink, w * 0.08, join: .round)
                default: if let realm = skin.realm { RealmMarks.facet(context, path, w, realm) }
                }
            }
            switch skin {
            case .bountyBoard:
                facet([(0.47, 0.02), (0.47, 0.60), (0.02, 0.90)], AppTheme.inkPrimary)
                facet([(0.55, 0.02), (0.98, 0.90), (0.55, 0.60)], AppTheme.inkPrimary)
                facet([(0.08, 0.98), (0.50, 0.70), (0.92, 0.98)], AppTheme.inkPrimary)
            case .mayhem:
                facet([(0.50, 0.02), (0.50, 0.62), (0.02, 0.92)], MayhemCraft.cyan)
                facet([(0.50, 0.02), (0.98, 0.92), (0.50, 0.62)], MayhemCraft.pink)
                facet([(0.06, 0.98), (0.50, 0.70), (0.94, 0.98)], MayhemCraft.yellow)
            default:
                facet([(0.50, 0.02), (0.50, 0.62), (0.02, 0.92)], AppTheme.raritySilver)
                facet([(0.50, 0.02), (0.98, 0.92), (0.50, 0.62)], AppTheme.rarityPrismatic)
                facet([(0.06, 0.98), (0.50, 0.70), (0.94, 0.98)], AppTheme.rarityGold)
            }
        }
        .frame(width: size, height: size * 0.95)
        .accessibilityHidden(true)
    }
}

// MARK: - Tabs

/// The background of the chosen tab. Slides between tabs where the material could slide, appears in place where it could not.
struct SkinTabMaterial: View {
    let onGround: Bool
    @State private var seed = SkinSeed.next()

    var body: some View {
        let craft = AppTheme.skin.craft
        Canvas { context, size in
            craft.tab(context, CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8), onGround: onGround, seed: seed)
        }
        .padding(-8)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SkinTabModifier: ViewModifier {
    let isSelected: Bool
    let namespace: Namespace.ID?
    let id: String
    @Environment(\.skinDepth) private var depth
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let skin = AppTheme.skin
        content
            .environment(\.colorScheme, isSelected ? skin.craft.tabScheme(onGround: depth == 0, current: scheme) : scheme)
            .environment(\.skinDepth, depth + 1)
            .background {
                if isSelected {
                    let slides = skin == .arcana || skin == .inGame || skin == .roster || skin.realm != nil
                    if let namespace, slides {
                        SkinTabMaterial(onGround: depth == 0).matchedGeometryEffect(id: id, in: namespace)
                    } else {
                        SkinTabMaterial(onGround: depth == 0).transition(skin == .stainedGlass ? .opacity : .scale(scale: 1.35).combined(with: .opacity))
                    }
                }
            }
    }
}

extension View {
    /// Marks this label as the chosen one of a row.
    func skinTab(_ isSelected: Bool, namespace: Namespace.ID? = nil, id: String = "skin-tab") -> some View {
        modifier(SkinTabModifier(isSelected: isSelected, namespace: namespace, id: id))
    }

    /// What a row of tabs lies on. Cards, tape and the loading screen need nothing; glass, paper and the console do.
    @ViewBuilder func skinTabStrip() -> some View {
        switch AppTheme.skin {
        case .stainedGlass, .inGame, .piltover, .starGuardian, .freljord: skinPlate(AppTheme.surface, clips: false)
        case .bountyBoard: modifier(PaperStrip())
        case .arcana, .mayhem, .roster, .ionia, .shadowIsles: self
        }
    }
}

private struct PaperStrip: ViewModifier {
    @Environment(\.skinDepth) private var depth
    func body(content: Content) -> some View {
        if depth == 0 { content.padding(.horizontal, 4).padding(.vertical, 2).skinPlate(AppTheme.surface, clips: false) } else { content }
    }
}

/// One tab of a row.
struct SkinTabButton: View {
    let title: String
    let isSelected: Bool
    var horizontalPadding: CGFloat = 11
    var verticalPadding: CGFloat = 5
    var namespace: Namespace.ID?
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        let skin = AppTheme.skin
        Button { withAnimation(skin.select) { action() } } label: {
            SkinTabLabel(AppTheme.sentenceCase(title), isSelected: isSelected, isHovered: isHovered)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .skinTab(isSelected, namespace: namespace)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in withAnimation(skin.touch) { isHovered = inside } }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The wording of a tab in the skin's label face.
struct SkinTabLabel: View {
    let text: String
    let isSelected: Bool
    let isHovered: Bool
    var size: CGFloat = 13

    init(_ text: String, isSelected: Bool, isHovered: Bool, size: CGFloat = 13) {
        self.text = text
        self.isSelected = isSelected
        self.isHovered = isHovered
        self.size = size
    }

    var body: some View {
        let skin = AppTheme.skin
        Text(text)
            .font(AppTheme.label(size))
            .lineLimit(1)
            .foregroundStyle(isSelected || isHovered ? AppTheme.inkPrimary : AppTheme.inkSecondary)
            .overlay(alignment: .bottom) {
                // Hovering hints at what choosing would do.
                if isHovered, !isSelected {
                    switch skin {
                    case .mayhem: SkinRule(.strong, color: MayhemCraft.pink).offset(y: 4)
                    case .roster: Rectangle().fill(AppTheme.inkPrimary).frame(height: 1.5).offset(y: 3)
                    case .arcana, .stainedGlass: Rectangle().fill(AppTheme.accent.opacity(0.8)).frame(height: 1).offset(y: 3)
                    case .bountyBoard: Rectangle().fill(AppTheme.inkPrimary).frame(height: 1.2).offset(y: 2)
                    case .inGame: EmptyView()
                    case .ionia, .freljord: SkinRule(.strong, color: AppTheme.accent.opacity(0.6)).offset(y: 4)
                    case .piltover, .shadowIsles: Rectangle().fill(AppTheme.accent.opacity(0.8)).frame(height: 1).offset(y: 3)
                    case .starGuardian: Capsule().fill(StarlightCraft.pink).frame(height: 2.4).offset(y: 3)
                    }
                }
            }
    }
}

// MARK: - Buttons

/// The one main action of a view.
public struct EditorialPrimaryButtonStyle: ButtonStyle {
    let accentOverride: Color?

    public init(accent: Color? = nil) { accentOverride = accent }

    public func makeBody(configuration: Configuration) -> some View {
        // The skin's own highlight is not an override: every skin has its own idea of a main button.
        let color = accentOverride.flatMap { $0 == AppTheme.accent || $0 == AppTheme.accentFill ? nil : $0 }
        SkinButtonFace(label: configuration.label, isPressed: configuration.isPressed, isPrimary: true, color: color, foreground: nil)
            .fixedSize()
    }
}

public struct EditorialOutlineButtonStyle: ButtonStyle {
    let border: Color
    let foreground: Color

    public init(border: Color = .clear, foreground: Color = AppTheme.inkPrimary) {
        self.border = border
        self.foreground = foreground
    }

    public func makeBody(configuration: Configuration) -> some View {
        SkinButtonFace(label: configuration.label, isPressed: configuration.isPressed, isPrimary: false, color: nil, foreground: foreground)
    }
}

struct SkinButtonFace<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let isPrimary: Bool
    let color: Color?
    let foreground: Color?
    @State private var isHovered = false
    @State private var seed = SkinSeed.next()
    @Environment(\.controlSize) private var controlSize
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.skinDepth) private var depth
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let skin = AppTheme.skin, craft = skin.craft, size: CGFloat = controlSize == .large ? 17 : 13, isPainted = isPrimary && isEnabled
        let spec = ButtonSpec(isPrimary: isPainted, isHovered: isHovered && isEnabled, isPressed: isPressed, isEnabled: isEnabled, onGround: depth == 0, color: color, seed: seed)
        label
            .font(isPrimary && skin == .mayhem ? AppTheme.title(size + 2) : AppTheme.label(isPrimary ? size + 0.5 : size))
            .foregroundStyle(isPainted ? craft.buttonInk(spec) : (foreground ?? AppTheme.inkPrimary))
            .padding(.horizontal, isPrimary ? size + 2 : size - 1)
            .padding(.vertical, isPrimary ? size * 0.56 : size * 0.48)
            .background {
                Canvas { context, box in craft.button(context, CGRect(origin: .zero, size: box).insetBy(dx: 14, dy: 14), spec) }
                    .padding(-14)
                    .allowsHitTesting(false)
            }
            .environment(\.colorScheme, craft.buttonScheme(spec, current: scheme))
            .environment(\.skinDepth, depth + 1)
            .opacity(isEnabled ? 1 : 0.5)
            .saturation(isEnabled ? 1 : 0.2)
            .modifier(TouchMotion(skin: skin, isHovered: spec.isHovered, isPressed: isPressed))
            .contentShape(Rectangle())
            .onHover { inside in withAnimation(skin.touch) { isHovered = inside } }
            .animation(skin.touch, value: isPressed)
    }
}

/// How a thing gives under the pointer: cards lift, bills press flat, scraps twist.
struct TouchMotion: ViewModifier {
    let skin: AppSkin
    let isHovered: Bool
    let isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            switch skin {
            case .stainedGlass: content.brightness(isPressed ? -0.05 : 0)
            case .arcana: content.offset(y: isPressed ? 1 : (isHovered ? -3 : 0)).rotationEffect(.degrees(isHovered && !isPressed ? -0.8 : 0))
            case .bountyBoard: content.scaleEffect(isPressed ? 0.965 : 1)
            case .inGame: content.scaleEffect(isPressed ? 0.94 : 1)
            case .mayhem: content.rotationEffect(.degrees(isPressed ? 2.5 : (isHovered ? -2 : 0))).scaleEffect(isPressed ? 0.95 : (isHovered ? 1.04 : 1))
            case .roster: content.offset(y: isPressed ? 1 : 0)
            // A seal is pressed, a print goes into register, a lamp flickers, a sticker bounces, a board swings on its nail.
            case .ionia: content.scaleEffect(isPressed ? 0.95 : 1).rotationEffect(.degrees(isPressed ? -1 : 0))
            case .piltover: content.offset(x: isPressed ? 1.6 : 0, y: isPressed ? 1.6 : 0)
            case .shadowIsles: content.brightness(isPressed ? 0.12 : (isHovered ? 0.05 : 0))
            case .starGuardian: content.scaleEffect(isPressed ? 0.92 : (isHovered ? 1.05 : 1))
            case .freljord: content.offset(y: isPressed ? 1.5 : 0).rotationEffect(.degrees(isHovered && !isPressed ? -1.2 : 0), anchor: .top)
            }
        }
    }
}

// MARK: - Switch

/// The switch of the skin: panes, sun and moon, a coin, an ability slot, a tick or the loading bar.
struct SkinToggle: View, Animatable {
    private nonisolated var position: CGFloat
    private let height: CGFloat

    init(isOn: Bool, height: CGFloat = 20) {
        position = isOn ? 1 : 0
        self.height = height
    }

    nonisolated var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let craft = AppTheme.skin.craft, on = position
        Canvas { context, size in craft.toggle(context, CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5), on, seed: 11) }
            .frame(width: height * 1.9 + 10, height: height + 10)
            .padding(-5)
            .accessibilityHidden(true)
    }
}

// MARK: - Champion portraits

/// A champion's face the way the skin would carry it: roundel, small card, coin, ability slot, scrap or seat.
public struct ChampionAvatarView: View {
    let champion: ChampionSummary?
    let size: CGFloat
    let borderColor: Color?
    let monochrome: Bool
    @State private var seed = SkinSeed.next()

    public init(champion: ChampionSummary?, size: CGFloat = 44, borderColor: Color? = nil, monochrome: Bool = false) {
        self.champion = champion
        self.size = size
        self.borderColor = borderColor
        self.monochrome = monochrome
    }

    private var edge: Color? {
        guard let borderColor, borderColor != .clear, borderColor != AppTheme.hairline, borderColor != AppTheme.hairlineStrong else { return nil }
        return borderColor
    }

    public var body: some View {
        let lost = edge == AppTheme.loss
        ZStack {
            switch AppTheme.skin {
            case .stainedGlass: roundel
            case .arcana: card(lost: lost)
            case .bountyBoard: coin(lost: lost)
            case .inGame: slot
            case .mayhem: scrap(lost: lost)
            case .roster: seat
            default: if let realm = AppTheme.skin.realm { RealmAvatar(champion: champion, size: size, edge: edge, isLost: lost, seed: seed, realm: realm) }
            }
        }
        .frame(width: size, height: size)
        .saturation(monochrome ? 0.15 : 1)
        .opacity(monochrome ? 0.62 : 1)
        .accessibilityLabel(champion?.name ?? "Unknown champion")
    }

    @ViewBuilder private var face: some View {
        if champion == nil {
            Text("?").font(AppTheme.title(max(size * 0.42, 11))).foregroundStyle(AppTheme.inkMuted)
        } else {
            SkinIconArt(url: champion?.iconURL)
        }
    }

    private var roundel: some View {
        let ring = max(1.5, size * 0.055), lead = max(1.2, size * 0.05)
        return ZStack {
            Circle().fill(GlassCraft.lead)
            Circle().fill(edge ?? GlassCraft.stoneLight).padding(lead * 0.8)
            Circle().fill(GlassCraft.lead).padding(lead * 0.8 + ring)
            face.clipShape(Circle()).padding(lead * 1.5 + ring)
        }
    }

    private func card(lost: Bool) -> some View {
        let mat = max(1.4, size * 0.055), corner = max(1.5, size * 0.09)
        return ZStack {
            RoundedRectangle(cornerRadius: corner).fill(Color(hex: 0xF6EDD2))
            Rectangle().fill(ArcanaCraft.ink).padding(mat)
            face.rotationEffect(.degrees(lost ? 180 : 0)).clipped().padding(mat + max(0.8, size * 0.025))
        }
        .overlay { RoundedRectangle(cornerRadius: corner).strokeBorder(edge ?? ArcanaCraft.ink.opacity(0.75), lineWidth: edge == nil ? 0.8 : max(1.5, size * 0.05)) }
    }

    private func coin(lost: Bool) -> some View {
        let r = size / 2, seed = seed
        return ZStack {
            Canvas { context, box in
                let p = CGPoint(x: box.width / 2, y: box.height / 2)
                if lost { BountyCraft.spot(context, p, r - 1, seed: seed) } else { BountyCraft.coinRim(context, p, r - 1) }
            }
            .padding(-4)
            if lost {
                SkinIconArt(url: champion?.iconURL, tint: 0xBDB39B).clipShape(Circle()).padding(size * 0.09)
            } else {
                face.opacity(0.92).clipShape(Circle()).padding(size * 0.12)
            }
        }
        .overlay { if let edge, !lost, edge != AppTheme.win { Circle().strokeBorder(edge, lineWidth: max(1.5, size * 0.06)) } }
    }

    private var slot: some View {
        let cut = size * 0.09, line = max(1, size * 0.045), edge = edge
        let shape = CutShape(cut: cut)
        return ZStack {
            shape.fill(Color(hex: 0x0D1518))
            face.clipShape(shape)
            LinearGradient(colors: [.white.opacity(0.14), .clear, .black.opacity(0.28)], startPoint: .top, endPoint: .bottom).clipShape(shape)
        }
        .overlay {
            shape.inset(by: line * 0.4).stroke(HudCraft.key, lineWidth: line * 2.2)
            if let edge {
                shape.inset(by: line * 0.6).stroke(edge, lineWidth: line * 1.3)
            } else {
                shape.inset(by: line * 0.6).stroke(LinearGradient(gradient: HudCraft.bronzeStops, startPoint: .top, endPoint: .bottom), lineWidth: line)
            }
        }
    }

    private func scrap(lost: Bool) -> some View {
        let paper: Color = edge == nil ? MayhemCraft.white : (edge == AppTheme.win ? MayhemCraft.cyan : (lost ? MayhemCraft.white : (edge == AppTheme.accent ? MayhemCraft.yellow : edge!)))
        let shape = TornShape(seed: seed, rough: max(0.7, size * 0.028)), seed = seed, size = size
        return ZStack {
            shape.fill(paper)
            face.clipShape(shape)
        }
        .overlay { shape.stroke(.white, lineWidth: max(1.2, size * 0.05)) }
        .overlay {
            if lost, size >= 20 {
                Canvas { context, box in
                    MayhemCraft.cross(context, CGPoint(x: box.width / 2, y: box.height / 2), box.width * 0.27, max(2, size * 0.1), MayhemCraft.pink, seed: seed)
                }
                .padding(-size * 0.16)
            }
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 1, x: 1, y: 1.5)
        .rotationEffect(.degrees(Double(seed % 7) - 3))
    }

    private var seat: some View {
        ZStack(alignment: .top) {
            RosterCraft.navy
            face.clipped()
            Rectangle().fill(edge ?? RosterCraft.navy).frame(height: max(2, size * 0.09))
        }
        .clipped()
    }
}

struct CutShape: InsettableShape {
    var cut: CGFloat
    var amount: CGFloat = 0
    func inset(by amount: CGFloat) -> CutShape { CutShape(cut: cut, amount: self.amount + amount) }
    func path(in rect: CGRect) -> Path { SkinPath.cut(rect.insetBy(dx: amount, dy: amount), cut) }
}

struct TornShape: Shape {
    let seed: Int
    var rough: CGFloat = 1.6
    var step: CGFloat = 8
    func path(in rect: CGRect) -> Path { SkinPath.torn(rect, seed: seed, rough: rough, step: step) }
}

/// Augments, items, runes and spells: the game's icon in the skin's setting.
struct SkinBadge: View {
    let url: URL?
    var size: CGFloat = 32
    var color: Color = AppTheme.inkMuted
    /// Augment icons are white line art on nothing; items are full pictures.
    var isLineArt = true

    var body: some View {
        let skin = AppTheme.skin
        let art = CachedRemoteImage(url: url, contentMode: .fit) { SkinGlyph(.spark, size: size * 0.4).foregroundStyle(Color.white.opacity(0.8)) }
        ZStack {
            switch skin {
            case .stainedGlass:
                Circle().fill(GlassCraft.lead)
                Circle().fill(color).overlay { Circle().fill(LinearGradient(colors: [.white.opacity(0.32), .clear, .black.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing)) }.padding(size * 0.07)
                art.padding(size * (isLineArt ? 0.17 : 0.12)).clipShape(Circle())
            case .arcana:
                Circle().fill(ArcanaCraft.ink)
                Circle().fill(color).padding(size * 0.05)
                Circle().strokeBorder(Color(hex: 0xF3E8CA), lineWidth: max(0.8, size * 0.03)).padding(size * 0.10)
                art.padding(size * (isLineArt ? 0.18 : 0.14)).clipShape(Circle())
            case .bountyBoard:
                Circle().fill(BountyCraft.ink)
                art.saturation(0).padding(size * 0.12).clipShape(Circle())
            case .inGame:
                let shape = CutShape(cut: size * 0.12)
                shape.fill(LinearGradient(colors: [color.opacity(0.55), Color(hex: 0x0B1115)], startPoint: .top, endPoint: .bottom))
                art.padding(size * (isLineArt ? 0.12 : 0.06)).clipShape(shape)
                shape.inset(by: 0.6).stroke(HudCraft.key, lineWidth: 2.4)
                shape.inset(by: 0.8).stroke(LinearGradient(gradient: HudCraft.bronzeStops, startPoint: .top, endPoint: .bottom), lineWidth: 1.2)
            case .mayhem:
                Circle().fill(MayhemCraft.ink)
                art.saturation(0).padding(size * 0.14).clipShape(Circle())
                Canvas { context, box in
                    let r = box.width / 2 - 2
                    context.worn(.marker, in: CGRect(origin: .zero, size: box)) { $0.stroke(SkinPath.ragged(CGPoint(x: box.width / 2, y: box.height / 2), r, seed: 5, rough: 0.7, points: 18), color, max(1.6, box.width * 0.07), join: .round) }
                }
                .padding(-2)
            case .roster:
                Circle().fill(RosterCraft.navy)
                art.padding(size * 0.10).clipShape(Circle())
            default:
                if let realm = skin.realm { RealmBadge(size: size, color: color, isLineArt: isLineArt, realm: realm, art: art) }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Headings and tags

struct SkinHeading: View {
    let text: String
    var size: CGFloat = 15
    /// Arcana puts a star in front, unless a picture stands there already.
    var hasStar = true

    init(_ text: String, size: CGFloat = 15, hasStar: Bool = true) {
        self.text = text
        self.size = size
        self.hasStar = hasStar
    }

    var body: some View {
        switch AppTheme.skin {
        case .stainedGlass:
            Text(text).font(AppTheme.title(size + 2)).foregroundStyle(AppTheme.inkPrimary)
        case .arcana:
            HStack(spacing: 7) {
                if hasStar {
                    Canvas { context, box in
                        let star = SkinPath.star(CGPoint(x: box.width / 2, y: box.height / 2), box.width / 2 - 0.8)
                        context.fill(star, ArcanaCraft.gold)
                        context.stroke(star, ArcanaCraft.ink, 0.9, join: .round)
                    }
                    .frame(width: size * 0.8, height: size * 0.8)
                }
                Text(text).font(AppTheme.label(size)).foregroundStyle(AppTheme.inkPrimary)
            }
        case .bountyBoard:
            Text(text).textCase(.uppercase).font(AppTheme.label(size + 2)).foregroundStyle(AppTheme.inkPrimary)
        case .inGame:
            Text(text).font(AppTheme.label(size + 1)).foregroundStyle(AppTheme.accent)
        case .mayhem:
            Text(text).font(AppTheme.title(size + 2)).foregroundStyle(AppTheme.inkPrimary)
                .padding(.bottom, 3)
                .overlay(alignment: .bottom) { SkinRule(.strong) }
        case .roster:
            Text(text).font(AppTheme.label(size + 0.5)).foregroundStyle(AppTheme.inkPrimary)
        default:
            if let realm = AppTheme.skin.realm { RealmHeading(text: text, size: size, hasSign: hasStar, realm: realm) }
        }
    }
}

public struct EditorialTag: View {
    let text: String
    let color: Color
    let filled: Bool
    @State private var seed = SkinSeed.next()
    @Environment(\.colorScheme) private var scheme

    public init(_ text: String, color: Color = AppTheme.accent, filled: Bool = false) {
        self.text = text
        self.color = color
        self.filled = filled
    }

    public var body: some View {
        let skin = AppTheme.skin, craft = skin.craft
        let inner = craft.tagScheme(filled: filled, current: scheme)
        Text(AppTheme.sentenceCase(AppTheme.cleanLabel(text)))
            .font(AppTheme.label(11.5))
            .lineLimit(1)
            .foregroundStyle(ink(skin))
            .padding(.horizontal, skin == .roster ? 8 : 7)
            .padding(.vertical, 2.5)
            .background {
                Canvas { context, size in craft.tag(context, CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4), color, filled: filled, seed: seed) }
                    .padding(-4)
                    .allowsHitTesting(false)
            }
            .environment(\.colorScheme, inner)
    }

    private func ink(_ skin: AppSkin) -> Color {
        guard filled else { return skin == .mayhem || (skin == .stainedGlass && scheme == .light) ? AppTheme.inkPrimary : color }
        if color == AppTheme.accent, skin == .bountyBoard || skin == .roster { return Color(hex: 0xFBF7EC) }
        return AppTheme.ink(on: color)
    }
}

// MARK: - Champion banner

/// The champion next to the words: in a window, on a card, as a poster portrait, as a photocopy. The console and the loading screen
/// show the whole painting behind the words instead.
struct SkinBanner<Content: View>: View {
    let champion: ChampionSummary?
    var height: CGFloat = 196
    @ViewBuilder let content: () -> Content
    @State private var seed = SkinSeed.next()

    var body: some View {
        let skin = AppTheme.skin, isScene = skin == .inGame || skin == .roster
        HStack(spacing: 0) {
            content()
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .bottomLeading)
                .layoutPriority(1)
            if !isScene {
                SkinPortrait(champion: champion, seed: seed)
                    .frame(minWidth: height * 0.8, idealWidth: height * 1.7, maxWidth: height * 1.7)
                    .frame(height: height)
            }
        }
        .frame(height: height)
        .environment(\.skinDepth, 1)
        .environment(\.colorScheme, isScene ? .dark : .light)
        .background { SkinBannerGround(champion: champion, seed: seed) }
    }
}

/// What lies behind a banner: the skin's sheet, or the painting where the skin shows it whole.
struct SkinBannerGround: View {
    let champion: ChampionSummary?
    let seed: Int

    var body: some View {
        switch AppTheme.skin {
        case .inGame:
            ZStack {
                SkinArt(champion: champion, framing: .scene, isPlain: true)
                LinearGradient(stops: [.init(color: Color(hex: 0x05080A, alpha: 0.92), location: 0), .init(color: Color(hex: 0x05080A, alpha: 0.55), location: 0.42), .init(color: .clear, location: 0.8)], startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [.clear, Color(hex: 0x05080A, alpha: 0.75)], startPoint: .center, endPoint: .bottom)
            }
            .clipShape(CutShape(cut: 10))
            .overlay { Canvas { context, box in
                let r = CGRect(origin: .zero, size: box).insetBy(dx: 1.6, dy: 1.6), path = SkinPath.cut(r, 10)
                context.rim(path, .black.opacity(0.6), width: 14, blur: 4)
                context.stroke(path, HudCraft.key, 6)
                context.stroke(path, with: HudCraft.bronze(r), lineWidth: 3)
            } }
            .shadow(color: .black.opacity(0.6), radius: 8, y: 5)
            .accessibilityHidden(true)
        case .roster:
            ZStack(alignment: .top) {
                SkinArt(champion: champion, framing: .scene)
                LinearGradient(stops: [.init(color: Color(hex: 0x0E1820, alpha: 0.88), location: 0), .init(color: Color(hex: 0x0E1820, alpha: 0.35), location: 0.5), .init(color: .clear, location: 0.85)], startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [.clear, Color(hex: 0x0E1820, alpha: 0.7)], startPoint: .center, endPoint: .bottom)
                Rectangle().fill(RosterCraft.gold).frame(height: 5)
            }
            .accessibilityHidden(true)
        default:
            SkinMaterial(spec: PlateSpec(kind: .panel, onGround: true, seed: seed))
        }
    }
}

/// Head and shoulders in the skin's own kind of frame.
struct SkinPortrait: View {
    let champion: ChampionSummary?
    var framing: ArtFraming = .bust
    let seed: Int

    var body: some View {
        let seed = seed
        switch AppTheme.skin {
        case .stainedGlass:
            SkinArt(champion: champion, framing: framing)
                .overlay { Canvas { context, box in
                    let r = CGRect(origin: .zero, size: box), path = Self.window(r)
                    GlassWork.border(context, path, width: 8, first: .glassGold, second: .glassRed)
                    context.stroke(path, GlassCraft.lead, 5)
                } }
                .clipShape(WindowShape())
        case .arcana:
            SkinArt(champion: champion, framing: framing)
                .overlay { Rectangle().strokeBorder(ArcanaCraft.ink, lineWidth: 1.8) }
                .padding(EdgeInsets(top: 13, leading: 0, bottom: 13, trailing: 13))
        case .bountyBoard:
            SkinArt(champion: champion, framing: framing)
                .overlay { Rectangle().strokeBorder(BountyCraft.ink, lineWidth: 2.4) }
                .padding(5)
                .overlay { Rectangle().strokeBorder(BountyCraft.ink, lineWidth: 1) }
                .padding(EdgeInsets(top: 15, leading: 0, bottom: 15, trailing: 18))
        case .inGame, .roster:
            SkinArt(champion: champion, framing: framing).cardEdge()
        case .mayhem:
            ZStack {
                Canvas { context, box in
                    context.swash(CGRect(x: -10, y: 12, width: box.width + 4, height: box.height - 24), strokes: max(3, Int(box.height / 46)), MayhemCraft.yellow, seed: seed, slant: 0.05)
                }
                SkinArt(champion: champion, framing: framing).padding(EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8))
            }
        case .ionia:
            SkinArt(champion: champion, framing: framing).padding(EdgeInsets(top: 12, leading: 4, bottom: 6, trailing: 10))
        case .piltover, .shadowIsles, .starGuardian, .freljord:
            SkinArt(champion: champion, framing: framing).cardEdge().padding(EdgeInsets(top: 15, leading: 0, bottom: 14, trailing: 15))
        }
    }

    nonisolated static func window(_ r: CGRect) -> Path { UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 13).path(in: r) }

    private struct WindowShape: Shape {
        func path(in rect: CGRect) -> Path { SkinPortrait.window(rect) }
    }
}

/// Glass details shared by windows and banners.
enum GlassWork {
    /// A band of small coloured panes that follows the inside of an opening.
    static func border(_ c: GraphicsContext, _ path: Path, width: CGFloat, first: SkinTexture = .glassRed, second: SkinTexture = .glassBlue) {
        var layer = c
        layer.clip(to: path)
        let bounds = path.boundingRect, outer = width * 2 + 4, pane = max(9, width * 1.7)
        layer.stroke(path, GlassCraft.lead, outer + 3)
        for (i, texture) in [first, second].enumerated() {
            layer.drawLayer { l in
                l.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: outer - 1, dash: [pane, pane], dashPhase: i == 0 ? 0 : pane))
                l.blendMode = .sourceIn
                l.draw(texture.image, in: bounds.insetBy(dx: -30, dy: -30))
            }
        }
        layer.stroke(path, with: .color(GlassCraft.lead), style: StrokeStyle(lineWidth: outer, dash: [1.8, pane - 1.8], dashPhase: 0.9))
        layer.stroke(path, GlassCraft.lead, outer - width * 2 + 2)
    }
}

enum SkinBadgeColor {
    static func fill(_ rarity: AugmentRarity?) -> Color {
        switch rarity {
        case .silver: return Color(hex: 0x7F8C98)
        case .gold: return Color(hex: 0xC98412)
        case .prismatic: return Color(hex: 0x7B3FB5)
        case nil: return Color(hex: 0x4A4F55)
        }
    }
}

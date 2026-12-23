import SwiftUI

/// What one plate looks like: which material, where it lies and what its edge says.
struct PlateSpec: Equatable {
    enum Kind: Equatable {
        /// A sheet of the skin's main material.
        case panel
        /// A quieter area, on a sheet or directly on the ground.
        case field
        /// A dark recess.
        case well
        /// The chosen one of several.
        case selected
    }

    var kind: Kind
    var onGround = true
    /// An outline that carries meaning (won, lost, yours). Neutral outlines are left to the material.
    var edge: Color?
    var edgeWidth: CGFloat = 1
    /// The edge is the skin's highlight.
    var isLit = false
    /// A wash of colour over the material.
    var wash: Color?
    var seed = 0
}

/// Shares of a bar, left to right.
struct MeterPart: Equatable {
    var share: CGFloat
    var color: Color
}

struct ButtonSpec: Equatable {
    var isPrimary: Bool
    var isHovered = false
    var isPressed = false
    var isEnabled = true
    var onGround = true
    /// A colour other than the skin's own highlight.
    var color: Color?
    var seed = 0
}

/// Draws one skin. Every part of the interface that has a material asks its craft for it.
protocol SkinCraft: Sendable {
    /// Whether content on this plate uses the inks for light or for dark ground.
    func scheme(_ spec: PlateSpec, current: ColorScheme) -> ColorScheme
    /// How far shadows, nails and tape reach outside the frame.
    func bleed(_ spec: PlateSpec) -> CGFloat
    /// The content is clipped this far inside the frame, so pictures never cover the edge of the material.
    func clipInset(_ spec: PlateSpec) -> CGFloat
    func plate(_ c: GraphicsContext, _ r: CGRect, _ spec: PlateSpec)

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { get }
    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int)

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int)

    func buttonScheme(_ spec: ButtonSpec, current: ColorScheme) -> ColorScheme
    func button(_ c: GraphicsContext, _ r: CGRect, _ spec: ButtonSpec)
    func buttonInk(_ spec: ButtonSpec) -> Color

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int)

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme
    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int)

    /// The outline a picture is cut to, and what goes around it.
    func pictureShape(_ r: CGRect) -> Path
    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int)

    /// The chosen tab in a row of tabs.
    func tab(_ c: GraphicsContext, _ r: CGRect, onGround: Bool, seed: Int)
    func tabScheme(onGround: Bool, current: ColorScheme) -> ColorScheme

    /// Everything behind the panels.
    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode)
    /// The drawing on an empty page.
    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode)
}

extension SkinCraft {
    func buttonInk(_ spec: ButtonSpec) -> Color { spec.isPrimary ? AppTheme.onAccent : AppTheme.inkPrimary }
    func tab(_ c: GraphicsContext, _ r: CGRect, onGround: Bool, seed: Int) { plate(c, r, PlateSpec(kind: .selected, onGround: onGround, seed: seed)) }
    func tabScheme(onGround: Bool, current: ColorScheme) -> ColorScheme { scheme(PlateSpec(kind: .selected, onGround: onGround), current: current) }
}

extension AppSkin {
    var craft: any SkinCraft {
        switch self {
        case .stainedGlass: return GlassCraft()
        case .arcana: return ArcanaCraft()
        case .bountyBoard: return BountyCraft()
        case .inGame: return HudCraft()
        case .mayhem: return MayhemCraft()
        case .roster: return RosterCraft()
        case .ionia: return IoniaCraft()
        case .piltover: return PiltoverCraft()
        case .shadowIsles: return IslesCraft()
        case .starGuardian: return StarlightCraft()
        case .freljord: return FreljordCraft()
        }
    }
}

// MARK: - Environment

private struct SkinDepthKey: EnvironmentKey { static let defaultValue = 0 }
private struct SkinGroundPaintedKey: EnvironmentKey { static let defaultValue = false }
private struct SkinIsStillKey: EnvironmentKey { static let defaultValue = false }
private struct PageModeKey: EnvironmentKey { static let defaultValue: AppGameMode? = nil }

extension EnvironmentValues {
    /// How many plates this view already lies on. A panel on a panel turns into a field.
    var skinDepth: Int {
        get { self[SkinDepthKey.self] }
        set { self[SkinDepthKey.self] = newValue }
    }

    /// The map a page belongs to. While it is leaving, the app has already moved on to another one.
    var pageMode: AppGameMode? {
        get { self[PageModeKey.self] }
        set { self[PageModeKey.self] = newValue }
    }

    /// The window has painted its ground, so pages stay clear.
    var skinGroundIsPainted: Bool {
        get { self[SkinGroundPaintedKey.self] }
        set { self[SkinGroundPaintedKey.self] = newValue }
    }

    /// No openings and no ambient movement: for previews and pictures of the interface.
    var skinIsStill: Bool {
        get { self[SkinIsStillKey.self] }
        set { self[SkinIsStillKey.self] = newValue }
    }
}

// MARK: - Plates

private struct SkinPlateModifier: ViewModifier {
    let ground: Color
    let edge: Color
    let edgeWidth: CGFloat
    let clips: Bool
    let isLong: Bool
    @Environment(\.skinDepth) private var depth
    @Environment(\.colorScheme) private var scheme
    @State private var seed = SkinSeed.next()

    private var spec: PlateSpec? {
        let neutral = edge == .clear || edge == AppTheme.hairline || edge == AppTheme.hairlineStrong
        var spec = PlateSpec(kind: .panel, onGround: depth == 0, seed: seed)
        if !neutral {
            spec.edge = edge
            spec.edgeWidth = edgeWidth
            spec.isLit = edge == AppTheme.accent
        }
        if ground == AppTheme.panel {
            spec.kind = depth == 0 ? .panel : .field
        } else if ground == AppTheme.surface {
            spec.kind = .field
        } else if ground == AppTheme.canvas {
            spec.kind = .well
        } else if ground == AppTheme.surfaceHover || ground == AppTheme.hairlineStrong {
            spec.kind = .selected
        } else if ground == .clear {
            return spec.edge == nil ? nil : { var s = spec; s.kind = .field; s.wash = nil; return s }()
        } else {
            spec.kind = .field
            spec.wash = ground
        }
        return spec
    }

    func body(content: Content) -> some View {
        let craft = AppTheme.skin.craft
        let spec = spec
        let inner = spec.map { craft.scheme($0, current: scheme) } ?? scheme
        content
            .environment(\.skinDepth, spec == nil ? depth : depth + 1)
            .environment(\.colorScheme, inner)
            .clipShape(PlateClip(inset: clips ? (spec.map(craft.clipInset) ?? 0) : -400))
            .background {
                if let spec { SkinMaterial(spec: spec).environment(\.colorScheme, inner) }
            }
            .modifier(PlateEntrance(isActive: depth == 0 && spec != nil, isLong: isLong))
    }
}

private struct PlateClip: Shape {
    let inset: CGFloat
    func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: min(inset, rect.width / 2), dy: min(inset, rect.height / 2))) }
}

/// The material alone, for places that need it behind something custom.
struct SkinMaterial: View {
    let spec: PlateSpec

    var body: some View {
        let craft = AppTheme.skin.craft
        let bleed = craft.bleed(spec)
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width + bleed * 2, height: geo.size.height + bleed * 2)
            if full.height <= Self.slice * 1.5 {
                Canvas { context, _ in craft.plate(context, CGRect(origin: .zero, size: full).insetBy(dx: bleed, dy: bleed), spec) }
                    .frame(width: full.width, height: full.height)
                    .offset(x: -bleed, y: -bleed)
            } else {
                // One picture as tall as a long list would not fit in memory, so it is drawn in slices as they scroll into view.
                LazyVStack(spacing: 0) {
                    ForEach(0..<Int((full.height / Self.slice).rounded(.up)), id: \.self) { i in
                        let top = CGFloat(i) * Self.slice
                        Canvas { context, _ in
                            var context = context
                            context.translateBy(x: 0, y: -top)
                            craft.plate(context, CGRect(origin: .zero, size: full).insetBy(dx: bleed, dy: bleed), spec)
                        }
                        .frame(width: full.width, height: min(Self.slice, full.height - top))
                    }
                }
                .frame(width: full.width, height: full.height, alignment: .top)
                .offset(x: -bleed, y: -bleed)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let slice: CGFloat = 900
}

extension View {
    /// Lays the view on the skin's material. The colour says which: `panel`, `surface`, `canvas`, a selected fill, or a wash of meaning.
    /// Sheets that hold a lazy list or grid say so with `isLong`.
    func skinPlate(_ ground: Color, _ edge: Color = .clear, _ edgeWidth: CGFloat = 1, clips: Bool = true, isLong: Bool = false) -> some View {
        modifier(SkinPlateModifier(ground: ground, edge: edge, edgeWidth: edgeWidth, clips: clips, isLong: isLong))
    }

    /// A row in a table: no material of its own, a quiet line below, and a wash when it is open or chosen.
    func skinRow(_ ground: Color = .clear, line: Bool = true) -> some View {
        background {
            let shown = ground == .clear || ground == AppTheme.panel || ground == AppTheme.canvas
            Rectangle().fill(shown ? Color.clear : (ground == AppTheme.hairlineStrong ? AppTheme.surfaceHover : ground).opacity(0.7))
        }
        .overlay(alignment: .bottom) { if line { SkinRule() } }
    }

    /// The page's own background. Clear inside the main window, painted in sheets and separate windows.
    func skinGround() -> some View { modifier(SkinGroundModifier()) }
}

private struct SkinGroundModifier: ViewModifier {
    @Environment(\.skinGroundIsPainted) private var isPainted

    func body(content: Content) -> some View {
        if isPainted {
            content
        } else {
            content
                .environment(\.skinGroundIsPainted, true)
                .environment(\.colorScheme, AppTheme.skin.groundScheme)
                .background { SkinGround().environment(\.colorScheme, AppTheme.skin.groundScheme) }
        }
    }
}

/// The wall, cloth, deck or ice behind everything.
struct SkinGround: View {
    /// Given while maps change: the ground that leaves must not turn into the one that comes.
    var mode: AppGameMode?
    /// Whether a hub lies in front of it. The regions show their whole world then.
    var isNear = false

    var body: some View {
        let state = ThemeState.shared
        let skin = state.skin, craft = skin.craft, mode = mode ?? state.mode, hour = DayClock.shared.shown
        ZStack {
            Canvas(opaque: true) { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), state.palette(mode).canvas)
                craft.ground(context, size, mode)
                if skin.realm == nil { Daylight.paint(context, size, skin, mode, hour) }
            }
            if let realm = skin.realm {
                RealmGround(realm: realm, mode: mode, isNear: isNear)
                if hour != nil { Canvas { context, size in Daylight.paint(context, size, skin, mode, hour) } }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Rules

/// A divider in the skin's own line: a lead came, a printer's rule, a strip of bronze, a pen stroke.
struct SkinRule: View {
    enum Weight { case thin, strong }
    var weight: Weight = .thin
    var axis: Axis = .horizontal
    var color: Color?
    @State private var seed = SkinSeed.next()

    init(_ weight: Weight = .thin, axis: Axis = .horizontal, color: Color? = nil) {
        self.weight = weight
        self.axis = axis
        self.color = color
    }

    var body: some View {
        let craft = AppTheme.skin.craft
        let t = weight == .strong ? craft.ruleThickness.strong : craft.ruleThickness.thin
        Canvas { context, size in
            craft.rule(context, CGRect(origin: .zero, size: size).insetBy(dx: axis == .horizontal ? 0 : 3, dy: axis == .horizontal ? 3 : 0), isStrong: weight == .strong, isVertical: axis == .vertical, color: color, seed: seed)
        }
        .padding(axis == .horizontal ? .vertical : .horizontal, -3)
        .frame(width: axis == .vertical ? t : nil, height: axis == .horizontal ? t : nil)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Meters

/// A share of something: panes of glass, stars, an inked box, a health bar, a brush stroke or a flat block.
struct SkinMeter: View {
    let parts: [MeterPart]
    var segments = 10
    var centerTick = false
    @State private var seed = SkinSeed.next()

    init(_ fraction: Double, color: Color = AppTheme.accent, segments: Int = 10, centerTick: Bool = false) {
        parts = [MeterPart(share: CGFloat(fraction.isFinite ? min(max(fraction, 0), 1) : 0), color: color)]
        self.segments = max(4, segments)
        self.centerTick = centerTick
    }

    init(parts: [(Double, Color)], segments: Int = 10) {
        self.parts = parts.map { MeterPart(share: CGFloat($0.0.isFinite ? max($0.0, 0) : 0), color: $0.1) }
        self.segments = segments
    }

    var body: some View {
        let craft = AppTheme.skin.craft
        Canvas { context, size in
            craft.meter(context, CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4), parts, segments: segments, centerTick: centerTick, seed: seed)
        }
        .padding(-4)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int(((parts.first?.share ?? 0) * 100).rounded())) percent"))
    }
}

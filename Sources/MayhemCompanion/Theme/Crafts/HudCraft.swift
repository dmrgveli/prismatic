import SwiftUI

/// The match interface: slate plates with cut corners, bevelled bronze, health bars and ability slots.
struct HudCraft: SkinCraft {
    static let key = Color(hex: 0x07090A)
    static let bronzeStops = Gradient(stops: [
        .init(color: Color(hex: 0xF3DEA4), location: 0), .init(color: Color(hex: 0xB98F4B), location: 0.28),
        .init(color: Color(hex: 0x7D5A29), location: 0.62), .init(color: Color(hex: 0x4B3417), location: 1)
    ])
    static let litStops = Gradient(stops: [
        .init(color: Color(hex: 0xFFF3C8), location: 0), .init(color: Color(hex: 0xE8B94F), location: 0.45), .init(color: Color(hex: 0x9A6A1C), location: 1)
    ])

    static func bronze(_ r: CGRect, lit: Bool = false) -> GraphicsContext.Shading {
        .linearGradient(lit ? litStops : bronzeStops, startPoint: r.origin, endPoint: CGPoint(x: r.minX, y: r.maxY))
    }

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme { .dark }
    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround && s.kind == .panel ? 16 : 3 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 1.5 : 1 }

    /// A framed plate of slate. The hub and the shell build their consoles from the same call.
    static func frame(_ c: GraphicsContext, _ path: Path, _ r: CGRect, metal: CGFloat = 2.6, lit: Bool = false, shadow: Bool = true, opacity: Double = 0.97, seed: Int = 0, fill: Color? = nil) {
        if shadow { c.shadow(path, .black.opacity(0.7), blur: 8, y: 6) }
        if let fill {
            c.fill(path, fill)
        } else {
            let state = ThemeState.shared
            c.fill(path, AppTheme.panel.opacity(opacity))
            c.texture(.slate, in: path, bounds: r, opacity: opacity * 0.9, seed: seed, tint: state.mode == .aram ? nil : state.palette.night.raised)
        }
        c.fill(path, with: .linearGradient(Gradient(stops: [
            .init(color: .white.opacity(0.09), location: 0), .init(color: .clear, location: min(0.5, 90 / max(1, r.height))), .init(color: .clear, location: 0.6), .init(color: .black.opacity(0.4), location: 1)
        ]), startPoint: r.origin, endPoint: r.at(0, 1)))
        c.rim(path, .black.opacity(0.55), width: metal * 2 + 9, blur: 2.4)
        c.stroke(path, key, metal + 3.2)
        c.stroke(path, with: bronze(r, lit: lit), lineWidth: metal)
        c.stroke(path, Color(hex: 0xFFF4CF, alpha: 0.35), 0.7)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = r.width > 200 && r.height > 84
        switch s.kind {
        case .panel:
            let path = SkinPath.cut(r, large ? 9 : min(6, r.height * 0.18))
            Self.frame(c, path, r, metal: large ? 2.6 : 1.8, lit: s.isLit, shadow: s.onGround, seed: s.seed)
            if let wash = s.wash { c.fill(path, wash) }
            glow(c, path, s, large ? 3 : 2)
        case .field:
            let path = SkinPath.cut(r.insetBy(dx: 0.8, dy: 0.8), min(5, r.height * 0.16))
            c.fill(path, AppTheme.surface.opacity(s.onGround ? 0.86 : 0.8))
            if let wash = s.wash { c.fill(path, wash) }
            c.rim(path, .black.opacity(0.65), width: 7, blur: 2.6)
            glow(c, path, s, 1.6)
            c.stroke(path, Self.key, 2.4)
            c.stroke(path, with: Self.bronze(r, lit: s.isLit), lineWidth: s.isLit ? 1.6 : 0.8)
        case .selected:
            let path = SkinPath.cut(r.insetBy(dx: 1, dy: 1), min(5, r.height * 0.2))
            c.fill(path, with: .linearGradient(Gradient(colors: [Color(hex: 0x5A4318), Color(hex: 0x2A1E0A)]), startPoint: r.origin, endPoint: r.at(0, 1)))
            c.fill(path, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE9B0, alpha: 0.22), .clear]), startPoint: r.origin, endPoint: r.at(0, 0.5)))
            c.stroke(path, Self.key, 3)
            c.stroke(path, with: Self.bronze(r, lit: true), lineWidth: 1.7)
        case .well:
            let path = SkinPath.cut(r.insetBy(dx: 0.8, dy: 0.8), min(4, r.height * 0.14))
            c.fill(path, .black.opacity(0.62))
            glow(c, path, s, 1.6)
            c.stroke(path, with: Self.bronze(r), lineWidth: 0.7)
        }
    }

    /// Meaning shows as light inside the frame.
    private func glow(_ c: GraphicsContext, _ path: Path, _ s: PlateSpec, _ width: CGFloat) {
        guard let color = s.edge, !s.isLit else { return }
        c.rim(path, color.opacity(0.26), width: width * 4, blur: 3.4)
        var layer = c
        layer.clip(to: path)
        // A thin lit line just inside the metal.
        layer.stroke(path, Self.key, width * 2 + 6)
        layer.stroke(path, color, width * 2 + 3.4)
        layer.stroke(path, with: Self.bronze(path.boundingRect), lineWidth: width * 2)
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (2, 7) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        let fade = Gradient(stops: [
            .init(color: (color ?? Color(hex: 0x8A6535)).opacity(0), location: 0), .init(color: color ?? Color(hex: 0x8A6535), location: 0.12),
            .init(color: color ?? Color(hex: 0x8A6535), location: 0.88), .init(color: (color ?? Color(hex: 0x8A6535)).opacity(0), location: 1)
        ])
        let o = isVertical ? CGPoint(x: 1, y: 0) : CGPoint(x: 0, y: 1)
        c.stroke(SkinPath.line(a + o, b + o), .black.opacity(0.6), 1)
        c.stroke(SkinPath.line(a, b), with: .linearGradient(fade, startPoint: a, endPoint: b), lineWidth: isStrong ? 1.6 : 0.9)
        guard isStrong, !isVertical, r.width > 60 else { return }
        let gem = SkinPath.diamond(r.center, 5, 4)
        c.fill(gem, Color(hex: 0x0D1A24))
        c.fill(SkinPath.diamond(r.center, 2.6, 2), AppTheme.accent)
        c.stroke(gem, with: Self.bronze(gem.boundingRect), lineWidth: 1.2)
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        Self.bar(c, r, parts, ticks: segments, casing: r.height >= 5)
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.3), r.at(0.5, 1.3)), Color(hex: 0xFFF3C8), 1.4) }
    }

    /// A health bar in its casing: a tick for every share, a bright edge where it ends.
    static func bar(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], ticks: Int = 0, casing: Bool = true) {
        if casing {
            let box = Path(r.insetBy(dx: -1.8, dy: -1.8))
            c.fill(box, key)
            c.stroke(box, with: bronze(box.boundingRect), lineWidth: 1.1)
        }
        c.fill(Path(r), Color(hex: 0x10191D))
        var x = r.minX
        for part in parts {
            let w = min(r.width * min(1, part.share), r.maxX - x), piece = CGRect(x: x, y: r.minY, width: w, height: r.height)
            c.fill(Path(piece), AppTheme.fill(part.color))
            c.fill(Path(piece), with: .linearGradient(Gradient(stops: [.init(color: .white.opacity(0.36), location: 0), .init(color: .clear, location: 0.45), .init(color: .black.opacity(0.42), location: 1)]), startPoint: piece.origin, endPoint: piece.at(0, 1)))
            x += w
            if w > 2 { c.fill(Path(CGRect(x: x - 1.4, y: r.minY, width: 1.4, height: r.height)), .white.opacity(0.7)) }
        }
        guard ticks > 1, r.height >= 5 else { return }
        for i in 1..<ticks {
            let tx = r.minX + r.width * CGFloat(i) / CGFloat(ticks), tall = i % 5 == 0
            if tx < x { c.stroke(SkinPath.line(CGPoint(x: tx, y: r.minY), CGPoint(x: tx, y: r.minY + r.height * (tall ? 1 : 0.5))), Color(hex: 0x06100A, alpha: 0.7), tall ? 1.3 : 0.9) }
        }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { .dark }

    func buttonInk(_ s: ButtonSpec) -> Color { s.isPrimary ? Color(hex: 0xFFF1C9) : AppTheme.inkPrimary }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        let path = SkinPath.cut(r, min(6, r.height * 0.2))
        if s.isPrimary {
            c.shadow(path, .black.opacity(0.6), blur: 4, y: 3)
            c.fill(path, s.color.map { $0 } ?? Color(hex: 0x7A5614))
            c.fill(path, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE9B0, alpha: s.isHovered ? 0.5 : 0.24), .black.opacity(0.32)]), startPoint: r.origin, endPoint: r.at(0, 1)))
            if s.isPressed { c.fill(path, .black.opacity(0.3)) }
            c.stroke(path, Self.key, 5)
            c.stroke(path, with: Self.bronze(r, lit: true), lineWidth: s.isHovered ? 2.6 : 2)
        } else {
            c.fill(path, AppTheme.surface.opacity(0.9))
            c.fill(path, with: .linearGradient(Gradient(colors: [.white.opacity(s.isHovered ? 0.18 : 0.07), .black.opacity(0.25)]), startPoint: r.origin, endPoint: r.at(0, 1)))
            if s.isPressed { c.fill(path, .black.opacity(0.35)) }
            c.stroke(path, Self.key, 3.4)
            c.stroke(path, with: Self.bronze(r, lit: s.isHovered), lineWidth: 1.2)
        }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        let path = SkinPath.cut(r, 4)
        c.fill(path, Color(hex: 0x0B1114))
        c.fill(path, with: .linearGradient(Gradient(colors: [Color(hex: 0x7FD86A, alpha: on), Color(hex: 0x3F9F3C, alpha: on), Color(hex: 0x2A7430, alpha: on)]), startPoint: r.origin, endPoint: r.at(0, 1)))
        c.rim(path, .black.opacity(0.6), width: 6, blur: 2.4)
        c.stroke(path, Self.key, 3.4)
        c.stroke(path, with: Self.bronze(r, lit: on > 0.5), lineWidth: 1.5)
        let k = r.height - 5, slot = CGRect(x: r.minX + 2.5 + (r.width - k - 5) * on, y: r.minY + 2.5, width: k, height: k)
        let gem = SkinPath.cut(slot, 3)
        c.fill(gem, with: .linearGradient(Gradient(colors: on > 0.5 ? [Color(hex: 0xFFF3C8), Color(hex: 0xC68F2C)] : [Color(hex: 0xB8C0C2), Color(hex: 0x565F63)]), startPoint: slot.origin, endPoint: slot.at(0, 1)))
        c.stroke(gem, Self.key, 1.2)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { filled ? .light : .dark }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let path = SkinPath.cut(r.insetBy(dx: 0.6, dy: 0.6), 3)
        if filled {
            c.fill(path, c.fixed(AppTheme.fill(color), .dark))
            c.fill(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.4), .clear, .black.opacity(0.25)]), startPoint: r.origin, endPoint: r.at(0, 1)))
            c.stroke(path, Self.key, 1.4)
        } else {
            c.fill(path, Color(hex: 0x070B0E, alpha: 0.85))
            c.fill(path, color.opacity(0.14))
            c.stroke(path, color.opacity(0.62), 0.9)
        }
    }

    func pictureShape(_ r: CGRect) -> Path { SkinPath.cut(r, min(8, min(r.width, r.height) * 0.1)) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        let w: CGFloat = min(r.width, r.height) > 60 ? 2.6 : 1.8, path = pictureShape(r.insetBy(dx: w * 0.8, dy: w * 0.8))
        c.rim(path, .black.opacity(0.5), width: 12, blur: 3)
        c.stroke(path, Self.key, w + 3)
        if let edge, !isLit { c.stroke(path, edge, w) } else { c.stroke(path, with: Self.bronze(r, lit: isLit), lineWidth: w) }
    }

    // MARK: Ground

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        // The map itself, seen from the usual camera and covered by the fog of war.
        let r = CGRect(origin: .zero, size: size)
        let tones: [UInt32], road: UInt32
        switch mode {
        case .aram: tones = [0x101A22, 0x14212B, 0x0D161D, 0x182833]; road = 0x2A3A44
        case .summonersRift: tones = [0x0F1A13, 0x142319, 0x0C150F, 0x1A2D1F]; road = 0x2E3E2C
        case .arena: tones = [0x1A121B, 0x241826, 0x150E16, 0x2E1F30]; road = 0x3E2E3E
        }
        var random = SkinRandom(4 + mode.index)
        let unit = max(size.width, size.height)
        for _ in 0..<70 {
            let p = CGPoint(x: random.range(-0.05, 1.05) * size.width, y: random.range(-0.05, 1.05) * size.height), q = random.range(0.05, 0.16) * unit
            c.fill(SkinPath.polyline((0..<6).map { .dial(p, q * random.range(0.55, 1.1), CGFloat($0) * 60 + 12) }, closed: true), Color(hex: random.pick(tones)))
        }
        var lanes = Path()
        switch mode {
        case .aram:
            lanes.addPath(SkinPath.line(r.at(-0.02, 1.02), r.at(1.02, -0.02)))
        case .summonersRift:
            lanes.addPath(SkinPath.line(r.at(0.05, 0.95), r.at(0.95, 0.05)))
            lanes.addPath(SkinPath.polyline([r.at(0.05, 0.95), r.at(0.07, 0.07), r.at(0.95, 0.05)]))
            lanes.addPath(SkinPath.polyline([r.at(0.05, 0.95), r.at(0.93, 0.93), r.at(0.95, 0.05)]))
        case .arena:
            for (x, y) in [(0.26, 0.28), (0.74, 0.28), (0.26, 0.76), (0.74, 0.76)] { lanes.addEllipse(in: CGRect(center: r.at(x, y), radius: unit * 0.13)) }
        }
        let width = unit * (mode == .aram ? 0.085 : 0.032)
        c.stroke(lanes, Color(hex: 0x05080A, alpha: 0.8), width + 14, join: .round)
        c.stroke(lanes, Color(hex: road, alpha: 0.55), width, join: .round)
        c.stroke(lanes, .black.opacity(0.3), width, dash: [1.6, 30], join: .round)
        if mode == .summonersRift { c.stroke(SkinPath.line(r.at(0.12, 0.14), r.at(0.88, 0.86)), Color(hex: 0x1B4A4C, alpha: 0.5), width * 1.5) }
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: 0x05080A, alpha: 0.30), Color(hex: 0x05080A, alpha: 0.72)]), center: r.at(0.5, 0.42), startRadius: 0, endRadius: unit * 0.66))
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        let side = min(r.width, r.height) - 12
        Self.map(c, CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side), mode)
    }

    /// An original drawing of each map, framed like the minimap.
    static func map(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode, framed: Bool = true) {
        if framed { frame(c, Path(r.insetBy(dx: -4, dy: -4)), r.insetBy(dx: -4, dy: -4), metal: 2.4) }
        var m = c
        m.clip(to: Path(r))
        let u = r.width / 216
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * u, y: r.minY + y * u) }
        func shape(_ points: [(CGFloat, CGFloat)]) -> Path { SkinPath.polyline(points.map { p($0.0, $0.1) }, closed: true) }
        let floor: [UInt32]
        switch mode {
        case .aram: floor = [0x17293A, 0x1C3246, 0x13222F, 0x22394C]
        case .summonersRift: floor = [0x1B3420, 0x234228, 0x162A1B, 0x2B4D2E]
        case .arena: floor = [0x33203A, 0x402947, 0x281A2E, 0x4C3352]
        }
        m.fill(Path(r), Color(hex: floor[2]))
        var random = SkinRandom(4)
        for _ in 0..<46 {
            let o = CGPoint(x: random.range(r.minX, r.maxX), y: random.range(r.minY, r.maxY)), q = random.range(10, 34) * u
            m.fill(SkinPath.polyline((0..<6).map { .dial(o, q * random.range(0.6, 1.1), CGFloat($0) * 60) }, closed: true), Color(hex: random.pick(floor)))
        }
        let blue = Color(hex: 0x57A7FF), red = Color(hex: 0xFF5D4A)
        func base(_ x: CGFloat, _ y: CGFloat, _ color: Color) {
            m.fill(SkinPath.circle(p(x, y), 13 * u), Color(hex: 0x0C141B))
            m.stroke(SkinPath.circle(p(x, y), 13 * u), color, 3 * u)
            m.fill(SkinPath.diamond(p(x, y), 7 * u, 8 * u), color)
        }
        func tower(_ x: CGFloat, _ y: CGFloat, _ color: Color) {
            let t = shape([(x - 6, y + 6), (x - 6, y - 3), (x, y - 9), (x + 6, y - 3), (x + 6, y + 6)])
            m.fill(t, color)
            m.stroke(t, Color(hex: 0x0C141B), 2 * u)
        }
        switch mode {
        case .aram:
            let bridge = shape([(22, 214), (2, 194), (6, 160), (44, 150), (58, 150), (150, 58), (150, 44), (160, 6), (194, 2), (214, 22), (210, 56), (172, 66), (158, 66), (66, 158), (66, 172), (56, 210)])
            m.fill(bridge.offsetBy(dx: 4 * u, dy: 5 * u), Color(hex: 0x0A1118, alpha: 0.7))
            m.fill(bridge, Color(hex: 0x6F7F86))
            m.stroke(bridge, Color(hex: 0xA9B6B5), 2 * u)
            m.stroke(SkinPath.line(p(61, 153), p(153, 61)), Color(hex: 0x53626A), 13 * u)
            m.stroke(SkinPath.line(p(61, 153), p(153, 61)), Color(hex: 0x8D9B9B), 8 * u)
            for (x, y, k) in [(50.0, 166.0, blue), (78, 136, blue), (166, 50, red), (138, 78, red)] { tower(x, y, k) }
            base(26, 190, blue)
            base(190, 26, red)
        case .summonersRift:
            m.stroke(SkinPath.polyline([p(20, 40), p(70, 78), p(108, 108), p(146, 138), p(196, 176)]), Color(hex: 0x2F7C86), 20 * u, join: .round)
            for lane in [[p(22, 190), p(20, 30), p(186, 22)], [p(26, 196), p(190, 194), p(194, 30)], [p(26, 190), p(190, 26)]] {
                m.stroke(SkinPath.polyline(lane), Color(hex: 0x4E5A38), 13 * u, join: .round)
                m.stroke(SkinPath.polyline(lane), Color(hex: 0x9A9A68), 8 * u, join: .round)
            }
            for (x, y, k) in [(20.0, 120.0, blue), (74, 142, blue), (110, 194, blue), (106, 24, red), (142, 74, red), (194, 96, red)] { tower(x, y, k) }
            base(26, 190, blue)
            base(190, 26, red)
        case .arena:
            for (x, y) in [(58.0, 58.0), (158, 58), (58, 158), (158, 158)] {
                m.fill(SkinPath.circle(p(x, y), 39 * u), Color(hex: 0x5E4A62))
                m.stroke(SkinPath.circle(p(x, y), 39 * u), Color(hex: 0xB7A0B4), 2.4 * u)
                m.stroke(SkinPath.circle(p(x, y), 26 * u), Color(hex: 0x3E2E42), 1.6 * u)
                m.fill(SkinPath.diamond(p(x, y), 7 * u, 8 * u), Color(hex: 0xFF9CC8))
            }
            m.fill(SkinPath.circle(p(108, 108), 12 * u), Color(hex: 0x0C141B))
            m.stroke(SkinPath.circle(p(108, 108), 12 * u), Color(hex: 0xFFD76A), 3 * u)
        }
        c.stroke(Path(r), key, 2)
    }

    /// Two waves walking the lanes. `t` is any running clock in seconds.
    static func minions(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode, _ t: Double) {
        let u = r.width / 216, blue = Color(hex: 0x8CC4FF), red = Color(hex: 0xFF8D7E)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * u, y: r.minY + y * u) }
        let lanes: [[CGPoint]]
        switch mode {
        case .aram: lanes = [[p(44, 170), p(170, 44)]]
        case .summonersRift: lanes = [[p(24, 180), p(20, 30), p(180, 23)], [p(38, 178), p(178, 38)], [p(38, 195), p(190, 194), p(193, 40)]]
        case .arena: return
        }
        for lane in lanes {
            let path = SkinPath.polyline(lane)
            for team in 0..<2 {
                // They meet in the middle, fight for a while and fall one by one.
                let clock = (t / 14).truncatingRemainder(dividingBy: 1), walk = min(clock / 0.55, 1), left = clock < 0.62 ? 6 : max(0, 6 - Int((clock - 0.62) * 18))
                for i in 0..<left {
                    let s = min(0.485, walk * 0.485 + 0.02 - CGFloat(i) * 0.022)
                    guard s > 0, let spot = path.trimmedPath(from: 0, to: team == 0 ? s : 1 - s).currentPoint else { continue }
                    c.fill(SkinPath.circle(CGPoint(x: spot.x + (i % 2 == 0 ? 2.4 : -2.4) * u, y: spot.y + (i % 2 == 0 ? 2.4 : -2.4) * u), 2.6 * u), team == 0 ? blue : red)
                }
            }
        }
    }
}

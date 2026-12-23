import SwiftUI

/// A poster for Progress Day, printed in five inks. Cards are cream paper, buttons are long hexagons,
/// and every edge is a little out of register, the way a press leaves it.
struct PiltoverCraft: SkinCraft {
    struct Inks { let ink, petrol, teal, rust, gold, cream: UInt32 }
    /// Day over the bridge, evening over the Rift, a red night for the Arena. The same sets hang in the press.
    static let sets = [
        Inks(ink: 0x10292F, petrol: 0x1D4A52, teal: 0x3F8A86, rust: 0xC9622C, gold: 0xE8A93F, cream: 0xF6E4B8),
        Inks(ink: 0x171B41, petrol: 0x374387, teal: 0x788EC9, rust: 0xDE6A58, gold: 0xF5C285, cream: 0xF9E9CC),
        Inks(ink: 0x1F1716, petrol: 0x494137, teal: 0x85856B, rust: 0xB32E20, gold: 0xE69638, cream: 0xF4E3C1)
    ]
    static var now: Inks { sets[ThemeState.shared.mode.index] }
    static var ink: Color { Color(hex: now.ink) }
    static var cream: Color { Color(hex: now.cream) }
    static var gold: Color { Color(hex: now.gold) }
    static var rust: Color { Color(hex: now.rust) }
    static var teal: Color { Color(hex: now.teal) }
    static var petrol: Color { Color(hex: now.petrol) }

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme {
        switch s.kind {
        case .panel: return .light
        case .field: return s.onGround ? .dark : current
        case .selected, .well: return .dark
        }
    }

    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 14 : 4 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 2 : 0.5 }
    private func isLarge(_ r: CGRect) -> Bool { r.width > 200 && r.height > 84 }

    /// A box whose short ends come to a point.
    static func hexagon(_ r: CGRect, _ tip: CGFloat? = nil) -> Path {
        let k = min(tip ?? r.height * 0.32, r.width / 3)
        return SkinPath.polyline([CGPoint(x: r.minX + k, y: r.minY), CGPoint(x: r.maxX - k, y: r.minY), CGPoint(x: r.maxX, y: r.midY), CGPoint(x: r.maxX - k, y: r.maxY), CGPoint(x: r.minX + k, y: r.maxY), CGPoint(x: r.minX, y: r.midY)], closed: true)
    }

    /// The rays behind everything on this poster: gold for a win, petrol for a loss.
    static func rays(_ c: GraphicsContext, _ r: CGRect, sun: CGPoint, seed: Int = 0, isLost: Bool = false, count: Int = 22) {
        let o = r.at(sun.x, sun.y), far = hypot(r.width, r.height)
        c.fill(Path(r), isLost ? petrol : gold)
        for i in 0..<count where i % 2 == 0 {
            let a = CGFloat(i) * 360 / CGFloat(count) + CGFloat(seed % 7) * 2, b = a + 360 / CGFloat(count)
            c.fill(SkinPath.polyline([o, .dial(o, far, a), .dial(o, far, b)], closed: true), isLost ? teal.opacity(0.75) : cream)
        }
        c.fill(Path(r), with: .radialGradient(Gradient(stops: [.init(color: (isLost ? teal : cream).opacity(0.9), location: 0), .init(color: (isLost ? teal : cream).opacity(0), location: 0.42)]), center: o, startRadius: 0, endRadius: far * 0.62))
        c.fill(Path(r), with: .linearGradient(Gradient(stops: [.init(color: (isLost ? ink : rust).opacity(0), location: 0.45), .init(color: (isLost ? ink : rust).opacity(0.78), location: 1)]), startPoint: r.origin, endPoint: r.at(0, 1)))
        c.texture(.poster, in: Path(r), bounds: r, opacity: 0.30, seed: seed, mode: .multiply)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = isLarge(r)
        switch s.kind {
        case .panel:
            let path = Path(r)
            if s.onGround { c.shadow(path, .black.opacity(0.55), blur: 5, x: 1, y: 4) }
            c.fill(path, AppTheme.panel)
            c.texture(.poster, in: path, bounds: r, opacity: 0.40, seed: s.seed, mode: .multiply)
            if let wash = s.wash { c.fill(path, wash) }
            if large {
                c.stroke(Path(r.insetBy(dx: 5, dy: 5)), Self.ink.opacity(0.9), 2)
                c.stroke(Path(r.insetBy(dx: 9, dy: 9)), Self.rust.opacity(0.8), 0.9)
            } else { c.stroke(Path(r.insetBy(dx: 3, dy: 3)), Self.ink.opacity(0.85), 1.3) }
            edge(c, path, r, s)
        case .field:
            let path = Path(r.insetBy(dx: 0.5, dy: 0.5))
            if s.onGround {
                c.fill(path, Self.ink.opacity(0.78))
                c.stroke(path, Self.gold.opacity(0.55), 1)
            } else { c.fill(path, c.environment.colorScheme == .light ? AppTheme.surface : .white.opacity(0.06)) }
            if let wash = s.wash { c.fill(path, wash) }
            edge(c, path, r, s)
        case .selected:
            let path = r.height < 46 ? Self.hexagon(r.insetBy(dx: 0.5, dy: 0.5)) : Path(r)
            c.fill(path.offsetBy(dx: 1.6, dy: 1.6), Self.ink.opacity(s.onGround ? 0.9 : 0.55))
            c.fill(path, AppTheme.accentFill)
        case .well:
            let path = Path(r)
            c.fill(path, Self.ink)
            c.texture(.poster, in: path, bounds: r, opacity: 0.10, seed: s.seed)
            c.stroke(Path(r.insetBy(dx: 0.6, dy: 0.6)), Self.gold.opacity(0.5), 1)
            edge(c, path, r, s)
        }
    }

    private func edge(_ c: GraphicsContext, _ path: Path, _ r: CGRect, _ s: PlateSpec) {
        guard let color = s.edge else { return }
        c.stroke(path, s.isLit ? AppTheme.accentFill : AppTheme.fill(color), isLarge(r) ? 4 : 2.4)
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1, 5) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5), side = isVertical ? CGPoint(x: 1.9, y: 0) : CGPoint(x: 0, y: 1.9)
        guard isStrong else { c.stroke(SkinPath.line(a, b), color ?? AppTheme.inkPrimary.opacity(0.28), 1); return }
        for way in [side, side * -1] { c.stroke(SkinPath.line(a + way, b + way), color ?? Self.rust, 1.4) }
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        c.fill(Path(r), AppTheme.inkPrimary.opacity(0.14))
        var layer = c, x = r.minX
        layer.clip(to: Path(r))
        for part in parts where part.share > 0 {
            let w = r.width * min(1, part.share), box = CGRect(x: x, y: r.minY, width: w, height: r.height)
            layer.fill(Path(box), AppTheme.fill(part.color))
            // Rays run across the bar.
            var lines = Path(), lx = box.minX - r.height
            while lx < box.maxX { lines.addPath(SkinPath.polyline([CGPoint(x: lx, y: box.maxY), CGPoint(x: lx + r.height * 0.7, y: box.minY), CGPoint(x: lx + r.height * 1.1, y: box.minY), CGPoint(x: lx + r.height * 0.4, y: box.maxY)], closed: true)); lx += r.height * 1.5 }
            var stripes = layer
            stripes.clip(to: Path(box))
            stripes.fill(lines, .white.opacity(0.20))
            x += w
        }
        c.stroke(Path(r), AppTheme.inkPrimary, 1.2)
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.35), r.at(0.5, 1.35)), AppTheme.inkPrimary, 2) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { s.isPrimary ? .dark : (s.onGround ? .dark : current) }
    func buttonInk(_ s: ButtonSpec) -> Color { s.color.map { AppTheme.ink(on: $0) } ?? Color(hex: 0xFFF6DD) }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        let shift: CGFloat = s.isPressed ? 0.6 : (s.isHovered ? 3 : 2.2), light = c.environment.colorScheme == .light
        if s.isPrimary {
            let path = Self.hexagon(r)
            c.fill(path.offsetBy(dx: shift, dy: shift), s.onGround ? Self.gold : Self.ink)
            c.fill(path, s.color ?? AppTheme.accentFill)
            if s.isHovered { c.fill(path, .white.opacity(0.14)) }
        } else {
            let path = Self.hexagon(r.insetBy(dx: 0.7, dy: 0.7))
            c.fill(path, s.onGround ? Self.ink.opacity(0.62) : (light ? Self.ink.opacity(s.isHovered ? 0.12 : 0.03) : .white.opacity(s.isHovered ? 0.14 : 0.04)))
            if s.isHovered, s.onGround { c.fill(path, Self.gold.opacity(0.22)) }
            c.stroke(path, AppTheme.inkPrimary.opacity(0.9), 1.4)
        }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        let track = Self.hexagon(r.insetBy(dx: 0, dy: r.height * 0.12))
        c.fill(track.offsetBy(dx: 1.4, dy: 1.4), Self.ink.opacity(0.8))
        c.fill(track, Color(hex: 0xB9AC86))
        c.drawLayer { layer in layer.opacity = on; layer.fill(track, AppTheme.accentFill) }
        c.stroke(track, Self.ink, 1.4)
        let k = r.height * 0.42, p = CGPoint(x: r.minX + k * 1.1 + (r.width - k * 2.2) * on, y: r.midY)
        let knob = SkinPath.polyline((0..<6).map { .dial(p, k, CGFloat($0) * 60 + 90) }, closed: true)
        c.fill(knob, Self.cream)
        c.fill(SkinPath.polyline((0..<6).map { .dial(p, k * 0.52, CGFloat($0) * 60 + 90) }, closed: true), on > 0.5 ? Self.gold : Self.teal)
        c.stroke(knob, Self.ink, 1.5)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let path = Self.hexagon(r.insetBy(dx: 0.4, dy: 0.4), min(6, r.height * 0.28)), fill = AppTheme.fill(color)
        if filled { c.fill(path.offsetBy(dx: 1, dy: 1), Self.ink.opacity(0.75)); c.fill(path, fill) } else { c.fill(path, fill.opacity(0.16)); c.stroke(path, fill, 1.2) }
    }

    func pictureShape(_ r: CGRect) -> Path { Path(r) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        let w: CGFloat = min(r.width, r.height) > 90 ? 4 : 2.2, tint = isLit ? AppTheme.accentFill : (edge.map { AppTheme.fill($0) } ?? Self.cream)
        c.stroke(Path(r.insetBy(dx: w / 2, dy: w / 2)), tint, w)
        c.stroke(Path(r.insetBy(dx: w + 0.7, dy: w + 0.7)), Self.ink, 1.3)
        c.stroke(Path(r), Self.ink, 1.3)
    }

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) { c.fill(Path(CGRect(origin: .zero, size: size)), AppTheme.canvas) }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        let o = r.center, R = min(r.width, r.height) / 2 - 6, hexagon = SkinPath.polyline((0..<6).map { .dial(o, R, CGFloat($0) * 60 + 90) }, closed: true)
        var layer = c
        layer.clip(to: hexagon)
        Self.rays(layer, CGRect(center: o, radius: R), sun: CGPoint(x: 0.5, y: 0.52), count: 28)
        c.stroke(hexagon, Self.ink, 5, join: .miter)
        c.stroke(SkinPath.polyline((0..<6).map { .dial(o, R - 9, CGFloat($0) * 60 + 90) }, closed: true), Self.cream, 1.8)
        let k = R * 0.62, box = CGRect(center: o, radius: k)
        IoniaCraft.stamp(c, "piltover/emblem.png", box.offsetBy(dx: 3, dy: 3), Self.rust)
        IoniaCraft.stamp(c, "piltover/emblem.png", box, Self.ink)
    }
}

import SwiftUI

/// The loading screen on the Abyss: flat ice, navy ink, one gold bar. Champions are the only ornament.
struct RosterCraft: SkinCraft {
    static let navy = Color(hex: 0x15212B)
    /// The colour of the loading bar. A champion may lend theirs.
    static var gold: Color { AppTheme.isTinted ? AppTheme.accentFill : Color(hex: 0xE0A93B) }

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme { s.kind == .selected || s.kind == .well ? .dark : .light }
    func bleed(_ s: PlateSpec) -> CGFloat { 2 }
    func clipInset(_ s: PlateSpec) -> CGFloat { 0 }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        switch s.kind {
        case .panel:
            c.fill(Path(r), AppTheme.panel.opacity(0.90))
            if let wash = s.wash { c.fill(Path(r), wash) }
            bar(c, r, s, r.height > 60 ? 4 : 3)
        case .field:
            c.fill(Path(r), s.onGround ? AppTheme.panel.opacity(0.82) : AppTheme.surface.opacity(0.72))
            if let wash = s.wash { c.fill(Path(r), wash) }
            if s.edge != nil { bar(c, r, s, 3) }
        case .selected:
            c.fill(Path(r), Self.navy)
            c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: min(3, r.height * 0.1))), Self.gold)
        case .well:
            c.fill(Path(r), Self.navy)
            if s.edge != nil { bar(c, r, s, 3) }
        }
    }

    private func bar(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec, _ h: CGFloat) {
        c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: h)), s.isLit ? Self.gold : (s.edge ?? Self.navy))
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1, 3) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        c.stroke(SkinPath.line(a, b), color ?? (isStrong ? AppTheme.hairlineStrong : AppTheme.hairline), isStrong ? 3 : 1)
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        // The bar at the bottom of the loading screen.
        c.fill(Path(r), c.environment.colorScheme == .light ? AppTheme.surfaceHover : AppTheme.surface)
        var x = r.minX
        for part in parts {
            let w = r.width * min(1, part.share)
            c.fill(Path(CGRect(x: x, y: r.minY, width: min(w, r.maxX - x), height: r.height)), AppTheme.fill(part.color))
            x += w
        }
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.4), r.at(0.5, 1.4)), AppTheme.inkPrimary, 2) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { s.isPrimary ? .light : current }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        if s.isPrimary {
            c.fill(Path(r), s.color ?? Self.gold)
            // Loads from left to right.
            if s.isHovered { c.fill(Path(CGRect(x: r.minX, y: r.maxY - 4, width: r.width, height: 4)), Self.navy) }
        } else {
            let dark = c.environment.colorScheme == .dark
            c.fill(Path(r), s.isHovered ? AppTheme.surfaceHover : (dark ? AppTheme.surface : AppTheme.surface.opacity(0.8)))
            c.fill(Path(CGRect(x: r.minX, y: r.maxY - 2, width: r.width, height: 2)), AppTheme.inkPrimary)
        }
        if s.isPressed { c.fill(Path(r), Self.navy.opacity(0.2)) }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        c.fill(Path(r), AppTheme.surfaceHover)
        c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width * on, height: r.height)), Self.gold)
        let w = r.width * 0.42
        c.fill(Path(CGRect(x: r.minX + (r.width - w) * on, y: r.minY, width: w, height: r.height)), Self.navy)
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { filled ? .dark : current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        if filled {
            c.fill(Path(r), color == AppTheme.accent ? Self.navy : AppTheme.fill(color))
        } else {
            c.fill(Path(r), color.opacity(0.13))
            c.fill(Path(CGRect(x: r.minX, y: r.minY, width: 2.4, height: r.height)), color)
        }
    }

    func pictureShape(_ r: CGRect) -> Path { Path(r) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: 4)), isLit ? Self.gold : (edge ?? Self.navy))
    }

    func tab(_ c: GraphicsContext, _ r: CGRect, onGround: Bool, seed: Int) {
        c.fill(Path(CGRect(x: r.minX + 4, y: r.maxY - 3.5, width: r.width - 8, height: 3.5)), AppTheme.inkPrimary)
    }

    func tabScheme(onGround: Bool, current: ColorScheme) -> ColorScheme { current }

    // MARK: Ground

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size), hex = SkinPalette.of(.roster, mode).groundHex
        c.texture(.ice, in: Path(r), bounds: r, tint: mode == .aram ? nil : hex)
        // Three ridges in the haze.
        let ridges: [(CGFloat, CGFloat, Double)] = [(0.60, 0.17, 0.10), (0.71, 0.15, 0.16), (0.86, 0.13, 0.24)]
        for (i, ridge) in ridges.enumerated() {
            var random = SkinRandom(8 + i * 3 + mode.index * 17)
            var heights = (0..<6).map { _ in random.range(0, ridge.1) }, rough = ridge.1 * 0.62
            for _ in 0..<5 {
                var next: [CGFloat] = []
                for k in 0..<heights.count - 1 { next += [heights[k], (heights[k] + heights[k + 1]) / 2 + random.range(-rough, rough)] }
                heights = next + [heights.last!]
                rough *= mode == .arena ? 0.42 : 0.51
            }
            var path = Path()
            path.move(to: r.at(0, 1))
            for (k, h) in heights.enumerated() { path.addLine(to: r.at(CGFloat(k) / CGFloat(heights.count - 1), ridge.0 - h)) }
            path.addLine(to: r.at(1, 1))
            path.closeSubpath()
            c.fill(path, SkinPalette.of(.roster, mode).inkMuted.opacity(ridge.2))
        }
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        // Seats nobody has taken yet.
        let n = 5, w = r.width / CGFloat(n)
        for i in 0..<n {
            let h = r.height * [0.62, 0.86, 1, 0.74, 0.5][i]
            let seat = CGRect(x: r.minX + CGFloat(i) * w + 1.5, y: r.maxY - h, width: w - 3, height: h)
            c.fill(Path(seat), Self.navy.opacity(i == 2 ? 1 : 0.22))
            c.fill(Path(CGRect(x: seat.minX, y: seat.minY, width: seat.width, height: 3)), i == 2 ? Self.gold : Self.navy)
        }
        MapGlyph.draw(mode, in: CGRect(center: CGPoint(x: r.midX, y: r.maxY - r.height * 0.5), radius: w * 0.32), context: c, lineWidth: 1.8, ink: .color(Self.gold))
    }
}

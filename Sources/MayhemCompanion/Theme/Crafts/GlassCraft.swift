import SwiftUI

/// Leaded glass in a stone wall. Reading happens on parchment-coloured panes, the coloured glass carries meaning.
struct GlassCraft: SkinCraft {
    static let lead = Color(hex: 0x0B0A09)
    static let stoneLight = Color(hex: 0x6B6152)
    static let stoneCut = Color(hex: 0x17140F)
    static let patina = Color(hex: 0x3A2408)
    static let night = Color(hex: 0x1A2446)

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme {
        switch s.kind {
        case .panel, .selected: return .light
        case .field: return s.onGround ? .dark : current
        case .well: return .dark
        }
    }

    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 8 : 2 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.kind == .panel ? 2 : 1 }

    private func isLarge(_ r: CGRect) -> Bool { r.width > 200 && r.height > 84 }

    private func outline(_ r: CGRect, _ s: PlateSpec) -> Path {
        // Panels end in shouldered tops like the lights of a church window.
        let top: CGFloat = s.kind == .panel ? min(13, r.height * 0.22) : min(4, r.height * 0.12)
        return UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: 1.5, bottomTrailingRadius: 1.5, topTrailingRadius: top, style: .circular).path(in: r)
    }

    /// The stone around an opening, then the opening itself.
    static func reveal(_ c: GraphicsContext, _ path: Path, _ k: CGFloat = 1) {
        c.stroke(path, stoneLight, 14 * k, join: .round)
        c.stroke(path, Color(hex: 0x332D26), 11 * k, join: .round)
        c.stroke(path, stoneCut, 7 * k, join: .round)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = isLarge(r), path = outline(r, s)
        switch s.kind {
        case .panel:
            Self.reveal(c, path, large ? 1 : 0.72)
            c.fill(path, AppTheme.panel)
            c.texture(.glassPale, in: path, bounds: r, opacity: 0.42, seed: s.seed)
            if let wash = s.wash { c.fill(path, wash) }
            c.rim(path, Self.patina.opacity(large ? 0.5 : 0.36), width: large ? 20 : 10, blur: large ? 7 : 4)
            if large { corners(c, r, path, s.seed) }
            edge(c, path, r, s)
            c.stroke(path, Self.lead, large ? 4.5 : 3.4, join: .round)
        case .field:
            if s.onGround {
                Self.reveal(c, path, 0.5)
                c.fill(path, Self.night)
                c.texture(.glassField, in: path, bounds: r, opacity: 0.85, seed: s.seed)
                if let wash = s.wash { c.fill(path, wash) }
                c.rim(path, .black.opacity(0.5), width: 9, blur: 4)
                edge(c, path, r, s)
                c.stroke(path, Self.lead, 2.6, join: .round)
            } else {
                c.fill(path, AppTheme.surface)
                if let wash = s.wash { c.fill(path, wash) }
                if large { c.rim(path, Self.patina.opacity(0.22), width: 10, blur: 4) }
                edge(c, path, r, s)
                c.stroke(path, Self.lead, 1.5, join: .round)
            }
        case .selected:
            if s.onGround { Self.reveal(c, path, 0.5) }
            c.fill(path, AppTheme.accentFill)
            c.texture(AppTheme.isTinted ? .glassPale : .glassGold, in: path, bounds: r, opacity: AppTheme.isTinted ? 0.4 : 0.8, seed: s.seed)
            c.rim(path, Color(hex: AppTheme.isTinted ? 0x17120C : 0x7A4300, alpha: AppTheme.isTinted ? 0.3 : 0.5), width: 8, blur: 3)
            c.stroke(path, Self.lead, s.onGround ? 2.8 : 2.2, join: .round)
        case .well:
            if s.onGround { Self.reveal(c, path, 0.6) }
            c.fill(path, Color(hex: 0x12100E))
            c.rim(path, .black.opacity(0.8), width: 12, blur: 5)
            edge(c, path, r, s)
            c.stroke(path, Self.lead, 2, join: .round)
        }
    }

    /// Coloured offcuts in the corners of big panes.
    private func corners(_ c: GraphicsContext, _ r: CGRect, _ path: Path, _ seed: Int) {
        var layer = c
        layer.clip(to: path)
        let d: CGFloat = 17
        for (i, p) in [r.origin, CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)].enumerated() {
            let sx: CGFloat = i == 0 || i == 3 ? 1 : -1, sy: CGFloat = i < 2 ? 1 : -1
            let piece = SkinPath.polyline([p, CGPoint(x: p.x + d * sx, y: p.y), CGPoint(x: p.x, y: p.y + d * sy)], closed: true)
            layer.texture(i % 2 == 0 ? .glassBlue : .glassRed, in: piece, bounds: piece.boundingRect, seed: seed + i)
            layer.stroke(piece, Self.lead, 2.4)
        }
    }

    private func edge(_ c: GraphicsContext, _ path: Path, _ r: CGRect, _ s: PlateSpec) {
        guard let color = s.edge else { return }
        // A strip of coloured glass just inside the lead.
        let w: CGFloat = isLarge(r) ? 5 : (min(r.width, r.height) > 30 ? 3.4 : 2.2)
        var layer = c
        layer.clip(to: path)
        layer.stroke(path, Self.lead, (w + 3.4) * 2)
        layer.stroke(path, s.isLit ? AppTheme.accentFill : color, (w + 2) * 2)
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1.6, 3) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let paper = c.environment.colorScheme == .light
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        if paper {
            c.stroke(SkinPath.line(a, b), color ?? Self.lead.opacity(isStrong ? 1 : 0.62), isStrong ? 2.6 : 1.3)
            // Solder knots where the came is joined.
            if isStrong { for p in [a, r.center, b] { c.fill(SkinPath.circle(p, 2.8), Self.lead) } }
        } else {
            let o = isVertical ? CGPoint(x: 1, y: 0) : CGPoint(x: 0, y: 1)
            c.stroke(SkinPath.line(a, b), color ?? Color(hex: 0x100E0B), isStrong ? 2 : 1.2)
            c.stroke(SkinPath.line(a + o, b + o), Self.stoneLight.opacity(isStrong ? 0.8 : 0.45), 0.8)
        }
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        let paper = c.environment.colorScheme == .light
        c.fill(Path(r), paper ? Color(hex: 0x8D8262) : Self.night)
        var x = r.minX
        for part in parts {
            let w = r.width * min(1, part.share)
            let piece = Path(CGRect(x: x, y: r.minY, width: min(w, r.maxX - x), height: r.height))
            c.fill(piece, AppTheme.fill(part.color))
            c.fill(piece, with: .linearGradient(Gradient(colors: [.white.opacity(0.42), .clear, .black.opacity(0.18)]), startPoint: r.origin, endPoint: r.at(0, 1)))
            x += w
        }
        let n = max(2, min(segments, Int(r.width / max(7, r.height * 0.9))))
        for i in 1..<n { c.stroke(SkinPath.line(r.at(CGFloat(i) / CGFloat(n), 0), r.at(CGFloat(i) / CGFloat(n), 1)), Self.lead, r.height > 9 ? 2 : 1.2) }
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.25), r.at(0.5, 1.25)), Self.lead, 2.6) }
        c.stroke(Path(r), Self.lead, r.height > 9 ? 2.6 : 1.8)
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { s.isPrimary ? .light : (s.onGround ? .dark : current) }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        let path = UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 1.5, bottomTrailingRadius: 1.5, topTrailingRadius: 5, style: .circular).path(in: r)
        if s.onGround || s.isPrimary { Self.reveal(c, path, 0.5) }
        if s.isPrimary {
            c.fill(path, s.color ?? AppTheme.accentFill)
            if s.color == nil { c.texture(AppTheme.isTinted ? .glassPale : .glassGold, in: path, bounds: r, opacity: AppTheme.isTinted ? 0.4 : 0.85, seed: s.seed) }
            c.rim(path, Color(hex: 0x7A4300, alpha: 0.55), width: 9, blur: 3.5)
        } else if s.onGround {
            c.fill(path, Self.night)
            c.texture(.glassField, in: path, bounds: r, opacity: 0.9, seed: s.seed)
        } else {
            c.fill(path, AppTheme.surface)
        }
        // Sunlight through the pane.
        if s.isHovered { c.fill(path, with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF6D0, alpha: s.isPrimary ? 0.75 : 0.45), .clear]), center: r.at(0.5, 0), startRadius: 0, endRadius: max(r.width, 40) * 0.7)) }
        if s.isPressed { c.fill(path, .black.opacity(0.22)) }
        c.stroke(path, Self.lead, s.isPrimary ? 2.8 : 2, join: .round)
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        // Two lights of one window: the lit one moves.
        let path = Path(r)
        Self.reveal(c, path, 0.45)
        c.fill(path, Self.night)
        c.texture(.glassField, in: path, bounds: r, opacity: 0.8, seed: seed)
        c.drawLayer { layer in
            layer.opacity = on
            layer.texture(.glassGold, in: path, bounds: r, seed: seed)
        }
        c.stroke(SkinPath.line(r.at(0.5, 0), r.at(0.5, 1)), Self.lead, 1.8)
        c.stroke(path, Self.lead, 2.4)
        let k = r.height * 0.36, p = CGPoint(x: r.minX + r.height / 2 + (r.width - r.height) * on, y: r.midY)
        c.fill(SkinPath.circle(p, k + 1.8), Self.lead)
        c.fill(SkinPath.circle(p, k), Color(hex: on > 0.5 ? 0xFFF3CF : 0x8E9BC9))
        c.fill(SkinPath.circle(p, k * 0.42), Color(hex: on > 0.5 ? 0xB3202B : 0x26305A))
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { filled ? .light : current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        let path = RoundedRectangle(cornerRadius: 2.5).path(in: r)
        if filled {
            c.fill(path, AppTheme.fill(color))
            c.fill(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.26), .clear]), startPoint: r.origin, endPoint: r.at(1, 1)))
        } else {
            c.fill(path, AppTheme.fill(color).opacity(c.environment.colorScheme == .light ? 0.34 : 0.5))
        }
        c.stroke(path, Self.lead.opacity(c.environment.colorScheme == .light ? 1 : 0.9), 1.5)
    }

    func pictureShape(_ r: CGRect) -> Path { RoundedRectangle(cornerRadius: min(4, r.height * 0.12)).path(in: r) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        let w: CGFloat = min(r.width, r.height) > 60 ? 4 : 2.6
        if let edge { c.stroke(pictureShape(r.insetBy(dx: w + 1.6, dy: w + 1.6)), isLit ? AppTheme.accentFill : edge, 3.6) }
        c.stroke(pictureShape(r.insetBy(dx: w / 2, dy: w / 2)), Self.lead, w)
        if edge != nil { c.stroke(pictureShape(r.insetBy(dx: w + 3.6, dy: w + 3.6)), Self.lead, 1.4) }
    }

    // MARK: Ground

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size)
        c.texture(.stone, in: Path(r), bounds: r)
        // Ashlar: big blocks, barely there.
        let h: CGFloat = 118
        for row in 0...Int(size.height / h) {
            let y = CGFloat(row) * h + 52
            c.stroke(SkinPath.line(CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y)), .black.opacity(0.32), 1.6)
            c.stroke(SkinPath.line(CGPoint(x: 0, y: y + 1.4), CGPoint(x: size.width, y: y + 1.4)), Self.stoneLight.opacity(0.16), 1)
            var x = CGFloat(row % 2) * 104 + 60
            while x < size.width {
                c.stroke(SkinPath.line(CGPoint(x: x, y: y), CGPoint(x: x, y: y + h)), .black.opacity(0.28), 1.6)
                c.stroke(SkinPath.line(CGPoint(x: x + 1.4, y: y), CGPoint(x: x + 1.4, y: y + h)), Self.stoneLight.opacity(0.13), 1)
                x += 208
            }
        }
        // Coloured light that fell through the windows.
        let pools: [(CGFloat, CGFloat, CGFloat, UInt32)]
        switch mode {
        case .aram: pools = [(0.08, 0.35, 0.34, 0x5D7D1E), (0.52, 0.30, 0.36, 0x2A56B8), (0.95, 0.45, 0.32, 0xC25A7C)]
        case .summonersRift: pools = [(0.06, 0.30, 0.34, 0x1F7F63), (0.55, 0.22, 0.36, 0x6F9D22), (0.96, 0.55, 0.34, 0xC98A1F)]
        case .arena: pools = [(0.05, 0.45, 0.34, 0x7A3FB0), (0.50, 0.20, 0.36, 0xB53A5E), (0.97, 0.40, 0.32, 0x2F62C4)]
        }
        for (x, y, k, hex) in pools {
            let p = r.at(x, y), radius = max(size.width, 700) * k
            c.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: hex, alpha: 0.34), Color(hex: hex, alpha: 0.13), .clear]), center: p, startRadius: 0, endRadius: radius))
        }
        c.fill(Path(r), with: .linearGradient(Gradient(colors: [.clear, .black.opacity(0.34)]), startPoint: r.at(0, 0.5), endPoint: r.at(0, 1)))
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        let o = r.center, R = min(r.width, r.height) / 2 - 6
        c.fill(SkinPath.circle(o, R), Color(hex: 0x332E27))
        c.stroke(SkinPath.circle(o, R), Self.stoneLight, 3)
        for i in 0..<12 {
            let petal = SkinPath.petal(o, inner: R * 0.42, outer: R * 0.76, angle: CGFloat(i) * 30, half: 15, gap: 2.2)
            c.texture([.glassBlue, .glassRed, .glassGold][i % 3], in: petal, bounds: petal.boundingRect, seed: i + 3)
            c.stroke(petal, Self.lead, 2.4)
        }
        let eye = SkinPath.circle(o, R * 0.36)
        c.fill(eye, Color(hex: 0xEFE4BF))
        c.stroke(eye, Self.lead, 3)
        MapGlyph.draw(mode, in: CGRect(center: o, radius: R * 0.2), context: c, lineWidth: 2, ink: .color(Self.lead))
    }
}

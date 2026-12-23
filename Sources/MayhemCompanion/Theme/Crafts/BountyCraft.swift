import SwiftUI

/// Bills nailed to a plank wall: torn paper in cheap colours, printed in black and red.
struct BountyCraft: SkinCraft {
    static let ink = Color(hex: 0x1C140D)
    static let red = Color(hex: 0xA3211A)
    static let paper = Color(hex: 0xF3E6C4)

    enum Stock: UInt32, CaseIterable {
        case cream = 0, blue = 0xB6C1A9, rose = 0xDDA886, gold = 0xE2BC62, grey = 0xC9C3A6
        var tint: UInt32? { self == .cream ? nil : rawValue }
    }

    func scheme(_ s: PlateSpec, current: ColorScheme) -> ColorScheme {
        switch s.kind {
        case .panel, .field: return .light
        case .selected, .well: return .dark
        }
    }

    func bleed(_ s: PlateSpec) -> CGFloat { s.onGround ? 18 : 2 }
    func clipInset(_ s: PlateSpec) -> CGFloat { s.onGround ? 1 : 0 }

    static func stock(for s: PlateSpec) -> Stock {
        if s.isLit { return .gold }
        if let edge = s.edge {
            if edge == AppTheme.win { return .blue }
            if edge == AppTheme.loss { return .rose }
        }
        return s.seed % 7 == 3 ? .grey : .cream
    }

    /// One bill: shadow, paper, folds and worn edges.
    static func bill(_ c: GraphicsContext, _ r: CGRect, seed: Int, stock: Stock = .cream, tears: [Int: CGFloat] = [:], folds: Bool = false, rough: CGFloat = 1.6) {
        let path = SkinPath.torn(r, seed: seed, rough: rough, tears: tears)
        c.shadow(path, Color(hex: 0x0C0905, alpha: 0.6), blur: 6, x: 4, y: 9)
        c.shadow(path, Color(hex: 0x0C0905, alpha: 0.5), blur: 1.4, x: 1, y: 2)
        c.fill(path, Color(hex: 0xF6ECD0))
        c.texture(.poster, in: path, bounds: r.insetBy(dx: -4, dy: -4), seed: seed, tint: stock.tint)
        var layer = c
        layer.clip(to: path)
        if folds {
            func fold(_ a: CGPoint, _ b: CGPoint, _ o: CGPoint) {
                layer.stroke(SkinPath.line(a, b), Color(hex: 0x6D5531, alpha: 0.32), 1.2)
                layer.stroke(SkinPath.line(a + o, b + o), Color(hex: 0xFFFAF0, alpha: 0.45), 1.4)
            }
            if r.width > 420 { fold(r.at(0.5, 0), r.at(0.5, 1), CGPoint(x: 1.5, y: 0)) }
            if r.height > 300 { fold(r.at(0, 0.5), r.at(1, 0.5), CGPoint(x: 0, y: 1.5)) }
        }
        c.rim(path, Color(hex: 0x7A5A2C, alpha: 0.26), width: 14, blur: 6)
        layer.stroke(path, Color(hex: 0xFFF8E6, alpha: 0.55), 2.2)
    }

    static func nail(_ c: GraphicsContext, _ p: CGPoint, _ r: CGFloat = 5) {
        c.shadow(SkinPath.circle(p, r), Color(hex: 0x1A1008, alpha: 0.55), blur: 1.6, x: r * 0.5, y: r * 0.8)
        c.fill(SkinPath.circle(p, r), Color(hex: 0x23211D))
        c.stroke(SkinPath.circle(p, r), Color(hex: 0x0C0B09), 1)
        var glint = Path()
        glint.move(to: CGPoint(x: p.x - r * 0.6, y: p.y - r * 0.22))
        glint.addQuadCurve(to: CGPoint(x: p.x + r * 0.3, y: p.y - r * 0.66), control: CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.76))
        c.stroke(glint, Color(hex: 0xA7A79A), max(0.8, r * 0.26), cap: .round)
    }

    func plate(_ c: GraphicsContext, _ r: CGRect, _ s: PlateSpec) {
        let large = r.width > 200 && r.height > 84
        switch s.kind {
        case .panel:
            var random = SkinRandom(s.seed)
            let corner = Int(random.unit() * 3.99)
            Self.bill(c, r, seed: s.seed, stock: Self.stock(for: s), tears: large ? [corner: random.range(10, 15)] : [:], folds: large, rough: large ? 1.7 : 1.1)
            if let wash = s.wash { c.fill(Path(r.insetBy(dx: 4, dy: 4)), wash) }
            if let edge = s.edge, !s.isLit { c.stroke(Path(r.insetBy(dx: 4.5, dy: 4.5)), edge, large ? 2.4 : 1.6) }
            if large {
                let spots = [CGPoint(x: r.minX + 9, y: r.minY + 9), CGPoint(x: r.maxX - 9, y: r.minY + 9), CGPoint(x: r.maxX - 9, y: r.maxY - 9), CGPoint(x: r.minX + 9, y: r.maxY - 9)]
                for i in 0..<4 where i != corner && (i < 2 || r.height > 220) { Self.nail(c, spots[i], 4.4) }
            } else if r.height > 40 {
                Self.nail(c, CGPoint(x: r.maxX - 6.5, y: r.minY + 6.5), 3.2)
            }
        case .field:
            if s.onGround {
                Self.bill(c, r, seed: s.seed, stock: Self.stock(for: s), rough: 1.0)
                if let wash = s.wash { c.fill(Path(r.insetBy(dx: 3, dy: 3)), wash) }
                if let edge = s.edge, !s.isLit { c.stroke(Path(r.insetBy(dx: 3, dy: 3)), edge, 1.6) }
            } else {
                let box = r.insetBy(dx: 0.8, dy: 0.8)
                c.fill(Path(box), AppTheme.surface.opacity(0.62))
                if let wash = s.wash { c.fill(Path(box), wash) }
                c.stroke(Path(box), s.isLit ? Self.red : (s.edge ?? Self.ink), s.edge == nil ? 1.2 : 2)
                if large { c.stroke(Path(box.insetBy(dx: 3, dy: 3)), Self.ink.opacity(0.8), 0.6) }
            }
        case .selected:
            c.worn(.stamp, in: r) { layer in layer.fill(SkinPath.torn(r.insetBy(dx: 0.5, dy: 0.5), seed: s.seed, rough: 0.6, step: 6), Self.ink) }
            c.fill(Path(r.insetBy(dx: 1, dy: 1)), Self.ink.opacity(0.9))
        case .well:
            c.fill(Path(r), Color(hex: 0x17130D))
            c.stroke(Path(r.insetBy(dx: 0.7, dy: 0.7)), s.edge ?? Color(hex: 0x5D5A4B), 1.4)
        }
    }

    var ruleThickness: (thin: CGFloat, strong: CGFloat) { (1, 7) }

    func rule(_ c: GraphicsContext, _ r: CGRect, isStrong: Bool, isVertical: Bool, color: Color?, seed: Int) {
        let paper = c.environment.colorScheme == .light, line = color ?? (paper ? Self.ink : Self.paper.opacity(0.6))
        let a = isVertical ? r.at(0.5, 0) : r.at(0, 0.5), b = isVertical ? r.at(0.5, 1) : r.at(1, 0.5)
        if isStrong, !isVertical {
            // Printer's Oxford rule: one fat line, one thin.
            c.stroke(SkinPath.line(CGPoint(x: r.minX, y: r.midY - 1.5), CGPoint(x: r.maxX, y: r.midY - 1.5)), line, 3.4)
            c.stroke(SkinPath.line(CGPoint(x: r.minX, y: r.midY + 2.8), CGPoint(x: r.maxX, y: r.midY + 2.8)), line, 1)
        } else {
            c.stroke(SkinPath.line(a, b), line.opacity(isStrong ? 1 : 0.6), isStrong ? 1.6 : 0.9)
        }
    }

    /// A rule that swells into a lozenge, for under headlines.
    static func swell(_ c: GraphicsContext, _ r: CGRect, _ color: Color = ink) {
        let y = r.midY, m = r.midX, k = r.width
        c.fill(SkinPath.polyline([
            CGPoint(x: r.minX, y: y - 0.7), CGPoint(x: m - k * 0.08, y: y - 0.7), CGPoint(x: m, y: y - 4.6), CGPoint(x: m + k * 0.08, y: y - 0.7), CGPoint(x: r.maxX, y: y - 0.7),
            CGPoint(x: r.maxX, y: y + 0.7), CGPoint(x: m + k * 0.08, y: y + 0.7), CGPoint(x: m, y: y + 4.6), CGPoint(x: m - k * 0.08, y: y + 0.7), CGPoint(x: r.minX, y: y + 0.7)
        ], closed: true), color)
    }

    func meter(_ c: GraphicsContext, _ r: CGRect, _ parts: [MeterPart], segments: Int, centerTick: Bool, seed: Int) {
        let paper = c.environment.colorScheme == .light, line = paper ? Self.ink : Self.paper
        let gap: CGFloat = r.height >= 9 ? 3 : (r.height >= 6 ? 1.8 : 0), inner = r.insetBy(dx: gap, dy: gap)
        if gap == 0 { c.fill(Path(r), line.opacity(0.2)) }
        func fill(_ layer: GraphicsContext) {
            var x = inner.minX
            for part in parts {
                let w = inner.width * min(1, part.share)
                layer.fill(Path(CGRect(x: x, y: inner.minY, width: min(w, inner.maxX - x), height: inner.height)), part.color == AppTheme.accent ? (paper ? Self.ink : AppTheme.accent) : AppTheme.fill(part.color))
                x += w
            }
        }
        // Printed: the ink is thin in places but never gone.
        c.drawLayer { layer in layer.opacity = 0.72; fill(layer) }
        c.worn(.stamp, in: r) { fill($0) }
        if gap > 0 { c.stroke(Path(r), line, 1.5) }
        if centerTick { c.stroke(SkinPath.line(r.at(0.5, -0.35), r.at(0.5, 1.35)), line, 1.6) }
    }

    func buttonScheme(_ s: ButtonSpec, current: ColorScheme) -> ColorScheme { s.isPrimary ? .dark : .light }

    func button(_ c: GraphicsContext, _ r: CGRect, _ s: ButtonSpec) {
        if s.isPrimary {
            // The black plate slips a little when the press is moved.
            let slip: CGFloat = s.isHovered && !s.isPressed ? 2.6 : 0
            if slip > 0 { c.fill(Path(r.offsetBy(dx: slip, dy: slip)), Self.ink) }
            c.worn(.stamp, in: r) { $0.fill(Path(r), s.color ?? Self.red) }
            c.fill(Path(r), (s.color ?? Self.red).opacity(s.isPressed ? 1 : 0.86))
            if s.isPressed { c.fill(Path(r), Self.ink.opacity(0.3)) }
        } else {
            if s.onGround {
                Self.bill(c, r, seed: s.seed, rough: 0.9)
            } else {
                c.fill(Path(r), AppTheme.panel.opacity(0.6))
            }
            if s.isHovered || s.isPressed { c.fill(Path(r.insetBy(dx: 1.5, dy: 1.5)), Self.ink.opacity(s.isPressed ? 0.24 : 0.12)) }
            c.stroke(Path(r.insetBy(dx: s.onGround ? 3 : 0.8, dy: s.onGround ? 3 : 0.8)), Self.ink, 1.3)
        }
    }

    func toggle(_ c: GraphicsContext, _ r: CGRect, _ on: CGFloat, seed: Int) {
        // Heads you win, or the black spot.
        c.fill(Path(r), AppTheme.surface)
        c.stroke(Path(r), Self.ink, 1.6)
        let p = CGPoint(x: r.minX + r.height / 2 + (r.width - r.height) * on, y: r.midY), k = r.height * 0.40
        if on > 0.5 {
            c.fill(SkinPath.circle(p + CGPoint(x: 0.8, y: 1.4), k), Color(hex: 0x2A1C08, alpha: 0.5))
            c.fill(SkinPath.circle(p, k), Color(hex: 0xD59A2F))
            c.stroke(SkinPath.circle(p, k), Color(hex: 0x4E330A), 1.1)
            c.fill(SkinPath.circle(p, k * 0.72), Color(hex: 0xEBC05C))
            c.stroke(SkinPath.circle(p, k * 0.72), Color(hex: 0x6F4A10), 0.9)
            c.fill(SkinPath.star(p, k * 0.52, points: 5, waist: 0.45), Color(hex: 0x6F4A10))
        } else {
            c.fill(SkinPath.ragged(p, k, seed: 9, rough: 0.8), Color(hex: 0x14100C))
        }
    }

    func tagScheme(filled: Bool, current: ColorScheme) -> ColorScheme { current }

    func tag(_ c: GraphicsContext, _ r: CGRect, _ color: Color, filled: Bool, seed: Int) {
        c.worn(.stamp, in: r) { layer in
            if filled {
                layer.fill(Path(r), color == AppTheme.accent ? Self.red : AppTheme.fill(color))
            } else {
                layer.stroke(Path(r.insetBy(dx: 0.8, dy: 0.8)), with: .color(color), lineWidth: 1.6)
            }
        }
        if filled { c.fill(Path(r), (color == AppTheme.accent ? Self.red : AppTheme.fill(color)).opacity(0.8)) }
    }

    func pictureShape(_ r: CGRect) -> Path { Path(r) }

    func pictureFrame(_ c: GraphicsContext, _ r: CGRect, _ edge: Color?, isLit: Bool, seed: Int) {
        c.stroke(Path(r.insetBy(dx: 1.2, dy: 1.2)), isLit ? Self.red : (edge ?? Self.ink), 2.4)
        if min(r.width, r.height) > 60 { c.stroke(Path(r.insetBy(dx: 4.6, dy: 4.6)), Self.ink, 0.9) }
    }

    // MARK: Ground

    func ground(_ c: GraphicsContext, _ size: CGSize, _ mode: AppGameMode) {
        let r = CGRect(origin: .zero, size: size)
        c.texture(.wood, in: Path(r), bounds: r)
        let shade: (UInt32, Double)
        switch mode {
        case .aram: shade = (0x14100A, 0.24)
        case .summonersRift: shade = (0x17230F, 0.36)
        case .arena: shade = (0x3A130C, 0.38)
        }
        c.fill(Path(r), Color(hex: shade.0, alpha: shade.1))
        // Pale rectangles where older bills used to hang.
        var random = SkinRandom(41 + mode.index)
        for _ in 0..<Int(size.width * size.height / 150_000) + 2 {
            let w = random.range(90, 190), h = w * random.range(1.1, 1.4)
            let bill = CGRect(x: random.range(-30, size.width - 40), y: random.range(40, size.height), width: w, height: h)
            c.fill(SkinPath.torn(bill, seed: Int(w * 10), rough: 1.6), Color(hex: 0xD9CBA2, alpha: 0.055))
            Self.nail(c, bill.at(0.5, 0.05), 3)
        }
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFC46B, alpha: 0.13), .clear]), center: r.at(0.5, 0.1), startRadius: 0, endRadius: max(size.width, size.height) * 0.62))
        c.fill(Path(r), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.42)]), center: r.center, startRadius: min(size.width, size.height) * 0.42, endRadius: max(size.width, size.height) * 0.72))
    }

    func emblem(_ c: GraphicsContext, _ r: CGRect, _ mode: AppGameMode) {
        let h = min(r.height, r.width * 1.3) * 0.94, w = h * 0.76, bill = CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h)
        var sheet = c
        sheet.translateBy(x: r.midX, y: r.midY)
        sheet.rotate(by: .degrees(-3))
        sheet.translateBy(x: -r.midX, y: -r.midY)
        Self.bill(sheet, bill, seed: 77, tears: [1: h * 0.2])
        sheet.stroke(Path(bill.insetBy(dx: w * 0.12, dy: h * 0.12)), Self.ink, 1.6)
        MapGlyph.draw(mode, in: CGRect(center: bill.at(0.5, 0.5), radius: w * 0.23), context: sheet, lineWidth: 2.6, ink: .color(Self.ink))
        Self.nail(sheet, bill.at(0.5, 0.055), 4)
    }

    // MARK: Drawings

    static func coinRim(_ c: GraphicsContext, _ p: CGPoint, _ r: CGFloat) {
        c.shadow(SkinPath.circle(p, r), Color(hex: 0x2A1C08, alpha: 0.5), blur: 1.4, x: 1.4, y: 2.4)
        c.fill(SkinPath.circle(p, r), Color(hex: 0xD59A2F))
        c.stroke(SkinPath.circle(p, r), Color(hex: 0x4E330A), 1.2)
        if r > 13 {
            var milled = Path()
            for i in 0..<26 { milled.addPath(SkinPath.line(.dial(p, r - 3.2, CGFloat(i) * 360 / 26), .dial(p, r - 0.8, CGFloat(i) * 360 / 26))) }
            c.stroke(milled, Color(hex: 0x6F4A10), 1)
        }
        let k = r - max(1.6, r * 0.14)
        c.fill(SkinPath.circle(p, k), Color(hex: 0xEBC05C))
        c.stroke(SkinPath.circle(p, k), Color(hex: 0x6F4A10), r > 13 ? 1.1 : 0.8)
    }

    static func spot(_ c: GraphicsContext, _ p: CGPoint, _ r: CGFloat, seed: Int) {
        let shape = SkinPath.ragged(p, r, seed: seed, rough: min(1.6, r * 0.07))
        c.fill(shape, Color(hex: 0x14100C))
        c.stroke(shape, Color(hex: 0x14100C), 1.4, join: .round)
    }
}

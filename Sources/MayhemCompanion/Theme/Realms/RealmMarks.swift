import SwiftUI

/// The small drawings of the five regions: marks in charts, lamps, keys, crests, and what turns while something loads.
enum RealmMarks {
    private static func isLight(_ c: GraphicsContext) -> Bool { c.environment.colorScheme == .light }

    // MARK: Charts

    static func grid(_ c: GraphicsContext, _ a: CGPoint, _ b: CGPoint, isBase: Bool, seed: Int, _ realm: Realm) {
        let ink = AppTheme.inkPrimary, line = SkinPath.line(a, b)
        switch realm {
        case .ionia: c.stroke(SkinPath.freehand(a, b, seed: seed, wobble: isBase ? 0.8 : 0.3), ink.opacity(isBase ? 0.85 : 0.17), isBase ? 2 : 0.8, cap: .round)
        case .piltover: c.stroke(line, ink.opacity(isBase ? 0.95 : 0.18), isBase ? 1.8 : 0.8)
        case .isles: c.stroke(line, ink.opacity(isBase ? 0.75 : 0.18), isBase ? 1.2 : 0.7)
        case .star: c.stroke(line, ink.opacity(isBase ? 0.85 : 0.30), isBase ? 1.6 : 1.3, dash: isBase ? [] : [0.1, 5.5], cap: .round)
        case .freljord:
            c.stroke(line, .black.opacity(isBase ? 0.75 : 0.38), isBase ? 2.2 : 1)
            c.stroke(line.offsetBy(dx: 0, dy: isBase ? 1.6 : 1), Color(hex: 0xE8C79A, alpha: isBase ? 0.36 : 0.14), 0.8)
        }
    }

    static func line(_ c: GraphicsContext, _ points: [CGPoint], area: Path, box: CGRect, base: CGFloat, color: Color, fill: Color, width: CGFloat, isFilled: Bool, seed: Int, _ realm: Realm) {
        let path = SkinPath.polyline(points), room = box.width / CGFloat(max(1, points.count))
        func fade(_ top: Double, _ low: Double) { c.fill(area, with: .linearGradient(Gradient(colors: [fill.opacity(top), fill.opacity(low)]), startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: base))) }
        switch realm {
        case .ionia:
            if isFilled { fade(0.42, 0.10) }
            c.marker(points, width * 1.5, AppTheme.inkPrimary, seed: seed, passes: 1, wobble: 0.3, sharp: true)
            if let end = points.last { IoniaCraft.flower(c, end, 7, turn: 14) }
        case .piltover:
            if isFilled { SkinChart.hatch(c, area, fill.opacity(0.42), step: 7, width: 2.6); fade(0.30, 0.16) }
            c.stroke(path.offsetBy(dx: 1.4, dy: 1.4), AppTheme.inkPrimary.opacity(0.85), width, join: .miter)
            c.stroke(path, fill, width * 1.15, join: .miter)
            if room > 11 { for p in points { c.fill(SkinPath.circle(p, 3), AppTheme.panel); c.stroke(SkinPath.circle(p, 3), AppTheme.inkPrimary, 1.4) } }
        case .isles:
            if isFilled { fade(0.34, 0.02) }
            if !isLight(c) { c.drawLayer { layer in layer.addFilter(.blur(radius: 4)); layer.stroke(path, fill, width * 2, join: .round) } }
            c.stroke(path, isLight(c) ? AppTheme.inkPrimary.opacity(0.85) : IslesCraft.soulPale, width * 0.8, join: .round)
            if room > 15 { for p in points { c.stroke(SkinPath.circle(p, 2.6), isLight(c) ? IslesCraft.pencil : IslesCraft.soul, 1.3) } }
        case .star:
            if isFilled { SkinChart.hatch(c, area, fill.opacity(0.55), step: 6, width: 2.4); fade(0.22, 0.12) }
            c.stroke(path, StarlightCraft.ink, width + 2.6, cap: .round, join: .round)
            c.stroke(path, fill, width, cap: .round, join: .round)
            if room > 20 { for (i, p) in points.enumerated() { StarlightCraft.plump(c, p, 4.6, turn: CGFloat(i) * 24, line: 0.7) } } else if let end = points.last { StarlightCraft.plump(c, end, 7, line: 0.9) }
        case .freljord:
            if isFilled { fade(0.55, 0.06) }
            c.stroke(path, .black.opacity(0.65), width + 2.6, join: .round)
            c.stroke(path, fill, width * 1.1, cap: .round, join: .round)
            c.stroke(path.offsetBy(dx: 0, dy: -width * 0.35), .white.opacity(0.45), 0.8, cap: .round, join: .round)
            if room > 13 { for p in points { c.fill(SkinPath.circle(p, 2.6), FreljordCraft.snow) } }
        }
    }

    static func column(_ c: GraphicsContext, _ r: CGRect, _ fill: Color, isLit: Bool, seed: Int, _ realm: Realm) {
        guard r.height > 0.5, r.width > 0.5 else { return }
        switch realm {
        case .ionia:
            c.fill(SkinPath.torn(r, seed: seed, rough: min(1.2, r.width * 0.06), step: 9), fill.opacity(0.42))
            IoniaCraft.stroke(c, r, fill, seed: seed)
            if isLit { IoniaCraft.flower(c, CGPoint(x: r.midX, y: r.minY - 1), min(9, max(5, r.width * 0.5)), turn: 12) }
        case .piltover:
            c.fill(Path(r.offsetBy(dx: 1.6, dy: 0)), AppTheme.inkPrimary.opacity(0.8))
            c.fill(Path(r), fill)
            var layer = c
            layer.clip(to: Path(r))
            layer.fill(SkinPath.polyline([r.at(0, 0), r.at(0.45, 0), r.at(0.15, 1), r.at(0, 1)], closed: true), .white.opacity(0.24))
            if isLit { let p = CGPoint(x: r.midX, y: r.minY - 2), k = min(8, max(5, r.width * 0.45)), gem = SkinPath.polyline((0..<6).map { .dial(p, k, CGFloat($0) * 60 + 90) }, closed: true); c.fill(gem, PiltoverCraft.gold); c.stroke(gem, PiltoverCraft.ink, 1.3) }
        case .isles:
            c.fill(Path(r), with: .linearGradient(Gradient(colors: [fill, fill.opacity(0.62)]), startPoint: r.origin, endPoint: r.at(0, 1)))
            c.stroke(Path(r), AppTheme.inkPrimary.opacity(0.55), 0.8)
            if isLit { IslesCraft.ring(c, CGRect(x: r.midX - max(9, r.width * 0.8), y: r.minY - 6, width: max(18, r.width * 1.6), height: 12), seed: seed, color: isLight(c) ? IslesCraft.pencil : IslesCraft.soul, width: 1.4) }
        case .star:
            let k = min(r.width / 2, 7, r.height / 2), bar = UnevenRoundedRectangle(topLeadingRadius: k, topTrailingRadius: k, style: .continuous).path(in: r)
            c.fill(bar, fill.opacity(0.62)); SkinChart.hatch(c, bar, fill, step: 6, width: 2.4)
            c.stroke(bar, StarlightCraft.ink, 1.2)
            if isLit { StarlightCraft.plump(c, CGPoint(x: r.midX, y: r.minY - 4), min(9, max(5.5, r.width * 0.45)), line: 0.9) }
        case .freljord:
            c.fill(Path(r), with: .linearGradient(Gradient(colors: [fill, fill.opacity(0.62)]), startPoint: r.origin, endPoint: r.at(0, 1)))
            c.fill(Path(CGRect(x: r.minX, y: r.minY, width: max(1, r.width * 0.22), height: r.height)), .white.opacity(0.32))
            c.stroke(Path(r), .black.opacity(0.65), 1)
            if r.width > 7 { FreljordCraft.snowCap(c, CGPoint(x: r.minX - 1, y: r.minY + 1), CGPoint(x: r.maxX + 1, y: r.minY + 1), min(5, max(3, r.width * 0.2)), seed: seed) }
            if isLit { c.fill(SkinPath.circle(CGPoint(x: r.midX, y: r.minY), 16), with: .radialGradient(Gradient(colors: [FreljordCraft.ember.opacity(0.75), .clear]), center: CGPoint(x: r.midX, y: r.minY), startRadius: 0, endRadius: 16)) }
        }
    }

    static func dot(_ c: GraphicsContext, _ p: CGPoint, _ k: CGFloat, _ fill: Color, seed: Int, _ realm: Realm) {
        switch realm {
        case .ionia:
            let drop = SkinPath.ragged(p, k * 1.1, seed: seed, rough: k * 0.12, points: 14)
            c.fill(drop, fill); c.stroke(drop, IoniaCraft.ink, 1)
        case .piltover:
            let gem = SkinPath.polyline((0..<6).map { .dial(p, k * 1.25, CGFloat($0) * 60 + 90) }, closed: true)
            c.fill(gem.offsetBy(dx: 1, dy: 1), AppTheme.inkPrimary); c.fill(gem, fill); c.stroke(gem, PiltoverCraft.ink, 1)
        case .isles:
            c.fill(SkinPath.circle(p, k), fill); c.stroke(SkinPath.circle(p, k), AppTheme.inkPrimary.opacity(0.8), 0.9)
        case .star: StarlightCraft.plump(c, p, k * 1.3, color: fill, turn: CGFloat(seed % 5) * 14, line: 0.8)
        case .freljord:
            c.fill(SkinPath.circle(p + CGPoint(x: 0.6, y: 1.2), k * 1.05), .black.opacity(0.55))
            c.fill(SkinPath.circle(p, k), fill); c.stroke(SkinPath.circle(p, k), FreljordCraft.snow, 1.3)
        }
    }

    static func cell(_ c: GraphicsContext, _ r: CGRect, _ fill: Color, on: Bool, strength: Double, k: Double, seed: Int, _ realm: Realm) {
        let ink = AppTheme.inkPrimary
        switch realm {
        case .ionia:
            // Squares of leaf: gold where there was a game.
            c.stroke(Path(r.insetBy(dx: 0.4, dy: 0.4)), ink.opacity(0.16), 0.7)
            if on { c.fill(SkinPath.torn(r.insetBy(dx: 0.7, dy: 0.7), seed: seed, rough: 0.5, step: 4), fill.opacity(k)) }
        case .piltover:
            c.fill(Path(r), on ? fill.opacity(k) : ink.opacity(0.08))
            if on, strength > 0.75 { c.stroke(Path(r.insetBy(dx: 0.5, dy: 0.5)), ink, 1) }
        case .isles:
            c.fill(Path(r), on ? fill.opacity(k) : ink.opacity(0.08))
            c.stroke(Path(r.insetBy(dx: 0.3, dy: 0.3)), ink.opacity(on ? 0.45 : 0.12), 0.6)
        case .star:
            c.fill(Path(roundedRect: r, cornerRadius: r.width * 0.28), on ? fill.opacity(k) : ink.opacity(0.07))
            if on, strength > 0.75 { c.fill(SkinPath.star(r.center, r.width * 0.34, points: 5, waist: 0.5), .white.opacity(0.92)) }
        case .freljord:
            c.fill(Path(roundedRect: r, cornerRadius: 1.5), on ? fill.opacity(k) : .black.opacity(0.32))
            if on { c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: max(1, r.height * 0.2))), .white.opacity(0.35)) }
        }
    }

    // MARK: Small things

    static func lamp(_ c: GraphicsContext, _ r: CGRect, isOn: Bool, color: Color, _ realm: Realm) {
        let p = r.center, k = r.width / 2, fill = AppTheme.fill(color)
        switch realm {
        case .ionia: if isOn { IoniaCraft.flower(c, p, k, turn: 10) } else { c.stroke(SkinPath.circle(p, k - 1).trimmedPath(from: 0.05, to: 0.9), AppTheme.inkPrimary, 1.7, cap: .round) }
        case .piltover:
            let gem = SkinPath.polyline((0..<6).map { .dial(p, k, CGFloat($0) * 60 + 90) }, closed: true)
            c.fill(gem, isOn ? fill : .clear); c.stroke(gem, AppTheme.inkPrimary, 1.4)
        case .isles: if isOn { IslesCraft.wisp(c, p + CGPoint(x: 0, y: k * 0.35), k * 0.46) } else { c.stroke(SkinPath.circle(p, k * 0.78), AppTheme.inkPrimary.opacity(0.8), 1.3) }
        case .star: StarlightCraft.plump(c, p, k * 0.82, color: isOn ? StarlightCraft.star : .white, line: 0.7)
        case .freljord:
            // A coal, burning or not.
            if isOn { c.fill(SkinPath.circle(p, k * 1.5), with: .radialGradient(Gradient(colors: [FreljordCraft.ember, FreljordCraft.ember.opacity(0)]), center: p, startRadius: 0, endRadius: k * 1.5)) }
            c.fill(SkinPath.ragged(p, k * 0.72, seed: 4, rough: k * 0.08, points: 10), isOn ? Color(hex: 0xFFE2A0) : Color(hex: 0x4A3B30))
            c.stroke(SkinPath.ragged(p, k * 0.72, seed: 4, rough: k * 0.08, points: 10), isOn ? Color(hex: 0xE8722A) : Color(hex: 0xBFA688), 1.1)
        }
    }

    static func mark(_ c: GraphicsContext, _ r: CGRect, _ fill: Color, seed: Int, _ realm: Realm) {
        switch realm {
        case .ionia: IoniaCraft.stroke(c, r.insetBy(dx: 0.4, dy: 0), fill, seed: seed)
        case .piltover: c.fill(Path(r.offsetBy(dx: 1, dy: 1)), PiltoverCraft.ink.opacity(0.7)); c.fill(Path(r), fill)
        case .isles: c.stroke(SkinPath.freehand(r.at(0.5, 0.02), r.at(0.5, 0.98), seed: seed, wobble: 0.6), fill, max(2, r.width * 0.72), cap: .round)
        case .star:
            let bar = Capsule().path(in: r)
            c.fill(bar, fill); c.stroke(bar, StarlightCraft.ink, 0.9)
        case .freljord:
            c.fill(Path(roundedRect: r, cornerRadius: 1.2), fill)
            c.fill(Path(CGRect(x: r.minX, y: r.minY, width: max(0.8, r.width * 0.3), height: r.height)), .white.opacity(0.4))
            c.stroke(Path(roundedRect: r, cornerRadius: 1.2), .black.opacity(0.6), 0.8)
        }
    }

    static func key(_ c: GraphicsContext, _ r: CGRect, ink: Color, isColored: Bool, seed: Int, _ realm: Realm) {
        switch realm {
        case .ionia: c.stroke(SkinPath.freehandBox(r, seed: seed, wobble: 0.5), ink, 1.4, cap: .round)
        case .piltover: c.fill(PiltoverCraft.hexagon(r, 5), AppTheme.inkPrimary.opacity(0.06)); c.stroke(PiltoverCraft.hexagon(r, 5), ink, 1.4)
        case .isles: c.stroke(SkinPath.cut(r, 3), ink.opacity(0.85), 1); c.stroke(SkinPath.cut(r.insetBy(dx: 2.2, dy: 2.2), 2.4), (isColored ? ink : IslesCraft.pencil).opacity(0.6), 0.7)
        case .star:
            let cap = Path(roundedRect: r, cornerRadius: 6, style: .continuous)
            c.fill(cap.offsetBy(dx: 0, dy: 1.4), StarlightCraft.ink.opacity(0.25)); c.fill(cap, .white); c.stroke(cap, ink, 1.3)
        case .freljord:
            let cap = Path(roundedRect: r, cornerRadius: 3)
            c.fill(cap, .black.opacity(0.36)); c.stroke(cap, ink.opacity(0.8), 1.1)
        }
    }

    // MARK: Waiting

    static func spinner(_ c: GraphicsContext, _ r: CGRect, _ t: Double, _ realm: Realm) {
        let p = r.center, R = min(r.width, r.height) / 2, isSmall = R < 13
        switch realm {
        case .ionia:
            // A crane on the wing.
            if !isSmall, let crane = RealmAssets.frame("ionia/crane.heic", Int(t * 13) % 11, of: 11) { c.draw(Image(decorative: crane, scale: 2), in: CGRect(center: p + CGPoint(x: 0, y: sin(t * 4) * R * 0.08), radius: R * 1.35)) } else {
                c.stroke(SkinPath.circle(p, R * 0.8).trimmedPath(from: 0, to: 0.82).rotated(by: t * 260, around: p), AppTheme.inkPrimary, max(1.6, R * 0.22), cap: .round)
            }
        case .piltover:
            for i in 0..<6 {
                let phase = (t * 1.2 - Double(i) / 6).truncatingRemainder(dividingBy: 1), light = max(0.2, 1 - abs(phase - 0.5) * 2)
                c.fill(SkinPath.polyline([.dial(p, R * 0.34, CGFloat(i) * 60 + 4), .dial(p, R * 0.98, CGFloat(i) * 60), .dial(p, R * 0.98, CGFloat(i) * 60 + 60), .dial(p, R * 0.34, CGFloat(i) * 60 + 56)], closed: true).insetBy(R * 0.05), (i % 2 == 0 ? AppTheme.accentFill : PiltoverCraft.gold).opacity(light))
            }
        case .isles:
            if isSmall { for i in 0..<3 { IslesCraft.wisp(c, .dial(p, R * 0.58, CGFloat(t * 130) + CGFloat(i) * 120), R * 0.18) } } else {
                var swing = c
                swing.rotateAround(p + CGPoint(x: 0, y: -R), sin(t * 3) * 16)
                swing.fill(SkinPath.circle(p, R), with: .radialGradient(Gradient(colors: [IslesCraft.soul.opacity(0.45 + 0.2 * sin(t * 5)), .clear]), center: p, startRadius: 0, endRadius: R))
                swing.draw(RealmAssets.image("isles/lantern.heic"), in: CGRect(center: p, radius: R))
            }
        case .star:
            var turn = c
            turn.rotateAround(p, sin(t * 3) * 24 + t * 50)
            if isSmall { StarlightCraft.plump(turn, p, R * 0.8, line: max(0.7, R * 0.07)) } else { turn.draw(RealmAssets.image("star/gem.heic"), in: CGRect(center: p, radius: R)) }
        case .freljord:
            if !isSmall, let poro = RealmAssets.frame("freljord/poro-jump.heic", Int(t * 8) % 4, of: 4) {
                c.draw(Image(decorative: poro, scale: 2), in: CGRect(center: p + CGPoint(x: 0, y: -abs(sin(t * 6)) * R * 0.22), radius: R * 1.3))
            } else {
                for i in 0..<6 {
                    let phase = (t * 1.1 - Double(i) / 6).truncatingRemainder(dividingBy: 1), light = max(0.2, 1 - abs(phase - 0.5) * 2.2), tip = CGPoint.dial(p, R * 0.94, CGFloat(i) * 60), q = CGPoint.dial(p, R * 0.58, CGFloat(i) * 60)
                    c.stroke(SkinPath.line(p, tip), FreljordCraft.snow.opacity(light), max(1.2, R * 0.13), cap: .round)
                    c.stroke(SkinPath.polyline([.dial(q, R * 0.3, CGFloat(i) * 60 - 50), q, .dial(q, R * 0.3, CGFloat(i) * 60 + 50)]), FreljordCraft.snow.opacity(light), max(1, R * 0.1), cap: .round)
                }
            }
        }
    }

    // MARK: Crest

    static func crest(_ c: GraphicsContext, _ r: CGRect, _ p: SkinCrest.Parts, _ color: Color, line: CGFloat, seed: Int, _ realm: Realm) {
        let gem = p.gem.boundingRect.center, k = r.width * 0.20
        switch realm {
        case .ionia:
            for (i, f) in p.feathers.enumerated() { c.fill(f, i % 2 == 0 ? IoniaCraft.gold : Color(hex: 0xEFCF7E)); c.stroke(f, IoniaCraft.ink, line * 0.8, join: .round) }
            if let crown = p.crown { c.fill(crown, IoniaCraft.seal); c.stroke(crown, IoniaCraft.ink, line * 0.8) }
            c.fill(p.shield, IoniaCraft.paper); c.stroke(p.shield, IoniaCraft.ink, line * 2, join: .round)
            c.fill(p.inner, color.opacity(0.55)); c.stroke(p.inner, IoniaCraft.ink.opacity(0.6), line * 0.6)
            IoniaCraft.stamp(c, "ionia/emblem.png", CGRect(center: gem, radius: k * 1.25), IoniaCraft.ink)
        case .piltover:
            for (i, f) in p.feathers.enumerated() { c.fill(f, i % 2 == 0 ? PiltoverCraft.gold : PiltoverCraft.rust); c.stroke(f, PiltoverCraft.ink, line, join: .miter) }
            if let crown = p.crown { c.fill(crown, PiltoverCraft.cream); c.stroke(crown, PiltoverCraft.ink, line) }
            c.fill(p.shield, PiltoverCraft.cream); c.stroke(p.shield, PiltoverCraft.ink, line * 1.8, join: .miter)
            c.fill(p.inner, color); c.stroke(p.inner, PiltoverCraft.ink, line)
            IoniaCraft.stamp(c, "piltover/emblem.png", CGRect(center: gem, radius: k * 1.3), PiltoverCraft.ink)
        case .isles:
            for f in p.feathers { c.fill(f, Color(hex: 0x4A3A2C)); c.stroke(f, IslesCraft.paper.opacity(0.75), line * 0.7) }
            if let crown = p.crown { c.shadow(crown, IslesCraft.soul, blur: 4, y: 0); c.fill(crown, IslesCraft.soul) }
            c.fill(p.shield, IslesCraft.paper); c.stroke(p.shield, IslesCraft.sepia, line * 1.6, join: .round)
            c.fill(p.inner, IslesCraft.black); c.fill(p.inner, color.opacity(0.55))
            c.shadow(SkinPath.circle(gem, k * 0.7), IslesCraft.soul, blur: r.width * 0.08, y: 0)
            IoniaCraft.stamp(c, "isles/emblem.png", CGRect(center: gem, radius: k * 1.3), IslesCraft.soulPale)
        case .star:
            for (i, f) in p.feathers.enumerated() { c.fill(f, i % 2 == 0 ? .white : Color(hex: 0xFFD6EC)); c.stroke(f, StarlightCraft.ink, line * 1.1, join: .round) }
            if let crown = p.crown { c.fill(crown, StarlightCraft.star); c.stroke(crown, StarlightCraft.ink, line * 1.2, join: .round) }
            c.fill(p.shield, with: StarlightCraft.holo(r)); c.stroke(p.shield, StarlightCraft.ink, line * 1.5, join: .round)
            c.fill(p.inner, color); c.fill(p.inner, .white.opacity(0.22)); c.stroke(p.inner, .white, line)
            c.draw(RealmAssets.image("star/gem.heic"), in: CGRect(center: gem, radius: k * 1.25))
        case .freljord:
            for (i, f) in p.feathers.enumerated() { c.fill(f, with: .linearGradient(Gradient(colors: [Color(hex: 0xEAF4FF), Color(hex: i % 2 == 0 ? 0x7FA6DC : 0x9FC0EA)]), startPoint: f.boundingRect.origin, endPoint: f.boundingRect.at(1, 1))); c.stroke(f, Color(hex: 0x23406E), line * 0.8, join: .round) }
            if let crown = p.crown { c.fill(crown, FreljordCraft.ember); c.stroke(crown, FreljordCraft.char, line) }
            FreljordCraft.planks(c, p.shield, p.shield.boundingRect, board: max(8, r.height * 0.24), texture: "sign", seed: 3, calm: 0); c.stroke(p.shield, FreljordCraft.char, line * 1.6, join: .round)
            c.fill(p.inner, color.opacity(0.88)); c.stroke(p.inner, FreljordCraft.char, line * 0.9)
            IoniaCraft.stamp(c, "freljord/emblem.png", CGRect(center: gem, radius: k * 1.35), FreljordCraft.snow)
        }
    }

    // MARK: The brand mark

    static func facet(_ c: GraphicsContext, _ path: Path, _ w: CGFloat, _ realm: Realm) {
        switch realm {
        case .ionia: c.stroke(path, IoniaCraft.ink, w * 0.07, join: .round)
        case .piltover: c.stroke(path, PiltoverCraft.ink, w * 0.08, join: .miter)
        case .isles: c.stroke(path, IslesCraft.sepia, w * 0.06, join: .round)
        case .star: c.stroke(path, StarlightCraft.ink, w * 0.08, join: .round)
        case .freljord: c.stroke(path, FreljordCraft.char, w * 0.07, join: .miter)
        }
    }

    // MARK: The menu

    /// How the chosen word of a menu is marked. `r` is the box of the word.
    static func chosen(_ c: GraphicsContext, _ r: CGRect, _ realm: Realm, isMode: Bool) {
        let low = r.maxY - 3, line = SkinPath.line(CGPoint(x: r.minX + 1, y: low), CGPoint(x: r.maxX - 1, y: low))
        switch realm {
        case .freljord:
            c.drawLayer { layer in layer.addFilter(.blur(radius: 4)); layer.stroke(line, FreljordCraft.ember.opacity(0.9), 3.4, cap: .round) }
            c.stroke(line, Color(hex: 0xFFC46A), 2.2, cap: .round)
        case .ionia:
            if isMode { IoniaCraft.stroke(c, CGRect(x: r.minX - 1, y: low - 1.4, width: r.width + 2, height: 3), IoniaCraft.seal, seed: 4) } else {
                let seal = r.insetBy(dx: -11, dy: -3), path = SkinPath.torn(seal, seed: 6, rough: 0.9, step: 6)
                c.shadow(path, .black.opacity(0.35), blur: 2, y: 1.5)
                c.fill(path, AppTheme.accentFill.opacity(0.95)); c.worn(.stamp, in: seal) { $0.fill(path, AppTheme.accentFill) }
            }
        case .piltover: c.stroke(line, AppTheme.accentFill, 2.4)
        case .isles: isMode ? c.stroke(SkinPath.freehand(CGPoint(x: r.minX, y: low), CGPoint(x: r.maxX, y: low - 1), seed: 4, wobble: 0.8), IslesCraft.pencil, 1.8, cap: .round) : IslesCraft.ring(c, r.insetBy(dx: -9, dy: -1))
        case .star: isMode ? IslesCraft.ring(c, r.insetBy(dx: -9, dy: 0), seed: 9, color: Color(hex: 0xE0357C), width: 2) : StarlightCraft.highlight(c, r.insetBy(dx: -4, dy: 4), StarlightCraft.pink.opacity(0.5), seed: 3)
        }
    }

    // MARK: Tabs of the window

    /// What lies under a map or a page in the plain bar, for the small pictures of the looks.
    static func shellTab(_ c: GraphicsContext, _ r: CGRect, isMap: Bool, on: Bool, seed: Int, _ realm: Realm, craft: any SkinCraft) {
        if on { craft.plate(c, r.insetBy(dx: 0, dy: 1), PlateSpec(kind: .selected, onGround: true, seed: seed)) }
    }

    // MARK: How the glyphs are drawn

    static func pen(_ realm: Realm) -> (CGFloat, CGLineCap, CGLineJoin) {
        switch realm {
        case .ionia: (2.9, .round, .round)
        case .piltover: (2.7, .square, .miter)
        case .isles: (2.4, .round, .round)
        case .star: (3.2, .round, .round)
        case .freljord: (3.4, .round, .round)
        }
    }
}

extension Path {
    func rotated(by degrees: Double, around p: CGPoint) -> Path { applying(CGAffineTransform(translationX: p.x, y: p.y).rotated(by: degrees * .pi / 180).translatedBy(x: -p.x, y: -p.y)) }

    /// The same outline a little smaller, seen from its middle.
    func insetBy(_ d: CGFloat) -> Path {
        let r = boundingRect, k = max(0.1, 1 - d * 2 / max(1, max(r.width, r.height)))
        return applying(CGAffineTransform(translationX: r.midX, y: r.midY).scaledBy(x: k, y: k).translatedBy(x: -r.midX, y: -r.midY))
    }
}

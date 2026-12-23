import SwiftUI

extension DNAAxis {
    var title: String {
        switch id {
        case "dmg": "Damage"
        case "tank": "Front line"
        case "sup": "Support"
        case "snow": "Snowballs"
        case "vision": "Vision"
        case "control": "Crowd control"
        case "kp": "Part in kills"
        case "surv": "Staying alive"
        default: AppTheme.sentenceCase(label)
        }
    }

    var meaning: String {
        switch id {
        case "dmg": "damage a minute"
        case "tank": "taken and blocked a game"
        case "sup": "healed and shielded a game"
        case "snow": "hit in a game"
        case "vision": "vision score a minute"
        case "control": "seconds a game"
        case "kp": "of your team's kills"
        case "surv": "KDA"
        default: ""
        }
    }

    /// The value without the short unit the archive writes after it.
    var figure: String {
        let bare = rawLabel.replacingOccurrences(of: "/m", with: "").replacingOccurrences(of: "/g", with: "")
        return Int(bare).map { $0.formatted() } ?? bare
    }
}

/// The six sides of a player: a rose window, a star chart, a compass, a gauge, a cobweb, a plain wheel,
/// a round stroke of ink, a brass dial, chains, a night sky or a shield.
struct PlaystyleWheel: View {
    let axes: [DNAAxis]
    /// A second player drawn over the first.
    var other: [DNAAxis] = []
    /// Tells two players apart: the first and the second.
    var colors: (own: Color, other: Color)?
    /// The side that is pointed at in the list beside the wheel.
    var lit: String?
    var showsLabels = true
    var labelSize: CGFloat = 13.5
    @Environment(\.skinIsStill) private var isStill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    var body: some View {
        WheelFace(axes: axes, other: other, own: colors?.own, rival: colors?.other ?? AppTheme.loss, lit: axes.firstIndex { $0.id == lit }, showsLabels: showsLabels, labelSize: labelSize, k: isStill || reduceMotion ? 1 : drawn)
            .onAppear { withAnimation(AppTheme.skin == .mayhem ? .easeOut(duration: 0.5) : .spring(duration: 0.9, bounce: AppTheme.skin == .bountyBoard ? 0.35 : 0.12).delay(0.12)) { drawn = 1 } }
            .accessibilityElement()
            .accessibilityLabel(axes.map { "\($0.title): \($0.figure) \($0.meaning)" }.joined(separator: ", "))
    }
}

private struct WheelFace: View, Animatable {
    let axes, other: [DNAAxis]
    let own: Color?
    let rival: Color
    let lit: Int?
    let showsLabels: Bool
    let labelSize: CGFloat
    nonisolated var k: CGFloat
    nonisolated var animatableData: CGFloat {
        get { k }
        set { k = newValue }
    }

    private static let panes: [UInt32] = [0xC2272D, 0x1F55A5, 0x2E7D4F, 0x7FB2D9, 0xE5A823, 0x6A3D9A]

    var body: some View {
        let axes = axes, other = other, own = own, rival = rival, lit = lit, showsLabels = showsLabels, k = k, labelSize = labelSize, grown = labelSize / 13.5
        Canvas { c, size in
            let o = CGPoint(x: size.width / 2, y: size.height / 2), n = max(axes.count, 3), room: CGFloat = showsLabels ? 10 + 24 * grown : 6
            let R = min(showsLabels ? (size.width / 2 - 20 - 96 * grown) / 0.87 : size.width / 2 - 6, size.height / 2 - room)
            guard R > 10 else { return }
            let step = 360 / CGFloat(n), tip: (Int, CGFloat) -> CGPoint = { .dial(o, $1, CGFloat($0) * step) }
            let reach: (DNAAxis) -> CGFloat = { max(0.08, min(1, CGFloat($0.score))) * k }
            let shape: ([DNAAxis]) -> Path = { list in SkinPath.polyline(list.enumerated().map { tip($0, R * reach($1)) }, closed: true) }
            let ink = AppTheme.inkPrimary
            switch AppTheme.skin {
            case .stainedGlass:
                // A petal ends in a half circle, so its straight sides stop earlier.
                let bulge = cos((step / 2 - 1.5) * .pi / 180) + sin((step / 2 - 1.5) * .pi / 180), area = CGRect(center: o, radius: R)
                let petal: (Int, CGFloat) -> Path = { SkinPath.petal(o, inner: R * 0.17, outer: $1 / bulge, angle: CGFloat($0) * step, half: step / 2) }
                c.fill(SkinPath.circle(o, R + 7), GlassCraft.lead)
                c.fill(SkinPath.circle(o, R + 1), Color(hex: 0x1B2138))
                c.texture(.glassField, in: SkinPath.circle(o, R + 1), bounds: area, opacity: 0.45, seed: 2)
                c.rim(SkinPath.circle(o, R + 7), Color(hex: 0x8D8A80), width: 2, blur: 1)
                for i in 0..<n { c.stroke(SkinPath.line(.dial(o, R * 0.7, (CGFloat(i) + 0.5) * step), .dial(o, R + 2, (CGFloat(i) + 0.5) * step)), GlassCraft.lead, 5) }
                for (i, axis) in axes.enumerated() {
                    let color = own.map { AppTheme.fill($0) } ?? Color(hex: Self.panes[i % Self.panes.count]), whole = petal(i, R)
                    c.fill(whole, Color(hex: 0x23262E))
                    c.texture(.glassField, in: whole, bounds: area, opacity: 0.4, seed: i)
                    c.stroke(whole, GlassCraft.lead, 5)
                    let part = petal(i, max(R * 0.34, R * reach(axis)))
                    c.fill(part, color.opacity(lit == nil || lit == i ? 1 : 0.5))
                    c.texture(.glassPale, in: part, bounds: area, opacity: 0.9, seed: i + 3, mode: .softLight)
                    c.fill(part, with: .radialGradient(Gradient(colors: [.white.opacity(lit == i ? 0.72 : 0.5), .white.opacity(0)]), center: o, startRadius: R * 0.1, endRadius: R * 0.9))
                    c.stroke(part, GlassCraft.lead, 3.6)
                }
                c.fill(SkinPath.circle(o, R * 0.2), GlassCraft.lead)
                c.fill(SkinPath.circle(o, R * 0.15), Color(hex: 0xF6E7B4))
                c.texture(.glassPale, in: SkinPath.circle(o, R * 0.15), bounds: CGRect(center: o, radius: R * 0.15), opacity: 0.6)
            case .arcana:
                let ink = ArcanaCraft.ink
                c.fill(SkinPath.circle(o, R + 10), Color(hex: 0x1D3A5F))
                c.stroke(SkinPath.circle(o, R + 10), ink, 2)
                c.stroke(SkinPath.circle(o, R + 4), ArcanaCraft.gold, 1.4)
                for i in 0..<48 { c.stroke(SkinPath.line(.dial(o, R + 4, CGFloat(i) * 7.5), .dial(o, R + (i % 8 == 0 ? 10 : 7), CGFloat(i) * 7.5)), ArcanaCraft.gold, 1) }
                var random = SkinRandom(9)
                for _ in 0..<46 { let p = CGPoint.dial(o, sqrt(random.unit()) * R, random.range(0, 360)); c.fill(SkinPath.circle(p, random.range(0.5, 1.5)), ArcanaCraft.cream.opacity(0.75)) }
                for ring in [0.33, 0.66] { c.stroke(SkinPath.circle(o, R * ring), ArcanaCraft.cream.opacity(0.42), 0.9, dash: [1, 4], cap: .round) }
                for i in 0..<n { c.stroke(SkinPath.line(o, tip(i, R)), ArcanaCraft.cream.opacity(0.5), 0.9) }
                let body = shape(axes)
                c.fill(body, (own.map { AppTheme.fill($0) } ?? ArcanaCraft.gold).opacity(0.5))
                c.drawLayer { layer in
                    layer.clip(to: body)
                    ArcanaCraft.sun(layer, o, R * 0.2 * k, rays: 16, turn: k * 40)
                }
                c.stroke(body, ArcanaCraft.cream, 2, join: .round)
                for (i, axis) in axes.enumerated() {
                    let star = SkinPath.star(tip(i, R * reach(axis)), lit == i ? 13 : 9, points: i % 2 == 0 ? 4 : 6)
                    c.fill(star, lit == i ? .white : ArcanaCraft.gold)
                    c.stroke(star, ink, 1.2, join: .round)
                }
            case .bountyBoard:
                let ink = BountyCraft.ink
                c.stroke(SkinPath.circle(o, R + 6), ink, 3)
                c.stroke(SkinPath.circle(o, R), ink, 1)
                for i in 0..<72 { c.stroke(SkinPath.line(.dial(o, R, CGFloat(i) * 5), .dial(o, R + (i % 6 == 0 ? 6 : 3.4), CGFloat(i) * 5)), ink, i % 6 == 0 ? 1.6 : 0.8) }
                for ring in [0.33, 0.66] { c.stroke(SkinPath.circle(o, R * ring), ink.opacity(0.5), 0.8) }
                for i in 0..<n {
                    let a = (CGFloat(i) + 0.5) * step, foot = R * 0.44
                    c.fill(SkinPath.polyline([.dial(o, foot, a), .dial(o, R * 0.1, a - step / 2), o, .dial(o, R * 0.1, a + step / 2)], closed: true), ink.opacity(0.28))
                }
                for (i, axis) in axes.enumerated() {
                    let a = CGFloat(i) * step, point = tip(i, R * reach(axis)), left = CGPoint.dial(o, R * 0.2, a - step / 2), right = CGPoint.dial(o, R * 0.2, a + step / 2), color = lit == i ? BountyCraft.red : ink, half = own.map { AppTheme.fill($0) } ?? BountyCraft.paper
                    let dark = SkinPath.polyline([o, left, point], closed: true), pale = SkinPath.polyline([o, right, point], closed: true)
                    c.fill(dark, color)
                    c.fill(pale, half)
                    c.stroke(pale, color, 1.8, join: .round)
                    c.stroke(dark, color, 1.8, join: .round)
                }
                c.fill(SkinPath.circle(o, R * 0.09), BountyCraft.red)
                c.stroke(SkinPath.circle(o, R * 0.09), ink, 1.6)
            case .inGame:
                let plate = SkinPath.polyline((0..<n).map { tip($0, R + 9) }, closed: true)
                HudCraft.frame(c, plate, CGRect(center: o, radius: R + 9), metal: 3, seed: 4)
                for ring in stride(from: CGFloat(0.25), through: 1, by: 0.25) { c.stroke(SkinPath.polyline((0..<n).map { tip($0, R * ring) }, closed: true), Color(hex: 0x785A28, alpha: ring == 1 ? 0.95 : 0.55), 1) }
                for i in 0..<n { c.stroke(SkinPath.line(o, tip(i, R)), Color(hex: 0x785A28, alpha: 0.55), 1) }
                let body = shape(axes)
                if let own {
                    c.fill(body, with: .radialGradient(Gradient(colors: [own.opacity(0.12), own.opacity(0.58)]), center: o, startRadius: 0, endRadius: R))
                    c.stroke(body, own, 2.2, join: .round)
                } else {
                    c.fill(body, with: .radialGradient(Gradient(colors: [Color(hex: 0x0AC8B9, alpha: 0.18), Color(hex: 0x0397AB, alpha: 0.72)]), center: o, startRadius: 0, endRadius: R))
                    c.stroke(body, Color(hex: 0xCDFAFA), 1.8, join: .round)
                }
                for (i, axis) in axes.enumerated() {
                    let p = tip(i, R * reach(axis)), size: CGFloat = lit == i ? 7 : 4.6
                    c.fill(SkinPath.diamond(p, size, size), Color(hex: 0xF0E6D2))
                    c.stroke(SkinPath.diamond(p, size, size), Color(hex: 0x010A13), 1.2)
                }
            case .mayhem:
                for (j, ring) in [CGFloat(0.34), 0.67, 1].enumerated() {
                    for i in 0..<n {
                        // A thread sags towards the middle.
                        let a = tip(i, R * ring), b = tip(i + 1, R * ring), mid = CGPoint.dial(o, R * ring * 0.74, (CGFloat(i) + 0.5) * step)
                        var thread = Path()
                        thread.move(to: a)
                        thread.addQuadCurve(to: b, control: mid)
                        c.stroke(thread, ink.opacity(0.5), j == 2 ? 2 : 1.3, cap: .round)
                    }
                }
                for i in 0..<n { c.stroke(SkinPath.freehand(.dial(o, R * 0.04, CGFloat(i) * step), .dial(o, R + 9, CGFloat(i) * step), seed: i + 4, wobble: 1.2), ink.opacity(0.75), 2, cap: .round) }
                let points = axes.enumerated().map { tip($0, R * reach($1)) }, body = SkinPath.polyline(points, closed: true)
                c.drawLayer { layer in
                    layer.clip(to: body)
                    SkinChart.hatch(layer, body, own.map { AppTheme.fill($0) } ?? MayhemCraft.pink, step: 7, width: 4, seed: 5)
                }
                c.marker(points + [points[0]], 6, ink, seed: 7)
                for (i, p) in points.enumerated() { SkinChart.dot(c, p, lit == i ? 9 : 6, lit == i ? MayhemCraft.yellow : (own.map { AppTheme.fill($0) } ?? MayhemCraft.pink), seed: i) }
                c.fill(SkinPath.ragged(o + CGPoint(x: 3, y: R * 0.12), 6, seed: 5), ink)
                for leg in 0..<8 {
                    let side: CGFloat = leg < 4 ? -1 : 1, y = CGFloat(leg % 4) * 4 - 6, base = o + CGPoint(x: 3, y: R * 0.12)
                    c.stroke(SkinPath.polyline([base, base + CGPoint(x: side * 9, y: y - 5), base + CGPoint(x: side * 14, y: y + 3)]), ink, 1.6, cap: .round, join: .round)
                }
            case .roster:
                for ring in [0.25, 0.5, 0.75, 1] { c.stroke(SkinPath.circle(o, R * ring), ink.opacity(ring == 1 ? 1 : 0.22), ring == 1 ? 1.6 : 0.9) }
                for i in 0..<n { c.stroke(SkinPath.line(o, tip(i, R)), ink.opacity(0.22), 0.9) }
                c.fill(shape(axes), RosterCraft.navy.opacity(other.isEmpty ? 0.92 : 0.8))
                c.stroke(shape(axes), RosterCraft.gold, 2.4, join: .round)
                for (i, axis) in axes.enumerated() { c.fill(SkinPath.circle(tip(i, R * reach(axis)), lit == i ? 7.5 : 4.5), RosterCraft.gold) }
            default:
                if let realm = AppTheme.skin.realm { RealmMaps.wheel(c, o, R, axes: axes, n: n, step: step, lit: lit, own: own, body: shape(axes), tip: tip, reach: reach, realm) }
            }
            if !other.isEmpty {
                let points = other.enumerated().map { tip($0, R * reach($1)) }, color = AppTheme.skin == .mayhem ? AppTheme.fill(rival) : rival
                if AppTheme.skin == .mayhem { c.marker(points + [points[0]], 5, color, seed: 17) } else {
                    c.stroke(SkinPath.polyline(points, closed: true), AppTheme.skin == .stainedGlass ? GlassCraft.lead : (AppTheme.skin == .arcana ? ArcanaCraft.ink : AppTheme.canvas), 6, join: .round)
                    c.stroke(SkinPath.polyline(points, closed: true), color, 2.8, dash: AppTheme.skin == .bountyBoard ? [7, 4] : [], join: .round)
                }
                for (i, p) in points.enumerated() { SkinChart.dot(c, p, 5, color, seed: i + 30) }
            }
            guard showsLabels else { return }
            for (i, axis) in axes.enumerated() {
                let a = CGFloat(i) * step, p = CGPoint.dial(o, R + (AppTheme.skin == .bountyBoard || AppTheme.skin == .arcana || AppTheme.skin.realm != nil ? 20 : 17), a), side = sin(a * .pi / 180)
                let text = Text(axis.title).font(AppTheme.label(labelSize)).foregroundStyle(lit == i ? AppTheme.accent : ink)
                c.draw(text, at: p, anchor: UnitPoint(x: side > 0.3 ? 0 : (side < -0.3 ? 1 : 0.5), y: cos(a * .pi / 180) > 0.6 ? 0.9 : (cos(a * .pi / 180) < -0.6 ? 0.1 : 0.5)))
            }
        }
    }
}

/// The wheel with what each side stands for.
struct PlaystylePanel: View {
    let axes: [DNAAxis]
    @State private var lit: String?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 34) {
                PlaystyleWheel(axes: axes, lit: lit).frame(width: 470, height: 336)
                list.frame(minWidth: 330, maxWidth: .infinity)
            }
            VStack(spacing: 18) {
                PlaystyleWheel(axes: axes, lit: lit).frame(height: 320)
                list
            }
        }
        .padding(22)
        .skinPlate(AppTheme.panel)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(axes.enumerated()), id: \.element.id) { i, axis in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(axis.title).font(AppTheme.label(16)).foregroundStyle(lit == axis.id ? AppTheme.accent : AppTheme.inkPrimary)
                        Spacer(minLength: 6)
                        Text(axis.figure).font(AppTheme.number(19)).foregroundStyle(AppTheme.inkPrimary)
                        Text(axis.meaning).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                    }
                    .lineLimit(1)
                    SkinMeter(axis.score, color: axis.score >= 0.65 ? AppTheme.accent : AppTheme.info).frame(height: 8)
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .onHover { inside in withAnimation(AppTheme.skin.touch) { lit = inside ? axis.id : (lit == axis.id ? nil : lit) } }
                if i < axes.count - 1 { SkinRule() }
            }
        }
    }
}

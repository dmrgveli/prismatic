import SwiftUI

enum RiftLane {
    static let all = ["ALL", "TOP", "JUNGLE", "MID", "BOT", "SUP"]
    static func title(_ role: String) -> String {
        ["ALL": "All lanes", "TOP": "Top", "JUNGLE": "Jungle", "MID": "Mid", "BOT": "Bottom", "SUP": "Support"][role] ?? AppTheme.sentenceCase(role)
    }

    static func short(_ role: String) -> String { role == "ALL" ? "All" : title(role) }
}

/// The Rift with your win rate on every lane. Pressing a lane picks it.
struct RiftMap: View {
    let stats: [RiftRoleStat]
    @Binding var lane: String
    @Environment(\.skinIsStill) private var isStill

    private static let spots: [String: CGPoint] = [
        "TOP": CGPoint(x: 0.17, y: 0.17), "JUNGLE": CGPoint(x: 0.29, y: 0.52), "MID": CGPoint(x: 0.545, y: 0.445), "BOT": CGPoint(x: 0.82, y: 0.7), "SUP": CGPoint(x: 0.6, y: 0.86)
    ]

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), skin = AppTheme.skin
            ZStack {
                Canvas { context, size in RiftArt.draw(context, CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5), skin) }
                    .shadow(color: .black.opacity(skin == .roster ? 0.12 : 0.3), radius: 7, y: 4)
                ForEach(RiftLane.all.dropFirst(), id: \.self) { role in
                    let stat = stats.first { $0.role == role }, isOn = lane == role
                    Button { withAnimation(AppTheme.skin.select) { lane = isOn ? "ALL" : role } } label: {
                        VStack(spacing: 0) {
                            Text(RiftLane.title(role)).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
                            Text(stat.map { String(format: "%.0f%%", $0.winRate) } ?? "None").font(AppTheme.number(isOn ? 25 : 21)).foregroundStyle(stat.map { $0.winRate >= 50 ? AppTheme.win : AppTheme.loss } ?? AppTheme.inkSecondary)
                            Text(stat.map { $0.games == 1 ? "1 game" : "\($0.games) games" } ?? "not played").font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary)
                        }
                        .lineLimit(1)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .skinPlate(AppTheme.panel, isOn ? AppTheme.accent : .clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                    .position(x: (geo.size.width - side) / 2 + side * (Self.spots[role]?.x ?? 0.5), y: (geo.size.height - side) / 2 + side * (Self.spots[role]?.y ?? 0.5))
                    .zIndex(isOn ? 1 : 0)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// An original drawing of the three lanes, the river and the two bases.
enum RiftArt {
    static func draw(_ c: GraphicsContext, _ r: CGRect, _ skin: AppSkin) {
        let square = CGRect(center: r.center, radius: min(r.width, r.height) / 2), w = square.width
        let ring = square.insetBy(dx: w * 0.075, dy: w * 0.075), k = w * 0.075
        let outer = Path(roundedRect: ring, cornerRadius: w * 0.11), mid = SkinPath.line(square.at(0.1, 0.9), square.at(0.9, 0.1))
        let river = SkinPath.smooth([square.at(0.1, 0.13), square.at(0.24, 0.2), square.at(0.33, 0.36), square.at(0.5, 0.5), square.at(0.67, 0.64), square.at(0.76, 0.8), square.at(0.9, 0.87)])
        let blue = square.at(0.13, 0.87), red = square.at(0.87, 0.13)
        let towers = [(0.075, 0.62), (0.075, 0.36), (0.4, 0.925), (0.66, 0.925), (0.27, 0.73), (0.38, 0.62), (0.36, 0.075), (0.62, 0.075), (0.925, 0.4), (0.925, 0.64), (0.73, 0.27), (0.62, 0.38)].map { square.at($0.0, $0.1) }
        let pits = [square.at(0.34, 0.27), square.at(0.66, 0.73)]
        switch skin {
        case .stainedGlass:
            let whole = Path(roundedRect: square, cornerRadius: 12)
            c.fill(whole, GlassCraft.lead)
            c.drawLayer { layer in
                layer.clip(to: Path(roundedRect: square.insetBy(dx: 5, dy: 5), cornerRadius: 9))
                let greens: [UInt32] = [0x2F6B3A, 0x3F7F45, 0x225A44, 0x4C7A35, 0x2B5F2F, 0x35705B]
                let o = square.center
                for i in 0..<12 {
                    let a = CGFloat(i) * 30 + 14, pane = SkinPath.polyline([o, .dial(o, w, a), .dial(o, w, a + 30)], closed: true)
                    layer.fill(pane, Color(hex: greens[i % greens.count]))
                    layer.stroke(pane, GlassCraft.lead, 4)
                }
                layer.stroke(SkinPath.circle(o, w * 0.3), GlassCraft.lead, 4)
                layer.stroke(river, GlassCraft.lead, k * 1.5)
                layer.stroke(river, Color(hex: 0x2A6FB5), k * 1.5 - 8)
                for path in [outer, mid] {
                    layer.stroke(path, GlassCraft.lead, k + 8)
                    layer.stroke(path, Color(hex: 0xE3C26A), k)
                }
                for (p, color) in [(blue, Color(hex: 0x2458B8)), (red, Color(hex: 0xB9252B))] {
                    layer.fill(SkinPath.circle(p, w * 0.115), GlassCraft.lead)
                    for i in 0..<6 { layer.fill(SkinPath.petal(p, inner: w * 0.03, outer: w * 0.1, angle: CGFloat(i) * 60, half: 30, gap: 1.6), color) }
                    layer.fill(SkinPath.circle(p, w * 0.026), Color(hex: 0xF6E7B4))
                }
                for p in towers { layer.fill(SkinPath.circle(p, w * 0.02), GlassCraft.lead) }
                layer.blendMode = .softLight
                layer.texture(.glassPale, in: Path(square), bounds: square, opacity: 0.85, seed: 4)
                layer.blendMode = .screen
                layer.fill(Path(square), with: .radialGradient(Gradient(colors: [.white.opacity(0.34), .clear]), center: square.at(0.38, 0.3), startRadius: 0, endRadius: w * 0.7))
            }
            c.rim(whole, Color(hex: 0x8D8A80), width: 2, blur: 1)
        case .arcana:
            let ink = ArcanaCraft.ink
            c.fill(Path(roundedRect: square, cornerRadius: 10), Color(hex: 0x6E9A6B))
            c.drawLayer { layer in
                layer.clip(to: Path(roundedRect: square, cornerRadius: 10))
                layer.stroke(river, ink, k * 1.55)
                layer.stroke(river, ArcanaCraft.sky, k * 1.55 - 3)
                for (i, t) in stride(from: CGFloat(0.12), through: 0.88, by: 0.095).enumerated() {
                    let p = square.at(t, t + (i % 2 == 0 ? 0.012 : -0.012))
                    var wave = Path()
                    wave.move(to: p + CGPoint(x: -8, y: 0))
                    wave.addQuadCurve(to: p, control: p + CGPoint(x: -4, y: -5))
                    wave.addQuadCurve(to: p + CGPoint(x: 8, y: 0), control: p + CGPoint(x: 4, y: -5))
                    layer.stroke(wave, ink, 1.2, cap: .round)
                }
                for path in [outer, mid] {
                    layer.stroke(path, ink, k + 3)
                    layer.stroke(path, ArcanaCraft.cream, k)
                    layer.stroke(path, ink.opacity(0.45), 1, dash: [2, 6], cap: .round)
                }
                var random = SkinRandom(3)
                for _ in 0..<40 {
                    let x = random.range(0.16, 0.84), y = random.range(0.16, 0.84)
                    guard abs(x + y - 1) > 0.12, abs(x - y) > 0.13 else { continue }
                    let p = square.at(x, y), h = w * random.range(0.026, 0.04)
                    let tree = SkinPath.polyline([p + CGPoint(x: -h * 0.55, y: 0), p + CGPoint(x: 0, y: -h * 1.5), p + CGPoint(x: h * 0.55, y: 0)], closed: true)
                    layer.fill(tree, Color(hex: 0x2F5A3C))
                    layer.stroke(tree, ink, 1.1, join: .round)
                }
                ArcanaCraft.moon(layer, blue, w * 0.085)
                ArcanaCraft.sun(layer, red, w * 0.062, rays: 12)
            }
            for p in towers { c.fill(SkinPath.star(p, w * 0.024), ArcanaCraft.gold); c.stroke(SkinPath.star(p, w * 0.024), ink, 1, join: .round) }
            c.stroke(Path(roundedRect: square, cornerRadius: 10), ink, 2.4)
        case .bountyBoard:
            let ink = BountyCraft.ink
            BountyCraft.bill(c, square, seed: 21, stock: .cream, folds: true)
            c.drawLayer { layer in
                layer.clip(to: Path(square.insetBy(dx: w * 0.025, dy: w * 0.025)))
                SkinChart.hatch(layer, Path(ring), ink.opacity(0.34), step: 6, width: 0.8, seed: 3)
                layer.stroke(river, BountyCraft.paper, k * 1.7)
                for offset in stride(from: -k * 0.7, through: k * 0.7, by: 5) { layer.stroke(river.offsetBy(dx: offset, dy: -offset), ink.opacity(0.7), 0.9) }
                for path in [outer, mid] {
                    layer.stroke(path, ink, k + 4)
                    layer.stroke(path, BountyCraft.paper, k)
                }
                for (p, color) in [(blue, ink), (red, BountyCraft.red)] {
                    layer.fill(SkinPath.circle(p, w * 0.095), BountyCraft.paper)
                    layer.stroke(SkinPath.circle(p, w * 0.095), ink, 2.4)
                    layer.fill(SkinPath.star(p, w * 0.075, points: 6, waist: 0.5), color)
                }
                for p in towers { layer.fill(Path(CGRect(center: p, radius: w * 0.015)), ink) }
                for p in pits { layer.stroke(SkinPath.circle(p, w * 0.042), ink, 1.8); layer.fill(SkinPath.star(p, w * 0.03, points: 5, waist: 0.45), ink) }
            }
            BountyCraft.nail(c, square.at(0.04, 0.035))
            BountyCraft.nail(c, square.at(0.96, 0.035))
        case .inGame:
            HudCraft.frame(c, SkinPath.cut(square, 14), square, metal: 4, seed: 9)
            c.drawLayer { layer in
                let inside = square.insetBy(dx: 7, dy: 7)
                layer.clip(to: SkinPath.cut(inside, 10))
                layer.fill(Path(inside), Color(hex: 0x16301F))
                layer.texture(.slate, in: Path(inside), bounds: inside, opacity: 0.35)
                var random = SkinRandom(8)
                for _ in 0..<90 { layer.fill(SkinPath.ragged(square.at(random.range(0, 1), random.range(0, 1)), w * random.range(0.02, 0.055), seed: Int(random.range(0, 900))), Color(hex: 0x0C2115, alpha: 0.55)) }
                layer.stroke(river, Color(hex: 0x0F4A5C), k * 1.6)
                layer.stroke(river, Color(hex: 0x1C7487, alpha: 0.6), k * 0.8)
                for path in [outer, mid] {
                    layer.stroke(path, Color(hex: 0x0A140C, alpha: 0.7), k + 5)
                    layer.stroke(path, Color(hex: 0x6E6446), k)
                    layer.stroke(path, Color(hex: 0x8C8159, alpha: 0.5), k * 0.45)
                }
                for (p, color) in [(blue, Color(hex: 0x2AA9E0)), (red, Color(hex: 0xE0453A))] {
                    layer.fill(SkinPath.circle(p, w * 0.13), with: .radialGradient(Gradient(colors: [color.opacity(0.65), color.opacity(0)]), center: p, startRadius: 0, endRadius: w * 0.13))
                    layer.fill(SkinPath.diamond(p, w * 0.05, w * 0.05), color)
                    layer.stroke(SkinPath.diamond(p, w * 0.05, w * 0.05), .white.opacity(0.8), 1.4)
                }
                for (i, p) in towers.enumerated() {
                    let color = Color(hex: i < 6 ? 0x39B8EE : 0xF0554A)
                    layer.fill(Path(CGRect(center: p, radius: w * 0.014)), color)
                    layer.stroke(Path(CGRect(center: p, radius: w * 0.014)), .black.opacity(0.7), 1)
                }
            }
        case .mayhem:
            let ink = MayhemCraft.ink
            MayhemCraft.scrap(c, square, seed: 6)
            c.marker([square.at(0.1, 0.12), square.at(0.3, 0.34), square.at(0.5, 0.5), square.at(0.7, 0.67), square.at(0.9, 0.88)], w * 0.09, MayhemCraft.cyan, seed: 4, passes: 3)
            let corners = [square.at(0.09, 0.85), square.at(0.085, 0.2), square.at(0.13, 0.09), square.at(0.8, 0.085)]
            c.marker(corners, 9, ink, seed: 11)
            c.marker([square.at(0.15, 0.92), square.at(0.8, 0.92), square.at(0.915, 0.86), square.at(0.92, 0.18)], 9, ink, seed: 12)
            c.marker([square.at(0.17, 0.83), square.at(0.5, 0.5), square.at(0.83, 0.17)], 9, ink, seed: 13)
            MayhemCraft.loop(c, blue, w * 0.075, w * 0.07, 6, MayhemCraft.cyan, seed: 3)
            MayhemCraft.crown(c, blue, w * 0.075, 4, ink, seed: 5)
            MayhemCraft.bomb(c, red, w * 0.052)
            for (i, p) in towers.enumerated() { MayhemCraft.cross(c, p, w * 0.017, 4, i < 6 ? ink : MayhemCraft.pink, seed: i) }
            c.splat(square.at(0.7, 0.44), w * 0.028, MayhemCraft.pink, seed: 9)
            for i in 0..<7 {
                let p = [(0.24, 0.35), (0.2, 0.44), (0.42, 0.24), (0.7, 0.36), (0.79, 0.52), (0.43, 0.76), (0.34, 0.8)][i], q = square.at(p.0, p.1), h = w * 0.036
                c.marker([q + CGPoint(x: -h, y: h), q + CGPoint(x: 0, y: -h), q + CGPoint(x: h, y: h)], 3, ink, seed: 20 + i, passes: 1)
            }
        case .roster:
            c.fill(Path(square), RosterCraft.navy)
            c.stroke(river, Color(hex: 0x31508A), k * 1.5)
            for path in [outer, mid] { c.stroke(path, Color(hex: 0xF6F1E3), k * 0.62) }
            for (p, color) in [(blue, Color(hex: 0x7FA8E0)), (red, RosterCraft.gold)] {
                c.fill(SkinPath.circle(p, w * 0.09), RosterCraft.navy)
                c.stroke(SkinPath.circle(p, w * 0.075), color, 4)
                c.fill(SkinPath.circle(p, w * 0.035), color)
            }
            for p in towers { c.fill(SkinPath.circle(p, w * 0.017), RosterCraft.navy) }
        default:
            if let realm = skin.realm { RealmMaps.rift(c, square, k: k, outer: outer, mid: mid, river: river, blue: blue, red: red, towers: towers, pits: pits, realm) }
        }
    }
}

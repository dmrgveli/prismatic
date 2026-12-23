import SwiftUI

/// The Arena with a field for every place. The bigger the field, the more often you finished there.
/// Pressing a field or its label picks the place.
struct ArenaRing: View {
    /// How often you finished in every place, from first to last.
    let counts: [Int]
    @Binding var place: Int?
    @Environment(\.skinIsStill) private var isStill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0
    @State private var pointed: Int?

    var body: some View {
        let most = Double(max(1, counts.max() ?? 1)), skin = AppTheme.skin, n = max(1, counts.count)
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), o = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2), rim = side / 2 * RingArt.edge(skin)
            ZStack {
                RingFace(parts: counts.map { CGFloat((Double($0) / most).squareRoot()) }, lit: pointed ?? place, k: isStill || reduceMotion ? 1 : drawn)
                    .contentShape(Circle())
                    .onContinuousHover { phase in
                        if case .active(let p) = phase { pointed = Self.field(p, o, rim, n) } else { pointed = nil }
                    }
                    .onTapGesture { p in if let field = Self.field(p, o, rim, n) { pick(field) } }
                ForEach(0..<n, id: \.self) { i in
                    let isOn = place == i, spot = CGPoint.dial(o, rim * (1 + RingArt.field) / 2, CGFloat(i) * 360 / CGFloat(n))
                    Button { pick(i) } label: {
                        VStack(spacing: -1) {
                            Text(AppTheme.place(i + 1)).font(AppTheme.number(side * 0.052)).foregroundStyle(isOn || pointed == i ? AppTheme.accent : AppTheme.inkPrimary)
                            Text("\(counts[i])×").font(AppTheme.font(max(11, side * 0.033), .semibold)).foregroundStyle(AppTheme.inkSecondary)
                        }
                        .lineLimit(1)
                        .fixedSize()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                    .position(spot)
                    .accessibilityLabel("\(HubFacts.ordinal(i + 1)), \(counts[i]) times")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
                .environment(\.colorScheme, skin == .stainedGlass || skin == .inGame || skin == .shadowIsles ? .dark : .light)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { withAnimation(.spring(duration: 0.95, bounce: skin == .bountyBoard || skin == .mayhem ? 0.3 : 0.1).delay(0.1)) { drawn = 1 } }
    }

    private func pick(_ field: Int) { withAnimation(AppTheme.skin.select) { place = place == field ? nil : field } }

    private nonisolated static func field(_ p: CGPoint, _ o: CGPoint, _ rim: CGFloat, _ n: Int) -> Int? {
        let dx = p.x - o.x, dy = p.y - o.y, d = hypot(dx, dy)
        guard d < rim, d > rim * RingArt.field * 0.2 else { return nil }
        let step = 360 / CGFloat(n), degrees = (atan2(dx, -dy) * 180 / .pi + 360 + step / 2).truncatingRemainder(dividingBy: 360)
        return min(n - 1, Int(degrees / step))
    }
}

private struct RingFace: View, Animatable {
    let parts: [CGFloat]
    let lit: Int?
    nonisolated var k: CGFloat
    nonisolated var animatableData: CGFloat {
        get { k }
        set { k = newValue }
    }

    var body: some View {
        let parts = parts, lit = lit, k = k, skin = AppTheme.skin
        Canvas { c, size in RingArt.draw(c, CGRect(origin: .zero, size: size), parts, lit: lit, k: k, skin) }
            .shadow(color: .black.opacity(skin == .roster ? 0.12 : 0.32), radius: 8, y: 4)
    }
}

/// A rose window, a wheel of fortune, a ship's wheel, the Arena from above, a marker drawing or a plain dial.
enum RingArt {
    /// How far out the fields go, measured against the rim.
    static let field: CGFloat = 0.74

    static func edge(_ skin: AppSkin) -> CGFloat { skin == .bountyBoard ? 0.8 : 0.965 }

    static func draw(_ c: GraphicsContext, _ box: CGRect, _ parts: [CGFloat], lit: Int?, k: CGFloat, _ skin: AppSkin) {
        let h = min(box.width, box.height) / 2, o = box.center, R = h * edge(skin), F = R * field, inner = F * 0.2, area = CGRect(center: o, radius: R)
        let n = parts.count, step = 360 / CGFloat(max(1, n))
        guard R > 20, n > 2 else { return }
        let color: (Int) -> Color = { AppTheme.fill($0 == 0 ? AppTheme.gold : ($0 < parts.count / 2 ? AppTheme.win : AppTheme.loss)) }
        let reach: (Int) -> CGFloat = { inner + (F - inner) * (parts[$0] > 0 ? max(0.12, parts[$0]) : 0) * k }
        let shine: (Int) -> Double = { lit == nil || lit == $0 ? 1 : 0.4 }
        let slice: (Int, CGFloat, CGFloat, CGFloat) -> Path = { SkinPath.wedge(o, inner: $1, outer: $2, angle: CGFloat($0) * step, half: step / 2, gap: $3) }
        switch skin {
        case .stainedGlass:
            // A petal ends in a half circle, so its straight sides stop earlier.
            let bulge = cos((step / 2 - 1.5) * .pi / 180) + sin((step / 2 - 1.5) * .pi / 180)
            let petal: (Int, CGFloat) -> Path = { SkinPath.petal(o, inner: inner, outer: $1 / bulge, angle: CGFloat($0) * step, half: step / 2, gap: 3) }
            c.fill(SkinPath.circle(o, R), GlassCraft.lead)
            c.fill(SkinPath.circle(o, F + 1), Color(hex: 0x1B2138))
            c.texture(.glassField, in: SkinPath.circle(o, F + 1), bounds: area, opacity: 0.4, seed: 2)
            for i in 0..<n { c.stroke(SkinPath.line(.dial(o, F * 0.8, (CGFloat(i) + 0.5) * step), .dial(o, F, (CGFloat(i) + 0.5) * step)), GlassCraft.lead, 4) }
            c.rim(SkinPath.circle(o, R), Color(hex: 0x8D8A80), width: 2, blur: 1)
            for i in 0..<n {
                let band = slice(i, F + 5, R - 6, 2.6), whole = petal(i, F)
                c.fill(band, Color(hex: lit == i ? 0x35549C : (i % 2 == 0 ? 0x1B2F63 : 0x243E7C)))
                c.texture(.glassField, in: band, bounds: area, opacity: 0.42, seed: i)
                c.fill(whole, Color(hex: 0x242833))
                c.texture(.glassField, in: whole, bounds: area, opacity: 0.38, seed: i + 9)
                guard parts[i] > 0 else { continue }
                let part = petal(i, max(inner * 1.9, reach(i)))
                c.fill(part, color(i).opacity(shine(i)))
                c.texture(.glassPale, in: part, bounds: area, opacity: 0.9, seed: i + 3, mode: .softLight)
                c.fill(part, with: .radialGradient(Gradient(colors: [.white.opacity(lit == i ? 0.75 : 0.52), .white.opacity(0)]), center: o, startRadius: inner, endRadius: F))
                c.stroke(part, GlassCraft.lead, 3.4)
            }
            c.fill(SkinPath.circle(o, inner * 1.12), GlassCraft.lead)
            for i in 0..<n { c.fill(SkinPath.wedge(o, inner: inner * 0.25, outer: inner * 0.94, angle: (CGFloat(i) + 0.5) * step, half: step / 2, gap: 1.2), Color(hex: i % 2 == 0 ? 0xF1C44A : 0xF6E7B4)) }
        case .arcana:
            let ink = ArcanaCraft.ink
            c.fill(SkinPath.circle(o, R), ArcanaCraft.cream)
            c.texture(.paper, in: SkinPath.circle(o, R), bounds: area, opacity: 0.5, seed: 3)
            c.stroke(SkinPath.circle(o, R - 1), ink, 2.4)
            c.stroke(SkinPath.circle(o, R - 6), ink, 0.9)
            c.fill(SkinPath.circle(o, F), Color(hex: 0x1D3A5F))
            var random = SkinRandom(12)
            for _ in 0..<50 { c.fill(SkinPath.circle(.dial(o, sqrt(random.unit()) * F, random.range(0, 360)), random.range(0.5, 1.4)), ArcanaCraft.cream.opacity(0.7)) }
            for i in 0..<n where parts[i] > 0 {
                let part = slice(i, inner, reach(i), 3)
                c.fill(part, color(i).opacity(shine(i)))
                c.drawLayer { layer in
                    layer.clip(to: part)
                    for step in stride(from: inner, to: F, by: 7) { layer.stroke(SkinPath.circle(o, step), ink.opacity(0.24), 0.8) }
                }
                c.stroke(part, ink, 1.8, join: .round)
                if lit == i { c.stroke(slice(i, inner + 4, max(inner + 8, reach(i) - 4), 7), ArcanaCraft.cream, 1.4, join: .round) }
            }
            for i in 0..<n {
                let a = (CGFloat(i) + 0.5) * step, spoke = SkinPath.line(.dial(o, inner, a), .dial(o, R - 3, a))
                c.stroke(spoke, ink, 6.5)
                c.stroke(spoke, ArcanaCraft.gold, 3.6)
                let star = SkinPath.star(.dial(o, (R + F) / 2, a), R * 0.045, points: 8, waist: 0.5)
                c.fill(star, ArcanaCraft.gold)
                c.stroke(star, ink, 1.3, join: .round)
            }
            c.stroke(SkinPath.circle(o, F), ink, 2.2)
            c.fill(SkinPath.circle(o, inner * 1.35), Color(hex: 0x1D3A5F))
            ArcanaCraft.sun(c, o, inner * 1.3, rays: 16, turn: k * 45)
        case .bountyBoard:
            let ink = BountyCraft.ink, sheet = CGRect(center: o, radius: h - 3)
            BountyCraft.bill(c, sheet, seed: 23, stock: .cream, tears: [2: 0.7], folds: true)
            for p in [sheet.at(0.045, 0.045), sheet.at(0.955, 0.045)] { BountyCraft.nail(c, p, 4.5) }
            for i in 0..<n {
                let a = (CGFloat(i) + 0.5) * step
                c.stroke(SkinPath.line(.dial(o, R - 2, a), .dial(o, R + h * 0.05, a)), ink, 6)
                c.stroke(SkinPath.line(.dial(o, R + h * 0.055, a), .dial(o, R + h * 0.14, a)), ink, 13, cap: .round)
                c.stroke(SkinPath.line(.dial(o, R + h * 0.06, a + 0.6), .dial(o, R + h * 0.135, a + 0.4)), BountyCraft.paper.opacity(0.7), 1.6, cap: .round)
            }
            c.worn(.marker, in: area) { layer in
                layer.stroke(SkinPath.circle(o, R - 3), ink, 6)
                layer.stroke(SkinPath.circle(o, F + 3), ink, 5)
                for i in 0..<n { for line in -4...4 { layer.stroke(SkinPath.line(.dial(o, F + 9, (CGFloat(i) + 0.5) * step + CGFloat(line) * 2.4), .dial(o, R - 9, (CGFloat(i) + 0.5) * step + CGFloat(line) * 2.4)), ink.opacity(0.55), 0.9) } }
                for i in 0..<n where parts[i] > 0 {
                    let part = slice(i, inner, reach(i), 6)
                    layer.fill(part, color(i).opacity(shine(i)))
                    layer.stroke(part, ink, lit == i ? 3 : 1.5)
                }
                for i in 0..<n {
                    let a = (CGFloat(i) + 0.5) * step, spoke = SkinPath.line(.dial(o, inner, a), .dial(o, F, a))
                    layer.stroke(spoke, ink, 8)
                    layer.stroke(spoke, BountyCraft.paper, 2.4, dash: [F * 0.2, 5])
                }
                layer.fill(SkinPath.circle(o, inner * 1.2), ink)
                layer.stroke(SkinPath.circle(o, inner * 0.94), BountyCraft.paper, 1.4)
                layer.fill(SkinPath.star(o, inner * 0.72, points: 5, waist: 0.42), BountyCraft.paper)
            }
        case .inGame:
            HudCraft.frame(c, SkinPath.circle(o, R - 2), CGRect(center: o, radius: R - 2), metal: 4, seed: 6, fill: Color(hex: 0x15130F))
            let floor = SkinPath.circle(o, F)
            c.fill(floor, with: .radialGradient(Gradient(colors: [Color(hex: 0x8A7448), Color(hex: 0x55452A), Color(hex: 0x2E2517)]), center: o, startRadius: 0, endRadius: F))
            c.texture(.stone, in: floor, bounds: area, opacity: 0.85, seed: 2, mode: .overlay)
            for ring in [0.46, 0.73] { c.stroke(SkinPath.circle(o, F * ring), Color(hex: 0x1C150B, alpha: 0.5), 1.4) }
            for i in 0..<n { c.stroke(SkinPath.line(.dial(o, inner, (CGFloat(i) + 0.5) * step), .dial(o, F, (CGFloat(i) + 0.5) * step)), Color(hex: 0x1C150B, alpha: 0.6), 2) }
            for i in 0..<n where parts[i] > 0 {
                let part = slice(i, inner, reach(i), 3)
                c.drawLayer { layer in
                    layer.clip(to: part)
                    layer.fill(part, with: .radialGradient(Gradient(colors: [color(i).opacity(0.28 * shine(i)), color(i).opacity(0.62 * shine(i))]), center: o, startRadius: inner, endRadius: reach(i)))
                    layer.addFilter(.blur(radius: 5))
                    layer.stroke(part, color(i).opacity(shine(i)), 9)
                }
                c.stroke(part, .white.opacity(lit == i ? 0.95 : 0.55 * shine(i)), lit == i ? 2 : 1.2)
            }
            c.stroke(floor, HudCraft.key, 6)
            c.stroke(floor, with: HudCraft.bronze(CGRect(center: o, radius: F)), lineWidth: 2.2)
            for i in 0..<n {
                let p = CGPoint.dial(o, F, (CGFloat(i) + 0.5) * step), gate = SkinPath.diamond(p, 7, 7)
                c.fill(gate, HudCraft.key)
                c.stroke(gate, with: HudCraft.bronze(CGRect(center: p, radius: 7), lit: true), lineWidth: 1.8)
            }
            c.fill(SkinPath.circle(o, inner), HudCraft.key)
            c.stroke(SkinPath.circle(o, inner - 2), with: HudCraft.bronze(CGRect(center: o, radius: inner), lit: true), lineWidth: 2.4)
            for turn in [45.0, -45.0] {
                let a = CGFloat(turn), tip = CGPoint.dial(o, inner * 0.62, a), hilt = CGPoint.dial(o, inner * 0.6, a + 180), guardAt = CGPoint.dial(o, inner * 0.3, a + 180)
                c.stroke(SkinPath.line(hilt, tip), Color(hex: 0xF0D08A), 2.2, cap: .round)
                c.stroke(SkinPath.line(guardAt + CGPoint.dial(.zero, inner * 0.2, a + 90), guardAt + CGPoint.dial(.zero, inner * 0.2, a - 90)), Color(hex: 0xF0D08A), 2.2, cap: .round)
            }
        case .mayhem:
            let ink = MayhemCraft.ink, round: (CGFloat, Int) -> [CGPoint] = { radius, count in (0...count).map { .dial(o, radius, CGFloat($0) * 360 / CGFloat(count)) } }
            c.fill(SkinPath.ragged(o, R, seed: 5, rough: 3), MayhemCraft.white)
            c.texture(.copy, in: SkinPath.circle(o, R), bounds: area, opacity: 0.5, seed: 8)
            for i in 0..<n where parts[i] > 0 {
                let part = slice(i, inner, reach(i), 5)
                c.worn(.paint, in: area) { layer in layer.fill(part, color(i).opacity(shine(i))) }
                SkinChart.hatch(c, part, ink.opacity(0.3), step: 8, width: 1.4, seed: i)
                c.marker(edgePoints(o, inner, reach(i), i, step), lit == i ? 5 : 3, ink, seed: 60 + i, passes: 1)
            }
            for i in 0..<n { let a = (CGFloat(i) + 0.5) * step; c.marker([.dial(o, F + 2, a), .dial(o, R - 3, a)], 3, ink, seed: 80 + i, passes: 1) }
            c.marker(round(F, 44), 3.4, ink, seed: 41, passes: 1)
            c.marker(round(R - 3, 60), 5, ink, seed: 42, passes: 2)
            MayhemCraft.bomb(c, o, inner * 0.92)
            if parts[0] == 1 { MayhemCraft.crown(c, .dial(o, R - 2, 14), R * 0.24, 4.5, ink, seed: 7, turn: 14) }
        case .roster:
            c.fill(SkinPath.circle(o, R), .white.opacity(0.72))
            c.fill(SkinPath.circle(o, F), RosterCraft.navy.opacity(0.07))
            for ring in [0.46, 0.73] { c.stroke(SkinPath.circle(o, F * ring), RosterCraft.navy.opacity(0.22), 1) }
            for i in 0..<n where parts[i] > 0 { c.fill(slice(i, inner, reach(i), 1.4), color(i).opacity(shine(i))) }
            for i in 0..<n { c.stroke(SkinPath.line(.dial(o, F, (CGFloat(i) + 0.5) * step), .dial(o, R, (CGFloat(i) + 0.5) * step)), RosterCraft.navy.opacity(0.2), 1) }
            c.stroke(SkinPath.circle(o, F), RosterCraft.navy, 1.6)
            c.stroke(SkinPath.circle(o, R - 1.5), RosterCraft.navy, 3)
            c.fill(SkinPath.circle(o, inner), RosterCraft.navy)
            c.fill(SkinPath.diamond(o, inner * 0.36, inner * 0.36), RosterCraft.gold)
        default:
            if let realm = skin.realm { RealmMaps.ring(c, o, R: R, F: F, inner: inner, parts: parts, lit: lit, k: k, step: step, color: color, reach: reach, shine: shine, slice: slice, realm) }
        }
    }

    /// The outline of a field as points, for the marker.
    private static func edgePoints(_ o: CGPoint, _ inner: CGFloat, _ outer: CGFloat, _ i: Int, _ step: CGFloat) -> [CGPoint] {
        let a = CGFloat(i) * step, w = step / 2 - 2.5, wide = stride(from: -w, through: w, by: w / 4)
        return [.dial(o, inner, a - w * 0.8)] + wide.map { .dial(o, outer, a + $0) } + [.dial(o, inner, a + w * 0.8)]
    }
}

/// The ring with what the picked place says about you.
struct ArenaPlaces: View {
    let metrics: ArenaOverviewMetrics
    let matches: [ArchivedMatch]
    @Binding var place: Int?
    @Environment(AppState.self) private var app
    @Environment(\.pageWidth) private var pageWidth

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SkinHeading("Where you finish", size: 18)
            if pageWidth > 900 {
                HStack(alignment: .top, spacing: 26) {
                    ArenaRing(counts: Array(metrics.placementHistogram.prefix(ArenaFormat.places(matches))), place: $place).frame(width: min(450, pageWidth * 0.35))
                    detail
                }
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    ArenaRing(counts: Array(metrics.placementHistogram.prefix(ArenaFormat.places(matches))), place: $place).frame(maxWidth: 430).frame(maxWidth: .infinity)
                    detail
                }
            }
        }
    }

    private var detail: some View {
        let picked = place.map { p in matches.filter { $0.place == p + 1 } } ?? matches
        let stats = MatchArchiveService.aggregateByChampion(picked).sorted { $0.games > $1.games }.prefix(pageWidth > 1080 ? 9 : 6), games = Double(max(1, picked.count))
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(place.map { HubFacts.ordinal($0 + 1) } ?? "Every place").font(AppTheme.name(32, place == nil ? "" : "1")).foregroundStyle(AppTheme.inkPrimary)
                if place != nil { Text("\(picked.count) of \(matches.count) games").font(AppTheme.font(16, .semibold)).foregroundStyle(AppTheme.inkSecondary) } else { Text("Press a place on the ring").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
                Spacer(minLength: 0)
                if place != nil { Button("Every place") { withAnimation(AppTheme.skin.select) { place = nil } }.buttonStyle(EditorialOutlineButtonStyle()) }
            }
            if !picked.isEmpty {
                FigureStrip(minimum: 118) {
                    FigureCell(label: "Kills", value: String(format: "%.1f", Double(picked.map(\.kills).reduce(0, +)) / games), size: 22)
                    FigureCell(label: "Deaths", value: String(format: "%.1f", Double(picked.map(\.deaths).reduce(0, +)) / games), size: 22)
                    FigureCell(label: "Damage", value: (picked.map(\.damageToChampions).reduce(0, +) / picked.count).formatted(), size: 22)
                    FigureCell(label: "Minutes", value: String(format: "%.0f", Double(picked.map(\.durationSeconds).reduce(0, +)) / games / 60), size: 22)
                }
            }
            if stats.isEmpty { Text(place == nil ? "Fetch your matches to fill the ring." : "You never finished here.").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
            if !stats.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(place == nil ? "Your champions and where they finish on average" : "Who you played").font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkSecondary).padding(.leading, 6)
                    EvenGrid(minimum: 184, spacing: 6) {
                        ForEach(stats) { stat in
                            let own = picked.filter { $0.championId == stat.championId }, average = Double(own.map(\.place).reduce(0, +)) / Double(max(1, own.count))
                            FaceCell(
                                champion: app.staticData.championsById[stat.championId], name: app.championName(stat.championId), value: place == nil ? "Place \(String(format: "%.1f", average))" : "\(stat.games) \(stat.games == 1 ? "time" : "times")",
                                note: place == nil ? "\(stat.games) \(stat.games == 1 ? "game" : "games")" : "\(String(format: "%.1f", stat.kda)) KDA",
                                color: place == nil ? (own.filter(\.win).count * 2 >= own.count ? AppTheme.win : AppTheme.loss) : AppTheme.inkPrimary
                            ) { app.openMetaChampionDetail(stat.championId) }
                        }
                    }
                }
                .padding(12)
                .skinPlate(AppTheme.panel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

/// The people you share a team with in the Arena.
struct ArenaPartners: View {
    let duos: [ArenaDuoStat]
    /// "top 3" or "top 4", whatever counts as a win.
    let half: String

    var body: some View {
        ListSheet {
            ForEach(Array(duos.enumerated()), id: \.element.id) { i, duo in
                ListRow(
                    place: i + 1, face: .glyph(.person), title: duo.displayName, isPerson: true, note: "\(duo.games) \(duo.games == 1 ? "game" : "games") together",
                    cells: [
                        RowCell(String(format: "%.2f", duo.avgPlacement), "average place", duo.top4Rate >= 50 ? AppTheme.win : AppTheme.loss, width: 96),
                        RowCell("\(duo.firstPlaces)", duo.firstPlaces == 1 ? "first place" : "first places", duo.firstPlaces > 0 ? AppTheme.gold : AppTheme.inkPrimary, width: 84),
                        RowCell(String(format: "%.0f%%", duo.top4Rate), "in the \(half)", width: 88)
                    ],
                    mark: duo.top4Rate >= 50 ? AppTheme.win : AppTheme.loss
                )
            }
        }
    }
}

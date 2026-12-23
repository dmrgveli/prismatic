import SwiftUI

/// Who you signed on with, who is wanted aboard, the rest of the bench on smaller bills, and a burning fuse.
struct BountySelect: View {
    let facts: SelectFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var hung: CGFloat = 1

    var body: some View {
        Group {
            if room.width >= HubStage.wideFrom {
                let h = max(610, room.height - 4), w = room.width - 52, high = h - 128
                VStack(spacing: 6) {
                    HStack(alignment: .top, spacing: 20) {
                        VStack(spacing: 16) {
                            signed(w * 0.215, high * 0.70).rotationEffect(.degrees(1.0)).modifier(swing(0.1))
                            crew(isFlat: false).rotationEffect(.degrees(-1.2)).modifier(swing(0.5))
                        }
                        .frame(width: w * 0.215)
                        wanted(w * 0.30, high).rotationEffect(.degrees(0.6)).modifier(swing(0))
                        bench(w * 0.485 - 40, high, columns: 3)
                    }
                    .frame(height: high, alignment: .top)
                    fuse.frame(height: 100)
                }
                .padding(EdgeInsets(top: 8, leading: 26, bottom: 0, trailing: 26))
                .frame(height: h, alignment: .top)
            } else {
                // Low bills that lie on their side, so the bench and the fuse stay in sight.
                let w = room.width - 44, h = max(HubStage.lowest, room.height) - 14, top = h * 0.53, foot = h * 0.32
                VStack(spacing: 8) {
                    HStack(alignment: .top, spacing: 14) {
                        wantedFlat(w * 0.58, top).rotationEffect(.degrees(-0.4)).modifier(swing(0))
                        VStack(spacing: 10) {
                            signedFlat(w * 0.42 - 14, top * 0.52).rotationEffect(.degrees(0.8)).modifier(swing(0.3))
                            crew(isFlat: true).rotationEffect(.degrees(-0.7)).modifier(swing(0.6))
                        }
                    }
                    .frame(height: top, alignment: .top)
                    bench(w, foot, columns: max(6, facts.others.count)).frame(height: foot, alignment: .top)
                    fuse.frame(height: h - top - foot - 16)
                }
                .padding(EdgeInsets(top: 10, leading: 22, bottom: 4, trailing: 22))
            }
        }
        .modifier(OpeningClock(progress: $hung, animation: .linear(duration: 0.95)))
    }

    private func swing(_ order: CGFloat) -> StaggerIn {
        StaggerIn(progress: hung, order: order, offset: CGSize(width: 0, height: -40), degrees: order < 0.3 ? -7 : 8, share: 0.5, anchor: UnitPoint(x: 0.5, y: 0.03))
    }

    private func signed(_ w: CGFloat, _ h: CGFloat) -> some View {
        let k = min(w / 268, h / 440), held = facts.held
        return Bill(seed: 91, tears: [3: 20 * k], nails: [CGPoint(x: 0.5, y: 0.03)], folds: true) {
            VStack(alignment: .leading, spacing: 0) {
                PosterLine(text: facts.canSwap ? "YOU SIGNED ON WITH" : "YOU SIGNED ON AS", role: .strong, height: 21 * k, stretch: 1.5)
                BillPrint(champion: held.flatMap { app.staticData.championsById[$0.id] }).padding(.top, 5 * k)
                PosterLine(text: held.map { app.championName($0.id).uppercased() } ?? "NOBODY", height: 28 * k).padding(.top, 8 * k)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(held?.value ?? "").font(AppTheme.font(32 * k, .bold))
                        Text(held.map { $0.pick.games > 0 ? "\($0.pick.wins) of \($0.pick.games) won" : $0.note } ?? "Make your mark").font(AppTheme.font(16 * max(0.9, k)))
                        KeepButton(facts: facts, color: BountyCraft.red)
                    }
                    Spacer(minLength: 0)
                    if held != nil { WaxSeal().frame(width: 66 * k, height: 66 * k) }
                }
                .padding(.top, 4 * k)
            }
            .padding(EdgeInsets(top: 27 * k, leading: 22 * k, bottom: 14 * k, trailing: 20 * k))
        }
        .frame(width: w, height: h)
        .id(held?.id ?? 0)
        .transition(AppSkin.bountyBoard.reveal)
        .animation(AppSkin.bountyBoard.arrive, value: held?.id)
    }

    @ViewBuilder private func wanted(_ w: CGFloat, _ h: CGFloat) -> some View {
        let k = min(w / 378, h / 600), lead = facts.lead, isBest = facts.best != nil || !facts.canSwap
        Bill(seed: 12, stock: isBest ? .gold : .cream, tears: [1: 24 * k], nails: [CGPoint(x: 0.07, y: 0.027), CGPoint(x: 0.90, y: 0.03)], folds: true) {
            VStack(spacing: 0) {
                PosterLine(text: isBest ? "WANTED" : "AT ANCHOR", height: 49 * k)
                SelectCountdown(facts: facts) { reading, _, _ in PosterLine(text: reading == "Live" ? "ABOARD THIS SHIP" : "ABOARD, \(reading) LEFT", role: .strong, height: 18 * k).padding(.horizontal, w * 0.10) }
                SkinRule(.strong).padding(.vertical, 5)
                if let lead {
                    BillPrint(champion: app.staticData.championsById[lead.id])
                    PosterLine(text: app.championName(lead.id).uppercased(), height: 44 * k).padding(.top, 9 * k)
                    HStack(spacing: 12) {
                        PosterLine(text: lead.value, height: 33 * k, color: BountyCraft.red, alignment: .leading)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(lead.pick.games > 0 ? "\(lead.pick.wins) of \(lead.pick.games) won" : lead.note)
                            Text(lead.fix ?? lead.pick.pentaLine ?? lead.tier ?? "")
                        }
                        .font(AppTheme.font(16.5 * max(0.86, k))).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(.top, 3 * k)
                    BillStrip(text: app.swapInFlightChampionId != nil && facts.canSwap ? "Swapping" : facts.verb(app), option: lead, canSwap: facts.canSwap).frame(height: 47 * k).padding(.top, 9 * k)
                    if facts.isAutoSwapOn, facts.canSwap {
                        Text(facts.isPaused ? "Auto-swap is paused, you chose by hand." : (lead.pick.swapRank != nil && isBest ? "Auto-swap is on the lookout." : "Not on your auto-swap list.")).font(AppTheme.font(14)).padding(.top, 5).lineLimit(1).minimumScaleFactor(0.8)
                    }
                } else {
                    Spacer()
                    PosterLine(text: "NOBODY YET", height: 34 * k)
                    Text(facts.sentences(app)).font(AppTheme.font(17)).multilineTextAlignment(.center).padding(.top, 8)
                    Spacer()
                }
            }
            .padding(EdgeInsets(top: 32 * k, leading: 26 * k, bottom: 14 * k, trailing: 26 * k))
        }
        .frame(width: w, height: h)
        .animation(AppSkin.bountyBoard.arrive, value: lead?.id)
    }

    /// The picture on the left, the offer on the right.
    private func wantedFlat(_ w: CGFloat, _ h: CGFloat) -> some View {
        let lead = facts.lead, isBest = facts.best != nil || !facts.canSwap
        return Bill(seed: 12, stock: isBest ? .gold : .cream, tears: [1: 17], nails: [CGPoint(x: 0.03, y: 0.06), CGPoint(x: 0.96, y: 0.07)]) {
            HStack(spacing: 15) {
                BillPrint(champion: lead.flatMap { app.staticData.championsById[$0.id] }).frame(width: h * 0.62)
                VStack(spacing: 0) {
                    PosterLine(text: isBest ? "WANTED" : "AT ANCHOR", height: h * 0.105)
                    SelectCountdown(facts: facts) { reading, _, _ in PosterLine(text: reading == "Live" ? "ABOARD THIS SHIP" : "ABOARD, \(reading) LEFT", role: .strong, height: 11.5) }
                    SkinRule(.strong).padding(.vertical, 4)
                    if let lead {
                        PosterLine(text: app.championName(lead.id).uppercased(), height: h * 0.095)
                        PosterLine(text: lead.value, height: h * 0.10, color: BountyCraft.red).padding(.top, 3)
                        Text([lead.pick.games > 0 ? "\(lead.pick.wins) of \(lead.pick.games) won" : lead.note, lead.fix ?? lead.pick.pentaLine ?? lead.tier ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")).font(AppTheme.font(14.5)).lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 3)
                        BillStrip(text: app.swapInFlightChampionId != nil && facts.canSwap ? "Swapping" : facts.verb(app), option: lead, canSwap: facts.canSwap).frame(height: max(32, h * 0.135))
                    } else {
                        Text(facts.sentences(app)).font(AppTheme.font(15)).multilineTextAlignment(.center).frame(maxHeight: .infinity)
                    }
                }
            }
            .padding(EdgeInsets(top: 20, leading: 20, bottom: 14, trailing: 20))
        }
        .frame(width: w, height: h)
        .animation(AppSkin.bountyBoard.arrive, value: lead?.id)
    }

    private func signedFlat(_ w: CGFloat, _ h: CGFloat) -> some View {
        let held = facts.held
        return Bill(seed: 91, tears: [3: 13], nails: [CGPoint(x: 0.5, y: 0.07)]) {
            HStack(spacing: 12) {
                BillPrint(champion: held.flatMap { app.staticData.championsById[$0.id] }).frame(width: h * 0.62)
                VStack(alignment: .leading, spacing: 1) {
                    PosterLine(text: facts.canSwap ? "YOU SIGNED ON WITH" : "YOU SIGNED ON AS", role: .strong, height: 10, alignment: .leading)
                    PosterLine(text: held.map { app.championName($0.id).uppercased() } ?? "NOBODY", height: h * 0.115, alignment: .leading)
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        if let held { Text(held.value).font(AppTheme.font(22, .bold)).fixedSize() }
                        Text(held.map { $0.pick.games > 0 ? "\($0.pick.wins) of \($0.pick.games)" : $0.note } ?? "Make your mark").font(AppTheme.font(14)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    KeepButton(facts: facts, color: BountyCraft.red)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(EdgeInsets(top: 17, leading: 15, bottom: 11, trailing: 14))
        }
        .frame(width: w, height: h)
        .id(held?.id ?? 0)
        .transition(AppSkin.bountyBoard.reveal)
        .animation(AppSkin.bountyBoard.arrive, value: held?.id)
    }

    private func bench(_ width: CGFloat, _ height: CGFloat, columns: Int) -> some View {
        let options = facts.others, columns = max(columns, options.count > 9 ? 4 : columns), rows = max(1, (options.count + columns - 1) / columns), gap: CGFloat = 11
        let w = (width - gap * CGFloat(columns - 1)) / CGFloat(columns), h = min((height - gap * CGFloat(rows - 1)) / CGFloat(rows), w * 1.66), k = w / 176
        return VStack(alignment: .leading, spacing: gap) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(alignment: .top, spacing: gap) {
                    ForEach(Array(options.dropFirst(row * columns).prefix(columns).enumerated()), id: \.element.id) { i, option in
                        let index = row * columns + i
                        SelectButton(option: option, canSwap: facts.canSwap) {
                            Bill(seed: 101 + index * 7, stock: option.isCard ? .gold : (option.isStrong ? [.cream, .blue, .cream, .grey][index % 4] : .rose), tears: index % 2 == 0 ? [(index / 2 + 1) % 4: 14] : [:], nails: [CGPoint(x: 0.5, y: 0.045)]) {
                                VStack(alignment: .leading, spacing: 0) {
                                    BillPrint(champion: app.staticData.championsById[option.id])
                                    PosterLine(text: app.championName(option.id).uppercased(), height: 20 * k).padding(.top, 6 * k)
                                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                                        Text(option.value).font(AppTheme.font(max(13, 23 * k), .bold)).foregroundStyle(option.pick.games > 0 && !option.isStrong ? BountyCraft.red : BountyCraft.ink)
                                        Spacer(minLength: 0)
                                        if w > 88 { Text(option.note).font(AppTheme.font(14 * max(0.9, k))) }
                                    }
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                }
                                .padding(EdgeInsets(top: 25 * k, leading: 15 * k, bottom: 9 * k, trailing: 14 * k))
                            }
                        }
                        .frame(width: w, height: h)
                        .rotationEffect(.degrees([-1.5, 1.0, -0.6, 1.4, -1.1, 0.9, -0.8][index % 7]))
                        .modifier(swing(0.3 + 0.7 * CGFloat(index) / CGFloat(max(1, options.count))))
                    }
                }
            }
        }
        .frame(width: width, alignment: .topLeading)
        .animation(AppSkin.bountyBoard.arrive, value: options.map(\.id))
    }

    @ViewBuilder private func crew(isFlat: Bool) -> some View {
        if !facts.team.isEmpty {
            Bill(seed: 121, stock: .rose, tears: [2: 15], nails: [CGPoint(x: 0.5, y: 0.08)]) {
                VStack(alignment: .leading, spacing: isFlat ? 3 : 5) {
                    (Text("YOUR CREW  ").font(AppTheme.label(isFlat ? 15 : 17)) + Text(facts.teamNames(app)).font(AppTheme.font(isFlat ? 14 : 15.5))).lineLimit(isFlat ? 2 : nil).fixedSize(horizontal: false, vertical: true)
                    if facts.coverage != nil {
                        SkinMeter(facts.magic, color: BountyCraft.ink).frame(height: isFlat ? 10 : 13)
                        Text(isFlat ? "\(facts.damageLine)." : "\(facts.damageLine). \(facts.advice).").font(AppTheme.font(isFlat ? 13 : 14)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(isFlat ? EdgeInsets(top: 16, leading: 15, bottom: 9, trailing: 13) : EdgeInsets(top: 22, leading: 17, bottom: 13, trailing: 15))
            }
        }
    }

    private var fuse: some View {
        SelectCountdown(facts: facts) { _, share, _ in BurningFuse(share: share).animation(.linear(duration: 0.3), value: share) }
            .padding(.horizontal, -26)
    }
}

/// An engraving between two hairlines, for small bills.
struct BillPrint: View {
    let champion: ChampionSummary?
    var body: some View {
        ZStack {
            if champion == nil { Text("?").font(AppTheme.title(48)).foregroundStyle(BountyCraft.ink) } else { SkinArt(champion: champion, framing: .bust) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(4)
        .overlay { Rectangle().strokeBorder(BountyCraft.ink, lineWidth: 1.5).padding(2.6) }
        .overlay { Rectangle().strokeBorder(BountyCraft.ink, lineWidth: 0.7) }
    }
}

/// The red block at the foot of the poster is the button.
private struct BillStrip: View {
    let text: String
    let option: SelectFacts.Option
    let canSwap: Bool
    var body: some View {
        SelectButton(option: option, canSwap: canSwap) {
            GeometryReader { geo in
                PosterLine(text: text, height: geo.size.height * 0.36, color: BountyCraft.paper, stretch: 1.2)
                    .padding(.horizontal, 14)
                    .frame(maxHeight: .infinity)
                    .background { Canvas { context, size in
                        let r = CGRect(origin: .zero, size: size)
                        context.fill(Path(r), BountyCraft.red.opacity(0.9))
                        context.worn(.stamp, in: r) { $0.fill(Path(r), BountyCraft.red) }
                    } }
            }
        }
    }
}

private struct WaxSeal: View {
    var body: some View {
        Canvas { context, size in
            let o = CGPoint(x: size.width / 2, y: size.height / 2), r = size.width / 2 - 4, wax = SkinPath.ragged(o, r, seed: 5, rough: 2.2, points: 26)
            context.shadow(wax, Color(hex: 0x2A0806, alpha: 0.5), blur: 2, x: 2, y: 4)
            context.fill(wax, Color(hex: 0x8E1C15))
            context.stroke(wax, Color(hex: 0x5A0E09), 1.4)
            context.fill(SkinPath.circle(o, r * 0.7), Color(hex: 0x7A1610))
            context.stroke(SkinPath.circle(o, r * 0.7), Color(hex: 0xB53A2C), 1.4)
            let k = r / 33
            var anchor = SkinPath.line(CGPoint(x: o.x, y: o.y - 15 * k), CGPoint(x: o.x, y: o.y + 15 * k))
            anchor.addPath(SkinPath.line(CGPoint(x: o.x - 7 * k, y: o.y - 9 * k), CGPoint(x: o.x + 7 * k, y: o.y - 9 * k)))
            anchor.move(to: CGPoint(x: o.x - 13 * k, y: o.y + 3 * k))
            anchor.addQuadCurve(to: CGPoint(x: o.x, y: o.y + 16 * k), control: CGPoint(x: o.x - 11 * k, y: o.y + 15 * k))
            anchor.addQuadCurve(to: CGPoint(x: o.x + 13 * k, y: o.y + 3 * k), control: CGPoint(x: o.x + 11 * k, y: o.y + 15 * k))
            context.stroke(anchor, Color(hex: 0xD9685A), 3 * k, cap: .round, join: .round)
        }
        .accessibilityHidden(true)
    }
}

/// The rope still to burn is the time that is left. At the end of it stands a barrel.
struct BurningFuse: View, Animatable {
    nonisolated var share: Double
    nonisolated var animatableData: Double {
        get { share }
        set { share = newValue }
    }

    var body: some View {
        let share = share
        SkinClock(fps: 12) { t in
            Canvas { context, size in
                let end = size.width - 118, mid = size.height * 0.52
                func y(_ x: CGFloat) -> CGFloat { mid + sin(x / 105) * size.height * 0.13 - max(0, x - end + 90) * 0.42 }
                let points = stride(from: CGFloat(-10), through: end + 24, by: 8).map { CGPoint(x: $0, y: y($0)) }
                let x = (end + 10) * CGFloat(1 - share), burnt = points.filter { $0.x <= x }, rope = points.filter { $0.x >= x - 4 }
                if burnt.count > 1 { context.stroke(SkinPath.polyline(burnt), Color(hex: 0x1A1612), 6, cap: .round, join: .round) }
                if rope.count > 1 {
                    let path = SkinPath.polyline(rope)
                    context.stroke(path.offsetBy(dx: 1, dy: 5), Color.black.opacity(0.4), 9, cap: .round, join: .round)
                    context.stroke(path, Color(hex: 0x3A2712), 11, cap: .round, join: .round)
                    context.stroke(path, Color(hex: 0xC99A58), 8, cap: .round, join: .round)
                    context.stroke(path, Color(hex: 0x7A5628), 8, dash: [1.6, 6])
                }
                Self.barrel(context, CGPoint(x: end + 40, y: size.height * 0.56), size.height * 0.46)
                let o = CGPoint(x: x, y: y(x)), beat = CGFloat(Int(t * 12) % 4)
                context.fill(SkinPath.circle(o, 74), with: .radialGradient(Gradient(colors: [Color(hex: 0xFF9A2E, alpha: 0.5), .clear]), center: o, startRadius: 0, endRadius: 74))
                context.fill(SkinPath.star(o, 23 + beat * 1.6, points: 10, waist: 0.44, turn: beat * 11), Color(hex: 0xF0641E))
                context.fill(SkinPath.star(o, 15 + beat, points: 8, waist: 0.5, turn: -beat * 9), Color(hex: 0xFFC93C))
                context.fill(SkinPath.circle(o, 6), .white)
                var random = SkinRandom(Int(t * 12) % 97)
                for _ in 0..<9 {
                    let d = random.range(24, 52), a = random.range(0, 360)
                    context.fill(SkinPath.circle(.dial(o, d, a), random.range(1, 2.4)), Color(hex: 0xFFB347))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static func barrel(_ c: GraphicsContext, _ o: CGPoint, _ k: CGFloat) {
        let w = k * 1.02, h = k, r = CGRect(x: o.x - w, y: o.y - h, width: w * 2, height: h * 2)
        var body = Path()
        body.move(to: r.at(0.10, 0.12))
        body.addQuadCurve(to: r.at(0.10, 0.90), control: r.at(-0.06, 0.5))
        body.addQuadCurve(to: r.at(0.90, 0.90), control: r.at(0.5, 1.02))
        body.addQuadCurve(to: r.at(0.90, 0.12), control: r.at(1.06, 0.5))
        body.closeSubpath()
        c.shadow(body, .black.opacity(0.6), blur: 6, x: 3, y: 8)
        c.fill(body, Color(hex: 0x8A4B26))
        var layer = c
        layer.clip(to: body)
        for x in [0.24, 0.40, 0.58, 0.76] { layer.stroke(SkinPath.line(r.at(x, 0), r.at(x, 1)), Color(hex: 0x4A2512), 1.6) }
        for y in [0.28, 0.72] {
            layer.fill(Path(CGRect(x: r.minX, y: r.minY + r.height * y - k * 0.09, width: r.width, height: k * 0.19)), Color(hex: 0x33302C))
            layer.fill(Path(CGRect(x: r.minX, y: r.minY + r.height * y - k * 0.09, width: r.width, height: 1.4)), Color(hex: 0x6F6A60))
        }
        layer.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width * 0.2, height: r.height)), .black.opacity(0.24))
        c.stroke(body, Color(hex: 0x1C140D), 2)
        let lid = Path(ellipseIn: CGRect(x: r.minX + r.width * 0.10, y: r.minY + r.height * 0.03, width: r.width * 0.8, height: r.height * 0.19))
        c.fill(lid, Color(hex: 0xA9653A))
        c.stroke(lid, Color(hex: 0x1C140D), 1.8)
    }
}

import SwiftUI

/// Everybody is pasted on the wall. The one to take is painted over, circled and crowned; the time left is a bomb.
struct MayhemSelect: View {
    let facts: SelectFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var pasted: CGFloat = 1

    var body: some View {
        Group { if room.width >= HubStage.wideFrom { wide } else { compact } }
            .foregroundStyle(AppTheme.inkPrimary)
            .modifier(OpeningClock(progress: $pasted, animation: .linear(duration: 0.95)))
    }

    private var wide: some View {
        let h = max(620, room.height), w = room.width, top = h * 0.655
        return HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                held(w * 0.25, h * 0.47)
                heldNotes(1).padding(.leading, 26)
                Spacer(minLength: 8)
                team.padding(.leading, 24)
            }
            .frame(width: w * 0.285, height: h - 26, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    lead(1).frame(width: w * 0.315, height: top)
                    others(w * 0.385, top - 12, columns: 3).padding(.top, 8)
                }
                .frame(height: top, alignment: .topLeading)
                foot(wide: true).frame(maxHeight: .infinity)
            }
            .frame(width: w * 0.715, height: h - 14, alignment: .topLeading)
            .zIndex(-1)
        }
        .padding(.top, 8)
        .frame(width: w, height: h, alignment: .topLeading)
    }

    private var compact: some View {
        // Everything in sight at once: the one to take, yours, the button, the bomb and the rest of the bench.
        let w = room.width, h = max(HubStage.lowest, room.height) - 16, top = h * 0.60
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 0) {
                lead(0.66).frame(width: w * 0.42, height: top)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 14) {
                        held(w * 0.23, top * 0.50)
                        heldNotes(0.62).padding(.top, 12)
                    }
                    foot(wide: false).frame(maxHeight: .infinity)
                }
                .frame(width: w * 0.58, height: top)
            }
            others(w - 44, h - top - 6, columns: max(6, facts.others.count)).padding(.leading, 22).frame(height: h - top - 6, alignment: .top)
            team.padding(.leading, 24).padding(.top, 10)
        }
        .padding(.top, 8)
    }

    // MARK: In hand

    private func held(_ w: CGFloat, _ h: CGFloat) -> some View {
        MayhemPhoto(champion: facts.held.flatMap { app.staticData.championsById[$0.id] }, seed: 41, swash: MayhemCraft.cyan)
            .overlay { Canvas { context, size in MayhemCraft.tape(context, CGRect(x: size.width * 0.34, y: -2, width: size.width * 0.38, height: 27), MayhemCraft.yellow, seed: 8) }.padding(-6) }
            .frame(width: w, height: h)
            .rotationEffect(.degrees(-2.4))
            .padding(.leading, 18)
            .id(facts.held?.id ?? 0)
            .transition(AppSkin.mayhem.reveal)
            .animation(AppSkin.mayhem.arrive, value: facts.held?.id)
            .modifier(StaggerIn(progress: pasted, order: 0, offset: CGSize(width: -120, height: -40), degrees: -16, share: 0.4))
    }

    @ViewBuilder private func heldNotes(_ k: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(facts.held.map { app.championName($0.id) } ?? "Nobody yet").font(AppTheme.title(54 * k)).lineLimit(1).minimumScaleFactor(0.5).rotationEffect(.degrees(-3), anchor: .leading)
            if let held = facts.held {
                TapeLabel(text: held.pick.games > 0 ? "\(held.value) wins" : held.value, size: 23 * k, color: MayhemCraft.ink, seed: 34).rotationEffect(.degrees(1.4))
                TapeLabel(text: held.pick.games > 0 ? "\(held.pick.wins) of \(held.pick.games) games" : held.note, size: 18 * k, color: MayhemCraft.white, seed: 24).rotationEffect(.degrees(-1.6)).padding(.leading, 54 * k)
                    .environment(\.colorScheme, .light)
            }
        }
        .modifier(StaggerIn(progress: pasted, order: 0.3, offset: CGSize(width: -80, height: 0)))
    }

    // MARK: The one to take

    @ViewBuilder private func lead(_ k: CGFloat) -> some View {
        if let lead = facts.lead {
            let isBest = facts.best != nil || !facts.canSwap
            ZStack {
                if isBest {
                    ProgressCanvas(pasted) { context, size, t in
                        context.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: size.height * min(1, t * 2.4))))
                        context.swash(CGRect(origin: .zero, size: size).insetBy(dx: 52, dy: 30), strokes: 8, MayhemCraft.yellow, seed: 7, slant: 0.09)
                        context.splat(CGPoint(x: size.width * 0.90, y: size.height * 0.08), 46, MayhemCraft.yellow, count: 14, seed: 16)
                    }
                    .padding(-50)
                }
                SelectButton(option: lead, canSwap: facts.canSwap) {
                    MayhemPhoto(champion: app.staticData.championsById[lead.id], seed: 42, swash: isBest ? MayhemCraft.yellow : MayhemCraft.cyan)
                }
                .rotationEffect(.degrees(1.6))
                .padding(EdgeInsets(top: 40 * k, leading: 40 * k, bottom: 52 * k, trailing: 34 * k))
                .modifier(StaggerIn(progress: pasted, order: 0.25, offset: CGSize(width: 0, height: -160), degrees: 12, scale: 1.2, share: 0.4))
                if isBest {
                    ProgressCanvas(pasted) { context, size, t in
                        let drawn = min(1, max(0, t * 2 - 0.9))
                        guard drawn > 0 else { return }
                        let o = CGPoint(x: size.width * 0.5, y: size.height * 0.49)
                        context.clip(to: SkinPath.petal(o, inner: 0, outer: size.height, angle: 180 * drawn, half: 180 * drawn, gap: 0))
                        MayhemCraft.loop(context, o, size.width * 0.47, size.height * 0.45, 9, MayhemCraft.pink, turns: 2.2, seed: 10)
                    }
                    .padding(-8)
                    Canvas { context, size in MayhemCraft.crown(context, CGPoint(x: size.width * 0.48, y: 44), 84, 7.5, MayhemCraft.ink, seed: 9, turn: -6) }
                        .allowsHitTesting(false)
                        .modifier(StaggerIn(progress: pasted, order: 0.85, offset: CGSize(width: 0, height: -90), degrees: -20))
                }
                VStack(alignment: .trailing, spacing: -2) {
                    TapeLabel(text: lead.pick.games > 0 ? "\(lead.value) wins" : lead.value, size: 30 * k, color: MayhemCraft.ink, seed: 21).rotationEffect(.degrees(-2.4))
                    TapeLabel(text: (lead.fix ?? lead.pick.pentaLine ?? lead.note).lowercased(), size: 19 * k, color: MayhemCraft.pink, seed: 22).rotationEffect(.degrees(1.6)).padding(.leading, 90 * k)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 26 * k)
                .modifier(StaggerIn(progress: pasted, order: 0.6, offset: CGSize(width: 120, height: 0), degrees: 6))
            }
            .animation(AppSkin.mayhem.arrive, value: lead.id)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(facts.headline(app)).font(AppTheme.title(34))
                Text(facts.sentences(app)).font(AppTheme.font(18))
            }
            .padding(26)
            .skinPlate(AppTheme.panel)
            .rotationEffect(.degrees(-1.4))
            .padding(30)
        }
    }

    // MARK: The rest

    private func others(_ width: CGFloat, _ height: CGFloat, columns: Int) -> some View {
        let options = facts.others, columns = options.count > 6 ? max(columns, 4) : columns, isSmall = columns > 4, rows = max(1, (options.count + columns - 1) / columns), gap: CGFloat = 12
        let w = (width - gap * CGFloat(columns - 1)) / CGFloat(columns), h = min((height - 14 * CGFloat(rows - 1)) / CGFloat(rows), w * 1.42)
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(alignment: .top, spacing: gap) {
                    ForEach(Array(options.dropFirst(row * columns).prefix(columns).enumerated()), id: \.element.id) { i, option in
                        let index = row * columns + i, turn = [-1.8, 1.2, -0.8, 1.6, -1.4, 1.0, -1.1][index % 7]
                        SelectButton(option: option, canSwap: facts.canSwap) {
                            VStack(alignment: .trailing, spacing: 0) {
                                MayhemPhoto(champion: app.staticData.championsById[option.id], seed: 60 + index, swash: option.isStrong ? (index % 2 == 0 ? MayhemCraft.cyan : MayhemCraft.yellow) : nil)
                                    .overlay { if option.pick.games > 0, !option.isStrong {
                                        Canvas { context, size in MayhemCraft.cross(context, CGPoint(x: size.width / 2, y: size.height * 0.46), min(size.width, size.height) * 0.32, 11, MayhemCraft.pink, seed: index) }
                                    } }
                                    .overlay(alignment: .bottomLeading) { if w > 88 { TapeLabel(text: app.championName(option.id), size: w > 130 ? 17 : (isSmall ? min(14, w * 0.135) : 14), color: option.isCard ? MayhemCraft.yellow : MayhemCraft.ink, seed: 70 + index).offset(x: -5, y: 5) } }
                                if w <= 88 { Text(app.championName(option.id)).font(AppTheme.font(13.5, .semibold)).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity) }
                                Text(option.value).font(AppTheme.font(w > 130 ? 24 : 19, .semibold)).lineLimit(1).padding(.trailing, 4).padding(.top, 2)
                            }
                        }
                        .frame(width: w, height: h)
                        .rotationEffect(.degrees(turn))
                        .modifier(StaggerIn(progress: pasted, order: 0.3 + 0.7 * CGFloat(index) / CGFloat(max(1, options.count)), offset: CGSize(width: 160, height: -60), degrees: 22))
                    }
                }
            }
        }
        .frame(width: width, alignment: .topLeading)
        .animation(AppSkin.mayhem.arrive, value: options.map(\.id))
    }

    // MARK: Button, bomb, team

    private func foot(wide: Bool) -> some View {
        SelectCountdown(facts: facts) { reading, share, isUrgent in
            GeometryReader { geo in
                let r = min(geo.size.height * 0.40, wide ? 88 : 54), bomb = CGPoint(x: geo.size.width - r - 40, y: geo.size.height - r - 10)
                ZStack(alignment: .topLeading) {
                    MayhemFuse(share: share, bomb: bomb, radius: r, start: wide ? 0.30 : 0.12)
                    Text(reading)
                        .font(AppTheme.title(r * 0.66))
                        .foregroundStyle(isUrgent ? MayhemCraft.yellow : MayhemCraft.white)
                        .rotationEffect(.degrees(-4))
                        .modifier(Shiver(isOn: isUrgent))
                        .position(x: bomb.x, y: bomb.y - r * 0.12)
                    if let lead = facts.lead {
                        let row = wide ? AnyLayout(HStackLayout(alignment: .center, spacing: 22)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
                        row {
                            SelectButton(option: lead, canSwap: facts.canSwap) {
                                Text(app.swapInFlightChampionId != nil && facts.canSwap ? "Swapping" : facts.verb(app))
                                    .font(AppTheme.title(wide ? 46 : 27))
                                    .foregroundStyle(MayhemCraft.ink)
                                    .lineLimit(1)
                                    .fixedSize()
                                    .rotationEffect(.degrees(-1.5))
                                    .padding(.horizontal, wide ? 44 : 24)
                                    .padding(.vertical, wide ? 16 : 9)
                                    .background { Canvas { context, size in
                                        let box = CGRect(origin: .zero, size: size).insetBy(dx: 30, dy: 26)
                                        context.swash(box, strokes: 3, MayhemCraft.pink, seed: 3, slant: 0.03)
                                        var random = SkinRandom(6)
                                        for _ in 0..<(wide ? 6 : 0) {
                                            let x = random.range(box.minX + 20, box.maxX - 20)
                                            context.stroke(SkinPath.line(CGPoint(x: x, y: box.maxY - 6), CGPoint(x: x, y: box.maxY + random.range(8, 24))), MayhemCraft.pink, random.range(3, 6), cap: .round)
                                        }
                                    }.padding(-26) }
                            }
                            KeepButton(facts: facts).padding(.leading, wide ? 0 : 26)
                        }
                        .modifier(StaggerIn(progress: pasted, order: 0.8, scale: 1.3))
                    }
                }
            }
        }
    }

    @ViewBuilder private var team: some View {
        if !facts.team.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("team: \(facts.team.map { app.championName($0) }.joined(separator: ", "))").font(AppTheme.font(19)).lineLimit(2).rotationEffect(.degrees(-1), anchor: .leading)
                if facts.coverage != nil {
                    Canvas { context, size in
                        let split = size.width * CGFloat(min(max(facts.magic, 0.06), 0.94)), y = size.height / 2
                        context.marker([CGPoint(x: 4, y: y + 2), CGPoint(x: split * 0.5, y: y - 2), CGPoint(x: split - 7, y: y)], 13, AppTheme.fill(AppTheme.magicDamage), seed: 20, wobble: 1.2)
                        context.marker([CGPoint(x: split + 7, y: y), CGPoint(x: (split + size.width) / 2, y: y - 3), CGPoint(x: size.width - 4, y: y + 1)], 13, AppTheme.fill(AppTheme.physicalDamage), seed: 21, wobble: 1.2)
                    }
                    .frame(height: 22)
                    HStack { Text("\(Int((facts.magic * 100).rounded()))% magic"); Spacer(); Text("\(100 - Int((facts.magic * 100).rounded()))% physical") }.font(AppTheme.font(18))
                }
                Text(facts.isAutoSwapOn && facts.canSwap ? (facts.isPaused ? "auto-swap is paused, you swapped by hand." : "auto-swap is on.") : "\(facts.advice).").font(AppTheme.font(17)).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 340, alignment: .leading)
            .modifier(StaggerIn(progress: pasted, order: 0.9, offset: CGSize(width: 0, height: 40)))
        }
    }
}

/// A photocopy torn out and pasted up, with a swash of paint behind the black.
struct MayhemPhoto: View {
    let champion: ChampionSummary?
    let seed: Int
    let swash: Color?

    var body: some View {
        ZStack {
            if let swash { Canvas { context, size in context.swash(CGRect(origin: .zero, size: size).insetBy(dx: -30, dy: 6), strokes: 5, swash, seed: seed, slant: 0.05) } }
            if champion == nil { Text("?").font(AppTheme.title(70)) } else { SkinArt(champion: champion, framing: .bust) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(TornShape(seed: seed, rough: 2.4, step: 9))
        .padding(6)
        .background { Canvas { context, size in MayhemCraft.scrap(context, CGRect(origin: .zero, size: size).insetBy(dx: 14, dy: 14), seed: seed) }.padding(-14) }
    }
}

/// The fuse gets shorter from the left. What is left of it leads to the bomb.
private struct MayhemFuse: View {
    let share: Double
    let bomb: CGPoint
    let radius: CGFloat
    let start: CGFloat

    var body: some View {
        let share = CGFloat(share), bomb = bomb, radius = radius, start = start
        SkinClock(fps: 8) { t in
            let beat = Int(t * 8) % 6
            Canvas { context, size in
                let neck = CGPoint(x: bomb.x - radius * 0.82, y: bomb.y + radius * 0.62), from = size.width * start, length = neck.x - from
                let points = (0...40).map { i -> CGPoint in
                    let k = CGFloat(i) / 40
                    return CGPoint(x: from + length * k, y: neck.y + sin(k * 9) * radius * 0.26 * (1 - k * 0.7) + radius * 0.1 * (1 - k))
                }
                let left = Array(points.suffix(max(2, Int(CGFloat(points.count) * share))))
                context.marker(left, 5.5, MayhemCraft.ink, seed: 1, wobble: 0.8)
                MayhemCraft.bomb(context, bomb, radius, face: false)
                context.worn(.marker, in: CGRect(center: bomb, radius: radius * 1.4)) { c in
                    let mouth = SkinPath.polyline((0...6).map { CGPoint(x: bomb.x - radius * 0.42 + CGFloat($0) * radius * 0.14, y: bomb.y + radius * ($0 % 2 == 0 ? 0.46 : 0.63)) })
                    c.stroke(mouth, MayhemCraft.white, radius * 0.08, cap: .round, join: .round)
                }
                if let end = left.first { MayhemCraft.spark(context, end, beat % 2 == 0 ? 30 : 24, seed: beat) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The last ten seconds.
private struct Shiver: ViewModifier {
    let isOn: Bool
    func body(content: Content) -> some View {
        SkinClock(fps: 14) { t in
            let beat = Int(t * 14)
            content.offset(x: isOn ? CGFloat(beat % 3 - 1) * 2 : 0, y: isOn ? CGFloat(beat % 2) * 2 : 0)
        }
    }
}

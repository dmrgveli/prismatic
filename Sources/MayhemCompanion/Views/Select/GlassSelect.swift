import SwiftUI

/// You stand in front of one window; the bench is a row of lights next to it, and the best one throws its colours on the floor.
struct GlassSelect: View {
    let facts: SelectFacts
    let room: CGSize
    @Environment(AppState.self) private var app

    var body: some View {
        if room.width >= HubStage.wideFrom {
            let h = max(590, room.height - 4)
            HStack(alignment: .bottom, spacing: 22) {
                held.frame(width: min(max(room.width * 0.29, 260), 380))
                VStack(spacing: 16) {
                    bench(room.width * 0.71 - 70).frame(maxHeight: .infinity)
                    floor(wide: true).frame(height: min(236, h * 0.32))
                }
            }
            .padding(EdgeInsets(top: 8, leading: 24, bottom: 18, trailing: 24))
            .frame(height: h)
        } else {
            // The whole bench has to be in sight: nobody scrolls while the clock runs.
            let h = max(HubStage.lowest, room.height) - 26, top = h * 0.53
            VStack(spacing: 14) {
                HStack(alignment: .bottom, spacing: 18) {
                    held.frame(width: min(room.width * 0.32, top * 0.74))
                    floor(wide: false)
                }
                .frame(height: top)
                bench(room.width - 44).frame(height: h - top - 14)
            }
            .padding(EdgeInsets(top: 8, leading: 22, bottom: 18, trailing: 22))
        }
    }

    @ViewBuilder private var held: some View {
        let option = facts.held
        GlassWindow(champion: option.flatMap { app.staticData.championsById[$0.id] }, isBroken: false, first: .glassRed, second: .glassBlue) { k in
            Text(facts.heldCaption).font(AppTheme.font(15 * k, .semibold)).foregroundStyle(AppTheme.win)
            Text(option.map { app.championName($0.id) } ?? "Nobody yet").font(AppTheme.title(38 * k)).lineLimit(1).minimumScaleFactor(0.5)
            if let option {
                Text(option.pick.games > 0 ? "\(option.value) won" : option.value).font(AppTheme.title(25 * k)).lineLimit(1).minimumScaleFactor(0.6)
                Text(option.pick.games > 0 ? "\(option.pick.record)\(k > 0.9 ? ", \(option.pick.pentaLine ?? "no pentakills yet")" : "")" : option.note).font(AppTheme.font(max(12, 13.5 * k))).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
    }

    private func bench(_ width: CGFloat) -> some View {
        let options = facts.options, perRow = max(1, options.count <= 10 ? 10 : (options.count + 1) / 2), rows = stride(from: 0, to: options.count, by: perRow).map { Array(options[$0..<min($0 + perRow, options.count)]) }
        return VStack(spacing: 16) {
            if options.isEmpty {
                EmptyStage(facts.headline(app), message: facts.sentences(app))
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                HStack(alignment: .bottom, spacing: width > 760 ? 9 : 7) {
                    ForEach(Array(row.enumerated()), id: \.element.id) { i, option in
                        let isLead = option.id == facts.best?.id
                        SelectButton(option: option, canSwap: facts.canSwap) {
                            VStack(spacing: 5) {
                                LightWindow(champion: app.staticData.championsById[option.id], isLit: isLead, isCard: option.isCard)
                                Text(app.championName(option.id)).font(AppTheme.title(16.5)).foregroundStyle(isLead ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.55)
                                (Text(option.value).foregroundColor(option.color) + Text(width > 760 || row.count < 9 ? ", \(option.note)" : "").foregroundColor(AppTheme.inkSecondary)).font(AppTheme.font(12.5, .semibold)).lineLimit(1).minimumScaleFactor(0.65)
                            }
                        }
                        .frame(maxWidth: options.count < 4 ? 210 : 168)
                        .modifier(SunRise(order: i + r * perRow))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(AppSkin.stainedGlass.arrive, value: options.map(\.id))
    }

    private func floor(wide: Bool) -> some View {
        ZStack(alignment: .leading) {
            FloorTiles()
            if let shown = facts.best ?? (facts.canSwap ? facts.held : facts.lead) {
                // The window's colours lie slanted on the flagstones.
                SkinArt(champion: app.staticData.championsById[shown.id], framing: .bust)
                    .frame(width: wide ? 210 : 150)
                    .mask(LinearGradient(colors: [.black, .black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom))
                    .blur(radius: 4)
                    .opacity(0.6)
                    .transformEffect(CGAffineTransform(a: 1, b: 0, c: 0.42, d: 1, tx: wide ? 4 : -10, ty: 0))
                    .allowsHitTesting(false)
            }
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(facts.headline(app)).font(AppTheme.title(wide ? 30 : 24)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.7)
                    Text(facts.sentences(app)).font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    if facts.coverage != nil { Text("\(facts.advice): \(facts.damageLine).").font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(2) }
                    SelectActions(facts: facts).padding(.top, 5)
                }
                .padding(.leading, wide ? 250 : 20)
                Spacer(minLength: 0)
                SelectCountdown(facts: facts) { reading, share, isUrgent in GlassClock(reading: reading, share: share, isUrgent: isUrgent) }
                    .frame(width: wide ? 166 : 124, height: wide ? 166 : 124)
            }
            .padding(.trailing, 12)
        }
        .clipped()
    }
}

/// Lights come on from left to right.
private struct SunRise: ViewModifier {
    let order: Int
    @State private var lit: CGFloat = 1
    func body(content: Content) -> some View {
        content
            .brightness(Double(1 - lit) * -0.55)
            .saturation(Double(lit))
            .modifier(OpeningClock(progress: $lit, animation: .easeOut(duration: 0.5).delay(0.1 + Double(order) * 0.07)))
    }
}

/// One light of the bench. The one to take has a gold frame and the sun behind it.
struct LightWindow: View {
    let champion: ChampionSummary?
    let isLit: Bool
    let isCard: Bool
    /// A frame that says whose side this is.
    var frame: Color?
    /// Tall windows hold the whole champion, small ones the face.
    var framing: ArtFraming = .body

    var body: some View {
        ZStack {
            Canvas { context, size in
                let path = SkinPath.lancet(CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5))
                GlassCraft.reveal(context, path, 0.8)
                context.fill(path, GlassCraft.night)
                context.texture(.glassField, in: path, bounds: path.boundingRect, opacity: 0.7)
            }
            SkinArt(champion: champion, framing: framing).clipShape(LancetShape()).padding(5).brightness(isLit ? 0.05 : -0.05).saturation(isLit ? 1.15 : 0.92)
            Canvas { context, size in
                let path = SkinPath.lancet(CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5))
                let rim = isLit ? Color(hex: 0xF2B632) : (isCard ? Color(hex: 0x3F86EE) : frame)
                if let rim { context.stroke(path, rim, isLit ? 11 : 9, join: .round) }
                context.stroke(path, GlassCraft.lead, 4.4, join: .round)
                if rim != nil { context.stroke(SkinPath.lancet(CGRect(origin: .zero, size: size).insetBy(dx: 11, dy: 11)), GlassCraft.lead, 2.2, join: .round) }
            }
        }
        .shadow(color: isLit ? Color(hex: 0xFFC94A, alpha: 0.45) : .clear, radius: 14)
    }
}

private struct FloorTiles: View {
    var body: some View {
        Canvas { context, size in
            let r = CGRect(origin: .zero, size: size)
            context.fill(Path(r), Color.black.opacity(0.34))
            let line = Color.black.opacity(0.55), vanish = CGPoint(x: r.midX, y: -size.height * 1.4)
            for i in -14...14 { context.stroke(SkinPath.line(vanish, CGPoint(x: r.midX + CGFloat(i) * size.width * 0.16, y: r.maxY)), line, 1.4) }
            for k in [0.12, 0.27, 0.48, 0.76] { context.stroke(SkinPath.line(r.at(0, k), r.at(1, k)), line, 1.4) }
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 2.4)), GlassCraft.stoneLight)
        }
        .allowsHitTesting(false)
    }
}

/// Time left as the petals of a small rose.
struct GlassClock: View {
    let reading: String
    let share: Double
    let isUrgent: Bool

    var body: some View {
        GeometryReader { geo in
            let R = min(geo.size.width, geo.size.height) / 2 - 3
            ZStack {
                Canvas { context, size in
                    let o = CGPoint(x: size.width / 2, y: size.height / 2), n = 20, half = 180 / CGFloat(n)
                    context.fill(SkinPath.circle(o, R), Color(hex: 0x332E27))
                    context.stroke(SkinPath.circle(o, R), GlassCraft.stoneLight, 3)
                    for i in 0..<n {
                        let petal = SkinPath.petal(o, inner: R * 0.50, outer: R * 0.84, angle: (CGFloat(i) + 0.5) * half * 2, half: half, gap: R * 0.02)
                        let on = Double(i) < share * Double(n)
                        context.texture(on ? (isUrgent ? .glassRed : .glassGold) : .glassField, in: petal, bounds: petal.boundingRect, opacity: on ? 1 : 0.8, seed: i)
                        context.stroke(petal, GlassCraft.lead, max(1.8, R * 0.03), join: .round)
                    }
                    let disc = SkinPath.circle(o, R * 0.44)
                    context.fill(disc, context.fixed(AppTheme.panel, .light))
                    context.texture(.glassPale, in: disc, bounds: disc.boundingRect, opacity: 0.7)
                    context.stroke(disc, GlassCraft.lead, 4)
                }
                Text(reading).font(AppTheme.title(R * 0.29)).foregroundStyle(isUrgent ? AppTheme.loss : AppTheme.inkPrimary).environment(\.colorScheme, .light)
            }
            .animation(.easeOut(duration: 0.3), value: share)
        }
        .accessibilityElement()
        .accessibilityLabel("\(reading) left")
    }
}

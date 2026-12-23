import SwiftUI

/// The card in your hand, and the others spread out on the table. The one to take blazes in the middle; the moon wanes as time runs out.
struct ArcanaSelect: View {
    let facts: SelectFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var dealt: CGFloat = 1

    var body: some View {
        Group {
            if room.width >= HubStage.wideFrom {
                let h = max(590, room.height - 4), w = min(room.width * 0.225, (h - 150) * 0.56)
                HStack(alignment: .center, spacing: 44) {
                    hand(w)
                    VStack(alignment: .leading, spacing: 18) {
                        fan(room.width - w - 44 - 72, height: h * 0.45)
                        table(wide: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(EdgeInsets(top: 14, leading: 40, bottom: 18, trailing: 32))
                .frame(height: h)
            } else {
                let h = max(HubStage.lowest, room.height) - 34, up = h * 0.43, low = h - up - 12
                VStack(alignment: .leading, spacing: 12) {
                    fan(room.width - 44, height: up)
                    HStack(alignment: .top, spacing: 28) {
                        hand(min(room.width * 0.25, (low - 40) * 0.56))
                        table(wide: false)
                    }
                    .frame(minHeight: low, alignment: .top)
                }
                .padding(EdgeInsets(top: 16, leading: 22, bottom: 18, trailing: 22))
            }
        }
        .modifier(OpeningClock(progress: $dealt, animation: .linear(duration: 1.0)))
    }

    private func hand(_ w: CGFloat) -> some View {
        VStack(spacing: 18) {
            TarotCard(top: facts.held?.value ?? "?", name: facts.held.map { app.championName($0.id) } ?? "Not drawn", seed: 14) {
                if let held = facts.held { SkinArt(champion: app.staticData.championsById[held.id], framing: .body) } else { TarotFigure(sign: .moon) }
            }
            .frame(width: w, height: w / 0.56)
            .rotationEffect(.degrees(-3))
            .id(facts.held?.id ?? 0)
            .transition(.modifier(active: CardTurn(degrees: 90, anchor: .center), identity: CardTurn(degrees: 0, anchor: .center)))
            Text(facts.canSwap ? w < 150 ? "In your hand" : "In your hand\(facts.held.map { $0.pick.games > 0 ? ", \($0.pick.wins) of \($0.pick.games) won" : "" } ?? "")" : facts.heldCaption)
                .font(AppTheme.label(17)).foregroundStyle(AppTheme.accent).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: w)
        }
        .animation(AppSkin.arcana.arrive, value: facts.held?.id)
    }

    /// Best in the middle, the rest to its left and right in turn.
    private var spread: [SelectFacts.Option] {
        var left: [SelectFacts.Option] = [], right: [SelectFacts.Option] = []
        for (i, option) in facts.others.enumerated() { if i % 2 == 0 { left.insert(option, at: 0) } else { right.append(option) } }
        return left + (facts.lead.map { [$0] } ?? []) + right
    }

    private func fan(_ width: CGFloat, height: CGFloat) -> some View {
        // The outer cards lean, so they take up a third more than their width.
        let options = spread, n = options.count, most = min(height * 0.50, 140), loose = n > 1 ? (width - most * 1.34) / CGFloat(n - 1) : width
        let step = min(134, loose * 1.04 >= most ? loose : width / (CGFloat(n) + 0.4)), w = min(step * 1.04, most), lead = facts.best?.id
        return ZStack {
            ForEach(Array(options.enumerated()), id: \.element.id) { i, option in
                let t = n > 1 ? (CGFloat(i) - CGFloat(n - 1) / 2) / max(1.5, CGFloat(n - 1) / 2) : 0, isLead = option.id == lead, k: CGFloat = isLead ? 1.13 : 1
                SelectButton(option: option, canSwap: facts.canSwap) {
                    TarotCard(top: option.value, name: app.championName(option.id), seed: option.id) {
                        SkinArt(champion: app.staticData.championsById[option.id], framing: .bust)
                    }
                    .overlay(alignment: .topTrailing) { if option.isCard { TarotSeal().frame(width: 26, height: 26).offset(x: 7, y: -7) } }
                }
                .frame(width: w * k, height: w * k / 0.575)
                .background { if isLead { Canvas { context, size in
                    let m = size.width * 0.14, card = CGRect(origin: .zero, size: size).insetBy(dx: m, dy: m)
                    ArcanaCraft.rays(context, card, length: m * 0.92, step: 15, seed: 1)
                }.padding(-w * 0.2) } }
                .rotationEffect(.degrees(Double(t) * 11))
                .modifier(StaggerIn(progress: dealt, order: n > 1 ? CGFloat(i) / CGFloat(n - 1) : 0, offset: CGSize(width: -t * width * 0.4 - 300, height: 260), degrees: -70))
                .offset(x: (CGFloat(i) - CGFloat(n - 1) / 2) * step, y: abs(t) * abs(t) * height * 0.17 - height * 0.05)
                .zIndex(isLead ? 2 : Double(1 - abs(t)))
            }
            if options.isEmpty { Text("Nothing on the table yet").font(AppTheme.title(26)).foregroundStyle(AppTheme.inkSecondary) }
        }
        .frame(width: width, height: height)
        .animation(AppSkin.arcana.arrive, value: options.map(\.id))
    }

    private func table(wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: wide ? 12 : 9) {
            Text(facts.headline(app).replacingOccurrences(of: "on the bench", with: "on the table")).font(AppTheme.title(wide ? 38 : 27)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.7)
            Text(facts.sentences(app)).font(AppTheme.font(16)).foregroundStyle(AppTheme.inkPrimary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center) { SelectActions(facts: facts); Spacer(minLength: 24); clock }
                VStack(alignment: .leading, spacing: 14) { SelectActions(facts: facts); clock }
            }
            if !facts.team.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Your team").font(AppTheme.label(18)).foregroundStyle(AppTheme.accent)
                    Text("\(facts.teamNames(app)). \(facts.coverage == nil ? "" : "\(facts.everybody) deal \(facts.damageLine.replacingOccurrences(of: ",", with: " and")) damage. \(facts.advice).")")
                        .font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var clock: some View {
        SelectCountdown(facts: facts) { reading, share, isUrgent in
            VStack(spacing: 4) {
                MoonPhases(share: share).frame(width: 250, height: 34)
                Text(reading).font(AppTheme.title(34)).foregroundStyle(isUrgent ? AppTheme.accent : AppTheme.inkPrimary)
            }
        }
    }
}

/// A wax star on the cards that are yours alone.
private struct TarotSeal: View {
    var body: some View {
        Canvas { context, size in ArcanaCraft.sun(context, CGPoint(x: size.width / 2, y: size.height / 2), size.width / 2 - 1, face: false, rays: 10, line: 1.1) }.allowsHitTesting(false)
    }
}

/// From full to new. The phase of the moment is ringed.
struct MoonPhases: View {
    let share: Double
    var body: some View {
        let share = share
        Canvas { context, size in
            let n = 7, step = size.width / CGFloat(n), k = min(step * 0.34, size.height * 0.42), now = min(n - 1, Int((1 - share) * Double(n)))
            for i in 0..<n {
                let o = CGPoint(x: step * (CGFloat(i) + 0.5), y: size.height / 2), disc = SkinPath.circle(o, k), light = 1 - CGFloat(i) / CGFloat(n - 1)
                context.fill(disc, Color(hex: 0x3B0D08))
                // The lit part: a half disc and an ellipse that adds to it or takes from it.
                var lit = Path()
                lit.addArc(center: o, radius: k, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
                lit.closeSubpath()
                let wide = abs(light * 2 - 1) * k, oval = Path(ellipseIn: CGRect(x: o.x - wide, y: o.y - k, width: wide * 2, height: k * 2))
                if light >= 0.5 {
                    context.fill(lit, ArcanaCraft.cream)
                    context.fill(oval, ArcanaCraft.cream)
                } else if light > 0.01 {
                    context.fill(lit, ArcanaCraft.cream)
                    context.fill(oval, Color(hex: 0x3B0D08))
                }
                context.stroke(disc, ArcanaCraft.ink, 1.4)
                if i == now { context.stroke(SkinPath.circle(o, k + 3.4), ArcanaCraft.gold, 2.2) }
            }
        }
        .accessibilityHidden(true)
    }
}

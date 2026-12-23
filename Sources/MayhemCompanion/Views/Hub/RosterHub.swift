import SwiftUI

/// The loading screen: your champions side by side, each as tall as its win rate, and a bar that fills towards the next rank.
struct RosterHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var risen: CGFloat = 1

    private var isWide: Bool { room.width >= HubStage.wideFrom }

    var body: some View {
        let h = max(isWide ? 610 : 660, room.height)
        VStack(spacing: 0) {
            header.padding(.horizontal, isWide ? 28 : 22).padding(.top, 12)
            seats.frame(maxHeight: .infinity)
            loadingBar
        }
        .frame(height: h)
        .modifier(OpeningClock(progress: $risen, animation: .linear(duration: 1.3).delay(0.1)))
    }

    // MARK: Header

    @ViewBuilder private var header: some View {
        if isWide {
            HStack(alignment: .top, spacing: 36) {
                title(min(56, room.width * 0.044)).frame(maxWidth: .infinity, alignment: .leading)
                result(min(46, room.width * 0.036)).frame(width: room.width * 0.27, alignment: .leading)
                rewards.frame(width: room.width * 0.22)
            }
            .frame(height: 150, alignment: .top)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                title(42)
                HStack(alignment: .top, spacing: 26) {
                    result(33).frame(maxWidth: .infinity, alignment: .leading)
                    rewards.frame(width: room.width * 0.40)
                }
            }
            .frame(height: 214, alignment: .top)
        }
    }

    private func title(_ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(facts.next.map { "Play \(app.championName($0.id)) next" } ?? "Waiting for players")
                .font(AppTheme.title(size)).foregroundStyle(AppTheme.inkPrimary).lineLimit(isWide ? 2 : 1).minimumScaleFactor(0.55)
            Text(facts.next.map { next in next.games == 0 ? "\(next.reason)." : "\(next.reason), \(next.record.replacingOccurrences(of: " of ", with: " wins in "))\(next.pentas > 0 ? ", \(next.pentaLine ?? "")" : "")." } ?? "Your champions line up here after the first match.")
                .font(AppTheme.font(16.5)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2)
        }
        .modifier(StaggerIn(progress: risen, order: 0, offset: CGSize(width: -40, height: 0)))
    }

    @ViewBuilder private func result(_ size: CGFloat) -> some View {
        if let last = facts.last {
            VStack(alignment: .leading, spacing: 9) {
                HubLink(champion: last.game.championId) {
                    HStack(alignment: .center, spacing: 14) {
                        Text(last.result).font(AppTheme.title(last.game.placement > 0 ? size * 0.72 : size)).foregroundStyle(last.game.win ? AppTheme.win : AppTheme.loss).lineLimit(1).fixedSize()
                        VStack(alignment: .leading, spacing: 0) {
                            Text(last.score).font(AppTheme.title(size * 0.47)).lineLimit(1).fixedSize()
                            Text("\(app.championName(last.game.championId)), \(last.time)").font(AppTheme.font(15)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(AppTheme.inkPrimary)
                    }
                }
                HubDoor(target: .matches) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Last \(facts.recent.count) games: \(facts.recentWins) won, \(facts.recentLosses) lost").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkPrimary)
                        ResultBlocks(results: facts.recent.map(\.win), progress: risen).frame(height: 40)
                    }
                }
            }
            .modifier(StaggerIn(progress: risen, order: 0.2, offset: CGSize(width: 0, height: -20)))
        }
    }

    private var rewards: some View {
        HubDoor(target: .augments) {
            VStack(alignment: .leading, spacing: 7) {
                Text(facts.rewardsTitle).font(AppTheme.font(14.5)).foregroundStyle(AppTheme.inkPrimary)
                if facts.rewards.isEmpty { Text("Not enough games yet").font(AppTheme.font(15)).foregroundStyle(AppTheme.inkSecondary) }
                ForEach(facts.rewards) { reward in
                    HStack(spacing: 10) {
                        HubRewardIcon(reward: reward, size: 28)
                        Text(reward.name).font(AppTheme.font(15.5)).lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        Text(reward.value).font(AppTheme.font(16.5, .semibold)).fixedSize()
                    }
                    .foregroundStyle(AppTheme.inkPrimary)
                }
            }
        }
        .modifier(StaggerIn(progress: risen, order: 0.35, offset: CGSize(width: 40, height: 0)))
    }

    // MARK: Seats

    private struct Seat: Identifiable { let id: Int; let rate: Double; let pick: HubFacts.Pick; let isNext: Bool }

    private func lineUp(_ width: CGFloat) -> [Seat] {
        let count = max(4, min(9, Int(width / 152)))
        var picks = Array(facts.seats.prefix(9))
        if picks.isEmpty { picks = Array(facts.picks.prefix(count)) }
        if let next = facts.next, !picks.contains(where: { $0.id == next.id }) { picks.append(next) }
        var seats = picks.map { Seat(id: $0.id, rate: $0.games > 0 ? $0.winRate : 50, pick: $0, isNext: $0.id == facts.next?.id) }
        // The next pick always keeps a seat; the least played of the others stand up first.
        while seats.count > count, let out = seats.indices.filter({ !seats[$0].isNext }).min(by: { seats[$0].pick.games < seats[$1].pick.games }) { seats.remove(at: out) }
        return seats.sorted { $0.rate > $1.rate }
    }

    private var seats: some View {
        GeometryReader { geo in
            let seats = lineUp(geo.size.width), gap: CGFloat = 3, units = CGFloat(seats.count) + 0.85, w = max(40, (geo.size.width - gap * CGFloat(max(0, seats.count - 1))) / max(1, units))
            let low = min(40, seats.map(\.rate).min() ?? 40), high = max(60, seats.map(\.rate).max() ?? 60), top = geo.size.height - (isWide ? 58 : 50)
            let level: (Double) -> CGFloat = { top * (0.36 + 0.64 * CGFloat(($0 - low) / (high - low))) }
            ZStack(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(Array(seats.enumerated()), id: \.element.id) { i, seat in
                        HubLink(champion: seat.id) { column(seat) }
                            .frame(width: seat.isNext ? w * 1.85 : w)
                            .modifier(RisingSeat(progress: risen, order: CGFloat(i) / CGFloat(max(1, seats.count)), height: level(seat.rate)))
                    }
                }
                if !seats.isEmpty {
                    HalfLine(isLabelBelow: (seats.last?.rate ?? 0) >= 50).offset(y: -level(50))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomLeading)
        }
    }

    private func column(_ seat: Seat) -> some View {
        let color = seat.pick.games == 0 ? RosterCraft.gold : (seat.rate >= 50 ? AppTheme.win : AppTheme.loss)
        return SkinArt(champion: app.staticData.championsById[seat.id], framing: seat.isNext ? .bust : .body)
            .overlay { LinearGradient(stops: [.init(color: .clear, location: 0.55), .init(color: RosterCraft.navy.opacity(0.88), location: 1)], startPoint: .top, endPoint: .bottom) }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(app.championName(seat.id)).font(AppTheme.title(seat.isNext ? 32 : 18)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(seat.pick.games == 0 ? "No games yet" : (seat.isNext && seat.pick.pentas > 0 ? "\(seat.pick.games) games, \(seat.pick.pentaLine ?? "")" : "\(seat.pick.games) games")).font(AppTheme.font(13.5)).lineLimit(1)
                }
                .foregroundStyle(Color(hex: 0xFBF7EC))
                .padding(.horizontal, 11)
                .padding(.bottom, 9)
            }
            .overlay(alignment: .top) { Rectangle().fill(color).frame(height: seat.isNext ? 6 : 4) }
            .overlay(alignment: .topLeading) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(seat.pick.games == 0 ? "New" : String(format: "%.1f", seat.rate)).font(AppTheme.title(seat.isNext ? 46 : 28))
                    if seat.pick.games > 0 { Text("%").font(AppTheme.title(seat.isNext ? 25 : 17)) }
                }
                .foregroundStyle(color)
                .fixedSize()
                .padding(.leading, 8)
                .alignmentGuide(.top) { $0[.bottom] - 2 }
            }
    }

    // MARK: Loading bar

    private var loadingBar: some View {
        HubDoor(target: .rank) {
            LoadingBar(share: (facts.standing?.fraction ?? 0) * Double(risen), leading: facts.standing.map { "\($0.name), \($0.points)" } ?? "No rank yet", tip: isWide ? "Tip: \(facts.advice.prefix(1).lowercased() + facts.advice.dropFirst())." : nil, trailing: facts.standing?.next ?? "")
        }
    }
}

/// Half of all games: whoever stands above the line wins more than they lose.
struct HalfLine: View {
    /// The last column ends just above the line, so the label goes below it.
    var isLabelBelow = false
    var body: some View {
        ZStack(alignment: .trailing) {
            DashLine().stroke(Color(hex: 0xFBF7EC, alpha: 0.6), style: StrokeStyle(lineWidth: 1.6, dash: [5, 4])).frame(height: 1.6)
            Text("50%").font(AppTheme.font(13, .semibold)).foregroundStyle(Color(hex: 0xFBF7EC)).padding(.horizontal, 6).background(RosterCraft.navy.opacity(0.8)).padding(.trailing, 4)
                .frame(height: 0, alignment: isLabelBelow ? .top : .bottom)
                .offset(y: isLabelBelow ? 3 : -3)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The bar at the foot of the loading screen. Lettering is dark where it is gold and light where it is not; the tip keeps to the longer part.
struct LoadingBar: View {
    let share: Double
    let leading: String
    var tip: String?
    let trailing: String

    var body: some View {
        GeometryReader { geo in
            let share = CGFloat(min(max(share, 0), 1)), width = geo.size.width
            ZStack(alignment: .leading) {
                RosterCraft.navy
                RosterCraft.gold.frame(width: width * share)
                words(Color(hex: 0xFBF7EC), width, share)
                words(RosterCraft.navy, width, share).mask(alignment: .leading) { Rectangle().frame(width: width * share) }
            }
        }
        .frame(height: 29)
        .accessibilityElement()
        .accessibilityLabel([leading, tip ?? "", trailing].filter { !$0.isEmpty }.joined(separator: ". "))
    }

    private func words(_ ink: Color, _ width: CGFloat, _ share: CGFloat) -> some View {
        ZStack {
            HStack {
                Text(leading)
                Spacer()
                Text(trailing)
            }
            .padding(.horizontal, 24)
            if let tip {
                // Right of the edge while there is room, else left of it.
                Text(tip).fixedSize().position(x: share < 0.55 ? width * share + (width * (1 - share) - 90) / 2 : width * share / 2 + 60, y: 14.5)
            }
        }
        .font(AppTheme.font(14.5, .semibold))
        .lineLimit(1)
        .foregroundStyle(ink)
        .frame(width: width, height: 29)
    }
}

private struct DashLine: Shape {
    func path(in r: CGRect) -> Path { SkinPath.line(CGPoint(x: r.minX, y: r.midY), CGPoint(x: r.maxX, y: r.midY)) }
}

/// A seat comes up from the floor to its height.
struct RisingSeat: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    let order: CGFloat
    let height: CGFloat
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let t = min(1, max(0, (progress - order * 0.5) / 0.5)), up = 1 - pow(1 - t, 3)
        content.frame(height: height).offset(y: height * (1 - up)).opacity(t > 0 ? 1 : 0)
    }
}

/// Newest first: up is won, down is lost.
struct ResultBlocks: View {
    let results: [Bool]
    var progress: CGFloat = 1

    var body: some View {
        let results = results
        ProgressCanvas(progress) { context, size, t in
            let step = min(size.width / CGFloat(max(results.count, 12)), 20), w = step * 0.70, h = size.height / 2 - 1.6
            for (i, won) in results.enumerated() {
                let grown = min(1, max(0, t * 2 - CGFloat(i) / CGFloat(max(1, results.count))))
                context.fill(Path(CGRect(x: CGFloat(i) * step, y: won ? size.height / 2 - 1.6 - h * grown : size.height / 2 + 1.6, width: w, height: h * grown)), won ? AppTheme.fill(AppTheme.win) : AppTheme.fill(AppTheme.loss))
            }
            context.fill(Path(CGRect(x: 0, y: size.height / 2 - 0.7, width: step * CGFloat(results.count) - (step - w), height: 1.4)), AppTheme.inkPrimary)
        }
    }
}

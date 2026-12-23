import SwiftUI

/// Everybody you could have, side by side, each as tall as your win rate. Yours is framed, the best one carries the button, and the bar at the foot is the time.
struct RosterSelect: View {
    let facts: SelectFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var risen: CGFloat = 1

    private var isWide: Bool { room.width >= HubStage.wideFrom }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, isWide ? 28 : 22).padding(.top, 12)
            seats.frame(maxHeight: .infinity)
            bar
        }
        .frame(height: max(isWide ? 610 : HubStage.lowest, room.height))
        .modifier(OpeningClock(progress: $risen, animation: .linear(duration: 0.95)))
    }

    // MARK: Header

    @ViewBuilder private var header: some View {
        let title = VStack(alignment: .leading, spacing: 6) {
            Text(facts.headline(app)).font(AppTheme.title(isWide ? min(54, room.width * 0.043) : 30)).lineLimit(isWide ? 2 : 1).minimumScaleFactor(0.6)
            Text(facts.sentences(app)).font(AppTheme.font(isWide ? 16 : 14.5)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(AppTheme.inkPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        let team = VStack(alignment: .leading, spacing: isWide ? 8 : 5) {
            Text(facts.team.isEmpty ? "Waiting for your team." : "\(facts.teamNames(app)) \(facts.team.count == 1 ? "is" : "are") with you.").font(AppTheme.font(15.5)).foregroundStyle(AppTheme.inkPrimary).lineLimit(isWide ? 2 : 1).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
            if facts.coverage != nil { TeamMeter(facts: facts, height: isWide ? 17 : 11) }
        }
        let clock = SelectCountdown(facts: facts) { reading, _, isUrgent in
            Text(reading).font(AppTheme.title(isWide ? 92 : 56)).monospacedDigit().foregroundStyle(isUrgent ? AppTheme.loss : AppTheme.inkPrimary).fixedSize().padding(.top, isWide ? -20 : -12)
        }
        if isWide {
            HStack(alignment: .top, spacing: 34) { title; team.frame(width: room.width * 0.25).padding(.top, 12); clock }.frame(height: 150, alignment: .top)
        } else {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: 20) { title; clock }
                team
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Seats

    private struct Seat: Identifiable { let option: SelectFacts.Option; let isHeld: Bool; let isLead: Bool; var id: Int { option.id } }

    private var lineUp: [Seat] {
        var seats = facts.options.map { Seat(option: $0, isHeld: false, isLead: $0.id == facts.best?.id) }
        if let held = facts.held { seats.append(Seat(option: held, isHeld: true, isLead: false)) }
        return seats.sorted { ($0.option.rate, $1.id) > ($1.option.rate, $0.id) }
    }

    private var seats: some View {
        GeometryReader { geo in
            let seats = lineUp, gap: CGFloat = 3
            let units: (Seat) -> CGFloat = { $0.isLead ? 2.1 : ($0.isHeld ? 1.4 : 1) }
            let w = (geo.size.width - gap * CGFloat(max(0, seats.count - 1))) / max(1, seats.map(units).reduce(0, +))
            let low = min(40, seats.map(\.option.rate).min() ?? 40), high = max(60, seats.map(\.option.rate).max() ?? 60), top = geo.size.height - (isWide ? 60 : 50)
            let level: (Double) -> CGFloat = { top * (0.36 + 0.64 * CGFloat(($0 - low) / (high - low))) }
            ZStack(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(Array(seats.enumerated()), id: \.element.id) { i, seat in
                        Group {
                            if seat.isHeld { HubLink(champion: seat.id) { column(seat, w * units(seat)) } } else { SelectButton(option: seat.option, canSwap: facts.canSwap) { column(seat, w * units(seat)) } }
                        }
                        .frame(width: w * units(seat))
                        .modifier(RisingSeat(progress: risen, order: CGFloat(i) / CGFloat(max(1, seats.count)), height: level(seat.option.rate)))
                        .transition(.move(edge: .bottom))
                    }
                }
                if !seats.isEmpty { HalfLine(isLabelBelow: (seats.last?.option.rate ?? 0) >= 50).offset(y: -level(50)) }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomLeading)
            .animation(AppSkin.roster.arrive, value: seats.map(\.id))
        }
    }

    private func column(_ seat: Seat, _ w: CGFloat) -> some View {
        let option = seat.option, color = option.pick.games == 0 ? RosterCraft.gold : (option.isStrong ? AppTheme.win : AppTheme.loss), paper = Color(hex: 0xFBF7EC)
        return SkinArt(champion: app.staticData.championsById[seat.id], framing: seat.isLead ? .bust : .body)
            .saturation(option.pick.games == 0 ? 0.25 : 1)
            .overlay { LinearGradient(stops: [.init(color: .clear, location: 0.5), .init(color: RosterCraft.navy.opacity(0.9), location: 1)], startPoint: .top, endPoint: .bottom) }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.championName(seat.id)).font(AppTheme.title(seat.isLead ? 33 : (seat.isHeld ? 24 : 17.5))).lineLimit(1).minimumScaleFactor(0.55)
                    Text(option.pick.games == 0 ? option.note.prefix(1).uppercased() + option.note.dropFirst() : (seat.isLead || seat.isHeld ? "\(option.pick.wins) of \(option.pick.games) won\(seat.isLead ? (w > 160 ? option.pick.pentaLine.map { ", \($0)" } ?? "" : "") : "")" : (w > 72 ? option.note : option.pick.games.formatted()))).font(AppTheme.font(13.5)).lineLimit(1).minimumScaleFactor(0.7)
                    if seat.isHeld { KeepButton(facts: facts, color: paper, isShort: w < 118) }
                    if seat.isLead {
                        let isBusy = app.swapInFlightChampionId != nil && facts.canSwap
                        ViewThatFits(in: .horizontal) {
                            Text(isBusy ? "Swapping" : facts.verb(app)).fixedSize()
                            Text(isBusy ? "…" : (facts.canSwap ? (option.isCard ? "Take" : "Swap") : "Open")).fixedSize()
                        }
                            .font(AppTheme.title(19)).foregroundStyle(RosterCraft.navy).lineLimit(1)
                            .padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: 42).background(RosterCraft.gold).padding(.top, 5)
                    }
                }
                .foregroundStyle(paper)
                .padding(.horizontal, seat.isLead ? 13 : 10)
                .padding(.bottom, seat.isLead ? 12 : 9)
            }
            .overlay(alignment: .topLeading) { if seat.isHeld { Text(facts.canSwap ? "You have" : "Your pick").font(AppTheme.font(15, .semibold)).foregroundStyle(paper).shadow(color: .black, radius: 3).padding(.leading, 13).padding(.top, 12) } }
            .overlay { if seat.isHeld || option.isCard { Rectangle().strokeBorder(seat.isHeld ? RosterCraft.gold : paper.opacity(0.85), lineWidth: seat.isHeld ? 4 : 2.5) } }
            .overlay(alignment: .top) { if !seat.isHeld { Rectangle().fill(color).frame(height: seat.isLead ? 6 : 4) } }
            .overlay(alignment: .topLeading) {
                let size: CGFloat = seat.isLead ? 48 : (w > 104 ? 30 : (w > 76 ? 23 : 17))
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(option.value.replacingOccurrences(of: "%", with: "")).font(AppTheme.title(size))
                    if option.value.hasSuffix("%") { Text("%").font(AppTheme.title(size * 0.56)) }
                }
                .foregroundStyle(option.pick.games == 0 ? AppTheme.inkPrimary : color)
                .fixedSize()
                .padding(.leading, 8)
                .alignmentGuide(.top) { $0[.bottom] - 2 }
            }
    }

    // MARK: Time

    private var bar: some View {
        SelectCountdown(facts: facts) { reading, share, _ in
            let seconds = reading.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
            LoadingBar(share: share, leading: reading == "Live" ? "Champ select" : (seconds == 1 ? "1 second left" : "\(seconds) seconds left"), tip: isWide ? "Tip: \(facts.advice.prefix(1).lowercased() + facts.advice.dropFirst())." : nil, trailing: isWide ? "" : "\(facts.advice).")
                .animation(.linear(duration: 0.3), value: share)
        }
    }
}

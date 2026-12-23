import InkEngine
import SwiftUI

/// The match that is running, in the world of a region: you stand where the next champion stands on the hub, the two teams are set out in front.
struct RealmLive: View {
    let facts: LiveFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    private var realm: Realm { AppTheme.skin.realm ?? .ionia }

    var body: some View {
        RealmScene(room: room) { world, plan in
            let w = plan.window.width - plan.insets.trailing, s = world.scale, top = plan.insets.top, isWide = plan.window.width >= HubStage.wideFrom, margin = world.type(40, least: 18), low = plan.window.height - plan.insets.bottom - 10
            let me = facts.you.flatMap { app.staticData.championsById[$0.id] }, wide = w * (isWide ? 0.64 : 0.66) - margin, head = isWide ? 128 * max(1, s) : 100, first = top + head, rowHeight = (low - first - 14) / 2
            let wished = FigureStand(FigureStore.shared.shape(me), face: CGPoint(x: w * 0.82, y: top + max(80, 170 * s)), size: 100 * s, low: 560 * s, high: 730 * s, within: w * 0.60...w * 1.03), hood = CGPoint(x: wished.body.midX, y: wished.body.minY)
            // Wide skirts and wings make room for the names of the two teams.
            let teams = CGRect(x: margin, y: first + 20, width: wide - 6, height: low - first - 20)
            let stand = FigureStand.first(clear: teams, [(1, 0), (1, 34), (0.93, 44), (0.86, 60), (0.86, 100), (0.78, 110), (0.70, 130)].map { (k: CGFloat, dx: CGFloat) in wished.scaled(k, around: hood).moved(dx * max(0.7, s), 0) })
            if realm == .freljord { LinearGradient(colors: [Color(hex: 0x0A1430, alpha: 0.66), Color(hex: 0x0A1430, alpha: 0)], startPoint: .leading, endPoint: .trailing).inBox(CGRect(x: 0, y: 0, width: w * 0.80, height: plan.window.height)).allowsHitTesting(false) }
            if let me {
                Cutout(champion: me, look: realm.look, stand: stand, inks: ThemeState.shared.mode.index, fade: 0.26).modifier(StaggerIn(progress: opened, order: 0, offset: CGSize(width: 80, height: 0)))
                FigureLink(champion: me.id, stand: stand)
            }
            headline(world, isWide).from(margin, top + (isWide ? 10 : 4), width: min(wide + 40, 700 * max(1, s)))
            row("Against you", facts.foes, isFoe: true, CGSize(width: wide, height: rowHeight), isWide).offset(x: margin, y: first)
            row("With you", facts.allies, isFoe: false, CGSize(width: wide, height: rowHeight), isWide).offset(x: margin, y: first + rowHeight + 12)
            you(world).from(w - 274 * max(0.8, s), low - world.type(104, least: 88), width: 258 * max(0.8, s), alignment: .topTrailing)
        }
        .modifier(OpeningClock(progress: $opened, animation: .easeOut(duration: 1.0)))
    }

    private func headline(_ world: RealmWorld, _ isWide: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(facts.headline(app)).font(AppTheme.title(world.type(33, least: 22))).lineLimit(1).minimumScaleFactor(0.55)
                Text(facts.sentences(app)).font(AppTheme.font(world.type(16, least: 13), .semibold)).lineLimit(isWide ? 3 : 3).minimumScaleFactor(0.8)
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .modifier(RealmReadable(realm: realm))
            Spacer(minLength: 0)
            Button("Refresh") { Task { await app.refreshLiveGameSession() } }.buttonStyle(EditorialOutlineButtonStyle()).help("Ask the client for the line-up again")
        }
    }

    private func row(_ title: String, _ seats: [LiveFacts.Seat], isFoe: Bool, _ size: CGSize, _ isWide: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(AppTheme.label(15.5)).foregroundStyle(AppTheme.inkPrimary).modifier(RealmReadable(realm: realm))
            if seats.isEmpty { Text(isFoe ? "Waiting for the line-up" : "Nobody else on your team yet").font(AppTheme.font(14)).foregroundStyle(AppTheme.inkPrimary).modifier(RealmReadable(realm: realm)) }
            HStack(alignment: .bottom, spacing: isWide ? 8 : 4) {
                ForEach(Array(seats.enumerated()), id: \.offset) { i, seat in
                    HubLink(champion: seat.id, tip: tip(seat, isFoe)) {
                        BenchPlace(champion: app.staticData.championsById[seat.id], name: app.championName(seat.id), value: isFoe ? seat.value : seat.note, note: isFoe ? seat.note : "", color: isFoe ? seat.color : AppTheme.inkPrimary, isLead: isFoe && seat.id == facts.threat?.id, isWarm: !isFoe, seed: i + (isFoe ? 0 : 7), isWide: isWide && size.height > 170)
                    }
                    .frame(maxWidth: 170)
                    .modifier(StaggerIn(progress: opened, order: (isFoe ? 0.2 : 0.5) + 0.4 * CGFloat(i) / 5, offset: CGSize(width: isFoe ? 90 : -90, height: 0)))
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .bottomLeading)
    }

    private func tip(_ seat: LiveFacts.Seat, _ isFoe: Bool) -> String {
        let name = app.championName(seat.id)
        return isFoe ? (seat.isKnown ? "\(name): you win \(seat.value) over \(seat.note)" : "\(name): never met") : "\(name): \(seat.note.lowercased())"
    }

    @ViewBuilder private func you(_ world: RealmWorld) -> some View {
        if let me = facts.you {
            let body = world.type(15.5, least: 12.5)
            VStack(alignment: .trailing, spacing: 0) {
                Text("You are playing").font(AppTheme.font(body, .semibold))
                Text(app.championName(me.id)).font(AppTheme.title(body * 1.8)).lineLimit(1).minimumScaleFactor(0.5)
                Text(me.isKnown ? "\(me.value) won over \(me.note)" : me.note).font(AppTheme.font(body, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .modifier(NameCard())
        }
    }
}

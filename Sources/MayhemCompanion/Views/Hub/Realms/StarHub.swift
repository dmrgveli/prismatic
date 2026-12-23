import SwiftUI

/// Two open pages of the diary. On the left a star for every game that was won, on the right whoever goes next, as a foil sticker.
struct StarHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    var body: some View {
        let words = HubWords(facts, app)
        RealmScene(room: room) { _, plan in
            let page = CGRect(x: 0, y: 0, width: plan.window.width - plan.insets.trailing, height: plan.window.height), spine = (page.width * 0.485).rounded(), k = min(1.2, max(0.62, min(page.width / 1108, page.height / 820))), top = plan.insets.top
            Spine().inBox(CGRect(x: spine - 60, y: 0, width: 120, height: page.height)).allowsHitTesting(false)
            leftPage(words, CGRect(x: 0, y: top, width: spine, height: page.height - top), k)
            rightPage(words, CGRect(x: spine, y: top, width: page.width - spine, height: page.height - top), k)
        }
        .modifier(OpeningClock(progress: $opened, animation: .easeOut(duration: 1.3)))
    }

    // MARK: Left: what was

    @ViewBuilder private func leftPage(_ words: HubWords, _ r: CGRect, _ k: CGFloat) -> some View {
        let m = 46 * k, w = r.width - m * 2, step = min(w / 6, (r.height * 0.46) / 4), side = step * 0.98, head = max(17, 25 * k), stars = r.minY + 52 * k, bottom = stars + step * 4 + 16 * k
        HStack(alignment: .firstTextBaseline) {
            Text(facts.recent.count >= 24 ? "Last 24 games" : (facts.recent.isEmpty ? "No games yet" : "My \(facts.recent.count == 1 ? "first game" : "last \(facts.recent.count) games")")).font(AppTheme.label(head))
                .background { Canvas { c, box in StarlightCraft.highlight(c, CGRect(x: 0, y: box.height * 0.44, width: box.width, height: box.height * 0.44), StarlightCraft.pink.opacity(0.40), seed: 5) }.padding(.horizontal, -5) }
            Spacer(minLength: 4)
            Text(facts.recentWins == 1 ? "1 star!" : "\(facts.recentWins) stars!").font(AppTheme.label(head * 0.92)).foregroundStyle(AppTheme.accent)
        }
        .foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
        .from(m, r.minY + 8 * k, width: w)
        ForEach(0..<24, id: \.self) { i in
            let x = m + w / 6 * (CGFloat(i % 6) + 0.5), y = stars + step * (CGFloat(i / 6) + 0.5)
            Group {
                if facts.recent.indices.contains(i) {
                    let game = facts.recent[i]
                    GameButton(game: game) { isHovered in StarSticker(champion: app.staticData.championsById[game.championId], isWon: game.win, side: side, seed: i).scaleEffect(isHovered ? 1.18 : 1).animation(.spring(duration: 0.3, bounce: 0.6), value: isHovered) }
                } else { StarSticker(champion: nil, isWon: false, side: side, seed: i) }
            }
            .frame(width: side, height: side)
            .rotationEffect(.degrees([-6, 4, -3, 7, -5, 2, 5][i % 7]))
            .position(x: x, y: y)
            .modifier(StaggerIn(progress: opened, order: 0.7 * CGFloat(i) / 24, scale: 1.9, share: 0.22))
        }
        let low = r.maxY - max(74, 96 * k), high = low - bottom - 6
        if let last = facts.last, let champion = app.staticData.championsById[last.game.championId], high > 70 {
            let box = CGRect(x: m * 0.55, y: bottom, width: w * 0.58, height: high), stand = FigureStand(FigureStore.shared.shape(champion), face: CGPoint(x: box.midX, y: box.minY + high * 0.36), size: high * 0.24, low: high * 0.72, high: high * 0.98, within: box.minX...box.maxX), sat = stand.moved(0, box.maxY - stand.body.maxY)
            FigureLink(champion: champion.id, stand: sat)
            Cutout(champion: champion, look: .vinyl, stand: sat, fade: 0).shadow(color: Color(hex: 0x3A2F6E, alpha: 0.35), radius: 3, x: 1, y: 3).modifier(StaggerIn(progress: opened, order: 0.5, offset: CGSize(width: -40, height: 20), degrees: -8, scale: 1.15))
            Canvas { c, size in StarlightCraft.washi(c, CGRect(x: 8, y: 14, width: size.width - 16, height: size.height - 28), seed: 2, degrees: -22) }.frame(width: 96 * k, height: 52 * k).position(x: sat.body.minX + sat.body.width * 0.22, y: sat.body.minY + 8).allowsHitTesting(false)
            HubDoor(target: .matches) {
                VStack(alignment: .leading, spacing: 3 * k) {
                    RealmName(text: words.last, size: max(18, 27 * k), width: w * 0.40)
                    Text(words.result).foregroundStyle(last.game.win ? AppTheme.win : AppTheme.loss)
                    Text(last.score)
                    Text("\(last.damage.formatted()) damage")
                }
                .font(AppTheme.font(max(12.5, 16 * k))).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(AppTheme.inkPrimary)
            }
            .from(m + w * 0.60, bottom + high * 0.30, width: w * 0.40)
        }
        HubDoor(target: .rank) {
            VStack(alignment: .leading, spacing: 6 * k) {
                HStack(alignment: .firstTextBaseline, spacing: 10) { Text(words.rank).font(AppTheme.label(max(16, 23 * k))); Text(words.rankLine).font(AppTheme.font(max(12.5, 15.5 * k))) }.lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 5) {
                    SkinMeter(facts.standing?.fraction ?? 0, color: StarlightCraft.pink).frame(height: max(11, 15 * k))
                    Image(nsImage: NSImage(cgImage: RealmAssets.picture("star/gem.heic") ?? CGImage.blank, size: .zero)).resizable().frame(width: max(24, 36 * k), height: max(23, 34 * k)).rotationEffect(.degrees(12))
                }
            }
            .foregroundStyle(AppTheme.inkPrimary)
        }
        .from(m, low, width: w * 0.86)
        RealmSticker(name: "kiko", side: 84 * k).position(x: r.maxX - 62 * k, y: r.maxY - 60 * k).modifier(StaggerIn(progress: opened, order: 0.85, scale: 1.6))
    }

    // MARK: Right: what comes

    @ViewBuilder private func rightPage(_ words: HubWords, _ r: CGRect, _ k: CGFloat) -> some View {
        let next = facts.next.flatMap { app.staticData.championsById[$0.id] }, m = 30 * k, body = max(13, 17.5 * k)
        let size = RealmNameFit.size(words.next, 74 * k, r.width * 0.62), y = r.minY + 6 * k, notes = CGRect(x: r.minX, y: y + size * 1.56, width: m + 178 * k, height: 158 * k)
        // The sticker is stuck on as large as it can be without covering what is written beside it.
        let ways = stride(from: CGFloat(0.84), through: 0.52, by: -0.04).map { part -> FigureStand in
            let stand = FigureStand(FigureStore.shared.shape(next), face: .zero, size: 1, low: r.height * part, high: r.height * part, within: r.minX + 14 * k...r.maxX - 12 * k, over: 1), right = r.maxX - 14 * k
            return stand.moved(min(right - stand.body.maxX, r.minX + r.width * 0.66 - stand.body.midX), r.maxY - 78 * k - stand.body.maxY)
        }
        let figure = FigureStand.first(clear: notes, ways)
        if let next {
            Cutout(champion: next, look: .foil, stand: figure, fade: 0).shadow(color: Color(hex: 0x3A2F6E, alpha: 0.40), radius: 4, x: 2, y: 4).modifier(StaggerIn(progress: opened, order: 0.25, offset: CGSize(width: 50, height: 0), degrees: 7, scale: 1.12))
            FigureLink(champion: next.id, stand: figure)
        }
        HubLink(champion: facts.next?.id ?? 0) { BubbleName(text: words.next, size: size) }.fixedSize().rotationEffect(.degrees(-3)).offset(x: r.minX + m - size * 0.2, y: y).modifier(StaggerIn(progress: opened, order: 0.4, degrees: 10, scale: 1.4))
        VStack(alignment: .leading, spacing: 7 * k) {
            if let pick = facts.next {
                Text(pick.games == 0 ? "goes next, for the first time" : (pick.swapRank != nil ? "goes next, \(pick.reason.prefix(1).lowercased() + pick.reason.dropFirst())" : "goes next")).foregroundStyle(AppTheme.accent)
                if pick.games > 0 {
                    marked(pick.percent, StarlightCraft.star, max(24, 38 * k), 2)
                    Text("\(pick.wins) of \(pick.games) games won")
                }
                if pick.pentas > 0 { marked(pick.pentas == 1 ? "1 penta" : "\(pick.pentas) pentas", StarlightCraft.mint, body * 1.12, 4) }
            }
        }
        .font(AppTheme.font(body)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2)
        .shadow(color: .white, radius: 2).shadow(color: .white, radius: 3)
        .from(r.minX + m, notes.minY, width: max(150 * k, min((figure.reach(notes.minY, notes.maxY)?.lowerBound ?? r.maxX) - r.minX - m - 12, r.width * 0.42)))
        .modifier(StaggerIn(progress: opened, order: 0.55, offset: CGSize(width: -20, height: 0)))
        // What the sticker leaves free below.
        let noteWidth = max(150, 196 * k)
        RealmRewards(facts: facts, size: max(12, 14.5 * k), gap: 7 * k)
            .padding(EdgeInsets(top: 20 * k, leading: 13, bottom: 14 * k, trailing: 13))
            .frame(width: noteWidth)
            .background { Canvas { c, size in Self.sticky(c, CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 12)) }.padding(-12) }
            .rotationEffect(.degrees(-2))
            .frame(width: noteWidth, height: r.height, alignment: .bottomLeading)
            .offset(x: r.minX + 18 * k, y: r.minY - 20 * k)
            .modifier(StaggerIn(progress: opened, order: 0.65, offset: CGSize(width: 0, height: 60), degrees: -6))
        VStack(alignment: .leading, spacing: 1) { Text("Today: \(facts.todayGames)").font(AppTheme.label(body * 1.22)); Text(facts.todayGames == 0 ? facts.advice : "\(facts.todayWins) won, \(facts.todayLosses) lost. \(facts.advice)").font(AppTheme.font(body * 0.92)) }
            .foregroundStyle(AppTheme.inkPrimary).lineLimit(2)
            .frame(width: r.width - noteWidth - 100 * k, height: r.height, alignment: .bottomLeading)
            .offset(x: r.minX + 36 * k + noteWidth, y: r.minY - 16 * k)
        RealmSticker(name: facts.todayGames > 0 && facts.todayLosses > facts.todayWins ? "pig" : "saki", side: 74 * k).rotationEffect(.degrees(9)).position(x: r.maxX - 44 * k, y: r.maxY - 46 * k).modifier(StaggerIn(progress: opened, order: 0.9, scale: 1.6))
        Canvas { c, size in
            StarlightCraft.heart(c, CGPoint(x: size.width - 40 * k, y: 26 * k), 10 * k, color: StarlightCraft.pink)
            c.stroke(SkinPath.star(CGPoint(x: size.width - 74 * k, y: 52 * k), 11 * k, points: 5, waist: 0.5, turn: 12), StarlightCraft.orange, 2, join: .round)
            StarlightCraft.heart(c, CGPoint(x: size.width - 24 * k, y: size.height * 0.62), 8 * k, color: StarlightCraft.violet, isFilled: false)
        }
        .inBox(r).allowsHitTesting(false)
    }

    private func marked(_ text: String, _ color: Color, _ size: CGFloat, _ seed: Int) -> some View {
        Text(text).font(AppTheme.font(size, .bold)).lineLimit(1).fixedSize()
            .background { Canvas { c, box in StarlightCraft.highlight(c, CGRect(x: 0, y: box.height * 0.34, width: box.width, height: box.height * 0.46), color.opacity(0.62), seed: seed) }.padding(.horizontal, -6) }
    }

    /// A yellow note with lines and a torn lower edge, under a strip of tape.
    private static func sticky(_ c: GraphicsContext, _ r: CGRect) {
        var points = [r.at(0, 0), r.at(1, 0)], n = 14
        while n >= 0 { points.append(CGPoint(x: r.minX + r.width * CGFloat(n) / 14, y: r.maxY + (n % 2 == 0 ? 0 : -5))); n -= 1 }
        let path = SkinPath.polyline(points, closed: true)
        c.shadow(path, Color(hex: 0x3A2F6E, alpha: 0.32), blur: 4, x: 1, y: 3)
        c.fill(path, Color(hex: 0xFFF6CC))
        var y = r.minY + 40
        while y < r.maxY - 10 { c.stroke(SkinPath.line(CGPoint(x: r.minX + 8, y: y), CGPoint(x: r.maxX - 8, y: y)), Color(hex: 0x8EB6E8, alpha: 0.42), 0.9); y += 23 }
        StarlightCraft.washi(c, CGRect(x: r.midX - 40, y: r.minY - 8, width: 80, height: 17), seed: 7, degrees: 3)
    }
}

/// The spine of the open book: two pages bend into it, held by a thread.
private struct Spine: View {
    var body: some View {
        Canvas { c, size in
            let r = CGRect(origin: .zero, size: size), shade = Color(hex: 0x4A3F8A)
            c.fill(Path(r), with: .linearGradient(Gradient(stops: [.init(color: shade.opacity(0), location: 0), .init(color: shade.opacity(0.10), location: 0.34), .init(color: shade.opacity(0.42), location: 0.495), .init(color: shade.opacity(0.20), location: 0.51), .init(color: shade.opacity(0.06), location: 0.66), .init(color: shade.opacity(0), location: 1)]), startPoint: r.origin, endPoint: r.at(1, 0)))
            c.stroke(SkinPath.line(r.at(0.5, 0), r.at(0.5, 1)), StarlightCraft.pink, 2.4, dash: [15, 9])
        }
        .accessibilityHidden(true)
    }
}

/// A star from the guardians' brooch with a face in it, or its empty outline.
struct StarSticker: View {
    let champion: ChampionSummary?
    let isWon: Bool
    let side: CGFloat
    let seed: Int

    var body: some View {
        let side = side, seed = seed
        if isWon {
            ZStack {
                Canvas { c, size in
                    let o = CGPoint(x: size.width / 2, y: size.height * 0.53), star = SkinPath.star(o, side * 0.47, points: 5, waist: 0.52)
                    c.stroke(star.offsetBy(dx: 1, dy: side * 0.03), Color(hex: 0x3A2F6E, alpha: 0.28), side * 0.16, join: .round)
                    c.stroke(star, .white, side * 0.15, join: .round); c.fill(star, StarlightCraft.sweets[seed % 6])
                }
                CachedRemoteImage(url: champion?.iconURL) { Color.clear }.scaleEffect(1.1).frame(width: side * 0.86, height: side * 0.86).clipShape(StarFace()).offset(y: side * 0.03)
                RealmAssets.image("star/frame\(seed % 6 == 0 ? "" : "-\(seed % 6)").heic").resizable().interpolation(.high).frame(width: side * 0.94, height: side * 0.90)
            }
        } else {
            Canvas { c, size in
                let o = CGPoint(x: size.width / 2, y: size.height * 0.53)
                c.stroke(SkinPath.star(o, side * 0.42, points: 5, waist: 0.54), StarlightCraft.ink.opacity(0.42), 1.6, dash: [4, 4], cap: .round, join: .round)
            }
            .overlay { if champion != nil { CachedRemoteImage(url: champion?.iconURL) { Color.clear }.scaleEffect(1.1).frame(width: side * 0.80, height: side * 0.80).clipShape(StarFace()).saturation(0).opacity(0.17).offset(y: side * 0.03) } }
        }
    }

    private struct StarFace: Shape {
        func path(in r: CGRect) -> Path { SkinPath.star(r.center, r.width * 0.45, points: 5, waist: 0.55) }
    }
}

/// One of the familiars. It wiggles when the pointer is on it.
struct RealmSticker: View {
    let name: String
    let side: CGFloat
    @State private var isHovered = false

    var body: some View {
        RealmAssets.image("star/\(name).heic").resizable().interpolation(.high).frame(width: side, height: side)
            .shadow(color: Color(hex: 0x3A2F6E, alpha: 0.35), radius: 2, x: 1, y: 2)
            .rotationEffect(.degrees(isHovered ? 10 : 0)).scaleEffect(isHovered ? 1.14 : 1)
            .animation(.spring(duration: 0.4, bounce: 0.7), value: isHovered)
            .onHover { isHovered = $0 }
            .accessibilityHidden(true)
    }
}

extension CGImage {
    /// One clear pixel.
    static let blank: CGImage = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
}

import SwiftUI

/// A gig poster: the champion as the headliner, everything else taped and scribbled around it.
struct MayhemPoster: View {
    let facts: PosterFacts

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                context.swash(CGRect(x: 116, y: 120, width: 850, height: 850), strokes: 13, MayhemCraft.yellow, seed: 8, slant: 0.07)
                context.splat(CGPoint(x: 975, y: 170), 92, MayhemCraft.yellow, count: 22, seed: 22)
                context.splat(CGPoint(x: 96, y: 900), 70, MayhemCraft.pink, count: 14, seed: 5)
            }
            SkinArt(champion: facts.hero?.champion, framing: .body)
                .frame(width: 700, height: 980)
                .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.05), .init(color: .black, location: 0.95), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing) }
                .offset(x: 190, y: 66)
            Canvas { context, _ in
                MayhemCraft.crown(context, CGPoint(x: 548, y: 118), 200, 14, MayhemCraft.pink, seed: 9, turn: -6)
                MayhemCraft.bolt(context, CGPoint(x: 74, y: 590), 58, MayhemCraft.cyan, seed: 4)
                MayhemCraft.arrow(context, [CGPoint(x: 206, y: 392), CGPoint(x: 268, y: 440), CGPoint(x: 330, y: 432)], 8, MayhemCraft.ink, head: 24, seed: 3)
            }
            left
            right
            name
            lower
            band.frame(width: 1080, height: 214).offset(y: 1316)
        }
        .foregroundStyle(MayhemCraft.ink)
    }

    private var left: some View {
        VStack(alignment: .leading, spacing: 8) {
            TapeLabel(text: facts.map, size: 34, color: MayhemCraft.ink, seed: 21).rotationEffect(.degrees(-4))
            TapeLabel(text: facts.dates, size: 24, color: MayhemCraft.pink, seed: 23).rotationEffect(.degrees(2)).padding(.leading, 26)
            Text("starring \(facts.hero?.name ?? "nobody yet")").font(AppTheme.title(37)).rotationEffect(.degrees(-5)).padding(.top, 176)
            Text("in \(PosterFacts.games(facts.hero?.games ?? 0))").font(AppTheme.title(28)).rotationEffect(.degrees(-5)).padding(.leading, 6)
        }
        .fixedSize()
        .offset(x: 26, y: 40)
    }

    private var right: some View {
        VStack(alignment: .trailing, spacing: 6) {
            Text(facts.percent).font(AppTheme.title(92)).rotationEffect(.degrees(4)).background { Canvas { context, size in MayhemCraft.loop(context, CGPoint(x: size.width / 2, y: size.height / 2), size.width * 0.54, size.height * 0.56, 7, MayhemCraft.cyan, turns: 2.1, seed: 12) }.padding(-34) }
            TapeLabel(text: "of \(PosterFacts.games(facts.games)) won", size: 26, color: MayhemCraft.ink, seed: 27).rotationEffect(.degrees(-2)).padding(.top, 30)
        }
        .fixedSize()
        .frame(width: 1040, alignment: .trailing)
        .offset(y: 384)
    }

    private var name: some View {
        VStack(spacing: -8) {
            Text(facts.name).font(AppTheme.title(218)).foregroundStyle(MayhemCraft.white).lineLimit(1).minimumScaleFactor(0.3)
                .shadow(color: MayhemCraft.ink, radius: 0, x: 7, y: 7).shadow(color: MayhemCraft.ink, radius: 0, x: -3, y: -3).shadow(color: MayhemCraft.ink, radius: 0, x: 3, y: -3).shadow(color: MayhemCraft.ink, radius: 0, x: -3, y: 3)
                .overlay(alignment: .bottom) { MarkerLine(color: MayhemCraft.pink, width: 17, seed: 2).frame(height: 40).offset(y: 6) }
            TapeLabel(text: facts.style.lowercased(), size: 45, color: MayhemCraft.yellow, seed: 31).offset(x: 36)
        }
        .frame(width: 1010)
        .rotationEffect(.degrees(-4))
        .position(x: 540, y: 884)
    }

    private var lower: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                Text(facts.mates.isEmpty ? "also on stage" : "with special guests").font(AppTheme.title(35)).background(alignment: .bottom) { MarkerLine(color: MayhemCraft.cyan, width: 7, seed: 6).frame(height: 18).offset(y: 9) }.fixedSize().padding(.bottom, 9)
                if facts.mates.isEmpty {
                    ForEach(Array(facts.faces.dropFirst().prefix(4).enumerated()), id: \.element.id) { i, face in guest(face.name, face.games, i) }
                } else {
                    ForEach(Array(facts.mates.prefix(4).enumerated()), id: \.element.id) { i, mate in guest(mate.name, mate.games, i) }
                }
            }
            .frame(width: 490, alignment: .leading)
            PlaystyleWheel(axes: facts.axes, labelSize: 20).frame(width: 500, height: 320).rotationEffect(.degrees(2))
        }
        .offset(x: 42, y: 1018)
    }

    private func guest(_ name: String, _ games: Int, _ i: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 13) {
            Text(name).font(AppTheme.title([44, 38, 33, 29][i])).lineLimit(1).minimumScaleFactor(0.5)
            Text(PosterFacts.games(games)).font(AppTheme.font(21)).foregroundStyle(MayhemCraft.ink.opacity(0.75)).fixedSize()
        }
        .rotationEffect(.degrees([-1.4, 0.8, -0.8, 1.2][i]), anchor: .leading)
    }

    private var band: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(Array(facts.deeds.enumerated()), id: \.element.id) { i, deed in
                HStack(spacing: 13) {
                    ChampionAvatarView(champion: deed.champion, size: 92, borderColor: [AppTheme.win, AppTheme.accent, AppTheme.win, AppTheme.accent][i]).rotationEffect(.degrees([-5, 4, -3, 5][i]))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(deed.value).font(AppTheme.title(deed.value.count > 5 ? 34 : 46)).foregroundStyle([MayhemCraft.cyan, MayhemCraft.yellow, MayhemCraft.cyan, MayhemCraft.yellow][i]).lineLimit(1).minimumScaleFactor(0.5)
                        Text(deed.title.lowercased()).font(AppTheme.font(20)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(MayhemCraft.white)
        .padding(.horizontal, 34)
        .frame(maxHeight: .infinity)
        .padding(.top, 16)
        .background { Canvas { context, size in MayhemCraft.tape(context, CGRect(x: -24, y: 22, width: size.width + 48, height: size.height + 40), MayhemCraft.ink, seed: 3) } }
    }
}

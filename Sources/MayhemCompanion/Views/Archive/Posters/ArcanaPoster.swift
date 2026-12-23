import SwiftUI

/// The card of the player, dealt over the four best games, with the star chart of the playstyle below.
struct ArcanaPoster: View {
    let facts: PosterFacts

    private static let card = CGRect(x: 248, y: 164, width: 584, height: 906)

    /// The trump that fits the way someone plays.
    private var trump: String {
        ["Snowball hunter": "XVII", "Glass cannon": "XVI", "Front line": "VIII", "Guardian": "V", "Careful fighter": "IX"][facts.style] ?? "0"
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 24) {
                Text(facts.map).frame(width: 236, alignment: .leading)
                Text(facts.name).font(AppTheme.title(74)).lineLimit(1).minimumScaleFactor(0.35).frame(maxWidth: .infinity)
                Text(facts.dates).frame(width: 236, alignment: .trailing)
            }
            .font(AppTheme.font(23))
            .foregroundStyle(ArcanaCraft.cream)
            .frame(width: 988, height: 80)
            .offset(x: 46, y: 10)
            Canvas { context, _ in ArcanaCraft.rays(context, Self.card, length: 76, step: 36, seed: 1) }
            ForEach(Array(facts.deeds.enumerated()), id: \.element.id) { i, deed in
                TarotCard(top: deed.value, name: deed.title, seed: 20 + i, letters: 1.5) { SkinArt(champion: deed.champion, framing: .bust) }
                    .frame(width: 222, height: 384)
                    .rotationEffect(.degrees([-7, 6, 5, -6][i]))
                    .position([CGPoint(x: 136, y: 376), CGPoint(x: 944, y: 376), CGPoint(x: 140, y: 822), CGPoint(x: 940, y: 822)][i])
            }
            TarotCard(top: trump, name: "The \(facts.style.prefix(1).lowercased() + facts.style.dropFirst())", seed: 4) { SkinArt(champion: facts.hero?.champion, framing: .body) }
                .frame(width: Self.card.width, height: Self.card.height)
                .offset(x: Self.card.minX, y: Self.card.minY)
            chart
        }
    }

    private var chart: some View {
        ZStack(alignment: .topLeading) {
            RingText(words: facts.axes.map(\.legend), role: .label, size: 18.5, color: ArcanaCraft.cream, reach: 0.89).frame(width: 376, height: 376).position(x: 540, y: 1334)
            PlaystyleWheel(axes: facts.axes, showsLabels: false).frame(width: 304, height: 304).position(x: 540, y: 1334)
            VStack(alignment: .leading, spacing: 5) {
                Text(facts.percent).font(AppTheme.title(74)).foregroundStyle(ArcanaCraft.gold).fixedSize()
                Text("of \(PosterFacts.games(facts.games)) came up the right way").font(AppTheme.font(22)).fixedSize(horizontal: false, vertical: true)
                TarotStars(share: facts.rate / 100).frame(width: 260, height: 26).padding(.top, 6)
                Text(facts.line).font(AppTheme.font(20)).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            }
            .frame(width: 266, alignment: .leading)
            .frame(height: 330, alignment: .center)
            .offset(x: 58, y: 1169)
            VStack(alignment: .leading, spacing: 9) {
                Text(facts.mates.isEmpty ? "The cards you know best" : "At the table with you").font(AppTheme.label(24)).foregroundStyle(ArcanaCraft.gold).fixedSize()
                if facts.mates.isEmpty {
                    ForEach(facts.faces.prefix(4)) { row($0.name, $0.games) }
                } else {
                    ForEach(facts.mates.prefix(4)) { row($0.name, $0.games) }
                    Text("\(facts.hero?.name ?? "") came up most, \(PosterFacts.games(facts.hero?.games ?? 0)).").font(AppTheme.font(19)).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                }
            }
            .frame(width: 262, alignment: .leading)
            .frame(height: 330, alignment: .center)
            .offset(x: 768, y: 1169)
        }
        .foregroundStyle(ArcanaCraft.cream)
    }

    private func row(_ name: String, _ games: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(name).font(AppTheme.title(22)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Text(games.formatted()).font(AppTheme.font(21)).fixedSize()
        }
    }
}

import SwiftUI

/// The bill for one's own head: engraving, price, deeds, disguises and accomplices.
struct BountyPoster: View {
    let facts: PosterFacts

    var body: some View {
        ZStack(alignment: .topLeading) {
            Bill(seed: 19, tears: [1: 58, 3: 44], nails: [CGPoint(x: 0.035, y: 0.022), CGPoint(x: 0.93, y: 0.024), CGPoint(x: 0.965, y: 0.978), CGPoint(x: 0.075, y: 0.972)], folds: true) {
                VStack(spacing: 0) {
                    PosterLine(text: "WANTED", height: 122)
                    PosterLine(text: "FOR \(facts.kills.formatted()) KILLS IN \(facts.games.formatted()) GAMES", role: .strong, height: 36, stretch: 1.6).padding(.top, 2)
                    SkinRule(.strong).padding(.vertical, 12)
                    HStack(spacing: 24) {
                        deeds.frame(width: 196)
                        BillPrint(champion: facts.hero?.champion).frame(height: 540)
                        disguises.frame(width: 172)
                    }
                    PosterLine(text: facts.name.uppercased(), height: 84).padding(.top, 20)
                    Text("\(facts.style). \(facts.line)").font(AppTheme.font(25)).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 4)
                    HStack(alignment: .center, spacing: 34) {
                        RingText(words: facts.axes.map(\.legend), role: .strong, size: 22, color: BountyCraft.ink, reach: 0.885, tracking: 1)
                            .overlay { PlaystyleWheel(axes: facts.axes, showsLabels: false).padding(37) }
                            .frame(width: 372, height: 372)
                        VStack(spacing: 10) {
                            HStack(spacing: 20) {
                                PosterLine(text: facts.percent, height: 74, color: BountyCraft.red)
                                VStack(spacing: 4) {
                                    PosterLine(text: "GAMES", role: .strong, height: 31, stretch: 2)
                                    PosterLine(text: "WON", role: .strong, height: 31, stretch: 3)
                                }
                                .frame(width: 128)
                            }
                            Canvas { context, size in BountyCraft.swell(context, CGRect(origin: .zero, size: size)) }.frame(height: 14)
                            accomplices
                        }
                    }
                    .padding(.top, 14)
                    Text("Seen in \(facts.map) between \(facts.dates.replacingOccurrences(of: " – ", with: " and ")).").font(AppTheme.font(20.5)).padding(.top, 8)
                }
                .padding(EdgeInsets(top: 56, leading: 62, bottom: 28, trailing: 62))
            }
            .frame(width: 980, height: 1444)
            .rotationEffect(.degrees(-0.5))
            .offset(x: 50, y: 42)
        }
    }

    private var deeds: some View {
        VStack(alignment: .leading, spacing: 0) {
            PosterLine(text: "DEEDS", role: .strong, height: 30, stretch: 1.6)
            SkinRule(.thin, color: BountyCraft.ink).padding(.top, 8)
            ForEach(facts.deeds) { deed in
                VStack(alignment: .leading, spacing: 1) {
                    PosterLine(text: deed.value, height: 34, color: deed.id == "damage" ? BountyCraft.red : BountyCraft.ink, stretch: 1.1, alignment: .leading)
                    Text(deed.title).font(AppTheme.label(23)).lineLimit(1)
                    Text("as \(deed.name)").font(AppTheme.font(19.5)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxHeight: .infinity)
                if deed.id != facts.deeds.last?.id { SkinRule(.thin, color: BountyCraft.ink.opacity(0.5)) }
            }
        }
        .frame(height: 540)
    }

    private var disguises: some View {
        VStack(spacing: 0) {
            PosterLine(text: "DISGUISES", role: .strong, height: 30, stretch: 1.6)
            SkinRule(.thin, color: BountyCraft.ink).padding(.top, 8)
            ForEach(facts.faces.dropFirst().prefix(4)) { face in
                VStack(spacing: 1) {
                    ChampionAvatarView(champion: face.champion, size: 70, borderColor: AppTheme.win)
                    Text(face.name).font(AppTheme.label(21)).lineLimit(1).minimumScaleFactor(0.7)
                    Text("\(PosterFacts.percent(face.rate)) won").font(AppTheme.font(18.5)).lineLimit(1)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(height: 540)
    }

    @ViewBuilder private var accomplices: some View {
        if facts.mates.isEmpty {
            Text("Works alone. \(facts.champions) disguises on record, \(facts.days) days at large.").font(AppTheme.font(23)).multilineTextAlignment(.center)
        } else {
            VStack(alignment: .leading, spacing: 5) {
                PosterLine(text: "KNOWN ACCOMPLICES", role: .strong, height: 25, stretch: 1.7)
                ForEach(facts.mates.prefix(4)) { mate in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(mate.name.count > 15 ? "\(mate.name.prefix(14))…" : mate.name).font(AppTheme.font(24)).fixedSize()
                        DotLeader()
                        Text(PosterFacts.games(mate.games)).font(AppTheme.font(22)).fixedSize()
                    }
                }
            }
        }
    }
}

/// Dots from a name to its number, as in a printed table.
private struct DotLeader: View {
    var body: some View {
        Canvas { context, size in
            context.stroke(SkinPath.line(CGPoint(x: 0, y: size.height - 1.4), CGPoint(x: size.width, y: size.height - 1.4)), BountyCraft.ink.opacity(0.7), 1.8, dash: [0.1, 6], cap: .round)
        }
        .frame(height: 6)
        .frame(maxWidth: .infinity)
    }
}

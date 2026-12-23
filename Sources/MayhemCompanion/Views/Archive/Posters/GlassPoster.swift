import SwiftUI

/// A cathedral window: the playstyle is the rose, the three champions played most stand below it, the best games are the panes at its foot.
struct GlassPoster: View {
    let facts: PosterFacts

    private static let arch = CGRect(x: 64, y: 40, width: 952, height: 1052), rose = CGPoint(x: 540, y: 322), reach: CGFloat = 226
    private static let lights = [CGRect(x: 399, y: 574, width: 282, height: 496), CGRect(x: 92, y: 424, width: 282, height: 646), CGRect(x: 706, y: 424, width: 282, height: 646)]

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in Self.wall(context) }
            RingText(words: facts.axes.map(\.legend), role: .strong, size: 18.5, color: GlassCraft.lead, reach: 0.895)
                .frame(width: Self.reach * 2, height: Self.reach * 2).position(Self.rose)
            PlaystyleWheel(axes: facts.axes, showsLabels: false).frame(width: 384, height: 384).position(Self.rose)
            ForEach(Array(facts.faces.prefix(3).enumerated()), id: \.element.id) { i, face in light(face, Self.lights[i], isFirst: i == 0) }
            foot.frame(width: 952).offset(x: 64, y: 1124)
        }
    }

    private static func wall(_ c: GraphicsContext) {
        let window = SkinPath.lancet(arch)
        GlassCraft.reveal(c, window, 3.4)
        c.fill(window, GlassCraft.night)
        c.texture(.glassField, in: window, bounds: arch, opacity: 0.95, seed: 3)
        c.rim(window, .black.opacity(0.6), width: 60, blur: 22)
        GlassWork.border(c, window, width: 12, first: .glassBlue, second: .glassRed)
        c.stroke(window, GlassCraft.lead, 7, join: .round)
        // Ribs of lead hold the blue field.
        for (a, b) in [(CGPoint(x: 540, y: 46), CGPoint(x: 540, y: 100)), (CGPoint(x: 166, y: 330), CGPoint(x: 318, y: 326)), (CGPoint(x: 914, y: 330), CGPoint(x: 762, y: 326)), (CGPoint(x: 386, y: 560), CGPoint(x: 386, y: 1086)), (CGPoint(x: 694, y: 560), CGPoint(x: 694, y: 1086))] {
            c.stroke(SkinPath.line(a, b), GlassCraft.stoneLight, 19)
            c.stroke(SkinPath.line(a, b), GlassCraft.stoneCut, 15)
            c.stroke(SkinPath.line(a, b), Color(hex: 0x3A342B), 11)
        }
        for x in [CGFloat(236), 844] {
            for (r, texture) in [(CGFloat(42), SkinTexture.glassRed), (17, .glassGold)] {
                let disc = SkinPath.circle(CGPoint(x: x, y: 330), r)
                if r > 20 { GlassCraft.reveal(c, disc, 1.3) }
                c.texture(texture, in: disc, bounds: disc.boundingRect)
                c.stroke(disc, GlassCraft.lead, 4.5)
            }
        }
        // The rose sits in a ring of pale glass that carries the lettering.
        let ring = SkinPath.circle(rose, reach)
        GlassCraft.reveal(c, ring, 2)
        c.fill(ring, Color(hex: 0xF0E2B8))
        c.texture(.glassPale, in: ring, bounds: CGRect(center: rose, radius: reach), opacity: 0.8, seed: 5)
        c.rim(ring, GlassCraft.patina.opacity(0.6), width: 26, blur: 8)
        c.stroke(ring, GlassCraft.lead, 5.5)
        for i in 0..<6 { c.stroke(SkinPath.line(.dial(rose, reach - 38, CGFloat(i) * 60 + 30), .dial(rose, reach, CGFloat(i) * 60 + 30)), GlassCraft.lead, 5) }
        for light in lights { GlassCraft.reveal(c, SkinPath.lancet(light), 2) }
    }

    private func light(_ face: PosterFacts.Face, _ r: CGRect, isFirst: Bool) -> some View {
        ZStack(alignment: .bottom) {
            LightWindow(champion: face.champion, isLit: false, isCard: false).padding(-5)
            Canvas { context, size in
                let path = SkinPath.lancet(CGRect(origin: .zero, size: size))
                GlassWork.border(context, path, width: 8, first: isFirst ? .glassGold : .glassRed, second: isFirst ? .glassRed : .glassBlue)
                context.stroke(path, GlassCraft.lead, 5.5, join: .round)
            }
            VStack(spacing: 0) {
                Text(face.name).font(AppTheme.title(35)).lineLimit(1).minimumScaleFactor(0.5)
                Text("\(PosterFacts.games(face.games)), \(PosterFacts.percent(face.rate)) won").font(AppTheme.font(17, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 88)
            .skinPlate(AppTheme.panel)
            .padding(.horizontal, 15)
            .padding(.bottom, 2)
        }
        .frame(width: r.width, height: r.height)
        .offset(x: r.minX, y: r.minY)
    }

    private var foot: some View {
        VStack(spacing: 20) {
            HStack(alignment: .center, spacing: 26) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(facts.name).font(AppTheme.title(76)).lineLimit(1).minimumScaleFactor(0.4)
                    Text(facts.style).font(AppTheme.font(23, .semibold))
                    Text(facts.line).font(AppTheme.font(20.5)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: -2) {
                    Text(facts.percent).font(AppTheme.title(66)).foregroundStyle(facts.rate >= 50 ? AppTheme.win : AppTheme.loss)
                    Text("of \(PosterFacts.games(facts.games)) won").font(AppTheme.font(19, .semibold))
                }
                .fixedSize()
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .padding(EdgeInsets(top: 12, leading: 32, bottom: 16, trailing: 32))
            .frame(height: 186)
            .skinPlate(AppTheme.panel)
            HStack(spacing: 20) {
                ForEach(facts.deeds) { deed in
                    HStack(spacing: 13) {
                        ChampionAvatarView(champion: deed.champion, size: 62)
                        VStack(alignment: .leading, spacing: -1) {
                            Text(deed.value).font(AppTheme.title(33)).lineLimit(1).minimumScaleFactor(0.5)
                            Text(deed.title).font(AppTheme.font(16)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    .foregroundStyle(AppTheme.inkPrimary)
                    .padding(.horizontal, 13)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .skinPlate(AppTheme.surface)
                }
            }
            .frame(height: 106)
            HStack(alignment: .firstTextBaseline, spacing: 30) {
                Text("\(facts.map), \(facts.dates)").fixedSize()
                if !facts.mates.isEmpty { Text("Given with \(facts.mates.prefix(3).map(\.name).formatted(.list(type: .and)))").lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .trailing) }
            }
            .font(AppTheme.font(18.5))
            .foregroundStyle(Color(hex: 0xD9CBA6))
        }
    }
}

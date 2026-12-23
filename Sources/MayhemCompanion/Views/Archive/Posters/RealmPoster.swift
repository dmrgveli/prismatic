import SwiftUI

/// The sheet about a player in the five regions: their champion large in the world of the region, four more beside it, the wheel, and two lists below.
struct RealmPoster: View {
    let facts: PosterFacts
    private var realm: Realm { AppTheme.skin.realm ?? .ionia }

    var body: some View {
        let shape = FigureStore.shared.shape(facts.hero?.champion), stand = FigureStand(shape, face: CGPoint(x: 470, y: 420), size: 150, low: 700, high: 960, within: -30...760)
        ZStack(alignment: .topLeading) {
            backdrop
            header.frame(width: 984, height: 176).offset(x: 48, y: 28)
            if realm == .isles {
                RealmFigure(champion: facts.hero?.champion, isLit: true, seed: 6, hasFoot: false) { _ in EmptyView() }.inBox(CGRect(x: 70, y: 232, width: 600, height: 730))
            } else if facts.hero != nil {
                Cutout(champion: facts.hero?.champion, look: realm.look, stand: stand, inks: ThemeState.shared.mode.index, fade: realm == .star ? 0 : 0.18)
            }
            veil
            caption.frame(width: 640, height: 200, alignment: .bottomLeading).offset(x: realm == .isles ? 100 : 48, y: realm == .isles ? 744 : 784)
            ForEach(Array(facts.faces.dropFirst().prefix(4).enumerated()), id: \.element.id) { i, face in
                RealmFigure(champion: face.champion, framing: .bust, seed: 21 + i) { _ in foot(face, 23) }.rotationEffect(.degrees(tilt(i))).inBox(CGRect(x: 716 + CGFloat(i % 2) * 164, y: 236 + CGFloat(i / 2) * 368, width: 152, height: 346))
            }
            plates
        }
        .frame(width: 1080, height: 1530, alignment: .topLeading)
        .clipped()
    }

    /// Who it is. On gold and on white paper the name gets paper of its own, because the figure behind it is dark.
    @ViewBuilder private var caption: some View {
        let name = facts.hero?.name ?? "", line = facts.hero.map { "\(PosterFacts.percent($0.rate)) won over \(PosterFacts.games($0.games))" } ?? ""
        switch realm {
        case .star:
            VStack(alignment: .leading, spacing: -8) {
                BubbleName(text: name, size: RealmNameFit.size(name, 104, 560)).offset(x: -14)
                Text(line).font(AppTheme.font(27, .semibold)).foregroundStyle(AppTheme.inkPrimary).modifier(NameCard())
            }
        default:
            let words = VStack(alignment: .leading, spacing: realm == .ionia ? -4 : 2) {
                Text(name).font(AppTheme.title(realm == .isles ? 96 : 76)).lineLimit(1).minimumScaleFactor(0.5)
                Text(line).font(AppTheme.font(27, .semibold))
            }
            .foregroundStyle(AppTheme.inkPrimary)
            if realm == .ionia { words.padding(.horizontal, 8).modifier(NameCard()) } else { words.modifier(RealmReadable(realm: realm)) }
        }
    }

    /// The world, higher than it is wide this time.
    @ViewBuilder private var backdrop: some View {
        switch realm {
        case .freljord, .ionia:
            if let path = realm.plate(ThemeState.shared.mode), let picture = RealmAssets.picture(path) {
                Image(decorative: picture, scale: 2).resizable().interpolation(.high).frame(width: 1762, height: 1101).offset(x: realm == .ionia ? -680 : -300, y: 0)
                Rectangle().fill(realm == .ionia ? AppTheme.canvas : Color(hex: 0x0A1226)).frame(width: 1080, height: 500).offset(y: 1090)
                LinearGradient(colors: [.clear, realm == .ionia ? AppTheme.canvas : Color(hex: 0x0A1226)], startPoint: .top, endPoint: .bottom).frame(width: 1080, height: 330).offset(y: 772)
                if realm == .freljord { Campfire(world: RealmWorld(CGSize(width: 1762, height: 1101), .freljord)).frame(width: 1762, height: 1101).offset(x: -300) }
            }
        case .piltover:
            Canvas { c, size in PiltoverCraft.rays(c, CGRect(x: 0, y: 0, width: size.width, height: 1060), sun: CGPoint(x: 0.44, y: 0.42)); c.fill(Path(CGRect(x: 0, y: 1050, width: size.width, height: 500)), PiltoverCraft.ink); c.stroke(Path(CGRect(origin: .zero, size: size).insetBy(dx: 7, dy: 7)), PiltoverCraft.cream, 14) }
        case .isles, .star: EmptyView()
        }
    }

    /// Where the figure meets what is written over it.
    @ViewBuilder private var veil: some View {
        switch realm {
        case .freljord: LinearGradient(colors: [Color(hex: 0x0A1226, alpha: 0), Color(hex: 0x0A1226, alpha: 0.85)], startPoint: .top, endPoint: .bottom).frame(width: 1080, height: 300).offset(y: 720)
        case .piltover: LinearGradient(colors: [PiltoverCraft.ink.opacity(0), PiltoverCraft.ink], startPoint: .top, endPoint: .bottom).frame(width: 1080, height: 300).offset(y: 760)
        case .ionia: if let flora = RealmAssets.picture("ionia/flora.heic") { Image(decorative: flora, scale: 2).resizable().frame(width: 720, height: 288).offset(x: 20, y: 726).opacity(0.0) }
        case .isles, .star: EmptyView()
        }
    }

    private func tilt(_ i: Int) -> Double { realm == .star ? [-3, 3, 2.5, -2.5][i] : (realm == .isles ? [-1.6, 1.4, 1.2, -1.2][i] : 0) }

    private func foot(_ face: PosterFacts.Face, _ size: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(face.name).font(AppTheme.title(size)).foregroundStyle(AppTheme.inkPrimary)
            Text(PosterFacts.percent(face.rate)).font(AppTheme.font(20, .semibold)).foregroundStyle(face.rate >= 50 ? AppTheme.win : AppTheme.loss)
            Text(PosterFacts.games(face.games)).font(AppTheme.font(16)).foregroundStyle(AppTheme.inkSecondary)
        }
        .lineLimit(1).minimumScaleFactor(0.45)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 28) {
            VStack(alignment: .leading, spacing: 2) {
                Text(facts.name).font(AppTheme.title(92)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.35)
                Text("\(facts.style). \(facts.line)").font(AppTheme.font(23, .semibold)).foregroundStyle(AppTheme.inkPrimary).lineLimit(2).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                Text(facts.percent).font(AppTheme.font(66, .bold)).foregroundStyle(realm == .piltover ? AppTheme.inkPrimary : AppTheme.accent)
                Text("of \(PosterFacts.games(facts.games)) won").font(AppTheme.font(22, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                Text("\(facts.map), \(facts.dates)").font(AppTheme.font(18, .semibold)).foregroundStyle(AppTheme.inkPrimary)
            }
            .fixedSize()
        }
        .environment(\.colorScheme, realm == .piltover ? .light : AppTheme.skin.groundScheme)
        .modifier(PosterInk(realm: realm))
    }

    private struct PosterInk: ViewModifier {
        let realm: Realm
        func body(content: Content) -> some View { if realm == .piltover { content } else { content.modifier(RealmReadable(realm: realm)) } }
    }

    private var plates: some View {
        ZStack(alignment: .topLeading) {
            PlaystyleWheel(axes: facts.axes, labelSize: 18).padding(.vertical, 26).skinPlate(AppTheme.panel).inBox(CGRect(x: 48, y: 1006, width: 520, height: 468))
            VStack(alignment: .leading, spacing: 0) {
                list("Best games") { ForEach(facts.deeds) { row($0.title, $0.value, $0.champion) } }
                SkinRule(.strong).padding(.vertical, 10)
                list(facts.mates.isEmpty ? "Most played" : "On your side") {
                    if facts.mates.isEmpty { ForEach(facts.faces.prefix(3)) { row($0.name, PosterFacts.games($0.games), $0.champion) } } else { ForEach(facts.mates.prefix(3)) { row($0.name, PosterFacts.games($0.games), nil) } }
                }
            }
            .padding(EdgeInsets(top: 26, leading: 28, bottom: 18, trailing: 28))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .skinPlate(AppTheme.panel).inBox(CGRect(x: 592, y: 1006, width: 440, height: 468))
        }
    }

    private func list<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) { SkinHeading(title, size: 23).padding(.bottom, 5); rows() }
    }

    private func row(_ name: String, _ value: String, _ champion: ChampionSummary?) -> some View {
        HStack(spacing: 12) {
            if let champion { ChampionAvatarView(champion: champion, size: 34) }
            Text(name).font(AppTheme.font(20)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 6)
            Text(value).font(AppTheme.font(21, .bold)).fixedSize()
        }
        .foregroundStyle(AppTheme.inkPrimary)
        .frame(height: 43)
    }
}

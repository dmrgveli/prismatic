import SwiftUI

/// A champion on a card of the region: a panel of the gold screen, a small poster, a cabinet print, a photo card with stickers, a framed board.
/// The words at the foot lie on the same material.
struct RealmFigure<Foot: View>: View {
    let champion: ChampionSummary?
    var framing: ArtFraming = .body
    /// The one to look at.
    var isLit = false
    /// A lost match, or somebody who fell.
    var isFaded = false
    /// Whose side it is, or how it went.
    var edge: Color?
    var seed = 1
    var hasFoot = true
    /// Gets the scale for its lettering.
    @ViewBuilder let foot: (CGFloat) -> Foot

    var body: some View {
        let realm = AppTheme.skin.realm ?? .ionia
        GeometryReader { geo in
            let k = min(1.3, max(0.42, geo.size.width / 230)), side: CGFloat = [Realm.ionia: 7, .piltover: 7, .isles: 10, .star: 8, .freljord: 9][realm]! * k
            VStack(spacing: 0) {
                Group {
                    if realm == .isles { SkinArt(champion: champion, framing: framing).overlay { if isFaded { Canvas { c, box in IslesCraft.scratches(c, CGRect(origin: .zero, size: box), seed: seed) } } } } else { RealmPortrait(champion: champion, framing: framing, realm: realm, isLost: isFaded) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: realm == .star ? 9 * k : 0, style: .continuous))
                .overlay { picture(realm, k) }
                if hasFoot {
                    foot(k).multilineTextAlignment(.center).padding(EdgeInsets(top: 7 * k, leading: 5 * k, bottom: 3 * k, trailing: 5 * k)).frame(maxWidth: .infinity)
                }
            }
            .padding(EdgeInsets(top: realm == .freljord ? 11 * k : side, leading: side, bottom: side * (realm == .isles ? 1.1 : 1), trailing: side))
            .frame(width: geo.size.width, height: geo.size.height)
            .background { sheet(realm, k) }
            .overlay { front(realm, k) }
        }
        .environment(\.colorScheme, realm == .freljord || realm == .piltover ? .dark : .light)
        .environment(\.skinDepth, 1)
    }

    /// Around the picture itself.
    private func picture(_ realm: Realm, _ k: CGFloat) -> some View {
        let edge = edge, isLit = isLit
        return Canvas { c, size in
            let r = CGRect(origin: .zero, size: size)
            switch realm {
            case .ionia:
                c.fill(Path(r), with: .linearGradient(Gradient(stops: [.init(color: .black.opacity(0.22), location: 0), .init(color: .clear, location: 0.14), .init(color: .white.opacity(0.08), location: 1)]), startPoint: r.origin, endPoint: r.at(1, 0)))
                c.stroke(Path(r), edge ?? (isLit ? IoniaCraft.seal : Color(hex: 0x1B0D09)), edge == nil && !isLit ? 1.4 : 3 * k)
            case .piltover: c.stroke(Path(r), edge ?? PiltoverCraft.cream, edge == nil ? 1.6 : 3.4 * k)
            case .isles: c.stroke(Path(r), edge ?? IslesCraft.sepia.opacity(0.7), edge == nil ? 0.9 : 2.6 * k)
            case .star: if let edge { c.stroke(Path(roundedRect: r.insetBy(dx: 1, dy: 1), cornerRadius: 8 * k, style: .continuous), edge, 3 * k) }
            case .freljord: c.stroke(Path(r), edge ?? FreljordCraft.char, edge == nil ? 1.6 : 3 * k)
            }
        }
        .allowsHitTesting(false)
    }

    private func sheet(_ realm: Realm, _ k: CGFloat) -> some View {
        let isLit = isLit, seed = seed
        return Canvas { c, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 16, dy: 16)
            switch realm {
            case .ionia:
                c.shadow(Path(r), Color(hex: 0x2A1604, alpha: 0.6), blur: 7, y: 5)
                c.fill(Path(r), Color(hex: 0x1B0D09)); c.fill(Path(r.insetBy(dx: 2, dy: 2)), IoniaCraft.paper)
                c.texture(.paper, in: Path(r.insetBy(dx: 2, dy: 2)), bounds: r, opacity: 0.4, seed: seed, mode: .multiply)
                c.stroke(Path(r.insetBy(dx: 1, dy: 1)), IoniaCraft.gold, 0.9)
            case .piltover:
                c.shadow(Path(r), .black.opacity(0.6), blur: 6, y: 5)
                c.fill(Path(r), PiltoverCraft.ink); c.stroke(Path(r.insetBy(dx: 1, dy: 1)), PiltoverCraft.cream, 2)
            case .isles:
                c.shadow(Path(r), .black.opacity(0.8), blur: 8, x: 1, y: 6)
                IslesCraft.sheet(c, Path(roundedRect: r, cornerRadius: 3 * k), r, seed: seed)
                c.stroke(Path(roundedRect: r.insetBy(dx: 3.5 * k, dy: 3.5 * k), cornerRadius: 2 * k), Color(hex: 0xB08A4A, alpha: 0.7), 0.9)
            case .star:
                let path = Path(roundedRect: r, cornerRadius: 14 * k, style: .continuous)
                c.shadow(path, Color(hex: 0x3A2F6E, alpha: 0.35), blur: 5, y: 4)
                c.fill(path, .white)
                if isLit { c.stroke(path, with: StarlightCraft.holo(r), lineWidth: 4) }
            case .freljord:
                let path = FreljordCraft.board(r, seed: seed)
                c.shadow(path, .black.opacity(0.65), blur: 8, y: 6)
                FreljordCraft.planks(c, path, r, board: 58 * k, seed: seed, calm: 0.18)
                c.rim(path, .black.opacity(0.5), width: 9, blur: 4)
                c.stroke(path, FreljordCraft.char, 1.6)
            }
        }
        .padding(-16)
        .allowsHitTesting(false)
    }

    private func front(_ realm: Realm, _ k: CGFloat) -> some View {
        let isLit = isLit, seed = seed
        return Canvas { c, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 26, dy: 26)
            switch realm {
            case .ionia:
                if isLit { let seal = CGRect(x: r.maxX - 33 * k, y: r.minY + 13 * k, width: 24 * k, height: 24 * k); c.fill(SkinPath.torn(seal, seed: 4, rough: 0.8, step: 6), IoniaCraft.seal); IoniaCraft.stamp(c, "ionia/emblem.png", seal.insetBy(dx: 3 * k, dy: 3 * k), IoniaCraft.ivory) }
            case .piltover: break
            case .isles: if isLit { IslesCraft.ring(c, r.insetBy(dx: -7, dy: -6), seed: seed, width: 2.6) }
            case .star:
                StarlightCraft.washi(c, CGRect(x: r.midX - 27 * k, y: r.minY - 9 * k, width: 54 * k, height: 17 * k), seed: seed, degrees: Double(seed % 9) - 4)
                if isLit { c.draw(RealmAssets.image("star/gem.heic"), in: CGRect(x: r.maxX - 26 * k, y: r.minY - 12 * k, width: 38 * k, height: 36 * k)) }
            case .freljord:
                if isLit { let p = r.at(0.5, 1); c.fill(Path(ellipseIn: CGRect(x: r.minX - 20, y: p.y - 22, width: r.width + 40, height: 44)), with: .radialGradient(Gradient(colors: [FreljordCraft.ember.opacity(0.45), .clear]), center: p, startRadius: 0, endRadius: r.width * 0.55)) }
                FreljordCraft.icicles(c, r, r.width > 150 ? [0.12, 0.84] : [0.84], size: 24 * max(0.8, k), seed: seed)
                FreljordCraft.snowCap(c, CGPoint(x: r.minX - 2, y: r.minY + 1), CGPoint(x: r.maxX + 2, y: r.minY + 1), 8 * max(0.7, k), seed: seed)
            }
        }
        .padding(-26)
        .allowsHitTesting(false)
    }
}

extension RealmFigure where Foot == EmptyView {
    init(champion: ChampionSummary?, framing: ArtFraming = .body, isLit: Bool = false, isFaded: Bool = false, edge: Color? = nil, seed: Int = 1) {
        self.init(champion: champion, framing: framing, isLit: isLit, isFaded: isFaded, edge: edge, seed: seed, hasFoot: false) { _ in EmptyView() }
    }
}

/// The same card with three lines of text, for lists of champions.
struct RealmCard: View {
    let champion: ChampionSummary?
    let top: String
    let name: String
    let note: String
    let color: Color
    let isLit: Bool
    let seed: Int

    /// Width over height.
    static func aspect(_ realm: Realm) -> CGFloat {
        switch realm {
        case .ionia: 0.60
        case .piltover: 0.64
        case .isles: 0.63
        case .star: 0.66
        case .freljord: 0.64
        }
    }

    var body: some View {
        RealmFigure(champion: champion, framing: .bust, isLit: isLit, seed: seed) { k in
            // Small cards keep letters one can read.
            let s = max(0.78, k * 1.32)
            VStack(spacing: 0) {
                Text(name).font(AppTheme.title((AppTheme.skin == .shadowIsles ? 22 : 18) * s)).foregroundStyle(AppTheme.inkPrimary)
                Text(top).font(AppTheme.font(15.5 * s, .semibold)).foregroundStyle(color)
                if !note.isEmpty { Text(note).font(AppTheme.font(12.5 * max(1, s))).foregroundStyle(AppTheme.inkSecondary) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        }
        .overlay { if champion == nil { Text("?").font(AppTheme.title(60)).foregroundStyle(AppTheme.inkMuted) } }
    }
}

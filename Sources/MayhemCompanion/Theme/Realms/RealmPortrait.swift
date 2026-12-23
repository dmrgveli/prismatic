import InkEngine
import SwiftUI

/// A champion in a frame, the way the region shows somebody: painted on gold leaf, under the northern lights, as a sticker on patterned paper,
/// or printed in front of the rays of the fair.
struct RealmPortrait: View {
    let champion: ChampionSummary?
    var framing: ArtFraming = .body
    let realm: Realm
    var isLost = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                RealmBackdrop(realm: realm, seed: champion?.id ?? 0, sun: CGPoint(x: 0.5, y: framing == .face ? 0.5 : 0.36), isLost: isLost)
                if champion != nil, w > 8, h > 8 { Cutout(champion: champion, look: look, stand: stand(w, h), inks: ThemeState.shared.mode.index, fade: 0) }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    private var look: FigureLook {
        switch realm {
        case .ionia: .pigment
        case .piltover: isLost ? .shade : .stencil
        case .star: .vinyl
        case .freljord: isLost ? .frozen : .fireside
        case .isles: .plain
        }
    }

    private func stand(_ w: CGFloat, _ h: CGFloat) -> FigureStand {
        let shape = FigureStore.shared.shape(champion), foot = realm == .star ? 0.94 : 1.02
        switch framing {
        case .face: return FigureStand(shape, face: CGPoint(x: w * 0.5, y: h * 0.52), size: min(w, h) * 0.52, low: h * 0.9, high: 9999)
        case .bust: return FigureStand(shape, face: CGPoint(x: w * 0.5, y: h * 0.36), size: h * 0.27, low: h * 0.86, high: h * 2.6)
        case .body, .scene:
            // As much of the figure as there is, standing on the lower edge.
            let stand = FigureStand(shape, face: CGPoint(x: w * 0.5, y: h * 0.27), size: h * 0.17, low: h * 0.76, high: max(h * 1.06, w * 0.9), within: -w * 0.16...w * 1.16)
            let short = h * foot - stand.body.maxY, standing = short > 0 || shape.outline.box.maxY < 700 ? stand.moved(0, max(short, -stand.face.minY + h * 0.06)) : stand
            // Where the body hangs to one side of the head, like that of Cho'Gath, the two share the frame.
            guard let trunk = standing.reach(h * 0.5, h * 0.95), min(w, trunk.upperBound) - max(0, trunk.lowerBound) < w * 0.45 else { return standing }
            let isRight = trunk.lowerBound > w - trunk.upperBound, wanted = isRight ? trunk.lowerBound - w * 0.34 : w * 0.66 - trunk.upperBound, room = isRight ? standing.face.minX - w * 0.03 : w * 0.97 - standing.face.maxX
            return standing.moved(max(0, min(wanted, room)) * (isRight ? -1 : 1), 0)
        }
    }
}

/// What a region puts behind a portrait.
struct RealmBackdrop: View {
    let realm: Realm
    var seed = 0
    var sun = CGPoint(x: 0.5, y: 0.4)
    var isLost = false

    var body: some View {
        let mode = ThemeState.shared.mode, seed = seed, sun = sun, isLost = isLost, realm = realm
        GeometryReader { geo in
            let size = geo.size
            switch realm {
            case .ionia:
                part("ionia/screen-\(["aram", "rift", "arena"][mode.index]).heic", CGRect(x: 0.53 + 0.10 * CGFloat(seed % 5) / 5, y: 0.22 + 0.2 * CGFloat(seed % 3) / 3, width: 0.34, height: 0.55), size)
                    .overlay { RadialGradient(colors: [.white.opacity(0.10), .clear, .black.opacity(0.22)], center: .init(x: 0.5, y: 0.35), startRadius: 0, endRadius: max(size.width, size.height) * 0.75) }
            case .freljord:
                part("freljord/plate-\(["aram", "rift", "arena"][mode.index]).heic", CGRect(x: 0.50 + 0.10 * CGFloat(seed % 4) / 4, y: 0.02, width: 0.40, height: 0.42), size)
                    .overlay { LinearGradient(colors: [.clear, isLost ? Color(hex: 0x0A1430, alpha: 0.6) : Color(hex: 0xE8772A, alpha: 0.34)], startPoint: .init(x: 0.7, y: 0.35), endPoint: .init(x: 0.1, y: 1)) }
            case .star:
                Canvas { c, size in StarlightCraft.wrapping(c, CGRect(origin: .zero, size: size), seed: seed, isPale: isLost) }
            case .piltover:
                Canvas { c, size in PiltoverCraft.rays(c, CGRect(origin: .zero, size: size), sun: sun, seed: seed, isLost: isLost) }
            case .isles: Color(hex: 0x14100E)
            }
        }
    }

    /// A piece of the world, filling the frame without being squeezed.
    @ViewBuilder private func part(_ path: String, _ share: CGRect, _ size: CGSize) -> some View {
        if let picture = RealmAssets.picture(path), size.width > 1, size.height > 1 {
            let k = max(size.width / (share.width * 1440), size.height / (share.height * 900))
            Image(decorative: picture, scale: 2).resizable().interpolation(.medium)
                .frame(width: 1440 * k, height: 900 * k)
                .offset(x: -share.minX * 1440 * k, y: -share.minY * 900 * k)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .clipped()
        }
    }
}

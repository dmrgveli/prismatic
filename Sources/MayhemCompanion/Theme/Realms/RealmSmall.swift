import InkEngine
import SwiftUI

/// A champion's face in a list. A lost match is cold, brown or in ink; a won one keeps its colours.
struct RealmAvatar: View {
    let champion: ChampionSummary?
    let size: CGFloat
    let edge: Color?
    let isLost: Bool
    let seed: Int
    let realm: Realm

    var body: some View {
        let line = max(1.3, size * 0.05), edge = edge, realm = realm, size = size
        ZStack {
            switch realm {
            case .ionia:
                Rectangle().fill(IoniaCraft.ivory)
                face(isLost ? .sumi : nil).clipped().padding(line * 0.9)
                Rectangle().strokeBorder(edge ?? IoniaCraft.ink.opacity(0.85), lineWidth: edge == nil ? line * 0.75 : line * 1.5)
            case .piltover:
                let gem = HexagonShape()
                gem.fill(PiltoverCraft.ink)
                face(isLost ? .frost : nil).clipShape(gem.inset(by: line * 0.7))
                gem.stroke(edge ?? PiltoverCraft.cream, lineWidth: line * 1.3)
                gem.inset(by: -line * 0.5).stroke(PiltoverCraft.ink, lineWidth: max(0.8, line * 0.6))
            case .isles:
                Rectangle().fill(Color(hex: 0xF3E8D0))
                face(nil).clipped().padding(line * 1.2)
                if isLost, size >= 17 { Canvas { c, box in IslesCraft.scratches(c, CGRect(origin: .zero, size: box).insetBy(dx: line * 1.6, dy: line * 1.6), seed: seed) } }
                if let edge, !isLost { Rectangle().strokeBorder(edge, lineWidth: line * 1.2) } else { Rectangle().strokeBorder(.black.opacity(0.35), lineWidth: 0.7) }
            case .star:
                let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                shape.fill(.white).shadow(color: Color(hex: 0x3A2F6E, alpha: 0.35), radius: 1, y: 0.8)
                face(nil).saturation(isLost ? 0.2 : 1).opacity(isLost ? 0.62 : 1).clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)).padding(max(1.5, size * 0.07))
                if let edge { shape.strokeBorder(edge, lineWidth: line * 1.2) }
            case .freljord:
                Circle().fill(FreljordCraft.char)
                face(isLost ? .frost : nil).clipShape(Circle()).padding(line * 0.8)
                Circle().strokeBorder(edge ?? Color(hex: 0xC79A4E), lineWidth: line * 1.3)
                Circle().stroke(FreljordCraft.char, lineWidth: max(0.8, line * 0.5))
            }
        }
    }

    @ViewBuilder private func face(_ drawn: InkTreatment?) -> some View {
        if champion == nil { Text("?").font(AppTheme.title(max(size * 0.42, 11))).foregroundStyle(realm == .piltover || realm == .freljord ? Color.white : AppTheme.inkMuted).frame(maxWidth: .infinity, maxHeight: .infinity) } else { SkinIconArt(url: champion?.iconURL, drawn: drawn) }
    }
}

/// Augments, items, runes and spells.
struct RealmBadge<Art: View>: View {
    let size: CGFloat
    let color: Color
    let isLineArt: Bool
    let realm: Realm
    let art: Art

    var body: some View {
        let size = size, color = color
        switch realm {
        case .ionia:
            TornShape(seed: 7, rough: max(0.5, size * 0.02), step: 6).fill(color)
            art.padding(size * (isLineArt ? 0.12 : 0.07))
            TornShape(seed: 7, rough: max(0.5, size * 0.02), step: 6).stroke(IoniaCraft.ink.opacity(0.7), lineWidth: max(0.8, size * 0.035))
        case .piltover:
            let gem = HexagonShape()
            gem.fill(PiltoverCraft.ink).offset(x: 1, y: 1)
            gem.fill(color)
            art.padding(size * (isLineArt ? 0.17 : 0.10)).clipShape(gem)
            gem.stroke(PiltoverCraft.ink, lineWidth: max(1.2, size * 0.05))
        case .isles:
            // A plate in its holder.
            RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0x15120F))
            RoundedRectangle(cornerRadius: 2).fill(RadialGradient(colors: [color.opacity(0.95), color.opacity(0.35)], center: .center, startRadius: 0, endRadius: size * 0.75)).padding(size * 0.06)
            art.padding(size * (isLineArt ? 0.14 : 0.09)).clipped()
            RoundedRectangle(cornerRadius: 2).strokeBorder(Color(hex: 0xB79A6A), lineWidth: max(1, size * 0.04))
        case .star:
            Circle().fill(.white).shadow(color: Color(hex: 0x3A2F6E, alpha: 0.35), radius: 1, y: 1)
            Circle().fill(color).padding(max(1.4, size * 0.06))
            Circle().fill(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center)).padding(max(1.4, size * 0.06))
            art.padding(size * (isLineArt ? 0.18 : 0.10)).clipShape(Circle())
        case .freljord:
            RoundedRectangle(cornerRadius: size * 0.12).fill(FreljordCraft.char)
            RoundedRectangle(cornerRadius: size * 0.09).fill(color).padding(max(1.2, size * 0.05))
            RoundedRectangle(cornerRadius: size * 0.09).fill(LinearGradient(colors: [.white.opacity(0.35), .clear, .black.opacity(0.25)], startPoint: .top, endPoint: .bottom)).padding(max(1.2, size * 0.05))
            art.padding(size * (isLineArt ? 0.14 : 0.08)).clipShape(RoundedRectangle(cornerRadius: size * 0.08))
        }
    }
}

/// A heading, the way somebody would write it there.
struct RealmHeading: View {
    let text: String
    let size: CGFloat
    let hasSign: Bool
    let realm: Realm

    var body: some View {
        let realm = realm, hasSign = hasSign
        Text(text)
            .font(realm == .freljord || realm == .piltover || realm == .isles ? AppTheme.title(size + (realm == .isles ? 4 : 1)) : AppTheme.label(size + 1))
            .foregroundStyle(AppTheme.inkPrimary)
            .padding(.trailing, hasSign ? 6 : 0)
            .background(alignment: .bottomLeading) {
                if hasSign {
                    switch realm {
                    // The marker goes over it, the pencil below it.
                    case .star: Canvas { c, box in StarlightCraft.highlight(c, CGRect(x: 0, y: box.height * 0.42, width: box.width, height: box.height * 0.46), StarlightCraft.sweets[abs(text.hashValue) % 6].opacity(0.42), seed: 3) }.padding(.horizontal, -5)
                    case .isles: Canvas { c, box in c.stroke(SkinPath.freehand(CGPoint(x: 0, y: box.height - 1.5), CGPoint(x: box.width * 0.96, y: box.height - 2.5), seed: 5, wobble: 0.8), IslesCraft.pencil.opacity(0.85), 1.5, cap: .round) }.padding(.bottom, -3)
                    case .ionia, .piltover, .freljord: EmptyView()
                    }
                }
            }
            .overlay(alignment: .leading) {
                if hasSign, realm == .ionia { Rectangle().fill(IoniaCraft.seal).frame(width: 5, height: size * 0.95).offset(x: -11) }
            }
            .padding(.leading, hasSign && realm == .ionia ? 11 : 0)
    }
}

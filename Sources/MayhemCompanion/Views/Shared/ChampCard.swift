import SwiftUI

// MARK: - Cards

/// A champion with three lines of text, in the form the skin gives its people: a window, a card, a poster, a portrait, a photocopy or a
/// column of the loading screen. `top` is the short line (a win rate, the name of a record), `name` the large one, `note` the small one.
struct ChampCard: View {
    let champion: ChampionSummary?
    let top: String
    let name: String
    var note = ""
    var color: Color = AppTheme.inkPrimary
    var isLit = false
    var seed = 1
    var action: (() -> Void)?
    @State private var isHovered = false

    /// Width over height, with the words.
    static var aspect: CGFloat {
        switch AppTheme.skin {
        case .stainedGlass: 0.60
        case .arcana: 0.555
        case .bountyBoard: 0.64
        case .inGame: 0.80
        case .mayhem: 0.645
        case .roster: 0.62
        default: AppTheme.skin.realm.map(RealmCard.aspect) ?? 0.62
        }
    }

    var body: some View {
        Group {
            if let action { Button(action: action) { face }.buttonStyle(PressStyle()) } else { face }
        }
        .aspectRatio(Self.aspect, contentMode: .fit)
        .skinHover(isHovered && action != nil)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(top)\(note.isEmpty ? "" : ", \(note)")")
        .accessibilityAddTraits(action == nil ? [] : .isButton)
    }

    private var tilt: Double { [-1.3, 0.9, -0.5, 1.4, -0.9, 0.6][abs(seed) % 6] }

    private var face: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            switch AppTheme.skin {
            case .stainedGlass:
                let k = w / 150
                VStack(spacing: 2) {
                    LightWindow(champion: champion, isLit: isLit, isCard: false, framing: .bust).padding(.bottom, 4 * k)
                    Text(name).font(AppTheme.title(18.5 * k)).foregroundStyle(isLit || isHovered ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.55)
                    Text(top).font(AppTheme.font(16 * k, .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
                    if !note.isEmpty { Text(note).font(AppTheme.font(13 * max(1, k))).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.65) }
                }
            case .arcana:
                let card = min(w * 0.94, (h - (note.isEmpty ? 0 : 22)) * 0.585)
                VStack(spacing: 5) {
                    TarotCard(top: top, name: name, seed: 60 + seed) { SkinArt(champion: champion, framing: .bust) }
                        .frame(width: card, height: card / 0.585)
                        .background { if isLit { Canvas { context, box in ArcanaCraft.rays(context, CGRect(origin: .zero, size: box).insetBy(dx: 14, dy: 14), length: 12, step: 15, seed: seed) }.padding(-15) } }
                        .rotationEffect(.degrees(tilt))
                    if !note.isEmpty { Text(note).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7) }
                }
                .frame(width: w, height: h)
            case .bountyBoard:
                let k = w / 176
                Bill(seed: 311 + seed * 7, stock: isLit ? .gold : [.cream, .grey, .cream, .blue, .cream][abs(seed) % 5], tears: seed % 2 == 0 ? [(seed / 2 + 1) % 4: 14 * k] : [:], nails: [CGPoint(x: 0.5, y: 0.045)]) {
                    VStack(alignment: .leading, spacing: 0) {
                        PosterLine(text: top.uppercased(), role: .strong, height: 13.5 * k, color: color == AppTheme.loss ? BountyCraft.red : BountyCraft.ink).padding(.bottom, 4 * k)
                        BillPrint(champion: champion)
                        PosterLine(text: name.uppercased(), height: 18 * k).padding(.top, 6 * k)
                        if !note.isEmpty { Text(note).font(AppTheme.font(14 * max(0.92, k))).lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth: .infinity, alignment: .center) }
                    }
                    .padding(EdgeInsets(top: 24 * k, leading: 14 * k, bottom: 9 * k, trailing: 13 * k))
                }
                .rotationEffect(.degrees(tilt * 0.8))
            case .inGame:
                let k = w / 150
                SkinArt(champion: champion, framing: .bust, isPlain: true)
                    .overlay { LinearGradient(stops: [.init(color: .clear, location: 0.42), .init(color: Color(hex: 0x05080A, alpha: 0.94), location: 0.92)], startPoint: .top, endPoint: .bottom) }
                    .overlay(alignment: .bottom) {
                        VStack(spacing: 1) {
                            Text(name).font(AppTheme.title(19 * k)).foregroundStyle(isLit || isHovered ? AppTheme.accent : Color(hex: 0xF0E6C8)).lineLimit(1).minimumScaleFactor(0.55)
                            Text(top).font(AppTheme.font(16 * k, .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
                            if !note.isEmpty { Text(note).font(AppTheme.font(13 * max(1, k * 0.95))).foregroundStyle(Color(hex: 0xB9B29C)).lineLimit(1).minimumScaleFactor(0.65) }
                        }
                        .hudOutline(0.5)
                        .padding(.horizontal, 9)
                        .padding(.bottom, 11)
                    }
                    .clipShape(CutShape(cut: 9))
                    .overlay {
                        let lit = isLit || isHovered
                        Canvas { context, box in
                            let r = CGRect(origin: .zero, size: box).insetBy(dx: 1.6, dy: 1.6), path = SkinPath.cut(r, 9)
                            context.stroke(path, HudCraft.key, 5.4)
                            context.stroke(path, with: HudCraft.bronze(r, lit: lit), lineWidth: lit ? 3.2 : 2.4)
                        }
                    }
                    .shadow(color: isLit ? Color(hex: 0xFFCF70, alpha: 0.4) : .black.opacity(0.5), radius: isLit ? 10 : 5, y: 3)
                    .environment(\.colorScheme, .dark)
            case .mayhem:
                let k = w / 160, swash = isLit ? MayhemCraft.yellow : (seed % 4 == 1 ? MayhemCraft.cyan : (seed % 4 == 3 ? MayhemCraft.pink : nil))
                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        if let swash { Canvas { context, box in context.swash(CGRect(origin: .zero, size: box).insetBy(dx: -30, dy: 6), strokes: 5, swash, seed: 400 + seed, slant: 0.05) } }
                        if champion == nil { Text("?").font(AppTheme.title(70)) } else { SkinArt(champion: champion, framing: .bust) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(TornShape(seed: 400 + seed, rough: 1.8, step: 9))
                    HStack(spacing: 0) {
                        TapeLabel(text: name, size: min(16.5 * k, w * 1.6 / CGFloat(max(7, name.count))), color: isLit ? MayhemCraft.yellow : MayhemCraft.ink, seed: 700 + seed)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 17 * k)
                    .offset(x: -11 * k, y: -5 * k)
                    VStack(alignment: .leading, spacing: -1) {
                        Text(top).font(AppTheme.font(18.5 * k, .semibold)).foregroundStyle(color)
                        if !note.isEmpty { Text(note).font(AppTheme.font(14 * k)).foregroundStyle(AppTheme.inkPrimary) }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(EdgeInsets(top: 0, leading: 4, bottom: 5 * k, trailing: 2))
                }
                .padding(7 * k)
                .background { Canvas { context, box in MayhemCraft.scrap(context, CGRect(origin: .zero, size: box).insetBy(dx: 14, dy: 14), seed: 400 + seed) }.padding(-14) }
                .overlay(alignment: .topTrailing) { if isLit { Canvas { context, box in MayhemCraft.crown(context, CGPoint(x: box.width / 2, y: box.height / 2), box.width * 0.66, 5, MayhemCraft.ink, seed: seed, turn: 12) }.frame(width: 60 * k, height: 48 * k).offset(x: 8, y: -20 * k) } }
                .rotationEffect(.degrees(tilt))
            case .roster:
                let k = w / 160
                SkinArt(champion: champion, framing: .body)
                    .overlay { LinearGradient(stops: [.init(color: RosterCraft.navy.opacity(0.35), location: 0), .init(color: .clear, location: 0.25), .init(color: .clear, location: 0.5), .init(color: RosterCraft.navy.opacity(0.94), location: 0.96)], startPoint: .top, endPoint: .bottom) }
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(name).font(AppTheme.title(20 * k)).lineLimit(1).minimumScaleFactor(0.55)
                            Text(top).font(AppTheme.font(16.5 * k, .semibold)).foregroundStyle(color == AppTheme.inkPrimary ? RosterCraft.gold : (color == AppTheme.win ? Color(hex: 0x8FC0FF) : (color == AppTheme.loss ? Color(hex: 0xFF9C8F) : RosterCraft.gold))).lineLimit(1).minimumScaleFactor(0.6)
                            if !note.isEmpty { Text(note).font(AppTheme.font(13.5 * max(1, k * 0.95))).lineLimit(1).minimumScaleFactor(0.65) }
                        }
                        .foregroundStyle(Color(hex: 0xFBF7EC))
                        .padding(EdgeInsets(top: 0, leading: 11, bottom: 10, trailing: 8))
                    }
                    .overlay(alignment: .top) { Rectangle().fill(isLit ? RosterCraft.gold : (color == AppTheme.loss ? AppTheme.loss : AppTheme.win)).frame(height: isLit ? 6 : 4) }
                    .overlay { if isLit || isHovered { Rectangle().strokeBorder(RosterCraft.gold, lineWidth: 3) } }
            default:
                RealmCard(champion: champion, top: top, name: name, note: note, color: color, isLit: isLit, seed: abs(seed))
                    .rotationEffect(.degrees(AppTheme.skin == .starGuardian || AppTheme.skin == .ionia ? tilt * 0.5 : 0))
            }
        }
    }
}

/// Cards side by side, as large as the page allows.
struct ChampWall<Content: View>: View {
    var width: CGFloat = 168
    @ViewBuilder let content: () -> Content

    var body: some View {
        let skin = AppTheme.skin, gap: CGFloat = skin == .roster ? 5 : (skin == .stainedGlass || skin == .inGame ? 16 : 18)
        WallLayout(width: width, gap: gap, drop: skin == .roster ? 5 : 22) { content() }
            .padding(.horizontal, skin == .mayhem || skin == .bountyBoard ? 5 : 0)
            .padding(.top, skin == .mayhem ? 12 : 4)
    }
}

// MARK: - The head of a page about one champion

/// A large picture of the champion with the title beside or on it.
struct HeroBanner<Content: View>: View {
    let champion: ChampionSummary?
    let title: String
    var height: CGFloat = 236
    @ViewBuilder let content: () -> Content
    @Environment(\.pageWidth) private var pageWidth
    @State private var seed = 3

    var body: some View {
        let skin = AppTheme.skin
        Group {
            switch skin {
            case .stainedGlass:
                HStack(spacing: 26) {
                    LightWindow(champion: champion, isLit: true, isCard: false).frame(width: height * 0.78)
                    words(46)
                    Spacer(minLength: 0)
                }
            case .arcana:
                HStack(spacing: 30) {
                    TarotCard(top: "✦", name: champion?.name ?? "", seed: 12) { SkinArt(champion: champion, framing: .bust) }
                        .frame(width: height * 0.585)
                        .rotationEffect(.degrees(-3))
                        .padding(.leading, 12)
                    words(46)
                    Spacer(minLength: 0)
                }
            case .bountyBoard:
                Bill(seed: 77, stock: .gold, tears: [1: 26, 3: 15], nails: [CGPoint(x: 0.03, y: 0.08), CGPoint(x: 0.97, y: 0.08)], folds: true) {
                    HStack(spacing: 22) {
                        BillPrint(champion: champion).frame(width: height * (pageWidth < 860 ? 0.74 : 0.92))
                        VStack(alignment: .leading, spacing: 9) {
                            PosterLine(text: title.uppercased(), height: 44, stretch: 1.25, alignment: .leading)
                            SkinRule(.strong)
                            content()
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                    .padding(EdgeInsets(top: 20, leading: 24, bottom: 18, trailing: 28))
                }
            case .inGame:
                words(46)
                    .hudOutline(0.5)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .background { SkinBannerGround(champion: champion, seed: seed) }
                    .environment(\.colorScheme, .dark)
            case .mayhem:
                HStack(spacing: 24) {
                    MayhemPhoto(champion: champion, seed: 52, swash: MayhemCraft.yellow)
                        .overlay { Canvas { context, box in MayhemCraft.crown(context, CGPoint(x: box.width * 0.5, y: 30), 70, 6, MayhemCraft.ink, seed: 9, turn: -7) }.padding(-24) }
                        .frame(width: height * 0.95)
                        .rotationEffect(.degrees(-2))
                        .padding(.leading, 8)
                    words(52)
                    Spacer(minLength: 0)
                }
                .padding(.top, 14)
            case .roster:
                words(48)
                    .foregroundStyle(Color(hex: 0xFBF7EC))
                    .padding(EdgeInsets(top: 22, leading: 26, bottom: 20, trailing: 26))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .background { SkinBannerGround(champion: champion, seed: seed) }
                    .environment(\.colorScheme, .dark)
            default:
                HStack(spacing: 30) {
                    RealmFigure(champion: champion, framing: .bust, isLit: true, seed: 4).frame(width: height * (skin == .ionia ? 0.68 : 0.78)).rotationEffect(.degrees(skin == .starGuardian ? -2.5 : 0)).padding(.leading, 8)
                    words(46)
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(height: height + (skin == .mayhem ? 14 : 0))
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(skin.reveal)
    }

    private func words(_ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(AppTheme.name(size, title)).foregroundStyle(AppTheme.skin == .inGame ? Color(hex: 0xFFE2A0) : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.45)
            content()
        }
    }
}

/// Fills its rows evenly with cards of one size, so that no row ends with two lonely cards.
struct WallLayout: Layout {
    var width: CGFloat
    var gap: CGFloat
    var drop: CGFloat

    private func plan(_ count: Int, _ room: CGFloat) -> (perRow: Int, item: CGFloat) {
        guard count > 0 else { return (1, width) }
        let fits = { (width: CGFloat) in max(1, Int((room + gap) / (width + gap))) }
        if count <= 7, fits(width * 0.8) >= count { return (count, min(width * 1.4, (room - gap * CGFloat(count - 1)) / CGFloat(count))) }
        let most = fits(width), rows = (count + most - 1) / most, perRow = (count + rows - 1) / rows
        return (perRow, min(width * 1.4, (room - gap * CGFloat(perRow - 1)) / CGFloat(perRow)))
    }

    private func frames(_ room: CGFloat, _ views: Subviews) -> (list: [CGRect], height: CGFloat) {
        let plan = plan(views.count, room)
        var list: [CGRect] = [], y: CGFloat = 0
        for start in stride(from: 0, to: views.count, by: plan.perRow) {
            let row = start..<min(views.count, start + plan.perRow), height = row.map { views[$0].sizeThatFits(ProposedViewSize(width: plan.item, height: nil)).height }.max() ?? 0
            for (column, _) in row.enumerated() { list.append(CGRect(x: CGFloat(column) * (plan.item + gap), y: y, width: plan.item, height: height)) }
            y += height + drop
        }
        return (list, max(0, y - drop))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let room = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? width * 3
        return CGSize(width: room, height: frames(room, subviews).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(bounds.width, subviews).list) { view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size)) }
    }
}

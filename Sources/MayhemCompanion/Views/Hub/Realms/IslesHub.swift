import InkEngine
import SwiftUI

/// A glass plate from the studio of a spirit photographer. The one who goes next has come to sit for it. Whoever played last is on it too.
struct IslesHub: View {
    let facts: HubFacts
    let room: CGSize
    @Environment(AppState.self) private var app
    @State private var opened: CGFloat = 1

    var body: some View {
        let words = HubWords(facts, app)
        RealmScene(room: room) { _, plan in
            let isWide = plan.isWide, top: CGFloat = 32, low = plan.window.height - plan.insets.bottom - (isWide ? 20 : 8), side: CGFloat = isWide ? 0 : min(300, plan.window.width * 0.34)
            let box = CGRect(x: isWide ? 22 : 16, y: top, width: plan.stage.width - (isWide ? 44 : 32) - (isWide ? 0 : side + 14), height: low - top)
            SpiritPlate(sitter: champion(facts.next?.id), spirit: champion(facts.last?.game.championId), size: box.size)
                .overlay { captions(words, box.size) }
                .modifier(DevelopIn(progress: opened))
                .inBox(box)
            if let next = facts.next { HubLink(champion: next.id) { Color.clear }.inBox(CGRect(x: box.minX + box.width * 0.42, y: box.minY + box.height * 0.10, width: box.width * 0.46, height: box.height * 0.58)) }
            if let last = facts.last { HubLink(champion: last.game.championId) { Color.clear }.inBox(CGRect(x: box.minX + box.width * 0.05, y: box.minY + box.height * 0.18, width: box.width * 0.34, height: box.height * 0.36)) }
            if !isWide { ContactSheet().inBox(CGRect(x: box.maxX + 14, y: top + 2, width: side, height: low - top - 4)).modifier(StaggerIn(progress: opened, order: 0.3, offset: CGSize(width: 60, height: 0))) }
        }
        .modifier(OpeningClock(progress: $opened, animation: .easeOut(duration: 1.7)))
    }

    private func champion(_ id: Int?) -> ChampionSummary? { id.flatMap { app.staticData.championsById[$0] } }

    /// Written on the plate in white ink.
    private func captions(_ words: HubWords, _ size: CGSize) -> some View {
        let k = min(1.15, max(0.66, size.width / 780)), body = max(14.5, 17.5 * k)
        return ZStack(alignment: .topLeading) {
            if let last = facts.last {
                HubDoor(target: .matches) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(words.last), who \(last.game.placement > 0 ? "came in \(last.result.replacingOccurrences(of: " place", with: ""))" : (last.game.win ? "won the last one" : "lost the last one"))")
                        Text("in \(last.time). \(last.score)")
                    }
                    .font(AppTheme.title(body * 1.16))
                }
                .rotationEffect(.degrees(-1.6), anchor: .topLeading)
                .offset(x: size.width * 0.055, y: size.height * 0.065)
            }
            VStack(alignment: .leading, spacing: 0) {
                HubLink(champion: facts.next?.id ?? 0) { RealmName(text: words.next, size: 92 * k, width: size.width * 0.60) }
                VStack(alignment: .leading, spacing: 1) {
                    if facts.next?.games ?? 0 > 0 { Text("sits for the next game.") }
                    ForEach(words.lines, id: \.self) { Text($0) }
                }
                .font(AppTheme.title(body * 1.16)).padding(.leading, 12 * k)
            }
            .rotationEffect(.degrees(-1.6), anchor: .bottomLeading)
            .frame(width: size.width * 0.80, height: size.height, alignment: .bottomLeading)
            .offset(x: size.width * 0.055, y: -size.height * 0.055)
        }
        .foregroundStyle(Color(hex: 0xF4F1E6))
        .shadow(color: .black.opacity(0.75), radius: 3, y: 1)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

/// The plate comes up out of the dark, first the brightest parts.
private struct DevelopIn: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View { content.brightness(Double(1 - progress) * -0.55).contrast(1 + Double(1 - progress) * 0.9).blur(radius: (1 - progress) * 9).opacity(Double(min(1, progress * 3))) }
}

/// The photograph itself, made in the press from the two champions. It is made again when the plate has got another shape and stands still.
struct SpiritPlate: View {
    let sitter: ChampionSummary?
    let spirit: ChampionSummary?
    let size: CGSize
    @State private var shown: NSImage?

    private struct Order: Hashable {
        let sitter: ChampionSummary?
        let spirit: ChampionSummary?
        /// Width over height in steps, so that a window that is being dragged does not ask for a hundred plates.
        let shape: Int
        let mode: Int
        var key: String { "spirit|\(sitter?.alias ?? "-")|\(spirit?.alias ?? "-")|\(shape)|\(mode)" }
    }

    /// Everything the kernel wants to know, for a plate 880 points wide.
    static func numbers(_ width: CGFloat, _ height: CGFloat, _ sitter: FigureShape, _ spirit: FigureShape) -> [Float] {
        let a = FigureStand(sitter, face: CGPoint(x: width * 0.605, y: height * 0.31), size: 122 * height / 836, low: height * 0.86, high: height * 1.22, within: width * 0.06...width * 1.04)
        let b = FigureStand(spirit, face: CGPoint(x: width * 0.29, y: height * 0.27), size: 195 * height / 836, low: height * 0.62, high: height * 1.05, within: -width * 0.16...width * 0.66)
        return [width, height, a.origin.x, a.origin.y, a.scale, sitter.face.x, sitter.face.y, b.origin.x, b.origin.y, b.scale, 0.74, width * 0.865, height * 0.905, height * 0.185, 2, 0.60, 0.48, 0.95].map(Float.init)
    }

    @Sendable private static func make(_ order: Order) async -> CGImage? {
        let width: CGFloat = 880, height = (width / (CGFloat(order.shape) / 20)).rounded()
        func cut(_ champion: ChampionSummary?) async -> (CGImage, CGImage, FigureShape)? {
            guard let champion, let url = champion.splashURL else { return nil }
            return await FigureStore.shared.cut(champion.alias, url, champion.iconURL)
        }
        let a = await cut(order.sitter), b = await cut(order.spirit)
        guard a != nil || order.sitter == nil else { return nil }
        let backdrop = RealmAssets.picture("isles/backdrop-\(["aram", "rift", "arena"][order.mode]).heic")
        return Press.shared.plate(
            sitter: a.map { ($0.0, $0.1) }, spirit: b.map { ($0.0, $0.1) }, backdrop: backdrop, lantern: RealmAssets.picture("isles/lantern.heic"),
            width: Int(width * 2), height: Int(height * 2), numbers: numbers(width, height, a?.2 ?? .unknown, b?.2 ?? .unknown)
        )
    }

    var body: some View {
        let shape = max(12, min(44, Int((size.width / max(1, size.height) * 20).rounded()))), order = Order(sitter: sitter, spirit: spirit, shape: shape, mode: ThemeState.shared.mode.index), key = order.key
        let image = FigureStore.shared.made(key) ?? shown
        let _ = image == nil ? ArtLedger.current?.note(key) { _ = await FigureStore.shared.make(key) { await Self.make(order) } } : nil
        ZStack {
            if let image { Image(nsImage: image).resizable().interpolation(.high).transition(.opacity) } else { Canvas { c, box in let r = CGRect(origin: .zero, size: box); IslesCraft.glass(c, Path(roundedRect: r, cornerRadius: 3), r, seed: 3, isStrong: true) } }
        }
        .shadow(color: .black.opacity(0.8), radius: 9, x: 2, y: 8)
        .task(id: key) {
            // A drag asks for many shapes. Only the last one is made.
            if shown != nil { try? await Task.sleep(for: .milliseconds(250)) }
            guard !Task.isCancelled, let made = await FigureStore.shared.make(key, { await Self.make(order) }), !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.6)) { shown = made }
        }
        .accessibilityHidden(true)
    }
}

import SwiftUI

/// How things move in each skin. The same action never feels the same twice across skins.
extension AppSkin {
    /// Pointer over, pointer pressed.
    var touch: Animation {
        switch self {
        case .stainedGlass: return .easeOut(duration: 0.28)
        case .arcana: return .spring(duration: 0.32, bounce: 0.4)
        case .bountyBoard: return .easeIn(duration: 0.07)
        case .inGame: return .linear(duration: 0.08)
        case .mayhem: return .spring(duration: 0.22, bounce: 0.6)
        case .roster: return .easeOut(duration: 0.18)
        case .ionia: return .easeInOut(duration: 0.30)
        case .piltover: return .snappy(duration: 0.12)
        case .shadowIsles: return .easeOut(duration: 0.36)
        case .starGuardian: return .spring(duration: 0.30, bounce: 0.55)
        case .freljord: return .spring(duration: 0.30, bounce: 0.45)
        }
    }

    /// A different tab, filter or row is chosen.
    var select: Animation {
        switch self {
        case .stainedGlass: return .easeInOut(duration: 0.34)
        case .arcana: return .spring(duration: 0.42, bounce: 0.28)
        case .bountyBoard: return .spring(duration: 0.24, bounce: 0.3)
        case .inGame: return .snappy(duration: 0.16)
        case .mayhem: return .spring(duration: 0.28, bounce: 0.55)
        case .roster: return .easeInOut(duration: 0.30)
        case .ionia: return .easeInOut(duration: 0.40)
        case .piltover: return .spring(duration: 0.26, bounce: 0.18)
        case .shadowIsles: return .easeInOut(duration: 0.44)
        case .starGuardian: return .spring(duration: 0.40, bounce: 0.45)
        case .freljord: return .spring(duration: 0.38, bounce: 0.34)
        }
    }

    /// Something opens, arrives or grows.
    var arrive: Animation {
        switch self {
        case .stainedGlass: return .easeOut(duration: 0.7)
        case .arcana: return .spring(duration: 0.6, bounce: 0.24)
        case .bountyBoard: return .spring(duration: 0.5, bounce: 0.45)
        case .inGame: return .easeOut(duration: 0.24)
        case .mayhem: return .spring(duration: 0.36, bounce: 0.5)
        case .roster: return .easeInOut(duration: 0.55)
        case .ionia: return .easeOut(duration: 0.75)
        case .piltover: return .spring(duration: 0.42, bounce: 0.12)
        case .shadowIsles: return .easeOut(duration: 0.85)
        case .starGuardian: return .spring(duration: 0.55, bounce: 0.42)
        case .freljord: return .spring(duration: 0.52, bounce: 0.30)
        }
    }

    /// How a part of the page appears when a filter or an expander shows it.
    var reveal: AnyTransition {
        switch self {
        case .stainedGlass:
            return .opacity.combined(with: .modifier(active: LightThrough(amount: 1), identity: LightThrough(amount: 0)))
        case .arcana:
            return .modifier(active: CardTurn(degrees: -84, anchor: .top), identity: CardTurn(degrees: 0, anchor: .top)).combined(with: .opacity)
        case .bountyBoard:
            return .asymmetric(
                insertion: .modifier(active: SwingIn(degrees: -7, lift: -22), identity: SwingIn(degrees: 0, lift: 0)).combined(with: .opacity),
                removal: .offset(y: 60).combined(with: .opacity)
            )
        case .inGame:
            return .opacity.combined(with: .scale(scale: 0.985, anchor: .top))
        case .mayhem:
            return .asymmetric(
                insertion: .scale(scale: 1.14).combined(with: .modifier(active: SwingIn(degrees: 5, lift: 0), identity: SwingIn(degrees: 0, lift: 0))).combined(with: .opacity),
                removal: .modifier(active: SwingIn(degrees: -9, lift: 40), identity: SwingIn(degrees: 0, lift: 0)).combined(with: .opacity)
            )
        case .roster:
            return .modifier(active: SlatReveal(progress: 0), identity: SlatReveal(progress: 1))
        case .ionia:
            return .modifier(active: Unfold(progress: 0), identity: Unfold(progress: 1)).combined(with: .opacity)
        case .piltover:
            return .modifier(active: Unroll(progress: 0, axis: .horizontal), identity: Unroll(progress: 1, axis: .horizontal))
        case .shadowIsles:
            return .modifier(active: Develop(amount: 1), identity: Develop(amount: 0))
        case .starGuardian:
            // Stuck on, a little crooked at first.
            return .scale(scale: 1.16).combined(with: .opacity).combined(with: .modifier(active: SwingIn(degrees: 5, lift: -8), identity: SwingIn(degrees: 0, lift: 0)))
        case .freljord:
            return .modifier(active: SwingIn(degrees: -2.5, lift: -40), identity: SwingIn(degrees: 0, lift: 0)).combined(with: .opacity)
        }
    }
}

// MARK: - Turning to another page

extension AppSkin {
    /// How long a page takes to give way to the next one.
    var turnTiming: Animation {
        switch self {
        case .stainedGlass: return .easeInOut(duration: 0.55)
        case .arcana: return .easeInOut(duration: 0.42)
        case .bountyBoard: return .easeIn(duration: 0.38)
        case .inGame: return .easeOut(duration: 0.36)
        case .mayhem: return .easeInOut(duration: 0.40)
        case .roster: return .easeInOut(duration: 0.52)
        case .ionia: return .easeInOut(duration: 0.62)
        case .piltover: return .easeInOut(duration: 0.46)
        case .shadowIsles: return .easeInOut(duration: 0.64)
        case .starGuardian: return .easeOut(duration: 0.50)
        case .freljord: return .easeInOut(duration: 0.50)
        }
    }

    /// The old page leaves the way its material would, the new one is uncovered. Its plates then arrive one by one.
    var turn: AnyTransition {
        switch self {
        case .stainedGlass:
            // The sun leaves one window and lights the next, lancet by lancet.
            return .asymmetric(
                insertion: .modifier(active: PageCover(kind: .lancets, progress: 0), identity: PageCover(kind: .lancets, progress: 1)).combined(with: .modifier(active: LightThrough(amount: 1), identity: LightThrough(amount: 0))),
                removal: .modifier(active: NightFalls(amount: 1), identity: NightFalls(amount: 0)).combined(with: .opacity)
            )
        case .arcana:
            // The spread is swept off the cloth, the next one is dealt.
            return .asymmetric(
                insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.12)),
                removal: .modifier(active: SweptAway(amount: 1), identity: SweptAway(amount: 0)).combined(with: .opacity)
            )
        case .bountyBoard:
            // Old bills drop, new ones are nailed up.
            return .asymmetric(
                insertion: .opacity.animation(.easeOut(duration: 0.16).delay(0.10)),
                removal: .modifier(active: DropsDown(amount: 1), identity: DropsDown(amount: 0)).combined(with: .opacity)
            )
        case .inGame:
            // A ward goes up and the fog lifts around it.
            return .asymmetric(
                insertion: .modifier(active: PageCover(kind: .vision, progress: 0), identity: PageCover(kind: .vision, progress: 1)),
                removal: .modifier(active: NightFalls(amount: 0.6), identity: NightFalls(amount: 0)).combined(with: .opacity)
            )
        case .mayhem:
            // Rolled over with a wide brush, band by band.
            return .asymmetric(
                insertion: .modifier(active: PageCover(kind: .bands, progress: 0), identity: PageCover(kind: .bands, progress: 1)),
                removal: .modifier(active: SwingIn(degrees: 7, lift: 260), identity: SwingIn(degrees: 0, lift: 0)).combined(with: .opacity)
            )
        case .roster:
            // Ten seats rise from the floor.
            return .asymmetric(
                insertion: .modifier(active: PageCover(kind: .slats, progress: 0), identity: PageCover(kind: .slats, progress: 1)),
                removal: .opacity.animation(.easeIn(duration: 0.2))
            )
        case .ionia:
            // The screen is folded up and opened again, panel by panel.
            return .asymmetric(
                insertion: .modifier(active: PageCover(kind: .folds, progress: 0), identity: PageCover(kind: .folds, progress: 1)),
                removal: .modifier(active: NightFalls(amount: 0.35), identity: NightFalls(amount: 0)).combined(with: .opacity.animation(.easeIn(duration: 0.24)))
            )
        case .piltover:
            // The rays of the poster turn into the next page.
            return .asymmetric(
                insertion: .modifier(active: PageCover(kind: .rays, progress: 0), identity: PageCover(kind: .rays, progress: 1)),
                removal: .opacity.animation(.easeIn(duration: 0.22))
            )
        case .shadowIsles:
            // The next print comes up in the tray.
            return .asymmetric(
                insertion: .modifier(active: Develop(amount: 1), identity: Develop(amount: 0)),
                removal: .modifier(active: NightFalls(amount: 0.9), identity: NightFalls(amount: 0)).combined(with: .opacity.animation(.easeIn(duration: 0.26)))
            )
        case .starGuardian:
            // A leaf of the diary is turned.
            return .asymmetric(
                insertion: .opacity.animation(.easeOut(duration: 0.20).delay(0.08)),
                removal: .modifier(active: LeafTurn(amount: 1), identity: LeafTurn(amount: 0))
            )
        case .freljord:
            // A gust carries the page off and leaves the next one behind.
            return .asymmetric(
                insertion: .modifier(active: PageCover(kind: .gust, progress: 0), identity: PageCover(kind: .gust, progress: 1)),
                removal: .modifier(active: BlownAway(amount: 1), identity: BlownAway(amount: 0)).combined(with: .opacity.animation(.easeIn(duration: 0.26)))
            )
        }
    }
}

extension AppSkin {
    /// Another map: the ground itself changes, below the pages.
    var groundTurn: AnyTransition {
        func over(_ kind: PageCover.Kind) -> AnyTransition {
            .asymmetric(insertion: .modifier(active: PageCover(kind: kind, progress: 0), identity: PageCover(kind: kind, progress: 1)), removal: .modifier(active: StaysPut(amount: 1), identity: StaysPut(amount: 0)))
        }
        switch self {
        // The light behind the walls changes its colour.
        case .stainedGlass: return .opacity
        // Another cloth is drawn over the table.
        case .arcana: return over(.cloth)
        // A different wall, board by board.
        case .bountyBoard: return over(.boards)
        // Sight opens from the minimap in the corner.
        case .inGame: return over(.corner)
        case .mayhem: return over(.bands)
        // The camera pans from one valley to the next.
        case .roster: return .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading))
        // The world stays where it is, and something about it changes: the season, the inks, the northern lights, the paper of the diary.
        case .ionia, .piltover, .shadowIsles, .starGuardian, .freljord: return .asymmetric(insertion: .opacity, removal: .modifier(active: StaysPut(amount: 1), identity: StaysPut(amount: 0)))
        }
    }
}

/// Keeps what is being replaced on the screen until the new thing has covered it.
struct StaysPut: ViewModifier, Animatable {
    nonisolated var amount: CGFloat
    nonisolated var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View { content.opacity(amount > 0.995 ? 0 : 1) }
}

/// Uncovers a page through the openings of the skin.
struct PageCover: ViewModifier, Animatable {
    enum Kind: Sendable { case lancets, vision, bands, slats, cloth, boards, corner, folds, rays, gust }
    let kind: Kind
    nonisolated var progress: CGFloat
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View { content.clipShape(PageOpening(kind: kind, progress: progress)) }
}

struct PageOpening: Shape {
    let kind: PageCover.Kind
    let progress: CGFloat

    func path(in r: CGRect) -> Path {
        // Open pages are not clipped at all, so shadows may reach past the edge.
        guard progress < 0.999 else { return Path(r.insetBy(dx: -60, dy: -60)) }
        func eased(_ t: CGFloat) -> CGFloat { let u = 1 - min(1, max(0, t)); return 1 - u * u * u }
        var path = Path()
        switch kind {
        case .lancets:
            let n = max(4, Int(r.width / 180)), w = r.width / CGFloat(n)
            for i in 0..<n {
                let t = eased(progress * 1.9 - CGFloat(i) / CGFloat(n) * 0.9)
                guard t > 0.01 else { continue }
                // Each light grows from its foot until its shoulders pass the top of the page.
                let h = (r.height + w * 1.3) * t
                path.addPath(SkinPath.lancet(CGRect(x: r.minX + CGFloat(i) * w - 0.5, y: r.maxY - h, width: w + 1, height: h)))
            }
        case .vision:
            let reach = hypot(r.width, r.height) * 0.56 * eased(progress)
            path.addEllipse(in: CGRect(center: r.center, radius: reach))
        case .corner:
            let reach = hypot(r.width, r.height) * 1.02 * eased(progress)
            path.addEllipse(in: CGRect(center: CGPoint(x: r.maxX - 60, y: r.maxY - 60), radius: reach))
        case .cloth:
            // The front edge ripples while it is pulled.
            let front = r.minX - 60 + (r.width + 120) * eased(progress)
            var points = [CGPoint(x: r.minX - 60, y: r.minY)]
            points += (0...24).map { i in
                let t = CGFloat(i) / 24
                return CGPoint(x: front + sin(t * 9 + progress * 7) * 22 * (1 - progress), y: r.minY + r.height * t)
            }
            points.append(CGPoint(x: r.minX - 60, y: r.maxY))
            path.addPath(SkinPath.polyline(points, closed: true))
        case .boards:
            let n = max(5, Int(r.width / 170)), w = r.width / CGFloat(n)
            for i in 0..<n {
                let t = eased(progress * 1.8 - CGFloat((i * 3) % n) / CGFloat(n) * 0.8)
                guard t > 0.01 else { continue }
                path.addRect(CGRect(x: r.minX + CGFloat(i) * w - 0.5, y: r.minY, width: w + 1, height: r.height * t))
            }
        case .bands:
            let n = 6, h = r.height / CGFloat(n)
            var random = SkinRandom(17)
            for i in 0..<n {
                let t = eased(progress * 1.7 - CGFloat(i) / CGFloat(n) * 0.7), y = r.minY + CGFloat(i) * h, reach = (r.width + 60) * t
                var edge: [CGPoint] = []
                for k in 0...8 { edge.append(CGPoint(x: reach + random.range(-22, 22), y: y - 3 + (h + 6) * CGFloat(k) / 8)) }
                guard t > 0.01 else { continue }
                let left = i % 2 == 0
                var points = [CGPoint(x: left ? r.minX : r.maxX, y: y - 3)]
                points += edge.map { CGPoint(x: left ? r.minX + $0.x : r.maxX - $0.x, y: $0.y) }
                points.append(CGPoint(x: left ? r.minX : r.maxX, y: y + h + 3))
                path.addPath(SkinPath.polyline(points, closed: true))
            }
        case .slats:
            let n = 10, w = r.width / CGFloat(n)
            for i in 0..<n {
                let t = eased(progress * 1.8 - CGFloat(i) / CGFloat(n) * 0.8)
                guard t > 0.01 else { continue }
                path.addRect(CGRect(x: r.minX + CGFloat(i) * w - 0.5, y: r.maxY - r.height * t, width: w + 1, height: r.height * t))
            }
        case .folds:
            // Neighbours open away from the fold they share.
            let n = 7, w = r.width / CGFloat(n)
            for i in 0..<n {
                let t = eased(progress * 1.7 - CGFloat(abs(i - 3)) * 0.17), x = r.minX + CGFloat(i) * w, reach = (w + 1) * t
                guard t > 0.01 else { continue }
                path.addRect(CGRect(x: i % 2 == 0 ? x + w + 0.5 - reach : x - 0.5, y: r.minY, width: reach, height: r.height))
            }
        case .rays:
            let n = 24, o = r.at(0.62, 0.36), far = hypot(r.width, r.height) * 1.2
            for i in 0..<n {
                let t = eased(progress * 1.5 - CGFloat(i % 2) * 0.4), half = (180 / CGFloat(n) + 0.4) * t, a = (CGFloat(i) + 0.5) * 360 / CGFloat(n)
                guard t > 0.01 else { continue }
                path.addPath(SkinPath.polyline([o, .dial(o, far, a - half), .dial(o, far, a + half)], closed: true))
            }
        case .gust:
            // The front of the snow runs across at a slant.
            let front = r.maxX + 160 - (r.width + r.height * 0.4 + 320) * eased(progress)
            var random = SkinRandom(33), points = [CGPoint(x: r.maxX + 60, y: r.minY - 10)]
            for i in 0...30 { let t = CGFloat(i) / 30; points.append(CGPoint(x: front + r.height * 0.4 * t + random.range(-44, 44) * (1 - progress), y: r.minY - 10 + (r.height + 20) * t)) }
            points.append(CGPoint(x: r.maxX + 60, y: r.maxY + 10))
            path.addPath(SkinPath.polyline(points, closed: true))
        }
        return path
    }
}

/// The light goes out behind the panes, or the camera moves on.
struct NightFalls: ViewModifier {
    let amount: Double
    func body(content: Content) -> some View { content.brightness(amount * -0.5).saturation(1 - amount) }
}

/// A leaf that turns around the spine on its left.
struct LeafTurn: ViewModifier, Animatable {
    nonisolated var amount: CGFloat
    nonisolated var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content.rotation3DEffect(.degrees(Double(amount) * -104), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.42).brightness(Double(amount) * -0.10).opacity(amount > 0.86 ? Double(1 - amount) / 0.14 : 1)
    }
}

struct BlownAway: ViewModifier {
    let amount: CGFloat
    func body(content: Content) -> some View { content.offset(x: amount * -120, y: amount * 26).blur(radius: amount * 9).brightness(Double(amount) * 0.16) }
}

struct SweptAway: ViewModifier {
    let amount: CGFloat
    func body(content: Content) -> some View { content.scaleEffect(1 - amount * 0.14).rotationEffect(.degrees(Double(amount) * -9), anchor: .bottomLeading).offset(x: amount * -420, y: amount * 60) }
}

struct DropsDown: ViewModifier {
    let amount: CGFloat
    func body(content: Content) -> some View { content.rotationEffect(.degrees(Double(amount) * 3.5), anchor: .topLeading).offset(y: amount * 520) }
}

// MARK: - Parts

/// Bright at first, as if the sun came out behind the pane.
struct LightThrough: ViewModifier {
    let amount: Double
    func body(content: Content) -> some View { content.brightness(amount * 0.45).saturation(1 + amount * 0.8) }
}

struct CardTurn: ViewModifier {
    let degrees: Double
    var anchor: UnitPoint = .center
    func body(content: Content) -> some View { content.rotation3DEffect(.degrees(degrees), axis: (x: 1, y: 0, z: 0), anchor: anchor, perspective: 0.35) }
}

struct SwingIn: ViewModifier {
    let degrees: Double
    let lift: CGFloat
    func body(content: Content) -> some View { content.rotationEffect(.degrees(degrees), anchor: .top).offset(y: lift) }
}

/// Rises from the bottom edge, like the seats on the loading screen.
struct SlatReveal: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.mask(alignment: .bottom) {
            GeometryReader { geo in Rectangle().frame(height: geo.size.height * progress).frame(maxHeight: .infinity, alignment: .bottom) }
        }
    }
}

/// A scroll that is let down, or a drawing pulled out from the side.
struct Unroll: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    var axis: Axis = .vertical
    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View { content.clipShape(Sheet(progress: progress, axis: axis)) }

    private struct Sheet: Shape {
        let progress: CGFloat
        let axis: Axis
        func path(in r: CGRect) -> Path {
            guard progress < 0.999 else { return Path(r.insetBy(dx: -40, dy: -40)) }
            return Path(CGRect(x: r.minX - 20, y: r.minY - 20, width: axis == .vertical ? r.width + 40 : (r.width + 40) * progress, height: axis == .vertical ? (r.height + 40) * progress : r.height + 40))
        }
    }
}

/// Hands its content the time again and again. A `TimelineView` would keep the whole window in layout between two ticks, which costs a full core.
struct SkinTicker<Content: View>: View {
    let interval: Double
    let isPaused: Bool
    let content: (Date) -> Content
    @State private var now = Date.now

    init(every interval: Double, isPaused: Bool = false, @ViewBuilder content: @escaping (Date) -> Content) {
        self.interval = interval
        self.isPaused = isPaused
        self.content = content
    }

    var body: some View {
        content(now).task(id: isPaused) {
            while !isPaused, !Task.isCancelled {
                now = .now
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }
}

/// A running clock for small ambient movement. It stands still with Reduce Motion, in previews and while the window is in the background.
struct SkinClock<Content: View>: View {
    let fps: Double
    let content: (Double) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.skinIsStill) private var isStill
    @Environment(\.controlActiveState) private var window

    /// The content gets the time in seconds, or nought when nothing should move at all.
    init(fps: Double, @ViewBuilder content: @escaping (Double) -> Content) {
        self.fps = fps
        self.content = content
    }

    var body: some View {
        if reduceMotion || isStill {
            content(0)
        } else {
            SkinTicker(every: 1 / fps, isPaused: window == .inactive) { content($0.timeIntervalSinceReferenceDate) }
        }
    }
}

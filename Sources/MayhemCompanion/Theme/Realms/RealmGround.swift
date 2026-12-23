import AppKit
import InkEngine
import SwiftUI

/// The world behind a region's pages: the bridge at night, the gold screen, the poster. A hub shows it as it is.
/// Behind any other page it steps back, so that something can be read in front of it.
struct RealmGround: View {
    let realm: Realm
    let mode: AppGameMode
    let isNear: Bool
    @Environment(\.realmPlan) private var plan

    var body: some View {
        GeometryReader { geo in
            let world = RealmWorld(geo.size, realm)
            ZStack {
                switch realm {
                case .freljord:
                    if let path = realm.plate(mode) {
                        WorldPicture(world: world, picture: RealmAssets.picture(path))
                        Campfire(world: world).opacity(isNear ? 1 : 0)
                        if !isNear {
                            WorldPicture(world: world, picture: RealmAssets.soft(path))
                                .overlay { LinearGradient(colors: [Color(hex: 0x060B1A, alpha: 0.42), Color(hex: 0x060B1A, alpha: 0.60)], startPoint: .top, endPoint: .bottom) }
                                .transition(.opacity)
                        }
                    }
                case .ionia:
                    if let path = realm.plate(mode) {
                        // The rest of the screen is bare gold leaf: its right half, seen in a mirror.
                        WorldPicture(world: world, picture: RealmAssets.picture(path))
                        if !isNear { GoldLeaf(world: world, picture: RealmAssets.picture(path)).overlay { (mode == .arena ? Color(hex: 0xEEF1F4) : Color(hex: 0xF8DD98)).opacity(0.42) }.overlay { Folds() }.transition(.opacity) }
                    }
                case .piltover:
                    FairSheet(mode: mode, isNear: isNear, world: world)
                    if isNear { Airship(world: world, mode: mode).transition(.opacity) }
                case .isles: EmptyView()
                case .star:
                    // The cloth under the diary, where the index tabs stick out.
                    if let plan { Canvas { c, size in StarlightCraft.cloth(c, CGRect(x: size.width - plan.insets.trailing - 2, y: 0, width: plan.insets.trailing + 2, height: size.height), mode) } }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .animation(.easeInOut(duration: 0.55), value: isNear)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The picture of a world over the whole window. Where the window is wider still, the picture continues mirrored.
/// The top of the world once more, over a figure that reaches up to where the menu lies.
struct WorldBrim: View {
    let world: RealmWorld
    let realm: Realm
    let mode: AppGameMode
    let height: CGFloat

    var body: some View {
        if let path = realm.plate(mode), let picture = RealmAssets.picture(path) {
            WorldPicture(world: world, picture: picture)
                .mask(alignment: .top) { LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.6), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: height) }
                .allowsHitTesting(false)
        }
    }
}

struct WorldPicture: View {
    let world: RealmWorld
    let picture: CGImage?

    var body: some View {
        if let picture {
            let image = Image(decorative: picture, scale: 2).resizable().interpolation(.high), w = RealmWorld.sheet.width * world.scale, h = RealmWorld.sheet.height * world.scale
            ZStack(alignment: .topLeading) {
                image.frame(width: w, height: h).offset(x: world.origin.x, y: world.origin.y)
                if world.origin.x > 0.5 {
                    image.scaleEffect(x: -1, y: 1).frame(width: w, height: h).offset(x: world.origin.x - w + 0.5, y: world.origin.y)
                    image.scaleEffect(x: -1, y: 1).frame(width: w, height: h).offset(x: world.origin.x + w - 0.5, y: world.origin.y)
                }
            }
            .frame(width: world.size.width, height: world.size.height, alignment: .topLeading)
        }
    }
}

/// The bare part of the gold screen, twice: once as it is and once mirrored.
private struct GoldLeaf: View {
    let world: RealmWorld
    let picture: CGImage?
    /// Left of this there is something painted on the screen.
    private static let bare: CGFloat = 736

    var body: some View {
        if let picture, let leaf = picture.cropping(to: CGRect(x: CGFloat(picture.width) * Self.bare / 1440, y: 0, width: CGFloat(picture.width) * (1 - Self.bare / 1440), height: CGFloat(picture.height))) {
            let half = max(world.size.width / 2, world.size.height * (1440 - Self.bare) / 900), high = half * 900 / (1440 - Self.bare), image = Image(decorative: leaf, scale: 2).resizable().interpolation(.high)
            HStack(spacing: 0) {
                image.scaleEffect(x: -1, y: 1).frame(width: half, height: high)
                image.frame(width: half, height: high)
            }
            .frame(width: world.size.width, height: world.size.height, alignment: .top)
        }
    }
}

/// The fire under the cauldron, from the braziers of the bridge.
struct Campfire: View {
    let world: RealmWorld
    static let strip = SpriteStrip(path: "freljord/fire.heic", frames: 16, pace: 12.5)
    /// Where it burns, in the picture.
    static let place = CGPoint(x: 495, y: 690)

    var body: some View {
        let box = world.box(Self.place.x - 105, Self.place.y - 262, 210, 294), glow = world.box(Self.place.x - 420, Self.place.y - 330, 840, 520)
        ZStack {
            EllipticalGradient(colors: [Color(hex: 0xFF8A2A, alpha: 0.23), Color(hex: 0xFF8A2A, alpha: 0)], center: .center).frame(width: glow.width, height: glow.height).position(x: glow.midX, y: glow.midY).blendMode(.screen)
            Sprite(strip: Self.strip, still: 3).frame(width: box.width, height: box.height).position(x: box.midX, y: box.midY)
        }
    }
}

/// The skycruiser of the Ferros, on its way over the fair.
private struct Airship: View {
    let world: RealmWorld
    let mode: AppGameMode
    @Environment(\.skinIsStill) private var isStill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SkinAmbience.storageKey) private var isOn = true

    var body: some View {
        let k = 0.36 * world.scale, w = 660 * k, h = 880 * k, path = "piltover/airship-\(["aram", "rift", "arena"][mode.index]).heic", moves = isOn && !isStill && !reduceMotion
        Group {
            if moves { Drift(path: path, reach: CGSize(width: 46 * world.scale, height: 12 * world.scale)) } else if let picture = RealmAssets.picture(path) { Image(decorative: picture, scale: 2).resizable().interpolation(.high) }
        }
        .frame(width: w, height: h)
        .position(x: world.at(150, 0).x, y: h / 2 - 2)
    }
}

/// A picture that sways to and fro, slowly.
private struct Drift: NSViewRepresentable {
    let path: String
    let reach: CGSize

    func makeNSView(context: Context) -> DriftView { DriftView() }
    func updateNSView(_ view: DriftView, context: Context) { view.show(path, reach) }
}

final class DriftView: NSView {
    private let picture = CALayer()
    private var shown: (path: String, reach: CGSize)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        picture.contentsGravity = .resize
        layer?.addSublayer(picture)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ path: String, _ reach: CGSize) {
        guard shown?.path != path || shown?.reach != reach else { return }
        shown = (path, reach)
        picture.contents = RealmAssets.picture(path)
        sway()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = bounds
        CATransaction.commit()
        sway()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        sway()
    }

    private func sway() {
        picture.removeAllAnimations()
        guard let shown, window != nil else { return }
        for (key, reach, time) in [("transform.translation.x", shown.reach.width, 38.0), ("transform.translation.y", shown.reach.height, 17.0)] {
            let way = CAKeyframeAnimation(keyPath: key)
            way.values = [0, reach, 0, -reach, 0]
            way.timingFunctions = (0..<4).map { CAMediaTimingFunction(name: $0 % 2 == 0 ? .easeOut : .easeIn) }
            way.duration = time
            way.repeatCount = .infinity
            way.isRemovedOnCompletion = false
            way.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 20, preferred: 15)
            picture.add(way, forKey: key)
        }
    }
}

/// The poster of Progress Day, printed for you: one ray for each of the last games.
struct FairSheet: View {
    let mode: AppGameMode
    let isNear: Bool
    let world: RealmWorld
    @Environment(AppState.self) private var app: AppState?
    @State private var shown: [String: NSImage] = [:]
    static let sun = CGPoint(x: 948, y: 356)
    static let hexagon: CGFloat = 252

    private struct Print: Hashable {
        let isNear: Bool
        let inks: Int
        let rays: [Bool]
        var key: String { "fair|\(isNear)|\(inks)|\(rays.map { $0 ? "1" : "0" }.joined())" }
    }

    @MainActor private static func rays(_ app: AppState?, _ mode: AppGameMode) -> [Bool] {
        let games = app.map { HubFactsStore.shared.facts($0, mode).recent.map(\.win) } ?? []
        // A full circle even on the first day.
        return Array((games + Array(repeating: true, count: max(0, 12 - games.count))).prefix(24).reversed())
    }

    @Sendable private static func make(_ print: Print) async -> CGImage? {
        let head: [Float] = [1440, 900, Float(sun.x), Float(sun.y), print.isNear ? Float(hexagon) : 0, 632, 0.64, -96, Float(print.inks), print.isNear ? 0 : 1, Float(print.rays.count)]
        return Press.shared.fair(city: RealmAssets.picture("piltover/city.heic"), width: 2880, height: 1800, numbers: head + print.rays.map { $0 ? 1 : 0 })
    }

    private func sheet(_ near: Bool) -> some View {
        let print = Print(isNear: near, inks: mode.index, rays: Self.rays(app, mode)), key = print.key, image = FigureStore.shared.made(key) ?? shown[near ? "near" : "far"]
        let _ = image == nil ? ArtLedger.current?.note(key) { _ = await FigureStore.shared.make(key) { await Self.make(print) } } : nil
        return ZStack {
            AppTheme.canvas
            if let image { WorldPicture(world: world, picture: image.pixels) }
        }
        .task(id: key) {
            guard let made = await FigureStore.shared.make(key, { await Self.make(print) }), !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.5)) { shown[near ? "near" : "far"] = made }
        }
    }

    var body: some View {
        ZStack {
            sheet(false)
            if isNear { sheet(true).transition(.opacity) }
        }
    }
}

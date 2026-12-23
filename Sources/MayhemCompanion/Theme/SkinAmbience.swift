import AppKit
import QuartzCore
import SwiftUI

/// What moves by itself behind the pages: dust in coloured light, stars, a swinging lantern, weather, restless scribbles.
/// It runs in Core Animation at a calm frame rate. It stands still in the background, in Low Power Mode and while a match is running.
struct SkinAmbience: View {
    static let storageKey = "prismatic.ambience.v1"

    @AppStorage(storageKey) private var isOn = true
    @Environment(AppState.self) private var app
    @Environment(\.skinIsStill) private var isStill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var window
    @State private var isSaving = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        if isOn, !isStill, !reduceMotion {
            AmbienceSurface(skin: AppTheme.skin, mode: app.selectedMode, isNear: app.shellPage.isHub, streak: Streak.shown(app), isRunning: window != .inactive && !isSaving && !app.isInActiveGameplay)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in isSaving = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
    }
}

private struct AmbienceSurface: NSViewRepresentable {
    let skin: AppSkin
    let mode: AppGameMode
    let isNear: Bool
    let streak: Int
    let isRunning: Bool

    func makeNSView(context: Context) -> AmbienceView { AmbienceView() }
    func updateNSView(_ view: AmbienceView, context: Context) { view.show(skin, mode, isNear: isNear, streak: streak, isRunning: isRunning) }
}

@MainActor
final class AmbienceView: NSView {
    private struct Scene: Equatable { let skin: AppSkin; let mode: AppGameMode; let isNear: Bool; let size: CGSize; let life: CGFloat }
    private let stage = CALayer()
    private var wanted: (skin: AppSkin, mode: AppGameMode, isNear: Bool, life: CGFloat)?
    /// How much there is of everything. More while you keep winning, less after a row of losses.
    private var life: CGFloat = 1
    private var scene: Scene?
    private var isRunning = true
    private var random = SkinRandom(7)

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.addSublayer(stage)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ skin: AppSkin, _ mode: AppGameMode, isNear: Bool = true, streak: Int = 0, isRunning: Bool) {
        // Only the regions show less of their world behind a page.
        wanted = (skin, mode, isNear || skin.realm == nil, Streak.life(streak))
        build()
        guard isRunning != self.isRunning else { return }
        self.isRunning = isRunning
        // Stops the clock of everything in here and picks it up where it stood.
        if isRunning {
            let stopped = stage.timeOffset
            stage.speed = 1
            stage.timeOffset = 0
            stage.beginTime = 0
            stage.beginTime = stage.convertTime(CACurrentMediaTime(), from: nil) - stopped
        } else {
            let now = stage.convertTime(CACurrentMediaTime(), from: nil)
            stage.speed = 0
            stage.timeOffset = now
        }
    }

    override func layout() {
        super.layout()
        // A window that is being dragged larger keeps what it has until it stands still.
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(build), object: nil)
        if scene == nil { build() } else { perform(#selector(build), with: nil, afterDelay: 0.25) }
    }

    @objc private func build() {
        guard let wanted, bounds.width > 80, bounds.height > 80 else { return }
        let next = Scene(skin: wanted.skin, mode: wanted.mode, isNear: wanted.isNear, size: bounds.size, life: wanted.life)
        guard next != scene else { return }
        scene = next
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.sublayers?.forEach { $0.removeFromSuperlayer() }
        stage.frame = bounds
        random = SkinRandom(7 + wanted.mode.index)
        life = wanted.life
        switch wanted.skin {
        case .stainedGlass: sunlight(wanted.mode)
        case .arcana: stars()
        case .bountyBoard: lantern()
        case .inGame: weather(wanted.mode)
        case .mayhem: scribbles(wanted.mode)
        case .roster: outside(wanted.mode)
        case .ionia: petals(wanted.mode, isNear: wanted.isNear)
        case .piltover: fairground(wanted.mode, isNear: wanted.isNear)
        case .shadowIsles: souls(isNear: wanted.isNear)
        case .starGuardian: glitter(isNear: wanted.isNear)
        case .freljord: camp(isNear: wanted.isNear)
        }
        CATransaction.commit()
    }

    private var w: CGFloat { bounds.width }
    private var h: CGFloat { bounds.height }

    // MARK: Stained glass

    /// Three beams through three windows, and the dust in them.
    private func sunlight(_ mode: AppGameMode) {
        let tints: [UInt32] = mode == .summonersRift ? [0x9BD36B, 0xF2D06B, 0x6BB8F2] : (mode == .arena ? [0xF2806B, 0xF2C66B, 0xB48CF2] : [0x6B9DF2, 0xF2D06B, 0xF2808C])
        for (i, tint) in tints.enumerated() {
            let beam = CAGradientLayer(), wide = w * random.range(0.13, 0.20)
            beam.colors = [0, 0.13, 0.17, 0.11, 0].map { NSColor(hex: tint).withAlphaComponent($0).cgColor }
            beam.locations = [0, 0.3, 0.5, 0.7, 1]
            beam.startPoint = CGPoint(x: 0, y: 0.5)
            beam.endPoint = CGPoint(x: 1, y: 0.5)
            beam.bounds = CGRect(x: 0, y: 0, width: wide, height: h * 1.7)
            beam.position = CGPoint(x: w * (0.20 + CGFloat(i) * 0.31), y: h * 0.5)
            beam.transform = CATransform3DMakeRotation(0.34, 0, 0, 1)
            stage.addSublayer(beam)
            loop(beam, "opacity", [0.35, 1, 0.55, 0.9, 0.35], over: 17 + Double(i) * 5, from: Double(i) * 4)
            loop(beam, "position.x", [beam.position.x - 26, beam.position.x + 30, beam.position.x - 26], over: 26 + Double(i) * 7)
        }
        for _ in 0..<Int(max(14, w * h / 18_000) * life) {
            let from = CGPoint(x: random.range(0, w), y: random.range(0, h)), side = random.range(2, 6)
            fly(AmbienceArt.speck(0xFFF0C8), side, from: from, to: from + CGPoint(x: random.range(-70, 70), y: random.range(-40, 90)), sway: random.range(6, 22), over: Double(random.range(13, 22)), alpha: 0.75, fades: true)
        }
    }

    // MARK: Arcana

    private func stars() {
        for i in 0..<Int(max(12, w * h / 46_000) * life) {
            let star = CALayer(), side = random.range(9, 23)
            star.contents = i % 3 == 0 ? AmbienceArt.goldStar : AmbienceArt.paleStar
            star.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            star.position = CGPoint(x: random.range(0, w), y: random.range(0, h))
            star.opacity = 0
            stage.addSublayer(star)
            let time = Double(random.range(5, 11)), start = Double(random.range(0, 11))
            loop(star, "opacity", [0, 0, 0.95, 0.5, 0.9, 0, 0], over: time, from: start)
            loop(star, "transform.scale", [0.2, 0.2, 1, 0.8, 1, 0.2, 0.2], over: time, from: start)
            loop(star, "transform.rotation.z", [0, 0.5], over: time, from: start)
        }
    }

    // MARK: Bounty board

    /// The lantern over the board swings with the ship; its light slides across the planks.
    private func lantern() {
        let glow = CAGradientLayer(), r = max(w, h) * 0.62
        glow.type = .radial
        glow.colors = [NSColor(hex: 0xFFB95C).withAlphaComponent(0.30).cgColor, NSColor(hex: 0xFFA23E).withAlphaComponent(0.10).cgColor, NSColor(hex: 0xFFA23E).withAlphaComponent(0).cgColor]
        glow.locations = [0, 0.45, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        glow.frame = CGRect(center: CGPoint(x: w * 0.5, y: h * 0.16), radius: r)
        stage.addSublayer(glow)
        loop(glow, "position.x", [w * 0.36, w * 0.64, w * 0.36], over: 8.4)
        loop(glow, "position.y", [h * 0.10, h * 0.17, h * 0.10, h * 0.17, h * 0.10], over: 8.4)
        loop(glow, "opacity", [1, 0.86, 0.97, 0.74, 0.94, 0.83, 1, 0.9, 1], over: 3.7)
        // The far side of the board falls into the dark while the lantern is away.
        for side in [CGFloat(0), 1] {
            let dark = CAGradientLayer()
            dark.colors = [NSColor.black.withAlphaComponent(0.42).cgColor, NSColor.black.withAlphaComponent(0).cgColor]
            dark.startPoint = CGPoint(x: side, y: 0.5)
            dark.endPoint = CGPoint(x: 1 - side, y: 0.5)
            dark.frame = CGRect(x: side == 0 ? 0 : w * 0.5, y: 0, width: w * 0.5, height: h)
            stage.addSublayer(dark)
            loop(dark, "opacity", side == 0 ? [0, 1, 0] : [1, 0, 1], over: 8.4)
        }
    }

    // MARK: In game

    private func weather(_ mode: AppGameMode) {
        switch mode {
        case .aram: snow(tint: 0xDCEBFF, near: 0.75, far: 0.45, size: 1)
        case .summonersRift: fireflies(tint: 0xC8F27A)
        case .arena:
            for _ in 0..<Int(max(16, w / 26) * life) {
                let x = random.range(0, w), rise = random.range(0.35, 0.95) * h, side = random.range(3, 7.5)
                fly(AmbienceArt.speck(random.pick([0xFF9A3C, 0xFFC04A, 0xFF7A2E])), side, from: CGPoint(x: x, y: h + 12), to: CGPoint(x: x + random.range(-50, 90), y: h - rise), sway: random.range(8, 30), over: Double(rise / random.range(42, 80)), alpha: 1, fades: true)
            }
        }
    }

    /// Near flakes are few, large and quick, far ones many, small and slow.
    private func snow(tint: UInt32, near: CGFloat, far: CGFloat, size: CGFloat) {
        let picture = AmbienceArt.speck(tint)
        for i in 0..<Int(max(40, w * h / 5_600) * min(1.35, life)) {
            let isNear = i % 4 == 0, speed = isNear ? random.range(46, 70) : random.range(22, 34)
            let side = (isNear ? random.range(4, 7) : random.range(2, 3.4)) * size, x = random.range(-h * 0.24, w)
            fly(picture, side, from: CGPoint(x: x, y: -14), to: CGPoint(x: x + h * random.range(0.14, 0.30), y: h + 14), sway: random.range(4, isNear ? 20 : 10), over: Double((h + 28) / speed), alpha: isNear ? near : far)
        }
    }

    private func fireflies(tint: UInt32) {
        for _ in 0..<Int(max(10, w * h / 60_000) * life) {
            let fly = CALayer(), side = random.range(7, 17), path = CGMutablePath(), home = CGPoint(x: random.range(0, w), y: random.range(h * 0.2, h))
            fly.contents = AmbienceArt.speck()
            fly.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            fly.position = home
            fly.opacity = 0
            fly.backgroundColor = nil
            let tinted = CALayer()
            tinted.contents = AmbienceArt.glow(tint)
            tinted.frame = CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: -side * 0.8, dy: -side * 0.8)
            fly.insertSublayer(tinted, at: 0)
            path.move(to: home)
            for _ in 0..<3 { path.addCurve(to: home + CGPoint(x: random.range(-90, 90), y: random.range(-70, 70)), control1: home + CGPoint(x: random.range(-120, 120), y: random.range(-90, 90)), control2: home + CGPoint(x: random.range(-120, 120), y: random.range(-90, 90))) }
            path.addCurve(to: home, control1: home + CGPoint(x: random.range(-90, 90), y: random.range(-70, 70)), control2: home + CGPoint(x: random.range(-90, 90), y: random.range(-70, 70)))
            stage.addSublayer(fly)
            let walk = CAKeyframeAnimation(keyPath: "position")
            walk.path = path
            walk.calculationMode = .cubicPaced
            run(walk, on: fly, "walk", over: Double(random.range(22, 38)), from: 0, Self.flight)
            loop(fly, "opacity", [0, 0.9, 0.35, 1, 0, 0], over: Double(random.range(4, 8)), from: Double(random.range(0, 8)))
        }
    }

    // MARK: Mayhem

    /// Scribbles that somebody never stops drawing over: three takes of each, one after the other. They keep to the margins, where nothing is written.
    private func scribbles(_ mode: AppGameMode) {
        let places: [(kind: Int, x: CGFloat, y: CGFloat)] = [(0, 17, 0.36), (1, w - 17, 0.43), (6, 17, 0.70), (5, w - 17, 0.87), (4, w - 17, 0.63), (2, 17, 0.53)]
        for (i, place) in places.enumerated() {
            let takes = AmbienceArt.scribble(place.kind, mode), doodle = CALayer(), side = random.range(30, 38)
            guard !takes.isEmpty else { continue }
            doodle.contents = takes[0]
            doodle.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            doodle.position = CGPoint(x: place.x, y: h * place.y)
            doodle.transform = CATransform3DMakeRotation(random.range(-0.5, 0.5), 0, 0, 1)
            doodle.opacity = 0.85
            stage.addSublayer(doodle)
            let boil = CAKeyframeAnimation(keyPath: "contents")
            boil.values = takes
            boil.calculationMode = .discrete
            boil.duration = 0.48 + Double(i % 3) * 0.06
            boil.repeatCount = .infinity
            doodle.add(boil, forKey: "boil")
        }
    }

    // MARK: Loading screen

    private func outside(_ mode: AppGameMode) {
        switch mode {
        case .aram: snow(tint: 0xFFFFFF, near: 1, far: 0.9, size: 1.7)
        case .summonersRift, .arena:
            let isRift = mode == .summonersRift, tints: [UInt32] = isRift ? [0xE79AB4, 0xF3C3D1, 0x9DBB7C] : [0xC9A568, 0xB98B4C]
            for i in 0..<Int(max(12, w / (isRift ? 36 : 30)) * life) {
                let side = isRift ? random.range(9, 17) : random.range(4, 8), speed = isRift ? random.range(38, 62) : random.range(60, 110)
                let from = isRift ? CGPoint(x: random.range(-h * 0.5, w), y: -18) : CGPoint(x: -18, y: random.range(-h * 0.1, h))
                let to = isRift ? CGPoint(x: from.x + h * random.range(0.35, 0.65), y: h + 18) : CGPoint(x: w + 18, y: from.y + w * random.range(0.02, 0.16))
                let way = hypot(to.x - from.x, to.y - from.y)
                fly(AmbienceArt.petal(tints[i % tints.count]), side, from: from, to: to, sway: random.range(10, 34), over: Double(way / speed), alpha: random.range(0.6, 1), turns: random.range(1.5, 4) * (i % 2 == 0 ? 1 : -1))
            }
        }
    }

    // MARK: Ionia

    /// Petals from the trees of the temple, and a little gold that comes off the leaf.
    private func petals(_ mode: AppGameMode, isNear: Bool) {
        let tints: [UInt32] = [[0xF58CC0, 0xF9BBD9, 0xE8649E], [0xE8622A, 0xF09A3C, 0xC23A1A], [0xF6F2FF, 0xD9CCF0, 0xFFFFFF]][mode.index]
        for i in 0..<Int(max(8, w / (isNear ? 64 : 120)) * life) {
            let side = random.range(7, 14), from = CGPoint(x: random.range(-h * 0.7, w * 0.9), y: -18), to = CGPoint(x: from.x + h * random.range(0.55, 1.05), y: h + 18), way = hypot(to.x - from.x, to.y - from.y)
            fly(AmbienceArt.petal(tints[i % tints.count]), side, from: from, to: to, sway: random.range(16, 48), over: Double(way / random.range(30, 54)), alpha: random.range(0.75, 1), turns: random.range(1.5, 4) * (i % 2 == 0 ? 1 : -1))
        }
        for _ in 0..<Int(max(8, w * h / 60_000)) {
            let p = CGPoint(x: random.range(0, w), y: random.range(0, h * 0.9)), side = random.range(5, 13), star = CALayer(), time = Double(random.range(5, 11))
            star.contents = AmbienceArt.glint(mode == .arena ? 0xFFFFFF : 0xFFF2C0)
            star.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            star.position = p
            star.opacity = 0
            stage.addSublayer(star)
            loop(star, "opacity", [0, 0, 0.9, 0, 0], over: time, from: Double(random.range(0, 11)))
        }
    }

    // MARK: Piltover

    /// Paper streamers over the fair. The airship is part of the scene.
    private func fairground(_ mode: AppGameMode, isNear: Bool) {
        let inks = PiltoverCraft.sets[mode.index], tints = [inks.cream, inks.gold, inks.rust, inks.teal]
        for i in 0..<Int(max(8, w / (isNear ? 62 : 130)) * life) {
            let side = random.range(5, 10), x = random.range(-40, w), time = Double((h + 40) / random.range(28, 58))
            fly(AmbienceArt.scrap(tints[i % 4]), side, from: CGPoint(x: x, y: -14), to: CGPoint(x: x + random.range(-30, 90), y: h + 14), sway: random.range(10, 36), over: time, alpha: 0.95, turns: random.range(2, 6) * (i % 2 == 0 ? 1 : -1))
        }
    }

    // MARK: Shadow Isles

    /// Dust in the light of the window, and now and then a soul that has got out of the lantern.
    private func souls(isNear: Bool) {
        for _ in 0..<Int(max(16, w * h / 22_000)) {
            let from = CGPoint(x: random.range(0, w), y: random.range(0, h)), side = random.range(1.6, 4)
            fly(AmbienceArt.speck(0xE8F4EC), side, from: from, to: from + CGPoint(x: random.range(-60, 60), y: random.range(-70, 40)), sway: random.range(6, 20), over: Double(random.range(14, 26)), alpha: 0.5, fades: true)
        }
        for i in 0..<Int(max(4, w / (isNear ? 170 : 320)) * life) {
            let x = random.range(0, w), side = random.range(13, 27)
            fly(AmbienceArt.wisp, side, from: CGPoint(x: x, y: h + 20), to: CGPoint(x: x + random.range(-60, 60), y: h * random.range(-0.05, 0.45)), sway: random.range(10, 34), over: Double(random.range(15, 28)), alpha: i % 3 == 0 ? 0.9 : 0.55, fades: true)
        }
    }

    // MARK: Star Guardian

    /// Glitter that catches the light on the page.
    private func glitter(isNear: Bool) {
        let tints: [UInt32] = [0xF47BAA, 0xF7C93B, 0x74D8BD, 0xA594EC, 0x7FC4F4]
        for i in 0..<Int(max(12, w * h / (isNear ? 42_000 : 70_000)) * life) {
            let star = CALayer(), side = random.range(8, 19), time = Double(random.range(4, 9)), start = Double(random.range(0, 9))
            star.contents = AmbienceArt.glint(tints[i % tints.count])
            star.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            star.position = CGPoint(x: random.range(0, w), y: random.range(0, h))
            star.opacity = 0
            stage.addSublayer(star)
            loop(star, "opacity", [0, 0, 0.75, 0.2, 0.8, 0, 0], over: time, from: start)
            loop(star, "transform.scale", [0.2, 0.2, 1, 0.7, 1.1, 0.2, 0.2], over: time, from: start)
        }
    }

    // MARK: Freljord

    /// Snow, and while the fire can be seen, sparks that rise from it and light that flickers around it.
    private func camp(isNear: Bool) {
        snow(tint: 0xEAF2FF, near: 0.85, far: 0.5, size: 1)
        guard isNear else { return }
        let world = RealmWorld(CGSize(width: w, height: h), .freljord), fire = world.at(Campfire.place.x, Campfire.place.y), s = world.scale
        let glow = CAGradientLayer()
        glow.type = .radial
        glow.colors = [NSColor(hex: 0xFF9A3C).withAlphaComponent(0.26).cgColor, NSColor(hex: 0xFF7A2A).withAlphaComponent(0.08).cgColor, NSColor(hex: 0xFF7A2A).withAlphaComponent(0).cgColor]
        glow.locations = [0, 0.4, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        glow.bounds = CGRect(x: 0, y: 0, width: 900 * s, height: 620 * s)
        glow.position = CGPoint(x: fire.x, y: fire.y - 40 * s)
        stage.addSublayer(glow)
        loop(glow, "opacity", [0.7, 1, 0.55, 0.9, 0.6, 1, 0.75, 0.95, 0.7], over: 3.4)
        for _ in 0..<Int((20 * life).rounded()) {
            let from = CGPoint(x: fire.x + random.range(-34, 34) * s, y: fire.y - random.range(20, 70) * s), rise = random.range(150, 420) * s
            fly(AmbienceArt.speck([0xFFC46A, 0xFF9A3C, 0xFFE2A0][Int(random.range(0, 2.99))]), random.range(2.4, 5.6), from: from, to: CGPoint(x: from.x + random.range(-60, 130) * s, y: from.y - rise), sway: random.range(8, 26) * s, over: Double(rise / random.range(46, 90)), alpha: 1, fades: true)
        }
    }

    // MARK: Tools

    /// Slow light does not need every frame of the display, and neither does snow.
    private static let light = CAFrameRateRange(minimum: 8, maximum: 20, preferred: 15), flight = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)

    /// One small picture on its way, waving a little. It is somewhere in the middle of it at first, and starts again unseen.
    private func fly(_ picture: CGImage?, _ side: CGFloat, from a: CGPoint, to b: CGPoint, sway: CGFloat, over time: Double, alpha: CGFloat, turns: CGFloat = 0, fades: Bool = false) {
        let bit = CALayer(), long = max(1, hypot(b.x - a.x, b.y - a.y)), across = CGPoint(x: -(b.y - a.y) / long, y: (b.x - a.x) / long), start = Double(random.range(0, 1)) * time, first: CGFloat = random.range(0, 1) < 0.5 ? 1 : -1
        bit.contents = picture
        bit.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        bit.position = a
        bit.opacity = Float(alpha)
        stage.addSublayer(bit)
        let way = CAKeyframeAnimation(keyPath: "position"), waves = 6
        way.values = (0...waves).map { i -> NSValue in
            let t = CGFloat(i) / CGFloat(waves), off = i == 0 || i == waves ? 0 : sway * first * (i % 2 == 0 ? 1 : -1)
            return NSValue(point: CGPoint(x: a.x + (b.x - a.x) * t + across.x * off, y: a.y + (b.y - a.y) * t + across.y * off))
        }
        way.calculationMode = .cubic
        run(way, on: bit, "way", over: time, from: start, Self.flight)
        if turns != 0 {
            let turn = CABasicAnimation(keyPath: "transform.rotation.z")
            turn.fromValue = 0
            turn.toValue = turns * 2 * .pi
            run(turn, on: bit, "turn", over: time, from: start, Self.flight)
        }
        if fades {
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, alpha, alpha * 0.55, alpha, 0]
            run(fade, on: bit, "fade", over: time, from: start, Self.light)
        }
    }

    private func run(_ animation: CAAnimation, on layer: CALayer, _ key: String, over time: Double, from offset: Double, _ rate: CAFrameRateRange) {
        animation.duration = time
        animation.timeOffset = offset
        animation.repeatCount = .infinity
        animation.preferredFrameRateRange = rate
        layer.add(animation, forKey: key)
    }

    private func loop(_ layer: CALayer, _ key: String, _ values: [CGFloat], over time: Double, from offset: Double = 0) {
        let steps = CAKeyframeAnimation(keyPath: key)
        steps.values = values
        steps.timingFunctions = (1..<values.count).map { _ in CAMediaTimingFunction(name: .easeInEaseOut) }
        run(steps, on: layer, key, over: time, from: offset, Self.light)
    }
}

/// The small pictures the particles are made of.
@MainActor
private enum AmbienceArt {
    private static var kept: [String: [CGImage]] = [:]

    private static func keep(_ key: String, _ make: () -> [CGImage]) -> [CGImage] {
        if let known = kept[key] { return known }
        let fresh = make()
        kept[key] = fresh
        return fresh
    }

    private static func draw(_ side: CGFloat, _ paint: @escaping (inout GraphicsContext, CGRect) -> Void) -> CGImage? {
        let renderer = ImageRenderer(content: Canvas { context, size in paint(&context, CGRect(origin: .zero, size: size)) }.frame(width: side, height: side))
        renderer.scale = 2
        return renderer.cgImage
    }

    /// A soft point with a firm middle: a flake, an ember, dust in the light.
    static func speck(_ tint: UInt32 = 0xFFFFFF) -> CGImage? {
        keep("speck\(tint)") { [draw(24) { c, r in c.fill(Path(ellipseIn: r), with: .radialGradient(Gradient(stops: [.init(color: Color(hex: tint), location: 0), .init(color: Color(hex: tint, alpha: 0.75), location: 0.3), .init(color: Color(hex: tint, alpha: 0), location: 1)]), center: r.center, startRadius: 0, endRadius: r.width / 2)) }].compactMap { $0 } }.first
    }

    static func glow(_ tint: UInt32) -> CGImage? {
        keep("glow\(tint)") { [draw(48) { c, r in c.fill(Path(ellipseIn: r), with: .radialGradient(Gradient(colors: [Color(hex: tint, alpha: 0.75), Color(hex: tint, alpha: 0)]), center: r.center, startRadius: 0, endRadius: r.width / 2)) }].compactMap { $0 } }.first
    }

    /// A drop of light that leaves a tail.
    static var wisp: CGImage? {
        keep("wisp") { [draw(60) { c, r in IslesCraft.wisp(c, r.at(0.5, 0.66), 7) }].compactMap { $0 } }.first
    }

    static func glint(_ tint: UInt32) -> CGImage? {
        keep("glint\(tint)") { [draw(40) { c, r in StarlightCraft.glint(c, r.center, 18, color: Color(hex: tint)) }].compactMap { $0 } }.first
    }

    /// A bit of coloured paper.
    static func scrap(_ tint: UInt32) -> CGImage? {
        keep("scrap\(tint)") { [draw(16) { c, r in c.fill(Path(r.insetBy(dx: 2, dy: 5)), Color(hex: tint)); c.fill(Path(CGRect(x: 2, y: 5, width: 5, height: 6)), .white.opacity(0.35)) }].compactMap { $0 } }.first
    }

    static var goldStar: CGImage? { star(0xE9B23C, 4) }
    static var paleStar: CGImage? { star(0xF7E9C4, 8) }

    private static func star(_ tint: UInt32, _ points: Int) -> CGImage? {
        keep("star\(tint)") { [draw(28) { c, r in c.fill(SkinPath.star(r.center, 13, points: points), Color(hex: tint)) }].compactMap { $0 } }.first
    }

    static func petal(_ tint: UInt32) -> CGImage? {
        keep("petal\(tint)") {
            [draw(30) { c, r in
                var leaf = Path()
                leaf.move(to: r.at(0.08, 0.5))
                leaf.addQuadCurve(to: r.at(0.95, 0.5), control: r.at(0.45, 0.02))
                leaf.addQuadCurve(to: r.at(0.08, 0.5), control: r.at(0.5, 0.86))
                c.fill(leaf, Color(hex: tint))
                c.stroke(SkinPath.line(r.at(0.12, 0.5), r.at(0.8, 0.48)), .white.opacity(0.45), 1.2)
            }].compactMap { $0 }
        }.first
    }

    /// The same small drawing by a hand that never hits the same line twice.
    static func scribble(_ kind: Int, _ mode: AppGameMode) -> [CGImage] {
        keep("scribble\(kind)\(mode.index)") {
            let pens = [MayhemCraft.pink, MayhemCraft.cyan, MayhemCraft.ink], pen = pens[(kind + mode.index) % pens.count]
            return (0..<3).compactMap { take in
                draw(66) { c, r in
                    let o = r.center, seed = 90 + kind * 10 + take
                    switch kind % 8 {
                    case 0: c.marker((0...10).map { CGPoint.dial(o, $0 % 2 == 0 ? 25 : 10, CGFloat($0) * 36) }, 3.4, pen, seed: seed, passes: 1, wobble: 1.8, sharp: true)
                    case 1: MayhemCraft.loop(c, o, 22, 18, 3.4, pen, turns: 3, seed: seed)
                    case 2: MayhemCraft.crown(c, o, 42, 3.6, pen, seed: seed, turn: -8)
                    case 3: MayhemCraft.arrow(c, [r.at(0.12, 0.75), r.at(0.45, 0.35), r.at(0.86, 0.3)], 3.6, pen, head: 13, seed: seed)
                    case 4: MayhemCraft.cross(c, o, 17, 4, pen, seed: seed)
                    case 5: c.marker((0...7).map { CGPoint(x: r.minX + 8 + CGFloat($0) * 7, y: o.y + ($0 % 2 == 0 ? -9 : 9)) }, 3.6, pen, seed: seed, passes: 1, wobble: 1.4, sharp: true)
                    case 6: MayhemCraft.bolt(c, o, 21 + CGFloat(take) * 0.7, pen, seed: seed)
                    default:
                        c.marker((0...12).map { CGPoint.dial(o, 21, CGFloat($0) * 30) }, 3.2, pen, seed: seed, passes: 1, wobble: 1.5)
                        for x in [CGFloat(-7), 7] { c.fill(SkinPath.ragged(o + CGPoint(x: x, y: -5), 2.8, seed: seed), pen) }
                        c.marker([o + CGPoint(x: -9, y: 6), o + CGPoint(x: 0, y: 11), o + CGPoint(x: 10, y: 5)], 3, pen, seed: seed + 3, passes: 1, wobble: 1)
                    }
                }
            }
        }
    }
}

import AppKit
import QuartzCore
import SwiftUI

/// A strip of frames from the game: a poro that breathes, a crane on the wing, a fire.
struct SpriteStrip: Equatable, Sendable {
    let path: String
    let frames: Int
    /// Frames a second while it moves.
    let pace: Double
    /// After one pass it holds its first frame this long. Nought runs on and on.
    var rest: ClosedRange<Double> = 0...0
    /// There and back again instead of round.
    var swings = false

    /// The order in which the frames are shown in one pass.
    var order: [Int] { swings && frames > 2 ? Array(0..<frames) + (1..<frames - 1).reversed() : Array(0..<frames) }
}

/// Plays a strip in Core Animation, at the pace of the drawing and not at that of the screen. It stands still where nothing should move.
struct Sprite: View {
    let strip: SpriteStrip
    var isFlipped = false
    /// Two of the same never move together.
    var seed = 0
    /// The frame that is shown while it stands.
    var still = 0
    @AppStorage(SkinAmbience.storageKey) private var isOn = true
    @Environment(\.skinIsStill) private var isStill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var window

    var body: some View {
        Group {
            if isOn, !isStill, !reduceMotion {
                SpriteSurface(strip: strip, seed: seed, isRunning: window != .inactive && !ProcessInfo.processInfo.isLowPowerModeEnabled)
            } else if let frame = RealmAssets.frame(strip.path, still, of: strip.frames) {
                Image(decorative: frame, scale: 2).resizable().interpolation(.high)
            }
        }
        .scaleEffect(x: isFlipped ? -1 : 1, y: 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SpriteSurface: NSViewRepresentable {
    let strip: SpriteStrip
    let seed: Int
    let isRunning: Bool

    func makeNSView(context: Context) -> SpriteView { SpriteView() }
    func updateNSView(_ view: SpriteView, context: Context) { view.show(strip, seed: seed, isRunning: isRunning) }
}

final class SpriteView: NSView {
    private let sprite = CALayer()
    private var shown: (strip: SpriteStrip, seed: Int)?
    private var isRunning = true

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        sprite.contentsGravity = .resize
        sprite.minificationFilter = .trilinear
        sprite.actions = ["contents": NSNull(), "contentsRect": NSNull(), "bounds": NSNull(), "position": NSNull()]
        layer?.addSublayer(sprite)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ strip: SpriteStrip, seed: Int, isRunning: Bool) {
        if shown?.strip != strip || shown?.seed != seed {
            shown = (strip, seed)
            sprite.contents = RealmAssets.picture(strip.path)
            play()
        }
        guard isRunning != self.isRunning else { return }
        self.isRunning = isRunning
        // The clock stops where it is and goes on from there.
        let now = sprite.convertTime(CACurrentMediaTime(), from: nil)
        if isRunning {
            let stopped = sprite.timeOffset
            sprite.speed = 1
            sprite.timeOffset = 0
            sprite.beginTime = 0
            sprite.beginTime = sprite.convertTime(CACurrentMediaTime(), from: nil) - stopped
        } else {
            sprite.speed = 0
            sprite.timeOffset = now
        }
    }

    override func layout() {
        super.layout()
        sprite.frame = bounds
    }

    /// Animations are dropped when a view leaves its window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { play() }
    }

    private func play() {
        guard let (strip, seed) = shown else { return }
        sprite.removeAllAnimations()
        let wide = 1 / CGFloat(strip.frames)
        func part(_ i: Int) -> NSValue { NSValue(rect: CGRect(x: CGFloat(i) * wide, y: 0, width: wide, height: 1)) }
        sprite.contentsRect = CGRect(x: 0, y: 0, width: wide, height: 1)
        guard window != nil, strip.frames > 1 else { return }
        var random = SkinRandom(seed &* 7 &+ 3)
        let order = strip.order, rest = strip.rest.upperBound > 0 ? Double(random.range(CGFloat(strip.rest.lowerBound), CGFloat(strip.rest.upperBound))) : 0
        let run = Double(order.count) / strip.pace, whole = run + rest
        let play = CAKeyframeAnimation(keyPath: "contentsRect")
        play.values = order.map(part) + (rest > 0 ? [part(order[0])] : [])
        play.keyTimes = order.indices.map { NSNumber(value: Double($0) / strip.pace / whole) } + (rest > 0 ? [NSNumber(value: run / whole)] : []) + [1]
        play.calculationMode = .discrete
        play.duration = whole
        play.repeatCount = .infinity
        play.timeOffset = Double(random.unit()) * whole
        play.isRemovedOnCompletion = false
        let pace = Float(strip.pace)
        play.preferredFrameRateRange = CAFrameRateRange(minimum: min(8, pace), maximum: 30, preferred: max(8, pace))
        sprite.add(play, forKey: "play")
    }
}

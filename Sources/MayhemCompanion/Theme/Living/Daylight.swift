import SwiftUI

/// The hour outside, for the light on the wall. It moves in steps of a few minutes; nothing is drawn in between.
@MainActor
@Observable
final class DayClock {
    static let shared = DayClock()
    static let storageKey = "prismatic.daylight.v1"

    var isOn: Bool = UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true {
        didSet { UserDefaults.standard.set(isOn, forKey: Self.storageKey) }
    }
    private(set) var hour = DayClock.now()
    #if DEBUG
    /// A fixed hour, for pictures.
    var preview: Double?
    #endif

    /// Nil when the look keeps its own even light: switched off, or while a picture of a theme is drawn.
    var shown: Double? {
        #if DEBUG
        if let preview { return preview }
        #endif
        return isOn && !ThemeState.shared.isBorrowed ? hour : nil
    }

    private init() {}

    /// Runs for as long as the window is open.
    func run() async {
        while !Task.isCancelled {
            let next = Self.now()
            if abs(next - hour) > 0.05 { withAnimation(.easeInOut(duration: 2)) { hour = next } }
            try? await Task.sleep(for: .seconds(300))
        }
    }

    private static func now() -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: .now)
        return Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
    }
}

/// What the hour does to a look: the colour of the light, how dark the corners are, and where the sun or the moon stands.
enum Daylight {
    struct Sky {
        /// The colour that falls on everything, and how much of it.
        var tint: UInt32
        var strength: Double
        /// How far the light is gone.
        var dark: Double
    }

    /// Between these hours the light goes over from one to the next.
    private static let hours: [(Double, Sky)] = [
        (0, Sky(tint: 0x24306E, strength: 0.22, dark: 0.30)), (4.5, Sky(tint: 0x2A3678, strength: 0.22, dark: 0.28)), (6.3, Sky(tint: 0xF08A7A, strength: 0.26, dark: 0.10)),
        (8.3, Sky(tint: 0xFFE0A8, strength: 0.14, dark: 0)), (12.5, Sky(tint: 0xFFFFFF, strength: 0.05, dark: 0)), (16.5, Sky(tint: 0xFFE2A0, strength: 0.13, dark: 0)),
        (18.8, Sky(tint: 0xF2743E, strength: 0.30, dark: 0.06)), (20.6, Sky(tint: 0x7A4AA0, strength: 0.26, dark: 0.18)), (22.5, Sky(tint: 0x24306E, strength: 0.22, dark: 0.28)), (24, Sky(tint: 0x24306E, strength: 0.22, dark: 0.30))
    ]

    static func sky(_ hour: Double) -> Sky {
        let hour = min(23.99, max(0, hour)), next = hours.firstIndex { $0.0 > hour } ?? hours.count - 1, (a, from) = hours[max(0, next - 1)], (b, to) = hours[next], t = b > a ? (hour - a) / (b - a) : 0
        func mix(_ shift: UInt32) -> UInt32 { UInt32((Double(from.tint >> shift & 0xFF) * (1 - t) + Double(to.tint >> shift & 0xFF) * t).rounded()) << shift }
        return Sky(tint: mix(16) | mix(8) | mix(0), strength: from.strength + (to.strength - from.strength) * t, dark: from.dark + (to.dark - from.dark) * t)
    }

    static func isNight(_ hour: Double) -> Bool { hour < 6 || hour >= 19 }

    /// Where the sun stands between six and seven in the evening, and the moon in the hours between. From nought in the east to one in the west.
    static func way(_ hour: Double) -> CGFloat { CGFloat(isNight(hour) ? ((hour < 12 ? hour + 24 : hour) - 19) / 11 : (hour - 6) / 13) }

    /// Painted over the ground, below everything else.
    static func paint(_ c: GraphicsContext, _ size: CGSize, _ skin: AppSkin, _ mode: AppGameMode, _ hour: Double?) {
        let r = CGRect(origin: .zero, size: size)
        // The regions have a light of their own. The hour only colours it a little.
        if skin.realm == nil { body(c, r, skin, mode, hour) }
        guard let hour else { return }
        var sky = sky(hour)
        if skin.realm != nil { (sky.strength, sky.dark) = (sky.strength * 0.34, sky.dark * 0.34) }
        let t = way(hour), tint = Color(hex: sky.tint), far = max(size.width, size.height)
        // Light ground is dyed, dark ground is lit.
        if skin.groundIsDark {
            let source = CGPoint(x: size.width * (0.08 + 0.84 * t), y: skin == .bountyBoard ? size.height * 0.2 : -size.height * 0.05)
            c.fill(Path(r), with: .radialGradient(Gradient(stops: [.init(color: tint.opacity(sky.strength * 1.25), location: 0), .init(color: tint.opacity(sky.strength * 0.5), location: 0.45), .init(color: tint.opacity(0), location: 1)]), center: source, startRadius: 0, endRadius: far * 0.85))
            c.fill(Path(r), .black.opacity(sky.dark * 0.62))
        } else {
            var layer = c
            layer.blendMode = .multiply
            layer.fill(Path(r), with: .linearGradient(Gradient(colors: [tint.opacity(sky.strength * 0.95), tint.opacity(sky.strength * 0.40)]), startPoint: r.at(t, 0), endPoint: r.at(1 - t, 1)))
        }
    }

    /// The sun and the moon, where a look has a sky.
    private static func body(_ c: GraphicsContext, _ r: CGRect, _ skin: AppSkin, _ mode: AppGameMode, _ hour: Double?) {
        let night = hour.map(isNight) ?? (mode == .aram), t = hour.map(way) ?? (mode == .arena ? 0.22 : 0.80), k = min(r.width, r.height)
        let p = r.at(0.10 + 0.80 * t, 0.34 - 0.24 * sin(t * .pi))
        switch skin {
        case .roster:
            guard hour != nil else { return }
            let R = k * 0.085
            c.fill(SkinPath.circle(p, R * 4), with: .radialGradient(Gradient(colors: [(night ? Color(hex: 0xBFD3EE) : Color(hex: 0xFFE3A0)).opacity(0.65), .clear]), center: p, startRadius: R * 0.5, endRadius: R * 4))
            c.fill(SkinPath.circle(p, R), night ? Color(hex: 0xF4F8FF) : Color(hex: 0xFFF2C8))
        case .arcana:
            guard hour != nil else { return }
            // Embroidered into the cloth.
            var thread = c
            thread.opacity = 0.34
            if night { ArcanaCraft.moon(thread, p, k * 0.07) } else { ArcanaCraft.sun(thread, p, k * 0.085) }
        default: break
        }
    }
}

/// The same light over a scene that covers the ground.
struct DaylightVeil: View {
    var body: some View {
        let hour = DayClock.shared.shown, skin = AppTheme.skin, mode = ThemeState.shared.mode
        if hour != nil {
            Canvas { c, size in Daylight.paint(c, size, skin, mode, hour) }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

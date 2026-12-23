import SwiftUI

/// Several matches in a row that went the same way. The look comes alive while you win: more petals, more sparks, more paint.
/// After a row of losses it goes quiet.
@MainActor
enum Streak {
    static let storageKey = "prismatic.streak.v1"
    /// From here on it counts.
    static let least = 3

    static var isOn: Bool { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true }

    /// The run on the map that is open, or nought when it is too short to show or switched off. Above nought won, below nought lost.
    static func shown(_ app: AppState) -> Int {
        guard isOn else { return 0 }
        #if DEBUG
        if let preview { return preview }
        #endif
        let run = HubFactsStore.shared.facts(app).streak
        return abs(run) >= least ? run : 0
    }

    #if DEBUG
    static var preview: Int?
    #endif

    /// Share of what usually moves in the background.
    nonisolated static func life(_ run: Int) -> CGFloat { run >= 3 ? min(2.2, 1 + CGFloat(run - 1) * 0.17) : (run <= -3 ? 0.5 : 1) }

    nonisolated static func words(_ run: Int) -> String { "\(HubFacts.word(abs(run))) \(run > 0 ? "wins" : "losses") in a row" }
}

/// Grows up both edges of the window with every win, and lies behind the pages as a warm light. After losses the corners darken instead.
struct StreakLayer: View {
    /// In front of the pages it keeps to the margins, where nothing is written.
    let isFront: Bool
    @Environment(AppState.self) private var app
    @AppStorage(Streak.storageKey) private var isOn = true

    var body: some View {
        let run = isOn ? Streak.shown(app) : 0, skin = AppTheme.skin
        if run != 0, !(isFront && run < 0) {
            StreakFace(run: CGFloat(run), isFront: isFront, skin: skin)
                .animation(.easeInOut(duration: 1.2), value: run)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

private struct StreakFace: View, Animatable {
    nonisolated var run: CGFloat
    let isFront: Bool
    let skin: AppSkin
    nonisolated var animatableData: CGFloat {
        get { run }
        set { run = newValue }
    }

    var body: some View {
        let run = run, isFront = isFront, skin = skin
        Canvas { c, size in
            if isFront {
                for side in [CGFloat(0), 1] {
                    var edge = c
                    // The right side is the left one seen in a mirror.
                    if side == 1 { edge.translateBy(x: size.width, y: 0); edge.scaleBy(x: -1, y: 1) }
                    StreakArt.climb(edge, size.height, size.height * min(0.90, 0.20 + 0.10 * (run - 2)), skin, seed: 3 + Int(side) * 40)
                }
            } else { StreakArt.air(c, size, run) }
        }
    }
}

enum StreakArt {
    /// The air of the room.
    static func air(_ c: GraphicsContext, _ size: CGSize, _ run: CGFloat) {
        let r = CGRect(origin: .zero, size: size)
        if run > 0 {
            let strength = Double(min(0.42, 0.12 + 0.035 * run)), glow = AppTheme.accentFill
            for x in [CGFloat(0), 1] { c.fill(Path(r), with: .radialGradient(Gradient(colors: [glow.opacity(strength), glow.opacity(0)]), center: r.at(x, 1), startRadius: 0, endRadius: max(size.width, size.height) * 0.62)) }
        } else {
            let strength = Double(min(0.46, 0.14 + 0.05 * -run))
            c.fill(Path(r), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(strength)]), center: r.at(0.5, 0.42), startRadius: size.height * 0.30, endRadius: hypot(size.width, size.height) * 0.60))
        }
    }

    /// What climbs up the left edge. `h` is the height of the window, `reach` how far it has come.
    static func climb(_ c: GraphicsContext, _ h: CGFloat, _ reach: CGFloat, _ skin: AppSkin, seed: Int) {
        var random = SkinRandom(seed)
        let top = h - reach
        func each(_ step: CGFloat, _ draw: (CGFloat, Int, CGFloat) -> Void) {
            var y = h - step / 2, i = 0
            // The newest one is still growing.
            while y > top - step { draw(y, i, min(1, max(0, (y - top) / step + 0.5))); y -= step; i += 1 }
        }
        switch skin {
        case .stainedGlass:
            let panes: [UInt32] = [0xC2272D, 0xE9AF38, 0x2D63C6, 0x3E8C55, 0x7D4BC0]
            each(34) { y, i, k in
                let box = CGRect(x: -1, y: y - 17, width: 11, height: 34 * k + 0.5), pane = Path(box)
                c.fill(pane, Color(hex: panes[i % panes.count])); c.fill(pane, with: .linearGradient(Gradient(colors: [.white.opacity(0.5), .clear]), startPoint: box.origin, endPoint: box.at(0, 1))); c.stroke(pane, GlassCraft.lead, 2.4)
            }
        case .arcana:
            c.stroke(SkinPath.line(CGPoint(x: 8, y: h), CGPoint(x: 8, y: top)), ArcanaCraft.gold, 1.2)
            each(40) { y, i, k in
                if i % 4 == 3 { ArcanaCraft.sun(c, CGPoint(x: 8, y: y), 9 * k, face: false, line: 0.8) } else { let star = SkinPath.star(CGPoint(x: 8, y: y), 7.5 * k); c.fill(star, ArcanaCraft.gold); c.stroke(star, ArcanaCraft.ink, 0.9, join: .round) }
            }
        case .bountyBoard:
            each(5) { y, i, k in
                let coin = Path(ellipseIn: CGRect(x: 1 + random.range(-1.2, 1.2), y: y - 3, width: 16, height: 7.4))
                guard k > 0.4 else { return }
                c.fill(coin, Color(hex: i % 3 == 0 ? 0xF1CE70 : 0xD9A940)); c.stroke(coin, Color(hex: 0x4E330A), 1)
            }
        case .inGame:
            let bar = CGRect(x: 0, y: top, width: 5, height: reach)
            c.fill(Path(CGRect(x: 0, y: top - 30, width: 46, height: reach + 30)), with: .linearGradient(Gradient(colors: [Color(hex: 0xFFB43C, alpha: 0.38), Color(hex: 0xFFB43C, alpha: 0)]), startPoint: .zero, endPoint: CGPoint(x: 46, y: 0)))
            c.fill(Path(bar), with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF3C8), Color(hex: 0xE8932F)]), startPoint: bar.origin, endPoint: bar.at(0, 1)))
            each(58) { y, i, k in let tongue = SkinPath.polyline([CGPoint(x: 0, y: y + 22), CGPoint(x: 15 * k, y: y - random.range(4, 18)), CGPoint(x: 6, y: y - 24), CGPoint(x: 0, y: y - 30)], closed: true); c.fill(tongue, Color(hex: 0xFFC65A, alpha: 0.75)) }
        case .mayhem:
            let paints = [MayhemCraft.pink, MayhemCraft.cyan, MayhemCraft.yellow]
            each(46) { y, i, k in
                let paint = paints[i % 3], p = CGPoint(x: random.range(-3, 7), y: y)
                c.fill(SkinPath.ragged(p, random.range(9, 15) * k, seed: seed + i, rough: 3, points: 18), paint)
                c.splat(p, 24 * k, paint, count: 8, seed: seed + i * 3)
                let drip = random.range(14, 44) * k
                c.stroke(SkinPath.line(p, p + CGPoint(x: 0, y: drip)), paint, 3.4, cap: .round); c.fill(SkinPath.circle(p + CGPoint(x: 0, y: drip), 2.8), paint)
            }
        case .roster:
            c.fill(Path(CGRect(x: 0, y: 0, width: 5, height: h)), RosterCraft.navy); c.fill(Path(CGRect(x: 0, y: top, width: 5, height: reach)), RosterCraft.gold)
        default: if let realm = skin.realm { RealmStreak.climb(c, h, reach, realm, seed: seed) }
        }
    }
}

/// "5 wins", next to the name of the app.
struct StreakBadge: View {
    @Environment(AppState.self) private var app
    @AppStorage(Streak.storageKey) private var isOn = true

    var body: some View {
        let run = isOn ? Streak.shown(app) : 0
        if run != 0 {
            EditorialTag("\(abs(run)) \(run > 0 ? "wins" : "losses")", color: run > 0 ? AppTheme.accent : AppTheme.loss, filled: run > 0)
                .fixedSize()
                .help("\(Streak.words(run)) \(HubFacts(mode: app.selectedMode).place)")
                .accessibilityLabel(Streak.words(run))
        }
    }
}

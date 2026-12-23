import Foundation

/// What the app has a sound for.
enum AppSound: String, CaseIterable, Sendable {
    /// A match was found.
    case found
    /// A champion of the swap order lies on the bench.
    case bench
    /// A champion changed hands.
    case swap
    case victory, defeat
}

/// Makes the sounds of a look from nothing but numbers: struck glass, plucked strings, wind, drums and horns.
/// No recordings ship with the app.
struct SoundForge {
    static let rate = 44_100.0
    private(set) var left: [Float]
    private(set) var right: [Float]
    private var random = SplitMix(seed: 7)

    private struct SplitMix {
        var seed: UInt64
        mutating func next() -> Double {
            seed &+= 0x9E37_79B9_7F4A_7C15
            var z = seed
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
        }
        mutating func noise() -> Double { next() * 2 - 1 }
    }

    private init(seconds: Double) {
        left = [Float](repeating: 0, count: Int(seconds * Self.rate))
        right = left
    }

    private static func pitch(_ note: Double) -> Double { 440 * pow(2, (note - 69) / 12) }

    private mutating func add(_ i: Int, _ v: Double, _ pan: Double) {
        guard i >= 0, i < left.count else { return }
        left[i] += Float(v * (1 - max(0, pan)))
        right[i] += Float(v * (1 + min(0, pan)))
    }

    // MARK: Instruments

    /// Something struck: every partial has its own pitch, loudness and time to die away.
    private mutating func strike(_ note: Double, at start: Double, _ loud: Double, _ partials: [(ratio: Double, level: Double, fade: Double)], attack: Double = 0.002, pan: Double = 0) {
        let f = Self.pitch(note), from = Int(start * Self.rate)
        for (n, p) in partials.enumerated() where f * p.ratio < 17_000 {
            let step = 2 * .pi * f * p.ratio / Self.rate, count = min(left.count - from, Int(p.fade * 6 * Self.rate))
            guard count > 0 else { continue }
            var angle = Double(n) * 0.7
            for i in 0..<count {
                let t = Double(i) / Self.rate
                add(from + i, sin(angle) * loud * p.level * exp(-t / p.fade) * min(1, t / attack), pan)
                angle += step
            }
        }
    }

    /// A plucked string: a burst of noise that runs round in a loop and loses its edge.
    private mutating func pluck(_ note: Double, at start: Double, _ loud: Double, fade: Double = 1.4, bright: Double = 0.5, drive: Double = 0, pan: Double = 0) {
        // The filter in the loop holds the wave back a little, and a string is rarely a whole number of samples long.
        let blend = 0.5 + 0.42 * bright, period = Self.rate / Self.pitch(note), whole = period - (1 - blend), n = max(2, Int(whole)), rest = whole - Double(n), from = Int(start * Self.rate), count = min(left.count - from, Int(fade * 3 * Self.rate))
        guard count > 0 else { return }
        var line = (0..<n).map { _ in random.noise() }, soft = 0.0
        for i in 0..<n { soft += (line[i] - soft) * (0.16 + 0.50 * bright); line[i] = soft }
        let keep = pow(0.001, period / Self.rate / (fade * 1.6))
        var at = 0, last = 0.0, before = 0.0
        for i in 0..<count {
            let raw = line[at], v = raw * (1 - rest) + before * rest, next = keep * (blend * v + (1 - blend) * last)
            (last, before) = (v, raw)
            line[at] = next
            at = (at + 1) % n
            let out = drive > 0 ? tanh(v * (1 + drive * 9)) * 0.55 : v
            add(from + i, out * loud, pan)
        }
    }

    /// Air: noise through a filter that wanders from one pitch to another.
    private mutating func breath(at start: Double, _ long: Double, _ loud: Double, from f0: Double, to f1: Double, focus: Double = 1.2, rise: Double = 0.4, pan: Double = 0) {
        let from = Int(start * Self.rate), count = min(left.count - from, Int(long * Self.rate))
        guard count > 0 else { return }
        var low = 0.0, band = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count), f = f0 * pow(f1 / f0, t), k = 2 * sin(.pi * min(f, 9000) / Self.rate), damp = 1 / focus
            let high = random.noise() - low - damp * band
            band += k * high
            low += k * band
            let shape = t < rise ? pow(t / rise, 1.6) : pow(1 - (t - rise) / (1 - rise), 1.8)
            add(from + i, band * loud * shape, pan * (t * 2 - 1))
        }
    }

    /// A skin that is hit: the pitch falls away from the blow.
    private mutating func drum(at start: Double, _ loud: Double, from f0: Double = 150, to f1: Double = 52, fade: Double = 0.34, click: Double = 0.3) {
        let from = Int(start * Self.rate), count = min(left.count - from, Int(fade * 6 * Self.rate))
        guard count > 0 else { return }
        var angle = 0.0, soft = 0.0
        for i in 0..<count {
            let t = Double(i) / Self.rate, f = f1 + (f0 - f1) * exp(-t / 0.045)
            angle += 2 * .pi * f / Self.rate
            soft += (random.noise() - soft) * 0.35
            add(from + i, (sin(angle) * exp(-t / fade) + soft * click * exp(-t / 0.014)) * loud * min(1, t / 0.0015), 0)
        }
    }

    /// Brass, a horn or a voice: many partials that open up while the tone swells.
    private mutating func blow(_ note: Double, at start: Double, _ long: Double, _ loud: Double, bright: Double = 0.6, attack: Double = 0.09, wobble: Double = 0.004, isVoice: Bool = false, slide: Double = 0, pan: Double = 0) {
        let f = Self.pitch(note), from = Int(start * Self.rate), count = min(left.count - from, Int(long * Self.rate)), many = min(18, Int(7000 / f))
        guard count > 0, many > 0 else { return }
        var angles = [Double](repeating: 0, count: many)
        for i in 0..<count {
            let t = Double(i) / Self.rate, end = long - t, swell = min(1, t / attack) * min(1, end / (long * 0.42)), open = bright * (0.45 + 0.55 * swell)
            let g = f * pow(2, slide * (t / long) / 12) * (1 + wobble * sin(2 * .pi * 5.2 * t) * min(1, t / 0.4))
            var v = 0.0
            for k in 0..<many {
                angles[k] += 2 * .pi * g * Double(k + 1) / Self.rate
                let h = g * Double(k + 1)
                // A voice has two places where it is loud; brass simply gets duller towards the top.
                let level = isVoice ? (exp(-pow((h - 620) / 260, 2)) + 0.55 * exp(-pow((h - 1080) / 300, 2)) + 0.10 / Double(k + 1)) : pow(open, Double(k) * 0.9) / pow(Double(k + 1), 0.35)
                v += sin(angles[k]) * level
            }
            add(from + i, v * swell * loud * 0.32, pan)
        }
    }

    /// Single ticks, for gears, chains, coins and needles.
    private mutating func ticks(at start: Double, _ count: Int, every gap: Double, _ loud: Double, note: Double, fade: Double = 0.02, spread: Double = 0.2) {
        for i in 0..<count {
            strike(note + random.noise() * 5, at: start + Double(i) * gap + random.next() * gap * spread, loud * (0.6 + 0.4 * random.next()), [(1, 1, fade), (2.76, 0.6, fade * 0.7), (5.4, 0.35, fade * 0.4)], attack: 0.0005, pan: random.noise() * 0.5)
        }
    }

    /// The room it sounds in.
    private mutating func room(_ size: Double, _ wet: Double) {
        for (channel, offset) in [(0, 0), (1, 23)] {
            let dry = channel == 0 ? left : right
            var sum = [Double](repeating: 0, count: dry.count)
            for (n, long) in [1557, 1617, 1491, 1422, 1277, 1356].enumerated() {
                let d = Int(Double(long + offset) * (0.6 + size * 0.9)), back = 0.70 + 0.25 * size
                var line = [Double](repeating: 0, count: d), at = 0, soft = 0.0
                for i in 0..<dry.count {
                    let out = line[at]
                    soft += (out - soft) * 0.62
                    line[at] = Double(dry[i]) + soft * back
                    at = (at + 1) % d
                    sum[i] += out * (n % 2 == 0 ? 1 : -1)
                }
            }
            for d in [225 + offset, 556 + offset] {
                var line = [Double](repeating: 0, count: d), at = 0
                for i in 0..<sum.count { let held = line[at], v = sum[i] + held * 0.5; line[at] = v; sum[i] = held - v * 0.5; at = (at + 1) % d }
            }
            for i in 0..<dry.count { let v = dry[i] + Float(sum[i] * wet * 0.22); if channel == 0 { left[i] = v } else { right[i] = v } }
        }
    }

    /// Even loudness for every sound, no clicks at the ends, nothing below what a speaker can play.
    private mutating func finish(level: Double) {
        func clean(_ s: [Float]) -> [Float] {
            var out = s, x = 0.0, y = 0.0
            for i in s.indices { let v = Double(s[i]); y = 0.9962 * (y + v - x); x = v; out[i] = Float(y) }
            return out
        }
        (left, right) = (clean(left), clean(right))
        // Measured where it is loudest, a quarter of a second at a time.
        let n = Int(Self.rate * 0.25)
        var most = 0.0
        for start in stride(from: 0, to: max(1, left.count - n), by: n / 2) {
            var sum = 0.0
            for i in start..<min(left.count, start + n) { sum += Double(left[i] * left[i] + right[i] * right[i]) / 2 }
            most = max(most, (sum / Double(n)).squareRoot())
        }
        let gain = Float(level / max(0.0001, most)), tail = min(left.count, Int(Self.rate * 0.12))
        for i in left.indices {
            let end = Float(min(1, Double(left.count - 1 - i) / Double(tail)))
            left[i] = tanh(left[i] * gain) * 0.94 * end
            right[i] = tanh(right[i] * gain) * 0.94 * end
        }
    }

    // MARK: The looks

    private static let glass: [(ratio: Double, level: Double, fade: Double)] = [(1, 1, 0.55), (2.32, 0.55, 0.42), (4.25, 0.35, 0.24), (6.63, 0.22, 0.14), (9.38, 0.12, 0.08)]
    private static let bell: [(ratio: Double, level: Double, fade: Double)] = [(0.5, 0.6, 1.7), (1, 1, 1.2), (1.19, 0.55, 0.9), (1.5, 0.4, 0.7), (2, 0.55, 0.6), (2.74, 0.3, 0.35), (3.76, 0.2, 0.2)]
    private static let box: [(ratio: Double, level: Double, fade: Double)] = [(1, 1, 0.42), (3.0, 0.32, 0.16), (6.1, 0.18, 0.07)]
    private static let wood: [(ratio: Double, level: Double, fade: Double)] = [(1, 1, 0.055), (2.7, 0.5, 0.03), (5.2, 0.25, 0.015)]
    private static let brass: [(ratio: Double, level: Double, fade: Double)] = [(1, 1, 0.38), (2.0, 0.6, 0.28), (3.01, 0.42, 0.2), (4.1, 0.28, 0.14), (5.43, 0.2, 0.1)]

    /// One note in the voice of a look.
    private mutating func voice(_ skin: AppSkin, _ note: Double, at t: Double, _ loud: Double, long: Double = 0.5, pan: Double = 0) {
        switch skin {
        case .stainedGlass: strike(note + 12, at: t, loud, Self.glass, pan: pan)
        case .arcana: pluck(note, at: t, loud, fade: 1.1, bright: 0.75, pan: pan); strike(note + 12, at: t, loud * 0.16, Self.box, pan: pan)
        case .bountyBoard: strike(note, at: t, loud, Self.bell, pan: pan)
        case .inGame: blow(note - 12, at: t, max(0.34, long), loud, bright: 0.66, attack: 0.05, pan: pan); strike(note + 12, at: t, loud * 0.12, Self.box, pan: pan)
        case .mayhem: for step in [0.0, 7, 12] { pluck(note - 24 + step, at: t, loud * 0.6, fade: 0.7, bright: 0.85, drive: 1, pan: pan + (step - 7) * 0.04) }
        case .roster: strike(note, at: t, loud, [(1, 1, 0.9), (2, 0.35, 0.6), (3, 0.12, 0.3)], attack: 0.03, pan: pan)
        case .ionia: pluck(note, at: t, loud, fade: 1.5, bright: 0.38, pan: pan); pluck(note + 0.06, at: t + 0.004, loud * 0.4, fade: 1.3, bright: 0.6, pan: -pan)
        case .piltover: strike(note + 12, at: t, loud, Self.brass, pan: pan); strike(note + 24, at: t + 0.012, loud * 0.35, Self.glass, pan: -pan)
        case .shadowIsles: blow(note - 12, at: t, max(0.7, long * 1.5), loud, bright: 0.5, attack: 0.18, wobble: 0.009, isVoice: true, pan: pan)
        case .starGuardian: strike(note + 24, at: t, loud, Self.box, pan: pan); strike(note + 36, at: t + 0.03, loud * 0.28, Self.glass, pan: -pan)
        case .freljord: blow(note - 17, at: t, max(0.55, long * 1.3), loud, bright: 0.55, attack: 0.11, wobble: 0.002, pan: pan); blow(note - 16.92, at: t + 0.01, max(0.55, long * 1.3), loud * 0.6, bright: 0.45, attack: 0.13, wobble: 0.003, pan: -pan)
        }
    }

    /// The noise a look makes when something moves or falls.
    private mutating func body(_ skin: AppSkin, at t: Double, _ loud: Double) {
        switch skin {
        case .stainedGlass: ticks(at: t, 5, every: 0.028, loud * 0.35, note: 100, fade: 0.05)
        case .arcana: for i in 0..<4 { breath(at: t + Double(i) * 0.045, 0.05, loud * 0.8, from: 2600, to: 5200, rise: 0.2, pan: 0.3) }
        case .bountyBoard: strike(50, at: t, loud, Self.wood); ticks(at: t + 0.05, 6, every: 0.045, loud * 0.4, note: 103, fade: 0.07)
        case .inGame: breath(at: t, 0.24, loud * 0.5, from: 700, to: 4200, rise: 0.7); drum(at: t + 0.16, loud * 0.6)
        case .mayhem: breath(at: t, 0.30, loud * 0.7, from: 5200, to: 7400, focus: 0.8, rise: 0.1); drum(at: t, loud, from: 210, to: 60, fade: 0.16, click: 0.9)
        case .roster: drum(at: t, loud, from: 90, to: 44, fade: 0.5, click: 0.12)
        // Panels of a screen, a sheet under the press, the shutter of a camera, a leaf that is turned, a gust over the snow.
        case .ionia: for i in 0..<3 { strike(74 - Double(i) * 3, at: t + Double(i) * 0.085, loud * (0.8 - Double(i) * 0.18), Self.wood, pan: Double(i) * 0.3 - 0.3) }; breath(at: t + 0.02, 0.42, loud * 0.26, from: 900, to: 1700, focus: 4, rise: 0.4)
        case .piltover: breath(at: t, 0.20, loud * 0.5, from: 2400, to: 900, focus: 1.4, rise: 0.3); drum(at: t + 0.17, loud * 0.8, from: 130, to: 66, fade: 0.12, click: 0.7); strike(70, at: t + 0.18, loud * 0.25, Self.brass)
        case .shadowIsles: ticks(at: t, 2, every: 0.075, loud * 0.8, note: 92, fade: 0.018, spread: 0.02); breath(at: t + 0.10, 0.9, loud * 0.38, from: 380, to: 900, focus: 4, rise: 0.5)
        case .starGuardian: breath(at: t, 0.28, loud * 0.42, from: 1800, to: 5200, focus: 1.1, rise: 0.55); for i in 0..<4 { strike(96 + Double([0, 4, 7, 12][i]), at: t + 0.12 + Double(i) * 0.04, loud * 0.24, Self.box, pan: Double(i) * 0.2 - 0.3) }
        case .freljord: breath(at: t, 0.62, loud * 0.55, from: 420, to: 1500, focus: 2.2, rise: 0.45); ticks(at: t + 0.06, 9, every: 0.030, loud * 0.20, note: 104, fade: 0.012, spread: 0.6)
        }
    }

    /// Where a look is at home, and the steps it takes: upwards when it goes well, down when it does not.
    private static func tune(_ skin: AppSkin) -> (home: Double, call: [Double], up: [Double], down: [Double], pace: Double, room: Double, wet: Double) {
        switch skin {
        case .stainedGlass: (62, [0, 7, 12], [0, 4, 7, 12, 16, 19], [12, 10, 7, 3, 0], 0.15, 0.95, 1.1)
        case .arcana: (60, [0, 4, 7, 11, 14], [0, 2, 4, 7, 9, 12, 16], [12, 11, 8, 5, 2], 0.10, 0.6, 0.7)
        case .bountyBoard: (57, [0, 0, 5], [0, 5, 7, 12], [7, 5, 3, 0], 0.22, 0.5, 0.6)
        case .inGame: (64, [0, 5, 9], [0, 5, 9, 12], [9, 8, 5, 1], 0.19, 0.8, 0.8)
        case .mayhem: (64, [0, 3, 5], [0, 3, 5, 7, 12], [6, 5, 3, 0], 0.16, 0.25, 0.3)
        case .roster: (65, [0, 7, 14], [0, 7, 12, 16, 19], [12, 8, 5, 0], 0.24, 1.0, 1.2)
        case .ionia: (62, [0, 2, 7, 9], [0, 2, 5, 7, 9, 12, 14], [12, 8, 7, 3, 0], 0.13, 0.7, 0.8)
        case .piltover: (60, [0, 4, 8, 12], [0, 4, 7, 11, 12, 16], [12, 9, 6, 3], 0.12, 0.45, 0.5)
        case .shadowIsles: (57, [0, 3, 7], [0, 7, 12, 15], [7, 6, 3, -1], 0.34, 1.0, 1.4)
        case .starGuardian: (60, [0, 4, 7, 12, 16], [0, 4, 7, 9, 12, 16, 19, 24], [16, 12, 9, 5, 4], 0.085, 0.75, 0.8)
        case .freljord: (62, [0, 7, 5], [0, 5, 7, 12], [7, 3, 2, 0], 0.30, 0.9, 1.0)
        }
    }

    static func make(_ sound: AppSound, _ skin: AppSkin) -> SoundForge {
        let tune = tune(skin), pace = tune.pace
        var forge: SoundForge
        switch sound {
        case .found:
            // The call, twice; the second time it stays on top.
            forge = SoundForge(seconds: Double(tune.call.count) * pace * 2 + 1.9)
            for round in 0..<2 {
                let t = Double(round) * (Double(tune.call.count) * pace + 0.12)
                if round == 0 { forge.body(skin, at: 0, 0.5) }
                for (i, step) in tune.call.enumerated() { forge.voice(skin, tune.home + step + (round == 1 && i == tune.call.count - 1 ? 5 : 0), at: t + Double(i) * pace, 0.62 + 0.12 * Double(round), long: i == tune.call.count - 1 ? 0.7 : pace * 1.6, pan: Double(i) * 0.24 - 0.3) }
            }
        case .bench:
            forge = SoundForge(seconds: 1.3)
            forge.body(skin, at: 0, 0.35)
            forge.voice(skin, tune.home + tune.up[1], at: 0.05, 0.6, long: 0.3, pan: -0.2)
            forge.voice(skin, tune.home + tune.up[2] + 5, at: 0.05 + max(0.09, pace * 0.7), 0.7, long: 0.45, pan: 0.2)
        case .swap:
            forge = SoundForge(seconds: 0.95)
            forge.body(skin, at: 0.02, 0.8)
            forge.voice(skin, tune.home + tune.up[0] + 7, at: 0.14, 0.42, long: 0.3)
        case .victory:
            let run = Double(tune.up.count) * pace
            forge = SoundForge(seconds: run + 3.0)
            forge.body(skin, at: 0, 0.7)
            for (i, step) in tune.up.enumerated() { forge.voice(skin, tune.home + step, at: 0.10 + Double(i) * pace, 0.60, long: pace * 1.8, pan: Double(i % 3) * 0.3 - 0.3) }
            // And all of it together.
            for (i, step) in [0.0, 4, 7, 12].enumerated() { forge.voice(skin, tune.home + step + (skin == .shadowIsles || skin == .mayhem ? (i == 1 ? -1 : 0) : 0), at: 0.18 + run, 0.46, long: 1.5, pan: Double(i) * 0.3 - 0.45) }
            forge.body(skin, at: 0.18 + run, 0.6)
        case .defeat:
            let slow = pace * 1.7
            forge = SoundForge(seconds: Double(tune.down.count) * slow + 2.6)
            for (i, step) in tune.down.enumerated() { forge.voice(skin, tune.home + step - 5, at: 0.05 + Double(i) * slow, 0.55 - 0.05 * Double(i), long: slow * 1.8, pan: 0.3 - Double(i) * 0.15) }
            forge.drum(at: 0.05 + Double(tune.down.count) * slow, 0.55, from: 84, to: 40, fade: 0.6, click: 0.1)
            forge.voice(skin, tune.home - 17 + tune.down.last!, at: 0.05 + Double(tune.down.count) * slow, 0.42, long: 1.3)
        }
        forge.room(tune.room, tune.wet)
        forge.finish(level: sound == .swap ? 0.15 : 0.20)
        return forge
    }

    /// As a sound file in memory.
    var file: Data {
        let count = left.count
        var data = Data(capacity: 44 + count * 4)
        func put(_ text: String) { data.append(contentsOf: Array(text.utf8)) }
        func put32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { data.append(contentsOf: $0) } }
        func put16(_ v: Int) { withUnsafeBytes(of: UInt16(truncatingIfNeeded: v).littleEndian) { data.append(contentsOf: $0) } }
        put("RIFF"); put32(36 + count * 4); put("WAVEfmt "); put32(16); put16(1); put16(2); put32(Int(Self.rate)); put32(Int(Self.rate) * 4); put16(4); put16(16); put("data"); put32(count * 4)
        for i in 0..<count { put16(Int((left[i] * 32_000).rounded())); put16(Int((right[i] * 32_000).rounded())) }
        return data
    }
}

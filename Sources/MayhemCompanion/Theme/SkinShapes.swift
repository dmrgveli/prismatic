import InkEngine
import SwiftUI

/// Small repeatable random source, so a torn edge or a crooked line looks the same every time it is drawn.
struct SkinRandom {
    private var state: UInt64

    init(_ seed: Int) {
        state = UInt64(bitPattern: Int64(seed)) &* 0x9E37_79B9_7F4A_7C15 ^ 0xD1B5_4A32_D192_ED03
        if state == 0 { state = 1 }
        for _ in 0..<3 { _ = unit() }
    }

    mutating func unit() -> CGFloat {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return CGFloat(state % 1_000_003) / 1_000_003
    }

    mutating func range(_ low: CGFloat, _ high: CGFloat) -> CGFloat { low + (high - low) * unit() }

    mutating func pick<T>(_ options: [T]) -> T { options[min(options.count - 1, Int(unit() * CGFloat(options.count)))] }
}

/// Hands every plate its own number once, so neighbours do not get the same tear.
enum SkinSeed {
    private static let counter = Counter()
    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 100
        func next() -> Int {
            lock.lock()
            defer { lock.unlock() }
            value &+= 1
            return value
        }
    }

    static func next() -> Int { counter.next() }
}

func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }

extension CGPoint {
    /// A point on a circle. Zero degrees is twelve o'clock, clockwise.
    static func dial(_ center: CGPoint, _ radius: CGFloat, _ degrees: CGFloat) -> CGPoint {
        let a = (degrees - 90) * .pi / 180
        return CGPoint(x: center.x + radius * cos(a), y: center.y + radius * sin(a))
    }
}

extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
    init(center: CGPoint, radius: CGFloat) { self.init(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2) }
    func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: minX + width * x, y: minY + height * y) }
}

/// The outlines the skins are built from.
enum SkinPath {
    static func circle(_ center: CGPoint, _ radius: CGFloat) -> Path { Path(ellipseIn: CGRect(center: center, radius: radius)) }

    static func line(_ points: CGPoint...) -> Path { polyline(points) }

    static func polyline(_ points: [CGPoint], closed: Bool = false) -> Path {
        var path = Path()
        path.addLines(points)
        if closed { path.closeSubpath() }
        return path
    }

    /// A pointed church window. `curve` above 0.5: the larger, the steeper the point.
    static func lancet(_ r: CGRect, curve: CGFloat = 0.7) -> Path {
        let radius = r.width * curve, c = radius - r.width / 2
        let spring = min(r.height, (radius * radius - c * c).squareRoot())
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + spring))
        let top = atan2(spring, c)
        path.addArc(center: CGPoint(x: r.minX + radius, y: r.minY + spring), radius: radius, startAngle: .radians(.pi), endAngle: .radians(.pi + top), clockwise: false)
        path.addArc(center: CGPoint(x: r.maxX - radius, y: r.minY + spring), radius: radius, startAngle: .radians(-top), endAngle: .zero, clockwise: false)
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        path.closeSubpath()
        return path
    }

    /// One petal of a rose window between two radii.
    static func petal(_ center: CGPoint, inner r0: CGFloat, outer r1: CGFloat, angle: CGFloat, half: CGFloat, gap: CGFloat = 3.2) -> Path {
        func spread(_ r: CGFloat) -> CGFloat { asin(min(0.99, max(0.02, (half * .pi / 180 * r - gap) / r))) * 180 / .pi }
        let w0 = spread(r0), w1 = spread(r1), cap = r1 * sin(w1 * .pi / 180)
        var path = Path()
        path.move(to: .dial(center, r0, angle - w0))
        path.addLine(to: .dial(center, r1, angle - w1))
        let tip = CGPoint.dial(center, r1 * cos(w1 * .pi / 180), angle)
        path.addArc(center: tip, radius: cap, startAngle: .degrees(angle - 180), endAngle: .degrees(angle), clockwise: false)
        path.addLine(to: .dial(center, r0, angle + w0))
        path.addArc(center: center, radius: r0, startAngle: .degrees(angle + w0 - 90), endAngle: .degrees(angle - w0 - 90), clockwise: true)
        path.closeSubpath()
        return path
    }

    /// A piece of a ring with an even gap to its neighbours.
    static func wedge(_ center: CGPoint, inner r0: CGFloat, outer r1: CGFloat, angle: CGFloat, half: CGFloat, gap: CGFloat = 3) -> Path {
        guard r1 > r0, r0 > 0 else { return Path() }
        let w0 = max(0.5, half - gap / r0 * 180 / .pi), w1 = max(0.5, half - gap / r1 * 180 / .pi)
        var path = Path()
        path.addArc(center: center, radius: r1, startAngle: .degrees(angle - w1 - 90), endAngle: .degrees(angle + w1 - 90), clockwise: false)
        path.addArc(center: center, radius: r0, startAngle: .degrees(angle + w0 - 90), endAngle: .degrees(angle - w0 - 90), clockwise: true)
        path.closeSubpath()
        return path
    }

    /// Corners cut off, the way the game frames its panels.
    static func cut(_ r: CGRect, _ c: CGFloat) -> Path {
        let c = min(c, r.width / 2, r.height / 2)
        return polyline([
            CGPoint(x: r.minX + c, y: r.minY), CGPoint(x: r.maxX - c, y: r.minY), CGPoint(x: r.maxX, y: r.minY + c), CGPoint(x: r.maxX, y: r.maxY - c),
            CGPoint(x: r.maxX - c, y: r.maxY), CGPoint(x: r.minX + c, y: r.maxY), CGPoint(x: r.minX, y: r.maxY - c), CGPoint(x: r.minX, y: r.minY + c)
        ], closed: true)
    }

    /// Paper torn by hand. `tears` takes a corner off: 0 top left, 1 top right, 2 bottom right, 3 bottom left.
    static func torn(_ r: CGRect, seed: Int, rough: CGFloat = 1.6, step: CGFloat = 8, tears: [Int: CGFloat] = [:]) -> Path {
        var random = SkinRandom(seed)
        var points: [CGPoint] = []
        func run(_ a: CGPoint, _ b: CGPoint) {
            let d = b - a, length = max(1, hypot(d.x, d.y)), n = max(2, Int(length / step))
            let normal = CGPoint(x: -d.y / length, y: d.x / length)
            var drift: CGFloat = 0
            for i in 0..<n {
                drift = drift * 0.6 + random.range(-1, 1) * rough * 0.8
                let nick = random.unit() < 0.022 ? random.range(rough * 2, rough * 4.5) : 0
                points.append(a + d * (CGFloat(i) / CGFloat(n)) + normal * (drift + nick))
            }
        }
        let corners = [r.origin, CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        func toward(_ a: CGPoint, _ b: CGPoint, _ d: CGFloat) -> CGPoint {
            let v = b - a, l = max(1, hypot(v.x, v.y))
            return a + v * (min(d, l / 2) / l)
        }
        for i in 0..<4 {
            var a = corners[i]
            let b = corners[(i + 1) % 4]
            if let d = tears[i] {
                let start = toward(a, corners[(i + 3) % 4], d), end = toward(a, b, d * 1.25)
                run(start, end)
                a = end
            }
            run(a, tears[(i + 1) % 4].map { toward(b, a, $0) } ?? b)
        }
        return polyline(points, closed: true)
    }

    /// A strip of tape: straight long sides, ripped short ends.
    static func tape(_ r: CGRect, seed: Int) -> Path {
        var random = SkinRandom(seed)
        let n = max(3, Int(r.height / 5)), bite = r.height < 32 ? min(1.7, r.height * 0.08) : min(3.4, r.height * 0.1)
        var points: [CGPoint] = []
        for i in 0...n { points.append(CGPoint(x: r.minX + random.range(-bite, bite) + (i % 2 == 0 ? -bite : bite) * 0.8, y: r.maxY - r.height * CGFloat(i) / CGFloat(n))) }
        for i in 0...n { points.append(CGPoint(x: r.maxX + random.range(-bite, bite) + (i % 2 == 0 ? -bite : bite) * 0.8, y: r.minY + r.height * CGFloat(i) / CGFloat(n))) }
        return polyline(points, closed: true)
    }

    /// A curve through every point.
    static func smooth(_ p: [CGPoint]) -> Path {
        guard p.count > 1 else { return Path() }
        var path = Path()
        path.move(to: p[0])
        for i in 0..<p.count - 1 {
            let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
            path.addCurve(to: c, control1: b + (c - a) * (1 / 6), control2: c - (d - b) * (1 / 6))
        }
        return path
    }

    static func jitter(_ p: [CGPoint], _ amount: CGFloat, _ random: inout SkinRandom) -> [CGPoint] {
        p.map { CGPoint(x: $0.x + random.range(-amount, amount), y: $0.y + random.range(-amount, amount)) }
    }

    /// A line drawn freehand.
    static func freehand(_ a: CGPoint, _ b: CGPoint, seed: Int, wobble: CGFloat = 1.6) -> Path {
        var random = SkinRandom(seed)
        let d = b - a, n = max(2, min(9, Int(hypot(d.x, d.y) / 60) + 2))
        return smooth(jitter((0...n).map { a + d * (CGFloat($0) / CGFloat(n)) }, wobble, &random))
    }

    /// A box drawn freehand in one go; the end misses the start a little.
    static func freehandBox(_ r: CGRect, seed: Int, wobble: CGFloat = 1.5) -> Path {
        var random = SkinRandom(seed)
        let over = min(5, min(r.width, r.height) * 0.1)
        var path = Path()
        let c = [
            CGPoint(x: r.minX - random.range(0, over), y: r.minY + random.range(-1, 1)), CGPoint(x: r.maxX, y: r.minY),
            CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.minY - random.range(0, over))
        ]
        for i in 0..<4 {
            let part = freehand(c[i], c[i + 1], seed: seed &+ i &* 31, wobble: wobble)
            i == 0 ? path.addPath(part) : path.addPath(part)
        }
        return path
    }

    static func star(_ center: CGPoint, _ radius: CGFloat, points: Int = 4, waist: CGFloat = 0.34, turn: CGFloat = 0) -> Path {
        polyline((0..<points * 2).map { .dial(center, $0 % 2 == 0 ? radius : radius * waist, turn + CGFloat($0) * 180 / CGFloat(points)) }, closed: true)
    }

    static func diamond(_ center: CGPoint, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        polyline([CGPoint(x: center.x, y: center.y - ry), CGPoint(x: center.x + rx, y: center.y), CGPoint(x: center.x, y: center.y + ry), CGPoint(x: center.x - rx, y: center.y)], closed: true)
    }

    static func crescent(_ c: CGPoint, _ r: CGFloat) -> Path {
        // The outer edge runs from the upper horn around the left to the lower horn, the inner edge comes back.
        var path = Path()
        path.addArc(center: c, radius: r, startAngle: .degrees(-65), endAngle: .degrees(65), clockwise: true)
        let horn = CGPoint(x: c.x + r * cos(65 * .pi / 180), y: c.y + r * sin(65 * .pi / 180))
        path.addArc(center: CGPoint(x: horn.x + r * 0.42, y: c.y), radius: hypot(r * 0.42, r * sin(65 * .pi / 180)), startAngle: .radians(Double(atan2(r * sin(65 * .pi / 180), -r * 0.42))), endAngle: .radians(Double(-atan2(r * sin(65 * .pi / 180), -r * 0.42))), clockwise: false)
        path.closeSubpath()
        return path
    }

    static func ragged(_ center: CGPoint, _ radius: CGFloat, seed: Int, rough: CGFloat = 1.6, points: Int = 28) -> Path {
        var random = SkinRandom(seed)
        return polyline((0..<points).map { .dial(center, radius + random.range(-rough, rough), CGFloat($0) * 360 / CGFloat(points)) }, closed: true)
    }
}

// MARK: - Painting helpers

extension GraphicsContext {
    mutating func rotateAround(_ p: CGPoint, _ degrees: Double) {
        translateBy(x: p.x, y: p.y)
        rotate(by: .degrees(degrees))
        translateBy(x: -p.x, y: -p.y)
    }

    /// Draws through a wear pattern, so flat colour turns into felt pen, paint or stamp ink.
    func worn(_ mask: InkMask, in bounds: CGRect, _ draw: (inout GraphicsContext) -> Void) {
        drawLayer { layer in
            draw(&layer)
            layer.blendMode = .destinationIn
            let tile = SkinMasks.image(mask)
            layer.fill(Path(bounds.insetBy(dx: -40, dy: -40)), with: .tiledImage(tile, origin: CGPoint(x: bounds.minX.rounded(), y: bounds.minY.rounded()), scale: 1))
        }
    }

    /// A line of felt pen: two passes that do not quite meet.
    func marker(_ points: [CGPoint], _ width: CGFloat, _ color: Color, seed: Int, passes: Int = 2, wobble: CGFloat = 1.6, sharp: Bool = false) {
        guard let first = points.first else { return }
        let bounds = points.reduce(CGRect(origin: first, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }.insetBy(dx: -width * 2, dy: -width * 2)
        worn(.marker, in: bounds) { layer in
            var random = SkinRandom(seed)
            for pass in 0..<passes {
                let p = SkinPath.jitter(points, wobble, &random)
                layer.stroke(
                    sharp ? SkinPath.polyline(p) : SkinPath.smooth(p), with: .color(color),
                    style: StrokeStyle(lineWidth: width * (pass == 0 ? 1 : random.range(0.35, 0.7)), lineCap: .round, lineJoin: .round)
                )
            }
        }
    }

    /// A big loaded brush going back and forth.
    func swash(_ r: CGRect, strokes: Int, _ color: Color, seed: Int, slant: CGFloat = 0.08) {
        worn(.paint, in: r.insetBy(dx: -30, dy: -30)) { layer in
            var random = SkinRandom(seed)
            var points: [CGPoint] = []
            let step = r.height / CGFloat(max(1, strokes)), loose = min(22, r.width * 0.05)
            for i in 0..<max(1, strokes) {
                let y = r.minY + step * (CGFloat(i) + 0.5)
                let (a, b) = i % 2 == 0 ? (r.minX, r.maxX) : (r.maxX, r.minX)
                points.append(CGPoint(x: a + random.range(-loose, loose), y: y - (a - r.minX) * slant))
                points.append(CGPoint(x: b + random.range(-loose, loose), y: y - (b - r.minX) * slant + random.range(-3, 3)))
            }
            // Bristles: several narrower strokes side by side leave a frayed edge.
            let width = step * 1.24
            for k in 0..<5 {
                let shift = CGPoint(x: random.range(-7, 7), y: (CGFloat(k) - 2) * width * 0.14)
                layer.stroke(SkinPath.polyline(points.map { $0 + shift }), with: .color(color), style: StrokeStyle(lineWidth: width * 0.62, lineCap: .round, lineJoin: .round))
            }
        }
    }

    func splat(_ center: CGPoint, _ radius: CGFloat, _ color: Color, count: Int = 16, seed: Int) {
        var random = SkinRandom(seed)
        for _ in 0..<count {
            let d = random.range(0.2, 1), a = random.range(0, 360)
            fill(SkinPath.circle(.dial(center, d * radius, a), random.range(1, 5.4) * (1.25 - d) * min(1.2, radius / 60 + 0.3)), with: .color(color))
        }
    }

    func texture(_ texture: SkinTexture, in path: Path, bounds: CGRect, opacity: Double = 1, seed: Int = 0, tint: UInt32? = nil, mode: GraphicsContext.BlendMode? = nil) {
        var layer = self
        layer.clip(to: path)
        if let mode { layer.blendMode = mode }
        layer.opacity *= opacity
        let image = texture.nsImage(tint: tint)
        // Drawn at its own size when it covers the plate, from a different spot for every plate; stretched when it is too small.
        let natural = CGSize(width: image.size.width * 2, height: image.size.height * 2)
        let scale = max(1, bounds.width / natural.width, bounds.height / natural.height)
        let size = CGSize(width: natural.width * scale, height: natural.height * scale)
        var random = SkinRandom(seed &+ 5)
        let origin = CGPoint(x: bounds.minX - (size.width - bounds.width) * (seed == 0 ? 0.5 : random.unit()), y: bounds.minY - (size.height - bounds.height) * (seed == 0 ? 0 : random.unit()))
        layer.draw(Image(nsImage: image), in: CGRect(origin: origin, size: size))
    }

    /// Darkens a sheet toward its edge.
    func rim(_ path: Path, _ color: Color, width: CGFloat, blur: CGFloat) {
        drawLayer { layer in
            layer.clip(to: path)
            layer.addFilter(.blur(radius: blur))
            layer.stroke(path, with: .color(color), lineWidth: width)
        }
    }

    func shadow(_ path: Path, _ color: Color, blur: CGFloat, x: CGFloat = 0, y: CGFloat) {
        drawLayer { layer in
            layer.addFilter(.blur(radius: blur))
            layer.fill(path.offsetBy(dx: x, dy: y), with: .color(color))
        }
    }

    func stroke(_ path: Path, _ color: Color, _ width: CGFloat, dash: [CGFloat] = [], phase: CGFloat = 0, cap: CGLineCap = .butt, join: CGLineJoin = .miter) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: cap, lineJoin: join, dash: dash, dashPhase: phase))
    }

    func fill(_ path: Path, _ color: Color) { fill(path, with: .color(color)) }

    /// A colour as it looks on light or dark ground, whatever ground is being drawn on.
    func fixed(_ color: Color, _ scheme: ColorScheme) -> Color {
        var values = environment
        values.colorScheme = scheme
        return Color(color.resolve(in: values))
    }
}

/// The wear patterns as images, made once.
enum SkinMasks {
    private static let table: [InkMask: Image] = Dictionary(uniqueKeysWithValues: InkMask.allCases.compactMap { kind in
        InkEngine.mask(kind).map { (kind, Image(decorative: $0, scale: 2)) }
    })

    static func image(_ mask: InkMask) -> Image { table[mask] ?? Image(systemName: "square.fill") }

    /// Takes a quarter of a second the first time. The app does it while it starts, away from the main thread.
    static func prepare() { Task.detached(priority: .userInitiated) { _ = table.count } }
}

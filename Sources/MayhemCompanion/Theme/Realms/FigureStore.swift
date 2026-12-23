import AppKit
import CryptoKit
import ImageIO
import InkEngine
import SwiftUI
import UniformTypeIdentifiers

/// Where a champion is in the splash. Everything in splash pixels, measured from the top left.
struct FigureShape: Equatable, Sendable {
    let face: CGPoint
    /// Roughly the height of the head.
    let faceSize: CGFloat
    let outline: FigureOutline

    static let splash = CGSize(width: 1215, height: 717)
    /// For somebody nobody has measured yet.
    static let unknown = FigureShape(face: CGPoint(x: 668, y: 194), faceSize: 122, outline: FigureOutline(box: CGRect(x: 240, y: 30, width: 800, height: 687), rows: []))

    /// The painter's picture ends above the figure and leaves a straight edge.
    var isCutAbove: Bool { outline.box.minY < 6 && (outline.rows.first.flatMap { $0 }.map { $0.upperBound - $0.lowerBound > 120 } ?? false) }

    /// The picture is cut to this. It is a little larger than the champion, for borders and halos.
    var frame: CGRect { outline.box.insetBy(dx: -18, dy: -18).intersection(CGRect(origin: .zero, size: Self.splash).insetBy(dx: -22, dy: -22)) }

    /// How far the figure reaches to the left and to the right between two heights. Nil where it is not.
    func reach(_ from: CGFloat, _ to: CGFloat) -> ClosedRange<CGFloat>? {
        let step = Self.splash.height / CGFloat(FigureOutline.rowCount), a = Int((from / step).rounded(.down)), b = Int((to / step).rounded(.down))
        guard a <= b else { return nil }
        let rows = (a...b).compactMap { outline.rows.indices.contains($0) ? outline.rows[$0] : nil }
        guard let left = rows.map(\.lowerBound).min(), let right = rows.map(\.upperBound).max() else { return nil }
        return CGFloat(left)...CGFloat(right)
    }
}

/// Cuts champions out of their splash and works them over for a region: by the fire, in pigment, as a sticker, in five inks.
/// The outlines of all champions ship with the app; for a new one the outline is found on the Mac.
final class FigureStore: @unchecked Sendable {
    static let shared = FigureStore()

    struct Request: Hashable, Sendable {
        let alias: String
        let splash: URL
        let portrait: URL?
        let look: FigureLook
        /// Two for something large, one for the rest.
        let k: Int
        var inks = 0
        var key: String { "figure|\(alias)|\(splash.lastPathComponent)|\(look.rawValue)|\(k)|\(inks)" }
    }

    private struct Entry: Codable { var face: [Double]; var box: [Double]; var hash: String?; var rows: [Double] }

    private let memory = NSCache<NSString, NSImage>()
    private let lock = NSLock()
    private let folder: URL?
    private let gate = ArtGate(width: 2)
    private let queue = DispatchQueue(label: "prismatic.figures", qos: .userInitiated, attributes: .concurrent)
    private var shapes: [String: FigureShape] = [:]
    private var prints: [String: UInt64] = [:]
    /// Champions measured on this Mac.
    private var found: [String: Entry]

    private init() {
        memory.countLimit = 160
        memory.totalCostLimit = 150 * 1024 * 1024
        folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("PrismaticSkinArt/v\(InkEngine.version)", isDirectory: true)
        if let folder { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let shipped = SkinResources.url("Realms/figures.json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
        found = folder.flatMap { try? Data(contentsOf: $0.appendingPathComponent("figures.json")) }.flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
        for (name, entry) in shipped.merging(found, uniquingKeysWith: { _, own in own }) {
            shapes[name.lowercased()] = Self.shape(entry)
            if let hash = entry.hash, found[name] == nil { prints[name.lowercased()] = UInt64(hash, radix: 16) }
        }
    }

    private static func shape(_ e: Entry) -> FigureShape? {
        guard e.face.count >= 3, e.box.count == 4 else { return nil }
        var rows: [ClosedRange<Double>?] = []
        for i in stride(from: 0, to: e.rows.count - 1, by: 2) { rows.append(e.rows[i] < 0 || e.rows[i + 1] < e.rows[i] ? nil : e.rows[i]...e.rows[i + 1]) }
        return FigureShape(face: CGPoint(x: e.face[0], y: e.face[1]), faceSize: e.face[2], outline: FigureOutline(box: CGRect(x: e.box[0], y: e.box[1], width: e.box[2] - e.box[0], height: e.box[3] - e.box[1]), rows: rows))
    }

    /// Known at once for every champion that shipped with the app.
    func shape(_ champion: ChampionSummary?) -> FigureShape {
        guard let champion else { return .unknown }
        return lock.withLock { shapes[champion.alias.lowercased()] } ?? .unknown
    }

    /// The same, found by the picture: "LeeSin_0.jpg".
    func shape(splash: URL) -> FigureShape? {
        guard let alias = splash.lastPathComponent.split(separator: "_").first?.lowercased() else { return nil }
        return lock.withLock { shapes[alias] }
    }

    func cached(_ request: Request) -> NSImage? { memory.object(forKey: request.key as NSString) }
    func letGo() { memory.removeAllObjects() }
    func holdLittle(_ little: Bool) { memory.totalCostLimit = (little ? 20 : 150) * 1024 * 1024 }

    func picture(_ request: Request) async -> NSImage? {
        if let known = cached(request) { return known }
        if let stored = await stored(request.key) { return stored }
        await gate.enter()
        defer { Task { await gate.leave() } }
        if let known = cached(request) { return known }
        guard let (splash, mask, shape) = await cut(request.alias, request.splash, request.portrait), !Task.isCancelled else { return nil }
        let result = await onQueue { Press.shared.figure(splash: splash, mask: mask, look: request.look, box: shape.frame, k: CGFloat(request.k), inks: request.inks) }
        guard let result else { return nil }
        keep(result, request.key)
        return remember(result, request.key)
    }

    /// The splash, the mask that belongs to it and the measures of the figure.
    func cut(_ alias: String, _ url: URL, _ portrait: URL?) async -> (CGImage, CGImage, FigureShape)? {
        guard let splash = await RemoteImageMemoryCache.shared.loadImage(from: url)?.pixels else { return nil }
        let name = alias.lowercased(), (known, print) = lock.withLock { (shapes[name], prints[name]) }
        // Riot repaints a champion now and then. Then the outline that shipped no longer fits.
        let isSame = print.map { ($0 ^ InkEngine.fingerprint(splash)).nonzeroBitCount <= 10 } ?? false
        if isSame, let known, let mask = await onQueue({ Self.read(SkinResources.url("Realms/Figures/\(alias).heic")) }) { return (splash, mask, known) }
        let own = folder?.appendingPathComponent("mask-\(alias).png")
        if lock.withLock({ found[alias] != nil }), let known, let mask = await onQueue({ Self.read(own) }) { return (splash, mask, known) }
        guard let mask = await onQueue({ InkEngine.findMask(splash) }), let outline = InkEngine.outline(mask) else { return nil }
        let icon = portrait == nil ? nil : await RemoteImageMemoryCache.shared.loadImage(from: portrait!)?.pixels
        let focus = await onQueue { icon.flatMap { InkEngine.findFocus(splash: splash, portrait: $0) } }
        let box = outline.box
        var face: [Double] = [box.midX, box.minY + box.height * 0.18, max(90, box.height * 0.17)]
        if let focus, focus.confidence > 0 { face = [focus.x, focus.y, focus.size] }
        var rows: [Double] = []
        for row in outline.rows { rows += row.map { [$0.lowerBound, $0.upperBound] } ?? [-1, -1] }
        let entry = Entry(face: face, box: [box.minX, box.minY, box.maxX, box.maxY], hash: nil, rows: rows)
        let snapshot = lock.withLock { () -> [String: Entry] in
            found[alias] = entry
            shapes[name] = Self.shape(entry)
            return found
        }
        if let folder {
            queue.async(qos: .utility) {
                if let own { Self.write(mask, own, .png) }
                try? JSONEncoder().encode(snapshot).write(to: folder.appendingPathComponent("figures.json"), options: .atomic)
            }
        }
        return Self.shape(entry).map { (splash, mask, $0) }
    }

    /// Any other picture that takes a while to make: made once, kept in memory and on disk.
    func make(_ key: String, _ work: @escaping @Sendable () async -> CGImage?) async -> NSImage? {
        if let known = memory.object(forKey: key as NSString) { return known }
        if let stored = await stored(key) { return stored }
        await gate.enter()
        defer { Task { await gate.leave() } }
        guard let result = await work(), !Task.isCancelled else { return nil }
        keep(result, key)
        return remember(result, key)
    }

    func made(_ key: String) -> NSImage? { memory.object(forKey: key as NSString) }

    // MARK: Disk

    private func remember(_ picture: CGImage, _ key: String) -> NSImage {
        let image = NSImage(cgImage: picture, size: NSSize(width: picture.width, height: picture.height))
        memory.setObject(image, forKey: key as NSString, cost: picture.width * picture.height * 4)
        return image
    }

    private func stored(_ key: String) async -> NSImage? {
        let file = file(key)
        guard let file, FileManager.default.fileExists(atPath: file.path), let picture = await onQueue({ InkEngine.open(file) }) else { return nil }
        return remember(picture, key)
    }

    private func keep(_ picture: CGImage, _ key: String) {
        guard let file = file(key) else { return }
        queue.async(qos: .utility) { Self.write(picture, file, .heic) }
    }

    private func file(_ key: String) -> URL? {
        folder?.appendingPathComponent(SHA256.hash(data: Data(key.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined() + ".art")
    }

    private static func read(_ url: URL?) -> CGImage? {
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return nil }
        return CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) }
    }

    private static func write(_ picture: CGImage, _ url: URL, _ type: UTType) {
        guard let target = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(target, picture, [kCGImageDestinationLossyCompressionQuality: 0.84] as CFDictionary)
        CGImageDestinationFinalize(target)
    }

    private func onQueue<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in queue.async { continuation.resume(returning: work()) } }
    }
}

extension FigureStore.Request {
    init?(_ champion: ChampionSummary?, _ look: FigureLook, k: Int, inks: Int = 0) {
        guard let champion, let splash = champion.splashURL else { return nil }
        self.init(alias: champion.alias.isEmpty ? "id\(champion.id)" : champion.alias, splash: splash, portrait: champion.iconURL, look: look, k: k, inks: look == .stencil || look == .shade ? inks : 0)
    }
}

// MARK: - Standing somewhere

/// How a champion stands in a composition: the scale, and where the splash would lie if it were there.
struct FigureStand: Equatable {
    let shape: FigureShape
    let scale: CGFloat
    let origin: CGPoint
    var isFlipped = false

    /// Puts the face at a point. `size` is how large the head should be; the figure still never gets lower than `low` or taller than `high`,
    /// because some champions are all head and others hardly have one. `room` holds the body as well as it goes; `over` says how far it may stick out.
    init(_ shape: FigureShape, face: CGPoint, size: CGFloat, low: CGFloat, high: CGFloat, within room: ClosedRange<CGFloat>? = nil, over: CGFloat = 1.18, isFlipped: Bool = false) {
        let box = shape.outline.box
        var k = min(max(size / max(20, shape.faceSize), low / box.height), high / box.height)
        if let room, box.width * k > (room.upperBound - room.lowerBound) * over { k = (room.upperBound - room.lowerBound) * over / box.width }
        let width = FigureShape.splash.width, fx = isFlipped ? width - shape.face.x : shape.face.x, left = isFlipped ? width - box.maxX : box.minX
        var x = face.x - fx * k
        if let room {
            // Pushed back in where it sticks out on one side only.
            let a = x + left * k, b = a + box.width * k, wide = room.upperBound - room.lowerBound
            if box.width * k <= wide { x += max(0, room.lowerBound - a) - max(0, b - room.upperBound) } else { x += (room.lowerBound + room.upperBound) / 2 - (a + b) / 2 }
        }
        self.shape = shape
        self.isFlipped = isFlipped
        scale = k
        origin = CGPoint(x: x, y: face.y - shape.face.y * k)
    }

    init(shape: FigureShape, scale: CGFloat, origin: CGPoint, isFlipped: Bool = false) {
        self.shape = shape
        self.scale = scale
        self.origin = origin
        self.isFlipped = isFlipped
    }

    private func turned(_ r: CGRect) -> CGRect { isFlipped ? CGRect(x: FigureShape.splash.width - r.maxX, y: r.minY, width: r.width, height: r.height) : r }
    private func placed(_ r: CGRect) -> CGRect { let r = turned(r); return CGRect(x: origin.x + r.minX * scale, y: origin.y + r.minY * scale, width: r.width * scale, height: r.height * scale) }

    /// Where the picture lies, and where the champion is in it.
    var frame: CGRect { placed(shape.frame) }
    var body: CGRect { placed(shape.outline.box) }
    var face: CGRect { placed(CGRect(center: shape.face, radius: shape.faceSize / 2)) }

    /// How far the figure reaches between two heights of the composition.
    func reach(_ from: CGFloat, _ to: CGFloat) -> ClosedRange<CGFloat>? {
        guard let r = shape.reach((from - origin.y) / scale, (to - origin.y) / scale) else { return nil }
        let width = FigureShape.splash.width, a = isFlipped ? width - r.upperBound : r.lowerBound, b = isFlipped ? width - r.lowerBound : r.upperBound
        return origin.x + a * scale...origin.x + b * scale
    }

    /// Larger or smaller, with one point of the composition staying where it is.
    func scaled(_ k: CGFloat, around p: CGPoint) -> FigureStand { FigureStand(shape: shape, scale: scale * k, origin: CGPoint(x: p.x + (origin.x - p.x) * k, y: p.y + (origin.y - p.y) * k), isFlipped: isFlipped) }

    /// Whether the figure stays out of a box.
    func isClear(of box: CGRect) -> Bool { reach(box.minY, box.maxY).map { $0.lowerBound >= box.maxX || $0.upperBound <= box.minX } ?? true }

    /// The first of several ways to stand that leaves the box free, or the last one.
    static func first(clear box: CGRect, _ ways: [FigureStand]) -> FigureStand { ways.first { $0.isClear(of: box) } ?? ways[ways.count - 1] }

    func moved(_ dx: CGFloat, _ dy: CGFloat) -> FigureStand { FigureStand(shape: shape, scale: scale, origin: CGPoint(x: origin.x + dx, y: origin.y + dy), isFlipped: isFlipped) }
}

/// The champion alone, at the place the stand says, in a composition that measures from the top left.
struct Cutout: View {
    let champion: ChampionSummary?
    let look: FigureLook
    let stand: FigureStand
    var inks = 0
    /// Where the painter cut the picture off, the figure fades instead: this share of its height at the foot, less at the other edges.
    var fade: CGFloat = 0.24
    @Environment(\.displayScale) private var displayScale
    @State private var shown: (key: String, image: NSImage)?

    var body: some View {
        let frame = stand.frame, request = FigureStore.Request(champion, look, k: stand.scale * displayScale > 1.15 ? 2 : 1, inks: inks)
        let image = request.flatMap { FigureStore.shared.cached($0) } ?? shown?.image
        let _ = image == nil ? request.map { ArtLedger.current?.note($0) } : nil
        ZStack {
            if let image {
                Image(nsImage: image).resizable().interpolation(.high)
                    .scaleEffect(x: stand.isFlipped ? -1 : 1, y: 1)
                    .mask { edges }
                    .transition(.opacity)
                    .id(shown?.key ?? "figure")
            }
        }
        .frame(width: max(1, frame.width), height: max(1, frame.height))
        .position(x: frame.midX, y: frame.midY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: request) {
            guard let request, shown?.key != request.key else { return }
            if let image = await FigureStore.shared.picture(request), !Task.isCancelled { withAnimation(.easeOut(duration: 0.4)) { shown = (request.key, image) } }
        }
    }

    @ViewBuilder private var edges: some View {
        let box = stand.shape.outline.box, full = FigureShape.splash
        if fade <= 0 { Rectangle() } else {
            let foot = box.maxY > full.height - 6 ? fade : 0, left = (stand.isFlipped ? full.width - box.maxX : box.minX) < 6 ? 0.08 : 0, right = (stand.isFlipped ? box.minX : full.width - box.maxX) < 6 ? 0.08 : 0
            let above = stand.shape.isCutAbove ? 0.10 : 0
            LinearGradient(stops: [.init(color: .black.opacity(above > 0 ? 0 : 1), location: above * 0.25), .init(color: .black, location: above), .init(color: .black, location: 1 - foot), .init(color: .black.opacity(foot > 0 ? 0 : 1), location: foot > 0 ? 1 - foot * 0.10 : 1)], startPoint: .top, endPoint: .bottom)
                .mask(LinearGradient(stops: [.init(color: .black.opacity(left > 0 ? 0 : 1), location: 0), .init(color: .black, location: left), .init(color: .black, location: 1 - right), .init(color: .black.opacity(right > 0 ? 0 : 1), location: 1)], startPoint: .leading, endPoint: .trailing))
        }
    }
}

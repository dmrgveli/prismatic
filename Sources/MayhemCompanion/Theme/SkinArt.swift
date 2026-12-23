import AppKit
import CryptoKit
import ImageIO
import InkEngine
import SwiftUI
import UniformTypeIdentifiers

/// How much of the champion a picture shows.
enum ArtFraming: String, Sendable {
    /// Full height of the splash, for windows, cards and seats.
    case body
    /// Head and shoulders.
    case bust
    /// The face only.
    case face
    /// The whole scene, for wide banners.
    case scene
}

extension AppSkin {
    /// How champion pictures are redrawn. In Game shows the game's own art.
    var treatment: InkTreatment? {
        switch self {
        case .stainedGlass: return .glass
        case .arcana: return .litho
        case .bountyBoard: return .engraving
        case .inGame: return nil
        case .mayhem: return .xerox
        case .roster: return .paint
        case .shadowIsles: return .albumen
        // The other regions cut the champion out instead, see `RealmPortrait`.
        case .ionia, .piltover, .starGuardian, .freljord: return nil
        }
    }

    /// Small icons keep their colours in the painted skin; the brush would only blur them.
    var iconTreatment: InkTreatment? { self == .roster ? nil : treatment }
}

/// Redraws champion art in the skin's technique, off the main thread, and remembers the result in memory and on disk.
final class SkinArtStore: @unchecked Sendable {
    static let shared = SkinArtStore()

    private let memory = NSCache<NSString, NSImage>()
    private let folder: URL?
    private let gate = ArtGate(width: 3)
    private let queue = DispatchQueue(label: "prismatic.skin.art", qos: .userInitiated, attributes: .concurrent)
    private let focusLock = NSLock()
    private var focuses: [String: ArtFocus]

    private init() {
        memory.countLimit = 420
        memory.totalCostLimit = 180 * 1024 * 1024
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        folder = caches?.appendingPathComponent("PrismaticSkinArt/v\(InkEngine.version)", isDirectory: true)
        if let folder { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        focuses = folder.flatMap { try? Data(contentsOf: $0.appendingPathComponent("focus.json")) }
            .flatMap { try? JSONDecoder().decode([String: ArtFocus].self, from: $0) } ?? [:]
    }

    // MARK: Splash art

    struct Request: Hashable, Sendable {
        let url: URL
        let portrait: URL?
        let name: String
        let framing: ArtFraming
        let treatment: InkTreatment?
        /// Width over height, in steps, so resizing a window does not redraw the picture for every pixel.
        let aspect: Int
        let width: Int

        var key: String { "\(name)|\(url.lastPathComponent)|\(framing.rawValue)|\(treatment?.rawValue ?? "plain")|\(aspect)|\(width)" }
    }

    func cached(_ request: Request) -> NSImage? { memory.object(forKey: request.key as NSString) }

    func picture(_ request: Request) async -> NSImage? {
        if let known = cached(request) { return known }
        if let stored = await stored(request.key) { return stored }
        async let splash = RemoteImageMemoryCache.shared.loadImage(from: request.url)
        let focus = await focus(for: request)
        guard let image = await splash?.pixels, !Task.isCancelled else { return nil }
        let crop = Self.crop(framing: request.framing, aspect: Double(request.aspect) / 20, focus: focus, width: Double(image.width), height: Double(image.height))
        return await render(key: request.key, image: image, crop: crop, treatment: request.treatment, width: request.width, isIcon: false)
    }

    /// Where the crop lies in the splash. The face stays in the upper third, whatever shape the frame has.
    static func crop(framing: ArtFraming, aspect: Double, focus: ArtFocus?, width: Double, height: Double) -> CGRect {
        let face = focus ?? ArtFocus(x: width * 0.55, y: height * 0.27, size: height * 0.17, confidence: 0)
        var h: Double, lift: Double
        switch framing {
        case .body: (h, lift) = (height, 0.26)
        case .bust: (h, lift) = (max(face.size * 3.5, height * 0.46), 0.36)
        case .face: (h, lift) = (max(face.size * 2.0, height * 0.24), 0.48)
        case .scene: (h, lift) = (width / aspect, 0.38)
        }
        h = min(h, height, width / aspect)
        let w = h * aspect
        return CGRect(x: min(max(face.x - w / 2, 0), width - w), y: min(max(face.y - h * lift, 0), height - h), width: w, height: h)
    }

    private func focus(for request: Request) async -> ArtFocus? {
        // The photographs of the Shadow Isles are cut around the faces that were measured for the regions.
        if request.treatment == .albumen, let shape = FigureStore.shared.shape(splash: request.url) { return ArtFocus(x: shape.face.x, y: shape.face.y, size: shape.faceSize, confidence: 1) }
        let known = focusLock.withLock { focuses[request.url.absoluteString] }
        if let known { return known.confidence > 0 ? known : nil }
        guard let portrait = request.portrait else { return nil }
        async let a = RemoteImageMemoryCache.shared.loadImage(from: request.url)
        async let b = RemoteImageMemoryCache.shared.loadImage(from: portrait)
        guard let splash = await a?.pixels, let icon = await b?.pixels else { return nil }
        let found = await onQueue { InkEngine.findFocus(splash: splash, portrait: icon) }
        let snapshot = focusLock.withLock { () -> [String: ArtFocus] in
            focuses[request.url.absoluteString] = found ?? ArtFocus(x: 0, y: 0, size: 0, confidence: 0)
            return focuses
        }
        if let folder { queue.async(qos: .utility) { try? JSONEncoder().encode(snapshot).write(to: folder.appendingPathComponent("focus.json"), options: .atomic) } }
        return found
    }

    // MARK: Icons

    private static func iconKey(_ url: URL, _ treatment: InkTreatment, _ tint: UInt32?) -> String { "icon|\(treatment.rawValue)|\(url.lastPathComponent)|\(tint.map(String.init) ?? "")" }

    func cachedIcon(_ url: URL, _ treatment: InkTreatment, tint: UInt32? = nil) -> NSImage? { memory.object(forKey: Self.iconKey(url, treatment, tint) as NSString) }

    /// A square champion icon redrawn for sizes up to 64 points.
    /// With a tint the picture is printed in reverse, light on black.
    func icon(_ url: URL, _ treatment: InkTreatment, tint: UInt32? = nil) async -> NSImage? {
        if let known = cachedIcon(url, treatment, tint: tint) { return known }
        let key = Self.iconKey(url, treatment, tint)
        if let stored = await stored(key) { return stored }
        guard let image = await RemoteImageMemoryCache.shared.loadImage(from: url)?.pixels, !Task.isCancelled else { return nil }
        // The icons ship with a dark frame of about seven percent.
        let inset = Double(image.width) * 0.075, side = Double(image.width) - inset * 2
        return await render(key: key, image: image, crop: CGRect(x: inset, y: inset, width: side, height: side), treatment: treatment, width: 152, isIcon: true, tint: tint)
    }

    // MARK: Disk

    /// How many redrawn pictures are kept, and how much room they take.
    func stats() async -> (count: Int, bytes: Int64) {
        await onQueue { [folder] in
            guard let root = folder?.deletingLastPathComponent(), let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) else { return (0, 0) }
            var count = 0, bytes: Int64 = 0
            for case let file as URL in files where file.pathExtension != "json" {
                guard let values = try? file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]), values.isRegularFile == true else { continue }
                count += 1
                bytes += Int64(values.fileSize ?? 0)
            }
            return (count, bytes)
        }
    }

    /// Forgets the pictures in memory. They stay on disk.
    func letGo() { memory.removeAllObjects() }

    /// During a match only what is on the screen is worth its memory.
    func holdLittle(_ little: Bool) { memory.totalCostLimit = (little ? 24 : 180) * 1024 * 1024 }

    /// Throws the redrawn pictures away. Where the faces are in the splashes stays known.
    func clear() async {
        memory.removeAllObjects()
        await onQueue { [folder] in
            guard let folder else { return }
            for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where file.pathExtension != "json" { try? FileManager.default.removeItem(at: file) }
        }
    }

    /// All themes together can fill several hundred megabytes. Above 400 the pictures nobody has looked at for the longest time go,
    /// and what an older version of the app has drawn goes at once: nobody can read it any more.
    func trim(most: Int64 = 400 << 20, keep: Int64 = 280 << 20) {
        queue.async(qos: .utility) { [folder] in
            let keys: Set<URLResourceKey> = [.fileSizeKey, .contentAccessDateKey]
            guard let folder, let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys)) else { return }
            for old in (try? FileManager.default.contentsOfDirectory(at: folder.deletingLastPathComponent(), includingPropertiesForKeys: nil)) ?? []
            where old.lastPathComponent != folder.lastPathComponent && old.lastPathComponent.range(of: "^v[0-9]+$", options: .regularExpression) != nil { try? FileManager.default.removeItem(at: old) }
            var list = files.filter { $0.pathExtension != "json" }.compactMap { file -> (url: URL, size: Int64, seen: Date)? in
                guard let values = try? file.resourceValues(forKeys: keys) else { return nil }
                return (file, Int64(values.fileSize ?? 0), values.contentAccessDate ?? .distantPast)
            }
            var sum = list.reduce(0) { $0 + $1.size }
            guard sum > most else { return }
            list.sort { $0.seen < $1.seen }
            for file in list where sum > keep {
                try? FileManager.default.removeItem(at: file.url)
                sum -= file.size
            }
        }
    }

    // MARK: Work

    private func render(key: String, image: CGImage, crop: CGRect, treatment: InkTreatment?, width: Int, isIcon: Bool, tint: UInt32? = nil) async -> NSImage? {
        await gate.enter()
        let result: CGImage? = await onQueue {
            guard let treatment else { return image.cropping(to: crop.integral) }
            let drawn = InkEngine.render(InkRequest(treatment, crop: crop, width: width, isIcon: isIcon), from: image)
            guard let tint, let drawn else { return drawn }
            return InkEngine.reversed(drawn, in: tint)
        }
        await gate.leave()
        guard let result else { return nil }
        if treatment != nil, let file = file(for: key) {
            queue.async(qos: .utility) {
                let type = treatment?.isTransparent == true ? UTType.png : UTType.heic
                guard let target = CGImageDestinationCreateWithURL(file as CFURL, type.identifier as CFString, 1, nil) else { return }
                CGImageDestinationAddImage(target, result, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary)
                CGImageDestinationFinalize(target)
            }
        }
        return remember(result, key)
    }

    private func remember(_ picture: CGImage, _ key: String) -> NSImage {
        let image = NSImage(cgImage: picture, size: NSSize(width: picture.width, height: picture.height))
        memory.setObject(image, forKey: key as NSString, cost: picture.width * picture.height * 4)
        return image
    }

    private func stored(_ key: String) async -> NSImage? {
        guard let file = file(for: key), FileManager.default.fileExists(atPath: file.path) else { return nil }
        return await onQueue { InkEngine.open(file) }.map { remember($0, key) }
    }

    private func file(for key: String) -> URL? {
        let name = SHA256.hash(data: Data(key.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
        return folder?.appendingPathComponent(name + ".art")
    }

    private func onQueue<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in queue.async { continuation.resume(returning: work()) } }
    }
}

/// Lets a few pictures through at a time, so a page full of champions does not take every core.
actor ArtGate {
    private var free: Int
    private var waiting: [CheckedContinuation<Void, Never>] = []
    init(width: Int) { free = width }

    func enter() async {
        if free > 0 { free -= 1; return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func leave() {
        if waiting.isEmpty { free += 1 } else { waiting.removeFirst().resume() }
    }
}

extension NSImage {
    var pixels: CGImage? { cgImage(forProposedRect: nil, context: nil, hints: nil) }
}

/// Notes what is still missing while a view is drawn off screen, so that it can be fetched before the view is drawn again.
@MainActor
final class ArtLedger {
    private(set) static var current: ArtLedger?
    private struct Icon: Hashable { let url: URL; let treatment: InkTreatment; let tint: UInt32? }
    private var splashes: Set<SkinArtStore.Request> = []
    private var icons: Set<Icon> = []
    private var plain: Set<URL> = []
    private var figures: Set<FigureStore.Request> = []
    private var made: [String: @Sendable () async -> Void] = [:]

    var isEmpty: Bool { splashes.isEmpty && icons.isEmpty && plain.isEmpty && figures.isEmpty && made.isEmpty }

    func note(_ request: SkinArtStore.Request) { splashes.insert(request) }
    func note(_ url: URL, _ treatment: InkTreatment, _ tint: UInt32?) { icons.insert(Icon(url: url, treatment: treatment, tint: tint)) }
    func note(_ url: URL) { plain.insert(url) }
    func note(_ figure: FigureStore.Request) { figures.insert(figure) }
    /// Something that is put together from several pictures.
    func note(_ key: String, _ make: @escaping @Sendable () async -> Void) { made[key] = make }

    /// Runs the drawing and collects what it asked for in vain.
    static func watch<Result>(_ work: () -> Result) -> (Result, ArtLedger) {
        let ledger = ArtLedger(), before = current
        current = ledger
        defer { current = before }
        return (work(), ledger)
    }

    /// Fetches everything that was noted.
    func fetch() async {
        let splashes = splashes, icons = icons, plain = plain, figures = figures, made = made.map(\.value)
        await withTaskGroup(of: Void.self) { group in
            for request in splashes { group.addTask { _ = await SkinArtStore.shared.picture(request) } }
            for icon in icons { group.addTask { _ = await SkinArtStore.shared.icon(icon.url, icon.treatment, tint: icon.tint) } }
            for url in plain { group.addTask { _ = await RemoteImageMemoryCache.shared.loadImage(from: url) } }
            for figure in figures { group.addTask { _ = await FigureStore.shared.picture(figure) } }
            for make in made { group.addTask { await make() } }
        }
    }
}

// MARK: - Views

/// A champion drawn in the current skin, filling whatever frame it gets.
struct SkinArt: View {
    let champion: ChampionSummary?
    var framing: ArtFraming = .body
    /// Overrides the splash of the base skin.
    var url: URL?
    /// Shows the art as the game ships it.
    var isPlain = false
    @State private var shown: (key: String, image: NSImage)?

    private func request(_ size: CGSize, _ treatment: InkTreatment?) -> SkinArtStore.Request? {
        guard let splash = url ?? champion?.splashURL, size.width > 4, size.height > 4 else { return nil }
        let aspect = max(4, min(120, Int((size.width / size.height * 20).rounded())))
        // Line screens need more pixels than flat glass.
        let wanted = size.width * (treatment == .xerox || treatment == .engraving ? 2 : 1.8)
        let width = [200, 320, 480, 640, 860, 1100, 1400].first { CGFloat($0) >= wanted } ?? 1400
        return SkinArtStore.Request(url: splash, portrait: url == nil ? champion?.iconURL : nil, name: champion?.alias ?? "art", framing: framing, treatment: treatment, aspect: aspect, width: width)
    }

    var body: some View {
        if let realm = AppTheme.skin.realm, realm != .isles, !isPlain, url == nil, framing != .scene { RealmPortrait(champion: champion, framing: framing, realm: realm) } else { picture }
    }

    private var picture: some View {
        let treatment = isPlain ? nil : AppTheme.skin.treatment
        return GeometryReader { geo in
            let request = request(geo.size, treatment)
            let image = request.flatMap { SkinArtStore.shared.cached($0) } ?? shown?.image
            let _ = image == nil ? request.map { ArtLedger.current?.note($0) } : nil
            ZStack {
                if let image {
                    Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                        .id(shown?.key ?? "art")
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .task(id: request) {
                guard let request else { return }
                if shown?.key == request.key { return }
                if let image = await SkinArtStore.shared.picture(request), !Task.isCancelled {
                    withAnimation(.easeOut(duration: 0.35)) { shown = (request.key, image) }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A champion's square icon in the skin's technique.
struct SkinIconArt: View {
    let url: URL?
    var tint: UInt32?
    /// Another technique than the skin's own.
    var drawn: InkTreatment?
    @State private var shown: (url: URL, treatment: InkTreatment, tint: UInt32?, image: NSImage)?

    var body: some View {
        let treatment = drawn ?? AppTheme.skin.iconTreatment
        ZStack {
            if let url, let treatment {
                if let image = SkinArtStore.shared.cachedIcon(url, treatment, tint: tint) ?? (shown?.url == url && shown?.treatment == treatment && shown?.tint == tint ? shown?.image : nil) {
                    Image(nsImage: image).resizable().interpolation(.high)
                } else {
                    let _ = ArtLedger.current?.note(url, treatment, tint)
                    CachedRemoteImage(url: url) { Color.clear }.scaleEffect(1.16).saturation(treatment.isTransparent ? 0 : 1).opacity(0.5)
                }
            } else {
                CachedRemoteImage(url: url) { Color.clear }.scaleEffect(1.16)
            }
        }
        .task(id: "\(url?.absoluteString ?? "")\(treatment?.rawValue ?? "")\(tint ?? 0)") {
            guard let url, let treatment, SkinArtStore.shared.cachedIcon(url, treatment, tint: tint) == nil else { return }
            if let image = await SkinArtStore.shared.icon(url, treatment, tint: tint), !Task.isCancelled { shown = (url, treatment, tint, image) }
        }
    }
}

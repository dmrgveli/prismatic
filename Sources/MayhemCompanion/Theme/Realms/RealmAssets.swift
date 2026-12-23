import AppKit
import CoreImage
import ImageIO
import InkEngine
import SwiftUI

/// Pictures that come from the game itself: the bridge of the Howling Abyss, its planks and its ice, poros, cranes, familiars.
/// They are read when something is drawn with them and forgotten again when the app rests.
enum RealmAssets {
    private static let shelf = Shelf()

    static func picture(_ path: String) -> CGImage? { shelf.picture(path) }

    /// One frame of a strip that holds several side by side.
    static func frame(_ path: String, _ index: Int, of count: Int) -> CGImage? { shelf.frame(path, index, of: count) }

    /// For drawing with SwiftUI. Two pixels make a point.
    static func image(_ path: String) -> Image { picture(path).map { Image(decorative: $0, scale: 2) } ?? Image(nsImage: NSImage(size: NSSize(width: 1, height: 1))) }

    /// The same picture out of focus, for behind a page. Small, because nobody can see that it is.
    static func soft(_ path: String) -> CGImage? { shelf.soft(path) }

    static func letGo() { shelf.letGo() }

    /// Unpacks what the hub of a region shows, on every core at once, before the window asks for it. Unpacked one after the other
    /// by the window itself the pictures of the camp keep it waiting for most of a second.
    static func warm(_ realm: Realm, _ mode: AppGameMode) {
        let paths = realm.pictures(mode)
        DispatchQueue.global(qos: .userInteractive).async {
            DispatchQueue.concurrentPerform(iterations: paths.count + 2) { i in
                if i < paths.count { _ = shelf.picture(paths[i]) } else if i == paths.count { _ = Press.shared } else if realm == .freljord, let plate = realm.plate(mode) { _ = shelf.soft(plate) }
            }
        }
    }

    private final class Shelf: @unchecked Sendable {
        private let gate = NSCondition()
        private var pictures: [String: CGImage] = [:]
        private var underway: Set<String> = []

        func letGo() { gate.withLock { pictures.removeAll() } }

        /// Makes something once, also when several ask for it at the same time. Nobody waits for anything but their own picture.
        private func once(_ key: String, _ make: () -> CGImage?) -> CGImage? {
            gate.lock()
            while underway.contains(key) { gate.wait() }
            if let known = pictures[key] {
                gate.unlock()
                return known
            }
            underway.insert(key)
            gate.unlock()
            let made = make()
            gate.lock()
            underway.remove(key)
            if let made { pictures[key] = made }
            gate.broadcast()
            gate.unlock()
            return made
        }

        func picture(_ path: String) -> CGImage? {
            once(path) { SkinResources.url("Realms/\(path)").flatMap(InkEngine.open) }
        }

        func frame(_ path: String, _ index: Int, of count: Int) -> CGImage? {
            once("\(path)#\(index)") {
                guard let strip = picture(path) else { return nil }
                let w = strip.width / max(1, count)
                return strip.cropping(to: CGRect(x: w * index, y: 0, width: w, height: strip.height))
            }
        }

        func soft(_ path: String) -> CGImage? {
            once("soft \(path)") {
                guard let sharp = picture(path), let small = InkEngine.scaled(sharp, width: 480) else { return nil }
                let whole = CIImage(cgImage: small), context = CIContext(options: [.cacheIntermediates: false])
                return context.createCGImage(whole.clampedToExtent().applyingGaussianBlur(sigma: 5.5), from: whole.extent)
            }
        }
    }
}

/// Where things are in the world of a region. Its pictures are 1440 by 900 and always cover the whole window.
struct RealmWorld: Equatable {
    static let sheet = CGSize(width: 1440, height: 900)
    let size: CGSize
    /// Points of the window per point of the picture.
    let scale: CGFloat
    let origin: CGPoint

    init(_ size: CGSize, _ realm: Realm) {
        self.size = size
        let sheet = Self.sheet, anchor = realm.anchor, high = size.height / sheet.height
        // On a very wide screen the picture is not cut further; it goes on as its own mirror image.
        scale = min(max(size.width / sheet.width, high), high * 1.30)
        origin = CGPoint(x: (size.width - sheet.width * scale) * (size.width > sheet.width * scale ? 0.5 : anchor.x), y: (size.height - sheet.height * scale) * anchor.y)
    }

    func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * scale, y: origin.y + y * scale) }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(origin: at(x, y), size: CGSize(width: w * scale, height: h * scale)) }
    /// Lettering shrinks slower than the picture.
    func type(_ size: CGFloat, least: CGFloat) -> CGFloat { max(least, size * scale) }
}

extension Realm {
    /// The part of the picture that stays when the window has another shape.
    var anchor: CGPoint {
        switch self {
        case .freljord: return CGPoint(x: 0.24, y: 1)
        case .ionia: return CGPoint(x: 0.62, y: 1)
        case .piltover: return CGPoint(x: 0.42, y: 1)
        case .isles, .star: return CGPoint(x: 0.5, y: 0.5)
        }
    }

    /// Everything the hub shows on one map.
    func pictures(_ mode: AppGameMode) -> [String] {
        let name = ["aram", "rift", "arena"][mode.index]
        switch self {
        case .freljord: return ["fire", "plate-\(name)", "poro-sit", "poro-laugh", "poro-wave", "poro-pant", "poro-cold", "poro-away", "poro-down", "poro-jump", "ice-0", "ice-1", "ice-2"].map { "freljord/\($0).heic" } + ["freljord/sign.jpg", "freljord/plank.jpg", "freljord/beam.jpg"]
        case .ionia: return ["screen-\(name)", "crane", "crane-ink", "flora"].map { "ionia/\($0).heic" }
        case .piltover: return ["city", "airship-\(name)"].map { "piltover/\($0).heic" }
        case .isles: return ["backdrop-\(name)", "lantern"].map { "isles/\($0).heic" }
        case .star: return ["gem", "frame", "frame-1", "frame-2", "frame-3", "frame-4", "frame-5"].map { "star/\($0).heic" }
        }
    }

    /// The picture behind everything, where there is one. `isNear` is the open scene of a hub, otherwise it is what is left of it behind a page.
    func plate(_ mode: AppGameMode) -> String? {
        let name = ["aram", "rift", "arena"][mode.index]
        switch self {
        case .freljord: return "freljord/plate-\(name).heic"
        case .ionia: return "ionia/screen-\(name).heic"
        case .piltover, .isles, .star: return nil
        }
    }
}

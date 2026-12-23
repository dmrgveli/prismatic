import AppKit
import ImageIO
import InkEngine
import SwiftUI

/// Finds the fonts and textures that ship with the app: inside Prismatic.app, or next to a development build.
enum SkinResources {
    static let root: URL? = {
        let bundle = "MayhemCompanion_MayhemCompanion.bundle/Skins"
        var candidates: [URL] = []
        if let resources = Bundle.main.resourceURL {
            candidates += [resources.appendingPathComponent("Skins"), resources.appendingPathComponent(bundle)]
        }
        if let program = Bundle.main.executableURL?.deletingLastPathComponent() {
            candidates.append(program.appendingPathComponent(bundle))
        }
        #if DEBUG
        candidates.append(
            URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/Skins")
        )
        #endif
        return candidates.first { FileManager.default.fileExists(atPath: $0.appendingPathComponent("Fonts").path) }
    }()

    static func url(_ path: String) -> URL? { root?.appendingPathComponent(path) }
}

/// The procedural materials. Each is loaded once, on first use.
enum SkinTexture: String, CaseIterable, Sendable {
    case stone, cloth, paper, poster, wood, slate, copy, ice
    case glassBlue = "sh-blue", glassRed = "sh-red", glassGold = "sh-gold", glassPale = "sh-pale", glassField = "sh-field"

    var image: Image { Image(nsImage: nsImage()) }

    func nsImage(tint: UInt32? = nil) -> NSImage { TextureCache.shared.image(for: self, tint: tint) }

    /// The materials are read again when something is drawn with them.
    static func letGo() { TextureCache.shared.letGo() }
}

private final class TextureCache: @unchecked Sendable {
    static let shared = TextureCache()
    private let lock = NSLock()
    private var images: [String: NSImage] = [:]

    func letGo() { lock.withLock { images.removeAll() } }

    func image(for texture: SkinTexture, tint: UInt32?) -> NSImage {
        lock.lock()
        defer { lock.unlock() }
        let key = texture.rawValue + (tint.map { "-\($0)" } ?? "")
        if let known = images[key] { return known }
        let image = load(texture, tint: tint) ?? NSImage(size: NSSize(width: 8, height: 8), flipped: false) { rect in
            NSColor(hex: tint ?? 0x808080).setFill()
            rect.fill()
            return true
        }
        images[key] = image
        return image
    }

    private func load(_ texture: SkinTexture, tint: UInt32?) -> NSImage? {
        guard let url = SkinResources.url("Textures/\(texture.rawValue).jpg"), let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              var picture = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        if let tint, let tinted = InkEngine.retint(picture, to: tint) { picture = tinted }
        return NSImage(cgImage: picture, size: NSSize(width: picture.width / 2, height: picture.height / 2))
    }
}

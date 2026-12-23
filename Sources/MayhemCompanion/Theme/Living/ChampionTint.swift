import InkEngine
import SwiftUI

/// Lets the champion of the last match give the look its highlight: orange after Brand, green after Zac.
/// Only what is an accent changes. The material, and the colours that mean something, stay as they are.
@MainActor
enum ChampionTint {
    static let storageKey = "prismatic.championTint.v1"
    #if DEBUG
    /// Pictures choose the highlight themselves.
    static var isPosing = false
    #endif
    private static let knownKey = "prismatic.championTint.known.v1"

    /// Whose colour it is. Nil goes back to the look's own highlight.
    static func follow(_ champion: ChampionSummary?, isOn: Bool) async {
        #if DEBUG
        guard !isPosing else { return }
        #endif
        guard isOn, let champion, let url = champion.iconURL else { return show(nil) }
        if let known = known[champion.id] { return show(known == 0 ? nil : known) }
        guard let picture = await RemoteImageMemoryCache.shared.loadImage(from: url)?.pixels, !Task.isCancelled else { return }
        let found = await Task.detached(priority: .utility) { InkEngine.signature(of: picture) }.value
        known[champion.id] = found ?? 0
        guard !Task.isCancelled else { return }
        show(found)
    }

    private static func show(_ tint: UInt32?) {
        guard ThemeState.shared.tint != tint else { return }
        withAnimation(.easeInOut(duration: 0.8)) { ThemeState.shared.tint = tint }
    }

    private static var known: [Int: UInt32] = {
        let stored = UserDefaults.standard.dictionary(forKey: knownKey) as? [String: Int] ?? [:]
        return Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in Int(key).map { ($0, UInt32(truncatingIfNeeded: value)) } })
    }() {
        didSet { UserDefaults.standard.set(Dictionary(uniqueKeysWithValues: known.map { ("\($0)", Int($1)) }), forKey: knownKey) }
    }
}

extension SkinPalette {
    /// The same inks with another highlight, as light or as dark as it has to be to stay readable on both grounds.
    func tinted(_ tint: UInt32, groundIsDark: Bool) -> SkinPalette {
        // An orange that looks like a loss, or a blue that looks like a win, would say something it does not mean.
        var hue = InkEngine.hue(of: tint)
        for taken in [paints.loss, paints.win] {
            let other = InkEngine.hue(of: taken), least: Float = 0.52
            var away = (hue - other).truncatingRemainder(dividingBy: 2 * .pi)
            if away > .pi { away -= 2 * .pi } else if away < -.pi { away += 2 * .pi }
            if abs(away) < least { hue = other + (away < 0 ? -least : least) }
        }
        /// Walks from a middle tone towards light or dark until the letters stand out.
        func text(on grounds: [UInt32], lighter: Bool) -> UInt32 {
            var light: Float = lighter ? 72 : 44, best = InkEngine.hex(hue: hue, chroma: 62, light: light)
            while light > 6, light < 97 {
                best = InkEngine.hex(hue: hue, chroma: lighter ? 58 : 66, light: light)
                if grounds.allSatisfy({ InkEngine.contrast(best, $0) >= 5 }) { break }
                light += lighter ? 2 : -2
            }
            return best
        }
        /// As light or as dark as the look's own highlight, and a step further where letters would drown in it.
        func fill(_ own: UInt32) -> UInt32 {
            let isLight = InkEngine.contrast(own, 0x000000) > 5
            var light: Float = isLight ? 68 : 46, best = InkEngine.hex(hue: hue, chroma: 74, light: light)
            while light > 24, light < 90, InkEngine.contrast(best, isLight ? 0x14100C : 0xFFFAF2) < 5 {
                light += isLight ? 2 : -2
                best = InkEngine.hex(hue: hue, chroma: 74, light: light)
            }
            return best
        }
        func over(_ fill: UInt32) -> UInt32 { InkEngine.contrast(fill, 0x14100C) >= InkEngine.contrast(fill, 0xFFFAF2) ? 0x14100C : 0xFFFAF2 }
        var night = night, paper = paper
        night.accent = text(on: [night.base, night.raised, night.field], lighter: true)
        night.accentFill = fill(night.accentFill)
        night.onAccent = over(night.accentFill)
        // Looks whose light set is itself the highlight (lit gold, a lantern) keep it.
        if InkEngine.contrast(paper.base, 0x000000) > 11.5 || paper.accent != paper.accentFill {
            paper.accent = text(on: [paper.base, paper.raised, paper.field], lighter: false)
            paper.accentFill = night.accentFill
            paper.onAccent = night.onAccent
        }
        return SkinPalette(night: night, paper: paper, paints: paints, groundIsDark: groundIsDark)
    }

    /// Palettes are kept, so that a token is the same object every time it is asked for.
    static func of(_ skin: AppSkin, _ mode: AppGameMode, tint: UInt32?) -> SkinPalette {
        guard let tint else { return of(skin, mode) }
        return shelf.palette("\(skin.rawValue)\(mode.index)\(tint)") { of(skin, mode).tinted(tint, groundIsDark: skin.groundIsDark) }
    }

    private static let shelf = Shelf()

    private final class Shelf: @unchecked Sendable {
        private let lock = NSLock()
        private var known: [String: SkinPalette] = [:]

        func palette(_ key: String, make: () -> SkinPalette) -> SkinPalette {
            lock.lock()
            defer { lock.unlock() }
            if let palette = known[key] { return palette }
            let palette = make()
            known[key] = palette
            return palette
        }
    }
}

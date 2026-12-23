import AppKit
import CoreText
import SwiftUI

/// What a piece of text is for. The skin decides which face that means.
enum SkinTextRole: Hashable, Sendable {
    /// Sentences and quiet data.
    case body
    /// Emphasised small text: values, names in rows, buttons.
    case strong
    /// Large numbers.
    case figure
    /// Champion names and page titles.
    case display
    /// Section headings, navigation, tags.
    case label
}

/// Lettering for every skin. The faces ship with the app; if one is missing, a macOS face of the same kind takes over.
enum SkinType {
    private struct Face {
        let file: String
        /// Weight on the variable axis, for the fonts that have one.
        var weight: CGFloat?
        /// These faces differ a lot in apparent size. The factor brings them to the size the layout was designed for.
        let scale: CGFloat
        /// Cap height, used to centre the line box on the capitals.
        let caps: CGFloat
        let fallback: String
        var liningFigures = true
        /// Comes with macOS instead of with the app; `file` is empty and `fallback` is the face.
        static func mac(_ name: String, _ scale: CGFloat) -> Face { Face(file: "", scale: scale, caps: 0, fallback: name) }
    }

    static func font(_ role: SkinTextRole, _ size: CGFloat, skin: AppSkin = ThemeState.shared.skin) -> Font {
        Font(ctFont(role, size, skin: skin))
    }

    static func ctFont(_ role: SkinTextRole, _ size: CGFloat, skin: AppSkin = ThemeState.shared.skin) -> CTFont {
        let face = face(role, skin)
        return FontShelf.shared.font(file: face.file, weight: face.weight, size: size * face.scale, caps: face.caps, scale: face.scale, fallback: face.fallback, lining: face.liningFigures)
    }

    private static func face(_ role: SkinTextRole, _ skin: AppSkin) -> Face {
        switch skin {
        case .stainedGlass:
            switch role {
            case .body: return Face(file: "Grenze", weight: 500, scale: 1.17, caps: 0.60, fallback: "Cochin")
            case .strong, .label: return Face(file: "Grenze", weight: 660, scale: 1.17, caps: 0.61, fallback: "Cochin-Bold")
            case .figure: return Face(file: "Grenze", weight: 660, scale: 1.14, caps: 0.61, fallback: "Cochin-Bold")
            case .display: return Face(file: "GrenzeGotisch", weight: 620, scale: 1.20, caps: 0.60, fallback: "Luminari-Regular")
            }
        case .arcana:
            switch role {
            case .body: return Face(file: "GoudyBookletter1911", scale: 1.17, caps: 0.67, fallback: "HoeflerText-Regular", liningFigures: false)
            case .strong: return Face(file: "Amarante-Regular", scale: 1.00, caps: 0.75, fallback: "HoeflerText-Black")
            case .figure, .display: return Face(file: "Amarante-Regular", scale: 1.02, caps: 0.75, fallback: "Herculanum")
            case .label: return Face(file: "Federant-Regular", scale: 1.05, caps: 0.71, fallback: "Herculanum")
            }
        case .bountyBoard:
            switch role {
            case .body: return Face(file: "IMFeENrm28P", scale: 1.13, caps: 0.69, fallback: "Baskerville", liningFigures: false)
            case .strong, .label: return Face(file: "LeagueGothic", scale: 1.27, caps: 0.74, fallback: "DINCondensed-Bold")
            case .figure: return Face(file: "LeagueGothic", scale: 1.22, caps: 0.74, fallback: "DINCondensed-Bold")
            case .display: return Face(file: "HoltwoodOneSC-Regular", scale: 0.70, caps: 0.75, fallback: "SuperClarendon-Black")
            }
        case .inGame:
            switch role {
            case .body: return Face(file: "AlegreyaSans-Medium", scale: 1.13, caps: 0.64, fallback: "GillSans")
            case .strong: return Face(file: "AlegreyaSans-ExtraBold", scale: 1.13, caps: 0.65, fallback: "GillSans-SemiBold")
            case .label: return Face(file: "AlegreyaSansSC-ExtraBold", scale: 1.13, caps: 0.65, fallback: "GillSans-SemiBold")
            case .figure: return Face(file: "Eczar", weight: 650, scale: 1.02, caps: 0.65, fallback: "Rockwell-Bold")
            case .display: return Face(file: "Eczar", weight: 700, scale: 1.02, caps: 0.65, fallback: "Rockwell-Bold")
            }
        case .mayhem:
            switch role {
            case .body, .strong, .label: return Face(file: "SedgwickAve-Regular", scale: 0.96, caps: 0.90, fallback: "MarkerFelt-Thin")
            case .figure: return Face(file: "SedgwickAve-Regular", scale: 0.92, caps: 0.90, fallback: "MarkerFelt-Wide")
            case .display: return Face(file: "SedgwickAveDisplay-Regular", scale: 0.92, caps: 0.90, fallback: "MarkerFelt-Wide")
            }
        case .ionia:
            switch role {
            case .body: return .mac("HiraMinProN-W3", 0.91)
            case .strong, .label: return .mac("HiraMinProN-W6", 0.89)
            case .figure: return .mac("HiraMinProN-W6", 0.94)
            case .display: return .mac("HiraMinProN-W6", 0.98)
            }
        case .piltover:
            switch role {
            case .body: return .mac("Futura-Medium", 0.95)
            case .strong: return .mac("Futura-Bold", 0.88)
            case .label: return .mac("Futura-Medium", 0.98)
            case .figure: return .mac("Futura-CondensedExtraBold", 1.08)
            case .display: return .mac("Phosphate-Solid", 1.12)
            }
        case .shadowIsles:
            switch role {
            case .body: return .mac("HoeflerText-Regular", 1.10)
            case .strong: return .mac("HoeflerText-Black", 1.03)
            case .label: return .mac("HoeflerText-Regular", 1.14)
            case .figure: return .mac("HoeflerText-Regular", 1.12)
            // A copperplate hand, but figures that can be read.
            case .display: return .mac("SnellRoundhand-Bold+HoeflerText-Regular", 1.20)
            }
        case .starGuardian:
            switch role {
            case .body: return .mac("ChalkboardSE-Regular", 0.97)
            case .strong, .label: return .mac("ChalkboardSE-Bold", 0.95)
            case .figure: return .mac("ChalkboardSE-Bold", 0.98)
            case .display: return .mac(FontShelf.rounded + "heavy", 1.0)
            }
        case .freljord:
            switch role {
            case .body: return .mac("Seravek", 1.05)
            case .strong, .label: return .mac("Seravek-Bold", 1.04)
            case .figure: return .mac("Seravek-Bold", 1.04)
            case .display: return .mac("Skia-Regular_Black", 1.0)
            }
        case .roster:
            switch role {
            case .body: return Face(file: "Philosopher-Regular", scale: 1.10, caps: 0.66, fallback: "Optima-Regular")
            case .strong, .label: return Face(file: "Philosopher-Bold", scale: 1.10, caps: 0.66, fallback: "Optima-Bold")
            case .figure, .display: return Face(file: "Philosopher-Bold", scale: 1.06, caps: 0.66, fallback: "Optima-Bold")
            }
        }
    }
}

/// Loads each face once and hands out sized fonts.
private final class FontShelf: @unchecked Sendable {
    static let shared = FontShelf()
    /// Stands for the round version of the system face, which has no public name.
    static let rounded = "system-rounded-"
    private struct Key: Hashable { let file: String; let weight: CGFloat?; let size: CGFloat }

    private let lock = NSLock()
    private var descriptors: [String: CTFontDescriptor?] = [:]
    private var fonts: [Key: CTFont] = [:]

    func font(file: String, weight: CGFloat?, size: CGFloat, caps: CGFloat, scale: CGFloat, fallback: String, lining: Bool) -> CTFont {
        let key = Key(file: file.isEmpty ? fallback : file, weight: weight, size: size)
        lock.lock()
        defer { lock.unlock() }
        if let known = fonts[key] { return known }
        if file.isEmpty {
            let font = Self.mac(fallback, size)
            fonts[key] = font
            return font
        }
        let base: CTFontDescriptor
        if let known = descriptors[file] {
            base = known ?? CTFontDescriptorCreateWithNameAndSize(fallback as CFString, size)
        } else {
            let loaded = Self.load(file, caps: caps, scale: scale)
            descriptors[file] = .some(loaded)
            base = loaded ?? CTFontDescriptorCreateWithNameAndSize(fallback as CFString, size)
        }
        var attributes: [CFString: Any] = [:]
        if let weight {
            attributes[kCTFontVariationAttribute] = [NSNumber(value: 0x7767_6874): weight]
        }
        if lining {
            attributes[kCTFontFeatureSettingsAttribute] = ["lnum", "tnum"].map {
                [kCTFontOpenTypeFeatureTag as String: $0, kCTFontOpenTypeFeatureValue as String: 1] as [String: Any]
            }
        }
        let font = CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(base, attributes as CFDictionary), size, nil)
        fonts[key] = font
        return font
    }

    /// A face that comes with macOS, with figures that all stand on the line and are equally wide where the face has them.
    private static func mac(_ name: String, _ size: CGFloat) -> CTFont {
        if name.hasPrefix(rounded) {
            let plain = NSFont.systemFont(ofSize: size, weight: name.hasSuffix("heavy") ? .heavy : (name.hasSuffix("bold") ? .bold : .medium))
            return plain.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? plain
        }
        // Letters from the first face, figures and signs from the second.
        if let plus = name.firstIndex(of: "+") {
            let hand = String(name[..<plus]), plain = mac(String(name[name.index(after: plus)...]), size * 0.92)
            guard let letters = CFCharacterSetCreateMutableCopy(nil, CTFontCopyCharacterSet(CTFontCreateWithName(hand as CFString, size, nil))) else { return plain }
            CFCharacterSetRemoveCharactersInString(letters, "0123456789%,.:/+-–" as CFString)
            let mixed = CTFontDescriptorCreateCopyWithAttributes(CTFontDescriptorCreateWithNameAndSize(hand as CFString, size), [kCTFontCharacterSetAttribute: letters, kCTFontCascadeListAttribute: [CTFontCopyFontDescriptor(plain)]] as CFDictionary)
            return CTFontCreateWithFontDescriptor(mixed, size, nil)
        }
        let features = [[kCTFontFeatureTypeIdentifierKey: 21, kCTFontFeatureSelectorIdentifierKey: 1], [kCTFontFeatureTypeIdentifierKey: 6, kCTFontFeatureSelectorIdentifierKey: 0]]
        let base = CTFontDescriptorCreateWithNameAndSize(name as CFString, size)
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(base, [kCTFontFeatureSettingsAttribute: features] as CFDictionary), size, nil)
    }

    /// Several of these faces have very tall line boxes (Eczar needs 1.8 times its size). A working copy with an
    /// even box goes into the caches folder, so text of every skin sits where the layout expects it.
    private static func load(_ file: String, caps: CGFloat, scale: CGFloat) -> CTFontDescriptor? {
        guard let source = SkinResources.url("Fonts/\(file).ttf"), let data = try? Data(contentsOf: source) else { return nil }
        var url = source
        let line = 1.22 / scale
        if let tuned = tuned(data, ascent: (line + caps) / 2, descent: (line - caps) / 2, opensZero: file.hasPrefix("SedgwickAve")),
           let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let folder = caches.appendingPathComponent("PrismaticSkinFonts/v4", isDirectory: true)
            let copy = folder.appendingPathComponent("\(file).ttf")
            if (try? Data(contentsOf: copy)) == tuned {
                url = copy
            } else if (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil,
                      (try? tuned.write(to: copy, options: .atomic)) != nil {
                url = copy
            }
        }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        if let found = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor], let first = found.first { return first }
        return (CTFontManagerCreateFontDescriptorsFromURL(source as CFURL) as? [CTFontDescriptor])?.first
    }

    private static func tuned(_ data: Data, ascent: CGFloat, descent: CGFloat, opensZero: Bool) -> Data? {
        var bytes = [UInt8](data)
        func u16(_ i: Int) -> Int { Int(bytes[i]) << 8 | Int(bytes[i + 1]) }
        func u32(_ i: Int) -> Int { u16(i) << 16 | u16(i + 2) }
        guard bytes.count > 12 else { return nil }
        var tables: [String: Int] = [:]
        for t in 0..<u16(4) {
            let record = 12 + t * 16
            guard record + 16 <= bytes.count else { return nil }
            tables[String(decoding: bytes[record..<record + 4], as: UTF8.self)] = u32(record + 8)
        }
        guard let head = tables["head"], let hhea = tables["hhea"], hhea + 10 <= bytes.count, head + 20 <= bytes.count else { return nil }
        let em = CGFloat(u16(head + 18))
        func put(_ value: CGFloat, at i: Int) {
            let v = UInt16(bitPattern: Int16(max(-32000, min(32000, value.rounded()))))
            bytes[i] = UInt8(v >> 8)
            bytes[i + 1] = UInt8(v & 0xFF)
        }
        put(ascent * em, at: hhea + 4)
        put(-descent * em, at: hhea + 6)
        put(0, at: hhea + 8)
        if let os2 = tables["OS/2"], os2 + 78 <= bytes.count {
            put(ascent * em, at: os2 + 68)
            put(-descent * em, at: os2 + 70)
            put(0, at: os2 + 72)
            put(ascent * em, at: os2 + 74)
            put(descent * em, at: os2 + 76)
        }
        if opensZero { openZero(&bytes, tables) }
        return Data(bytes)
    }

    /// The handwriting strikes its zeros through, and at the size of a list "100%" reads like "188%". In the working copy
    /// the outline of the zero becomes a reference to the capital O, a little narrower, in the middle of the zero's width.
    private static func openZero(_ bytes: inout [UInt8], _ tables: [String: Int]) {
        guard let head = tables["head"], let hhea = tables["hhea"], let hmtx = tables["hmtx"], let loca = tables["loca"], let glyf = tables["glyf"], let cmap = tables["cmap"],
              hhea + 36 <= bytes.count, head + 52 <= bytes.count, cmap + 4 <= bytes.count else { return }
        func u16(_ i: Int) -> Int { i >= 0 && i + 1 < bytes.count ? Int(bytes[i]) << 8 | Int(bytes[i + 1]) : 0 }
        func i16(_ i: Int) -> Int { Int(Int16(bitPattern: UInt16(u16(i)))) }
        func u32(_ i: Int) -> Int { u16(i) << 16 | u16(i + 2) }
        /// Looks a letter up in the first character map of format 4.
        func glyph(_ letter: Int) -> Int? {
            for record in 0..<u16(cmap + 2) {
                let map = cmap + u32(cmap + 8 + record * 8)
                guard u16(map) == 4 else { continue }
                let double = u16(map + 6), ends = map + 14, starts = ends + double + 2, deltas = starts + double, offsets = deltas + double
                for s in stride(from: 0, to: double, by: 2) where u16(ends + s) >= letter {
                    guard u16(starts + s) <= letter else { return nil }
                    let offset = u16(offsets + s)
                    guard offset != 0 else { return (letter + u16(deltas + s)) & 0xFFFF }
                    let found = u16(offsets + s + offset + 2 * (letter - u16(starts + s)))
                    return found == 0 ? nil : (found + u16(deltas + s)) & 0xFFFF
                }
            }
            return nil
        }
        let isLong = u16(head + 50) == 1
        func place(_ glyph: Int) -> Int { isLong ? u32(loca + glyph * 4) : u16(loca + glyph * 2) * 2 }
        guard let zero = glyph(0x30), let round = glyph(0x4F), zero != round else { return }
        let from = glyf + place(zero), room = place(zero + 1) - place(zero), letter = glyf + place(round)
        guard room >= 24, from + room <= bytes.count, letter + 10 <= bytes.count, i16(letter) > 0 else { return }
        let share = 0.88, left = i16(letter + 2), low = i16(letter + 4), right = i16(letter + 6), high = i16(letter + 8)
        let wide = Double(right - left) * share, advance = Double(u16(hmtx + min(zero, u16(hhea + 34) - 1) * 4)), shift = (advance - wide) / 2 - Double(left) * share
        // A compound glyph: its box, then one part with a place and a scale for each axis.
        let words = [-1, Int(((advance - wide) / 2).rounded()), low, Int(((advance + wide) / 2).rounded()), high, 0x0001 | 0x0002 | 0x0040, round, Int(shift.rounded()), 0, Int(share * 16384), 16384]
        for (i, word) in words.enumerated() {
            let value = UInt16(truncatingIfNeeded: word)
            bytes[from + i * 2] = UInt8(value >> 8)
            bytes[from + i * 2 + 1] = UInt8(value & 0xFF)
        }
    }
}

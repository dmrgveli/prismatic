import AppKit
import SwiftUI

/// One set of inks. Every skin has two: one that reads on its dark ground and one that reads on its light sheets.
struct SkinInks: Sendable {
    /// The material itself, a lighter sheet, an inset field, and a field under the pointer or selected.
    var base, raised, field, fieldHover: UInt32
    var line, lineStrong: UInt32
    var ink, ink2, ink3: UInt32
    /// The accent as text, as a fill, and what is written on that fill.
    var accent, accentFill, onAccent: UInt32
    var win, loss, ally, info, gold: UInt32
    var silver, prismatic, magenta: UInt32
}

/// The same meanings as areas of colour: glass, printed plates, paint. Text shades of gold or violet look dull when they fill something.
struct SkinPaints: Sendable {
    var win, loss, ally, info, gold, silver, prismatic, magenta: UInt32
}

/// Colours that pick the right ink for the ground they sit on. A light sheet switches its content to the light
/// colour scheme, a dark one to the dark scheme, and every token below follows.
public struct SkinPalette: Sendable {
    public let canvas, panel, surface, surfaceHover, hairline, hairlineStrong: Color
    public let inkPrimary, inkSecondary, inkMuted: Color
    public let accent, accentFill, onAccent: Color
    public let win, loss, ally, info, gold: Color
    public let silver, prismatic, magenta: Color
    /// The colour behind everything, for window backgrounds and image tints.
    let groundHex: UInt32
    let night: SkinInks
    let paper: SkinInks
    let paints: SkinPaints

    init(night: SkinInks, paper: SkinInks, paints: SkinPaints, groundIsDark: Bool) {
        func duo(_ key: KeyPath<SkinInks, UInt32>) -> Color {
            Color(nsColor: NSColor.skin(light: paper[keyPath: key], dark: night[keyPath: key]))
        }
        canvas = duo(\.base)
        panel = duo(\.raised)
        surface = duo(\.field)
        surfaceHover = duo(\.fieldHover)
        hairline = duo(\.line)
        hairlineStrong = duo(\.lineStrong)
        inkPrimary = duo(\.ink)
        inkSecondary = duo(\.ink2)
        inkMuted = duo(\.ink3)
        accent = duo(\.accent)
        accentFill = duo(\.accentFill)
        onAccent = duo(\.onAccent)
        win = duo(\.win)
        loss = duo(\.loss)
        ally = duo(\.ally)
        info = duo(\.info)
        gold = duo(\.gold)
        silver = duo(\.silver)
        prismatic = duo(\.prismatic)
        magenta = duo(\.magenta)
        groundHex = groundIsDark ? night.base : paper.base
        self.night = night
        self.paper = paper
        self.paints = paints
    }

    /// The area colour that belongs to a token, or nil for a colour that is not one.
    func paint(_ color: Color) -> UInt32? {
        switch color {
        case accent, accentFill: return night.accentFill
        case win: return paints.win
        case loss: return paints.loss
        case ally: return paints.ally
        case info: return paints.info
        case gold: return paints.gold
        case silver: return paints.silver
        case prismatic: return paints.prismatic
        case magenta: return paints.magenta
        default: return nil
        }
    }

    static func of(_ skin: AppSkin, _ mode: AppGameMode) -> SkinPalette {
        table[skin]![mode.index]
    }

    /// Built once, so the same token is always the same colour object and `==` keeps working.
    private static let table: [AppSkin: [SkinPalette]] = Dictionary(uniqueKeysWithValues: AppSkin.allCases.map { skin in
        (skin, AppGameMode.allCases.map { make(skin, $0) })
    })
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
        )
    }

    static func skin(light: UInt32, dark: UInt32) -> NSColor {
        let onPaper = NSColor(hex: light), onNight = NSColor(hex: dark)
        return NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? onNight : onPaper
        }
    }
}

extension Color {
    /// A fixed colour that belongs to a material (lead, ink, brass), whatever ground it is drawn on.
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255, opacity: alpha
        )
    }
}

// MARK: - The inks

private extension SkinPalette {
    static func make(_ skin: AppSkin, _ mode: AppGameMode) -> SkinPalette {
        switch skin {
        case .stainedGlass: return stainedGlass
        case .arcana: return arcana(mode)
        case .bountyBoard: return bountyBoard
        case .inGame: return inGame(mode)
        case .mayhem: return mayhem
        case .roster: return roster(mode)
        case .ionia: return ionia(mode)
        case .piltover: return piltover(mode)
        case .shadowIsles: return shadowIsles(mode)
        case .starGuardian: return starGuardian(mode)
        case .freljord: return freljord(mode)
        }
    }

    /// Stone and lead, with parchment-coloured panes for reading.
    static var stainedGlass: SkinPalette {
        SkinPalette(
            night: SkinInks(
                base: 0x26231F, raised: 0x322D27, field: 0x1B1916, fieldHover: 0x413A31,
                line: 0x4A4339, lineStrong: 0x6B6152,
                ink: 0xF6ECD2, ink2: 0xDCD0B4, ink3: 0xB3A88F,
                accent: 0xFFD873, accentFill: 0xF0B429, onAccent: 0x17120C,
                win: 0x8DB8FF, loss: 0xFF9A93, ally: 0xA6D68F, info: 0xB7C7DC, gold: 0xFFD873,
                silver: 0xCDD3DC, prismatic: 0xD0AEFC, magenta: 0xF2A0C8
            ),
            paper: SkinInks(
                base: 0xEFE4BF, raised: 0xF6EDCC, field: 0xE0D3A8, fieldHover: 0xCFBF8C,
                line: 0xB9AA7C, lineStrong: 0x5E5236,
                ink: 0x17120C, ink2: 0x3A311F, ink3: 0x5A4F35,
                accent: 0x1C469C, accentFill: 0xF0B429, onAccent: 0x17120C,
                win: 0x1C469C, loss: 0xA01626, ally: 0x2A6229, info: 0x3A4F6B, gold: 0x744B00,
                silver: 0x4D5765, prismatic: 0x5A2F9C, magenta: 0x9B1F5E
            ),
            paints: SkinPaints(win: 0x2D63C6, loss: 0xB9252C, ally: 0x3E8C55, info: 0x6C9BB4, gold: 0xE9AF38, silver: 0xAEBFC9, prismatic: 0x7D4BC0, magenta: 0xB63A7C),
            groundIsDark: true
        )
    }

    /// Each map gets its own table cloth: red for the bridge, green for the Rift, indigo for the Arena.
    static func arcana(_ mode: AppGameMode) -> SkinPalette {
        let cloth: (base: UInt32, raised: UInt32, field: UInt32, hover: UInt32, line: UInt32)
        switch mode {
        case .aram: cloth = (0xA82B20, 0xB5372B, 0x8A1E15, 0x7D1810, 0x7D1810)
        case .summonersRift: cloth = (0x2A5B45, 0x336A51, 0x1F4735, 0x1A3D2D, 0x1A3D2D)
        case .arena: cloth = (0x2F3A73, 0x3A4685, 0x242D5C, 0x1D254D, 0x1D254D)
        }
        return SkinPalette(
            night: SkinInks(
                base: cloth.base, raised: cloth.raised, field: cloth.field, fieldHover: cloth.hover,
                line: cloth.line, lineStrong: 0xE8A92C,
                ink: 0xFFF4DC, ink2: 0xFBE6CB, ink3: 0xF9DFC4,
                accent: 0xFFE3A3, accentFill: 0xE8A92C, onAccent: 0x17110F,
                win: 0xD3EEF2, loss: 0xFFDCC2, ally: 0xDDF0BE, info: 0xDCEBEE, gold: 0xFFDF8C,
                silver: 0xF0ECE4, prismatic: 0xF3DDFB, magenta: 0xFFD6E4
            ),
            paper: SkinInks(
                base: 0xF3E8CA, raised: 0xF9F1DA, field: 0xE6D8B2, fieldHover: 0xD8C799,
                line: 0xBBAA7F, lineStrong: 0x17110F,
                ink: 0x17110F, ink2: 0x3C3024, ink3: 0x5E4F3C,
                accent: 0x7F4A00, accentFill: 0xE8A92C, onAccent: 0x17110F,
                win: 0x1D5F73, loss: 0xAF2C1C, ally: 0x3D6420, info: 0x3F5663, gold: 0x7F4A00,
                silver: 0x55595F, prismatic: 0x6B2F7E, magenta: 0x9C2450
            ),
            paints: SkinPaints(win: 0x1E6680, loss: 0xC13324, ally: 0x4B7F3C, info: 0x6A8794, gold: 0xE8A92C, silver: 0xA9AEA6, prismatic: 0x7A4393, magenta: 0xB24471),
            groundIsDark: true
        )
    }

    /// Printed in two inks, black and red, on whatever paper was cheap that week.
    static var bountyBoard: SkinPalette {
        SkinPalette(
            night: SkinInks(
                base: 0x35342C, raised: 0x434136, field: 0x26251F, fieldHover: 0x55523F,
                line: 0x5D5A4B, lineStrong: 0x9A9374,
                ink: 0xF7EED6, ink2: 0xE2D6B8, ink3: 0xC4B898,
                accent: 0xF2C96D, accentFill: 0xA3211A, onAccent: 0xF9F0D8,
                win: 0xACDCE2, loss: 0xFFAE9A, ally: 0xBDDE9E, info: 0xCCD8D4, gold: 0xF2C96D,
                silver: 0xD9DCDA, prismatic: 0xDCC8F2, magenta: 0xF4B8CA
            ),
            paper: SkinInks(
                base: 0xEFE2C2, raised: 0xF6ECD0, field: 0xDFD0AA, fieldHover: 0xCFBD92,
                line: 0xA8966C, lineStrong: 0x1C140D,
                ink: 0x1C140D, ink2: 0x3D3020, ink3: 0x5A4A33,
                accent: 0x7C3A0C, accentFill: 0xA3211A, onAccent: 0xF9F0D8,
                win: 0x1F5C60, loss: 0xA3211A, ally: 0x3E5F1D, info: 0x41535A, gold: 0x6E4A06,
                silver: 0x54534B, prismatic: 0x5B3480, magenta: 0x8C2350
            ),
            paints: SkinPaints(win: 0x245E63, loss: 0xA8241D, ally: 0x4A6A2C, info: 0x54697A, gold: 0xC98D1C, silver: 0x8F8A7A, prismatic: 0x61409A, magenta: 0x8F3560),
            groundIsDark: true
        )
    }

    /// Slate, bronze and lit gold. Dark all the way down; the light set is only for gold-lit controls.
    static func inGame(_ mode: AppGameMode) -> SkinPalette {
        let ground: (base: UInt32, raised: UInt32, field: UInt32, hover: UInt32)
        switch mode {
        case .aram: ground = (0x0B1015, 0x131C23, 0x070B0E, 0x1E2C35)
        case .summonersRift: ground = (0x0A120E, 0x132019, 0x060C09, 0x1D3228)
        case .arena: ground = (0x130E14, 0x201822, 0x0C080D, 0x322535)
        }
        return SkinPalette(
            night: SkinInks(
                base: ground.base, raised: ground.raised, field: ground.field, fieldHover: ground.hover,
                line: 0x4B3417, lineStrong: 0x8A6535,
                ink: 0xF5EDD8, ink2: 0xD5CAAE, ink3: 0xAA9F86,
                accent: 0xFFD76A, accentFill: 0xE8B94F, onAccent: 0x1C1206,
                win: 0x8CC4FF, loss: 0xFF8A78, ally: 0x8FE07C, info: 0xA9C6D8, gold: 0xFFD76A,
                silver: 0xCFD6DC, prismatic: 0xC9A6FF, magenta: 0xFF9CC8
            ),
            paper: SkinInks(
                base: 0xE8B94F, raised: 0xF2CC6E, field: 0xD4A43A, fieldHover: 0xC08F2A,
                line: 0xB07F22, lineStrong: 0x5B3D0E,
                ink: 0x1C1206, ink2: 0x35240C, ink3: 0x4A3412,
                accent: 0x1C1206, accentFill: 0x1C1206, onAccent: 0xFFE9B0,
                win: 0x0F3159, loss: 0x64150A, ally: 0x153B0E, info: 0x1A323E, gold: 0x3B2604,
                silver: 0x2F3438, prismatic: 0x3A1A6C, magenta: 0x5E0E39
            ),
            paints: SkinPaints(win: 0x86B9F5, loss: 0xF0786B, ally: 0x7FD47C, info: 0x9DB4C4, gold: 0xE3B04B, silver: 0xB8C7D2, prismatic: 0xB78BF0, magenta: 0xE88BB8),
            groundIsDark: true
        )
    }

    /// Photocopy black on paper, plus three markers.
    static var mayhem: SkinPalette {
        SkinPalette(
            night: SkinInks(
                base: 0x141016, raised: 0x221C25, field: 0x2B2530, fieldHover: 0x3D3543,
                line: 0x4C434F, lineStrong: 0x958B98,
                ink: 0xF7F5EF, ink2: 0xDEDAD2, ink3: 0xB6B0B8,
                accent: 0xF7EE00, accentFill: 0xF7EE00, onAccent: 0x141016,
                win: 0x4FD8F7, loss: 0xFF7FBA, ally: 0x9BE870, info: 0xA8DFF0, gold: 0xF7EE00,
                silver: 0xD8D8DC, prismatic: 0xD3A8FF, magenta: 0xFF7FBA
            ),
            paper: SkinInks(
                base: 0xF1EFE8, raised: 0xFBFAF6, field: 0xE4E1D7, fieldHover: 0xD3CFC1,
                line: 0xB4AFA1, lineStrong: 0x141016,
                ink: 0x141016, ink2: 0x3A343C, ink3: 0x5D565F,
                accent: 0x141017, accentFill: 0xF7EE00, onAccent: 0x141016,
                win: 0x006082, loss: 0xB80050, ally: 0x226A15, info: 0x44545F, gold: 0x6F5800,
                silver: 0x5C5863, prismatic: 0x6E2BC2, magenta: 0xB80050
            ),
            paints: SkinPaints(win: 0x19C3F0, loss: 0xFF2F86, ally: 0x5BD65B, info: 0xA9B4C2, gold: 0xFFB400, silver: 0xB9C2CC, prismatic: 0xB07CFF, magenta: 0xFF6AC1),
            groundIsDark: false
        )
    }

    /// Ice for the bridge, moss light for the Rift, sand for the Arena. Ink stays navy.
    static func roster(_ mode: AppGameMode) -> SkinPalette {
        let ground: (base: UInt32, raised: UInt32, field: UInt32, hover: UInt32, line: UInt32)
        switch mode {
        case .aram: ground = (0xDDE6E8, 0xEEF3F4, 0xCBD8DC, 0xB6C7CD, 0xA9BDC5)
        case .summonersRift: ground = (0xDFE7DC, 0xF0F4EC, 0xCEDAC8, 0xB9CAB2, 0xACBFA5)
        case .arena: ground = (0xEBE3D6, 0xF7F2E9, 0xDDD1BD, 0xCDBEA5, 0xC2B296)
        }
        return SkinPalette(
            night: SkinInks(
                base: 0x15212B, raised: 0x1F2E3A, field: 0x0E1820, fieldHover: 0x2C3E4C,
                line: 0x3A4C5A, lineStrong: 0x7D93A2,
                ink: 0xFBF7EC, ink2: 0xDFE4E2, ink3: 0xB4C0C7,
                accent: 0xF0C35E, accentFill: 0xE0A93B, onAccent: 0x15212B,
                win: 0x8FBCFF, loss: 0xFF9B8A, ally: 0xA7DCA0, info: 0xBCD0DA, gold: 0xF0C35E,
                silver: 0xD5DDE2, prismatic: 0xCDB2FF, magenta: 0xF5A8CB
            ),
            paper: SkinInks(
                base: ground.base, raised: ground.raised, field: ground.field, fieldHover: ground.hover,
                line: ground.line, lineStrong: 0x15212B,
                ink: 0x15212B, ink2: 0x34434D, ink3: 0x4A5A64,
                accent: 0x6B4700, accentFill: 0xE0A93B, onAccent: 0x15212B,
                win: 0x1652A8, loss: 0x9F2114, ally: 0x205A28, info: 0x3F5762, gold: 0x6B4700,
                silver: 0x465560, prismatic: 0x5C3FB0, magenta: 0xA0265F
            ),
            paints: SkinPaints(win: 0x1F62C4, loss: 0xC02E22, ally: 0x2C7A3A, info: 0x64859A, gold: 0xE0A93B, silver: 0x8FA3AE, prismatic: 0x6B46C0, magenta: 0xB5397B),
            groundIsDark: false
        )
    }
}

import SwiftUI

extension SkinPalette {
    /// Ink on gold leaf in spring and autumn, on silver leaf by moonlight. Azurite for a win, cinnabar for a loss, malachite for what stands out.
    static func ionia(_ mode: AppGameMode) -> SkinPalette {
        let leaf: UInt32 = [0xD8A840, 0xD5A646, 0xB6BBC1][mode.index]
        return SkinPalette(
            night: SkinInks(
                base: 0x101D44, raised: 0x1B2A58, field: 0x0B1533, fieldHover: 0x2A3C72,
                line: 0x3F5390, lineStrong: 0xD8B25A,
                ink: 0xFBECCB, ink2: 0xEAD7AE, ink3: 0xC9B78F,
                accent: 0xF7CE74, accentFill: 0xB0251A, onAccent: 0xFBECCB,
                win: 0xA9C8FF, loss: 0xFFA58F, ally: 0xBFE3A0, info: 0xB9CCE6, gold: 0xF7CE74,
                silver: 0xDDE2EA, prismatic: 0xD6BEFF, magenta: 0xFFB0CF
            ),
            paper: SkinInks(
                base: leaf, raised: 0xF7EEDA, field: 0xEADDBF, fieldHover: 0xDCC998,
                line: 0xB79E6C, lineStrong: 0x1C120C,
                ink: 0x1A110B, ink2: 0x3B2C1E, ink3: 0x4B3A28,
                accent: 0x094A3C, accentFill: 0xB0251A, onAccent: 0xFBECCB,
                win: 0x1A3880, loss: 0x821209, ally: 0x284A14, info: 0x2B4258, gold: 0x5A3903,
                silver: 0x4A515C, prismatic: 0x55318F, magenta: 0x8E1F55
            ),
            paints: SkinPaints(win: 0x3A62B8, loss: 0xC23A24, ally: 0x6B9440, info: 0x5A80A8, gold: 0xDDA02A, silver: 0x9AA4B2, prismatic: 0x7E57BE, magenta: 0xC24A82),
            groundIsDark: false
        )
    }

    /// The five inks of the poster. Every map is printed with its own set.
    static func piltover(_ mode: AppGameMode) -> SkinPalette {
        // The rust of the poster, a little deeper where something is written on it.
        let p = PiltoverCraft.sets[mode.index], fill: UInt32 = [0xB5521E, 0xB0402F, 0xB32E20][mode.index]
        let raised: UInt32 = [0x19404A, 0x252B5C, 0x2F2522][mode.index], field: UInt32 = [0x0B1F24, 0x101432, 0x160F0E][mode.index], hover: UInt32 = [0x2A5F68, 0x3D4785, 0x4A3A34][mode.index], line: UInt32 = [0x3C6E75, 0x4F5A9C, 0x64524A][mode.index]
        let sheet: (UInt32, UInt32, UInt32, UInt32) = [(0xF9EDCD, 0xEDD9A8, 0xE2C27C, 0xC4A66A), (0xFCF1DC, 0xF4DDBB, 0xF0C795, 0xCFA982), (0xF8EBCF, 0xEBD6AC, 0xDDB97C, 0xBD9C68)][mode.index]
        let second: (UInt32, UInt32) = [(0x2C464B, 0x46595A), (0x333968, 0x4C5078), (0x43352F, 0x5E4E44)][mode.index]
        return SkinPalette(
            night: SkinInks(
                base: p.ink, raised: raised, field: field, fieldHover: hover,
                line: line, lineStrong: p.gold,
                ink: p.cream, ink2: 0xE9DAB2, ink3: 0xC6BB96,
                accent: p.gold, accentFill: fill, onAccent: 0xFFF6DD,
                win: [0x9BD8E6, 0xAFC4FF, 0xB5D2DC][mode.index], loss: [0xF7A27E, 0xFFA898, 0xFF9A80][mode.index], ally: 0xC2DF9A, info: 0xB8CED2, gold: 0xF6C566,
                silver: 0xD8DEDA, prismatic: 0xD8C0FF, magenta: 0xFFB2CC
            ),
            paper: SkinInks(
                base: p.cream, raised: sheet.0, field: sheet.1, fieldHover: sheet.2,
                line: sheet.3, lineStrong: p.ink,
                ink: p.ink, ink2: second.0, ink3: second.1,
                accent: [0x9A3E10, 0xA8322A, 0x9A2014][mode.index], accentFill: fill, onAccent: 0xFFF6DD,
                win: [0x14586B, 0x2C3F9A, 0x2E4F5C][mode.index], loss: 0xA6300F, ally: 0x3F6318, info: 0x3A5963, gold: 0x7A4C00,
                silver: 0x4E5C5C, prismatic: 0x573A8A, magenta: 0x8E2450
            ),
            paints: SkinPaints(win: [0x3A8C9A, 0x6478C4, 0x6C93A0][mode.index], loss: [0xC9502C, 0xD8584A, 0xB32E20][mode.index], ally: 0x7C9A3E, info: 0x6C8E98, gold: p.gold, silver: 0xA9B3AE, prismatic: 0x8262B8, magenta: 0xC24E7C),
            groundIsDark: true
        )
    }

    /// Sepia on albumen paper, silver on glass, on black velvet.
    static func shadowIsles(_ mode: AppGameMode) -> SkinPalette {
        let velvet: UInt32 = [0x080A0A, 0x080A0F, 0x0E0909][mode.index]
        return SkinPalette(
            night: SkinInks(
                base: velvet, raised: 0x17191B, field: 0x0F1112, fieldHover: 0x2B2F31,
                line: 0x3B4142, lineStrong: 0x93A79E,
                ink: 0xF1EDE2, ink2: 0xD8D4C7, ink3: 0xB0AC9F,
                accent: 0x8FF0CB, accentFill: 0x8F2418, onAccent: 0xFBF3E0,
                win: 0xA2E4EA, loss: 0xF59A86, ally: 0xBFE09E, info: 0xBACCD0, gold: 0xEACB8C,
                silver: 0xD5D9D6, prismatic: 0xD0BAF6, magenta: 0xF3AAC9
            ),
            paper: SkinInks(
                base: 0xE9DDC3, raised: 0xEFE4CC, field: 0xDFD0B0, fieldHover: 0xCDB98E,
                line: 0xB59F77, lineStrong: 0x2C1A12,
                ink: 0x2A1911, ink2: 0x4A3627, ink3: 0x64503C,
                accent: 0x8F2418, accentFill: 0x8F2418, onAccent: 0xFBF3E0,
                win: 0x1A5263, loss: 0x9A2817, ally: 0x3E5F1D, info: 0x40555A, gold: 0x764E06,
                silver: 0x515757, prismatic: 0x56378A, magenta: 0x8A2255
            ),
            paints: SkinPaints(win: 0x3E8A9C, loss: 0xB5432B, ally: 0x74A04A, info: 0x7D9599, gold: 0xC8983C, silver: 0xA2AAA7, prismatic: 0x8564BA, magenta: 0xBA5080),
            groundIsDark: true
        )
    }

    /// Gel pens on white paper: dotted over the bridge, squared over the Rift, ruled over the Arena.
    static func starGuardian(_ mode: AppGameMode) -> SkinPalette {
        let page: UInt32 = [0xFBFAFE, 0xF9FDFB, 0xFFFBFC][mode.index]
        return SkinPalette(
            night: SkinInks(
                base: 0x2F2A63, raised: 0x3D3780, field: 0x262152, fieldHover: 0x504A9A,
                line: 0x5F58A8, lineStrong: 0xC9BFF2,
                ink: 0xFFFFFF, ink2: 0xEAE4FA, ink3: 0xC9C1E6,
                accent: 0xFFB3D3, accentFill: 0xF47BAA, onAccent: 0x2F2A63,
                win: 0xA9D8FF, loss: 0xFFABB8, ally: 0xB4ECC4, info: 0xC2D2F4, gold: 0xFFE08A,
                silver: 0xDFE2F2, prismatic: 0xDCC6FF, magenta: 0xFFB3DA
            ),
            paper: SkinInks(
                base: page, raised: 0xFFFFFF, field: 0xF2EDFB, fieldHover: 0xE3DAF6,
                line: 0xCDC2E8, lineStrong: 0x2F2A63,
                ink: 0x2B265C, ink2: 0x48427C, ink3: 0x625B95,
                accent: 0xB8206A, accentFill: 0xF47BAA, onAccent: 0x2F2A63,
                win: 0x1A62AE, loss: 0xC6283C, ally: 0x1E6E46, info: 0x46608E, gold: 0x7E5600,
                silver: 0x5A6080, prismatic: 0x6B3CC0, magenta: 0xB01E78
            ),
            paints: SkinPaints(win: 0x5FB0F0, loss: 0xF2627A, ally: 0x5CCB8E, info: 0x9DB2E4, gold: 0xF9CF45, silver: 0xB9C0DA, prismatic: 0xA594EC, magenta: 0xF47BC0),
            groundIsDark: false
        )
    }

    /// Firelight on timber, under the sky that belongs to the map.
    static func freljord(_ mode: AppGameMode) -> SkinPalette {
        let sky: UInt32 = [0x0A1430, 0x141C40, 0x1A0C2A][mode.index]
        return SkinPalette(
            night: SkinInks(
                base: sky, raised: 0x33241A, field: 0x1D130C, fieldHover: 0x5A3E28,
                line: 0x70543C, lineStrong: 0xD2AE80,
                ink: 0xFFF3DC, ink2: 0xEAD7B8, ink3: 0xCBB292,
                accent: 0xFFC46A, accentFill: 0xB5301F, onAccent: 0xFFF3DC,
                win: 0x9FDCFF, loss: 0xFFA08C, ally: 0xBCE795, info: 0xBFD2E2, gold: 0xFFD37C,
                silver: 0xDDE6EE, prismatic: 0xDAC4FF, magenta: 0xFFB3D3
            ),
            paper: SkinInks(
                base: 0xE4ECF7, raised: 0xF1F6FD, field: 0xD5E0EF, fieldHover: 0xB9CBE2,
                line: 0x9DB2CE, lineStrong: 0x1B2A44,
                ink: 0x14203A, ink2: 0x33425E, ink3: 0x50617E,
                accent: 0x9A2A16, accentFill: 0xB5301F, onAccent: 0xFFF3DC,
                win: 0x14508C, loss: 0x9C2A1C, ally: 0x2D5F24, info: 0x40586A, gold: 0x6C4A05,
                silver: 0x4E5963, prismatic: 0x553594, magenta: 0x8F2558
            ),
            paints: SkinPaints(win: 0x4FA6DC, loss: 0xD2553D, ally: 0x7DB255, info: 0x7F9CB8, gold: 0xE8AA3E, silver: 0xA9B8C6, prismatic: 0x9A72DA, magenta: 0xCB5F92),
            groundIsDark: true
        )
    }
}

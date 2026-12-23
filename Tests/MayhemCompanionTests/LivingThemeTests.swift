import CoreGraphics
import Foundation
import InkEngine
import Testing
@testable import MayhemCompanion

@Suite("Living themes")
struct LivingThemeTests {
    /// Letters have to be readable on every material of every look, on every map, in its own highlight and in that of any champion.
    @Test(arguments: AppSkin.allCases)
    func inksAreReadable(skin: AppSkin) {
        let tints: [UInt32?] = [nil] + stride(from: Float(0), to: 6.2, by: 0.45).map { InkEngine.hex(hue: $0, chroma: 56, light: 60) }
        for mode in AppGameMode.allCases {
            for tint in tints {
                let palette = SkinPalette.of(skin, mode, tint: tint)
                for (name, inks) in [("night", palette.night), ("paper", palette.paper)] {
                    for ground in [inks.base, inks.raised, inks.field] {
                        #expect(InkEngine.contrast(inks.ink, ground) >= 4.5, "\(skin) \(mode) \(name) ink")
                        #expect(InkEngine.contrast(inks.ink2, ground) >= 4.5, "\(skin) \(mode) \(name) second ink")
                    }
                    #expect(InkEngine.contrast(inks.accent, inks.raised) >= 4.5, "\(skin) \(mode) \(name) accent, tint \(tint ?? 0)")
                    #expect(InkEngine.contrast(inks.onAccent, inks.accentFill) >= 4.5, "\(skin) \(mode) \(name) on the accent, tint \(tint ?? 0)")
                }
            }
        }
    }

    @Test func championColourComesFromTheStrongHue() throws {
        func picture(_ paint: (CGContext) -> Void) -> CGImage {
            let c = CGContext(data: nil, width: 120, height: 120, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            c.setFillColor(CGColor(gray: 0.35, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 120, height: 120))
            paint(c)
            return c.makeImage()!
        }
        #expect(InkEngine.signature(of: picture { _ in }) == nil)
        // A lot of skin and a little magic: the magic is what one remembers.
        let mage = try #require(InkEngine.signature(of: picture { c in
            c.setFillColor(CGColor(srgbRed: 0.85, green: 0.66, blue: 0.52, alpha: 1)); c.fill(CGRect(x: 20, y: 20, width: 60, height: 60))
            c.setFillColor(CGColor(srgbRed: 0.1, green: 0.8, blue: 0.2, alpha: 1)); c.fill(CGRect(x: 70, y: 30, width: 34, height: 50))
        }))
        let green = Int(mage >> 8 & 0xFF)
        #expect(green > Int(mage >> 16 & 0xFF) && green > Int(mage & 0xFF))
    }

    /// The highlight never takes the hue of a win or a loss.
    @Test(arguments: AppSkin.allCases)
    func highlightStaysApartFromResults(skin: AppSkin) {
        for hue in stride(from: Float(-3), to: 3.1, by: 0.2) {
            let palette = SkinPalette.of(skin, .aram, tint: InkEngine.hex(hue: hue, chroma: 56, light: 60)), accent = InkEngine.hue(of: palette.night.accentFill)
            for taken in [palette.paints.win, palette.paints.loss] {
                let away = abs(atan2f(sinf(accent - InkEngine.hue(of: taken)), cosf(accent - InkEngine.hue(of: taken))))
                #expect(away > 0.25, "\(skin) hue \(hue)")
            }
        }
    }

    @Test func streaks() {
        #expect(HubFacts.streak([]) == 0)
        #expect(HubFacts.streak([true, true, true, false, true]) == 3)
        #expect(HubFacts.streak([false, false, true]) == -2)
        #expect(Streak.life(2) == 1)
        #expect(Streak.life(5) > Streak.life(3) && Streak.life(3) > 1)
        #expect(Streak.life(-3) < 1)
        #expect(Streak.life(40) <= 2.2)
        #expect(Streak.words(5) == "Five wins in a row")
        #expect(Streak.words(-3) == "Three losses in a row")
    }

    @Test func daylightRunsRoundTheClock() {
        for step in 0..<240 {
            let hour = Double(step) / 10, sky = Daylight.sky(hour), way = Daylight.way(hour)
            #expect((0...1).contains(way), "\(hour)")
            #expect((0...0.35).contains(sky.strength) && (0...0.31).contains(sky.dark), "\(hour)")
        }
        #expect(Daylight.isNight(2) && Daylight.isNight(23) && !Daylight.isNight(12))
        #expect(Daylight.sky(1).dark > Daylight.sky(12).dark)
        // Midnight has no seam.
        #expect(abs(Daylight.sky(23.98).dark - Daylight.sky(0).dark) < 0.01)
    }

    /// Every sound can be played: a real file, nothing broken in it, not clipped, silent at the end.
    @Test(arguments: AppSkin.allCases)
    func sounds(skin: AppSkin) {
        for sound in AppSound.allCases {
            let made = SoundForge.make(sound, skin), all = made.left + made.right
            #expect(!all.contains { !$0.isFinite }, "\(skin) \(sound)")
            let peak = all.map(abs).max() ?? 0
            #expect(peak > 0.2 && peak < 0.95, "\(skin) \(sound) \(peak)")
            #expect(abs(made.left.last ?? 1) < 0.001 && abs(made.right.last ?? 1) < 0.001)
            #expect(Double(made.left.count) / SoundForge.rate < 5.5)
            let file = made.file
            #expect(file.count == 44 + made.left.count * 4 && file.prefix(4) == Data("RIFF".utf8))
        }
    }

    @Test @MainActor func aResultIsToldOnce() {
        UserDefaults.standard.removeObject(forKey: MatchFinale.storageKey)
        func match(_ id: Int64, _ ago: Double) -> ArchivedMatch {
            ArchivedMatch(gameId: id, playedAt: .now.addingTimeInterval(-ago), durationSeconds: 1200, queueId: 2400, gameMode: "KIWI", isMayhem: true, championId: 222, win: true, kills: 1, deaths: 2, assists: 3, damageToChampions: 4, goldEarned: 5, augmentIds: [])
        }
        let app = AppState()
        app.tellResult(of: nil)
        #expect(app.finale == nil)
        // Something from yesterday is no news.
        app.tellResult(of: match(1, 90_000))
        #expect(app.finale == nil)
        app.tellResult(of: match(2, 20))
        #expect(app.finale?.gameId == 2)
        app.finale = nil
        app.tellResult(of: match(2, 20))
        #expect(app.finale == nil)
        app.tellResult(of: match(3, 5))
        #expect(app.finale?.gameId == 3)
    }
}

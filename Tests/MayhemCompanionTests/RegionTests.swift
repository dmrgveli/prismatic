import CoreGraphics
import Foundation
import InkEngine
import Testing
@testable import MayhemCompanion

@Suite("The five regions")
@MainActor
struct RegionTests {
    private static let realms: [Realm] = [.ionia, .piltover, .isles, .star, .freljord]
    private static let folder = [Realm.ionia: "ionia", .piltover: "piltover", .isles: "isles", .star: "star", .freljord: "freljord"]

    @Test("Everything a region is built from ships with the app")
    func picturesAreThere() throws {
        var paths = ["ionia/flora.heic", "piltover/city.heic", "isles/lantern.heic", "star/frame.heic", "star/gem.heic", "freljord/plank.jpg", "freljord/sign.jpg", "freljord/beam.jpg"]
        for realm in Self.realms { paths.append("\(Self.folder[realm]!)/rift.heic") }
        for realm in [Realm.ionia, .piltover, .isles, .freljord] { paths.append("\(Self.folder[realm]!)/emblem.png") }
        for mode in AppGameMode.allCases {
            let name = ["aram", "rift", "arena"][mode.index]
            paths += [Realm.ionia, .freljord].compactMap { $0.plate(mode) } + ["piltover/airship-\(name).heic", "isles/backdrop-\(name).heic"]
        }
        for i in 1...5 { paths += ["star/frame-\(i).heic", "star/gem-\(i).heic"] }
        for path in paths { #expect(RealmAssets.picture(path) != nil, "\(path)") }
    }

    /// Twenty-four matches are twenty-four poros and cranes: a strip with a missing frame would flicker.
    @Test("A strip holds as many frames as the code thinks")
    func stripsAreEven() throws {
        var strips = [Campfire.strip, SpriteStrip(path: "ionia/crane.heic", frames: 11, pace: 13), SpriteStrip(path: "ionia/crane-ink.heic", frames: 11, pace: 13)]
        for seed in 0..<5 { for warm in [true, false] { for jumps in [true, false] { strips.append(PoroSeat.strip(warm, seed, jumps: jumps)) } } }
        for strip in strips {
            let picture = try #require(RealmAssets.picture(strip.path), "\(strip.path)")
            #expect(picture.width % strip.frames == 0, "\(strip.path)")
            #expect(strip.order.allSatisfy { (0..<strip.frames).contains($0) } && strip.order.first == 0)
        }
        #expect(SpriteStrip(path: "", frames: 4, pace: 1, swings: true).order == [0, 1, 2, 3, 2, 1])
    }

    @Test("The menu of a region always leaves room for the page")
    func pagesHaveRoom() {
        for realm in Self.realms {
            for size in [CGSize(width: 740, height: 520), CGSize(width: 1080, height: 720), CGSize(width: 1180, height: 820), CGSize(width: 2560, height: 1080)] {
                let plan = RealmPlan(realm, size)
                #expect(plan.stage.width >= 640 && plan.stage.height >= 400, "\(realm) \(size)")
                #expect(plan.lowered(by: 44).stage.height == plan.stage.height - 44)
                // The picture of the world covers the window or goes on as its mirror image.
                let world = RealmWorld(size, realm)
                #expect(world.scale * 900 >= size.height - 0.5 && world.origin.y <= 0.5 && world.origin.y + 900 * world.scale >= size.height - 0.5, "\(realm) \(size)")
            }
        }
    }

    @Test("A champion stands where the scene wants it, however large its head is")
    func figuresFit() {
        let store = FigureStore.shared
        for alias in ["Samira", "Nautilus", "Teemo", "Chogath", "Yuumi", "AurelionSol", "MonkeyKing"] {
            let champion = ChampionSummary(id: 1, name: alias, alias: alias, squarePortraitPath: nil, roles: nil), shape = store.shape(champion)
            #expect(shape != .unknown, "\(alias) ships with the app")
            let stand = FigureStand(shape, face: CGPoint(x: 700, y: 190), size: 100, low: 500, high: 700, within: 400...1000)
            #expect(stand.body.height <= 701 && stand.body.width <= 600 * 1.181, "\(alias)")
            #expect(stand.frame.insetBy(dx: -1, dy: -1).contains(stand.body))
            let free = stand.reach(stand.body.minY, stand.body.maxY)
            #expect(free.map { $0.lowerBound >= stand.frame.minX - 6 && $0.upperBound <= stand.frame.maxX + 6 } ?? false, "\(alias)")
            let mirrored = FigureStand(shape, face: CGPoint(x: 700, y: 190), size: 100, low: 500, high: 700, isFlipped: true)
            #expect(abs(mirrored.face.midX - 700) < 0.5 && abs(mirrored.face.midY - 190) < 0.5, "\(alias)")
        }
    }

    @Test("Every shipped outline has its mask, its face inside the splash and its 24 rows")
    func outlinesAreWhole() throws {
        struct Entry: Decodable { let face: [Double]; let box: [Double]; let hash: String; let rows: [Double] }
        let url = try #require(SkinResources.url("Realms/figures.json")), all = try JSONDecoder().decode([String: Entry].self, from: Data(contentsOf: url))
        #expect(all.count >= 173)
        for (name, entry) in all {
            #expect(FileManager.default.fileExists(atPath: SkinResources.url("Realms/Figures/\(name).heic")!.path), "\(name)")
            #expect(entry.rows.count == FigureOutline.rowCount * 2 && entry.box.count == 4 && UInt64(entry.hash, radix: 16) != nil, "\(name)")
            #expect((0...1215).contains(entry.face[0]) && (0...717).contains(entry.face[1]) && entry.face[2] > 20, "\(name)")
        }
    }

    /// Winners sit close to the fire. That is the whole point of the camp.
    @Test("The poros of the wins sit nearer to the fire")
    func campIsInOrder() {
        let world = RealmWorld(CGSize(width: 1180, height: 820), .freljord), fire = world.at(Campfire.place.x, Campfire.place.y)
        let games = (0..<24).map { HubFacts.Game(id: Int64($0), championId: 1, win: $0 % 3 != 0, kills: 0, deaths: 0, assists: 0, placement: 0) }
        let seats = FreljordHub.camp(games, width: 976, fire: fire, world: world)
        #expect(seats.count == 24 && Set(seats.map(\.id)).count == 24)
        func far(_ warm: Bool) -> CGFloat { let list = seats.filter { $0.isWarm == warm }; return list.map { hypot($0.foot.x - fire.x, $0.foot.y - fire.y) }.reduce(0, +) / CGFloat(list.count) }
        #expect(far(true) < far(false))
        #expect(!FreljordHub.camp([], width: 976, fire: fire, world: world).isEmpty, "somebody waits even before the first game")
    }

    @Test("The rays of the poster and the ones that can be clicked are the same")
    func raysMeet() {
        let sun = CGPoint(x: 600, y: 300), rect = CGRect(x: 0, y: 0, width: 1200, height: 800), n = 24
        for i in 0..<n {
            let wedge = RayWedge(sun: sun, index: i, count: n, inner: 0).path(in: rect)
            // The press counts from the left: u = (pi + 0.1 - angle) / (pi + 0.2) * n
            let angle = Double.pi + 0.1 - (Double(i) + 0.5) * (Double.pi + 0.2) / Double(n), p = CGPoint(x: sun.x + 260 * cos(angle), y: sun.y - 260 * sin(angle))
            #expect(wedge.contains(p), "ray \(i)")
        }
    }

    @Test("The press works, and a champion nobody has cut out yet can be cut out here")
    func pressPrints() throws {
        // A bright figure in front of something dark.
        let size = CGSize(width: 1215, height: 717), context = try #require(CGContext(data: nil, width: 1215, height: 717, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 0.1, green: 0.14, blue: 0.2, alpha: 1)); context.fill(CGRect(origin: .zero, size: size))
        context.setFillColor(CGColor(srgbRed: 0.9, green: 0.6, blue: 0.4, alpha: 1)); context.fillEllipse(in: CGRect(x: 420, y: 60, width: 360, height: 600))
        let splash = try #require(context.makeImage()), gray = try #require(CGContext(data: nil, width: 1215, height: 717, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        gray.setFillColor(gray: 1, alpha: 1); gray.fillEllipse(in: CGRect(x: 420, y: 60, width: 360, height: 600))
        let mask = try #require(gray.makeImage()), outline = try #require(InkEngine.outline(mask))
        #expect(abs(outline.box.midX - 600) < 6 && abs(outline.box.midY - 357) < 6 && outline.rows.count == FigureOutline.rowCount)
        #expect(InkEngine.fingerprint(splash) == InkEngine.fingerprint(try #require(InkEngine.scaled(splash, width: 600))))
        for look in FigureLook.allCases {
            let figure = try #require(Press.shared.figure(splash: splash, mask: mask, look: look, box: outline.box.insetBy(dx: -18, dy: -18), k: 1), "\(look)")
            #expect(abs(CGFloat(figure.width) - outline.box.width - 36) <= 1 && abs(CGFloat(figure.height) - outline.box.height - 36) <= 1, "\(look)")
            // Clear at the corner, solid in the middle.
            let small = try #require(CGContext(data: nil, width: 40, height: 40, bitsPerComponent: 8, bytesPerRow: 160, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            small.draw(figure, in: CGRect(x: 0, y: 0, width: 40, height: 40))
            let bytes = try #require(small.data).bindMemory(to: UInt8.self, capacity: 6400)
            #expect(bytes[3] < 20 && bytes[(20 * 40 + 20) * 4 + 3] > 240, "\(look)")
        }
    }

    @Test("What is unpacked before the window opens ships with the app, and is unpacked for good")
    func warmPictures() throws {
        for realm in Self.realms {
            for mode in AppGameMode.allCases {
                for path in realm.pictures(mode) {
                    let url = try #require(SkinResources.url("Realms/\(path)"), "\(path)")
                    if mode != .aram { continue }
                    let picture = try #require(InkEngine.open(url), "\(path)")
                    #expect(picture.width > 60 && picture.height > 60, "\(path)")
                    // Core Animation takes this order of bytes over as it is.
                    #expect(picture.bitmapInfo.contains(.byteOrder32Little), "\(path)")
                }
            }
        }
    }

    @Test("A large figure makes room for what is written beside it")
    func lettersStayFree() throws {
        let url = try #require(SkinResources.url("Realms/figures.json"))
        let names = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]).keys
        // The right page of the sticker album in a window of 1180 by 820.
        let page = CGRect(x: 548, y: 52, width: 560, height: 760), notes = CGRect(x: 548, y: 180, width: 190, height: 144)
        var covered: [String] = []
        for name in names {
            let shape = try #require(FigureStore.shared.shape(splash: URL(fileURLWithPath: "/\(name)_0.jpg")), "\(name)")
            let ways = stride(from: CGFloat(0.84), through: 0.52, by: -0.04).map { part -> FigureStand in
                let stand = FigureStand(shape, face: .zero, size: 1, low: page.height * part, high: page.height * part, within: page.minX + 13...page.maxX - 11, over: 1)
                return stand.moved(min(page.maxX - 13 - stand.body.maxX, page.minX + page.width * 0.66 - stand.body.midX), page.maxY - 71 - stand.body.maxY)
            }
            let figure = FigureStand.first(clear: notes, ways)
            #expect(figure.body.maxX <= page.maxX + 1 && figure.body.maxY <= page.maxY, "\(name)")
            if !figure.isClear(of: notes) { covered.append(name) }
        }
        #expect(covered.count <= names.count / 25, "\(covered.sorted())")
    }
}

import SwiftUI
import AppKit
import CryptoKit

// MARK: - Multi-Mode Architecture (ARAM / Summoner's Rift / Arena)

public enum AppGameMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case aram = "ARAM"
    case summonersRift = "Rift"
    case arena = "Arena"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .aram: return "ARAM"
        case .summonersRift: return "Summoner's Rift"
        case .arena: return "Arena"
        }
    }

    public var shortLabel: String {
        switch self {
        case .aram: return "ARAM"
        case .summonersRift: return "RIFT"
        case .arena: return "ARENA"
        }
    }

    public var index: Int {
        switch self {
        case .aram: return 0
        case .summonersRift: return 1
        case .arena: return 2
        }
    }

    public var accent: Color {
        ThemeState.shared.palette(self).accent
    }

    /// Maps a Riot queueId / gameMode to one of the 3 primary app modes.
    public static func detect(queueId: Int, gameMode: String?, mapId: Int? = nil) -> AppGameMode {
        let modeUpper = (gameMode ?? "").uppercased()
        if queueId == 1700 || queueId == 1710 || modeUpper == "CHERRY" || modeUpper.contains("ARENA") || mapId == 30 {
            return .arena
        }
        if queueId == 450 || queueId == 930 || queueId == 2400 || queueId == 2401 || queueId == 2403
            || modeUpper.contains("ARAM") || modeUpper.contains("KIWI") || mapId == 12 {
            return .aram
        }
        if queueId == 420 || queueId == 440 || queueId == 400 || queueId == 430 || queueId == 490 || queueId == 700
            || modeUpper == "CLASSIC" || mapId == 11 {
            return .summonersRift
        }
        return .aram
    }
}

private struct ActiveModeAccentKey: EnvironmentKey {
    static var defaultValue: Color { AppTheme.accent }
}

public extension EnvironmentValues {
    var modeAccent: Color {
        get { self[ActiveModeAccentKey.self] }
        set { self[ActiveModeAccentKey.self] = newValue }
    }
}

// MARK: - Theme State

/// Holds the look and the map currently on screen. Any view body that reads an `AppTheme` token is redrawn when it changes.
@Observable
public final class ThemeState: @unchecked Sendable {
    public static let shared = ThemeState()
    /// Written on the main actor only, by `AppState.selectedMode`.
    public var mode: AppGameMode = .aram
    private var chosen: AppSkin = AppSkin.stored {
        didSet {
            guard chosen != oldValue else { return }
            UserDefaults.standard.set(chosen.rawValue, forKey: AppSkin.storageKey)
        }
    }
    /// Set for the moment in which a picture is drawn in a skin that is not the chosen one.
    @ObservationIgnored private var borrowed: AppSkin?

    /// Written on the main actor only. Use `SkinSwitcher.select` to change it with its transition.
    public var skin: AppSkin {
        // Pictures are drawn on the main thread; a view that is being animated elsewhere keeps its own skin.
        get { Thread.isMainThread ? borrowed ?? chosen : chosen }
        set { chosen = newValue }
    }

    /// Draws something in another skin. The views on screen do not notice.
    @MainActor func borrow<Result>(_ skin: AppSkin, _ work: () -> Result) -> Result {
        let before = borrowed
        borrowed = skin
        defer { borrowed = before }
        return work()
    }
    /// The highlight the last champion lends the look. Written on the main actor only, by `ChampionTint`.
    var tint: UInt32?
    var isBorrowed: Bool { Thread.isMainThread && borrowed != nil }
    /// Pictures of a look show it in its own colours.
    var shownTint: UInt32? { Thread.isMainThread && borrowed != nil ? nil : tint }

    var palette: SkinPalette { palette(mode) }
    func palette(_ mode: AppGameMode) -> SkinPalette { SkinPalette.of(skin, mode, tint: shownTint) }
    private init() {}
}

// MARK: - Design Tokens

public enum AppTheme {
    private static var palette: SkinPalette { ThemeState.shared.palette }

    static var skin: AppSkin { ThemeState.shared.skin }

    /// The highlight is a champion's and not the look's own, so nothing may be painted in the usual gold.
    static var isTinted: Bool { ThemeState.shared.shownTint != nil }

    // Ground
    public static var canvas: Color { palette.canvas }
    public static var panel: Color { palette.panel }
    public static var surface: Color { palette.surface }
    public static var surfaceHover: Color { palette.surfaceHover }
    public static var hairline: Color { palette.hairline }
    public static var hairlineStrong: Color { palette.hairlineStrong }

    // Text
    public static var inkPrimary: Color { palette.inkPrimary }
    public static var inkSecondary: Color { palette.inkSecondary }
    public static var inkMuted: Color { palette.inkMuted }

    /// The skin's highlight as text or a thin line. For areas use `accentFill`, with `onAccent` written on it.
    public static var accent: Color { palette.accent }
    public static var accentFill: Color { palette.accentFill }
    public static var onAccent: Color { palette.onAccent }

    /// Blue side: wins, buffs, anything that went your way.
    public static var win: Color { palette.win }
    /// Red side: losses, nerfs, threats, destructive actions.
    public static var loss: Color { palette.loss }
    /// Your party, in the game's own ally green.
    public static var ally: Color { palette.ally }
    /// Quiet secondary data.
    public static var info: Color { palette.info }
    public static var gold: Color { palette.gold }

    public static var premadeColor: Color { palette.ally }
    /// Magic damage next to physical damage, which is gold.
    public static var magicDamage: Color { palette.prismatic }
    public static var physicalDamage: Color { palette.gold }

    /// The colour to fill an area with. Text accents are often too dark or too light for that.
    static func fill(_ color: Color) -> Color {
        palette.paint(color).map { Color(hex: $0) } ?? color
    }

    /// What to write on an area filled with `color`.
    static func ink(on color: Color) -> Color {
        if color == palette.accent || color == palette.accentFill { return palette.onAccent }
        guard let hex = palette.paint(color) else { return palette.canvas }
        func channel(_ shift: UInt32) -> Double { Double(hex >> shift & 0xFF) / 255 }
        let light = 0.3 * channel(16) + 0.59 * channel(8) + 0.11 * channel(0)
        return Color(hex: light > 0.5 ? palette.paper.ink : 0xFFF8E6)
    }

    // MARK: Type

    /// UI text and numbers in the skin's own faces. Heavy text from 20 points up counts as a figure.
    public static func font(_ asked: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let heavy = weight == .semibold || weight == .bold || weight == .heavy || weight == .black
        // Nothing in the app is set smaller than people can comfortably read.
        let size = asked >= 14 ? asked : max(12.5, 14 - (14 - asked) * 0.5)
        return SkinType.font(heavy ? (size >= 20 ? .figure : .strong) : .body, size)
    }

    /// Champion names and page titles.
    public static func title(_ size: CGFloat) -> Font { SkinType.font(.display, size) }

    /// The same for a name somebody else chose. Blackletter capitals cannot be read in a row, so "FILTRXN" or "ARAM" gets the text face of the glass.
    static func name(_ size: CGFloat, _ text: String) -> Font {
        if skin == .shadowIsles, text.range(of: "\\p{Lu}{2,}|[\\d#]", options: .regularExpression) != nil { return number(size) }
        guard skin == .stainedGlass, text.range(of: "\\p{Lu}{3,}", options: .regularExpression) != nil else { return title(size) }
        return SkinType.font(.strong, size)
    }

    /// Large numbers and what is written with them, like "68.5% won". The copperplate hand is for words: nobody can tell its digits apart.
    static func number(_ size: CGFloat) -> Font { skin == .shadowIsles ? SkinType.font(size >= 20 ? .figure : .strong, size) : title(size) }

    /// Section headings, navigation and tags.
    static func label(_ size: CGFloat) -> Font { SkinType.font(.label, size) }

    // MARK: Copy

    private static let keptCaps: Set<String> = [
        "WR", "KDA", "DPM", "AD", "AP", "CC", "DNA", "MMR", "LP", "MVP", "ACE", "ARAM", "OP", "GG", "SGP", "HUD", "CS", "LCU",
        "PNG", "EUW", "ID", "KP", "HP", "QSS", "RD", "ADC", "AFK", "API", "JSON", "UX", "AOE", "MR", "II", "III", "IV", "NA", "KR"
    ]
    private static let properNouns: Set<String> = [
        "MAYHEM", "RIFT", "ARENA", "SUMMONER", "LEAGUE", "RIOT", "PRISMATIC", "GOLD", "SILVER", "WOOD", "IRON", "BRONZE",
        "PLATINUM", "EMERALD", "DIAMOND", "MASTER", "GRANDMASTER", "CHALLENGER", "MYTHIC", "GLICKO", "TRUESKILL"
    ]

    /// Turns an ALL-CAPS label into sentence case, leaving game abbreviations and mixed-case names alone.
    public static func sentenceCase(_ raw: String) -> String {
        var result = ""
        var word = ""
        var isFirstWord = true
        func flush() {
            guard !word.isEmpty else { return }
            let letters = word.filter(\.isLetter)
            if letters.count >= 2, letters == letters.uppercased(), !word.contains(where: \.isNumber), !keptCaps.contains(word) {
                let capitalise = isFirstWord || properNouns.contains(word)
                result += capitalise ? word.prefix(1) + word.dropFirst().lowercased() : word.lowercased()
            } else {
                result += word
            }
            isFirstWord = false
            word = ""
        }
        for character in raw {
            if character.isLetter || character.isNumber || character == "#" {
                word.append(character)
            } else {
                flush()
                result.append(character)
            }
        }
        flush()
        return result.replacingOccurrences(of: "'S", with: "'s")
    }

    // Augment Rarity
    public static var raritySilver: Color { palette.silver }
    public static var rarityGold: Color { palette.gold }
    public static var rarityPrismatic: Color { palette.prismatic }

    public static func color(for rarity: AugmentRarity) -> Color {
        switch rarity {
        case .silver: return raritySilver
        case .gold: return rarityGold
        case .prismatic: return rarityPrismatic
        }
    }

    public static func color(forOPGGTier tier: Int, accent: Color = AppTheme.accent) -> Color {
        switch tier {
        case 0: return accent
        case 1: return gold
        case 2: return inkPrimary
        case 3: return inkSecondary
        case 4: return inkMuted
        default: return loss
        }
    }

    public static func cleanLabel(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: " // ", with: " · ")
            .replacingOccurrences(of: "//", with: "")
            .replacingOccurrences(of: " →", with: "")
            .replacingOccurrences(of: "← ", with: "")
            .trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Numbers

/// The interface is English, so digits group the English way whatever the Mac's region is ("2,748", never "2.748" next to "66.1%").
private let interfaceLocale = InterfaceLocale.current

extension Int {
    func formatted() -> String { formatted(.number.locale(interfaceLocale)) }
}

extension Int64 {
    func formatted() -> String { formatted(.number.locale(interfaceLocale)) }
}

// MARK: - Layout

/// Fills every row edge to edge. With 6 items and room for 5 it places 3 and 3, never 5 and a hole.
public struct EvenGrid: Layout {
    var minimum: CGFloat
    var spacing: CGFloat

    public init(minimum: CGFloat, spacing: CGFloat = 10) {
        self.minimum = minimum
        self.spacing = spacing
    }

    private func rows(count: Int, width: CGFloat) -> [Range<Int>] {
        guard count > 0 else { return [] }
        let perRow = max(1, Int((width + spacing) / (minimum + spacing)))
        let rowCount = (count + perRow - 1) / perRow
        let base = count / rowCount, extra = count % rowCount
        var start = 0
        return (0..<rowCount).map { row in
            let end = start + base + (row < extra ? 1 : 0)
            defer { start = end }
            return start..<end
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> (frames: [CGRect], height: CGFloat) {
        var result: [CGRect] = []
        var y: CGFloat = 0
        for row in rows(count: subviews.count, width: width) {
            let itemWidth = (width - spacing * CGFloat(row.count - 1)) / CGFloat(row.count)
            let height = row.map { subviews[$0].sizeThatFits(ProposedViewSize(width: itemWidth, height: nil)).height }.max() ?? 0
            for (column, _) in row.enumerated() {
                result.append(CGRect(x: CGFloat(column) * (itemWidth + spacing), y: y, width: itemWidth, height: height))
            }
            y += height + spacing
        }
        return (result, max(y - spacing, 0))
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? (minimum * CGFloat(min(max(subviews.count, 1), 3)))
        return CGSize(width: width, height: frames(width: width, subviews: subviews).height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
}

// MARK: - Map Glyphs

/// Each mode drawn as its own minimap: one lane, three lanes and a river, or four fighting rings.
public struct MapGlyph: View {
    let mode: AppGameMode
    let lineWidth: CGFloat

    public init(_ mode: AppGameMode, lineWidth: CGFloat = 1.4) {
        self.mode = mode
        self.lineWidth = lineWidth
    }

    public var body: some View {
        Canvas { context, size in
            Self.draw(mode, in: CGRect(origin: .zero, size: size).insetBy(dx: lineWidth, dy: lineWidth), context: context, lineWidth: lineWidth)
        }
        .accessibilityHidden(true)
    }

    nonisolated static func draw(_ mode: AppGameMode, in r: CGRect, context: GraphicsContext, lineWidth: CGFloat, ink: GraphicsContext.Shading = .foreground) {
        let stroke = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y) }
        func dot(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
            let d = r.width * size, c = point(x, y)
            context.fill(Path(ellipseIn: CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)), with: ink)
        }
        func ring(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
            let d = r.width * size, c = point(x, y)
            context.stroke(Path(ellipseIn: CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)), with: ink, style: stroke)
        }
        func line(_ points: [CGPoint]) {
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: ink, style: stroke)
        }

        switch mode {
        case .aram:
            // One lane, a base at each end and the tower between them.
            ring(0.18, 0.82, 0.32)
            ring(0.82, 0.18, 0.32)
            line([point(0.31, 0.69), point(0.42, 0.58)])
            line([point(0.58, 0.42), point(0.69, 0.31)])
            dot(0.5, 0.5, 0.14)
        case .summonersRift:
            // Top, mid and bot, crossed by the river.
            line([point(0.10, 0.90), point(0.10, 0.10), point(0.90, 0.10)])
            line([point(0.10, 0.90), point(0.90, 0.90), point(0.90, 0.10)])
            line([point(0.10, 0.90), point(0.90, 0.10)])
            var river = Path()
            river.move(to: point(0.24, 0.24))
            river.addLine(to: point(0.76, 0.76))
            context.stroke(river, with: ink, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: [lineWidth, lineWidth * 2.2]))
            dot(0.10, 0.90, 0.22)
            dot(0.90, 0.10, 0.22)
        case .arena:
            for (x, y) in [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)] { ring(x, y, 0.40) }
            dot(0.5, 0.5, 0.16)
        }
    }
}

// MARK: - Bounded NSCache + In-Flight Dedup Actor + Disk Cache Remote Image Loader

private actor RemoteImagePipeline {
    static let shared = RemoteImagePipeline()

    nonisolated let diskDirectory: URL
    private let session: URLSession
    private var inFlight: [URL: Task<NSImage?, Never>] = [:]
    private var writeCountSinceTrim: Int = 0
    private let maxDiskBytes: Int64 = 250 * 1024 * 1024
    private let targetTrimBytes: Int64 = 180 * 1024 * 1024

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = caches.appendingPathComponent("PrismaticImageCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.diskDirectory = dir

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.urlCache = nil
        config.httpMaximumConnectionsPerHost = 8
        self.session = URLSession(configuration: config)
    }

    nonisolated func diskFileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        let ext = url.pathExtension.lowercased()
        let safeExt: String
        switch ext {
        case "png", "jpg", "jpeg", "webp", "gif":
            safeExt = ext
        default:
            safeExt = "img"
        }
        return diskDirectory.appendingPathComponent("\(hex).\(safeExt)", isDirectory: false)
    }

    func loadImage(from url: URL) async -> NSImage? {
        if let mem = RemoteImageMemoryCache.shared.image(for: url) {
            return mem
        }

        if let existing = inFlight[url] {
            return await existing.value
        }

        let dir = diskDirectory
        let fileURL = diskFileURL(for: url)
        let session = self.session

        let task = Task<NSImage?, Never> {
            // 1. Check disk cache off the main actor
            if let data = try? Data(contentsOf: fileURL),
               !data.isEmpty,
               let diskImage = NSImage(data: data) {
                RemoteImageMemoryCache.shared.store(diskImage, for: url)
                return diskImage
            }

            // 2. Network fetch (deduplicated per URL across all scrolling rows)
            do {
                let (data, response) = try await session.data(from: url)
                guard !Task.isCancelled,
                      let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      !data.isEmpty,
                      let netImage = NSImage(data: data) else {
                    return nil
                }
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try? data.write(to: fileURL, options: .atomic)
                RemoteImageMemoryCache.shared.store(netImage, for: url)
                return netImage
            } catch {
                return nil
            }
        }

        inFlight[url] = task
        let result = await task.value
        inFlight.removeValue(forKey: url)

        if result != nil {
            writeCountSinceTrim += 1
            if writeCountSinceTrim >= 80 {
                writeCountSinceTrim = 0
                trimDiskCacheIfNeeded()
            }
        }
        return result
    }

    func cacheStats() -> (fileCount: Int, byteCount: Int64) {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: diskDirectory,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return (0, 0)
        }
        var count = 0
        var total: Int64 = 0
        for fileURL in urls {
            guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  vals.isRegularFile == true else { continue }
            count += 1
            total += Int64(vals.fileSize ?? 0)
        }
        return (count, total)
    }

    func clearDiskCache() {
        for (_, task) in inFlight {
            task.cancel()
        }
        inFlight.removeAll()
        let fm = FileManager.default
        if let files = try? fm.contentsOfDirectory(at: diskDirectory, includingPropertiesForKeys: nil) {
            for file in files {
                try? fm.removeItem(at: file)
            }
        }
    }

    private func trimDiskCacheIfNeeded() {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: diskDirectory,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var entries: [(url: URL, size: Int64, modified: Date)] = []
        var totalBytes: Int64 = 0
        for url in urls {
            guard let vals = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                  vals.isRegularFile == true else { continue }
            let sz = Int64(vals.fileSize ?? 0)
            totalBytes += sz
            entries.append((url, sz, vals.contentModificationDate ?? .distantPast))
        }

        guard totalBytes > maxDiskBytes else { return }
        entries.sort { $0.modified < $1.modified }
        for entry in entries {
            if totalBytes <= targetTrimBytes { break }
            try? fm.removeItem(at: entry.url)
            totalBytes -= entry.size
        }
    }
}

public final class RemoteImageMemoryCache: @unchecked Sendable {
    public static let shared = RemoteImageMemoryCache()
    private let cache = NSCache<NSURL, NSImage>()

    private init() {
        cache.countLimit = 800
        cache.totalCostLimit = 120 * 1024 * 1024 // 120 MB decoded portraits, splashes & icons
    }

    public func diskFileURL(for url: URL) -> URL {
        RemoteImagePipeline.shared.diskFileURL(for: url)
    }

    public func image(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    public func store(_ image: NSImage, for url: URL) {
        let rep = image.representations.first
        let pxW = (rep?.pixelsWide ?? 0) > 0 ? (rep?.pixelsWide ?? 0) : Int(image.size.width)
        let pxH = (rep?.pixelsHigh ?? 0) > 0 ? (rep?.pixelsHigh ?? 0) : Int(image.size.height)
        let cost = max(pxW * pxH * 4, 1)
        cache.setObject(image, forKey: url as NSURL, cost: cost)
    }

    /// Forgets the decoded pictures. They stay on disk.
    func letGo() { cache.removeAllObjects() }

    /// During a match only what is on the screen is worth its memory.
    func holdLittle(_ little: Bool) { cache.totalCostLimit = (little ? 12 : 120) * 1024 * 1024 }

    public func loadImage(from url: URL) async -> NSImage? {
        if let mem = image(for: url) { return mem }
        return await RemoteImagePipeline.shared.loadImage(from: url)
    }

    public func cacheStats() async -> (fileCount: Int, byteCount: Int64) {
        await RemoteImagePipeline.shared.cacheStats()
    }

    public func clearCache() async {
        cache.removeAllObjects()
        await RemoteImagePipeline.shared.clearDiskCache()
    }

    public static func formattedByteCount(_ bytes: Int64) -> String {
        bytes.formatted(.byteCount(style: .file).locale(InterfaceLocale.current))
    }
}

public struct CachedRemoteImage<Placeholder: View>: View {
    private struct LoadedEntry {
        let url: URL
        let image: NSImage
    }

    let url: URL?
    let contentMode: ContentMode
    let placeholder: () -> Placeholder
    @State private var loadedEntry: LoadedEntry? = nil

    public init(url: URL?, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.contentMode = .fill
        self.placeholder = placeholder
        if let url, let cached = RemoteImageMemoryCache.shared.image(for: url) {
            _loadedEntry = State(initialValue: LoadedEntry(url: url, image: cached))
        }
    }

    public init(url: URL?, contentMode: ContentMode, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.contentMode = contentMode
        self.placeholder = placeholder
        if let url, let cached = RemoteImageMemoryCache.shared.image(for: url) {
            _loadedEntry = State(initialValue: LoadedEntry(url: url, image: cached))
        }
    }

    private var resolvedImage: NSImage? {
        guard let url else { return nil }
        if let mem = RemoteImageMemoryCache.shared.image(for: url) {
            return mem
        }
        if let loadedEntry, loadedEntry.url == url {
            return loadedEntry.image
        }
        ArtLedger.current?.note(url)
        return nil
    }

    public var body: some View {
        Group {
            if let img = resolvedImage {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else {
                loadedEntry = nil
                return
            }
            if let cached = RemoteImageMemoryCache.shared.image(for: url) {
                if loadedEntry?.url != url || loadedEntry?.image !== cached {
                    loadedEntry = LoadedEntry(url: url, image: cached)
                }
                return
            }
            if let img = await RemoteImageMemoryCache.shared.loadImage(from: url), !Task.isCancelled {
                loadedEntry = LoadedEntry(url: url, image: img)
            }
        }
    }
}

// MARK: - Clickable Player Name Menu (View Profile / Add to Squad)

public struct PlayerNameActionMenu: View {
    @Environment(AppState.self) private var appState
    let displayName: String
    let riotId: String
    let font: Font
    let color: Color

    public init(
        _ displayName: String,
        riotId: String? = nil,
        font: Font = AppTheme.font(14, .semibold),
        color: Color = AppTheme.inkPrimary
    ) {
        self.displayName = displayName
        self.riotId = riotId ?? displayName
        self.font = font
        self.color = color
    }

    public var body: some View {
        let trimmedId = riotId.trimmingCharacters(in: .whitespacesAndNewlines)
        let isAlreadyInSquad = appState.squadRiotIds.contains { $0.caseInsensitiveCompare(trimmedId) == .orderedSame }

        Menu {
            Button {
                appState.openGlobalPlayerLookup(trimmedId)
            } label: {
                Label("View Profile", systemImage: "person.text.rectangle")
            }

            Button {
                appState.addSquadMember(trimmedId)
            } label: {
                Label(isAlreadyInSquad ? "Already in Squad" : "Add to Squad", systemImage: isAlreadyInSquad ? "checkmark.circle" : "person.badge.plus")
            }
            .disabled(isAlreadyInSquad || trimmedId.isEmpty)
        } label: {
            Text(displayName)
                .font(font)
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize(horizontal: true, vertical: false)
    }
}

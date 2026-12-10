import SwiftUI
import AppKit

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

    public var catalogCode: String {
        switch self {
        case .aram: return "CAT 101"
        case .summonersRift: return "CAT 202"
        case .arena: return "CAT 303"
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
        switch self {
        case .aram: return AppTheme.acidLime
        case .summonersRift: return AppTheme.riftGold
        case .arena: return AppTheme.arenaViolet
        }
    }

    public var secondaryAccent: Color {
        switch self {
        case .aram: return AppTheme.cyan
        case .summonersRift: return AppTheme.riftEmerald
        case .arena: return AppTheme.arenaMagenta
        }
    }

    public var modeTagline: String {
        switch self {
        case .aram: return "Howling Abyss & Mayhem"
        case .summonersRift: return "Ranked Solo, Flex & Draft"
        case .arena: return "2v2v2v2 Augments & Placements"
        }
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
    static let defaultValue: Color = AppTheme.acidLime
}

public extension EnvironmentValues {
    var modeAccent: Color {
        get { self[ActiveModeAccentKey.self] }
        set { self[ActiveModeAccentKey.self] = newValue }
    }
}

// MARK: - Matte Obsidian Catalog Design System

public enum AppTheme {
    // Absorbent Matte Obsidian Surfaces
    public static let canvas = Color(red: 0.047, green: 0.047, blue: 0.055)          // #0C0C0E
    public static let panel = Color(red: 0.071, green: 0.071, blue: 0.082)           // #121215
    public static let surface = Color(red: 0.090, green: 0.090, blue: 0.106)         // #17171B
    public static let surfaceHover = Color(red: 0.125, green: 0.125, blue: 0.149)    // #202026
    public static let hairline = Color(red: 0.153, green: 0.153, blue: 0.180)        // #27272E
    public static let hairlineStrong = Color(red: 0.267, green: 0.267, blue: 0.306)  // #44444E

    // Archival Plot Ink & Industrial Neutrals (WCAG AA/AAA)
    public static let inkPrimary = Color(red: 0.937, green: 0.937, blue: 0.914)      // #EFEFE9 (~17.5:1)
    public static let inkSecondary = Color(red: 0.675, green: 0.675, blue: 0.714)    // #ACACB6 (~8.5:1)
    public static let inkMuted = Color(red: 0.549, green: 0.549, blue: 0.596)        // #8C8C98 (~5.3:1 on surface, 5.9:1 on canvas)

    // Mode-Decoded Signal Accents
    public static let acidLime = Color(red: 0.851, green: 0.976, blue: 0.373)        // #D9F95F (ARAM Signal)
    public static let riftGold = Color(red: 0.910, green: 0.745, blue: 0.180)        // #E8BE2E (Rift Signal Yellow)
    public static let riftEmerald = Color(red: 0.176, green: 0.831, blue: 0.533)     // #2DD488 (Positive Win/LP)
    public static let arenaViolet = Color(red: 0.753, green: 0.518, blue: 0.988)     // #C084FC (Arena Signal Violet)
    public static let arenaMagenta = Color(red: 0.925, green: 0.373, blue: 0.659)    // #EC5FA8 (Arena Secondary)

    // Industrial Semantic Signals
    public static let crimson = Color(red: 0.863, green: 0.208, blue: 0.231)         // #DC353B (Signal Red)
    public static let cyan = Color(red: 0.302, green: 0.580, blue: 0.941)            // #4D94F0 (Industrial Cobalt)
    public static let inactiveCell = Color(red: 0.165, green: 0.165, blue: 0.196)    // #2A2A32

    // Compatibility Aliases
    public static let hextechGold = riftGold
    public static let hextechGoldLight = Color(red: 0.96, green: 0.84, blue: 0.42)
    public static let buffColor = acidLime
    public static let nerfColor = crimson
    public static let favoriteColor = acidLime
    public static let premadeColor = cyan

    // Augment Rarity
    public static let raritySilver = Color(red: 0.69, green: 0.72, blue: 0.78)
    public static let rarityGold = riftGold
    public static let rarityPrismatic = arenaViolet

    public static let prismaticBorderGradient = LinearGradient(
        colors: [cyan, arenaViolet, arenaMagenta, riftGold],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let brassBorderGradient = LinearGradient(
        colors: [hairlineStrong, hairline],
        startPoint: .top,
        endPoint: .bottom
    )

    public static func color(for rarity: AugmentRarity) -> Color {
        switch rarity {
        case .silver: return raritySilver
        case .gold: return rarityGold
        case .prismatic: return rarityPrismatic
        }
    }

    public static func color(forOPGGTier tier: Int, accent: Color = acidLime) -> Color {
        switch tier {
        case 0: return accent
        case 1: return cyan
        case 2: return inkPrimary
        case 3: return inkSecondary
        case 4: return inkMuted
        default: return crimson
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

// MARK: - Catalog Signature Primitives (Coded Spectrum Strip, Signal Readout & Segmented Tabs)

/// Coded color-block spectrum strip.
/// Brand mode displays the 5-block system key; row/card mode stays quiet until decoded by active selection.
public struct SavilleSpectrumStrip: View {
    let colors: [Color]
    let isDecoded: Bool
    let blockWidth: CGFloat
    let blockHeight: CGFloat
    let spacing: CGFloat

    public init(
        colors: [Color],
        isDecoded: Bool = true,
        blockWidth: CGFloat = 10,
        blockHeight: CGFloat = 5,
        spacing: CGFloat = 2.5
    ) {
        self.colors = colors
        self.isDecoded = isDecoded
        self.blockWidth = blockWidth
        self.blockHeight = blockHeight
        self.spacing = spacing
    }

    public static func brandMark(activeAccent: Color) -> SavilleSpectrumStrip {
        SavilleSpectrumStrip(
            colors: [
                AppTheme.inkPrimary,   // Silver / White Augment
                AppTheme.riftGold,     // Gold / Yellow Augment
                AppTheme.arenaViolet   // Prismatic / Violet Augment
            ],
            isDecoded: true,
            blockWidth: 6,
            blockHeight: 11,
            spacing: 2.5
        )
    }

    public static func rowCode(
        accent: Color,
        tierColor: Color,
        isActive: Bool = false,
        highlightFirst: Bool = false
    ) -> SavilleSpectrumStrip {
        SavilleSpectrumStrip(
            colors: [accent, AppTheme.inkPrimary, AppTheme.cyan, AppTheme.crimson],
            isDecoded: isActive,
            blockWidth: 8,
            blockHeight: 4,
            spacing: 2
        )
    }

    public var body: some View {
        HStack(spacing: spacing) {
            ForEach(Array(colors.enumerated()), id: \.offset) { idx, c in
                Rectangle()
                    .fill(isDecoded ? c : (idx == 0 ? c.opacity(0.45) : AppTheme.inactiveCell))
                    .frame(width: blockWidth, height: blockHeight)
            }
        }
    }
}

/// Discrete segmented signal readout meter (10–14 cells) replacing generic smooth progress bars.
public struct SavilleSignalReadout: View {
    let fraction: Double
    let segments: Int
    let activeColor: Color
    let showCenterTick: Bool
    let cellHeight: CGFloat

    public init(
        fraction: Double,
        segments: Int = 10,
        activeColor: Color = AppTheme.inkPrimary,
        showCenterTick: Bool = false,
        cellHeight: CGFloat = 6
    ) {
        self.fraction = min(max(fraction, 0.0), 1.0)
        self.segments = max(segments, 4)
        self.activeColor = activeColor
        self.showCenterTick = showCenterTick
        self.cellHeight = cellHeight
    }

    public var body: some View {
        let filledCount = Int((fraction * Double(segments)).rounded())
        let midIndex = segments / 2

        HStack(spacing: 2) {
            ForEach(0..<segments, id: \.self) { idx in
                let isFilled = idx < filledCount
                let isLeadingEdge = isFilled && idx == filledCount - 1
                Rectangle()
                    .fill(
                        isLeadingEdge
                            ? activeColor
                            : (isFilled ? AppTheme.inkPrimary.opacity(0.86) : AppTheme.inactiveCell)
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: cellHeight)
                    .overlay(alignment: .leading) {
                        if showCenterTick && idx == midIndex {
                            Rectangle()
                                .fill(AppTheme.crimson)
                                .frame(width: 1.5, height: cellHeight + 4)
                                .offset(x: -1.5)
                        }
                    }
            }
        }
        .frame(height: showCenterTick ? cellHeight + 4 : cellHeight)
    }
}

/// Hairline-framed segmented button with archival-white active state and right-edge mode signal tab.
public struct SavilleSegmentButton: View {
    let title: String
    let isSelected: Bool
    let accent: Color
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let namespace: Namespace.ID?
    let namespaceId: String
    let action: () -> Void

    @State private var isHovered: Bool = false

    public init(
        _ title: String,
        isSelected: Bool,
        accent: Color,
        horizontalPadding: CGFloat = 11,
        verticalPadding: CGFloat = 6,
        namespace: Namespace.ID? = nil,
        namespaceId: String = "saville-seg-active",
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.accent = accent
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.namespace = namespace
        self.namespaceId = namespaceId
        self.action = action
    }

    public var body: some View {
        Button {
            withAnimation(.spring(duration: 0.22, bounce: 0.0)) {
                action()
            }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .bold : .semibold))
                .tracking(0.3)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .foregroundStyle(isSelected ? AppTheme.canvas : (isHovered ? AppTheme.inkPrimary : AppTheme.inkSecondary))
                .padding(.leading, horizontalPadding)
                .padding(.trailing, horizontalPadding + (isSelected ? 4 : 0))
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    ZStack(alignment: .trailing) {
                        (isHovered && !isSelected ? AppTheme.surface : AppTheme.panel)
                        if isSelected {
                            if let ns = namespace {
                                HStack(spacing: 0) {
                                    AppTheme.inkPrimary
                                    accent.frame(width: 4)
                                }
                                .matchedGeometryEffect(id: namespaceId, in: ns)
                            } else {
                                HStack(spacing: 0) {
                                    AppTheme.inkPrimary
                                    accent.frame(width: 4)
                                }
                            }
                        }
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
        .animation(.spring(duration: 0.22, bounce: 0.0), value: isSelected)
    }
}

// MARK: - Geometric Shapes (Clean 0pt Architectural + Hex Medallion)

public struct HextechChamferShape: InsettableShape {
    public var cut: CGFloat
    public var insetAmount: CGFloat = 0

    public init(cut: CGFloat = 0) {
        self.cut = cut
    }

    public func inset(by amount: CGFloat) -> some InsettableShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    public func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        return Path(r)
    }
}

public struct HextechHexagonShape: InsettableShape {
    public var insetAmount: CGFloat = 0

    public init() {}

    public func inset(by amount: CGFloat) -> some InsettableShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    public func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        let cx = r.midX
        let rx = r.width * 0.48
        let ry = r.height * 0.50
        let yOff = ry * 0.50
        var p = Path()
        p.move(to: CGPoint(x: cx, y: r.midY - ry))
        p.addLine(to: CGPoint(x: cx + rx, y: r.midY - yOff))
        p.addLine(to: CGPoint(x: cx + rx, y: r.midY + yOff))
        p.addLine(to: CGPoint(x: cx, y: r.midY + ry))
        p.addLine(to: CGPoint(x: cx - rx, y: r.midY + yOff))
        p.addLine(to: CGPoint(x: cx - rx, y: r.midY - yOff))
        p.closeSubpath()
        return p
    }
}

public struct HextechDiamondShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Crisp 1px Archival Hairline Panel Modifiers

public struct EditorialPanelModifier: ViewModifier {
    let background: Color
    let border: Color
    let lineWidth: CGFloat

    public init(background: Color, border: Color, lineWidth: CGFloat) {
        self.background = background
        self.border = border
        self.lineWidth = lineWidth
    }

    public func body(content: Content) -> some View {
        content
            .background(background)
            .overlay(
                Rectangle()
                    .strokeBorder(border, lineWidth: lineWidth)
            )
    }
}

public extension View {
    func editorialPanel(
        background: Color = AppTheme.panel,
        border: Color = AppTheme.hairline,
        lineWidth: CGFloat = 1,
        cut: CGFloat = 0
    ) -> some View {
        modifier(EditorialPanelModifier(background: background, border: border, lineWidth: lineWidth))
    }

    func hextechFrame(cut: CGFloat = 0) -> some View {
        self
            .background(AppTheme.panel)
            .overlay(
                Rectangle()
                    .strokeBorder(AppTheme.hairlineStrong, lineWidth: 1)
            )
    }
}

// MARK: - Catalog Buttons (Hairline Frame + Right-Edge Color-Block Signal Tab)

public struct EditorialPrimaryButtonStyle: ButtonStyle {
    let accentOverride: Color?
    let foreground: Color
    @Environment(\.modeAccent) private var envAccent

    public init(accent: Color? = nil, foreground: Color = AppTheme.inkPrimary) {
        self.accentOverride = accent
        self.foreground = foreground
    }

    public func makeBody(configuration: Configuration) -> some View {
        let activeColor = accentOverride ?? envAccent
        let labelColor = foreground == AppTheme.canvas ? AppTheme.inkPrimary : foreground
        HStack(spacing: 0) {
            configuration.label
                .font(.system(size: 11.5, weight: .bold))
                .tracking(0.2)
                .foregroundStyle(labelColor)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)

            Rectangle()
                .fill(activeColor.opacity(configuration.isPressed ? 0.72 : 1.0))
                .frame(width: configuration.isPressed ? 12 : 10)
        }
        .fixedSize(horizontal: true, vertical: true)
        .background(configuration.isPressed ? AppTheme.surfaceHover : AppTheme.panel)
        .overlay(
            Rectangle()
                .strokeBorder(AppTheme.inkPrimary.opacity(configuration.isPressed ? 0.95 : 0.75), lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}

public struct EditorialOutlineButtonStyle: ButtonStyle {
    let border: Color
    let foreground: Color

    public init(border: Color = AppTheme.hairlineStrong, foreground: Color = AppTheme.inkPrimary) {
        self.border = border
        self.foreground = foreground
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 11)
            .padding(.vertical, 6.5)
            .background(configuration.isPressed ? AppTheme.surfaceHover : AppTheme.panel)
            .overlay(Rectangle().strokeBorder(border, lineWidth: 1))
            .contentShape(Rectangle())
    }
}

// MARK: - In-Memory NSCache Remote Image Loader (Eliminates Tab-Switch & Scroll Flicker)

public final class RemoteImageMemoryCache: @unchecked Sendable {
    public static let shared = RemoteImageMemoryCache()
    private let cache = NSCache<NSURL, NSImage>()

    private init() {
        cache.countLimit = 600
        cache.totalCostLimit = 80 * 1024 * 1024 // 80 MB decoded portraits & icons
    }

    public func image(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    public func store(_ image: NSImage, for url: URL) {
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: url as NSURL, cost: max(cost, 1))
    }
}

public struct CachedRemoteImage<Placeholder: View>: View {
    let url: URL?
    let placeholder: () -> Placeholder
    @State private var loadedImage: NSImage? = nil

    public init(url: URL?, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.placeholder = placeholder
        if let url, let cached = RemoteImageMemoryCache.shared.image(for: url) {
            _loadedImage = State(initialValue: cached)
        }
    }

    public var body: some View {
        Group {
            if let img = loadedImage {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else {
                loadedImage = nil
                return
            }
            if let cached = RemoteImageMemoryCache.shared.image(for: url) {
                if loadedImage !== cached { loadedImage = cached }
                return
            }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled,
                      (response as? HTTPURLResponse)?.statusCode == 200,
                      let img = NSImage(data: data) else { return }
                RemoteImageMemoryCache.shared.store(img, for: url)
                loadedImage = img
            } catch {
                // Keep placeholder quietly
            }
        }
    }
}

// MARK: - Sharp Archival Champion Portrait

public struct ChampionAvatarView: View {
    let champion: ChampionSummary?
    let size: CGFloat
    let borderColor: Color?
    let monochrome: Bool

    public init(
        champion: ChampionSummary?,
        size: CGFloat = 44,
        borderColor: Color? = nil,
        monochrome: Bool = false
    ) {
        self.champion = champion
        self.size = size
        self.borderColor = borderColor
        self.monochrome = monochrome
    }

    public var body: some View {
        CachedRemoteImage(url: champion?.iconURL) {
            placeholder
        }
        .frame(width: size, height: size)
        .clipped()
        .saturation(monochrome ? 0.18 : 0.92)
        .opacity(monochrome ? 0.65 : 1.0)
        .overlay(
            Rectangle()
                .strokeBorder(borderColor ?? AppTheme.hairlineStrong, lineWidth: borderColor != nil ? 1.5 : 1)
        )
    }

    private var placeholder: some View {
        ZStack {
            AppTheme.surface
            Text(String((champion?.name ?? "?").prefix(2)).uppercased())
                .font(.system(size: max(size * 0.28, 10), weight: .bold, design: .monospaced))
                .foregroundStyle(AppTheme.inkMuted)
        }
    }
}

// MARK: - Engraved Section Labels, Coded Tags & Metric Stubs

public struct EditorialLabel: View {
    let text: String
    let color: Color?
    @Environment(\.modeAccent) private var modeAccent

    public init(_ text: String, color: Color? = nil) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        Text(AppTheme.cleanLabel(text).uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(color ?? AppTheme.inkSecondary)
    }
}

public struct EditorialTag: View {
    let text: String
    let color: Color
    let filled: Bool

    public init(_ text: String, color: Color = AppTheme.acidLime, filled: Bool = false) {
        self.text = text
        self.color = color
        self.filled = filled
    }

    public var body: some View {
        HStack(spacing: 5) {
            if !filled {
                Rectangle()
                    .fill(color)
                    .frame(width: 4, height: 9)
            }
            Text(AppTheme.cleanLabel(text).uppercased())
                .font(.system(size: 11, weight: filled ? .bold : .semibold, design: .monospaced))
                .tracking(0.4)
                .monospacedDigit()
                .foregroundStyle(filled ? AppTheme.canvas : AppTheme.inkPrimary)
        }
        .padding(.horizontal, filled ? 8 : 7)
        .padding(.vertical, 3.5)
        .background(filled ? color : AppTheme.panel)
        .overlay(
            Rectangle()
                .strokeBorder(filled ? Color.clear : AppTheme.hairlineStrong, lineWidth: 1)
        )
    }
}

public struct EditorialMetricPill: View {
    let label: String
    let value: String
    let valueColor: Color

    public init(label: String, value: String, valueColor: Color = AppTheme.acidLime) {
        self.label = label
        self.value = value
        self.valueColor = valueColor
    }

    public var body: some View {
        HStack(spacing: 7) {
            Text(AppTheme.cleanLabel(label).uppercased())
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppTheme.inkMuted)
            Rectangle()
                .fill(AppTheme.hairlineStrong)
                .frame(width: 1, height: 11)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(valueColor)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4.5)
        .background(AppTheme.panel)
        .overlay(
            Rectangle()
                .strokeBorder(AppTheme.hairline, lineWidth: 1)
        )
    }
}

public struct BalancePillView: View {
    let pill: AramBalanceModifier.Pill
    let compact: Bool

    public init(pill: AramBalanceModifier.Pill, compact: Bool = false) {
        self.pill = pill
        self.compact = compact
    }

    public var body: some View {
        let color = pill.isBuff ? AppTheme.buffColor : AppTheme.nerfColor
        HStack(spacing: 4) {
            Rectangle()
                .fill(color)
                .frame(width: 3, height: compact ? 8 : 10)
            if !compact {
                Text(pill.label.uppercased())
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.inkSecondary)
            }
            Text(pill.valueText)
                .font(.system(size: compact ? 10 : 11, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .padding(.horizontal, compact ? 5.5 : 8)
        .padding(.vertical, compact ? 2.5 : 3.5)
        .background(AppTheme.panel)
        .overlay(
            Rectangle()
                .strokeBorder(color.opacity(0.45), lineWidth: 1)
        )
    }
}

// MARK: - Archival Sleeve Hero Banner, Segmented Balance Meter & Augment Medallion

public struct HextechSplashHeroBanner<TrailingContent: View>: View {
    let champion: ChampionSummary?
    let title: String
    let badges: [(text: String, color: Color)]
    let subtitle: String?
    let height: CGFloat
    @ViewBuilder let trailing: () -> TrailingContent
    @Environment(\.modeAccent) private var modeAccent

    public init(
        champion: ChampionSummary?,
        title: String,
        badges: [(text: String, color: Color)] = [],
        subtitle: String? = nil,
        height: CGFloat = 148,
        @ViewBuilder trailing: @escaping () -> TrailingContent
    ) {
        self.champion = champion
        self.title = title
        self.badges = badges
        self.subtitle = subtitle
        self.height = height
        self.trailing = trailing
    }

    public var body: some View {
        ZStack(alignment: .leading) {
            AppTheme.panel

            if let splashURL = champion?.splashURL {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        CachedRemoteImage(url: splashURL) {
                            Color.clear
                        }
                        .frame(width: max(geo.size.width * 0.56, 320), height: geo.size.height, alignment: .top)
                        .clipped()
                        .saturation(0.65)
                        .contrast(1.06)
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .black.opacity(0.32), location: 0.30),
                                    .init(color: .black.opacity(0.72), location: 0.68),
                                    .init(color: .black.opacity(0.50), location: 1.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    }
                }
            }

            LinearGradient(
                stops: [
                    .init(color: AppTheme.canvas.opacity(0.45), location: 0.0),
                    .init(color: Color.clear, location: 0.36),
                    .init(color: AppTheme.canvas.opacity(0.92), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .center, spacing: 18) {
                ChampionAvatarView(champion: champion, size: 68, borderColor: AppTheme.inkPrimary.opacity(0.75))
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(modeAccent)
                            .frame(height: 2.5)
                    }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Text(title)
                            .font(.system(size: 25, weight: .semibold))
                            .tracking(-0.4)
                            .foregroundStyle(AppTheme.inkPrimary)

                        SavilleSpectrumStrip(
                            colors: [modeAccent, AppTheme.inkPrimary, AppTheme.cyan, AppTheme.crimson],
                            isDecoded: true,
                            blockWidth: 10,
                            blockHeight: 5,
                            spacing: 2.5
                        )
                    }

                    if !badges.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in
                                EditorialTag(badge.text, color: badge.color)
                            }
                        }
                    }

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(AppTheme.inkSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 12)

                trailing()
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .frame(height: height)
        .clipped()
        .overlay(alignment: .bottom) {
            Rectangle().fill(AppTheme.hairlineStrong).frame(height: 1)
        }
    }
}

public struct HextechBalanceMeter: View {
    public let fraction: Double
    @Environment(\.modeAccent) private var modeAccent

    public init(fraction: Double) {
        self.fraction = min(max(fraction, 0.08), 0.92)
    }

    public var body: some View {
        SavilleSignalReadout(
            fraction: fraction,
            segments: 14,
            activeColor: modeAccent,
            showCenterTick: true,
            cellHeight: 7
        )
    }
}

public struct HextechAugmentMedallion: View {
    public let name: String
    public let subtitle: String
    public let iconURL: URL?
    public let rarity: AugmentRarity
    public let isSelected: Bool
    public let size: CGFloat
    @Environment(\.modeAccent) private var modeAccent

    public init(
        name: String,
        subtitle: String,
        iconURL: URL?,
        rarity: AugmentRarity = .prismatic,
        isSelected: Bool = false,
        size: CGFloat = 80
    ) {
        self.name = name
        self.subtitle = subtitle
        self.iconURL = iconURL
        self.rarity = rarity
        self.isSelected = isSelected
        self.size = size
    }

    public var body: some View {
        let rColor = AppTheme.color(for: rarity)
        VStack(spacing: 8) {
            ZStack {
                AppTheme.panel
                if let iconURL {
                    CachedRemoteImage(url: iconURL) {
                        Image(systemName: "sparkles")
                            .font(.system(size: size * 0.24, weight: .semibold))
                            .foregroundStyle(rColor)
                    }
                    .padding(10)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: size * 0.24, weight: .semibold))
                        .foregroundStyle(rColor)
                }
            }
            .frame(width: size, height: size)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(isSelected ? modeAccent : rColor)
                    .frame(height: 2.5)
            }
            .overlay(
                Rectangle()
                    .strokeBorder(isSelected ? AppTheme.inkPrimary : AppTheme.hairlineStrong, lineWidth: isSelected ? 1.5 : 1)
            )

            VStack(spacing: 2) {
                Text(name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.inkPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Text(subtitle)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(rColor)
            }
            .frame(maxWidth: size + 36)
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
        font: Font = .system(size: 13, weight: .bold),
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

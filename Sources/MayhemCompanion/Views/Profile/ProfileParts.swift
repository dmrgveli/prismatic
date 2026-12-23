import SwiftUI

extension RankedQueueEntry {
    /// "Gold II, 45 LP"
    var title: String {
        guard !isUnranked, let tier else { return "Unranked" }
        let isHigh = ["MASTER", "GRANDMASTER", "CHALLENGER"].contains(tier.uppercased()), step = division.map { $0.isEmpty || $0 == "NA" ? "" : " \($0)" } ?? ""
        return "\(tier.capitalized)\(isHigh ? "" : step), \(leaguePoints ?? 0) LP"
    }

    /// "45 won, 40 lost", or nothing before the first game.
    var record: String? {
        let won = wins ?? 0, lost = losses ?? 0
        return won + lost > 0 ? "\(won) won, \(lost) lost" : nil
    }
}

/// Something to choose from a sheet. The chosen one keeps a tick.
struct PickTile<Face: View>: View {
    let title: String
    var note = ""
    let isPicked: Bool
    let action: () -> Void
    @ViewBuilder let face: () -> Face
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                face()
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(AppTheme.font(16, .semibold)).foregroundStyle(isPicked || isHovered ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.75)
                    if !note.isEmpty { Text(note).font(AppTheme.font(13.5)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1) }
                }
                Spacer(minLength: 4)
                if isPicked { SkinGlyph(.check, size: 15).foregroundStyle(AppTheme.accent).transition(AppTheme.skin.reveal) }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            .background { Rectangle().fill(AppTheme.surfaceHover.opacity(isPicked ? 0.8 : (isHovered ? 0.45 : 0))) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .overlay(alignment: .bottom) { SkinRule() }
        .onHover { inside in withAnimation(AppTheme.skin.touch) { isHovered = inside } }
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
    }
}

extension PickTile where Face == EmptyView {
    init(title: String, note: String = "", isPicked: Bool, action: @escaping () -> Void) {
        self.init(title: title, note: note, isPicked: isPicked, action: action) { EmptyView() }
    }
}

/// One of the three places for a challenge token on your profile.
struct TokenPlace: View {
    let number: Int
    let challenge: LCUChallenge?
    /// Something is worn here, even when the client has not said yet what it is.
    let isTaken: Bool
    let isPicked: Bool
    let pick: () -> Void
    let clear: () -> Void
    @Environment(\.pageWidth) private var pageWidth
    @State private var isHovered = false

    var body: some View {
        let isSmall = pageWidth < 860
        Button(action: pick) {
            VStack(spacing: 5) {
                ZStack {
                    if isTaken { ChallengeCrest(level: challenge?.currentLevel, size: isSmall ? 58 : 76) } else { SkinCrest(height: 0, color: AppTheme.inkMuted, size: isSmall ? 48 : 64).opacity(0.38) }
                }
                .frame(width: 84, height: isSmall ? 60 : 78)
                Text(challenge?.name ?? (isTaken ? "Token" : "Empty")).font(AppTheme.font(14, .semibold)).foregroundStyle(isPicked ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.7)
                Text(isTaken ? ChallengeRank.title(challenge?.currentLevel) : "Choose one below").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(isSmall ? 6 : 9)
            .frame(width: isSmall ? 110 : 142)
            .background { Rectangle().fill(AppTheme.surfaceHover.opacity(isPicked ? 0.55 : (isHovered ? 0.3 : 0))) }
            .cardEdge(isPicked ? AppTheme.accent : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .overlay(alignment: .topTrailing) {
            if isTaken, isHovered || isPicked { SkinIconButton(.close, "Take the token off", size: 24, action: clear).padding(5).transition(AppTheme.skin.reveal) }
        }
        .onHover { inside in withAnimation(AppTheme.skin.touch) { isHovered = inside } }
        .accessibilityLabel("Token place \(number): \(challenge?.name ?? (isTaken ? "taken" : "empty"))")
    }
}

/// A splash to choose, framed by the skin but shown as the game ships it.
struct SplashTile: View {
    let skin: ChampionSkinInfo
    let isPicked: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                SkinArt(champion: nil, framing: .scene, url: skin.splashURL, isPlain: true).frame(height: 128).cardEdge(isPicked ? AppTheme.accent : AppTheme.hairlineStrong)
                Text(skin.name).font(AppTheme.font(15, .semibold)).foregroundStyle(isPicked || isHovered ? AppTheme.accent : AppTheme.inkPrimary).lineLimit(1).minimumScaleFactor(0.75)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .skinHover(isHovered)
        .onHover { isHovered = $0 }
        .accessibilityLabel(skin.name)
    }
}

import SwiftUI

/// The loading screen: five champions in their seats, each as tall as its win rate, and a bar as full as the share of games won.
struct RosterPoster: View {
    let facts: PosterFacts

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(facts.name).font(AppTheme.title(116)).lineLimit(1).minimumScaleFactor(0.35).frame(height: 132, alignment: .bottomLeading)
                    Text(facts.style).font(AppTheme.title(42)).foregroundStyle(Color(hex: 0x9A6A12))
                    Text(facts.line).font(AppTheme.font(23)).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                    Text("\(facts.map), \(facts.dates)").font(AppTheme.font(20)).foregroundStyle(AppTheme.inkSecondary).padding(.top, 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PlaystyleWheel(axes: facts.axes, labelSize: 18.5).frame(width: 510, height: 356)
            }
            .foregroundStyle(AppTheme.inkPrimary)
            .padding(EdgeInsets(top: 40, leading: 50, bottom: 0, trailing: 24))
            .frame(height: 410, alignment: .top)
            seats.frame(height: 748)
            foot.frame(maxHeight: .infinity)
            LoadingBar(share: facts.rate / 100, leading: "\(facts.percent) of \(PosterFacts.games(facts.games)) won", trailing: "\(facts.champions) champions").frame(width: 1080 / 1.45).scaleEffect(1.45).frame(width: 1080, height: 42)
        }
        .frame(width: 1080, height: 1530)
    }

    private var seats: some View {
        let faces = Array(facts.faces.prefix(5)).sorted { $0.rate > $1.rate }, hero = facts.hero?.id, gap: CGFloat = 4
        let units = CGFloat(faces.count) + 0.7, w = (1080 - gap * CGFloat(max(0, faces.count - 1))) / max(1, units)
        let low = min(42, faces.map(\.rate).min() ?? 42), high = max(58, faces.map(\.rate).max() ?? 58)
        let level: (Double) -> CGFloat = { 680 * (0.5 + 0.5 * CGFloat(($0 - low) / (high - low))) }
        return ZStack(alignment: .bottomLeading) {
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(faces) { face in seat(face, isHero: face.id == hero).frame(width: face.id == hero ? w * 1.7 : w, height: level(face.rate)) }
            }
            HalfLine(isLabelBelow: (faces.last?.rate ?? 0) >= 50).offset(y: -level(50))
        }
        .frame(width: 1080, height: 748, alignment: .bottomLeading)
    }

    private func seat(_ face: PosterFacts.Face, isHero: Bool) -> some View {
        let color = face.rate >= 50 ? AppTheme.win : AppTheme.loss
        return SkinArt(champion: face.champion, framing: .body)
            .overlay { LinearGradient(stops: [.init(color: .clear, location: 0.6), .init(color: RosterCraft.navy.opacity(0.92), location: 1)], startPoint: .top, endPoint: .bottom) }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(face.name).font(AppTheme.title(isHero ? 48 : 30)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(PosterFacts.games(face.games)).font(AppTheme.font(isHero ? 23 : 20)).lineLimit(1)
                }
                .foregroundStyle(Color(hex: 0xFBF7EC))
                .padding(EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 8))
            }
            .overlay(alignment: .top) { Rectangle().fill(color).frame(height: isHero ? 9 : 6) }
            .overlay(alignment: .topLeading) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(String(format: "%.1f", face.rate)).font(AppTheme.title(isHero ? 66 : 40))
                    Text("%").font(AppTheme.title(isHero ? 36 : 24))
                }
                .foregroundStyle(color)
                .fixedSize()
                .padding(.leading, 10)
                .alignmentGuide(.top) { $0[.bottom] - 2 }
            }
    }

    private var foot: some View {
        HStack(alignment: .top, spacing: 46) {
            column("Best games") {
                ForEach(facts.deeds) { deed in line(deed.title, deed.value, deed.champion) }
            }
            column(facts.mates.isEmpty ? "Most played" : "On your side") {
                if facts.mates.isEmpty {
                    ForEach(facts.faces.prefix(4)) { line($0.name, PosterFacts.games($0.games), $0.champion) }
                } else {
                    ForEach(facts.mates.prefix(4)) { line($0.name, PosterFacts.games($0.games), nil) }
                }
            }
        }
        .foregroundStyle(Color(hex: 0xFBF7EC))
        .padding(.horizontal, 50)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RosterCraft.navy)
    }

    private func column<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(AppTheme.title(28)).foregroundStyle(RosterCraft.gold).padding(.bottom, 8)
            rows()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func line(_ name: String, _ value: String, _ champion: ChampionSummary?) -> some View {
        HStack(spacing: 14) {
            if let champion { CachedRemoteImage(url: champion.iconURL) { Color.clear }.scaleEffect(1.14).frame(width: 44, height: 44).clipped() }
            Text(name).font(AppTheme.font(24)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 8)
            Text(value).font(AppTheme.title(27)).fixedSize()
        }
        .frame(height: 57)
        .overlay(alignment: .top) { Rectangle().fill(Color(hex: 0xFBF7EC, alpha: 0.22)).frame(height: 1) }
    }
}

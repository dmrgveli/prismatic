import SwiftUI

/// The screen at the end of the fight: the announcement, the kill feed, the scoreboard behind Tab and the console at the bottom.
struct HudPoster: View {
    let facts: PosterFacts

    var body: some View {
        ZStack(alignment: .topLeading) {
            world
            score.frame(width: 560, height: 72).position(x: 540, y: 36)
            Text("\(facts.map), \(facts.dates)").font(AppTheme.font(21, .semibold)).foregroundStyle(AppTheme.inkPrimary).hudOutline().frame(width: 1080).offset(y: 86)
            feed.frame(width: 1064, alignment: .trailing).offset(y: 150)
            numbers.offset(x: 62, y: 214)
            announcement.frame(width: 1000).position(x: 540, y: 674)
            board.frame(width: 1000, height: 372).offset(x: 40, y: 798)
            console.frame(width: 1000, height: 316).offset(x: 40, y: 1190)
        }
        .foregroundStyle(AppTheme.inkPrimary)
    }

    private var world: some View {
        ZStack(alignment: .top) {
            Color(hex: 0x05080A)
            SkinArt(champion: facts.hero?.champion, framing: .scene).frame(width: 1080, height: 900)
                .overlay { LinearGradient(stops: [.init(color: .black.opacity(0.62), location: 0), .init(color: .clear, location: 0.2), .init(color: .clear, location: 0.55), .init(color: Color(hex: 0x05080A), location: 1)], startPoint: .top, endPoint: .bottom) }
                .overlay { LinearGradient(stops: [.init(color: .black.opacity(0.6), location: 0), .init(color: .clear, location: 0.38), .init(color: .clear, location: 0.70), .init(color: .black.opacity(0.6), location: 1)], startPoint: .leading, endPoint: .trailing) }
        }
        .frame(width: 1080, height: 1530, alignment: .top)
    }

    /// Won against lost, in the plate where the game keeps its kill count.
    private var score: some View {
        HStack(spacing: 22) {
            Text(facts.wins.formatted()).foregroundStyle(AppTheme.win).frame(maxWidth: .infinity, alignment: .trailing)
            SkinGlyph(.sword, size: 30).foregroundStyle(AppTheme.gold)
            Text((facts.games - facts.wins).formatted()).foregroundStyle(AppTheme.loss).frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(AppTheme.title(36))
        .frame(maxHeight: .infinity)
        .background {
            Canvas { context, size in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 0)
                let path = SkinPath.polyline([CGPoint(x: r.minX, y: -8), CGPoint(x: r.maxX, y: -8), CGPoint(x: r.maxX - 34, y: r.maxY - 4), CGPoint(x: r.minX + 34, y: r.maxY - 4)], closed: true)
                HudCraft.frame(context, path, r, metal: 3, seed: 8)
            }
        }
    }

    private var numbers: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(facts.kills.formatted()) kills").font(AppTheme.title(47)).foregroundStyle(Color(hex: 0xF4ECD6))
            Text("+\(facts.assists.formatted()) assists").font(AppTheme.title(38)).foregroundStyle(Color(hex: 0xFFD76A)).padding(.leading, 44)
            Text("\(facts.deaths.formatted()) deaths").font(AppTheme.title(34)).foregroundStyle(Color(hex: 0xFF6A55)).padding(.leading, 4)
            VStack(alignment: .leading, spacing: -6) {
                Text(facts.damage).font(AppTheme.title(54)).foregroundStyle(Color(hex: 0xFF9D3C))
                Text("damage to champions").font(AppTheme.font(20, .semibold)).foregroundStyle(Color(hex: 0xFFC089))
            }
            .padding(.leading, 26)
        }
        .fixedSize()
        .hudOutline(1.4)
    }

    private var feed: some View {
        VStack(alignment: .trailing, spacing: 9) {
            ForEach(facts.deeds) { deed in
                HStack(spacing: 13) {
                    Text(deed.title).font(AppTheme.label(20)).foregroundStyle(Color(hex: 0xE8D9B0))
                    Text(deed.value).font(AppTheme.title(27)).foregroundStyle(AppTheme.inkPrimary)
                    ChampionAvatarView(champion: deed.champion, size: 54, borderColor: AppTheme.win)
                }
                .hudOutline(0.7)
                .padding(.leading, 60)
                .padding(.trailing, 6)
                .frame(height: 61)
                .background { LinearGradient(colors: [.clear, Color(hex: 0x1D4D86, alpha: 0.78)], startPoint: .leading, endPoint: .trailing) }
            }
        }
        .fixedSize()
    }

    private var announcement: some View {
        VStack(spacing: -4) {
            Text(facts.name).font(AppTheme.title(112)).foregroundStyle(Color(hex: 0xFFE3A0)).lineLimit(1).minimumScaleFactor(0.4).hudOutline(2.6)
            Text(facts.style).font(AppTheme.title(40)).foregroundStyle(Color(hex: 0x6FB8FF)).hudOutline(1.6)
            Text(facts.line).font(AppTheme.font(22, .semibold)).lineLimit(1).minimumScaleFactor(0.7).hudOutline().padding(.top, 8)
        }
    }

    // MARK: Scoreboard

    private var board: some View {
        let mates = Array(facts.mates.prefix(5))
        return HStack(spacing: 0) {
            side("Your champions", AppTheme.win, facts.faces.prefix(5).map { ($0.name, $0.champion, $0.games, $0.rate) })
            Rectangle().fill(Color(hex: 0x785A28, alpha: 0.7)).frame(width: 1.4).padding(.vertical, 20)
            if mates.isEmpty { totals } else { side("Your allies", AppTheme.gold, mates.map { ($0.name, nil, $0.games, $0.rate) }) }
        }
        .padding(.horizontal, 10)
        .skinPlate(AppTheme.panel)
    }

    private func side(_ title: String, _ color: Color, _ rows: [(name: String, champion: ChampionSummary?, games: Int, rate: Double)]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(title).foregroundStyle(color)
                Spacer()
                Text("Games").frame(width: 74, alignment: .trailing)
                Text("Won").frame(width: 84, alignment: .trailing)
            }
            .font(AppTheme.label(19))
            .foregroundStyle(AppTheme.inkSecondary)
            .frame(height: 50)
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                HStack(spacing: 13) {
                    if let champion = row.champion {
                        ChampionAvatarView(champion: champion, size: 48)
                    } else {
                        Text(row.name.prefix(1).uppercased()).font(AppTheme.title(24)).foregroundStyle(Color(hex: 0xFFE3A0)).frame(width: 46, height: 46)
                            .background { Canvas { context, size in HudCraft.frame(context, SkinPath.circle(CGPoint(x: size.width / 2, y: size.height / 2), size.width / 2 - 2), CGRect(origin: .zero, size: size), metal: 2, shadow: false, seed: i) } }
                    }
                    Text(row.name).font(AppTheme.font(22, .semibold)).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    Text(row.games.formatted()).font(AppTheme.font(21)).foregroundStyle(AppTheme.inkSecondary)
                    Text(String(format: "%.0f%%", row.rate)).font(AppTheme.title(23)).foregroundStyle(row.rate >= 50 ? AppTheme.win : AppTheme.loss).frame(width: 74, alignment: .trailing)
                }
                .frame(height: 60)
                .background { if i % 2 == 0 { Color.white.opacity(0.035).padding(.horizontal, -10) } }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
    }

    private var totals: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("In numbers").font(AppTheme.label(19)).foregroundStyle(AppTheme.gold).frame(height: 50)
            ForEach([("Champions played", facts.champions.formatted()), ("Days played", facts.days.formatted()), ("Games won", facts.wins.formatted())], id: \.0) { label, value in
                HStack { Text(label).font(AppTheme.font(22, .semibold)); Spacer(); Text(value).font(AppTheme.title(27)) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
    }

    // MARK: Console

    private var console: some View {
        HStack(spacing: 30) {
            HudRound(champion: facts.hero?.champion, size: 190)
                .overlay(alignment: .bottom) {
                    Text("\(facts.champions)").font(AppTheme.title(26)).foregroundStyle(Color(hex: 0xFFE3A0)).frame(width: 62, height: 40)
                        .background { Canvas { context, size in HudCraft.frame(context, SkinPath.cut(CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2), 9), CGRect(origin: .zero, size: size), metal: 2.4, seed: 3) } }
                        .offset(y: 14)
                }
                .padding(.leading, 26)
            VStack(alignment: .leading, spacing: 15) {
                Text("\(PosterFacts.games(facts.hero?.games ?? 0)) on \(facts.hero?.name ?? "anyone"), \(facts.champions) champions in all").font(AppTheme.font(20, .semibold)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                gauge("\(facts.percent) of \(PosterFacts.games(facts.games)) won", facts.rate / 100, AppTheme.ally)
                gauge("\(facts.hero?.name ?? "Nobody"), \(PosterFacts.percent(facts.hero?.rate ?? 0)) won", (facts.hero?.rate ?? 0) / 100, AppTheme.info)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            PlaystyleWheel(axes: facts.axes, labelSize: 17).frame(width: 446, height: 296).padding(.trailing, 4)
        }
        .frame(maxHeight: .infinity)
        .skinPlate(AppTheme.panel)
    }

    private func gauge(_ text: String, _ share: Double, _ color: Color) -> some View {
        Canvas { context, size in HudCraft.bar(context, CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3), [MeterPart(share: share, color: color)], ticks: 20) }
            .frame(height: 34)
            .overlay { Text(text).font(AppTheme.font(17, .semibold)).lineLimit(1).minimumScaleFactor(0.7).hudOutline(0.6).padding(.horizontal, 8) }
    }
}

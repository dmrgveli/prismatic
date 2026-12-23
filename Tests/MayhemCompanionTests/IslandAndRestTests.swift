import CoreGraphics
import Foundation
import Testing
@testable import MayhemCompanion

@Suite("Notch island and match rest", .serialized)
struct IslandAndRestTests {
    @Test("Every bench fits in one row, in every theme")
    func testOneRow() {
        for skin in AppSkin.allCases {
            for count in 1...16 {
                let plan = IslandPlan(skin, count: count, hasHeld: true, rates: (0..<count).map { 38 + Double($0) * 2 })
                #expect(plan.size.width <= IslandPlan.widest + 1, "\(skin) \(count)")
                #expect(plan.size.height < 80)
                #expect(plan.slot.width >= 20, "\(skin) \(count)")
                for i in 0..<count {
                    let box = plan.frame(i)
                    #expect(box.minY == plan.top)
                    #expect(box.maxX <= plan.size.width + 0.5 && box.maxY <= plan.size.height + 0.5)
                    if i > 0 { #expect(box.minX >= plan.frame(i - 1).maxX) }
                }
            }
        }
    }

    @Test("Rests only while a match runs and only when it is switched on")
    @MainActor func testRest() {
        defer { UserDefaults.standard.removeObject(forKey: MatchRest.storageKey) }
        let rest = MatchRest()
        rest.isEnabled = true
        #expect(!rest.isActive)
        rest.follow(isPlaying: true)
        #expect(rest.isActive && !rest.putsPagesAway)
        rest.windowChanged(isCovered: true)
        #expect(rest.putsPagesAway)
        rest.isEnabled = false
        #expect(!rest.isActive && !rest.putsPagesAway)
        rest.isEnabled = true
        #expect(rest.isActive)
        rest.follow(isPlaying: false)
        #expect(!rest.isActive && !rest.putsPagesAway)
    }

    @Test("A match counts from the loading screen until its results")
    @MainActor func testGameplayPhases() {
        let app = AppState()
        app.liveGameSession = LiveGameSession(myTeamChampionIds: [1], enemyTeamChampionIds: [2], localChampionId: 1, queueId: 450, gameMode: "ARAM")
        for phase in [GameflowPhase.gameStart, .inProgress, .reconnect, .waitingForStats, .unknown] {
            app.gameflowPhase = phase
            #expect(app.isInActiveGameplay, "\(phase)")
        }
        for phase in [GameflowPhase.lobby, .matchmaking, .readyCheck, .champSelect, .endOfGame] {
            app.gameflowPhase = phase
            #expect(!app.isInActiveGameplay, "\(phase)")
        }
    }
}

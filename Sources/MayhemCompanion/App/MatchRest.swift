import AppKit
import SwiftUI

/// What the app leaves out while a match is running, so that the game gets the machine.
///
/// Three things happen: everything stands still, the decoded pictures are given back to the system, and the pages of a
/// window that nobody can see are put away until it is uncovered or the match is over.
@MainActor
@Observable
public final class MatchRest {
    public static let shared = MatchRest()
    static let storageKey = "prismatic.matchRest.v1"

    public var isEnabled: Bool = UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.storageKey)
            settle()
        }
    }

    /// A match is running and the app holds back.
    public private(set) var isActive = false
    /// The window lies behind the game, on another space, or in the Dock.
    public private(set) var isCovered = false
    public var putsPagesAway: Bool { isActive && isCovered }

    @ObservationIgnored private var isPlaying = false
    @ObservationIgnored private var sweeping: Task<Void, Never>?

    init() {}

    func follow(isPlaying: Bool) {
        self.isPlaying = isPlaying
        settle()
    }

    func windowChanged(isCovered: Bool) {
        guard isCovered != self.isCovered else { return }
        self.isCovered = isCovered
        if isActive, isCovered { sweep() }
    }

    private func settle() {
        let next = isPlaying && isEnabled
        guard next != isActive else { return }
        isActive = next
        RemoteImageMemoryCache.shared.holdLittle(next)
        SkinArtStore.shared.holdLittle(next)
        FigureStore.shared.holdLittle(next)
        if next { sweep() } else {
            sweeping?.cancel()
            Soundscape.shared.prepare(AppTheme.skin)
        }
    }

    /// Runs once the views have let go of their pictures.
    private func sweep() {
        sweeping?.cancel()
        sweeping = Task {
            for wait in [600, 2500] {
                try? await Task.sleep(for: .milliseconds(wait))
                guard !Task.isCancelled, isActive else { return }
                RemoteImageMemoryCache.shared.letGo()
                SkinArtStore.shared.letGo()
                SkinTexture.letGo()
                FigureStore.shared.letGo()
                RealmAssets.letGo()
                Soundscape.shared.letGo()
                if isCovered { ThemePreviews.shared.letGo() }
                await Task.detached(priority: .utility) { _ = malloc_zone_pressure_relief(nil, 0) }.value
            }
        }
    }
}

/// Knows whether the game itself is running. The client may be set to close during a match, and then says nothing any more.
@MainActor
@Observable
final class GameWatch {
    static let gameId = "com.riotgames.LeagueofLegends.GameClient"
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    private(set) var isRunning = false

    func start(_ changed: @escaping @MainActor () -> Void) {
        guard observers.isEmpty else { return }
        isRunning = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == Self.gameId }
        for (name, runs) in [(NSWorkspace.didLaunchApplicationNotification, true), (NSWorkspace.didTerminateApplicationNotification, false)] {
            observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier == GameWatch.gameId else { return }
                MainActor.assumeIsolated {
                    self?.isRunning = runs
                    changed()
                }
            })
        }
    }
}

extension View {
    /// Nothing moves in here while the app rests during a match.
    func restsDuringMatches() -> some View { modifier(RestsDuringMatches()) }
}

private struct RestsDuringMatches: ViewModifier {
    @Environment(\.skinIsStill) private var isStill

    func body(content: Content) -> some View {
        let isActive = MatchRest.shared.isActive
        content
            .environment(\.skinIsStill, isStill || isActive)
            .transaction { change in
                guard isActive else { return }
                change.animation = nil
                change.disablesAnimations = true
            }
    }
}

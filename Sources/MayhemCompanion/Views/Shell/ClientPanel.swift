import SwiftUI

extension View {
    /// A popover stands on the skin's own ground, up to and including its arrow.
    func skinPopover() -> some View {
        environment(\.skinDepth, 0)
            .environment(\.skinGroundIsPainted, true)
            .environment(\.colorScheme, AppTheme.skin.groundScheme)
            .background { SkinGround().padding(-60).environment(\.colorScheme, AppTheme.skin.groundScheme) }
    }
}

/// Everything about the running client: what it is doing, who is in the party, and the two switches people reach for.
struct ClientPanel: View {
    @Binding var showsGuide: Bool
    let close: () -> Void
    @Environment(AppState.self) private var app

    private var sentence: String {
        guard app.isConnected else { return "Open League and Prismatic connects by itself." }
        switch app.gameflowPhase {
        case .none, .unknown: return "Connected. You are not in a lobby."
        case .lobby: return "Connected. You are in a lobby."
        case .matchmaking: return "Connected. Looking for a match."
        case .readyCheck: return "A match was found."
        case .champSelect: return "Champ select is running."
        case .gameStart, .inProgress, .reconnect: return "You are in a match."
        case .waitingForStats, .preEndOfGame, .endOfGame: return "The match has just ended."
        case .terminatedInError: return "The client reported an error."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 9) {
                SkinLamp(isOn: app.isConnected, size: 14)
                SkinHeading("League client", size: 17, hasStar: false)
                Spacer(minLength: 0)
            }
            Text(sentence).font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary).fixedSize(horizontal: false, vertical: true)

            SkinRule(.strong)

            Button { Task { await app.setAppearOffline(!app.appearOfflineEnabled) } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Appear offline").font(AppTheme.font(13.5, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                        Text("Friends do not see you online").font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary)
                    }
                    Spacer()
                    SkinToggle(isOn: app.appearOfflineEnabled).animation(AppTheme.skin.select, value: app.appearOfflineEnabled)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Appear offline")
            .accessibilityValue(app.appearOfflineEnabled ? "On" : "Off")

            party

            SkinRule()

            FlowRow {
                Button("Mini panel") { close(); app.toggleFloatingChampSelect() }
                    .help("Show or hide the small champ select panel that stays on top")
                Button("Guide") { close(); showsGuide = true }
                if !app.isConnected { Button("Reconnect") { Task { await app.attemptConnect() } } }
            }
            .buttonStyle(EditorialOutlineButtonStyle())
        }
        .padding(18)
        .skinPlate(AppTheme.panel)
        .padding(14)
        .frame(width: 354)
    }

    @ViewBuilder private var party: some View {
        let premades = app.activeSessionPremades
        if !premades.isEmpty {
            SkinRule()
            HStack(alignment: .firstTextBaseline) {
                Text("Your party").font(AppTheme.label(13)).foregroundStyle(AppTheme.inkPrimary)
                Spacer()
                Text(app.currentPremades.isEmpty ? "From your last lobby" : "In this lobby").font(AppTheme.font(12)).foregroundStyle(AppTheme.inkSecondary)
            }
            if premades.names.isEmpty {
                Text(premades.puuids.count == 1 ? "1 friend" : "\(premades.puuids.count) friends").font(AppTheme.font(13)).foregroundStyle(AppTheme.inkSecondary)
            } else {
                ForEach(premades.names, id: \.self) { name in
                    HStack(spacing: 8) {
                        SkinMark(AppTheme.premadeColor, height: 16)
                        PlayerNameActionMenu(name, font: AppTheme.font(13, .semibold), color: AppTheme.inkPrimary)
                        Spacer()
                        Button("Profile") {
                            close()
                            app.openGlobalPlayerLookup(name)
                        }
                        .buttonStyle(EditorialOutlineButtonStyle())
                    }
                }
            }
        }
    }
}

/// The same facts for the menu bar, with the actions that make sense while the window is closed.
public struct MenuBarStatusView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openWindow) private var openWindow

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 9) {
                Wordmark(size: 18)
                Spacer()
                SkinLamp(isOn: app.isConnected, size: 13)
            }
            Text(app.isConnected ? "\(app.clientStatus), \(app.selectedMode.displayName)" : "Waiting for the League client")
                .font(AppTheme.font(13))
                .foregroundStyle(AppTheme.inkSecondary)
            if !app.currentPremades.isEmpty {
                Text(app.currentPremades.puuids.count == 1 ? "1 friend in your party" : "\(app.currentPremades.puuids.count) friends in your party")
                    .font(AppTheme.font(13, .semibold))
                    .foregroundStyle(AppTheme.premadeColor)
            }
            if let honor = app.lastHonorMessage {
                Text("Honor: \(honor)").font(AppTheme.font(12.5)).foregroundStyle(AppTheme.accent).fixedSize(horizontal: false, vertical: true)
            }

            SkinRule(.strong)

            if app.isConnected {
                Button { Task { await app.setAppearOffline(!app.appearOfflineEnabled) } } label: {
                    HStack {
                        Text("Appear offline").font(AppTheme.font(13.5, .semibold)).foregroundStyle(AppTheme.inkPrimary)
                        Spacer()
                        SkinToggle(isOn: app.appearOfflineEnabled, height: 18)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button("Clear tokens and title") { Task { await app.clearAllChallengeTokensAndTitle() } }
                    .buttonStyle(EditorialOutlineButtonStyle())
                    .disabled(app.isApplyingPreset)
            }

            Button("Open Prismatic") {
                AppDelegate.focusMainWindow()
                openWindow(id: "main")
            }
            .buttonStyle(EditorialPrimaryButtonStyle())
            FlowRow {
                Button("Mini panel") { app.toggleFloatingChampSelect() }
                if !app.isConnected { Button("Reconnect") { Task { await app.attemptConnect() } } }
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(EditorialOutlineButtonStyle())
        }
        .padding(18)
        .skinPlate(AppTheme.panel)
        .padding(14)
        .frame(width: 300)
        .skinPopover()
    }
}

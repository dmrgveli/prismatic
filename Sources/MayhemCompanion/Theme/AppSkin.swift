import SwiftUI

/// The six looks of the app. Each one is a different object from the game's world, not a colour scheme:
/// it decides material, lettering, pictures, controls and how things move.
public enum AppSkin: String, CaseIterable, Identifiable, Codable, Sendable {
    case inGame
    case stainedGlass
    case arcana
    case bountyBoard
    case mayhem
    case roster

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .stainedGlass: return "Stained Glass"
        case .arcana: return "Arcana"
        case .bountyBoard: return "Bounty Board"
        case .inGame: return "In Game"
        case .mayhem: return "Mayhem"
        case .roster: return "Loading Screen"
        }
    }

    public var blurb: String {
        switch self {
        case .stainedGlass: return "Champions as cathedral windows. Losses crack the glass."
        case .arcana: return "Your matches dealt as a tarot spread on a cloth."
        case .bountyBoard: return "Wanted posters nailed to a wall in Bilgewater."
        case .inGame: return "The match HUD: abilities, health bars, kill feed and minimap."
        case .mayhem: return "Torn photocopies, tape and marker. Loud."
        case .roster: return "Champions stand as tall as their win rate, over the ice."
        }
    }

    /// Whether plain text on this skin's ground is light (dark ground) or dark (light ground).
    var groundIsDark: Bool {
        switch self {
        case .stainedGlass, .arcana, .bountyBoard, .inGame: return true
        case .mayhem, .roster: return false
        }
    }

    /// Whether a regular panel is a light sheet with dark text.
    var panelIsDark: Bool { self == .inGame }

    var groundScheme: ColorScheme { groundIsDark ? .dark : .light }
    var panelScheme: ColorScheme { panelIsDark ? .dark : .light }

    static let storageKey = "prismatic.skin.v1"

    static var stored: AppSkin {
        UserDefaults.standard.string(forKey: storageKey).flatMap(AppSkin.init(rawValue:)) ?? .inGame
    }
}

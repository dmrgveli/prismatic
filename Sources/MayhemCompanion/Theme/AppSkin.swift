import SwiftUI

/// The looks of the app. Each one is a different object from the game's world, not a colour scheme:
/// it decides material, lettering, pictures, controls and how things move.
public enum AppSkin: String, CaseIterable, Identifiable, Codable, Sendable {
    case inGame
    case stainedGlass
    case arcana
    case bountyBoard
    case mayhem
    case roster
    case ionia
    case piltover
    case shadowIsles
    case starGuardian
    case freljord

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .stainedGlass: return "Stained Glass"
        case .arcana: return "Arcana"
        case .bountyBoard: return "Bounty Board"
        case .inGame: return "In Game"
        case .mayhem: return "Mayhem"
        case .roster: return "Loading Screen"
        case .ionia: return "Ionia"
        case .piltover: return "Piltover"
        case .shadowIsles: return "Shadow Isles"
        case .starGuardian: return "Star Guardian"
        case .freljord: return "Freljord"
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
        case .ionia: return "A folding screen of gold leaf. A crane flies across it for every game."
        case .piltover: return "A poster for Progress Day in five inks. Every win is a golden ray."
        case .shadowIsles: return "Glass plates from a studio that also shows who is no longer there."
        case .starGuardian: return "A sticker diary. Every win earns a star."
        case .freljord: return "A camp on the bridge. The poros of your wins sit by the fire."
        }
    }

    /// Whether plain text on this skin's ground is light (dark ground) or dark (light ground).
    var groundIsDark: Bool {
        switch self {
        case .stainedGlass, .arcana, .bountyBoard, .inGame, .piltover, .shadowIsles, .freljord: return true
        case .mayhem, .roster, .ionia, .starGuardian: return false
        }
    }

    /// Whether a regular panel is a light sheet with dark text.
    var panelIsDark: Bool { self == .inGame || self == .freljord }

    var groundScheme: ColorScheme { groundIsDark ? .dark : .light }
    var panelScheme: ColorScheme { panelIsDark ? .dark : .light }

    /// The region this look comes from, for the five that share their drawings.
    var realm: Realm? {
        switch self {
        case .ionia: return .ionia
        case .piltover: return .piltover
        case .shadowIsles: return .isles
        case .starGuardian: return .star
        case .freljord: return .freljord
        default: return nil
        }
    }

    static let storageKey = "prismatic.skin.v1"

    static var stored: AppSkin {
        UserDefaults.standard.string(forKey: storageKey).flatMap(AppSkin.init(rawValue:)) ?? .inGame
    }
}

/// The five looks that are places: a gold screen, a poster, a photographer's table, a diary and a camp in the snow.
enum Realm: Sendable { case ionia, piltover, isles, star, freljord }

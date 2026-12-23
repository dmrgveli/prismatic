# Prismatic

A native macOS (Swift 6 / SwiftUI) companion app for **League of Legends** supporting **ARAM & ARAM: Mayhem**, **Summoner's Rift**, and **Arena**.

Prismatic connects directly to the local League Client API (LCU) and Riot's regional SGP match history endpoints with **zero game memory access**.

![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-0C0C0E?style=flat-square&labelColor=17171B)
![Swift 6](https://img.shields.io/badge/Swift-6.0%20%2F%20SwiftUI-D9FF00?style=flat-square&labelColor=17171B)
![Zero Memory Access](https://img.shields.io/badge/Security-Zero%20Memory%20Access-38BDF8?style=flat-square&labelColor=17171B)
![License: MIT](https://img.shields.io/badge/License-MIT-F5F2EB?style=flat-square&labelColor=17171B)

---

## Features

### Six Themes From League's Own World
Each one changes the layout, the material, the lettering, the champion art, the page transitions and the moving scenery of every tab, sheet and panel. Choose in `Settings > Theme`.
- **In Game:** the match HUD. Pages are abilities, maps sit on the minimap, your last loss is a death screen.
- **Stained Glass:** champions as cathedral windows. A loss cracks the pane.
- **Arcana:** your matches dealt as a tarot spread on a cloth.
- **Bounty Board:** wanted posters nailed to a wall in Bilgewater.
- **Mayhem:** torn photocopies, tape and marker.
- **Loading Screen:** champions side by side, each as tall as your win rate.

### MacBook Notch Dynamic Island & Mini Champ Select HUD
- **Hardware Notch Integration:** Sits flush inside the MacBook notch. Shows a minimal live queue timer on the right edge while in matchmaking, compact Accept / Decline controls on Ready Check, and a zero-scroll champion portrait grid for 1-click bench swaps during Champ Select. Automatically hides once you load into a match.
- **Always-on-Top Mini HUD:** Compact floating Champ Select panel showing ARAM balance modifiers, OP.GG tier badges, and uncompleted Challenge / Target Title indicators across your dealt cards and shared bench.
- **Priority Auto-Swap:** Automatically swaps to your highest-priority favorite champion the instant it hits the bench, with optional audio alerts.

### Multi-Mode Live Meta (`Meta` Tab)
- **ARAM & ARAM: Mayhem:** Live OP.GG tier lists, recommended builds, boots, summoner spells, last 5 patch win-rate trends, win rate by match duration, LoL Wiki ARAM balance modifiers, and a searchable Augment Codex with full descriptions.
- **Summoner's Rift & Arena:** Role-filtered Ranked tier lists, Arena champion rankings, synergy pairings, and mode-aware accent themes.

### Personal Archive, Playstyle DNA & Player Lookup (`Archive` Tab)
- **Full SGP History Sync:** Imports ARAM, ARAM: Mayhem, Summoner's Rift, and Arena matches into a fast local disk store.
- **Playstyle DNA & Recap:** 6-axis playstyle radar, career KPIs, combat telemetry, DPM momentum sparkline, 20-week activity heatmap, 2-augment combo matrix, Duo/Friend win rates, Kryptonite enemy champions, and 1-click `@2x` PNG poster export.
- **Global Search (`⌘K`):** Jump directly to any champion's meta page, search augments, run quick commands, or look up any `Name#Tag` to inspect their Hub summary, match archive, and Playstyle DNA across all three modes.

### Private Squad League, Challenges & Account Utilities
- **Private Squad League:** Track your friend group's full SGP match history side-by-side with leaderboards, head-to-head proportional stat comparisons, Playstyle DNA curtain comparison, and PNG export.
- **Challenges & Target Title Hunter:** Track progress toward any Challenge Title, inspect remaining eligible champions sorted by Mastery, and pin a Target Title to highlight needed champions in Champ Select.
- **QoL Automation:** 1-click Appear Offline (locked across lobbies and matches), Premade-Only Auto-Honor (never honors randoms in solo queue), Auto-Accept Ready Check, and Profile Token / Title / Background presets.

---

## Installation (macOS 14+)

### Option 1: Prebuilt DMG
1. Download **`Prismatic-macOS.dmg`** from the [Releases](https://github.com/dmrgveli/prismatic/releases) page.
2. Open the `.dmg` and drag **Prismatic.app** into **Applications**.
3. On first launch, right-click **Prismatic.app** → **Open** (or run `xattr -cr /Applications/Prismatic.app` if macOS Gatekeeper prompts for an ad-hoc signed build).

### Option 2: Build from Source
Requires **macOS 14+** and **Xcode Command Line Tools** (`xcode-select --install`):

```bash
git clone https://github.com/dmrgveli/prismatic.git
cd prismatic
swift test
swift build -c release
```

To package a standalone `.dmg`:

```bash
./scripts/package_dmg.sh
```

---

## Security & Fair Play

Prismatic uses official local client endpoints and public static data only:
- No `mach_vm`, `task_for_pid`, `ptrace`, `DYLD_INSERT`, or synthetic input injection.
- Communicates only with the local League Client API (`127.0.0.1`), Riot's local Live Client Data API (`127.0.0.1:2999`), regional SGP match history endpoints, OP.GG public meta endpoints, LoL Wiki, and CommunityDragon / Data Dragon static assets.

---

## Legal

Prismatic isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing Riot Games properties. Riot Games, and all associated properties are trademarks or registered trademarks of Riot Games, Inc.

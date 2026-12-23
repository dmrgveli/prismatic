<div align="center">

<img src="docs/icon/PrismaticIcon_1024.png" width="112" alt="Prismatic icon">

# Prismatic

**A League of Legends companion for macOS that looks like it belongs to the game.**

Champ select, live match, meta, your whole match history and your friends, in six themes taken from League's own world.<br>
Native Swift 6 / SwiftUI. ARAM & ARAM: Mayhem, Summoner's Rift and Arena. No game memory access.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111111?style=flat-square)
![Swift 6](https://img.shields.io/badge/Swift-6%20%2B%20SwiftUI-F05138?style=flat-square)
![No memory access](https://img.shields.io/badge/game%20memory-never%20touched-2E7D32?style=flat-square)
![License: MIT](https://img.shields.io/badge/license-MIT-555555?style=flat-square)

<img src="docs/screenshots/switching.gif" width="640" alt="Changing theme: the old look shatters, turns into cards, tears apart and makes way for the next one">

</div>

---

## Six themes, one app

A theme is not a colour scheme. It decides how every tab, sheet and panel is laid out, what it is made of, how champions are drawn, how a page turns and what moves in the background. Pick one in **Settings → Theme**.

![The hub in all six themes](docs/screenshots/themes.jpg)

| Theme | What it is |
|---|---|
| **In Game** | The match HUD. Pages are abilities, maps sit on the minimap, your last loss is a death screen. |
| **Stained Glass** | Champions as cathedral windows. A loss cracks the pane. |
| **Arcana** | Your matches dealt as a tarot spread on a cloth. |
| **Bounty Board** | Wanted posters nailed to a wall in Bilgewater. |
| **Mayhem** | Torn photocopies, tape and marker. |
| **Loading Screen** | Champions side by side, each as tall as your win rate. |

## Champ select at a glance

The bench, the best pick for you, the champion in your hand, your team's damage split and the clock, all without scrolling.

![Champ select in all six themes](docs/screenshots/champ-select.jpg)

## Everything around the match

![Squad, champion page, playstyle and settings](docs/screenshots/inside.jpg)

## A poster of how you play

![Playstyle posters in all six themes](docs/screenshots/posters.jpg)

---

## Features

**During a match**
- Bench swaps with one click, and **auto-swap** to your highest-priority champion, with an optional sound.
- A live view of both teams, with your own record against the enemy champions.
- A **notch island** for queue timer, accept and swap, and an always-on-top **mini panel** above the client.
- Auto-accept, premade-only auto-honor and appear offline.

**Meta**
- OP.GG tier lists for ARAM, ARAM: Mayhem, Summoner's Rift (by lane) and Arena.
- Builds, boots, spells, augments, patch trends and the ARAM buffs and nerfs.

**Your archive**
- Imports your match history into a local store on your Mac.
- Records, champions, augments and augment pairs, teammates and the champions you lose to.
- **Playstyle** on six axes, measured per map, with a PNG poster to share.
- **Mayhem ranked**: a ladder of Prismatic's own, from Wood to Mythic (Riot has none for ARAM).
- **Bench log**: what you took and what you left lying.

**Friends and account**
- **Squad**: your friend group side by side and head to head, exportable as a picture.
- **Challenges and titles**: progress, the champions still missing and a target title that marks them in champ select.
- Profile tokens, title and background.
- **⌘K** to reach any champion, augment, page or player (`Name#Tag`).

---

## Installation

Requires **macOS 14 or later**.

> The published release (v3.3.0) is older than the six themes. Until a new one is up, build from source.

```bash
git clone https://github.com/dmrgveli/prismatic.git
cd prismatic
swift build -c release
.build/release/MayhemCompanion
```

To package `Prismatic.app` into `/tmp/Prismatic-macOS.dmg`:

```bash
./scripts/package_dmg.sh
```

Notes for a Mac with only the Command Line Tools:
- The packaging script builds against `MacOSX26.5.sdk`. If `swift build` cannot find the SwiftUI macros, set `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk`.
- `swift test` may also need `-Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing`.

A downloaded build is ad-hoc signed: on first launch, right-click the app and choose **Open**.

---

## Security and fair play

- No `mach_vm`, `task_for_pid`, `ptrace`, `DYLD_INSERT` or synthetic input. The game is never read or modified.
- Talks to the local League Client API and Live Client Data API (`127.0.0.1`), Riot's match history servers, OP.GG, the LoL Wiki and CommunityDragon / Data Dragon.
- Champion art is redrawn for the themes on your own Mac.

## Credits and legal

Fonts are under the [SIL Open Font License](Sources/MayhemCompanion/Resources/Skins/Fonts). Code is [MIT](LICENSE) licensed. The screenshots use made-up player names.

Prismatic isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing Riot Games properties. Riot Games, and all associated properties are trademarks or registered trademarks of Riot Games, Inc.

# Gloamgarden

> *"Where the light takes root."*

A premium lane-defense game: cultivate luminous flora to hold back the Gloam in a hand-painted, living storybook garden at dusk. Built in **Godot 4.8** with typed **GDScript**, targeting **Windows / Steam** first.

**Status:** **M2 "Vertical slice" playable build complete (2026-12-18, v0.3.0-m2).** The deterministic simulation implements 8 flora, 7 Gloam creatures (including the Rootbound Stag mini-boss), terrain effects, the Golden Hour → Dusk → Deep Night cycle, chill, Heartwood abilities (Dawnlance, Raincall), and six Hearthgarden gardens (1-1 … 1-6). The game has hand-authored SVG character art, a procedural audio director, a responsive HUD, level select, pause/result flow, and local progress saving. All headless checks pass. **The M2 exit gate is not yet passed** — see [Status & what's next](#status--whats-next).

## Download and play (no install)

Grab the latest Windows build from the **[Releases page](https://github.com/fayzullarakhmatullayev/gloamgarden/releases/latest)**:
download `Gloamgarden-v0.3.0-m2-windows-x64.zip`, unzip it anywhere and double-click `Gloamgarden.exe`.
It is one self-contained executable (game data embedded — no installer, no Godot needed) for
**Windows 10/11 64-bit**. `HOW TO PLAY.txt`, `CREDITS.txt` and the Godot engine's license
(`Godot-License.txt`) are inside the zip.

- This is an early, **unsigned** playtest build (M2 vertical slice, six gardens). If SmartScreen
  warns, choose **More info → Run anyway**.
- To rebuild the zip yourself:
  `powershell -NoProfile -ExecutionPolicy Bypass -File tools\package_release.ps1`
  (needs Godot 4.8 + the 4.8 export templates — the script header has the one-time setup; the
  export preset is `export_presets.cfg`, the bundled text files are in `tools\release\`).

## Start here

| Document | What it covers |
|---|---|
| [`docs/PLAN.md`](docs/PLAN.md) | Master plan: vision, gameplay, art/audio direction, architecture, scope, roadmap, Steam launch plan, risks |
| [`docs/RULES_SPEC.md`](docs/RULES_SPEC.md) | Exact simulation rules and tick contract (**v3 — M2 implemented**) |
| [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) | Visual/audio north star, palette, shape language, style-frame brief, §11 M2 implementation notes |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | Architecture decision records (ADR-0001…0017) |
| [`docs/CREDITS.md`](docs/CREDITS.md) | Third-party asset and license log (currently: no third-party art/audio/fonts) |
| [`CHANGELOG.md`](CHANGELOG.md) | What changed, verified results, known limitations |

## Quick start

Requires **Godot 4.8 stable** (installed at
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe`;
new terminals also have the `godot` / `godot_console` aliases).

```powershell
# Play: title screen -> "Enter Hearthgarden" -> choose a garden -> battle
godot --path .

# Run every headless check (import, 165 tests, sim demo, sim bench, greybox bot, slice bot, battle boot)
powershell -ExecutionPolicy Bypass -File tools\check.ps1

# Individual checks
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tools/sim_demo.gd
godot --headless --path . --script res://tools/sim_bench.gd
godot --headless --path . --script res://tools/greybox_demo.gd
godot --headless --path . --script res://tools/slice_demo.gd

# Visual smoke captures (Movie Maker, writes PNG frames + WAV; needs a display)
# Modes: menu | levels | play | pause | target | dusk | night | boss | stagger | result
# Optional args: [frames] [level_id]   (play and target default to hearthgarden_1_2; others use 1_1 / 1_3)
New-Item -ItemType Directory -Force .godot\capture | Out-Null
godot --path . --fixed-fps 30 --write-movie .godot\capture\shot.png -s tools/battle_capture.gd -- play 240 hearthgarden_1_2

# GPU render baseline (real window, 1920x1080, vsync off, ~10 s)
godot --path . res://src/dev/benchmark.tscn -- --duration=8

# Regenerate the input map in project.godot (only after editing tools/setup_input_map.gd)
godot --headless --path . --script res://tools/setup_input_map.gd
```

> Capture notes: `boss`, `stagger`, `target`, `dusk`, `night`, `result` and `pause` fast-forward the
> sim to the moment of interest. Only `result` normally writes progress to `user://progress.cfg`,
> but any fast-forward mode can reach victory on a level the bot clears (and so record a clear) —
> check the file after captures if you care about your local progress.

## How to play

You are the Lamplighter of Hearthgarden. Gloam creatures march left along five lanes toward the
garden; your flora hold them back. Survive every wave to win. If a lane's Wardstone is already
spent and a creature reaches the garden steps, the battle is lost.

1. **Gather Lumen.** Golden stars fall from the top of the garden and land on the open ground at
   the lower-right corner of their plot, beside any plant (never on top of it). A Lanternbud's own
   star doesn't fall — it fades in right beside the plant. Click a star before its ring runs out
   (10 s) — stars take click priority over planting.
2. **Plant flora on the 5×9 plots.** Pick a card (`1`–`8` or click it), then click a highlighted
   plot. Each card has a Lumen cost and recharges after planting (one copy of each card per battle).
3. **Use the terrain.** Stone and pond cannot be planted; ponds slow ground Gloam; shade halves
   Lanternbud output and heals ground Gloam standing in it; high ground extends ranged reach and
   speeds up projectiles.
4. **Watch the sky.** Every level moves from Golden Hour to **Dusk** and **Deep Night**: sky Lumen
   slows down, Frostfern chills last longer, Heartroot charges faster — and non-boss Gloam move
   faster at Deep Night. The final waves arrive after dark.
5. **Call the Heartwood when the lane turns.**

### Cards (Hearthgarden slice)

| Card | Cost | Recharge | What it does |
|---|---|---|---|
| **Lanternbud** | 50 | 7.5 s | Produces 25 Lumen first at 8 s, then every 14 s (half on shade). Fragile (40 HP). |
| **Thistle Slinger** | 100 | 5 s | 20 damage every 1.4 s down its own lane, ground only, 8-column reach (longer from high ground). Armor reduces each hit. |
| **Bramble Bulwark** | 50 | 7.5 s | 400 HP wall. Stalls a lane; the only flora a Burrower can tunnel under. |
| **Cinderbloom** | 175 | 12 s | Lobbed 45-damage splash every 3 s across three lanes, ignores armor, ground only. |
| **Frostfern** | 125 | 10 s | Pulses every 3 s, chilling ground Gloam in a 3×3 area (slowed to 2/3 speed). Chills longer after Dusk. |
| **Twinbell** | 150 | 8 s | 18 damage every 1.5 s, alternating between its own lane and the nearest adjacent lane. Hits flyers. |
| **Caltrop Creeper** | 75 | 7.5 s | Ground hazard: never blocks. Cuts and chills ground Gloam walking over its cell every 0.5 s. Flyers pass over it. |
| **Heartroot** | 300 | 20 s | Charges 7 s (5 s from Dusk) then sears every Gloam ahead in its lane, flyers included, 120 damage, ignores armor. Waits ready until a target appears. |

**How to beat the flying Gloam Moths (no reading required):** cards that can hit flyers wear a
**golden wing mark** on the card — only **Twinbell** and **Heartroot** have one. When a Gloam Moth
is on the field, those cards pulse gold, the Moth wears the same wing badge with a golden hover
ring beneath it, and the first flyer of a garden pops a one-time "Winged Gloam!" hint that names
the wing-marked cards in your loadout. Ground-only cards (Thistle, Cinderbloom, Frostfern, Caltrop,
Bramble, Lanternbud) cannot touch it; **Dawnlance** also hits flyers.

### The Gloam

| Enemy | Threat / answer |
|---|---|
| **Gloamling** | Basic walker (100 HP). |
| **Skitter** | Fast and fragile (60 HP); punishes thin lanes. |
| **Barkback** | Armored walker (220 HP, armor 5 vs thistles/petals/caltrops) — answer with Cinderbloom, Heartroot or Dawnlance. |
| **Gloam Moth** | Flyer (50 HP): ignores blockers, hazards and ponds, never bites. Only Twinbell, Heartroot and Dawnlance can hit it. |
| **Burrower** | Tunnels once under the first blocker it meets — unless Stone lies directly to that blocker's left. |
| **Bloater** | Splits into two Gloamlings 0.5 s after dying unless it is chilled at death or killed within 1 s of spawning. |
| **The Rootbound Stag** (mini-boss) | 900 HP, armor 8, immune to chill. Winds up, then charges the lane and flattens the first flora it hits for 500 — then staggers, exposing a golden weak point (×1.5 damage, ignores armor). At half HP it enrages: faster charges and Skitter summons. |

### Heartwood abilities

| Ability | Key | Cooldown | Effect |
|---|---|---|---|
| **Dawnlance** | `Q` | 45 s | Choose a lane; 150 damage (ignores armor) to every Gloam in it, flyers included. |
| **Raincall** | `E` | 60 s | Heals every flora for 35% of its max HP and chills every non-boss Gloam for 4 s. |

### The gardens

| Garden | Spot / time | Cards | Abilities | New threats |
|---|---|---|---|---|
| **1-1 First Light** | Meadow · Morning | 5 (no Cinderbloom, Caltrop, Heartroot) | Dawnlance | Gloamling, Skitter, Barkback, Gloam Moth — learn soil, terrain and Dusk |
| **1-2 Root and Bramble** | Terrace · High Noon | 7 (+ Cinderbloom, Caltrop Creeper) | Dawnlance, Raincall | Burrowers and Bloaters join the mix |
| **1-3 The Rootbound Stag** | Grove · Golden Hour | 8 (full loadout) | Dawnlance, Raincall | The Rootbound Stag leads the final wave at Deep Night |
| **1-4 Lilypond Crossing** | Lilypond · Afternoon | 8 (full loadout) | Dawnlance, Raincall | Ponds everywhere; Moths and Burrowers together |
| **1-5 Ember Orchard** | Orchard · Evening | 8 (full loadout) | Dawnlance, Raincall | Stag-free swarm garden — thick waves of every non-boss Gloam |
| **1-6 Heartwood Midnight** | Heartwood · Midnight | 8 (full loadout) | Dawnlance, Raincall | All seven Gloam kinds; the Rootbound Stag leads the final wave |

Beating a garden marks it **Held** and records your best time; the result screen offers
**Next Garden →**. Progress is stored locally at `user://progress.cfg`.

- **Wardstones:** each lane's stone fires **once** when a creature reaches the steps, clearing the
  whole lane. A second arrival in that lane loses the battle.
- **Shovel (`X`):** uproot a flora to free its plot — no refund, the card keeps recharging.
- **Retry / Replay** is instant from the pause or result screen.

## M2 verification snapshot (2026-12-18)

| Check | Result |
|---|---|
| Headless import | Exit 0, no errors |
| Unit tests | **165/165 passed**, 16,543 assertions, 0 failed |
| Sim tick benchmark (80 enemies, 5,000 ticks) | avg 199.3 µs, p99 **262 µs** vs 1,000 µs budget — PASS (run-to-run range roughly 200–210 avg / 260–295 p99) |
| Sim demo (M0 75 s scripted battle, run twice) | Deterministic: hash `7e8d6adb3b676355` (changed from M0 with v3 rules; lane 1 breached at tick 4224) |
| Greybox bot playthrough (`greybox_demo.gd`, M1 level, seed 424242) | **VICTORY** at tick 8075 (134.6 s); 4/4 waves; 28/28 felled; 0 Wardstones; hash `5737741cd5b69934` |
| Slice bot playthrough (`slice_demo.gd`, after the pacing rebalance) | 1-1 **VICTORY** tick 21128 (5:52), hash `a0e8374de2de67d7` · 1-2 **VICTORY** tick 22335 (6:12), hash `a0fa2ca9ee9f7153` · 1-3 **VICTORY** tick 25647 (7:07), hash `d89314be95bded82` · 1-4 **VICTORY** tick 25020 (6:57), hash `f99cec4e80e39cae` · 1-5 **VICTORY** tick 25101 (6:58), hash `e0492a1620697f5e` · 1-6 **VICTORY** tick 26159 (7:16), hash `b8a1b9befaa48a02` |
| Battle scene headless boot (`--quit-after 150`) | Exit 0, no script errors (one engine ObjectDB-leak notice at exit) |
| Main menu / level select headless boot | Exit 0, no script errors |
| Visual smoke captures (Movie Maker, 1280×720, scripted) | Main menu (cartoon cast line), level select (3×2 grid of six gardens with time-of-day chips), 1-1/1-4/1-5/1-6 (six themes: meadow morning, terrace noon, grove golden hour, lilypond afternoon, orchard evening, heartwood midnight), first Gloam Moth (`flyer` mode: Winged Gloam hint, pulsing gold Twinbell card, wing badge + hover ring on the Moth), Lumen stars (`motes` mode: outlined golden sky stars falling from the top of the playfield, the Lanternbud's own star fading/growing in beside the plant, all resting in the lower-right ground nook with hover state), pause, Dawnlance targeting/firing, Dusk, Deep Night, Stag telegraph/charge, stagger weak point, victory overlay — inspected and rendering correctly. Floating numbers render top-most on dark ink pills (`-150` Dawnlance and `-20` hit captures inspected) |

## Controls (current input map)

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Select / deselect flora card 1–8 | `1`–`8` | — |
| Plant / collect Lumen / target lane / press buttons | Left click | — |
| Heartwood abilities | `Q`, `E` (`R` bound for a future third ability) | — |
| Shovel tool | `X` | — |
| Toggle game speed (1x → 1.5x → 2x) | `Tab` | — |
| Cancel placement / tool | Right mouse button | `B` |
| Pause / resume | `Esc` | `Start` |
| Performance overlay (dev) | `F3` | — |

Full gamepad mapping, remapping UI and a settings screen are **not yet implemented**.

## What exists now

```text
project.godot              Godot 4.8 project (Forward+, 2D HDR, 1920x1080, Settings + Sfx autoloads, input map)
export_presets.cfg         "Windows Desktop" export preset (single x86_64 exe with embedded PCK; tests/ and tools/ excluded)
icon.svg                   Emblem placeholder
src/
  core/
    sim/                   Deterministic sim (RULES_SPEC v3): BattleSim, SimRng, SimGrid, flora/enemy/projectile/drop/wardstone, events, hash
    settings/              SettingsStore (validated ConfigFile persistence)
    settings.gd            Settings autoload (load, auto-save, audio bus application)
  content/                 FloraDef, EnemyDef, M1Catalog (legacy greybox), M2Catalog (8 flora, 7 enemies, 2 abilities, 6 gardens)
  assets/art/              15 hand-authored SVG character sprites (flora_*.svg, enemy_*.svg)
  battle/                  battle.tscn + battle.gd (controller), battle_view.gd, battle_hud.gd, card_button.gd, art_library.gd,
                           placeholder_art.gd, battle_layout.gd, battle_launch.gd
  audio/                   sfx_director.gd (Sfx autoload, procedural PCM synth), audio.gd (null-safe static bridge)
  meta/                    progress_store.gd (cleared / best time per level)
  ui/                      main_menu.tscn/.gd (title + cast row), level_select.tscn/.gd (3x2 grid of six garden cards)
  dev/                     benchmark.tscn (render baseline), greybox_bot.gd, slice_bot.gd
  vfx/shaders/             menu_background.gdshader, bench_orb.gdshader
  platform/                (empty placeholder)
tests/
  run_tests.gd             Auto-discovering headless test runner
  framework/test_case.gd   Zero-dependency assertions
  unit/                    22 suites: rng, grid, movement, wardstones, lumen, flora cards, production, thistle combat, cinderbloom,
                           waves/win, M1 content, M0 + M1 determinism (2 files), battle layout, settings, project config,
                           M2 content, M2 terrain, M2 flora, M2 enemies, M2 dusk/abilities, M2 integration
tools/
  check.ps1                One-command local quality gate (7 steps)
  sim_demo.gd              M0 scripted headless battle + determinism self-check
  sim_bench.gd             Sim tick-time benchmark (budget: p99 <= 1,000 us)
  greybox_demo.gd          Headless bot playthrough of the M1 greybox level (exit 0 on victory)
  slice_demo.gd            Headless SliceBot playthrough of Hearthgarden 1-1 … 1-6 (exit 0 on victory)
  battle_capture.gd        Scripted / fast-forwarded Movie Maker captures of menus and battle moments
  setup_input_map.gd       Regenerates [input] actions in project.godot
  package_release.ps1      Exports the Windows preset and zips the playable build into dist\ (see "Download and play")
  release/                 Text files bundled in the download: HOW TO PLAY.txt, CREDITS.txt, Godot-License.txt
docs/                      PLAN, RULES_SPEC (v3), ART_BIBLE (v0.2), DECISIONS (ADR-0001…0019), CREDITS
.github/workflows/ci.yml   Headless CI on Windows (import, 165 tests, sim demo/bench, greybox + slice bots)
```

## Status & what's next

**Done in M2 (technical build):** the full slice loop — title → garden select → six gardens →
victory result with best time and Next Garden — on the v3 deterministic sim, with illustrated
sprites, procedural audio, HUD, pause, progress saving, slice bot proofs, and 165 passing tests.
A playable Windows x64 build is exported and published as a GitHub Release zip (see
[Download and play](#download-and-play-no-install)).

**Not done yet / open:**
- **The M2 gate (`PLAN.md` §6.1) is open:** no human or external playtests yet (fun, first-time
  clarity, "looks beautiful" blind comparison); the battle scene has not been fps-benchmarked on
  the Intel UHD 770 (only the synthetic M0 benchmark exists).
- **Final art and audio:** the current sprites are in-house vector art and the audio is
  procedurally synthesised; licensed fonts, commissioned art and a composed adaptive score are
  still the recommended investment (see `PLAN.md` §9 item 1).
- **Shipping plumbing:** the Windows export is unsigned and needs a run on a machine that has
  never had Godot installed; still missing are the settings screen, display settings application
  (windowed/fullscreen), rebind UI, full gamepad mapping, a macOS/Linux export, and the Steam stub.
- Git: `main` is pushed on GitHub and CI runs from `.github/workflows/ci.yml`.
- **Planned next slice pass (owner direction, 2026-12-18 — docs only, not yet built):** a
  pre-battle briefing screen where the player fills **6 empty loadout slots** from the unlocked
  roster and sees the **enemies that can appear in that garden**; campaign levels ordered along a
  logical **day → dusk → night** ladder; a wider flora/Gloam roster across toughness and damage
  classes. Details: `docs/PLAN.md` §2.6, §2.9–2.10 and ADR-0021.

## Roadmap in one line

**M0 Pre-production — done** → **M1 Core prototype "First Bloom" — greybox done** → **M2 Vertical slice — technical build done, exit gate open** → M3 Production (12–25) → M4 Beta & polish (26–31) → M5 Steam launch (32–34) → post-launch.

Open decisions waiting on you are listed in [`docs/PLAN.md`](docs/PLAN.md) §9 (art/audio sourcing, time commitment, budget, price, launch languages).

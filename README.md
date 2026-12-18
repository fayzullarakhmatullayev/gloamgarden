# Gloamgarden

> *"Where the light takes root."*

A premium lane-defense game: cultivate luminous flora to hold back the Gloam in a hand-painted, living storybook garden at dusk. Built in **Godot 4.8** with typed **GDScript**, targeting **Windows + Linux / Steam** first.

**Status:** **M2 "Vertical slice" playable build complete (2026-12-18, v0.3.1-m2 — Windows x64 and Linux x64) including the round-4 and round-5 slice passes.** The deterministic simulation implements 8 flora, **9 Gloam creatures** (including the Rootbound Stag mini-boss, the Fortified **Cairnback** and the Spitter **Sporecap**), terrain effects, the Golden Hour → Dusk → Deep Night cycle, chill, Heartwood abilities (Dawnlance, Raincall), and six Hearthgarden gardens (1-1 … 1-6) ordered along a **day → night ladder**. Before each fight the **pre-battle briefing** gives you **6 empty loadout slots** to fill from the garden's selection and previews every Gloam kind that can appear in that garden; the battle's card bar is those six cards (`1`–`6`). The game has hand-authored SVG character art, a procedural audio director, a responsive HUD, level select, pause/result flow, and local progress saving. All headless checks pass. **The M2 exit gate is not yet passed** — see [Status & what's next](#status--whats-next).

## Download and play (no install)

Grab the latest build from the **[Releases page](https://github.com/fayzullarakhmatullayev/gloamgarden/releases/latest)**.
The same game is published for two platforms, each as one self-contained executable (game data
embedded — no installer, no Godot needed):

- **Windows 10/11, 64-bit** — `Gloamgarden-v0.3.1-m2-windows-x64.zip`: unzip it anywhere and
  double-click `Gloamgarden.exe`.
- **Linux, x86_64** — `Gloamgarden-v0.3.1-m2-linux-x64.tar.gz`:
  `tar -xzf Gloamgarden-v0.3.1-m2-linux-x64.tar.gz` then run
  `./Gloamgarden-v0.3.1-m2-linux-x64/Gloamgarden.x86_64`. Needs a Vulkan graphics driver
  (Godot's Forward+ renderer; Intel/AMD Mesa or NVIDIA). The binary is stored executable
  (mode 755) in the archive.

`HOW TO PLAY.txt`, `CREDITS.txt` and the Godot engine's license (`Godot-License.txt`) are inside
both archives.

- This is an early, **unsigned** playtest build (M2 vertical slice, six gardens). If Windows
  SmartScreen warns, choose **More info → Run anyway**. The Linux binary is not signed either
  (your desktop may ask you to trust it).
- The older `v0.3.0-m2` release (Windows only, 7 Gloam, no briefing) is still on the Releases
  page for history; `v0.3.1-m2` supersedes it.
- **Linux has no OS-specific game code** — the project is pure GDScript with no native
  extensions, and `export_presets.cfg` carries a `Linux` (x86_64) preset next to
  `Windows Desktop`. The `v0.3.1-m2` Linux build was verified under WSL2 Ubuntu (headless boot,
  exit 0, no script errors), not yet on a physical Linux desktop with a GPU.
- To rebuild the archives yourself:
  `powershell -NoProfile -ExecutionPolicy Bypass -File tools\package_release.ps1`
  builds both (`-Platform windows` or `-Platform linux` builds just one). It needs Godot 4.8 +
  the 4.8 export templates (`windows_release_x86_64.exe` and `linux_release.x86_64`; the script
  header has the one-time setup) and, for the Linux archive, the GNU tar that ships with Git for
  Windows (so the executable bit is preserved). The presets are in `export_presets.cfg`, the
  bundled text files in `tools\release\`.

## Start here

| Document | What it covers |
|---|---|
| [`docs/PLAN.md`](docs/PLAN.md) | Master plan: vision, gameplay, art/audio direction, architecture, scope, roadmap, Steam launch plan, risks |
| [`docs/RULES_SPEC.md`](docs/RULES_SPEC.md) | Exact simulation rules and tick contract (**v3 — M2 implemented**) |
| [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) | Visual/audio north star, palette, shape language, style-frame brief, §11 M2 implementation notes |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | Architecture decision records (ADR-0001…0024) |
| [`docs/CREDITS.md`](docs/CREDITS.md) | Third-party asset and license log (currently: no third-party art/audio/fonts) |
| [`CHANGELOG.md`](CHANGELOG.md) | What changed, verified results, known limitations |

## Quick start

Requires **Godot 4.8 stable** (installed at
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe`;
new terminals also have the `godot` / `godot_console` aliases).

```powershell
# Play: title screen -> "Enter Hearthgarden" -> choose a garden -> briefing (fill 6 slots) -> battle
godot --path .

# Run every headless check (import, 176 tests, sim demo, sim bench, greybox bot, slice bot, battle + UI boots)
powershell -ExecutionPolicy Bypass -File tools\check.ps1

# Individual checks
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tools/sim_demo.gd
godot --headless --path . --script res://tools/sim_bench.gd
godot --headless --path . --script res://tools/greybox_demo.gd
godot --headless --path . --script res://tools/slice_demo.gd

# Visual smoke captures (Movie Maker, writes PNG frames + WAV; needs a display)
# Modes: menu | levels | briefing | briefing_partial | briefing_filled | play | pause | target | dusk | night | boss | stagger | flyer | cairn | sporecap | motes | result
# Optional args: [frames] [level_id]   (play and target default to hearthgarden_1_2; briefing* to 1_3; sporecap to 1_5; others use 1_1 / 1_3 / 1_5)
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

0. **Brief yourself.** Each garden opens on the **pre-battle briefing**: six **empty loadout
   slots** on the left, the garden's unlocked selection below them, and a **POSSIBLE GLOAM** panel
   on the right listing every Gloam kind that can appear in that garden's waves — portrait, threat
   badges (Ground / Air / Armored / Fortified / Burrower / Splitter / Spitter / Boss) and a one-line answer
   cue. Click a flora in the selection to drop it into the next empty slot; click a filled slot
   (or a chosen flora again) to take it out. **Recommended** (`R`) fills the six with the garden's
   suggested loadout. **Start Battle** (`Enter`) unlocks only when all six slots hold distinct
   flora from the selection (`Esc` goes back to the gardens). Those six cards become your card bar
   for the whole battle, on hotkeys `1`–`6`.
1. **Gather Lumen.** Golden stars fall from the top of the garden and land on the open ground at
   the lower-right corner of their plot, beside any plant (never on top of it). A Lanternbud's own
   star doesn't fall — it fades in right beside the plant. Click a star before its ring runs out
   (10 s) — stars take click priority over planting.
2. **Plant flora on the 5×9 plots.** Pick a card (`1`–`6` or click it), then click a highlighted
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
| **Sporecap** *(Spitter)* | Slow, rubbery-capped mushroom (200 HP, speed 3, unarmored). Walks in from the mist road, stops **2.2 plots out of melee reach** and spits a 16-damage spore glob every second at the front-most non-hazard flora in its lane — it never bites and ignores Caltrop Creepers as targets (thorns still cut and chill it). Answer: put a **Bramble Bulwark** in front so it soaks the globs, out-range it with **Thistle Slinger**, **Twinbell**, **Cinderbloom** or **Heartroot**, or let a Caltrop Creeper under its feet wear it down. Appears in 1-4, 1-5 and 1-6 (waves 5–8). |
| **Cairnback** *(Fortified)* | Slow stone-cairn walker (360 HP, armor 7, speed 2, 12 damage per bite). Flat armor 7 turns a Thistle hit of 20 into 13 and a Twinbell petal of 18 into 11 — answer with armor-ignoring **Cinderbloom**, **Heartroot** or **Dawnlance**. Appears in 1-5 and 1-6 (waves 5–8). |
| **The Rootbound Stag** (mini-boss) | 900 HP, armor 8, immune to chill. Winds up, then charges the lane and flattens the first flora it hits for 500 — then staggers, exposing a golden weak point (×1.5 damage, ignores armor). At half HP it enrages: faster charges and Skitter summons. |

### Heartwood abilities

| Ability | Key | Cooldown | Effect |
|---|---|---|---|
| **Dawnlance** | `Q` | 45 s | Choose a lane; 150 damage (ignores armor) to every Gloam in it, flyers included. |
| **Raincall** | `E` | 60 s | Heals every flora for 35% of its max HP and chills every non-boss Gloam for 4 s. |

### The gardens

The six gardens step forward through the day: **Morning → High Noon → Afternoon → Golden Hour →
Evening → Midnight**.

| Garden | Spot / time | Selection (pick 6) | Abilities | Gloam in this garden |
|---|---|---|---|---|
| **1-1 First Light** | Meadow · Morning | 6 — Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom, Frostfern, Twinbell | Dawnlance | Gloamling, Skitter, Barkback, Gloam Moth — learn soil, terrain and Dusk |
| **1-2 Root and Bramble** | Terrace · High Noon | 7 — the six above + Caltrop Creeper | Dawnlance, Raincall | + Burrowers and Bloaters join the mix |
| **1-3 The Rootbound Stag** | Grove · Afternoon | 8 — full roster (recommended: Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom, Twinbell, Heartroot) | Dawnlance, Raincall | The six above + The Rootbound Stag, leading the final wave at Deep Night |
| **1-4 Lilypond Crossing** | Lilypond · Golden Hour | 8 — full roster | Dawnlance, Raincall | Gloamling, Skitter, Barkback, Gloam Moth, Burrower, Bloater + **Sporecaps** in waves 5–8 — ponds everywhere, Moths and Burrowers together (no Stag, no Cairnback) |
| **1-5 Ember Orchard** | Orchard · Evening | 8 — full roster | Dawnlance, Raincall | Stag-free swarm garden of the six non-boss kinds + **Sporecaps** and **Cairnbacks** in waves 5–8 |
| **1-6 Heartwood Midnight** | Heartwood · Midnight | 8 — full roster | Dawnlance, Raincall | All nine Gloam kinds; Sporecaps and Cairnbacks in waves 5–8 and the Rootbound Stag leading the final wave |

Beating a garden marks it **Held** and records your best time; the result screen offers
**Next Garden →** (which opens the next garden's briefing). **Retry** keeps the six you chose.
Progress is stored locally at `user://progress.cfg`.

- **Wardstones:** each lane's stone fires **once** when a creature reaches the steps, clearing the
  whole lane. A second arrival in that lane loses the battle.
- **Shovel (`X`):** uproot a flora to free its plot — no refund, the card keeps recharging.
- **Retry / Replay** is instant from the pause or result screen.

## M2 verification snapshot (2026-12-18, after the round-5 Sporecap pass)

| Check | Result |
|---|---|
| Headless import | Exit 0, no errors |
| Unit tests | **176/176 passed**, 17,830 assertions, 0 failed (includes the round-5 Sporecap spitter tests) |
| Sim tick benchmark (80 enemies, 5,000 ticks) | avg 199.3 µs, p99 **262 µs** vs 1,000 µs budget — PASS (run-to-run range roughly 200–210 avg / 260–295 p99) |
| Sim demo (M0 75 s scripted battle, run twice) | Deterministic: hash `7e8d6adb3b676355` (changed from M0 with v3 rules; lane 1 breached at tick 4224) |
| Greybox bot playthrough (`greybox_demo.gd`, M1 level, seed 424242) | **VICTORY** at tick 8075 (134.6 s); 4/4 waves; 28/28 felled; 0 Wardstones; hash `5737741cd5b69934` |
| Slice bot playthrough (`slice_demo.gd`, round-5 slice pass — each garden with its recommended six) | 1-1 **VICTORY** tick 21128 (5:52), kills 65, hash `16630b2e6028e452` · 1-2 **VICTORY** tick 22335 (6:12), kills 84, hash `edc929020c5230fa` · 1-3 **VICTORY** tick 25628 (7:07), kills 104, lost 1, hash `af97749ecc55b32a` · 1-4 **VICTORY** tick 25020 (6:57), kills 134 (incl. 19 Sporecaps), hash `4ee44542c00ce362` · 1-5 **VICTORY** tick 26100 (7:15), kills 147 (incl. Sporecaps + Cairnbacks), lost 2 to spore globs, hash `0f6579f2eb23b0e6` · 1-6 **VICTORY** tick 26619 (7:23), kills 146, lost 1 (Stag stampede), hash `98a7e57164fafcd3` |
| Battle scene headless boot (`--quit-after 150`) | Exit 0, no script errors (one engine ObjectDB-leak notice at exit) |
| Briefing / level select / main menu headless boot (`--quit-after 40`) | Exit 0, no script errors (part of `tools/check.ps1`) |
| Visual smoke captures (Movie Maker, 1280×720, scripted) | Main menu (cartoon cast line: 8 flora + 9 Gloam incl. Sporecap and Cairnback; blurb "Eight flora. Nine Gloam creatures."), level select (3×2 grid with time-of-day chips, "CHOOSE 6 FROM 6/7/8" pools, wave-derived Gloam portraits, "Choose Loadout →"), **pre-battle briefing** — empty 1-1 / 1-3 / 1-6 (six empty slots, selection grid, "POSSIBLE GLOAM" with 9 rows in the 64 px tight layout on 1-6; Sporecap row with Ground + Spitter chips and a 2-line cue), partial picks on 1-4 (4 of 6 filled, chosen cards gold, unchosen "+ Add to loadout"), Recommended-filled 1-3 (all six filled, Start Battle gold/ready) — 1-3 Afternoon (bright blue-sky grove) and 1-4 Golden Hour (warm amber ponds) battles with the 6-card bar on `1`–`6`, 1-5 `cairn` mode (Cairnback stone walker entering the lawn), 1-5 `sporecap` mode (Sporecap at standoff in lane 1 with its lime spore glob, droplet trail and `-16` popup on the Bramble Bulwark it hits), first Gloam Moth (`flyer` mode), Lumen stars (`motes` mode), pause, Dawnlance targeting/firing, Dusk, Deep Night, Stag telegraph/charge, stagger weak point, victory overlay — inspected and rendering correctly. Floating numbers render top-most on dark ink pills (`-150` Dawnlance and `-20` hit captures inspected) |

## Controls (current input map)

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Briefing: add a flora to the next empty slot | Click a flora in the selection | — |
| Briefing: remove a flora | Click a filled slot or a chosen flora | — |
| Briefing: Recommended auto-fill / Start Battle / back | `R` / `Enter` / `Esc` | — |
| Select / deselect flora card 1–6 | `1`–`6` | — |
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
export_presets.cfg         "Windows Desktop" and "Linux" (x86_64) export presets (single exe with embedded PCK; tests/ and tools/ excluded)
icon.svg                   Emblem placeholder
src/
  core/
    sim/                   Deterministic sim (RULES_SPEC v3): BattleSim, SimRng, SimGrid, flora/enemy/projectile/drop/wardstone, events, hash
    settings/              SettingsStore (validated ConfigFile persistence)
    settings.gd            Settings autoload (load, auto-save, audio bus application)
  content/                 FloraDef, EnemyDef (incl. toughness/damage taxonomy + answer cues), M1Catalog (legacy greybox),
                           M2Catalog (8 flora, 9 enemies, 2 abilities, 6 gardens with card_pool + recommended six, loadout validation)
  assets/art/              17 hand-authored SVG character sprites (8 flora_*.svg, 9 enemy_*.svg incl. enemy_sporecap.svg, enemy_cairnback.svg)
  battle/                  battle.tscn + battle.gd (controller), battle_view.gd, battle_hud.gd, card_button.gd, art_library.gd,
                           placeholder_art.gd, battle_layout.gd, battle_launch.gd
  audio/                   sfx_director.gd (Sfx autoload, procedural PCM synth), audio.gd (null-safe static bridge)
  meta/                    progress_store.gd (cleared / best time per level)
  ui/                      main_menu.tscn/.gd (title + cast row), level_select.tscn/.gd (3x2 grid of six garden cards),
                           briefing.tscn/.gd (pre-battle: 6 loadout slots + selection + Possible Gloam preview)
  dev/                     benchmark.tscn (render baseline), greybox_bot.gd, slice_bot.gd
  vfx/shaders/             menu_background.gdshader, bench_orb.gdshader
  platform/                (empty placeholder)
tests/
  run_tests.gd             Auto-discovering headless test runner
  framework/test_case.gd   Zero-dependency assertions
  unit/                    23 suites: rng, grid, movement, wardstones, lumen, flora cards, production, thistle combat, cinderbloom,
                           waves/win, M1 content, M0 + M1 determinism (2 files), battle layout, settings, project config,
                           M2 content, M2 terrain, M2 flora, M2 enemies, M2 dusk/abilities, M2 integration, briefing/loadout
tools/
  check.ps1                One-command local quality gate (8 steps: import, tests, sim demo, bench, greybox, slice, battle boot, UI boots)
  sim_demo.gd              M0 scripted headless battle + determinism self-check
  sim_bench.gd             Sim tick-time benchmark (budget: p99 <= 1,000 us)
  greybox_demo.gd          Headless bot playthrough of the M1 greybox level (exit 0 on victory)
  slice_demo.gd            Headless SliceBot playthrough of Hearthgarden 1-1 … 1-6 (exit 0 on victory)
  battle_capture.gd        Scripted / fast-forwarded Movie Maker captures of menus and battle moments
  setup_input_map.gd       Regenerates [input] actions in project.godot
  package_release.ps1      Exports the Windows and/or Linux preset and packages dist\ archives (see "Download and play")
  release/                 Text files bundled in the download: HOW TO PLAY.txt, CREDITS.txt, Godot-License.txt
docs/                      PLAN, RULES_SPEC (v3), ART_BIBLE (v0.2), DECISIONS (ADR-0001…0024), CREDITS
.github/workflows/ci.yml   Headless CI on Windows (import, 176 tests, sim demo/bench, greybox + slice bots)
```

## Status & what's next

**Done in M2 (technical build):** the full slice loop — title → garden select → **briefing**
(fill 6 empty loadout slots from the garden's selection, review the Possible Gloam) → six gardens
→ victory result with best time and Next Garden — on the v3 deterministic sim, with illustrated
sprites, procedural audio, HUD, pause, progress saving, slice bot proofs, and 176 passing tests.
A playable Windows x64 build is exported and published as a GitHub Release zip (see
[Download and play](#download-and-play-no-install)).

**Round-4 slice pass (built 2026-12-18, shipped in v0.3.1-m2):**
- **Pre-battle briefing** (`src/ui/briefing.*`): six empty slots, selection pool per garden
  (`card_pool`: 6 / 7 / 8 flora), "Recommended" auto-fill (`R`), Start Battle only when all six
  slots are filled; the chosen six become the battle card bar on `1`–`6` and are hashed by the
  sim. Next Garden returns to the briefing; Retry keeps your six.
- **Enemy preview** generated from each garden's wave data: portrait, threat badges (Ground / Air
  / Armored / Fortified / Burrower / Splitter / Spitter / Boss) and a one-line answer cue per Gloam kind.
- **Day → night ladder:** 1-3 is now Afternoon (bright grove), 1-4 Golden Hour (amber ponds).
- **Roster variety begun:** `EnemyDef` toughness/damage/movement taxonomy; new Fortified enemy
  **Cairnback** (360 HP, armor 7) in 1-5 and 1-6 with its own cartoon sprite.
- Re-pinned SliceBot baselines for the recommended six (all six gardens still won). Details:
  `docs/PLAN.md` §6.0, `docs/DECISIONS.md` ADR-0022, `CHANGELOG.md` [Unreleased].

**Round-5 slice pass (built 2026-12-18, shipped in v0.3.1-m2):**
- **Spitter class:** new `spitter` behaviour in `battle_sim.gd` (additive; `SIM_VERSION` stays 3,
  1-1 … 1-3 baselines unchanged) — a ground Gloam that walks in from the mist road, stops 2.2
  plots out of melee reach and spits at the front-most non-hazard flora in its lane; never bites;
  hazards are ignored as targets but still damage and chill it. New `enemy_spat` event and
  `flora_died` reason `"spat"`; new `enemy_spit` procedural sound.
- **Sporecap** — first **Spitter** Gloam (`&"sporecap"`, Tough × Spit × Ground): 200 HP, speed 3,
  16 damage every second, armor 0, range 2200; 19 / 20 / 20 spawns in waves 5–8 of 1-4 / 1-5 /
  1-6 (paired behind a same-lane shield); 17th cartoon sprite `enemy_sporecap.svg`; title cast row
  now shows 9 Gloam; briefing adds the **Spitter** chip and a 64 px tight row layout for 1-6's
  nine enemy rows; new `sporecap` capture mode (1-5).
- Re-pinned SliceBot baselines for 1-4 / 1-5 / 1-6 (all six gardens still won; 176 tests).
  Details: `docs/PLAN.md` §6.0, `docs/DECISIONS.md` ADR-0023, `CHANGELOG.md`.

**Linux build + v0.3.1-m2 release (2026-12-18):**
- New **`Linux` (x86_64)** export preset in `export_presets.cfg` (same embedded-PCK single
  executable, same `tests/*,tools/*` exclusions as Windows). No game code needed changing: the
  project is pure GDScript with no native extensions or Windows-only paths.
- `tools/package_release.ps1` now builds **both** platforms by default (`-Platform all`):
  `dist\Gloamgarden-v<version>-windows-x64.zip` and
  `dist\Gloamgarden-v<version>-linux-x64.tar.gz` (one top-level folder; the binary stored mode
  755 so it is executable after extraction).
- Version bumped to **`0.3.1-m2`**; GitHub Release **`v0.3.1-m2`** carries both archives built
  from the same commit (the `v0.3.0-m2` release is left untouched).
- `HOW TO PLAY.txt` has Linux run instructions and the Linux save path. Details:
  `docs/DECISIONS.md` ADR-0024, `CHANGELOG.md` [0.3.1-m2].

**Not done yet / open:**
- **The M2 gate (`PLAN.md` §6.1) is open:** no human or external playtests yet (fun, first-time
  clarity, "looks beautiful" blind comparison); the battle scene has not been fps-benchmarked on
  the Intel UHD 770 (only the synthetic M0 benchmark exists).
- **Final art and audio:** the current sprites are in-house vector art and the audio is
  procedurally synthesised; licensed fonts, commissioned art and a composed adaptive score are
  still the recommended investment (see `PLAN.md` §9 item 1).
- **Shipping plumbing:** the exports are unsigned and need a run on a real machine that has never
  had Godot installed (the Linux build has only been booted headless under WSL2 so far, not on a
  Linux desktop with a GPU); still missing are the settings screen, display settings application
  (windowed/fullscreen), rebind UI, full gamepad mapping, a macOS export, and the Steam stub.
- Git: `main` is pushed on GitHub and CI runs from `.github/workflows/ci.yml`.
- **Still open from the round-4 direction:** more roster entries across the §2.6 toughness ×
  damage matrix (a Disruptor Gloam, more flora delivery types) and a human playtest of the new
  briefing flow. Details: `docs/PLAN.md` §2.6, §2.9–2.10, §10 items 6–7 and ADR-0022/0023.

## Roadmap in one line

**M0 Pre-production — done** → **M1 Core prototype "First Bloom" — greybox done** → **M2 Vertical slice — technical build done, exit gate open** → M3 Production (12–25) → M4 Beta & polish (26–31) → M5 Steam launch (32–34) → post-launch.

Open decisions waiting on you are listed in [`docs/PLAN.md`](docs/PLAN.md) §9 (art/audio sourcing, time commitment, budget, price, launch languages).

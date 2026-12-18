# Changelog

All notable changes to Gloamgarden are documented here. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions use SemVer.

## [0.3.1-m2] — Playtest build, Windows x64 + Linux x64 — 2026-12-18

First public build with the round-4 and round-5 slice passes, and the first with a **Linux** download.
Published as GitHub Release **`v0.3.1-m2`** with two archives built from the same commit:
`Gloamgarden-v0.3.1-m2-windows-x64.zip` and `Gloamgarden-v0.3.1-m2-linux-x64.tar.gz`. The earlier
`v0.3.0-m2` release (Windows only, M2 base build) is left untouched.

### Added — Linux export (2026-12-18)

- **`Linux` (x86_64) export preset** in `export_presets.cfg`: the same single self-contained
  executable with the PCK embedded (`build/linux/Gloamgarden.x86_64`) and the same
  `tests/*,tools/*` exclusions as `Windows Desktop`. No game code changed — the project is pure
  GDScript with no native extensions, Windows-only paths or platform branches.
- **`tools/package_release.ps1` now packages both platforms** (`-Platform all` is the default;
  `windows` or `linux` builds one):
  - `dist\Gloamgarden-v<version>-windows-x64.zip` — unchanged layout (flat: `Gloamgarden.exe` + docs);
  - `dist\Gloamgarden-v<version>-linux-x64.tar.gz` — one top-level folder
    `Gloamgarden-v<version>-linux-x64/` holding `Gloamgarden.x86_64` (stored **mode 755**, owned by
    root, so it runs straight after extraction), `HOW TO PLAY.txt`, `CREDITS.txt` and
    `Godot-License.txt`. Built with the GNU tar that ships with Git for Windows
    (`--force-local --mode=755`), so no Linux machine or WSL is needed to make the archive;
    Windows' system bsdtar was rejected because it stores `-rw-rw-rw-` and loses the executable bit.
  - Each platform's export template (`windows_release_x86_64.exe`, `linux_release.x86_64`) is
    checked only when that platform is requested.
- **`tools/release/HOW TO PLAY.txt`** covers both systems: Linux extraction/run steps
  (`tar -xzf …` then `./Gloamgarden-v0.3.1-m2-linux-x64/Gloamgarden.x86_64`, `chmod +x` fallback),
  the Vulkan driver requirement for Forward+ on Linux, and the Linux save path
  (`~/.local/share/godot/app_userdata/Gloamgarden/progress.cfg`).
- **Version:** `project.godot` `config/version` and the Windows resource fields are now
  `0.3.1-m2` / `0.3.1.0` (`test_project_config.gd` updated). Docs: `README.md` download/build
  sections, `PLAN.md` §6.0/§9, `DECISIONS.md` ADR-0024.
- **Verification:** the exported Linux binary was copied into WSL2 Ubuntu and booted headless
  (main menu scene loads, exit 0, no script errors); the archive was extracted in Linux with
  `tar -xzf` and the executable bit confirmed. Not yet run on a physical Linux desktop with a GPU
  (no Vulkan window has been opened on Linux yet). The Windows archive was rebuilt from the same
  commit and re-verified from an empty folder.

### Added — round-5 slice pass (2026-12-18): Spitter class, Sporecap

- **New `spitter` behaviour** in `src/core/sim/battle_sim.gd` (`_update_spitter`,
  `_spitter_target`, `_enemy_spit`) — the first Gloam that attacks flora at range. Additive
  change: `SIM_VERSION` stays 3, no existing level, definition, RNG draw or hash field changed,
  and the 1-1 … 1-3 baselines are identical to the round-4 pass. A spitter must be on the lawn
  (`pos_x < 9000`); it targets the **rightmost live non-hazard flora in its lane at or ahead of
  it** with `enemy.pos_x - plant.pos_x <= attack_range`; with no target it walks as normal, with
  a target in range it stops and spits every `attack_interval_ticks`. It **never bites**, never
  targets ground hazards (a Caltrop Creeper is ignored as a target but still cuts and chills it
  underfoot), and a plant killed by a glob is recorded in `flora_lost_count` with
  `flora_died.reason = "spat"` (and `enemy_id`). The spit resolves **instantly** in the sim
  (`flora_hit`, then the new `enemy_spat` event with `enemy_id, kind, lane, x, flora_id,
  target_kind, column, target_x, damage, hp`); the glob arc is presentation only.
- **Sporecap** — the first **Spitter**-class Gloam (`&"sporecap"`, **Tough × Spit × Ground**):
  200 HP, speed 3, 16 damage every 60 ticks, armor 0, `attack_range = 2200` (2.2 plots). Badges
  `["Ground", "Spitter"]`; answer cue "Stops out of reach and spits at your front flora — wall
  up; out-range it with shooters. Caltrops cut it too." Added to waves 5–8 of **1-4** (19
  spawns), **1-5** (20) and **1-6** (20), each Sporecap spawning 120–180 ticks after a same-lane
  Gloamling / Burrower / Bloater so a shield walks ahead. 1-1 … 1-3 have no Sporecaps.
- **`EnemyDef`:** `@export var attack_range: int = 0`; `damage_class()` returns `&"spit"` for
  `spitter`; `threat_badges()` appends `"Spitter"`; `default_answer_cue()` covers `spitter`.
- **Presentation:** new cartoon sprite `src/assets/art/enemy_sporecap.svg` (17th SVG,
  `ENEMY_HEIGHT[&"sporecap"] = 110`); title cast row now shows all 8 flora and **9 Gloam** and
  its copy reads "Eight flora. Nine Gloam creatures. Six hand-tended gardens — morning meadows to
  midnight Heartwood." `BattleView` draws the arcing lime spore glob with a droplet trail, glow,
  outline and splat ring, rears the Sporecap back on the throw, floats "Slimed!" on a spat-down
  plant, and the `Sfx` director gains the `enemy_spit` cue (47 effects now).
- **Briefing:** `EnemyRow` gains a lime **Spitter** chip colour and a 64 px tight layout (used
  when a garden previews 9 kinds) so 1-6's nine rows fit; the Sporecap row shows the Ground +
  Spitter chips and a 2-line cue.
- **Capture tool:** new `sporecap` mode in `tools/battle_capture.gd` (defaults to 1-5;
  `_fast_forward(..., keep_last_events = true)` keeps the final tick's events so the view plays
  the spit that stopped the fast-forward).

### Changed — round-5 slice pass

- **SliceBot baselines re-pinned** for the three gardens with Sporecaps (all VICTORY, recommended
  six): 1-4 tick 25020, kills 134, lost 0, hash `4ee44542c00ce362`; 1-5 tick 26100, kills 147,
  lost 2 (both flora slimed, `lost_reason` spat), hash `0f6579f2eb23b0e6`; 1-6 tick 26619, kills
  146, lost 1 (Stag stampede), hash `98a7e57164fafcd3`. 1-1 (`16630b2e6028e452`), 1-2
  (`edc929020c5230fa`), 1-3 (`af97749ecc55b32a`), M1 greybox (`5737741cd5b69934`) and M0 demo
  (`7e8d6adb3b676355`) unchanged.
- **Tests:** **176 tests / 17,830 assertions** (was 173 / 17,470). `test_m2_enemies.gd` gains a
  Sporecap section (standoff at 2200 and target choice, inclusive range boundary, 60-tick glob
  cadence, wall kill with `"spat"` and retarget to the next flora, no spitting from the mist road
  and never biting the edge wall, Caltrop ignored as a target while still thorn-damaging and
  chilling it); `test_m2_content.gd` updated for 9 enemies, Sporecap presence/absence and
  `enemy_spat` per level, and the new baselines; `test_briefing_loadout.gd` updated for 9 kinds
  and the Spitter taxonomy; `test_m2_integration.gd` expects `enemy_spit`.
- Docs updated: `PLAN.md` §2.5–2.6, §6.0, §9, §10 item 7; `DECISIONS.md` ADR-0023;
  `RULES_SPEC.md` header addendum, §4 phase 9, new §5.11, §10.2, §10.4, §11, §12; `ART_BIBLE.md`
  §11.1; `CREDITS.md`; `README.md`; `tools/release/HOW TO PLAY.txt`.
- **Not changed:** `SIM_VERSION` (still 3), `M1Catalog`, the published `v0.3.0-m2` release zip
  (it predates the round-4 and round-5 passes until rebuilt).

### Added — round-4 slice pass (2026-12-18): briefing, enemy preview, day → night ladder, Fortified Cairnback

- **Pre-battle briefing** (`src/ui/briefing.tscn` / `briefing.gd`): sits between the garden select
  and the battle. The player starts with **six empty loadout slots** and fills them from the
  garden's unlocked selection (`card_pool`): click a selection card to drop it into the next empty
  slot, click a filled slot (or the chosen card again) to take it out. "Recommended" (`R`)
  auto-fills the garden's suggested six; **Start Battle** (`Enter`, or the button) unlocks only
  when all six slots hold distinct pool flora (`M2Catalog.loadout_rejection() == &""`); Esc goes
  back. Slot cards show slot number, cost pill, bobbing flora portrait, golden wing mark for
  anti-air flora, name and role; selection cards show a medal portrait, name, role, cost and state
  line ("★ In loadout · Slot N" / "+ Add to loadout" / dimmed "Slots full"); refusals explain
  themselves in the footer hint. The battle's card bar is exactly the chosen six on hotkeys
  `1`–`6`. Next Garden routes through the briefing; Retry keeps the chosen six.
- **Per-garden pools and recommended loadouts** in `M2Catalog`: every level config gains
  `card_pool` and a 6-card `loadout`; new `level_pool(id)`, `default_loadout(id)`,
  `loadout_rejection(id, chosen)` (`unknown_level`, `not_a_list`, `not_in_pool`, `duplicate`,
  `wrong_size`), `resolve_loadout(id, chosen)`, plus `LOADOUT_SLOTS = 6`, `daylight_loadout()` and
  `core_loadout()`. 1-1 pool = the daylight six (Lanternbud, Thistle Slinger, Bramble Bulwark,
  Cinderbloom, Frostfern, Twinbell); 1-2 pool = those six + Caltrop Creeper (recommended: the
  daylight six); 1-3…1-6 pool = all eight, recommended = core six (…, Twinbell, Heartroot).
  `BattleLaunch.launch(id, chosen = [])` validates and carries the six; `battle.gd` passes them as
  `level_cfg["loadout"]` into `BattleSim` (the loadout was already part of the state hash — no
  rule change, `SIM_VERSION` stays 3).
- **Enemy preview generated from wave data**: `M2Catalog.enemy_kinds_for(level_id)` (kinds present
  in the level's waves, in roster order) and `M2Catalog.enemy_preview(level_id)` (kind, name, def,
  badges, cue, toughness, damage, movement, flying). The briefing's right-hand **POSSIBLE GLOAM**
  panel lists each kind with a portrait medal (wing badge for flyers), colour-coded threat chips
  and a one-line answer cue; rows switch to a compact 72 px layout when a garden fields eight
  kinds.
- **Enemy taxonomy** on `EnemyDef`: `answer_cue` (authored on all 8 enemies) and helpers
  `toughness_class()` (Light / Standard / Tough / Fortified / Boss), `damage_class()`
  (Bite / Siege / none), `movement_type()` (ground / air / burrow), `threat_badges()` (Boss, Air,
  Ground, Fortified, Armored, Burrower, Splitter) and `default_answer_cue()`.
- **Cairnback** — the first **Fortified** Gloam (`&"cairnback"`, existing `walker` behaviour, no
  sim code): 360 HP, speed 2, 12 damage every 40 ticks, armor 7; answer cue "Fortified — thistles
  barely scratch it. Cinderbloom, Heartroot or Dawnlance ignore its armor." Added to 1-5 and 1-6
  waves 5–8. New cartoon sprite `src/assets/art/enemy_cairnback.svg` (16th SVG,
  `ENEMY_HEIGHT[&"cairnback"] = 132`); title cast row now shows all 8 flora and 8 Gloam and its
  copy reads "Eight flora. Eight Gloam creatures."
- **Capture modes** in `tools/battle_capture.gd`: `briefing`, `briefing_partial`,
  `briefing_filled` (drive the real briefing screen through `pick()` / `autofill()`) and `cairn`
  (fast-forwards 1-5 to the first Cairnback on the lawn).

### Changed — round-4 slice pass

- **Day → night garden ladder:** 1-3 "The Rootbound Stag" is now **Afternoon** on the bright blue-sky
  grove theme `grove_afternoon`, and 1-4 "Lilypond Crossing" is **Golden Hour** on the warm amber
  `pond_golden` theme (the two theme bodies were renamed/swapped to match). The six gardens now
  read Morning → High Noon → Afternoon → Golden Hour → Evening → Midnight.
- **Level select:** cards show the pool size ("CHOOSE 6 FROM 6/7/8"), wave-derived Gloam
  medallions and a "Choose Loadout →" footer; pressing a card opens the briefing instead of the
  battle.
- **SliceBot baselines re-pinned** for the recommended six (all VICTORY): 1-1 tick 21128, hash
  `16630b2e6028e452`; 1-2 tick 22335, hash `edc929020c5230fa`; 1-3 tick 25628, hash
  `af97749ecc55b32a`; 1-4 tick 25020, hash `c6d1e1c95f9c47df`; 1-5 tick 26100 (with Cairnbacks),
  hash `ebd744f127db7957`; 1-6 tick 26640 (with Cairnbacks), hash `40ea7b2f6b4d9cd9`. M1 greybox
  (`5737741cd5b69934`) and M0 demo (`7e8d6adb3b676355`) unchanged.
- `tools/check.ps1` now also boots the briefing, level-select and main-menu scenes headless and
  fails on script errors; docs updated (PLAN §2.5–2.6, §2.9–2.10, §6.0, §9, §10; ADR-0022;
  RULES_SPEC §10/§12; ART_BIBLE §11; README; CREDITS; `tools/release/HOW TO PLAY.txt`).
- **Tests:** **173 tests / 17,470 assertions** (was 165 / 16,543). New suite
  `tests/unit/test_briefing_loadout.gd` (loadout slots/pools/rejection/resolution, wave-driven
  enemy preview order and fields, taxonomy rows for all 8 enemies, ladder labels and palettes,
  `BattleLaunch` hand-off, sim loadout hash sensitivity and a custom-loadout victory, briefing
  scene/script load checks); `test_m2_content.gd` updated for 8 enemies, Cairnback, pools,
  recommended six and the new baselines.
- **Not changed:** `SIM_VERSION` (still 3), `M1Catalog`, the published `v0.3.0-m2` release zip
  (it predates this pass until rebuilt).

### Added

- **Flyer clarity (intuition-first):** `FloraDef.hits_flyers()` (Twinbell via `hits_air`, Heartroot
  via `beam`) and `PlaceholderArt.draw_wing_badge()`. Cards that can hit flyers wear a golden wing
  mark; while a living Gloam Moth is on the field those cards pulse a gold frame
  (`BattleCardButton.air_alert`), Gloam Moths carry the same badge above them with a golden hover
  ring on the ground, and the first flyer of each level raises a one-time **"Winged Gloam!"** hint
  naming the wing-marked cards in the current loadout. Card tooltips state "Targets: ground AND
  flyers" vs "ground only". Selected-card hints add the wing note.
- **First-garden onboarding:** 1-1 now walks the player through three action-first steps before the
  first wave — Plant a Lanternbud → Plant a Thistle Slinger (points out the gold wing mark) →
  Gather Lumen — then hands over to the contextual hold hints.
- **Six Hearthgarden gardens (Act I):** new levels **1-4 Lilypond Crossing** (seed 1404, pond-heavy
  terrain, 8 waves / 97 spawns), **1-5 Ember Orchard** (seed 1505, Stag-free swarm garden, 8 waves /
  104 spawns) and **1-6 Heartwood Midnight** (seed 1606, all Gloam kinds, the Rootbound Stag
  leads the final wave, 8 waves / 97 spawns; 8 kinds / 102 spawns after the round-4 pass below). New `M2Catalog.LEVEL_1_4/1_5/1_6`, seeds, level-select
  accents and `SliceBot.PLANS` build orders; `next_level_id` chains 1-1 → … → 1-6 → `&""`.
- **Themes & time of day:** `BattleView.THEMES` with six storybook colour themes — `meadow_morning`
  (Morning), `terrace_noon` (High Noon), `grove_golden` (Golden Hour), `pond_afternoon` (Afternoon),
  `orchard_evening` (Evening), `heartwood_night` (Midnight) *(the last two pairs were renamed to
  `grove_afternoon` / `pond_golden` and moved onto 1-3 / 1-4 in the round-4 pass above)*. Levels carry `theme` and `time_label`
  keys; the battle backdrop, tile styles, clouds, sun/moon, road, mist and terrain details all
  follow the theme. Level-select cards show a time-of-day chip.
- **New capture modes** in `tools/battle_capture.gd`: `flyer` (fast-forwards 1-2 to the first Gloam
  Moth on screen) and `motes` (plants one Lanternbud on 1-1 with nothing collected, so Lumen stars
  are seen falling from the top, landing beside the Lanternbud and resting in their ground nooks,
  with the hover state in the last frames); `slice_demo.gd` now reports Bloater splits and Heartwood
  casts and plays all six gardens.
- **Public Windows download (GitHub Releases):** `export_presets.cfg` ("Windows Desktop": x86_64,
  one `Gloamgarden.exe` with the PCK embedded, `tests/*` and `tools/*` excluded, icon and 0.3.0.0
  version stamped) and `tools/package_release.ps1`, which imports, runs `--export-release`, and
  zips the exe with `tools/release/HOW TO PLAY.txt`, `CREDITS.txt` and `Godot-License.txt` (the
  engine's full `COPYRIGHT.txt`) into `dist/Gloamgarden-v0.3.0-m2-windows-x64.zip` (36.6 MB; exe
  105.3 MB). Published as GitHub Release **v0.3.0-m2** — unzip, double-click, no installer, no
  Godot. README gains a "Download and play (no install)" section.

### Changed

- **Cartoon character art pass:** all 15 SVG sprites redrawn in a bright, chunky storybook-cartoon
  style — thick plum outlines (`#2E1A3E`), big glossy eyes with highlights, rosy cheeks, expressive
  brows/mouths, saturated gradients and cel-style highlights; enemies are bright violet / magenta /
  teal / amber characters instead of near-black silhouettes (Gloam Moth is a big fluffy lavender
  moth with eye-spot wings). Still 256×256 viewBox, transparent background, feet anchored at
  y ≈ 222, hand-authored and project-owned.
- **Lighter, friendlier palette:** bright storybook battle boards (sunny lawn greens, sandstone
  terrace, turquoise ponds, lilac shade, yellow-green high ground), lighter slate-teal HUD bars and
  cards, lighter pause/result panels and buttons, brighter level-select cards and main-menu
  buttons, brighter menu backdrop defaults (blue sky → peach horizon, green hills) and softer Dusk
  / Deep Night overlays. Unaffordable cards dim less heavily.
- **Level select** is now a centred 3 × 2 grid of six compact cards (index badge, time-of-day chip,
  title, blurb, flora/Gloam medallions, terrain chips, status/best-time footer); copy updated to
  six gardens. Main menu copy: "HEARTHGARDEN · ACT I · SIX GARDENS".
- **Lumen stars (playtest round 3, "still not clearly visible on top of Lanternbud"):** Lumen drops
  are now chunky five-point golden stars with a thick plum ink outline, cream-lit face, white core,
  halo and orbiting sparkles (19 px radius, 21.5 px hovered), drawn in a pass above every plant,
  enemy and the Dusk/Deep Night tint so the night wash never dims them. **Sky stars** fall from the
  top of the playfield (32 ticks ≈ 0.53 s, gravity ease-in, light trail, growing shadow, landing
  burst ring); **Lanternbud stars** don't fall — they fade/pop in beside the plant at their nook
  (`DROP_APPEAR_TICKS` = 18 ticks ≈ 0.30 s, grow-in with a soft sparkle ring). `SimLumenDrop` now
  records `source` and `source_flora_id` (spawn metadata, not hashed) so the view can tell them
  apart. Every star rests in the open ground nook at the lower-right of its plot
  (`BattleLayout.DROP_REST_OFFSET`) — beside the plant, never on top of it, so a Lanternbud's own
  golden star no longer blends into its bulb. Hover/click detection follow the star's current drawn
  position (`BattleLayout.drop_pos`); the `+25 Lumen` float and collect burst start at the nook.
  Simulation rules and all deterministic hashes are unchanged.

### Tests

- 165 tests / **16,543 assertions** (was 14,635; +3 `test_battle_layout` tests pin the star's ground
  nook inside every plot, the sky fall from the top, and the Lanternbud fade-in at the nook;
  `test_lumen` / `test_flora_production` pin the drop's `source` tag). `test_m2_content.gd` pins six levels, six unique
  themes (each present in `BattleView.THEMES`), time labels, accents, the 1-6 Stag final wave,
  flyer capability (`hits_flyers()` true only for Twinbell and Heartroot), and new SliceBot
  baselines: 1-4 tick 25020 (kills 115, lost 0, hash `f99cec4e80e39cae`), 1-5 tick 25101 (kills
  122, lost 0, hash `e0492a1620697f5e`), 1-6 tick 26159 (kills 123, lost 1, hash
  `b8a1b9befaa48a02`). `test_m2_integration.gd` covers seeds 1404/1505/1606 and the full next-level
  chain.

### Round-4 direction (owner, 2026-12-18) — implemented in the round-4 slice pass above

- **Campaign time-of-day ladder:** levels follow a logical continuation — daytime first, then
  golden hour, dusk, night, and so on (`PLAN.md` §2.9). **Done:** the six gardens now run
  Morning → High Noon → Afternoon → Golden Hour → Evening → Midnight.
- **Pre-battle briefing:** the player starts each fight with **6 empty loadout slots** and fills
  them from a selection of unlocked flora; the battle card bar becomes those 6 cards (`1`–`6`)
  (`PLAN.md` §2.10). **Done:** `src/ui/briefing.*`.
- **Enemy preview:** the pre-battle screen shows the Gloam kinds that can appear in that
  particular garden, generated from the level's wave data, with threat badges and answer cues
  (`PLAN.md` §2.10). **Done:** `M2Catalog.enemy_preview()` + the Possible Gloam panel.
- **Toughness and damage variety:** Gloam toughness classes (Light → Standard → Tough →
  Fortified → Boss) × damage classes (Bite / Rending / Siege / Spitter / Disruptor / Tunneller);
  flora damage bands (Chip / Standard / Heavy / Siege) and delivery tags; roster targets 20
  flora, 15 enemies + 5 bosses, each biome adding new class combinations (`PLAN.md` §2.6).
  **Started:** taxonomy live on `EnemyDef`, Fortified **Cairnback** added; a Spitter/Disruptor
  Gloam and further flora delivery types are still to come.
- ADR-0021 (direction) and ADR-0022 (implementation) in `docs/DECISIONS.md`.

## [0.3.0-m2] — M2 "Vertical slice" — 2026-12-18

### Added

- **M2 simulation rules** (`SIM_VERSION = 3`, full contract in `docs/RULES_SPEC.md` v3):
  - **Terrain effects** via `config.terrain_rows`: `LOAM`, `STONE` and `POND` (not plantable; pond
    halves non-flying speed), `SHADE` (producer value halved, +1 HP per 20 ticks for ground Gloam),
    `HIGH_GROUND` (+1000 target range; direct shots ×23/20, lobbed flight ×20/23).
  - **Dusk cycle** via `dusk_tick` / `deep_night_tick`: Golden Hour → Dusk → Deep Night with
    `dusk_changed` events; sky Lumen interval ×3/2 at Dusk and ×2 at Deep Night; non-boss enemies
    +1 speed at Deep Night; moonlit bonuses for Frostfern (`chill ×3/2`) and Heartroot
    (`dusk_charge_ticks`).
  - **Chill status:** refresh-only `chill_ticks_left`, movement ×2/3 (min 1), boss immune.
  - **Shared base target range** of 8000 units (+1000 on high ground) for shooter, twin shooter,
    and lobber.
  - **New flora behaviours:** `twin_shooter` (Twinbell — alternates own/adjacent lane, hits air),
    `pulser` (Frostfern — 3×3 chill pulse), `hazard` (Caltrop Creeper — never engageable; damages
    and chills ground Gloam in its cell), `beam` (Heartroot — charged piercing lane beam, waits
    ready until a target appears).
  - **New enemy behaviours:** `flyer` (Gloam Moth), `burrower` (tunnels once under a blocker unless
    STONE sits directly beyond it), `bloater` (splits into two Gloamlings unless chilled or killed
    within 60 ticks), `charger` (Rootbound Stag: `WALK → TELEGRAPH → CHARGE → STAGGERED` state
    machine, 500-damage charge, ×1.5 weak point while staggered, phase 2 at ≤ half HP with faster
    charge and Skitter summons).
  - **Pending-children queue** shared by Bloater splits and Stag summons: resolved in the spawn
    phase, belong to the parent's wave, and raise `total_spawns` when scheduled so a wave cannot
    clear while children are pending.
  - **Heartwood abilities** via `config.abilities`: `use_ability {ability, lane?}` command with
    `unknown_ability` / `ability_not_ready` / `invalid_lane` rejections; **Dawnlance** (150 damage,
    ignores armor, one lane, 45 s cooldown) and **Raincall** (heals every flora 35% max HP, chills
    every non-boss Gloam 4 s, 60 s cooldown).
  - New events (`enemy_burrowed`, `enemy_split`, `boss_telegraph`, `boss_charge_started`,
    `boss_impact`, `boss_staggered`, `boss_phase_changed`, `flora_pulsed`, `flora_healed`,
    `beam_fired`, `ability_used`, `dusk_changed`) and extended payloads (`weak_point` on
    `enemy_hit`, `behavior`/`flying`/`parent_id` on `enemy_spawned`, `stampede` on `flora_died`).
  - State hash extended with Dusk phase, pending children, ability ready ticks, terrain, and all new
    flora/enemy fields.
- **M2 content catalogue** (`src/content/m2_catalog.gd`):
  - 8 flora: Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom (cost 175 in the slice),
    Frostfern, Twinbell, Caltrop Creeper, Heartroot.
  - 7 Gloam: Gloamling, Skitter, Barkback, Gloam Moth, Burrower, Bloater, The Rootbound Stag
    (mini-boss).
  - 2 abilities and **3 Hearthgarden levels** (`hearthgarden_1_1` "First Light", `1_2` "Root and
    Bramble", `1_3` "The Rootbound Stag") with per-level loadouts, abilities, terrain layouts, Dusk
    timings, 7–8 waves each, and fixed seeds (`level_seed`, `next_level_id`).
- **Illustrated art pass (in-house, project-owned):** 15 hand-authored SVG character sprites in
  `src/assets/art/` (8 flora, 7 Gloam; 256×256 viewBox, feet at y ≈ 222) loaded through
  `src/battle/art_library.gd` with per-kind draw heights and `PlaceholderArt` fallback; used in the
  battle view, card icons, HUD ability buttons, main-menu cast row, and level-select medallions.
- **M2 battle presentation** (`battle_view.gd`): terrain tile drawing, Dusk/Night overlays and
  banners, pulser rings, caltrop thorn pulses, Heartroot charge/fire beam, burrow dust and split
  tells, Stag telegraph lane band/chevrons, weak-point glow and `WEAK POINT!` numbers, flyer shadow.
- **Procedural audio:** `src/audio/sfx_director.gd` (`Sfx` autoload) synthesises 46 named effects
  plus a 16-second looping music bed at runtime (22.05 kHz mono 16-bit PCM, cached, pooled) and
  creates `Music` / `SFX` / `Ambience` / `UI` buses; `src/audio/audio.gd` is a null-safe static
  bridge (`Audio.sfx / ui / music`) so tests and tool scripts run without the autoload.
- **Rewritten HUD** (`src/battle/battle_hud.gd`, `card_button.gd`): responsive bottom bar sized by
  card count (5–8 cards), auto-fitting hint panel (title 23→15 px, body 20→13 px), ability buttons
  with drawn glyph/hotkey/cooldown ring/targeting state, per-wave pips, Dusk chip, Rootbound Stag
  boss bar (phase, telegraph/charge/stagger status, 50% phase notch), result overlay with best
  time, "★ New best!", gardens cleared, and "Next Garden →".
- **Level select scene** (`src/ui/level_select.tscn` / `level_select.gd`): three custom-drawn
  `LevelCard`s with blurbs, flora/Gloam portrait medallions, terrain chips, cleared/best-time
  footer; keyboard navigation and Esc to return.
- **Main menu cast row:** all 8 flora and 7 Gloam portraits, M2 copy, "Enter Hearthgarden" →
  level select.
- **Progress & launch plumbing:** `src/meta/progress_store.gd` (ConfigFile at
  `user://progress.cfg`: cleared flags + best seconds) and `src/battle/battle_launch.gd` (validated
  level hand-off with 1-1 fallback).
- **Slice bot + tooling:** `src/dev/slice_bot.gd`, `tools/slice_demo.gd` (headless playthrough of
  all three levels), capture modes `menu`, `levels`, `play`, `pause`, `target`, `dusk`, `night`,
  `boss`, `stagger`, `result` in `tools/battle_capture.gd`.
- **Tests:** 7 new suites — `test_m2_content`, `test_m2_terrain`, `test_m2_flora`, `test_m2_enemies`,
  `test_m2_dusk_abilities`, `test_m2_integration` (plus M2 additions counted in existing suites) —
  total now **162 tests / 14,635 assertions**. `tools/check.ps1` adds the slice bot playthrough.

### Changed

- `BattleSim.tick()` v3 order: clock → Dusk transition → commands → wave starts → spawns (pending
  children first) → Lumen → flora → projectiles → enemies → threshold → compaction → wave progress.
- Title screen primary button now opens level select; the battle scene reads its level from
  `BattleLaunch` and records clears in `ProgressStore`.
- Project version bumped to `0.3.0-m2`.
- **Wave pacing rebalanced after playtest feedback** (`M2Catalog` levels; rules unchanged). All
  three levels now open at **40 s** with only 3–4 ground Gloamlings in three or four lanes, then
  space the opening waves 45–55 s apart (previously the first wave hit at 20 s and the second
  50–55 s later with 7–8 enemies including flyers/burrowers). Waves 1–2 of 1-1 are ground-only;
  1-1's first Gloam Moths arrive in wave 3 (130 s); 1-2's first Gloam Moth arrives at 90 s and its
  first Burrower in wave 2 (~107 s), first Bloaters in wave 3 (140 s); 1-3 ramps from 3 → 6 → 8 →
  11 → 13 → 16 → 19 → 12 (Stag included). Dusk and Deep Night moved with the schedule (Dusk falls
  between waves 5 and 6; Deep Night before the final wave). Totals: 1-1 65 spawns, 1-2 72, 1-3 88
  (plus splits/summons). SliceBot wins in 5:52 / 6:12 / 7:07 — still inside the 4–8 minute target.
- `tools/battle_capture.gd` `target` mode now defaults to 1-2 (the SliceBot no longer needs
  Dawnlance on the gentler 1-1, so no target window appears there).
- **State hashes changed** (expected with `SIM_VERSION = 3`): the M0 demo's final hash is now
  `7e8d6adb3b676355` (same breach at tick 4224) and the M1 greybox bot's hash is
  `5737741cd5b69934` (same victory tick 8075, same 28/28 kills).

### Fixed

- **Floating numbers were hard to read on top of flowers** (reported after the first M2 playtest).
  They were drawn before the Dusk/Night tint and screen flash, and used a thin outline at ~22 px
  over bright sprites. They now render in a dedicated top-most pass (`_draw_floats`) after the
  tint/rain/flash/banner, each on a dark ink pill with a coloured rim and drop shadow, 1.22× larger
  with a dark text outline, holding full opacity for ~80% of a ~1 s life, with staggered offsets
  so simultaneous hits do not pile on top of each other. Verified in captures (`-150` Dawnlance
  numbers and `-20` hits over sprites/tint).
- **Bottom-left card bar overflow** reported by the user: M1's fixed card/hint geometry clipped
  prices and text at 5+ cards. The bar is now computed from the card count and the hint text
  auto-fits; verified in 1280×720 captures of the 7-card (1-2) and 8-card (1-3) layouts.
- `BattleLaunch.launch(level_id)` parameter shadowed its static variable, so every launch fell back
  to 1-1; renamed to `id` and covered by a test.
- `ProgressStore` wrote `cleared_count` with a missing ConfigFile key argument (parse error on
  save); fixed.
- Hint title clipped at the dash; intro title now uses the level's short name and scales to fit.

### Verified locally (2026-12-18)

| Check | Result |
|---|---|
| Import (`--headless --import`) | Exit 0, no errors |
| Unit tests | **162/162 passed**, 14,635 assertions, 0 failed, 0 suite load errors |
| Headless sim demo (M0 script) | Deterministic; hash `7e8d6adb3b676355` (changed with v3 rules); lane 1 breached at tick 4224 |
| Sim tick benchmark (5,000 ticks, 80 enemies) | avg 199.3 µs, p99 **262 µs** (budget 1,000 µs) — PASS |
| Greybox bot playthrough (`tools/greybox_demo.gd`) | **VICTORY** at tick 8075 (134.6 s); 4/4 waves; 28 spawned / 28 killed; 21 planted / 1 lost; 1,475 Lumen; 0 Wardstones; hash `5737741cd5b69934` |
| Slice bot playthrough (`tools/slice_demo.gd`, after the pacing rebalance) | 1-1 **VICTORY** tick 21128 (352.1 s, 65 kills), hash `a0e8374de2de67d7` · 1-2 **VICTORY** tick 22335 (372.3 s, 84 kills), hash `a0fa2ca9ee9f7153` · 1-3 **VICTORY** tick 25647 (427.4 s, 104 kills), hash `d89314be95bded82`; all seed-pinned in `test_m2_content` |
| Battle scene headless boot (`--quit-after 150`) | Exit 0, no script errors (one engine `ObjectDB instances were leaked at exit` notice) |
| Main menu / level select headless boot | Exit 0, no script errors |
| Visual smoke capture (Movie Maker, 1280×720, 30 fps) | Frames inspected for main menu, level select, 1-2 (7 cards) and 1-3 (8 cards) layouts, pause overlay, Dawnlance lane targeting + firing, Dusk and Deep Night transitions, Stag telegraph/charge, Staggered weak point with Heartroot beam, and the victory result overlay — all render correctly. After the readability change: the `-150` Dawnlance pill over the lane and `-20` hit pills over sprites/Deep Night tint were captured and inspected |

### Known limitations / follow-ups

- **Art is interim.** The 17 SVG sprites are in-house vector illustrations ("storybook flat"), not
  the normal-mapped hand-painted target of `ART_BIBLE.md` §9; no style-frame blind test has been
  run. Commissioned art is still the recommended step before Steam.
- **Audio is procedural** (47 effects + a 16 s loop) — no adaptive score, no recorded ambience;
  the Godot default font is still used (licensed OFL fonts not yet chosen).
- **M2 gate not yet passed** (`docs/PLAN.md` §6.1): no human/external playtests yet; the battle
  scene has not been fps-benchmarked on the Intel UHD 770 (only the synthetic M0 benchmark exists);
  settings screen, display settings application, rebinding UI, full gamepad mapping, the Steam
  stub, and an exported build are still to do.
- No difficulty/assist options, no in-battle save/resume, no wave preview beyond wave pips.
- Level-card layout and HUD fit were verified from 1280×720 captures of the 1920×1080 logical
  layout, not on 1280×800 / 16:10 / 21:9 displays.
- The headless battle boot prints one engine `ObjectDB instances were leaked at exit` warning;
  tests intentionally print engine warnings for invalid spawn/wave specs.
- `boss` capture mode stops at the first wind-up telegraph; phase-2 frames were verified manually
  in earlier captures but are not a named mode.
- Git: `main` is pushed on GitHub and CI runs from `.github/workflows/ci.yml`; the round-4 pass
  was merged through PR #2 (merge commit `f5f1a1f`), and the round-5 pass is on branch
  `round5-sporecap-spitter` ahead of `main`. The published `v0.3.0-m2` release predates both.

## [0.2.0-m1] — M1 "First Bloom" (greybox) — 2026-12-18

### Added

- **M1 simulation rules** (`SIM_VERSION = 2`, full contract in `docs/RULES_SPEC.md` v2):
  - Card/placement commands `plant_flora` (ordered rejections: `unknown_flora`, `not_in_loadout`,
    `out_of_bounds`, `not_plantable`, `cell_occupied`, `card_recharging`, `not_enough_lumen`) and
    `shovel` (`no_flora`; no refund, card timer untouched).
  - Flora behaviours: **Lanternbud** (producer: 25 Lumen first at 8 s, then every 14 s, shared drop
    cap/TTL), **Thistle Slinger** (direct shooter: 20 dmg / 1.4 s, speed-45 projectile, armor
    applies), **Bramble Bulwark** (400 HP blocker), **Cinderbloom** (lobber: 45 dmg / 3 s, 60-tick
    flight, splash on lane ±1 within 900 units, ignores armor).
  - Enemies **Gloamling** (100 HP), **Skitter** (60 HP, fast), **Barkback** (220 HP, armor 5); enemy
    engagement/bite cycle with contact at `column * 1000 + 750`, flora-blocking movement.
  - Projectiles (`SimProjectile`): geometry-resolved direct hits (radius 200, despawn at 10200) and
    target-tracking lobbed shots with integer-interpolated `pos_x`.
  - Flat armor damage model with a minimum of 1 damage per hit; `enemy_hit` / `enemy_died` events.
  - Waves: `config.waves` with per-wave spawn lists, `wave_started` / `wave_cleared` /
    `battle_won` lifecycle, `is_won` / `won_tick`, wave-aware Wardstone sweeps, defeat taking
    precedence over victory, `get_wave_status()`.
  - Expanded state hash covering loadout/card timers, waves, flora, projectiles, and full enemy
    stats; replay covers all M1 commands.
- **M1 content catalogue** (`src/content/m1_catalog.gd`, `FloraDef`, `EnemyDef`): default loadout,
  definitions, and `greybox_level()` — "Hearthgarden — First Bloom (Greybox)": 150 starting Lumen,
  4 waves at 20/45/75/110 s with 4/6/8/10 spawns (28 enemies), recommended seed 424242.
- **Playable greybox battle scene** (`src/battle/`):
  - `battle.tscn` / `battle.gd` controller: 60 Hz accumulator, 1x/1.5x/2x speed, pause, instant
    restart, input → queued sim commands, win/lose result overlay, F3 performance overlay.
  - `battle_view.gd` + `placeholder_art.gd`: procedural world rendering — garden terrace, lantern
    glows, 5×9 board, Wardstones with lane energy lines and sweep beam, flora, enemies, projectiles,
    hovering Lumen motes with TTL rings, ghost planting preview and invalid-cell marker, floating
    damage/Lumen numbers, particles, rings, banners, screen flash.
  - `battle_hud.gd` + `card_button.gd`: Lumen pill, wave label + pips, speed/pause buttons, four
    custom-drawn flora cards with cost/hotkey/cooldown veil, shovel tool, contextual hint panel,
    pause overlay, victory/defeat stats overlay.
  - `battle_layout.gd`: shared pure layout math (unit-tested in `tests/unit/test_battle_layout.gd`).
  - Mouse planting, Lumen collection (motes take click precedence), shovel, right-click/Esc cancel,
    hotkeys `1`–`4`, `X`, `Tab`, `Esc`, `F3`.
- **Title screen:** "Enter the Garden" primary button switches to the battle scene; M1 status copy.
- **Dev tools:** `src/dev/greybox_bot.gd` (deterministic rules-only player with a 25-entry build
  order), `tools/greybox_demo.gd` (headless bot playthrough, exit 0 on victory),
  `tools/battle_capture.gd` (scripted input under Movie Maker for visual smoke captures).
- **Tests:** 7 new M1 sim suites plus layout scoring — `test_flora_cards`, `test_flora_production`,
  `test_thistle_combat`, `test_cinderbloom`, `test_waves_win`, `test_m1_content`,
  `test_determinism_m1`, `test_battle_layout`. Total now **108 tests / 12,433 assertions**.
- **Quality gate:** `tools/check.ps1` and `.github/workflows/ci.yml` gained the greybox bot
  playthrough and a headless battle-scene boot (fails on script errors).

### Changed

- `BattleSim.tick()` now runs commands → wave starts → spawns → Lumen → flora → projectiles →
  enemies → threshold → compaction → wave progress; `tick()` is a no-op once `is_won` as well as
  `is_lost`.
- Lumen expiry now runs even when sky drops are disabled (producer drops always expire).
- Spawn specs accept per-spec `damage`, `attack_interval_ticks`, and `armor`, defaulting from the
  enemy definition (then M0 defaults) when omitted.
- Project version bumped to `0.2.0-m1`; `test_project_config.gd` asserts the battle scene files.

### Verified locally (2026-12-18)

| Check | Result |
|---|---|
| Import (`--headless --import`) | Exit 0, no errors |
| Unit tests | **108/108 passed**, 12,433 assertions, 0 failed |
| Headless sim demo (M0 script) | Unchanged: deterministic hash `56ef63d7f0db2009`; lane 1 breached at tick 4224 |
| Sim tick benchmark (5,000 ticks, 80 enemies) | avg 98.0 µs, p99 **120 µs** (budget 1,000 µs) — PASS |
| Greybox bot playthrough (`tools/greybox_demo.gd`) | **VICTORY** at tick 8075 (134.6 s); 4/4 waves; 28 spawned / 28 killed; 21 planted / 1 lost / 20 standing; 1,475 Lumen collected; 0 Wardstones spent; hash `f1cde90d4a036cc7` |
| Battle scene headless boot (`--quit-after 150`) | Exit 0, no script errors |
| Title → battle transition (headless smoke) | Main menu loads, "Enter the Garden" path lands on `battle.tscn` with the sim ticking |
| Visual smoke capture (Movie Maker, 1280×720, 30 fps, scripted input) | Frames inspected for title, planting ghost preview, selected card, Lumen hover/collect float, wave banner, combat, pause overlay, victory overlay (28/28, 2:14, 1,475 Lumen, 0 Wardstones) — all render correctly |

### Known limitations / follow-ups

- Placeholder art and silence: no textures, fonts, sound, or music yet (M2 art/audio pass).
- Real-battle rendering cost has not been benchmarked on the UHD 770 yet; capture runs averaged
  ~2.4 ms GPU render time per frame at 1280×720 in the software-timed Movie Maker run, and the F3
  overlay is available for real playtests. Overdraw from glows stays on the watchlist.
- The M1 fun gate (5 internal testers finish the greybox level unaided) still needs humans.
- Greybox level only: terrain is all loam; POND/SHADE/HIGH_GROUND/STONE effects, status effects
  (chill/slow), Heartwood abilities (`Q/E/R` are bound but unused), and full gamepad controls are
  M2+ work.
- Only one save-less level; settings screen and display settings application still pending (M2).
- `tools/battle_capture.gd` depends on the controller's `debug_hover_pos` dev hook and is meant for
  local visual checks, not CI.
- CI workflow has not been executed on GitHub yet (no push made).

## [0.1.0-m0] — M0 Foundation — 2026-12-18

### Added

- **Project scaffold:** Godot 4.8 project (`project.godot`), Forward+ renderer, 2D HDR enabled,
  1920×1080 logical viewport with `canvas_items` stretch, original `icon.svg`, git repository and
  `.gitignore`.
- **Title screen placeholder:** `src/ui/main_menu.tscn` + `main_menu.gd` with an animated dusk
  shader backdrop (`src/vfx/shaders/menu_background.gdshader`), title, version footer, and a
  working Quit button.
- **Deterministic simulation core** (`src/core/sim/`):
  - `BattleSim` — fixed 60 Hz tick loop, command queue with replay log, event queue, state hash.
  - `SimRng` — own PCG32 implementation (matches the reference vector for seed 42 / stream 54).
  - `SimGrid` — 5×9 terrain grid with five terrain types and plantability queries.
  - `SimEnemy`, `SimLumenDrop`, `SimWardstone`, `SimEvent`, `SimStateHash`, `SimConstants`.
  - Implemented rules: enemy spawn scheduling and fixed-point lane movement; Wardstone trigger,
    lane sweep, and breach loss; Lumen drop schedule, TTL, collection, and drop cap.
- **Settings skeleton:** `SettingsStore` (validated, clamped, versioned ConfigFile store with
  defaults and corrupt-file fallback) plus the `Settings` autoload that loads, auto-saves, and
  applies audio-bus volumes.
- **Input map:** 16 actions generated into `project.godot` via `tools/setup_input_map.gd`
  (1–8 cards, Q/E/R abilities, X shovel, Tab speed, Esc pause, right-click/B cancel, F3 perf).
- **Headless test harness:** `tests/run_tests.gd` + `tests/framework/test_case.gd`, 8 unit suites
  with 57 tests / 11,032 assertions covering RNG, grid, movement, Wardstones, Lumen, determinism
  and replay, settings, and project configuration.
- **Developer tools:** `tools/sim_demo.gd` (scripted 75 s battle, twice, hash-compared),
  `tools/sim_bench.gd` (tick-time benchmark), `tools/check.ps1` (one-command local gate).
- **Render benchmark:** `src/dev/benchmark.tscn` (420 additive HDR sprites, bloom, moving
  `PointLight2D`, animated background; 1920×1080, vsync off).
- **CI:** `.github/workflows/ci.yml` (Windows runner, Godot 4.8 cached, import + tests + demo +
  sim benchmark). Not yet run on GitHub — repository has not been pushed.
- **Docs:** `docs/RULES_SPEC.md`, `docs/ART_BIBLE.md` (draft + style-frame brief),
  `docs/DECISIONS.md` (ADR-0001…0008), `docs/CREDITS.md`, updated `README.md` and `docs/PLAN.md`.

### Verified locally (2026-12-18)

| Check | Result |
|---|---|
| Import (`--headless --import`) | Exit 0, no errors |
| Unit tests | **57/57 passed**, 11,032 assertions, 0 failed |
| Headless sim demo | Deterministic across runs, hash `0fc56509ff97e3f7`; 5 Wardstones spent; breach in lane 1 at tick 4224 (70.4 s); 10 Lumen collected |
| Sim tick benchmark (5,000 ticks, 80 enemies) | avg 17.8 µs, p99 **26 µs** (budget 1,000 µs) — PASS |
| Render benchmark on Intel UHD 770 @ 1920×1080 | avg **62.7 fps**, p99 16.8 ms, 1% low **59.5 fps**, worst 17.0 ms — PASS (narrow headroom: 4.5%) |
| Title screen boot (`--quit-after 120`) | Exit 0, no errors; screenshot captured via Movie Maker and visually checked |

### Known limitations / follow-ups

- Render benchmark is synthetic with only ~4.5% average-FPS headroom on the UHD 770; real-battle
  glow/overdraw costs must be watched from M1.
- Gamepad mapping is partial (pause, cancel only); full mapping lands with the controller UI in M2.
- Display settings (fullscreen, vsync, quality presets) are stored but not yet applied; the
  settings UI does not exist yet.
- CI workflow has not been executed on GitHub yet (no push made).
- A corrupt settings file still prints one engine `ConfigFile` error for malformed content that
  passes the cheap pre-check; behavior is correct (defaults are used).
- Invalid spawn specs print engine warnings by design (visible in the movement test output).

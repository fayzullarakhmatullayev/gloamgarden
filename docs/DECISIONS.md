# Decision Log (ADRs)

Lightweight architecture decision records. Newest at the bottom. Status is one of: Proposed,
Accepted, Superseded, Reverted.

---

## ADR-0001 — Engine: Godot 4.8 stable with typed GDScript

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** We need a premium-looking 2D lane-defense game that can ship on Steam, run well on
  integrated graphics (this machine: Intel UHD 770, 32 GB RAM, i7-14700K), and be built by a small
  team with AI assistance.
- **Decision:** Use Godot 4.8 stable, Forward+ renderer (Vulkan), 2D HDR pipeline, typed GDScript.
  Windows first; Steam Deck/Linux next; macOS optional.
- **Consequences:** No engine royalties or license fees; shallow learning curve for data + sim
  code; Steamworks goes behind a `SteamService` interface and is integrated after M2. Any Godot
  4.8-incompatible addon (e.g. GodotSteam binding) is resolved then against the official
  Steamworks SDK. Full comparison is in `docs/PLAN.md` §4.1.

## ADR-0002 — Deterministic integer simulation separated from presentation

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** Daily seeded challenges, leaderboard integrity, replays, balance bots, and reliable
  tests all need identical outcomes from the same inputs. Floating-point drift and scene-tree
  timing make that fragile.
- **Decision:** All battle rules live in pure `RefCounted` classes under `src/core/sim/`, driven by
  `BattleSim.tick()` at 60 Hz. Positions are fixed-point integers (1/1000 column), all timers are
  ticks, and randomness comes from our own PCG32 (`SimRng`). Player actions enter only as queued
  commands; presentation consumes an event queue and never feeds state back directly.
- **Consequences:** Gate/UI/physics nodes cannot hold game rules. Any rule change updates
  `docs/RULES_SPEC.md`, may bump `SIM_VERSION`, and must keep replay tests green. See
  `docs/RULES_SPEC.md` §1.

## ADR-0003 — Built-in headless test harness for the M0 simulation

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** The plan named gdUnit4 (GUT fallback). At M0 the tests are pure sim/settings logic
  with no need for scene-tree fixtures, and adding a third-party test plugin before the first
  green build adds compatibility risk.
- **Decision:** Ship a ~100-line zero-dependency harness (`tests/run_tests.gd` +
  `tests/framework/test_case.gd`) that auto-discovers `tests/unit/test_*.gd`. Re-evaluate gdUnit4
  when scene/integration tests (input, UI focus, async flows) are needed at M1/M2.
- **Consequences:** Tests run with one command and no downloads. The harness intentionally treats
  a test that makes zero assertions as a failure (guards against silent script errors).

## ADR-0004 — Working title "Gloamgarden"

- **Date:** 2026-12-18
- **Status:** Accepted (working title only)
- **Context:** The title should be original, memorable, and not collide with existing store
  listings. Steam store search returned no exact "Gloamgarden" title on 2026-12-18 (candidates
  "Hollowroot" and "Rootwarden" were already taken).
- **Decision:** Use "Gloamgarden" as working title and project/folder name until a formal
  trademark and domain clearance happens before the Steam page goes live.
- **Consequences:** Renaming later is a find/replace of display strings, project name, and folder.

## ADR-0005 — Input actions and physical keycodes

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** Hotkeys must work across keyboard layouts and be testable. The project.godot input
  format is verbose to hand-edit.
- **Decision:** Input actions are generated into `project.godot` by
  `tools/setup_input_map.gd` (re-runnable, idempotent) using **physical keycodes**:
  `plant_1..plant_8` = 1–8, `ability_1..3` = Q/E/R, `shovel` = X, `speed_toggle` = Tab,
  `pause` = Esc (+ gamepad Start), `cancel_placement` = right mouse (+ gamepad B),
  `toggle_perf_overlay` = F3.
- **Consequences:** Editing bindings means editing the tool and re-running it (or the editor UI
  until a settings/rebinding screen owns this in M2). Full gamepad mapping is finalized with the
  controller UI in M2. `tests/unit/test_project_config.gd` asserts every action exists.

## ADR-0006 — Sim API naming: `current_tick` state and `tick()` method

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** GDScript forbids a member variable and method sharing a name, so a state field
  `tick` cannot coexist with `tick()`.
- **Decision:** The integer clock lives in `current_tick`; advancing one step is `sim.tick()`.
  Events carry their own `tick` field (`SimEvent.tick`). Commands are applied on the tick they are
  executed and logged with that tick number.
- **Consequences:** Slight naming asymmetry, documented in `RULES_SPEC.md`; keep it consistent in
  UI/debug readouts.

## ADR-0007 — Settings as a validated store + thin autoload

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** Settings need validation, clamping, persistence, and tests without booting scenes;
  only a few side effects (audio buses, later display) should touch the engine.
- **Decision:** `SettingsStore` (RefCounted, `src/core/settings/settings_store.gd`) owns schema,
  defaults, validation, and ConfigFile IO. The `Settings` autoload is a thin wrapper that loads
  it, auto-saves accepted changes, and applies audio-bus volumes. Corrupt/obsolete files fall back
  to defaults; unknown keys and wrong types are rejected.
- **Consequences:** Schema changes bump `SCHEMA_VERSION` and require a migration function; until
  then incompatible files reset to defaults. Display application (fullscreen/vsync) lands with
  the settings UI in M2.

## ADR-0008 — M0 render benchmark is synthetic and short

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** The M0 exit gate asks for a 60 fps greybox baseline on the Intel UHD 770, but the
  battle scene does not exist yet.
- **Decision:** `src/dev/benchmark.tscn` renders 420 additive HDR sprites, bloom, a moving
  `PointLight2D`, and the animated title shader at 1920×1080 with vsync off, and reports average
  and 1% low FPS. It is replaced by the real battle-scene benchmark in M1/M2.
- **Consequences:** Numbers are a floor for the 2D pipeline, not a gameplay guarantee. The first
  measurement passed narrowly (see `CHANGELOG.md`), so overdraw/glow costs must stay on the
  performance watchlist.

## ADR-0009 — M1 rules: flora-first tick order, flat armor with a 1-damage floor, lobber lane band ±1

- **Date:** 2026-12-18
- **Status:** Accepted (bumps `SIM_VERSION` to 2)
- **Context:** M1 needed concrete answers for placement, targeting, damage, enemy attacks, projectiles,
  and waves before the greybox could be tested.
- **Decision:**
  - Tick order is commands → wave starts → spawns → Lumen → flora → projectiles → enemies →
    threshold → compaction → wave progress. Flora and projectiles act before enemies, so a plant or
    shot can save a blocker on the same tick it would be bitten.
  - Cards are a single global instance per kind (one recharge timer per battle); planting is limited by
    recharge and Lumen, not by card counts.
  - Armor is a flat per-hit reduction capped so every hit deals at least 1 damage; lobbed Cinderbloom
    shots ignore armor and hit every live enemy within `splash_radius` of `impact_x` in the lobber's
    lane ±1 (inclusive bounds, enemies only — flora are never hurt by splash).
  - Direct thistle shots resolve by geometry (first live same-lane enemy within 200 units after the
    projectile moves), not by `target_id`; lobbed shots track their target's live `pos_x` while it
    lives and keep the last known `impact_x` otherwise.
  - Waves are 1-based records; victory requires every wave cleared in phase 11; a breach (loss) skips
    phase 11 so a lost tick can never also emit `wave_cleared`/`battle_won`.
  - Status effects (chill/slow) are intentionally not implemented until a flora uses them.
- **Consequences:** `RULES_SPEC.md` v2 is the contract and `tests/unit/test_*m1*`, `test_thistle_combat`,
  `test_cinderbloom`, `test_waves_win`, `test_flora_cards`, `test_flora_production` lock the behavior in.
  Any change to these rules bumps `SIM_VERSION` and the hash coverage list.

## ADR-0010 — Greybox battle scene is code-built and layered as controller / view / HUD

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** M1 needs a playable scene with placeholder art quickly, without coupling the sim to
  rendering and without brittle `.tscn` hierarchies while the layout is still changing.
- **Decision:**
  - `src/battle/battle.tscn` is a bare `Node2D` + `battle.gd` controller. The controller owns the
    `BattleSim`, fixed-timestep accumulator (60 Hz, speed 1x/1.5x/2x, capped catch-up), input
    translation (queued commands only), pause/win/lose flow, and restart.
  - `BattleView` (`battle_view.gd`) draws the world from sim state + drained `SimEvent`s using
    `PlaceholderArt` (`placeholder_art.gd`) procedural primitives; `BattleLayout` (`battle_layout.gd`)
    holds the pure coordinate math shared with the HUD and is unit-tested.
  - `BattleHud` (`battle_hud.gd`) is a `CanvasLayer` built in code with anchored layout;
    `BattleCardButton` (`card_button.gd`) custom-draws card icons, cost, hotkey, and cooldown veil.
  - The controller exposes `debug_hover_pos` and `tools/battle_capture.gd` drives it under Godot's
    Movie Maker for visual smoke captures; neither is used in normal play.
- **Consequences:** No art files are needed for M1; M2 can swap `PlaceholderArt` for textured
  sprites/shaders behind the same view without touching sim code. Code-built UI is harder to tweak in
  the editor, so the M2 illustrated menu/HUD may move to authored scenes once the layout settles.

## ADR-0011 — M2 rules: terrain effects, chill, the Dusk cycle, and a shared base target range

- **Date:** 2026-12-18
- **Status:** Accepted (bumps `SIM_VERSION` to 3)
- **Context:** The slice turns on five terrain types, a three-phase Dusk cycle, and slowing effects.
  M1 left terrain as plantability only, had no status effects, and let shooters target enemies
  anywhere ahead of them.
- **Decision:**
  - Tick order v3 is clock → **Dusk transition** → commands → wave starts → spawns (due pending
    children first, then regular spawns) → Lumen → flora → projectiles → enemies → threshold →
    compaction → wave progress. Flora still act before enemies; abilities resolve in the command
    phase.
  - **Terrain** (all integer): STONE and POND refuse general flora; POND halves non-flying movement
    (`max(speed / 2, 1)`); SHADE halves producer value (`max(value / 2, 1)`) and heals non-flying
    enemies +1 HP on ticks where `current_tick % 20 == 0` while standing in it; HIGH_GROUND adds
    1000 to ranged target range and applies `speed * 23 / 20` to direct shots and `flight * 20 / 23`
    (min 1) to lobbed flight. Out-of-grid rule queries read as LOAM.
  - **Target range:** shooter, twin shooter and lobber target only enemies with
    `flora.pos_x < enemy.pos_x <= flora.pos_x + 8000` (+1000 on HIGH_GROUND). This is the one
    intentional behaviour change to M1 flora (they previously had no maximum range).
  - **Chill** is a single `chill_ticks_left` counter refreshed with `max(existing, ticks)` (never
    stacked), slowing by `max(speed * 2 / 3, 1)` while active and counting down at the end of the
    enemy's own phase-9 update. `charger`-behaviour enemies are immune; flyers can be chilled in
    principle but no current flora targets them with chill.
  - **Dusk cycle:** `dusk_tick` / `deep_night_tick` config keys define Golden Hour → Dusk → Deep
    Night; `dusk_changed` fires at the start of the tick the phase flips. Moonlit bonuses are data
    fields, not hard-coded: `chill_ticks` becomes `chill * 3 / 2` at/after Dusk, Heartroot starts
    new charges with `dusk_charge_ticks` at/after Dusk, sky Lumen's interval grows ×3/2 (Dusk) or ×2
    (Deep Night), and non-charger enemies gain +1 speed at Deep Night. All bonuses apply from the
    first tick of the new phase.
- **Consequences:** `RULES_SPEC.md` v3 is the contract; `test_m2_terrain` and `test_m2_dusk_abilities`
  lock these rules in. Future terrains/statuses should follow the same pattern (integer arithmetic,
  applied inside `_enemy_move_speed` / behaviour hooks, hashed explicitly) and bump `SIM_VERSION`.

## ADR-0012 — M2 behaviours: data fields plus behaviour hooks; pending children for splits and summons

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** Eight flora and seven enemies must share one small simulator without turning
  `BattleSim` into a tangle of per-kind branches.
- **Decision:**
  - Behaviours are string tags on `FloraDef.behavior` / `EnemyDef.behavior` with numeric tuning on the
    defs (`chill_ticks`, `dusk_charge_ticks`, `beam_damage`, `hits_air`, `charge_damage`,
    `telegraph_ticks`, `summon_*`, …). `BattleSim` dispatches on the tag; unknown tags fall back to
    passive flora / plain walkers so catalogs can add kinds without touching the sim.
  - **Twinbell** (`twin_shooter`) carries a persistent `alt_adjacent` flag naming its preferred lane;
    own-lane preference is checked first, then adjacent lanes `lane-1` then `lane+1` by nearest
    `pos_x`, with fallback to the own lane. The flag becomes true only after firing in the own lane.
  - **Caltrop Creeper** (`hazard`) is the only flora that is never engageable: it does not block,
    is not bitten, and pulses only when a non-flying enemy is inside its cell (no cooldown started
    when idle). **Frostfern** (`pulser`) always pulses on cadence and always emits `flora_pulsed`
    so the view can animate the 3×3 ring. **Heartroot** (`beam`) waits at `charge_timer == 0` if no
    target is ahead, and its charge duration is captured when a charge starts (a charge in progress
    when Dusk falls keeps its old duration).
  - **Flyer** (`flyer`, `flying`) moves every tick and never engages or bites; only `hits_air`
    projectiles and lane beams/abilities can target it, and lobbed splash skips it.
  - **Burrower** tunnels once (`burrow_used`) under a blocker, moving `pos_x -= 1000` in one action
    with no bite that tick; STONE directly left of the blocker cancels the tunnel.
  - **Bloater splits and Stag summons share one pending-children queue** (`_pending_children`,
    `resolve_tick`, monotonic order). Children resolve in phase 5 of the tick their delay expires
    (before regular spawns) and are added to their parent's wave: `total_spawns` is raised when the
    children are *scheduled* so a wave cannot clear while children are pending. Bloater split is
    suppressed when the Bloater is chilled at death or dies within `quick_kill_ticks` of spawning.
  - **Rootbound Stag** (`charger`) is a four-state machine (`WALK → TELEGRAPH → CHARGE → STAGGERED`)
    timed by `boss_timer`; a charge ends only on striking a flora (any flora, hazards included),
    which deals `charge_damage` and staggers the boss. While staggered the boss takes ×1.5 weak-point
    damage ignoring armor. Phase 2 triggers at ≤ half HP: shorter telegraph, faster charge,
    shorter cooldown, and periodic Skitter summons whose timer also runs during telegraph/charge/
    stagger and is pre-armed by an immediate summon at the transition.
- **Consequences:** New behaviours are additive hooks + def fields + events; the state hash already
  covers every new field, and `test_m2_flora` / `test_m2_enemies` pin the exact timings. Pending
  children are presentation-visible through `enemy_split` (which carries `resolve_tick`) so the view
  can telegraph the split without reading sim internals.

## ADR-0013 — Heartwood abilities are command-phase actions configured per level

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** Dawnlance and Raincall are level-granted buttons with long cooldowns; they must be
  deterministic, replayable, and testable headlessly, and levels must be able to offer zero, one, or
  both.
- **Decision:** Abilities are ordinary sim commands (`use_ability {ability, lane?}`) resolved in the
  command phase (before wave starts, spawns, and flora) with per-ability `ready_tick` state stored
  in the sim and hashed. They are configured by `config.abilities` (String keys); `M2Catalog.abilities()`
  returns String-keyed dictionaries, with `cooldown_ticks`, `damage`/`ignores_armor` (Dawnlance) and
  `heal_percent`/`chill_ticks` (Raincall) read from the definition. Rejections are
  `unknown_ability`, `ability_not_ready`, `invalid_lane` (Dawnlance only, lanes 0–4). Dawnlance
  damages every live enemy in the lane (flyers included, empty lanes still fire); Raincall heals
  damaged flora first (emitting `flora_healed` per flora) and then chills every enemy that accepts
  (bosses excluded from `chilled_enemy_ids`).
- **Consequences:** Adding a third ability (Rootbind in M3) means a new `_cmd_*` branch, a def block,
  and events. The UI reads `get_ability_def` / `get_ability_cooldown_remaining` and binds hotkeys
  from the `ability_1..3` input actions; `test_m2_dusk_abilities` covers the rules.

## ADR-0014 — M2 art pass: in-house hand-authored SVG character sprites behind an ArtLibrary

- **Date:** 2026-12-18
- **Status:** Accepted (interim art; commissioned illustration still recommended before Steam)
- **Context:** The user asked for "real imaged characters" rather than M1's procedural primitives.
  Commissioning bespoke art is a funding/contract decision that is still open (`PLAN.md` §9), and
  the project has no external image assets or license obligations it wants to take on at this stage.
- **Decision:** Every slice flora and enemy gets a hand-authored vector illustration in
  `src/assets/art/` (`flora_<kind>.svg`, `enemy_<kind>.svg`; 15 files, 256×256 viewBox, ground
  contact at y ≈ 222 = `ArtLibrary.FOOT_RATIO`). Godot imports them as textures; `ArtLibrary`
  (`src/battle/art_library.gd`) loads/caches them by kind, owns per-kind drawn heights
  (`FLORA_HEIGHT`, `ENEMY_HEIGHT`), and returns `null` for missing kinds so the view falls back to
  `PlaceholderArt` without breaking gameplay. The view, card buttons, HUD ability buttons, the main
  menu cast row, and the level-select medallions all draw the same textures. Reach, projectiles,
  beams, pulser rings, hazards, boss telegraphs and weak-point glow stay procedural so gameplay
  information can never be hidden by an illustration.
- **Consequences:** The slice now has a cohesive illustrated cast with zero licensing debt, and the
  art can be replaced file-for-file with commissioned sprites at the same paths and pivot. It is
  still vector "storybook-flat" art, not the normal-mapped, hand-painted target of `ART_BIBLE.md`
  §4/§9 — that upgrade remains the main open art decision. `test_m2_integration` asserts every
  catalog kind resolves to a 256×256 texture so a missing import fails the suite.

## ADR-0015 — Procedural audio director (`Sfx` autoload) behind a null-safe `Audio` bridge

- **Date:** 2026-12-18
- **Status:** Accepted (interim audio; commissioned score/SFX still recommended before Steam)
- **Context:** The slice needed real feedback — planting, shooting, hits, waves, Dusk, boss, UI — and
  the game was silent in M1. Shipping borrowed sound files without a license log is not acceptable,
  and audio must not break headless tests where no autoload tree exists.
- **Decision:** `src/audio/sfx_director.gd` (autoload `Sfx`) synthesises every sound at runtime into
  cached 16-bit mono 22.05 kHz PCM `AudioStreamWAV`s — 46 named effects plus a looping 16-second
  music bed — with small SFX/UI player pools, a 28 ms duplicate-sound collapse, and runtime-created
  `Music` / `SFX` / `Ambience` / `UI` buses (the latter two routed to `SFX` so the existing
  `SettingsStore` bus volumes apply). Game code never touches `Sfx` directly: it calls the static
  `Audio.sfx / Audio.ui / Audio.music` helpers, which no-op when the director is absent (unit tests,
  tool scripts). Presentation maps sim events and input to sound names.
- **Consequences:** Zero audio files and zero licensing debt today; `test_m2_integration` checks the
  stream table, PCM format, caching, and looping music, and that the `Audio` bridge is null-safe.
  Swapping in recorded/commissioned audio later means replacing `get_stream` with resource loads
  while keeping the `Audio` call sites and sound names.

## ADR-0016 — M2 UI: responsive code-built HUD, level select scene, local progress store, launch hand-off

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** M1's HUD overflowed on the 8-card layout, the title screen launched straight into one
  battle, and there was no persistence between battles. The user reported the bottom-left card
  panel overflowing; the slice also needs results to feed the next level.
- **Decision:**
  - `BattleHud` remains code-built but computes the bottom bar from the card count
    (`_compute_bottom_layout`): card width `clamp((1920 − fixed) / n, 120, 204)`, tighter gaps for
    7–8 cards, a fixed minimum 360 px hint panel, and a greedy word-wrap auto-fit that shrinks the
    hint title (23→15 px) and body (20→13 px) to fit its panel. Cards show the ArtLibrary portrait,
    name, cost and cooldown veil; ability buttons show a drawn glyph, hotkey badge, cooldown ring/
    veil and targeting state; a boss bar, wave pips and Dusk chip were added.
  - `src/ui/level_select.tscn` (+ `level_select.gd`) is a new code-built scene listing the six
    Hearthgarden gardens as custom-drawn `LevelCard` buttons (blurb, flora/Gloam portrait medallions
    built from the catalog, terrain chips, best time/cleared state). The main menu now shows the
    cast row and opens level select ("Enter Hearthgarden").
  - `BattleLaunch` (`src/battle/battle_launch.gd`) is a tiny static hand-off: the selecting scene
    sets `BattleLaunch.level_id` (validated against the catalog, fallback 1-1) and changes to
    `battle.tscn`, which reads it on `_ready`. No autoload needed.
  - `ProgressStore` (`src/meta/progress_store.gd`) persists `cleared` and `best_seconds` per level
    in `user://progress.cfg` (ConfigFile, static API, corrupt/missing file reads as empty). Battles
    record a clear on victory; results show best time/new-best and offer "Next Garden →" when the
    catalog has a following level.
- **Consequences:** Layout is driven by card count rather than hand-placed constants; new card
  counts need only a check in `_compute_bottom_layout`. The scene files stay deliberately thin (one
  node + script) so they are easy to convert to authored scenes later. `ProgressStore` uses a
  deliberately simple single-file format for the slice; the versioned/atomic save service from
  `PLAN.md` §4.2 replaces it in M3. `test_m2_integration` covers the launches, progress store and
  catalog helpers; visual layout is verified by capture inspection, not automated.

## ADR-0017 — M2 verification: integration tests + extended capture modes; CI still unrun

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** The M2 additions include non-sim code (art loading, audio synthesis, progress store,
  launch hand-off, HUD) that the sim-only suites cannot see, and visual work needs a repeatable
  way to inspect frames without a human at the keyboard.
- **Decision:** Add `tests/unit/test_m2_integration.gd` for the non-sim pieces (ArtLibrary roster and
  texture sizes, SfxDirector stream table/format/looping, `Audio` null-safety, ProgressStore on a
  scratch file, BattleLaunch validation, seeds/next-level, ability UI metadata) while keeping the
  zero-dependency harness (ADR-0003 still stands: no scene-tree/input plugin needed yet).
  `tools/battle_capture.gd` gains modes `menu`, `levels`, `play`, `pause`, `target`, `dusk`, `night`,
  `boss`, `stagger`, `result` (optional level id), each fast-forwarding the sim with an event drain
  to reach the moment of interest, and `tools/slice_demo.gd` plays all six slice levels headlessly
  to guard the SliceBot baselines. `tools/check.ps1` adds the slice demo step.
- **Consequences:** The suite grew from 108 to 162 tests. Rendering at 60 fps on the UHD 770 during
  real play, external playtests, and the GitHub CI workflow remain open verification items for the
  gate in `PLAN.md` §6.1. (Git state: `main` tracks `origin/main` at a single M0-era commit
  `9a00b69`; all M1 and M2 changes are uncommitted, and no CI run has been confirmed.)

## ADR-0018 — Playtest round 2: intuition-first cues, cartoon art pass, themed light palette, six gardens

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** Second playtest feedback: (1) there was no obvious way to know which flora can hit
  Gloam Moths; (2) the game must read by intuition for players who won't stop to read during a
  fast wave; (3) the character sprites looked far below the genre benchmark; (4) the palette read
  as dark; (5) there were too few levels/spots/time-of-day; (6) audio and flow should feel more
  inviting.
- **Decision:**
  - **Flyer answer is procedural UI, not a rules text:** the golden wing mark
    (`PlaceholderArt.draw_wing_badge()`) is drawn on cards of flora where `FloraDef.hits_flyers()`
    is true (Twinbell, Heartroot — the only two), on flying enemies in the battle view (with a gold
    hover ring), and as a pulsing gold frame on air-capable cards while a flyer is alive; the first
    flyer in a level triggers a one-shot "Winged Gloam!" hint naming the answers. Dawnlance also
    hits flyers. The sim rules are unchanged; the cue is derived from the same predicate the sim
    uses, so it can never drift from the rules.
  - **Cartoon art pass:** all 15 SVGs redrawn in-house as bright storybook-cartoon characters
    (thick plum outlines `#2E1A3E`, big glossy eyes, rosy cheeks, saturated gradients, bright Gloam
    colours). Still hand-authored vector, not commissioned raster art — ADR-0014/0015 remain open.
  - **Themes:** `BattleView.THEMES` holds six time-of-day palettes (`meadow_morning`,
    `terrace_noon`, `grove_golden`, `pond_afternoon`, `orchard_evening`, `heartwood_night`); a level
    selects one with its `theme` key, listed with its `time_label` and accent colour
    (`M2Catalog.LEVEL_ACCENTS`) in the catalogue. Dusk/Deep Night overlays were lightened and the HUD
    panels moved to slate-teal; unaffordable cards dim at 36% instead of 56%.
  - **Six gardens:** added 1-4 Lilypond Crossing, 1-5 Ember Orchard, 1-6 Heartwood Midnight to
    `M2Catalog` (fixed seeds 1404/1505/1606, 8 waves each, terrain rows, both abilities), with
    terrain-aware plans in `slice_bot.gd`, baselines asserted in `test_m2_content.gd`, `SEEDS`
    entries in `tools/slice_demo.gd`, and a 3×2 compact-card grid in `level_select.gd`.
  - **Verification:** new `flyer` mode in `tools/battle_capture.gd`.
- **Consequences:** Adding a seventh garden needs a theme (or reuses `meadow_morning`), a bot plan,
  and a baseline update — the same pattern as 1-4…1-6. The wing mark is now the single visual
  language for "hits flyers" and must be kept for any future air-capable flora. Recorded art, an
  adaptive score, custom fonts and settings/gamepad remain future work; everything stays
  uncommitted on `main`.

## ADR-0019 — Lumen stars: visual-only fall and ground nook (playtest round 3)

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** Playtest feedback: Lumen stars were still hard to see, especially a Lanternbud's own
  star sitting on top of its golden bulb, and stars should drop from the top rather than appear on
  top of plants.
- **Decision:** Keep the simulation rules untouched (drop positions, RNG, TTL, all hashes
  unchanged) and fix it purely in presentation: `BattleLayout.drop_rest_pos()` places every star's
  resting spot at the lower-right ground nook of its plot (`DROP_REST_OFFSET`), never at the
  plant's centre. `SimLumenDrop` gains `source` and `source_flora_id` (spawn metadata, not hashed)
  so the view can tell the two origins apart: **sky stars** fall from the top of the playfield
  (`BattleLayout.drop_visual_pos()` / `drop_fall_progress()`, `DROP_FALL_TICKS` = 32 ticks, trail,
  shadow, landing burst); **Lanternbud stars** do not fall — they fade/pop in at their nook
  (`DROP_APPEAR_TICKS` = 18 ticks, grow-in with a sparkle ring). The view draws stars in a top pass
  after the Dusk/Deep Night tint and rain, as chunky outlined golden stars
  (`PlaceholderArt.draw_lumen_mote()`); click/hover detection in `battle.gd` uses
  `BattleLayout.drop_pos()` so input follows what is drawn.
- **Consequences:** No deterministic baseline changes. Any future drop-rendering or click code
  should call the `BattleLayout` helpers instead of `world_pos()` directly. The `motes` capture
  mode guards the look; `test_battle_layout` guards the geometry, fall and fade-in.

## ADR-0020 — Public Windows build as a single-file export on GitHub Releases

- **Date:** 2026-12-18
- **Status:** Accepted
- **Context:** People should be able to download and play the slice before Steam, without
  installing Godot or an installer. The repo is public; the owner asked for a zip on GitHub.
- **Decision:** Publish the Windows x64 build as a **GitHub Release asset**, never in the git
  tree. `export_presets.cfg` defines a "Windows Desktop" preset (x86_64, one `Gloamgarden.exe`
  with the PCK embedded, `tests/*` and `tools/*` excluded, icon and 0.3.0.0 version stamped via
  `modify_resources`). `tools/package_release.ps1` imports, runs `--export-release`, and zips the
  exe with `tools/release/HOW TO PLAY.txt`, `CREDITS.txt` and `Godot-License.txt` (Godot 4.8's
  full `COPYRIGHT.txt` — the engine's MIT license now ships with the build). `build/` and `dist/`
  stay git-ignored. Release tag = the `config/version` value (`v0.3.0-m2`).
- **Consequences:** A new public build = bump `config/version`, run the script, create a Release
  and attach the zip. Godot 4.8 export templates are a local prerequisite (installed under
  `%APPDATA%\Godot\export_templates\4.8.stable\`), not committed. The exe is unsigned, so
  SmartScreen shows "More info → Run anyway" until code signing is bought for Steam; a
  clean-machine run and in-game credits/license screen remain open (the license text ships as a
  file in the zip for now). In-game behaviour, sim rules and baselines are untouched.

## ADR-0021 — Playtest round 4 direction: loadout slots, enemy preview, time-of-day ladder, roster variety (planned)

- **Date:** 2026-12-18
- **Status:** Accepted — recorded in `PLAN.md`; implemented in the round-4 slice pass (see ADR-0022).
- **Context:** Owner direction after playing the slice: the game needs a clearer strategic
  pre-fight decision, a logical day→night progression, and more variety in flora and Gloam.
- **Decision (design, recorded in `PLAN.md` §2.6, §2.9, §2.10):**
  1. **Campaign time-of-day ladder** — daytime levels first, then golden hour, dusk, night, and so
     on; each biome covers one stretch of the day and its levels step forward through it; a
     level's place on the ladder sets its starting light and how long its in-battle Dusk cycle
     is. The slice's six labels currently put Golden Hour (1-3) before Afternoon (1-4) and will
     be reordered onto the ladder.
  2. **Pre-battle briefing with 6 empty loadout slots** — before each fight the player fills six
     slots from a selection of unlocked flora (default: pool ≥ 6, fill all 6, "Recommended"
     auto-fill for first-timers); the battle card bar becomes those 6 cards on `1`–`6`.
  3. **Enemy preview on the briefing screen** — every Gloam kind that can appear in that
     particular garden, generated from the level's wave data, with portraits and threat badges
     (Ground / Air / Armored / Burrower / Splitter / Boss) and a one-line answer cue.
  4. **Toughness and damage variety** — Gloam get a toughness class (Light → Standard → Tough →
     Fortified → Boss), a damage class (Bite / Rending / Siege / Spitter / Disruptor / Tunneller)
     and a movement type; flora get a damage band (Chip / Standard / Heavy / Siege) and delivery
     tags; every archetype has ≥ 2 answers in the full roster and each biome adds new class
     combinations (targets: 20 flora, 15 enemies + 5 bosses).
- **Consequences:** No code, data or hash changes in this round. The first implementation pass
  (next slice pass) adds the briefing scene, passes the chosen loadout into the sim's start
  command so it is hashed, converts the card bar to 6 slots, makes `SliceBot` fill its planned 6
  cards, re-pins tests/baselines, and reorders the slice's time-of-day labels. The 6-slot cap
  becomes the base rule for relics/upgrades later (a 7th slot is a possible rare reward).

## ADR-0022 — Round-4 slice pass: briefing scene, wave-driven enemy preview, ladder reorder, Fortified Cairnback

- **Date:** 2026-12-18
- **Status:** Accepted — implemented in the working tree (ahead of the published v0.3.0-m2 build).
- **Context:** Implements ADR-0021's first pass without touching the simulation rules
  (`SIM_VERSION` stays 3; `M1Catalog` untouched).
- **Decision:**
  1. **Loadout data lives in `M2Catalog`.** Every level config carries `card_pool` (the garden's
     unlocked selection) and a 6-card `loadout` = its recommended six. `level_pool(id)`,
     `default_loadout(id)`, `loadout_rejection(id, chosen)` (returns `&""` or one of
     `unknown_level / not_a_list / not_in_pool / duplicate / wrong_size`) and
     `resolve_loadout(id, chosen)` are the single source of truth; the briefing UI, `BattleLaunch`
     and `battle.gd` all go through them. Pools: 1-1 six (daylight six), 1-2 seven (+ Caltrop
     Creeper), 1-3…1-6 eight (full roster) with the core six recommended (Lanternbud, Thistle
     Slinger, Bramble Bulwark, Cinderbloom, Twinbell, Heartroot).
  2. **`BattleLaunch.launch(id, chosen = [])`** validates the choice and stores it (`loadout`
     stays empty for an invalid choice, which `current_loadout()` resolves to the recommended
     six). `battle.gd` copies the resolved six into `level_cfg["loadout"]` before constructing
     `BattleSim` — the sim already hashes `loadout`, so this pass needed no rule change. The briefing
     opens with six **empty** slots on every visit; "Next Garden" routes through the briefing;
     Retry keeps the chosen six. The card bar is those six cards (`1`–`6`).
  3. **Enemy preview is derived, never hand-listed.** `enemy_kinds_for(id)` collects kinds from
     the level's raw waves and returns them in `enemy_defs()` roster order; `enemy_preview(id)`
     adds name, def, `threat_badges()`, `default_answer_cue()`, toughness/damage/movement classes
     and `flying`. `EnemyDef` gains `answer_cue` plus the taxonomy helpers
     (`toughness_class`, `damage_class`, `movement_type`, `threat_badges`), with `Fortified` for
     non-charger armor ≥ 6 and HP ≥ 320.
  4. **Time-of-day ladder:** themes are renamed with their labels — `grove_afternoon` (1-3,
     bright blue-sky grove) and `pond_golden` (1-4, warm amber ponds) — so the six gardens read
     Morning → High Noon → Afternoon → Golden Hour → Evening → Midnight. No new palette code; the
     existing warm/cool theme bodies were swapped to the right gardens.
  5. **Cairnback** (`&"cairnback"`): reuse of the existing `walker` behaviour with high armor —
     no new sim code. 360 HP, armor 7, speed 2, damage 12 every 40 ticks; appears in 1-5 and 1-6
     waves 5–8; 16th hand-authored SVG (`enemy_cairnback.svg`, `ENEMY_HEIGHT` 132 px).
  6. **Briefing UI is one code-built Control** (`src/ui/briefing.tscn` is a one-node scene) with
     inner `SlotCard`, `RosterCard` and `EnemyRow` classes; public methods `pick`, `clear_slot`,
     `clear_loadout`, `autofill`, `chosen_loadout`, `can_start` let captures and future tests
     drive it without mouse input.
- **Consequences:** All six SliceBot baselines were re-pinned with the recommended six (they
  differ from the old fixed bars: e.g. 1-2 now starts without Heartroot, 1-4/1-5 without
  Frostfern); M1 baselines are unchanged. Unit tests cannot instantiate scenes (the runner runs
  in `SceneTree._init` where `root` is null), so briefing behaviour is covered by catalog /
  `BattleLaunch` / sim tests plus scene-load checks, and the rendered UI is verified by
  `tools/battle_capture.gd` (`briefing`, `briefing_partial`, `briefing_filled`, `cairn`) and
  `tools/check.ps1` headless boots. Adding a Gloam to waves automatically adds it to the
  briefing preview. The published release zip predates this pass until rebuilt.

## ADR-0023 — Round-5 slice pass: Spitter-class Gloam (Sporecap)

- **Date:** 2026-12-18
- **Status:** Accepted — implemented in the working tree (ahead of the published v0.3.0-m2 build).
- **Context:** Second roster-variety entry from the round-4 direction (PLAN §2.6, §10 item 6): the
  first Gloam whose threat is ranged (Spitter damage class). `SIM_VERSION` stays 3 — the change is
  additive and deterministic; 1-1, 1-2 and 1-3 baselines and the M1/greybox demos are untouched.
- **Decision:**
  1. **New `"spitter"` behaviour in `battle_sim.gd`** (no data-only reuse: the standoff needs a
     target check). It replaces `walker` movement only while a target is in range: a Spitter must
     be on the lawn (`pos_x < GRID_COLUMNS * 1000`, i.e. not on the mist road); its target is the
     **rightmost living non-hazard flora in its own lane at or ahead of it** with
     `enemy.pos_x - plant.pos_x <= attack_range`. With no target it walks as normal; with a
     target in range it stops and spits every `attack_interval_ticks`. It never bites and never
     switches to melee at the wall — without a target it simply keeps walking to the threshold.
  2. **Hazards are never targeted.** Caltrop Creeper is excluded from target selection (a Spitter
     won't stop to spit at ground thorns), but it is still a ground enemy in its column, so a
     Caltrop under its feet keeps dealing damage and chill (which also slows its approach; the
     chill tick parity means a chilled Spitter can stop 1 unit off the exact standoff distance).
  3. **Spit resolution is instant in the sim, animated in the view.** `_enemy_spit` applies
     `enemy.damage` to the plant in the same tick, emits `flora_hit` and the new `enemy_spat`
     event (`enemy_id, kind, lane, x, flora_id, target_kind, column, target_x, damage, hp`), and
     on a kill increments `flora_lost_count` and emits `flora_died` with `"reason": "spat"` and
     `"enemy_id"`. The glob flight is presentation only, like every other projectile/beam in the
     game. `BattleView` draws the arcing lime glob with droplet trail and splat ring, rears the
     Sporecap back on the throw, floats "Slimed!" on a spat-down plant, and plays the new
     `enemy_spit` procedural cue (`Sfx` director + `battle.gd` event map).
  4. **Sporecap** (`&"sporecap"`): **Tough × Spit × Ground** — 200 HP, speed 3, 16 damage every 60
     ticks, armor 0, `attack_range` 2200 (2.2 plots). It is the first entry with a non-zero
     `attack_range`; `EnemyDef` documents `attack_range` as the maximum distance to the target
     flora's plot centre, `damage_class()` returns `&"spit"`, `threat_badges()` appends
     `"Spitter"` (badge colour lime `Color(0.74, 1.0, 0.52, 0.96)`), and the default cue is
     "Stops out of reach and spits — wall up and out-range it with shooters." The 200 HP
     (rather than a 140 HP Standard body) was chosen from bot tuning: early 140 HP builds were
     shot down at the board edge by the bot's thistles before they ever reached standoff, so
     spats were rare; at 200 HP (Tough) a Sporecap lives long enough to spit, while a Bramble
     Bulwark still soaks 25 globs and a Caltrop thorns it down.
  5. **Wave placement is paired**: each Sporecap spawns 120–180 ticks after a same-lane
     Gloamling / Burrower / Bloater in the same wave, so the shield walks ahead and soaks
     thistles while the Sporecap stops and spits. Totals: **1-4 = 19**, **1-5 = 20**, **1-6 = 20**
     spawns, all in waves 5–8 (first Sporecaps in wave 5, the 240 s pre-Dusk wave). 1-1…1-3 are
     unchanged and contain no Sporecap.
  6. **Presentation:** 17th hand-authored SVG `src/assets/art/enemy_sporecap.svg`, `ENEMY_HEIGHT`
     110 px; title cast row shows nine Gloam and the main-menu blurb reads "Eight flora. Nine
     Gloam creatures…"; briefing `EnemyRow` drops to a 64 px tight layout (name 20, chips 3, cue
     36 at 13 px) when a garden previews 9 kinds so 1-6's nine rows fit, and the Sporecap cue is
     authored to wrap to 2 lines at that size.
- **Consequences:** Re-pinned SliceBot baselines (recommended six, all VICTORY): 1-4 tick 25020
  kills 134 lost 0 `4ee44542c00ce362`; 1-5 tick 26100 kills 147 lost 2 `0f6579f2eb23b0e6` (two
  flora slimed by Sporecaps — the first time the bot loses flora to a ranged attacker); 1-6 tick
  26619 kills 146 lost 1 `98a7e57164fafcd3` (lost 1 is the Stag charge). 1-1 `16630b2e6028e452`,
  1-2 `edc929020c5230fa`, 1-3 `af97749ecc55b32a`, M1 demo `7e8d6adb3b676355` and greybox
  `5737741cd5b69934` unchanged. Any future enemy with `attack_range > 0` must use the `spitter`
  behaviour (or a new one); `test_m2_content.gd` asserts no other enemy currently declares
  `attack_range` or the `spit` damage class. `tools/battle_capture.gd` gains a `sporecap` mode
  (1-5) and `_fast_forward(..., keep_last_events = true)` so the view plays the spit that
  stopped the fast-forward. 176 tests / 17,830 assertions; `check.ps1` green. The published
  release zip predates this pass until rebuilt.

## ADR-0024 — Linux export and the v0.3.1-m2 dual-platform release

- **Date:** 2026-12-18
- **Status:** Accepted — implemented and published (GitHub Release `v0.3.1-m2`).
- **Context:** Owner request: adapt the game to Linux and publish a Linux release ("let alone iOS
  for now"). The game is pure GDScript on Godot 4.8 Forward+ with no native extensions, so the
  engine's Linux x86_64 export template runs the same project data; the work is packaging,
  verification and release plumbing, not gameplay code.
- **Decision:**
  1. **Second export preset `Linux`** in `export_presets.cfg` (platform `Linux`, x86_64, PCK
     embedded, `tests/*,tools/*` excluded, output `build/linux/Gloamgarden.x86_64`). No game code
     was changed for Linux — there are no `OS.get_name()` branches or Windows paths in `src/`.
  2. **Linux archive is a `.tar.gz` with one top-level folder**
     (`Gloamgarden-v<version>-linux-x64/Gloamgarden.x86_64` + the three release docs), because a
     zip built with `System.IO.Compression` from a Windows build machine cannot carry Unix mode
     bits. `tools/package_release.ps1` creates it with the GNU tar shipped with Git for Windows
     (`--force-local --owner=0 --group=0 --numeric-owner --mode=755`, Git's `usr/bin` prefixed to
     `PATH` for gzip); Windows' bsdtar (System32 `tar.exe`) was tested and rejected — it stores
     `-rw-rw-rw-`, so players would have to `chmod +x` before running. `--force-local` is needed
     because GNU tar otherwise reads `C:\...` as a remote host. The Windows archive stays a flat
     zip (`Gloamgarden.exe` + docs), unchanged for existing users.
  3. **`tools/package_release.ps1 -Platform all|windows|linux`** (default `all`) exports and
     packages both builds in one run and checks only the export templates it needs
     (`windows_release_x86_64.exe`, `linux_release.x86_64`). A Linux machine is not needed to
     build the archive.
  4. **Version bumped to `0.3.1-m2`** (`project.godot`, `test_project_config.gd`, Windows resource
     `0.3.1.0`, release text headers) so the release tag differs from the stale `v0.3.0-m2` tag.
     **GitHub Release `v0.3.1-m2`** (tag on merged `main` after PR #3) carries both archives built
     from the same commit, so Windows and Linux players get the same game (briefing, Cairnback,
     Sporecap). The `v0.3.0-m2` release is deliberately left untouched as history.
  5. **`HOW TO PLAY.txt`** is shared by both archives and now gives Windows and Linux steps,
     the Vulkan driver note for Linux (Forward+ needs Vulkan: Intel/AMD Mesa or NVIDIA) and the
     Linux save path (`~/.local/share/godot/app_userdata/Gloamgarden/progress.cfg`).
- **Consequences:** Game data, sim rules, hashes and the 176 tests are unchanged apart from the
  version string. The Linux binary was verified under WSL2 Ubuntu: the `.tar.gz` extracts with
  `Gloamgarden.x86_64` at mode 755, and the binary boots the main-menu scene headless with exit 0
  and no script errors. Not yet verified: a windowed/Vulkan run on a physical Linux desktop or
  Steam Deck (no Linux GPU session was available on the build machine). Linux code signing is
  not set up. CI (`.github/workflows/ci.yml`) remains Windows-only headless checks; it does not
  build archives. Out of scope by owner direction: macOS and iOS.

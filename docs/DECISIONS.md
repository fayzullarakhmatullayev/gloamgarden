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

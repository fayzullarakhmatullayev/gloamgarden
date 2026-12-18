# Changelog

All notable changes to Gloamgarden are documented here. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions use SemVer.

## [Unreleased] — M0 Foundation (0.1.0-m0) — 2026-12-18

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

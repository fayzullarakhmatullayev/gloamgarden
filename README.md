# Gloamgarden

> *"Where the light takes root."*

A premium lane-defense game: cultivate luminous flora to hold back the Gloam in a hand-painted, living storybook garden at dusk. Built in **Godot 4.8** with typed **GDScript**, targeting **Windows / Steam** first.

**Status:** **M0 Foundation complete (2026-12-18).** The project boots clean, the deterministic simulation core is tested, and the first performance baselines are measured. Next: sign-off on the rules spec and style-frame brief, then **M1 "First Bloom"** (grid, Lumen, 4 flora, 3 enemies, waves, first greybox battle).

## Start here

| Document | What it covers |
|---|---|
| [`docs/PLAN.md`](docs/PLAN.md) | Master plan: vision, gameplay, art/audio direction, architecture, scope, roadmap, Steam launch plan, risks |
| [`docs/RULES_SPEC.md`](docs/RULES_SPEC.md) | Exact simulation rules and tick contract (M0 implemented; M1 planned) |
| [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) | Visual/audio north star, palette, shape language, style-frame brief |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | Architecture decision records (ADR-0001…0008) |
| [`docs/CREDITS.md`](docs/CREDITS.md) | Third-party asset and license log |
| [`CHANGELOG.md`](CHANGELOG.md) | What changed, verified results, known limitations |

## Quick start

Requires **Godot 4.8 stable** (installed at
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe`;
new terminals also have the `godot` / `godot_console` aliases).

```powershell
# Play the title screen
godot --path .

# Run every headless check (import, 57 tests, sim demo, sim tick benchmark)
powershell -ExecutionPolicy Bypass -File tools\check.ps1

# Individual checks
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tools/sim_demo.gd
godot --headless --path . --script res://tools/sim_bench.gd

# GPU render baseline (real window, 1920x1080, vsync off, ~10 s)
godot --path . res://src/dev/benchmark.tscn -- --duration=8

# Regenerate the input map in project.godot (only after editing tools/setup_input_map.gd)
godot --headless --path . --script res://tools/setup_input_map.gd
```

## M0 verification snapshot (2026-12-18)

| Check | Result |
|---|---|
| Headless import | Exit 0, no errors |
| Unit tests | **57/57 passed**, 11,032 assertions |
| Sim demo (75 s scripted battle, run twice) | Deterministic: hash `0fc56509ff97e3f7`; 5 Wardstones spent; lane 1 breached at tick 4224 |
| Sim tick benchmark (80 enemies, 5,000 ticks) | p99 **26 µs** vs 1,000 µs budget — PASS |
| Render baseline on Intel UHD 770 @ 1920×1080 | avg **62.7 fps**, 1% low **59.5 fps** — PASS, narrow headroom |
| Title screen boot | Exit 0, no errors; screenshot visually verified |

## Controls (M0 input map)

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Select flora card 1–8 | `1`–`8` | M2 |
| Heartwood abilities 1–3 | `Q`, `E`, `R` | M2 |
| Shovel | `X` | M2 |
| Toggle game speed | `Tab` | M2 |
| Cancel placement | Right mouse button | `B` |
| Pause | `Esc` | `Start` |
| Performance overlay (dev) | `F3` | — |

## What exists now

```text
project.godot              Godot 4.8 project (Forward+, 2D HDR, 1920x1080, Settings autoload, input map)
icon.svg                   Placeholder emblem
src/
  core/
    sim/                   Deterministic sim: BattleSim, SimRng (PCG32), SimGrid, entities, events, state hash
    settings/              SettingsStore (validated ConfigFile persistence)
    settings.gd            Settings autoload (load, auto-save, audio bus application)
  ui/                      main_menu.tscn / main_menu.gd (M0 placeholder title screen)
  vfx/shaders/             menu_background.gdshader, bench_orb.gdshader
  dev/                     benchmark.tscn / benchmark.gd (render baseline)
  content/ battle/ audio/ meta/ platform/   (empty placeholders for M1+)
assets/art/ audio/ fonts/  (empty — art/audio pipeline starts in M1/M2)
tests/
  run_tests.gd             Auto-discovering headless test runner
  framework/test_case.gd   Zero-dependency assertions
  unit/                    8 suites: rng, grid, movement, wardstones, lumen, determinism, settings, project config
tools/
  check.ps1                One-command local quality gate
  sim_demo.gd              Scripted headless battle + determinism self-check
  sim_bench.gd             Sim tick-time benchmark (budget: p99 <= 1,000 us)
  setup_input_map.gd       Regenerates [input] actions in project.godot
docs/                      PLAN, RULES_SPEC, ART_BIBLE, DECISIONS, CREDITS
.github/workflows/ci.yml   Headless CI on Windows (not yet triggered — repo not pushed)
```

## Roadmap in one line

**M0 Pre-production — done (technical)** → M1 Core prototype "First Bloom" (weeks 3–5) → **M2 Vertical slice gate (6–11)** → M3 Production (12–25) → M4 Beta & polish (26–31) → M5 Steam launch (32–34) → post-launch.

Open decisions waiting on you are listed in [`docs/PLAN.md`](docs/PLAN.md) §9 (art/audio sourcing, time commitment, budget, price, launch languages).

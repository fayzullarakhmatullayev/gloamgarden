# Gloamgarden — Simulation Rules Spec

**Version:** 1 (M0) · **Date:** 2026-12-18 · **Sim version constant:** `SimConstants.SIM_VERSION = 1`

This document is the rules contract for the deterministic battle simulation. If code and this
document disagree, that is a bug: fix one and record the change in `docs/DECISIONS.md`, bumping
`SIM_VERSION` whenever observable rules or state change.

> Implementation status: **§1–§6 are implemented and tested in M0.** **§7 is planned for M1** and
> is explicitly provisional.

---

## 1. Determinism contract

The simulation (`src/core/sim/`) is pure GDScript `RefCounted` logic. It must never read wall-clock
time, input devices, scene nodes, engine physics, or unseeded randomness. The presentation layer
drives it, never the reverse.

| Concern | Rule |
|---|---|
| Time | Integer ticks at a fixed **60 Hz**. One `BattleSim.tick()` = 1/60 s. Durations are integer tick counts. |
| Space | Integer fixed-point positions: **1 unit = 1/1000 of a grid column**. Speeds are units per tick. No floats in simulation state. |
| Randomness | Own **PCG32** generator (`SimRng`), seeded `(seed, stream)`. Engine RNG is forbidden inside the sim. |
| RNG consumption | Every random decision consumes draws in a documented, fixed order. A skipped decision (e.g. a Lumen spawn blocked by the drop cap) consumes **no** draws. |
| Commands | Enqueued between ticks, executed at the start of the next tick in **FIFO** order. Dictionaries are deep-copied on enqueue; callers cannot mutate queued or logged commands. |
| Iteration order | Enemies: spawn order. Lumen drops: spawn order. Wardstones: indexed by lane. All loops forward unless stated. No logic depends on `Dictionary` iteration order. |
| Events | Presentation-only output. The event queue is **not** part of state and never feeds back into logic. Draining (or not draining) events cannot change any future state. |
| Hashing | `get_state_hash()` returns 16 lowercase hex chars from two 32-bit FNV-1a lanes. Includes every field listed in §1.1. |
| Replay | `get_command_log()` records `{tick, command}` for every executed command, where `tick` is the tick during which it executed. A replay re-enqueues each command with `tick == t` immediately before calling `tick()` for that same `t`. |

Integer notes: GDScript `int` is signed 64-bit with wrapping arithmetic; `SimRng` masks to unsigned
32-bit values and performs logical (zero-filling) shifts explicitly. Hash math is masked to 32 bits
so hex formatting is stable.

### 1.1 State hash coverage

`SIM_VERSION`, `current_tick`, `lumen`, `lumen_collected_total`, `enemies_spawned`,
`enemies_removed`, `wardstones_triggered_count`, `is_lost`, `lost_tick`, `breached_lane`, next
entity/drop ids, spawn cursor, next Lumen spawn tick, RNG `state` and `inc`, every Wardstone
(`lane`, `armed`, `triggered_tick`), every active Lumen drop (`id`, `lane`, `pos_x`, `value`,
`spawn_tick`, `expires_tick`), every live enemy (`id`, `kind`, `lane`, `pos_x`, `hp`, `max_hp`,
`speed`), and every grid cell's terrain, followed by an `"END"` sentinel.

---

## 2. Coordinates and the grid

- **Lanes:** `0` (top) to `4` (bottom).
- **Columns:** `0` (left, garden side) to `8` (right, mist side).
- **`pos_x`:** 1/1000 column, measured from the left edge of column 0. Column `c` spans
  `[c * 1000, (c + 1) * 1000)`; its center is `c * 1000 + 500`.
  - Column centers: 500, 1500, 2500, … 8500.
  - `SPAWN_X = 9500` (on the mist road, just past the grid).
  - `THRESHOLD_X = 0` (garden steps / Wardstone line). The grid is `[0, 9000)`.
- Helpers in `SimConstants`: `column_center_x(c)`, `x_to_grid_column(x)` (`-1` outside the grid),
  `x_to_column(x)` (clamped, for view indexing), `seconds_to_ticks`, `ticks_to_seconds`.
- Enemies move **left**: `pos_x -= speed` each movement phase.

### 2.1 Terrain

Storage and plantability are implemented in M0 (`SimGrid`). Gameplay effects are listed for M1+.

| Id | Name | Plantable (general flora) | Planned effect (M1+) |
|---|---|---|---|
| 0 | `LOAM` | Yes | Default soil |
| 1 | `STONE` | No | Blocks burrowers; no planting |
| 2 | `POND` | No (aquatic flora only) | Ground enemies slowed; flyers unaffected |
| 3 | `SHADE` | Yes | Lumen production halved; Gloam enemies regenerate |
| 4 | `HIGH_GROUND` | Yes | Ranged flora +1 range and +15% projectile speed |

Unknown terrain ids and out-of-bounds writes are rejected (`set_terrain` returns `false`).
Out-of-bounds reads return `STONE` and are never plantable.

---

## 3. Tick order (M0 — exact)

`BattleSim.tick()`:

0. **Lost guard.** If `is_lost`, return immediately. Nothing changes (tick counter, RNG, entities).
1. **Advance clock.** `current_tick += 1`.
2. **Commands.** Pop and execute every queued command in FIFO order. Each executed command is
   appended to the command log as `{tick: current_tick, command}` *before* execution.
3. **Spawns.** Spawn every enemy spec whose `tick <= current_tick` (in sorted order, see §3.1).
   Spawn emits `enemy_spawned`. Newly spawned enemies **do** participate in phase 5 of the same tick.
4. **Lumen.**
   a. If enabled and `current_tick >= next_lumen_spawn_tick`: when a drop slot is free
      (`lumen_drops.size() < max_drops` and `max_drops > 0`), spawn a drop using the RNG order in
      §4. Then advance the schedule by one interval, whether or not a drop spawned.
   b. Remove every drop with `current_tick >= expires_tick`, emitting `lumen_expired`, preserving
      the order of survivors.
5. **Enemy movement.** Every live enemy moves left by its `speed` (including enemies spawned this
   tick). No per-tick movement events are emitted; presentation reads positions from state.
6. **Threshold resolution.** Repeatedly find the first live enemy in enemy-array order with
   `pos_x <= 0` and resolve it (§5) until none remain or `is_lost` becomes true.
7. **Compaction.** Remove dead enemies from the live array, preserving order.

`advance(n)` calls `tick()` up to `n` times and stops early if `is_lost` becomes true.

### 3.1 Spawn specs

Configured via `config.spawns`, an array of dictionaries:

| Key | Type | Default | Notes |
|---|---|---|---|
| `tick` | int | — (required, must be ≥ 1) | Tick on which the enemy spawns |
| `lane` | int | — (required, 0..4) | Out-of-range lane rejects the spec |
| `kind` | StringName | `"gloamling"` | Free-form identifier for views/balance |
| `x` | int | `9500` | Spawn position in 1/1000 columns |
| `speed` | int | `config.enemy_speed` (default 3) | Must be > 0 |
| `hp` | int | `100` | Must be > 0; `max_hp = hp` |

Specs are sorted by `tick`, with declaration order as a stable tiebreaker. Invalid specs are
skipped with a warning. Spawned enemies get ids `1, 2, 3, …` in spawn order.

---

## 4. Lumen

Lumen is the in-battle planting currency (`lumen`). Sky drops are the M0 source; producer flora
arrive in M1.

**Config defaults:** enabled, first tick 180 (3 s), interval 600 ticks (10 s), TTL 480 ticks (8 s),
value 25, max active drops 12.

- **Spawn:** consumes RNG in this exact order: `lane = next_int(5)`, then
  `column = next_int(9)`; `pos_x = column_center_x(column)`. A drop gets the next drop id
  (starting at 1), `spawn_tick = current_tick`, `expires_tick = current_tick + ttl`.
  Emits `lumen_spawned`.
- **Schedule:** `next_lumen_spawn_tick` starts at `first_tick` and advances by `interval` on every
  due tick, including ticks where the cap prevented a spawn. Skipped spawns consume no RNG.
- **Expiry:** after commands in the same tick, any drop with `current_tick >= expires_tick` is
  removed and emits `lumen_expired`. Because commands run in phase 2, a drop **can** still be
  collected on its expiry tick.
- **Collection:** command `{"type": "collect_lumen", "drop_id": <int>}`. If an active drop with
  that id exists, it is removed, `lumen += value`, `lumen_collected_total += value`, and
  `lumen_collected` is emitted. Otherwise nothing changes and `command_rejected` is emitted with
  `reason: "lumen_not_found"`.
- **Unknown command types** emit `command_rejected` with `reason: "unknown_command"`.

---

## 5. Wardstones, threshold, and breach

- Each lane owns one `SimWardstone` with `armed` (default `true`, overridable via
  `config.wardstones_armed`, an array of 5 bools), `triggered_tick` (starts `-1`), and
  `lane`. A disarmed Wardstone in M0 is simply dormant; charging mechanics are planned for M1.
- **Armed arrival:** the first live enemy in that lane with `pos_x <= 0` triggers the Wardstone:
  - `armed = false`, `triggered_tick = current_tick`, `wardstones_triggered_count += 1`.
  - Every live enemy in that lane is removed, regardless of its position in the lane.
  - Events, in order: `wardstone_triggered` (with the removed ids in enemy-array order), then one
    `enemy_removed` (`reason: "wardstone"`) per swept enemy in enemy-array order.
  - The battle continues; other enemies may still arrive this tick and are resolved in the same
    phase 6 loop, in enemy-array order.
- **Disarmed arrival (breach):** the arriving enemy is removed and the battle is **lost**:
  - `is_lost = true`, `lost_tick = current_tick`, `breached_lane = lane`, `enemies_removed += 1`.
  - Events, in order: `enemy_removed` (`reason: "breach"`), then `lane_breached`.
  - Resolution stops immediately. Enemies remaining on the field stay in the live array, frozen,
    because later ticks are no-ops due to the lost guard.
- **Loss is the only M0 end condition.** Win conditions arrive with waves in M1.

---

## 6. Events

Events are `SimEvent { type: StringName, tick: int, data: Dictionary }`, drained with
`drain_events()`.

| Type | When | `data` keys |
|---|---|---|
| `enemy_spawned` | Phase 3 | `enemy_id`, `kind`, `lane`, `x` (spawn position), `hp`, `speed` |
| `enemy_removed` | Phase 6 | `enemy_id`, `kind`, `lane`, `reason` (`"wardstone"` or `"breach"`) |
| `wardstone_triggered` | Phase 6 | `lane`, `trigger_enemy_id`, `enemy_ids` (Array[int], enemy-array order) |
| `lane_breached` | Phase 6 | `lane`, `enemy_id`, `kind` |
| `lumen_spawned` | Phase 4 | `drop_id`, `lane`, `x`, `value`, `expires_tick` |
| `lumen_collected` | Phase 2 | `drop_id`, `value`, `lumen` (new total), `lane`, `x` |
| `lumen_expired` | Phase 4 | `drop_id`, `lane`, `x` |
| `command_rejected` | Phase 2 | `type` (attempted command type), `reason`, plus context (`drop_id` for Lumen) |

---

## 7. Planned for M1 (provisional — not implemented)

The following is the intended shape of M1 so M0 code leaves room for it. Final rules must be
written here and covered by tests **before** the corresponding code merges.

- **Inserted tick phases (proposed):** commands (place/shovel/ability/collect) → spawns → flora
  updates (resource production, recharge, targeting, firing) → projectiles move and collide →
  enemy movement and attacks → status-effect ticks → threshold resolution → death/compaction →
  win check.
- **Placement:** `plant_flora {flora, lane, column}` requires in-bounds, plantable, unoccupied
  cell, enough Lumen, and a ready card. Costs and recharge are integer ticks.
- **Flora entities:** `id`, `kind`, `lane`, `column`, `hp`, `max_hp`, `recharge_ready_tick`,
  state timers. Occupied cells reject planting.
- **Targeting:** lane-based; the enemy nearest the threshold in the relevant lane(s) ahead of the
  flora; ties broken by enemy-array order.
- **Damage model:** integer damage to integer HP; deaths at `hp <= 0` during compaction with an
  `enemy_died` event. Armor may reduce frontal hits while lobbed attacks ignore it.
- **Status effects:** chill/slow takes the strongest active multiplier and refreshes duration
  (no stacking); other effects defined per flora.
- **Waves and win:** a wave director with spawn groups and rest periods; victory when all waves
  are finished and no live enemies remain. `is_won`, `won_tick`.
- **Speed toggle** changes how many sim ticks run per real second on the presentation side; it
  never changes tick rules.
- **Determinism:** all of the above stays integer-only and seeded; replay hashes must cover the
  new state.

---

## 8. Test coverage map (M0)

| File | Covers |
|---|---|
| `tests/unit/test_sim_rng.gd` | PCG32 reference vector, seed/stream behavior, bounds, uniformity sanity, state save/restore/clone |
| `tests/unit/test_sim_grid.gd` | Grid dimensions, terrain round-trip, rejection of bad writes, plantability, coordinate helpers |
| `tests/unit/test_battle_sim_movement.gd` | Spawn scheduling/tie stability, invalid specs, fixed-step movement |
| `tests/unit/test_wardstones.gd` | Trigger timing, lane-wide sweep, event order, same-tick multi-lane, disarmed breach, post-loss no-op |
| `tests/unit/test_lumen.gd` | Schedule, RNG order, TTL/expiry, collect semantics, expiry-tick grace, cap/zero-RNG skip, rejections |
| `tests/unit/test_determinism.gd` | Equal-seed equality, divergence, full replay from command log, hash sensitivity, log isolation, long run |
| `tests/unit/test_settings_store.gd` | Defaults, validation, clamping, signal behavior, save/load, corrupt/schema handling, reset |
| `tests/unit/test_project_config.gd` | Project identity, main scene, autoload, renderer/HDR baseline, input map bindings |

**Performance budget:** sim tick p99 ≤ 1,000 µs (plan §4.4). `tools/sim_bench.gd` is the
regression check; see `CHANGELOG.md` for the latest measured result.

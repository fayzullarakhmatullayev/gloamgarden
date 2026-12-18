# Gloamgarden — Simulation Rules Spec

**Version:** 3 (M2 "Vertical slice") · **Date:** 2026-12-18 · **Sim version constant:** `SimConstants.SIM_VERSION = 3`

This document is the rules contract for the deterministic battle simulation. If code and this
document disagree, that is a bug: fix one and record the change in `docs/DECISIONS.md`, bumping
`SIM_VERSION` whenever observable rules or state change.

> Implementation status: **§1–§12 are implemented and tested in M2.** Everything in this document
> describes shipped simulation behaviour; anything planned for later milestones lives in
> `docs/PLAN.md`, not here.
>
> **What changed from v2 (M1):** terrain effects; the Dusk cycle; the chill status; flora target
> range; four new flora behaviours (`twin_shooter`, `pulser`, `hazard`, `beam`); four new enemy
> behaviours (`flyer`, `burrower`, `bloater`, `charger` mini-boss with a state machine, weak point
> and summons); pending children (splits, summons); Heartwood abilities (`dawnlance`, `raincall`);
> new events; extended state hash. M1 configs (no terrain rows, no dusk, no abilities) behave as
> before, except that projectile-armed flora now respect `BASE_TARGET_RANGE` (§5.5).
>
> **Addendum (round-5 slice pass, 2026-12-18):** a sixth M2 enemy behaviour, `spitter` (§5.11,
> Sporecap), with `EnemyDef.attack_range`, the `enemy_spat` event and the `"spat"` `flora_died`
> reason. The change is additive — no existing level, definition, RNG draw order or hash field
> changed — so `SIM_VERSION` stays **3** and the 1-1 … 1-3 baselines are unchanged.

---

## 1. Determinism contract

The simulation (`src/core/sim/`) is pure GDScript `RefCounted` logic. It must never read wall-clock
time, input devices, scene nodes, engine physics, or unseeded randomness. The presentation layer
drives it, never the reverse.

| Concern | Rule |
|---|---|
| Time | Integer ticks at a fixed **60 Hz**. One `BattleSim.tick()` = 1/60 s. Durations are integer tick counts. |
| Space | Integer fixed-point positions: **1 unit = 1/1000 of a grid column**. Speeds are units per tick. No floats in simulation state. |
| Randomness | Own **PCG32** generator (`SimRng`), seeded `(seed, stream)`. Engine RNG is forbidden inside the sim. The only RNG consumer is the sky Lumen drop (lane, then column). |
| RNG consumption | Every random decision consumes draws in a documented, fixed order. A skipped decision (e.g. a Lumen spawn blocked by the drop cap) consumes **no** draws. |
| Commands | Enqueued between ticks, executed at the start of the next tick in **FIFO** order. Dictionaries are deep-copied on enqueue; callers cannot mutate queued or logged commands. |
| Iteration order | Enemies, flora, projectiles, Lumen drops, pending children: array order (creation / scheduling order). Wardstones: indexed by lane. All loops forward unless stated. No logic depends on `Dictionary` iteration order. |
| Events | Presentation-only output. The event queue is **not** part of state and never feeds back into logic. Draining (or not draining) events cannot change any future state. |
| Hashing | `get_state_hash()` returns 16 lowercase hex chars from two 32-bit FNV-1a lanes. Includes every field listed in §1.1. |
| Replay | `get_command_log()` records `{tick, command}` for every executed command, where `tick` is the tick during which it executed. A replay re-enqueues each command with `tick == t` immediately before calling `tick()` for that same `t`. |

Integer notes: GDScript `int` is signed 64-bit with wrapping arithmetic; `SimRng` masks to unsigned
32-bit values and performs logical (zero-filling) shifts explicitly. Hash math is masked to 32 bits
so hex formatting is stable. Interpolated lobber positions use integer division toward zero
(`(impact_x - start_x) * progress / total`), keeping all state integral. All M2 multipliers use
integer arithmetic: chill `speed * 2 / 3` (min 1), moonlit chill `chill * 3 / 2`, pond `speed / 2`
(min 1), high-ground direct speed `speed * 23 / 20` (never below base), high-ground lobbed flight
`flight * 20 / 23` (min 1), weak point `raw * 3 / 2`, Raincall heal `max_hp * percent / 100` (min 1).

### 1.1 State hash coverage

`SIM_VERSION`, `current_tick`, `lumen`, `lumen_collected_total`, `enemies_spawned`,
`enemies_removed`, `enemies_killed`, `wardstones_triggered_count`, `flora_planted_count`,
`flora_lost_count`, `projectiles_fired_count`, `is_lost`, `lost_tick`, `breached_lane`, `is_won`,
`won_tick`, next entity/drop/flora/projectile ids, spawn cursor, next Lumen spawn tick, RNG `state`
and `inc`; `_dusk_tick`, `_deep_night_tick`, the current Dusk phase (`get_dusk_phase()`),
`_next_pending_order`; every pending child (`resolve_tick`, `order`, `kind`, `lane`, `pos_x`,
`wave_index`, `parent_id`); every offered ability in definition order (name and ready tick); the
loadout in order with each card's ready tick; every wave (`index`, `start_tick`, `total_spawns`,
`spawned`, `alive`, `started`, `cleared`); every Wardstone (`lane`, `armed`, `triggered_tick`);
every active Lumen drop (`id`, `lane`, `pos_x`, `value`, `spawn_tick`, `expires_tick`); every flora
(`id`, `kind`, `lane`, `column`, `pos_x`, `hp`, `max_hp`, `alive`, `attack_cooldown`,
`produce_timer`, `alt_adjacent`, `charge_timer`); every projectile (`id`, `kind`, `lane`, `pos_x`,
`start_x`, `impact_x`, `speed`, `damage`, `source_flora_id`, `target_id`, `flight_ticks_left`,
`total_flight_ticks`, `splash_radius`, `ignores_armor`, `hits_air`, `is_lobbed`); every enemy
(`id`, `kind`, `lane`, `pos_x`, `hp`, `max_hp`, `speed`, `damage`, `attack_interval_ticks`,
`attack_cooldown`, `armor`, `wave_index`, `alive`, `behavior`, `flying`, `spawn_tick`,
`chill_ticks_left`, `burrow_used`, `boss_state`, `boss_phase`, `boss_timer`,
`boss_summon_timer`); and every grid cell's terrain, followed by an `"END"` sentinel.

---

## 2. Coordinates and the grid

- **Lanes:** `0` (top) to `4` (bottom).
- **Columns:** `0` (left, garden side) to `8` (right, mist side).
- **`pos_x`:** 1/1000 column, measured from the left edge of column 0. Column `c` spans
  `[c * 1000, (c + 1) * 1000)`; its center is `c * 1000 + 500`.
  - Column centers: 500, 1500, 2500, … 8500.
  - `SPAWN_X = 9500` (on the mist road, just past the grid).
  - `THRESHOLD_X = 0` (garden steps / Wardstone line). The grid is `[0, 9000)`.
- Helpers in `SimConstants`: `column_center_x(c)`, `flora_contact_x(c)` (`c * 1000 + 750`,
  see §5.3), `x_to_grid_column(x)` (`-1` outside the grid), `x_to_column(x)` (clamped, for view
  indexing), `seconds_to_ticks`, `ticks_to_seconds`.
  Constants: `PROJECTILE_HIT_RADIUS = 200`, `PROJECTILE_DESPAWN_X = 10200`,
  `BASE_TARGET_RANGE = 8000`, `HIGH_GROUND_RANGE_BONUS = 1000`, `HIGH_GROUND_SPEED_NUM = 23`,
  `HIGH_GROUND_SPEED_DEN = 20`, `CHILL_SPEED_NUM = 2`, `CHILL_SPEED_DEN = 3`,
  `MOONLIT_CHILL_NUM = 3`, `MOONLIT_CHILL_DEN = 2`, `POND_SPEED_DIVISOR = 2`,
  `SHADE_REGEN_INTERVAL_TICKS = 20`, `SHADE_REGEN_AMOUNT = 1`, `DEEP_NIGHT_SPEED_BONUS = 1`,
  `WEAK_POINT_DAMAGE_NUM = 3`, `WEAK_POINT_DAMAGE_DEN = 2`, and the phase constants
  `DUSK_GOLDEN_HOUR = 0`, `DUSK_DUSK = 1`, `DUSK_DEEP_NIGHT = 2`.
- Enemies move **left**: `pos_x -= speed` each movement step. Projectiles move **right**.

### 2.1 Terrain

The grid stores one terrain id per cell. Default is all-`LOAM`. `config.terrain_rows` (§3) loads a
5×9 layout from single-character codes (`.`/`L` = loam, `S` = stone, `P` = pond, `D` = shade,
`H` = high ground; `SimGrid.terrain_from_char`, table `SimGrid.TERRAIN_CHARS`). A missing, short or
malformed layout simply leaves those cells as `LOAM`. Unknown terrain ids and out-of-bounds writes
are rejected (`set_terrain` returns `false`); out-of-bounds reads return `STONE`.

| Id | Name | Plantable (general flora) | Effect (M2) |
|---|---|---|---|
| 0 | `LOAM` | Yes | Default soil |
| 1 | `STONE` | No (`not_plantable`) | Purely defensive soil: stops Burrowers from tunnelling past the blocker directly to its right (§5.9); the Rootbound Stag's charge still hits flora on stone |
| 2 | `POND` | No (`not_plantable`) | Ground enemies (non-flying) standing on the cell move at `max(speed / 2, 1)`; flyers and the charge path are subject to the same movement function (§5.10) |
| 3 | `SHADE` | Yes | A Lanternbud on shade produces `max(value / 2, 1)` per drop; ground enemies standing in a shade cell heal `+1 HP` every 20 ticks (ticks where `current_tick % 20 == 0`) up to `max_hp` |
| 4 | `HIGH_GROUND` | Yes | Projectile-armed flora (shooter, twin shooter, lobber) gain `+1000` target range and faster projectiles: direct shots `max(speed * 23 / 20, speed)`, lobbed flight `max(flight * 20 / 23, 1)` |

Precise timing for the terrain effects is given in the relevant behaviour sections (§5.4–§5.10).
Rule queries made with an enemy's position (`_terrain_at_x`) treat any position outside the grid
(column `-1`, e.g. the mist road or the garden steps) as `LOAM`, so ponds, shade and high ground
only apply while the entity is actually inside a matching cell.

---

## 3. Configuration

`BattleSim.new(seed, config)` accepts these keys (all optional):

| Key | Default | Meaning |
|---|---|---|
| `rng_stream` | `0` | PCG32 stream passed to `SimRng` |
| `enemy_speed` | `3` | Fallback speed for enemy kinds with no `EnemyDef` and no spec override |
| `starting_lumen` | `0` | Initial `lumen` |
| `wardstones_armed` | all `true` | Array of 5 bools (missing entries default to `true`) |
| `flora_defs` | `M1Catalog.flora_defs()` | `Dictionary[StringName, FloraDef]` |
| `enemy_defs` | `M1Catalog.enemy_defs()` | `Dictionary[StringName, EnemyDef]` |
| `loadout` | `M1Catalog.default_loadout()` | Ordered card list (StringName); duplicates are dropped; empty/missing uses the default |
| `lumen_enabled` | `true` | Whether sky drops spawn (producer drops still work and still expire when `false`) |
| `lumen_first_tick` | `180` | Tick of the first sky drop (≥ 1) |
| `lumen_interval_ticks` | `600` | Ticks between sky-drop schedule slots (≥ 1); scaled by the Dusk cycle (§6) |
| `lumen_ttl_ticks` | `480` | Lifetime of every Lumen drop, sky and producer (≥ 1) |
| `lumen_value` | `25` | Value of a sky drop |
| `lumen_max_drops` | `12` | Active-drop cap; `0` blocks all Lumen spawning |
| `spawns` | `[]` | Raw spawn specs (§3.1) |
| `waves` | `[]` | Wave definitions (§7) |
| `terrain_rows` | `[]` | Optional 5-row array of 9-character terrain codes (§2.1) |
| `dusk_tick` | `0` | First tick of Dusk; `<= 0` disables the Dusk cycle (always Golden Hour) |
| `deep_night_tick` | `0` | First tick of Deep Night; `<= 0` (or `<= dusk_tick`) means Dusk lasts to the end |
| `abilities` | `{}` | Ability definitions by name (StringName key): `dawnlance`, `raincall` (§9). Unknown keys are ignored; empty/missing means no abilities are offered |

### 3.1 Spawn specs (raw and inside waves)

Each spawn entry uses:

| Key | Type | Default | Notes |
|---|---|---|---|
| `tick` | int | — (required for raw spawns, ≥ 1) | Raw spawns: tick on which the enemy spawns. Wave spawns use `delay` instead. |
| `delay` | int | `0` | Wave spawns only: spawn tick = `start_tick + delay`; negative delays are skipped |
| `lane` | int | — (required, 0..4) | Out-of-range lane rejects the spec |
| `kind` | StringName | `"gloamling"` | Enemy definition key |
| `x` | int | `9500` | Spawn position in 1/1000 columns |
| `speed` | int | def speed, else `config.enemy_speed` | Must be > 0 |
| `hp` | int | def `max_hp`, else `100` | Must be > 0; `max_hp = hp` |
| `damage` | int | def damage, else `10` | Must be ≥ 0 |
| `attack_interval_ticks` | int | def interval, else `30` | Must be > 0 |
| `armor` | int | def armor, else `0` | Must be ≥ 0 |

A spec is rejected (skipped with a warning) when its tick < 1, lane is out of range, or any of the
numeric constraints above is violated. Unknown kinds are allowed and fall back to the defaults
above (unknown kinds have behavior `"walker"`, `flying = false`). All spawns (raw and wave) share
one queue sorted by `tick`, with insertion order as the stable tiebreaker. Spawned enemies get ids
`1, 2, 3, …` in spawn order; raw spawns carry `wave_index = 0`, wave spawns carry their 1-based wave
number.

At spawn the enemy copies `behavior` and `flying` from its `EnemyDef` (when one exists), sets
`spawn_tick = current_tick`, `chill_ticks_left = 0`, `burrow_used = false`; a `charger` starts in
`BOSS_WALK`, phase 1, with `boss_timer = max(def.first_charge_ticks, 0)` and
`boss_summon_timer = max(def.summon_interval_ticks, 0)`.

---

## 4. Tick order (v3 — exact)

`BattleSim.tick()`:

0. **Finished guard.** If `is_lost` or `is_won`, return immediately. Nothing changes.
1. **Advance clock.** `current_tick += 1`.
2. **Dusk transition.** Compute the phase from the new clock (§6). If it differs from the previous
   phase, remember it and emit `dusk_changed {phase, name, tick}`. Runs before commands.
3. **Commands.** Pop and execute every queued command in FIFO order. Each executed command is
   appended to the command log as `{tick: current_tick, command}` *before* execution, whether it
   succeeds or is rejected.
   - `collect_lumen {drop_id}` — §6.
   - `plant_flora {flora, lane, column}` — §5.1.
   - `shovel {lane, column}` — §5.2.
   - `use_ability {ability, lane?}` — §9.
   - Anything else emits `command_rejected` with `reason: "unknown_command"`.
4. **Wave starts.** For every wave not yet started with `start_tick <= current_tick`, in wave
   order: mark `started = true` and emit `wave_started`.
5. **Spawns.**
   1. Due **pending children** (Bloater splits, Stag summons) with `resolve_tick <= current_tick`,
      in scheduling order: remove from the pending list, resolve a throwaway spec (kind, lane,
      `pos_x`), attach the child's `wave_index` and `parent_id`, and spawn it. A child whose spec
      resolves invalid is silently dropped.
   2. **Regular spawns:** every queued spec whose `tick <= current_tick`, in sorted order. Each
      spawn emits `enemy_spawned` (and increments the owning wave's `spawned` and `alive`
      counters). Newly spawned enemies **do** participate in phases 7–10 of the same tick.
6. **Lumen.** Sky drop (if enabled, due, and under the cap), then expiry of every drop at its TTL,
   in the order and with the RNG rules of §6.
7. **Flora update.** Snapshot the flora array, then for each live flora in array order:
   - decrement `attack_cooldown` by 1 if it is > 0;
   - run its behaviour: producer (§5.4), shooter (§5.5), twin shooter (§5.8), lobber (§5.6),
     pulser (§5.8), hazard (§5.8), beam (§5.8); a blocker does nothing.
   Flora act **before** enemies in the same tick.
8. **Projectiles.** Snapshot the projectile array, then for each live projectile in array order:
   move/resolve direct shots (§5.5) or advance/resolve lobbed shots (§5.6). Projectiles act
   **before** enemies in the same tick.
9. **Enemies.** Snapshot the enemy array, then for each live enemy in array order:
   - decrement `attack_cooldown` by 1 if it is > 0;
   - **shade regeneration:** if `hp < max_hp`, the enemy is not flying, `current_tick % 20 == 0`,
     and the terrain at `(lane, x_to_grid_column(pos_x))` is `SHADE`, heal `+1 HP` (capped at
     `max_hp`). The check uses the position at the start of this enemy's update;
   - **act by behavior:** a `flyer` always moves left by its effective speed (§5.10) and never
     engages or bites; a `charger` runs its state machine (§5.10); a `spitter` stops out of melee
     reach and spits at the front flora in its lane (§5.11); every other enemy is a ground walker
     (§5.3, §5.9);
   - if `chill_ticks_left > 0`, decrement it by 1 (so a chill applied during the flora phase of
     this tick already slowed this movement and lasts through this tick).
10. **Threshold resolution.** Repeatedly find the first live enemy in enemy-array order with
    `pos_x <= 0` and resolve it (§8) until none remain or `is_lost` becomes true.
11. **Compaction.** Remove dead flora, projectiles, and enemies from their live arrays, preserving
    order. (Any dead entity that should already have been removed is dropped here.)
12. **Wave progress.** If the battle was lost this tick, skip. Otherwise mark cleared waves, emit
    `wave_cleared`, and if every wave is cleared set `is_won = true`, `won_tick = current_tick`,
    emit `battle_won` (§7).

`advance(n)` calls `tick()` up to `n` times and stops early once `is_finished()` is true. Both a
win and a loss freeze the simulation; later ticks are guaranteed no-ops.

---

## 5. Flora, cards, and combat

### 5.1 Planting and cards

Command: `{"type": "plant_flora", "flora": <StringName>, "lane": <int>, "column": <int>}`.
Validation runs in this exact order; the first failing check rejects the command with
`command_rejected {type: "plant_flora", reason, flora, lane, column}` and changes nothing:

1. `unknown_flora` — `flora` is not in the flora definitions.
2. `not_in_loadout` — `flora` is not one of the battle's cards.
3. `out_of_bounds` — lane/column outside the 5×9 grid.
4. `not_plantable` — terrain at the cell refuses general flora (`STONE`, `POND`).
5. `cell_occupied` — a live flora already stands on the cell.
6. `card_recharging` — `current_tick < card_ready_tick[kind]`.
7. `not_enough_lumen` — `lumen < def.cost`.

`get_plant_rejection(kind, lane, column)` returns `&""` when planting would succeed, otherwise the
same reason code (it is the single source of truth for both command validation and UI previews).

On success:

- `lumen -= def.cost`; `card_ready_tick[kind] = current_tick + def.recharge_ticks`.
- A new flora gets the next flora id (starting at 1) and is appended to the live array with
  `lane`, `column`, `pos_x = column_center_x(column)`, `hp = max_hp = def.max_hp`,
  `attack_cooldown = 0`, `produce_timer = first_produce_ticks` for producers (`-1` otherwise),
  `alt_adjacent = false`, and `charge_timer = current charge duration` for beam flora (`0`
  otherwise).
- `flora_planted_count += 1`; emit `flora_planted`.

Each card has one global recharge timer per battle (there is a single copy of each card; planting
repeatedly is limited by recharge, not by card counts). Cooldown remaining for the UI is
`max(card_ready_tick[kind] - current_tick, 0)`. A newly planted flora may act on the planting tick
(step 3 runs before phase 7).

### 5.2 Shovel

Command: `{"type": "shovel", "lane": <int>, "column": <int>}`. If no live flora stands on the
cell, emit `command_rejected {type: "shovel", reason: "no_flora", lane, column}`. Otherwise the
flora is removed: `alive = false`, `flora_lost_count += 1`, and
`flora_removed {flora_id, kind, lane, column, x, reason: "shovel"}` is emitted. **No Lumen is
refunded and the card timer is untouched.** The cell becomes plantable again immediately (next
tick).

### 5.3 Enemy engagement and bites

- **Engageable flora:** let `c = x_to_grid_column(enemy.pos_x)` (the column containing the
  enemy's position, `-1` outside the grid). The enemy engages the live flora on its own lane and
  column `c` iff `c >= 0` and `enemy.pos_x <= flora_contact_x(c)` (`c * 1000 + 750`, the right
  edge of the column's bite zone) **and the flora on that cell is not a ground hazard** (Caltrop
  Creeper never blocks, is never bitten, and flyers ignore the cell entirely).
- **Movement (ground walkers):** in phase 9, an enemy that is not engaged moves left by its
  effective speed (§5.10) and then checks engagement again at its new position. A moving step can
  therefore put an enemy into contact with a flora on the same tick (blocking it); once in contact
  it stops.
- **Bite:** an engaged enemy with `attack_cooldown <= 0` sets `attack_cooldown =
  max(attack_interval_ticks, 1)`, deals `damage` to the flora (`hp = max(hp - damage, 0)`), and
  emits `flora_hit`. If the flora reaches 0 HP it is marked dead (`alive = false`),
  `flora_lost_count += 1`, and `flora_died {..., reason: "eaten", enemy_id}` is emitted. The
  enemy does not move on a tick in which it bites.
- The cooldown ticks down by 1 at the start of each enemy phase, so with interval `I` an enemy
  that stays engaged bites every `I` ticks. An enemy whose target dies resumes moving on the next
  tick (unless another flora blocks it).
- Dead flora stay in the array until phase 11 compaction; other enemies in the same tick's
  snapshot skip them because they are no longer alive.

### 5.4 Producer (Lanternbud)

`produce_timer` starts at `def.first_produce_ticks` when planted and is decremented by 1 in the
flora phase on every tick (including the planting tick). When it reaches 0:

- If the active-drop cap blocks a spawn (`lumen_max_drops <= 0` or `lumen_drops.size() >=
  lumen_max_drops`), the timer is held at `1` and retried on the next tick (no RNG, no event).
- Otherwise a drop spawns at the flora's `pos_x`/`lane` with `value = def.produce_value` (halved
  on `SHADE`: `max(value / 2, 1)`), TTL `lumen_ttl_ticks`, source `"lanternbud"`,
  `source_flora_id = flora.id`; the event is `lumen_spawned` with `source` and `source_flora_id`.
  The timer resets to `max(def.produce_interval_ticks, 1)`.

Producer drops share the active-drop cap and the TTL/expiry rules with sky drops.

### 5.5 Shooter and direct projectiles (Thistle Slinger)

- **Targeting:** when `attack_cooldown <= 0`, the shooter picks the live enemy on its own lane with
  `flora.pos_x < enemy.pos_x <= flora.pos_x + 8000` (inclusive; `+1000` on `HIGH_GROUND`) that has
  the **smallest `pos_x`** (nearest the threshold / closest to the garden). Ties keep the earlier
  enemy in array order. Flyers are skipped unless the flora's definition has `hits_air`. No target
  → nothing happens and the cooldown is not started.
- **Firing:** creates a direct projectile with `start_x = pos_x = flora.pos_x + 120`,
  `speed = max(def.projectile_speed * 23 / 20, def.projectile_speed)` when the flora stands on
  `HIGH_GROUND` (otherwise `def.projectile_speed`), `damage`, `ignores_armor`, `hits_air`,
  `source_flora_id`, `target_id` (informational for direct shots), `is_lobbed = false`. Sets the
  flora's cooldown to `max(attack_interval_ticks, 1)`, increments `projectiles_fired_count`, emits
  `projectile_fired`.
- **Flight and hit (phase 8):** `pos_x += speed`. Then the first live enemy, in enemy-array order,
  on the same lane with `abs(pos_x - enemy.pos_x) <= PROJECTILE_HIT_RADIUS (200)` — skipping
  flyers when `shot.hits_air` is false — is hit. On a hit the projectile dies,
  `projectile_impact {..., hit_enemy_ids: [id], is_lobbed: false}` is emitted, and damage is
  applied (§5.7). If nothing is hit and `pos_x > PROJECTILE_DESPAWN_X (10200)` the projectile is
  removed silently. Projectiles never hit the flora that fired them and ignore dead enemies.
- Projectile motion does not use RNG; a shot's outcome depends only on state, never on its
  `target_id` (which is why two shooters aiming at the same target still resolve by geometry).

### 5.6 Lobber and lobbed projectiles (Cinderbloom)

- **Targeting:** identical to shooters (§5.5): nearest-to-threshold live enemy in its own lane
  ahead of the flora within the range above, ties by array order; flyers are skipped
  (`hits_air = false`). Facing still comes from its own lane; the splash is what crosses lanes.
- **Firing:** creates a lobbed projectile with `start_x = pos_x = flora.pos_x`,
  `impact_x = target.pos_x`, `total_flight_ticks = flight_ticks_left =
  max(def.flight_ticks * 20 / 23, 1)` when the flora stands on `HIGH_GROUND` (otherwise
  `max(def.flight_ticks, 1)`), `splash_radius`, `ignores_armor`, `hits_air = false`, `target_id`.
  Sets the cooldown and emits `projectile_fired {..., impact_x, flight_ticks, is_lobbed: true}`.
- **Flight (phase 8, each tick):**
  1. If `target_id != -1` and that enemy is still live, `impact_x = target.pos_x` (it tracks the
     target; if the target dies or leaves, the last known `impact_x` is kept).
  2. `flight_ticks_left -= 1`.
  3. `pos_x = start_x + (impact_x - start_x) * (total - max(flight_ticks_left, 0)) / total`
     (integer division; presentation interpolates the arc).
  4. If `flight_ticks_left <= 0`, resolve immediately.
- **Impact resolution:** the projectile dies and hits **every live enemy** in the enemy array
  (any lane, ground only — flying enemies are skipped) with `abs(enemy.lane - shot.lane) <= 1`
  and `abs(enemy.pos_x - impact_x) <= splash_radius` — both bounds inclusive; the splash is
  centered on `impact_x`, the lane band is the lobber's lane ±1. `projectile_impact {...,
  hit_enemy_ids, is_lobbed: true}` is emitted first with the targets in enemy-array order, then
  damage (§5.7) is applied to each target in that same order.

### 5.7 Damage, armor, the weak point, and Bloater splits

`_damage_enemy(enemy, raw, ignores_armor, source_kind, source_flora_id)`:

- Dead enemies are ignored (returns 0).
- **Weak point:** if the enemy is a `charger` in state `BOSS_STAGGERED`, `raw = raw * 3 / 2`
  (integer division) and armor is ignored.
- `absorbed = 0` if `ignores_armor` or `armor <= 0`, else
  `min(armor, max(raw - 1, 0))`. Armor is a flat per-hit reduction that can never reduce a hit
  below 1 damage.
- `amount = max(raw - absorbed, 1)`; `enemy.hp = max(enemy.hp - amount, 0)`.
- Emits `enemy_hit {enemy_id, kind, lane, x, amount, raw_damage, armor_absorbed, weak_point, hp,
  source, source_flora_id}` where `raw_damage` is the (possibly weak-point-boosted) raw value and
  `source` is the projectile kind or source name (`"thistle"`, `"petal"`, `"ember"`, `"caltrop"`,
  `"beam"`, `"dawnlance"`, …).
- If `hp <= 0`: `alive = false`, `enemies_killed += 1`, `enemies_removed += 1`, the owning wave's
  `alive` counter is decremented, and `enemy_died {enemy_id, kind, lane, x, source,
  source_flora_id}` is emitted. Then **Bloater split** is evaluated (below). Dead enemies are
  skipped by later hits in the same tick (for example by a second splash target or a later
  Dawnlance target) and removed in phase 11 compaction.
- Otherwise, if the enemy is a `charger` with `boss_phase < 2` and `hp * 2 <= max_hp`, it enters
  phase 2 (§5.10).

**Bloater split (`_maybe_split_bloater`).** Applies only to `bloater` enemies whose definition has
`split_count > 0`. **No split** when the enemy is chilled at the moment of death
(`chill_ticks_left > 0`) or when it was killed within `quick_kill_ticks` of spawning
(`current_tick - spawn_tick < quick_kill_ticks`). Otherwise `split_count` children of kind
`split_kind` are scheduled through the pending-children queue (§7): the i-th child spawns in the
parent's lane at `parent.pos_x + (-120 if i is even else +120)`, `split_delay_ticks` after the
current tick, with the parent's `wave_index` and `parent_id`. The parent's wave immediately gains
+`split_count` on `total_spawns`, and `enemy_split {enemy_id, kind, lane, x, resolve_tick,
children}` is emitted with `resolve_tick = current_tick + max(split_delay_ticks, 0)`.

### 5.8 M2 flora behaviours

All behaviours run in phase 7 after `attack_cooldown` has been decremented.

**Twin shooter (Twinbell).** The flag `alt_adjacent` names the *preferred* firing lane: `false` =
own lane, `true` = adjacent lane. When `attack_cooldown <= 0`:

1. Let `max_x = flora.pos_x + 8000` (`+1000` on `HIGH_GROUND`).
2. If the preferred side is the **own lane** (`alt_adjacent == false`), look for the nearest
   target there with `flora.pos_x < pos_x <= max_x` (flyers allowed — `hits_air = true`).
3. If no target was found yet (preferred adjacent, or own lane empty), scan the adjacent lanes in
   the order `lane - 1`, then `lane + 1` (skipping out-of-range lanes). Pick the candidate with
   the smallest `pos_x`; ties keep the lower lane index (strict `<`). That lane becomes the firing
   lane.
4. If still no target and the preferred side was adjacent (`alt_adjacent == true`), fall back to
   the own lane.
5. If there is still no target: nothing happens and the cooldown is not started.
6. Fire a direct shot (`petal`) in the chosen lane with the same flight rules as §5.5, set the
   cooldown, then set `alt_adjacent = (lane_fired == flora.lane)` — i.e. the flag becomes `true`
   only when the shot was fired in the flora's own lane, which makes the next preferred lane the
   adjacent side. The flag therefore flips each time it fires in its preferred lane and stays
   `false` while it is firing only into adjacent lanes.

**Pulser (Frostfern).** When `attack_cooldown <= 0`, it pulses immediately and sets the cooldown
to `max(attack_interval_ticks, 1)` (it pulses on a fixed cadence, even with no targets). Chill
duration = `def.chill_ticks`, or `(chill_ticks * 3) / 2` when `is_after_dusk()`. It chills every
live, **non-flying** enemy (array order) whose lane is within ±1 of the plant's lane and whose
column `x_to_grid_column(enemy.pos_x)` is within ±1 of the plant's column (enemies outside the
grid have column `-1` and are skipped). The mini-boss is immune (§5.10). `flora_pulsed` is always
emitted: `{flora_id, kind, behavior: "pulser", lane, column, x, radius_lanes: 1,
radius_columns: 1, chill_ticks, hit_enemy_ids}`.

**Hazard (Caltrop Creeper).** When `attack_cooldown <= 0`, it looks for live, non-flying enemies
in its own lane with `column * 1000 <= pos_x < (column + 1) * 1000` (the whole cell). If there are
none, it stays armed and nothing happens (no cooldown, no event). Otherwise it sets the cooldown
to `max(attack_interval_ticks, 1)` and:

1. Applies chill `def.chill_ticks` to every target that accepts it (Boss immune), collecting ids;
2. Emits `flora_pulsed {flora_id, kind, behavior: "hazard", lane, column, x, radius_lanes: 0,
   radius_columns: 0, chill_ticks, hit_enemy_ids}` where `hit_enemy_ids` lists **all** ground
   targets in the cell (whether or not the chill was accepted);
3. Deals `def.damage` to each target in enemy-array order (`ignores_armor = def.ignores_armor`,
   `source = def.projectile_kind` when set, else the flora kind, `source_flora_id = plant.id`).

Caltrop never blocks movement (§5.3) and is never bitten or charged by a walker; it does not
target flyers. It can be flattened by a Stag charge like any other flora.

**Beam (Heartroot).** `charge_timer` counts down by 1 each tick while `> 0`. A charge that starts
(on planting, or when a beam fires) gets `def.dusk_charge_ticks` if `is_after_dusk()` and that
value is `> 0`, otherwise `def.charge_ticks`; a charge already in progress when Dusk falls keeps
its current countdown. When `charge_timer == 0` (including on the tick it reaches 0), the flora
collects every live enemy ahead in its own lane with `enemy.pos_x > flora.pos_x` — **ground and
flying**. If there are none, it waits (stays at 0, ready) without firing. Otherwise it starts the
next charge and emits `beam_fired {flora_id, kind, lane, column, x, hit_enemy_ids}`, then deals
`def.beam_damage` to each target in enemy-array order with `ignores_armor = def.ignores_armor`
(true for Heartroot; the weak point stack applies), `source = def.projectile_kind` (`"beam"`),
`source_flora_id = plant.id`.

### 5.9 Burrower tunnel

A `burrower` is an ordinary ground walker (§5.3) with one extra ability. When it engages a flora
that is a **blocker** and `burrow_used == false`:

- Let `dest = blocker.column - 1`. If `dest >= 0` and the terrain at `(lane, dest)` is `STONE`,
  the tunnel is **blocked**: the burrower stays engaged and behaves as a normal walker (it may
  bite the blocker).
- Otherwise it tunnels **once**: `burrow_used = true`, `pos_x -= 1000` (passing the blocker's
  whole column in one action; no bite and no normal movement that tick), and
  `enemy_burrowed {enemy_id, kind, lane, x, flora_id, column}` is emitted with `x` = the new
  position and `column` = the blocker's column. It continues walking from the new position on
  later ticks. A tunnel that lands at `pos_x <= 0` is resolved by the threshold in the same tick.
- The tunnel check runs both before movement (already engaged at the start of the tick) and after
  the movement step brings the burrower into contact.
- Only blockers (`behavior == "blocker"`) can be tunnelled; other flora are bitten normally, and
  ground hazards never engage at all.

### 5.10 Effective movement speed and the Rootbound Stag (`charger`)

**Effective speed (`_enemy_move_speed(enemy, base)`):** applied in this exact order:

1. If the current phase is **Deep Night** and the enemy is not a `charger`: `speed += 1`.
2. If the enemy is not flying and the terrain at `(lane, x_to_grid_column(pos_x))` — the position
   **before** the move — is `POND`: `speed = max(speed / 2, 1)`.
3. If `chill_ticks_left > 0`: `speed = max(speed * 2 / 3, 1)`.
4. Result is `max(speed, 1)`.

Flyers move by this same function every enemy phase (they ignore ponds and bites; Deep Night and
chill still apply, so a chilled Gloam Moth flies at 2/3 speed).

**Chill (`_apply_chill(enemy, ticks)`):** ignores dead enemies and `ticks <= 0`; **chargers are
immune** (returns false). Otherwise `chill_ticks_left = max(chill_ticks_left, ticks)` — refresh,
never stack — and returns true. The status is counted down in phase 9 (§4).

**Charger state machine (`_update_charger`).** `phase_two = boss_phase >= 2`.

| State | Behaviour |
|---|---|
| `BOSS_WALK` (0) | Decrement `boss_timer` if `> 0`. Engage/move/bite like a ground walker (the boss's base speed; Deep Night and chill do not apply). If `boss_timer <= 0`: enter `BOSS_TELEGRAPH` with `boss_timer = max(telegraph_ticks_p2 if phase_two else telegraph_ticks, 1)` and emit `boss_telegraph` |
| `BOSS_TELEGRAPH` (1) | `boss_timer -= 1`; when `<= 0` enter `BOSS_CHARGE` and emit `boss_charge_started` (`speed` = the charge speed for the current phase). The boss does not move or bite while winding up |
| `BOSS_CHARGE` (2) | Move left by `_enemy_move_speed(max(charge_speed_p2 if phase_two else charge_speed, 1))` (ponds still halve the charge; Deep Night and chill do not apply). Let `c = x_to_grid_column(pos_x)`; if `c >= 0` and `pos_x <= flora_contact_x(c)` and a live flora occupies `(lane, c)`, that flora is struck (below). No bite; the charge continues on later ticks until it strikes a flora |
| `BOSS_STAGGERED` (3) | `boss_timer -= 1`; when `<= 0` return to `BOSS_WALK` with `boss_timer = max(charge_cooldown_ticks_p2 if phase_two else charge_cooldown_ticks, 0)`. Does not move or bite |

The boss's first wind-up is `first_charge_ticks` after spawning; after each stagger it walks for
`charge_cooldown_ticks` before the next telegraph.

**Charge impact (`_boss_impact`):** the boss enters `BOSS_STAGGERED` with
`boss_timer = max(stagger_ticks, 1)`; the struck flora loses `charge_damage` HP and `flora_hit` is
emitted (with `enemy_id`). If that destroys it: `alive = false`, `flora_lost_count += 1`, and
`flora_died {..., reason: "stampede", enemy_id}` is emitted. Then `boss_impact {enemy_id, kind,
lane, x, flora_id, column, destroyed, stagger_ticks, phase}` and `boss_staggered {enemy_id, kind,
lane, x, duration_ticks}` are emitted. While staggered the boss takes weak-point damage (§5.7).

**Phase 2:** triggered once, from `_damage_enemy`, when `hp > 0` and `hp * 2 <= max_hp`. Sets
`boss_phase = 2`, emits `boss_phase_changed {enemy_id, kind, lane, x, phase: 2, hp, max_hp}`, then
(if `summon_count > 0`) performs an immediate summon and resets `boss_summon_timer =
summon_interval_ticks`. Phase 2 uses `telegraph_ticks_p2`, `charge_speed_p2`,
`charge_cooldown_ticks_p2` and enables summons.

**Summons:** while `phase_two`, `summon_count > 0` and `summon_interval_ticks > 0`,
`boss_summon_timer` counts down by 1 in **every** state at the end of the charger's update; when
it reaches 0 it is reset to `summon_interval_ticks` and `summon_count` enemies of `summon_kind`
are scheduled through the pending-children queue with delay 0, at `pos_x = SPAWN_X`, in the
adjacent lanes `lane - 1`, `lane + 1` alternating by index (edge lanes send all summons to their
single adjacent lane; a boss with no adjacent lane uses its own). They spawn in phase 5 of the
next tick and join the boss's wave. Summons already scheduled still resolve if the boss dies.

### 5.11 Spitter (`spitter` — Sporecap)

- **Nature:** a ground Gloam that never bites. Its only attack is a **spore glob** thrown at flora
  at range; it still moves by `_enemy_move_speed` (§5.10 — Deep Night, pond and chill all apply
  to its walking) and still takes shade regeneration and Caltrop hazards like any ground enemy.
- **Target (`_spitter_target`):** `null` unless `def.attack_range > 0` **and the spitter is on the
  lawn** — `enemy.pos_x < GRID_COLUMNS * 1000` (9000); a spitter on the mist road walks in first.
  Otherwise the target is the live flora on the spitter's own lane with the **largest `pos_x`**
  (the rightmost / front-most toward the Gloam) among those satisfying `plant.pos_x <=
  enemy.pos_x` (at or ahead of the spitter) and `enemy.pos_x - plant.pos_x <= attack_range`
  (inclusive). Ground hazards (`behavior == "hazard"`, i.e. Caltrop Creeper) are **excluded as
  targets**; they still occupy their cell and are hit by the hazard rules of §5.8. Ties cannot
  occur (one flora per cell).
- **Update (`_update_spitter`, phase 9):** evaluate the target at the current position. If there
  is none, the spitter moves left by its effective speed and the target is evaluated again at the
  new position. Then, if a target exists **and** `attack_cooldown <= 0`, it spits
  (`_enemy_spit`). It does not move on a tick in which it spits; with a target in range it never
  moves. There is no melee fallback: if no non-hazard flora is in range it simply keeps walking
  (and reaches the threshold if nothing stops it).
- **Spit (`_enemy_spit`):** sets `attack_cooldown = max(attack_interval_ticks, 1)`, then applies
  `enemy.damage` **immediately** in the same tick: `plant.hp = max(plant.hp - damage, 0)`, emits
  `flora_hit {..., damage, hp, enemy_id}` and then `enemy_spat {enemy_id, kind, lane, x, flora_id,
  target_kind, column, target_x, damage, hp}`. Armor does not apply to flora (none have armor).
  If `hp <= 0`: `alive = false`, `flora_lost_count += 1`, and `flora_died {..., reason: "spat",
  enemy_id}` is emitted. There is no projectile entity in the sim and no RNG draw; the arc drawn
  by `BattleView` is presentation only and resolves nothing. A chilled or slowed spitter still
  spits on its normal `attack_interval_ticks` cadence (chill affects movement only).
- **Ordering:** the cooldown is decremented at the start of the enemy's phase update (§4 phase 9),
  exactly like bites, so a spitter that stays on target with interval `I` spits every `I` ticks
  and its first spit can land on the tick the target enters range. Dead flora are skipped by
  later spitters in the same tick (snapshot `alive` check).

---

## 6. Lumen and the Dusk cycle

Lumen is the in-battle planting currency (`lumen`). Sources: sky drops and Lanternbud drops.

- **Dusk phases:** with `dusk_tick > 0`: `current_tick < dusk_tick` → Golden Hour (`0`);
  `dusk_tick <= current_tick < deep_night_tick` → Dusk (`1`); `current_tick >= deep_night_tick`
  (when `deep_night_tick > 0`) → Deep Night (`2`). `get_dusk_phase()`, `get_dusk_phase_name()`
  (`"golden_hour"`, `"dusk"`, `"deep_night"`), and `is_after_dusk()` (phase ≥ Dusk) expose this.
  `dusk_changed {phase, name, tick}` is emitted in phase 2 of the tick the phase changes.
- **Sky spawn (phase 6):** if enabled and `current_tick >= next_lumen_tick`: when a drop slot is
  free (`lumen_max_drops > 0` and `lumen_drops.size() < lumen_max_drops`), consume RNG in this
  exact order: `lane = next_int(5)`, then `column = next_int(9)`; spawn at
  `pos_x = column_center_x(column)` with `value = lumen_value`, TTL `lumen_ttl_ticks`,
  `source = "sky"`, `source_flora_id = 0`. The schedule then advances by one **Dusk-adjusted**
  interval on **every** due tick, including ticks where the cap prevented a spawn:
  `lumen_interval_ticks` in Golden Hour, `max(interval * 3 / 2, 1)` at Dusk,
  `interval * 2` at Deep Night (the phase at the moment the slot is processed). Skipped spawns
  consume **no** RNG and emit no event.
- **Identifiers and TTL:** every drop (sky or producer) gets the next drop id (starting at 1),
  `spawn_tick = current_tick`, `expires_tick = current_tick + lumen_ttl_ticks`. The drop also
  records `source` (`"sky"` or `"lanternbud"`) and `source_flora_id` as spawn-time metadata (not
  part of the state hash) so presentation can show sky stars falling from the top while Lanternbud
  stars fade in beside the plant. Emission is
  `lumen_spawned {drop_id, lane, x, value, expires_tick, source, source_flora_id}`.
- **Expiry (phase 6, after the sky-spawn step):** every drop (sky and producer alike, even when
  `lumen_enabled` is false) with `current_tick >= expires_tick` is removed with `lumen_expired
  {drop_id, lane, x}`, preserving survivor order. Because commands run in phase 3, a drop **can**
  still be collected on its expiry tick.
- **Collection:** command `{"type": "collect_lumen", "drop_id": <int>}`. If an active drop with
  that id exists, it is removed, `lumen += value`, `lumen_collected_total += value`, and
  `lumen_collected {drop_id, value, lumen, lane, x, expires_tick}` is emitted. Otherwise nothing
  changes and `command_rejected {type: "collect_lumen", reason: "lumen_not_found", drop_id}` is
  emitted.
- **Cap:** `lumen_max_drops` limits the number of active drops from all sources. A value of `0`
  disables Lumen spawning entirely (sky drops are skipped; producers hold at timer 1 and retry).

---

## 7. Waves, pending children, and win condition

- **Definitions:** `config.waves` is an array of `{start_tick: int ≥ 1, spawns: Array}`. Each spawn
  entry is a spawn spec (§3.1) with a non-negative `delay` instead of `tick`; its spawn tick is
  `start_tick + delay`. Entries with a negative delay, invalid specs, waves with `start_tick < 1`,
  non-array/empty spawn lists, or waves with no valid spawns are skipped with a warning.
- **Wave records:** valid waves are numbered `1..N` in declaration order. Each wave dictionary is
  `{index, start_tick, total_spawns, spawned, alive, started, cleared}`. `spawned` counts enemies
  of that wave that have spawned; `alive` counts live enemies of that wave that are still on the
  field (incremented at spawn; decremented when an enemy dies, is swept by a Wardstone, or leaves
  the field by breaching). `total_spawns` starts as the number of valid wave spawns and is raised
  immediately whenever pending children (Bloater splits, Stag summons) are scheduled for that
  wave, so a wave can never clear while children are still pending.
- **Wave start (phase 4):** when `current_tick >= start_tick` and not yet started, the wave is
  marked `started` and `wave_started {wave_index, total_waves, enemy_count, start_tick}` is
  emitted. Spawns due on that same tick follow immediately in phase 5.
- **Wave cleared (phase 12):** for each started, uncleared wave in order: when `spawned >=
  total_spawns` and `alive <= 0`, mark `cleared = true` and emit
  `wave_cleared {wave_index, total_waves}`. A wave can be cleared on the same tick its last enemy
  dies. Waves may overlap; each is evaluated independently.
- **Victory:** if every wave is cleared, `is_won = true`, `won_tick = current_tick`, and
  `battle_won {tick, waves}` is emitted. Victory is evaluated in the same tick as the final
  `wave_cleared`. The simulation is frozen from the next tick onward (the finishing tick's events
  are all still emitted in order).
- **Defeat takes precedence:** if a breach (§8) occurred this tick, phase 12 is skipped entirely,
  so a lost battle never emits `wave_cleared` or `battle_won` on that tick.
- **Levels with no waves:** `battle_won` never fires; the battle runs until lost or until the
  caller stops ticking (keeps M0-style configs working).
- **Status helper:** `get_wave_status()` returns `{}` when there are no waves, otherwise
  `{total, cleared_count, active_index, next_index, next_in_ticks}` where `active_index` is the
  1-based number of the first started, uncleared wave (`0` if none), `next_index` is the 1-based
  number of the first unstarted wave (`0` if none), and `next_in_ticks` is its countdown
  (`-1` when there is no next wave). Precise timing rules live here; the helper is display sugar.

The M1 greybox level `M1Catalog.greybox_level()` — "Hearthgarden — First Bloom (Greybox)" — uses
the default M1 loadout, 150 starting Lumen, the M1 catalogue and enemy definitions, sky Lumen
first due at tick 180 and then every 480 ticks (TTL 600, value 25, cap 12), no terrain layout, no
Dusk cycle and no abilities, and 4 waves starting at ticks 1200, 2700, 4500, and 6600 with 4, 6,
8, and 10 spawns (28 total). The three M2 slice levels are listed in §10.4.

---

## 8. Wardstones, threshold, and breach

- Each lane owns one `SimWardstone` with `armed` (default `true`, overridable via
  `config.wardstones_armed`, an array of 5 bools), `triggered_tick` (starts `-1`), and `lane`.
  A disarmed Wardstone is dormant; Wardstones are one-shot per battle and never recharge.
- **Armed arrival:** the first live enemy in that lane with `pos_x <= 0` triggers the Wardstone:
  - `armed = false`, `triggered_tick = current_tick`, `wardstones_triggered_count += 1`.
  - Every live enemy in that lane is removed, regardless of its position in the lane; each swept
    enemy decrements its wave's `alive` counter (if it belongs to a wave) and counts toward
    `enemies_removed` (not `enemies_killed`). Pending children are not swept.
  - Events, in order: `wardstone_triggered {lane, trigger_enemy_id, enemy_ids}`, then one
    `enemy_removed {enemy_id, kind, lane, reason: "wardstone"}` per swept enemy, both in
    enemy-array order.
  - The battle continues; other enemies may still arrive this tick and are resolved in the same
    phase 10 loop, in enemy-array order. A Wardstone sweep can clear a wave and win the battle in
    phase 12 of the same tick.
- **Disarmed arrival (breach):** the arriving enemy is removed and the battle is **lost**:
  - `is_lost = true`, `lost_tick = current_tick`, `breached_lane = lane`, `enemies_removed += 1`,
    and the enemy's wave `alive` counter is decremented.
  - Events, in order: `enemy_removed {..., reason: "breach"}`, then `lane_breached {lane,
    enemy_id, kind}`.
  - Resolution stops immediately; remaining enemies stay in the live array, frozen. Phase 12 is
    skipped (defeat precedence, §7).
- Both `is_won` and `is_lost` freeze the simulation (§4 step 0).

---

## 9. Heartwood abilities

Abilities are configured per level through `config.abilities` (see `M2Catalog.abilities()`).

**Command:** `{"type": "use_ability", "ability": <StringName>, "lane": <int>?}`. Validation, in
order — the first failure emits `command_rejected {type: "use_ability", reason, ability, lane}` and
changes nothing:

1. `unknown_ability` — the name is not in `config.abilities`.
2. `ability_not_ready` — `current_tick < ability_ready_tick[ability]`.
3. `invalid_lane` — the ability is `dawnlance` and `lane` is outside `0..4`.

On success `ability_ready_tick[ability] = current_tick + max(cooldown_ticks, 0)`, then the
ability resolves immediately in the command phase (phase 3):

**Dawnlance** (`cooldown_ticks = 2700` = 45 s, `damage = 150`, `ignores_armor = true`).
Collects every live enemy on `lane` (ground and flying, any position, including enemies on the
mist road); if there are none it still fires and starts its cooldown. Emits `ability_used
{ability: "dawnlance", lane, hit_enemy_ids, damage, cooldown_ticks}`, then damages each collected
enemy in enemy-array order through `_damage_enemy` (`source = "dawnlance"`, `source_flora_id = 0`;
a staggered Stag takes the ×1.5 weak point). Enemies already killed by an earlier target's death
effects are skipped.

**Raincall** (`cooldown_ticks = 3600` = 60 s, `heal_percent = 35`, `chill_ticks = 240` = 4 s).
First heals every live flora with `hp < max_hp`, in flora-array order: `heal = max(max_hp *
heal_percent / 100, 1)`, `hp = min(hp + heal, max_hp)`; if any HP was restored, emits
`flora_healed {flora_id, kind, lane, column, x, amount, hp}` for that flora. Then, in enemy-array
order, calls `_apply_chill(enemy, chill_ticks)` on every live enemy and collects the ids that
accepted (the Stag is immune and is not listed). Finally emits `ability_used {ability: "raincall",
healed_flora_ids, chilled_enemy_ids, chill_ticks, cooldown_ticks}` (after all `flora_healed`
events).

**Queries:** `has_ability(name)`, `get_ability_def(name)` (`{}` when not offered),
`get_ability_ready_tick(name)`, `get_ability_cooldown_remaining(name)` (0 when ready, `-1` when
the level does not offer the ability).

---

## 10. M2 content catalogue (`M2Catalog`)

`M2Catalog.flora_defs()` extends `M1Catalog.flora_defs()` (the M1 greybox catalogue is unchanged;
the slice's Cinderbloom costs 175 instead of 150 and has an updated description).
`M2Catalog.enemy_defs()` extends `M1Catalog.enemy_defs()`.

### 10.1 Flora

| Card (loadout order) | Kind | Behaviour | Cost | Recharge | HP | Stats |
|---|---|---|---|---|---|---|
| Lanternbud | `lanternbud` | producer | 50 | 450 (7.5 s) | 40 | 25 Lumen first at 480 ticks (8 s), then every 840 ticks (14 s); half (min 1) on shade |
| Thistle Slinger | `thistle_slinger` | shooter | 100 | 300 (5 s) | 80 | 20 dmg every 84 ticks (1.4 s); projectile `thistle`, speed 45/tick, flat armor applies, ground only, range 8000 |
| Bramble Bulwark | `bramble_bulwark` | blocker | 50 | 450 (7.5 s) | 400 | no attack; soaks bites; the only flora a Burrower can tunnel under |
| Cinderbloom | `cinderbloom` | lobber | 175 | 720 (12 s) | 80 | 45 dmg every 180 ticks (3 s); projectile `ember`, 60-tick flight, splash radius 900 (lanes ±1), ignores armor, ground only |
| Frostfern | `frostfern` | pulser | 125 | 600 (10 s) | 80 | every 180 ticks (3 s): chill 150 ticks (2.5 s; 225 = 3.75 s after Dusk) to ground Gloam in the 3×3 patch around it |
| Twinbell | `twinbell` | twin_shooter | 150 | 480 (8 s) | 80 | 18 dmg every 90 ticks (1.5 s); projectile `petal`, speed 45/tick, alternates own/adjacent lane, `hits_air = true`, flat armor applies, range 8000 |
| Caltrop Creeper | `caltrop_creeper` | hazard | 75 | 450 (7.5 s) | 60 | sits in its cell; when a ground enemy is inside the cell: 8 dmg (`source: "caltrop"`, armor applies) + chill 45 ticks (0.75 s) to every ground enemy there, then 30-tick (0.5 s) cooldown; never blocks, never hit by flyers |
| Heartroot | `heartroot` | beam | 300 | 1200 (20 s) | 160 | 120 dmg to every enemy ahead in its lane (ground + flyers, ignores armor, weak point applies) every 420 ticks (7 s) of charge, or 300 ticks (5 s) when the charge begins at/after Dusk; waits fully charged until a target exists |

High-ground rules for ranged flora (shooter, twin shooter, lobber) are in §2.1 and §5.5–§5.6.

**Flyer answers (`FloraDef.hits_flyers()`).** Only **Twinbell** (direct shots, `hits_air = true`)
and **Heartroot** (piercing beam) can hit Gloam Moths; every other flora is ground-only. The battle
UI makes this intuitive without reading: their cards wear a **golden wing mark** (and pulse a gold
frame while any living flyer is on the field), Gloam Moths carry the same wing badge above them with
a golden hover ring on the ground beneath them, and the first flyer of each level raises a one-time
"Winged Gloam!" hint that names the wing-marked cards in the current loadout.

### 10.2 Gloam creatures

| Enemy | Kind | Behaviour | HP | Speed | Hit | Interval | Armor | Notes |
|---|---|---|---|---|---|---|---|---|
| Gloamling | `gloamling` | walker | 100 | 3 | 10 | 30 | 0 | — |
| Skitter | `skitter` | walker | 60 | 6 | 6 | 20 | 0 | — |
| Barkback | `barkback` | walker | 220 | 2 | 14 | 36 | 5 | — |
| Gloam Moth | `gloam_moth` | flyer | 50 | 5 | 5 | 24 | 0 | `flying = true`; never bites or blocks; only Twinbell petals, Heartroot beams and Dawnlance can hit it; Raincall and Frostfern cannot chill it (Caltrop never targets it) |
| Burrower | `burrower` | burrower | 140 | 3 | 8 | 30 | 0 | tunnels once under the first blocker unless `STONE` lies directly beyond it (§5.9) |
| Bloater | `bloater` | bloater | 130 | 2 | 6 | 40 | 0 | on death splits into 2 `gloamling` 30 ticks later unless chilled or killed < 60 ticks after spawning (§5.7) |
| Sporecap | `sporecap` | spitter | 200 | 3 | 16 (spit) | 60 | 0 | **Tough × Spit × Ground** (added in the round-5 slice pass; waves 5–8 of 1-4, 1-5 and 1-6 — 19 / 20 / 20 spawns): stops 2.2 plots out (`attack_range = 2200`) and spits at the rightmost non-hazard flora in its lane; never bites; hazards are not targeted but still damage and chill it (§5.11) |
| Cairnback | `cairnback` | walker | 360 | 2 | 12 | 40 | 7 | Fortified stone walker (added in the round-4 slice pass; waves 5–8 of 1-5 and 1-6); flat armor 7 makes Thistle (20→13), Twinbell (18→11) and Caltrop (8→1) nearly useless — Cinderbloom, Heartroot and Dawnlance ignore armor |
| The Rootbound Stag | `rootbound_stag` | charger | 900 | 1 | 30 | 45 | 8 | mini-boss: wind-up → charge → stagger state machine (§5.10); immune to chill and Deep Night; weak point ×1.5 while staggered; phase 2 at ≤ half HP |

Every enemy definition also carries an `answer_cue` string and taxonomy helpers used by the
briefing's enemy preview (presentation only — they do not affect the simulation):
`toughness_class()` (Light if HP ≤ 80; Boss if `charger`; Fortified if armor ≥ 6 and HP ≥ 320;
Tough if armor ≥ 3 or HP ≥ 180; else Standard), `damage_class()` (`charger` → Siege, `spitter` →
Spit, `flyer` → none, else Bite), `movement_type()` (`air` / `burrow` / `ground`),
`threat_badges()` (Boss, Air or Ground, Fortified or Armored, Burrower, Splitter, Spitter) and
`default_answer_cue()`. `attack_range` (default 0) is the spitter's standoff distance in the same
1/1000-column units: the maximum `enemy.pos_x - plant.pos_x` at which it will spit; only the
`spitter` behaviour reads it. The **"Hit"** column above is `damage` per attack (bite, charge or
spore glob).

Stag tuning (`EnemyDef`): `charge_damage = 500`, `charge_speed = 12` (`14` in phase 2),
`telegraph_ticks = 90` (`60`), `charge_cooldown_ticks = 420` (`360`), `first_charge_ticks = 300`,
`stagger_ticks = 150`, `summon_interval_ticks = 480`, `summon_kind = skitter`, `summon_count = 2`.

Speeds are in 1/1000 column per tick at 60 Hz: speed 3 crosses one column in 333 ticks (5.6 s)
and the 9-column field from `SPAWN_X = 9500` to the threshold in 3,167 ticks (~52.8 s).

### 10.3 Heartwood abilities

| Ability | Cooldown | Effect |
|---|---|---|
| Dawnlance (`dawnlance`) | 2700 ticks (45 s) | 150 damage, ignores armor, to every Gloam (ground + flying) in one chosen lane |
| Raincall (`raincall`) | 3600 ticks (60 s) | heals every flora for 35% of its max HP (min 1) and chills every non-boss Gloam for 240 ticks (4 s) |

### 10.4 Hearthgarden Act I levels

All six levels use `M2Catalog.flora_defs()` and `M2Catalog.enemy_defs()` and Wardstones armed
in all five lanes. Sky Lumen uses the helper `_lumen(first, 420)` (interval 420 ticks, TTL 600,
value 25, cap 12): 1-1 and 1-2 have their first sky drop due at tick 120 (2 s), 1-3 through 1-6
at tick 150 (2.5 s). Seeds are fixed by `M2Catalog.level_seed(id)`. Each garden also carries a
`theme` key (`BattleView.THEMES`) for its visual spot and a `time_label` for the level-select
chip, stepping along the day → night ladder: 1-1 `meadow_morning` (Morning), 1-2 `terrace_noon`
(High Noon), 1-3 `grove_afternoon` (Afternoon), 1-4 `pond_golden` (Golden Hour), 1-5
`orchard_evening` (Evening), 1-6 `heartwood_night` (Midnight).

**Loadout (`card_pool` and `loadout`).** Since the round-4 slice pass each level config carries
`card_pool` (the garden's unlocked selection shown on the briefing) and `loadout` (its
recommended six, used as the fallback when the player has not chosen). `M2Catalog.level_pool(id)`,
`default_loadout(id)`, `loadout_rejection(id, chosen)` (`&""` valid, else `unknown_level`,
`not_a_list`, `not_in_pool`, `duplicate`, `wrong_size`) and `resolve_loadout(id, chosen)` (the
chosen six when valid, else the recommended six; always a fresh `Array[StringName]`) govern both.
The battle receives the chosen six as `config.loadout` (already hashed into the state hash), so
the card bar is those six cards on hotkeys `1`–`6`. The recommended six: **daylight six**
`[Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom, Frostfern, Twinbell]` on 1-1 and 1-2;
**core six** `[Lanternbud, Thistle Slinger, Bramble Bulwark, Cinderbloom, Twinbell, Heartroot]` on
1-3…1-6.

| Id | Index | Name | Seed | Start Lumen | Pool / recommended six | Abilities | Dusk / Deep Night (ticks) | Waves: start tick (spawns) |
|---|---|---|---|---|---|---|---|---|
| `hearthgarden_1_1` | 1-1 | First Light | 1101 | 150 | 6: the daylight six (pool = recommended) | Dawnlance | 15600 (260 s) / 18000 (300 s) | 7: 2400 (3), 5100 (5), 7800 (7), 10500 (9), 13200 (11), 16200 (13), 19200 (17) — 65 |
| `hearthgarden_1_2` | 1-2 | Root and Bramble | 1202 | 175 | 7: daylight six + Caltrop Creeper; recommended = daylight six | Dawnlance, Raincall | 16800 (280 s) / 19200 (320 s) | 7: 2400 (4), 5400 (6), 8400 (8), 11400 (10), 14400 (11), 17400 (14), 20400 (19) — 72 |
| `hearthgarden_1_3` | 1-3 | The Rootbound Stag | 1303 | 200 | 8: full roster (`M2Catalog.full_loadout()`); recommended = core six | Dawnlance, Raincall | 17400 (290 s) / 20700 (345 s) | 8: 2400 (3), 5400 (6), 8700 (8), 12000 (11), 15000 (13), 18000 (16), 21000 (19), 23400 (12) — 88 (including the Stag in the final wave) |
| `hearthgarden_1_4` | 1-4 | Lilypond Crossing | 1404 | 225 | 8: full roster; recommended = core six | Dawnlance, Raincall | 17100 (285 s) / 20100 (335 s) | 8: 2400 (4), 5400 (7), 8400 (10), 11400 (12), 14400 (19), 17400 (20), 20400 (23), 23400 (21) — 116 (including 19 Sporecaps in waves 5–8: 5 / 4 / 5 / 5) |
| `hearthgarden_1_5` | 1-5 | Ember Orchard | 1505 | 250 | 8: full roster; recommended = core six | Dawnlance, Raincall | 17100 (285 s) / 20400 (340 s) | 8: 2400 (4), 5400 (7), 8400 (10), 11400 (13), 14400 (21), 17400 (23), 20400 (26), 23400 (25) — 129 (including 20 Sporecaps in waves 5–8: 5 each, and 5 Cairnbacks in waves 5–8) |
| `hearthgarden_1_6` | 1-6 | Heartwood Midnight | 1606 | 275 | 8: full roster; recommended = core six | Dawnlance, Raincall | 16800 (280 s) / 20400 (340 s) | 8: 2400 (4), 5400 (6), 8400 (9), 11400 (12), 14400 (22), 17400 (24), 20400 (24), 24000 (21) — 122 (including 20 Sporecaps in waves 5–8: 5 each, 5 Cairnbacks in waves 5–8 and the Stag leading the final wave) |

**Enemy preview from wave data (`enemy_kinds_for` / `enemy_preview`).** The briefing's "Possible
Gloam" list is derived from each level's raw wave spawns (never hand-listed), returned in
`enemy_defs()` roster order. Slice result: 1-1 — Gloamling, Skitter, Barkback, Gloam Moth; 1-2 —
the same plus Burrower, Bloater; 1-3 — those six plus The Rootbound Stag; 1-4 — Gloamling,
Skitter, Barkback, Gloam Moth, Burrower, Bloater, Sporecap (seven kinds); 1-5 — those seven plus
Cairnback; 1-6 — all nine kinds. Each preview entry carries `kind`, `name`, `def`, `badges`,
`cue`, `toughness`, `damage`, `movement` and `flying`.

**Pacing intent (rebalanced 2026-12-18 after playtest feedback):** the first wave arrives at
40 s with only 3–4 ground Gloamlings spread over three to four lanes, and the opening waves are
separated by 45–55 s (waves 1–2 are ground-only in 1-1; the first Gloam Moth in 1-2 arrives at
90 s and the first Burrower at ~107 s; the first Gloam Moth in 1-1 arrives in wave 3 at 130 s).
The terrors ramp in later: Dusk falls between waves 5 and 6, Deep Night before the final wave(s)
(with a 40 s gap before the Stag's final wave in 1-3), and the Rootbound Stag leads wave 8 of
1-3 and 1-6. Level 1-4 is a Stag-free seven-kind garden (no Cairnback; first Sporecaps in wave
5); 1-5 adds the Spitter Sporecap and the Fortified Cairnback in waves 5–8; 1-6 fields all nine
kinds, with Sporecaps and Cairnbacks together from wave 5. Sporecaps are spawned 120–180 ticks
after a same-lane Gloamling / Burrower / Bloater in the same wave, so a shield walks ahead and
soaks the garden's thistles while the Sporecap stops at standoff and spits. The tables above list
`start_tick (spawns)` per wave; the full
per-spawn delay/lane/kind data is the source of truth in `src/content/m2_catalog.gd`.

Terrain layouts (`terrain_rows`, rows = lanes 0..4, columns 0..8):

| Level | Rows |
|---|---|
| 1-1 | `.H.....P.` / `.......P.` / `...S.....` / `D.......P` / `...H...P.` |
| 1-2 | `.H.....P.` / `.....P...` / `..S...P..` / `D..H.....` / `....P...P` |
| 1-3 | `.H.....P.` / `..P....P.` / `...S.....` / `D.H....P.` / `....P..H.` |
| 1-4 | `.P..H..P.` / `P...P....` / `..P.S..P.` / `D..P...P.` / `.P..H..P.` |
| 1-5 | `H...S...P` / `..P...H..` / `.S...P...` / `D....S..P` / `..H...P..` |
| 1-6 | `H..P.S...` / `.P....H.P` / `..S..P...` / `D.P...S..` / `.H...P..P` |

Extra level keys (`id`, `index`, `short_name`, `name`, `biome`, `theme`, `time_label`, `blurb`,
`card_pool`, `loadout`) are ignored by `BattleSim` except `loadout`, which it reads as the
ordered card list (`card_pool` is read only by the briefing UI). `M2Catalog.next_level_id(id)`
returns the following garden or `&""` for the last one (1-6).

**SliceBot balance baselines** (deterministic, pinned in `tests/unit/test_m2_content.gd`; the
SliceBot plays each garden with its recommended six): 1-1 wins at tick **21128**, hash
`16630b2e6028e452` (65 kills, 0 lost); 1-2 at tick **22335**, hash `edc929020c5230fa` (84 kills,
0 lost); 1-3 at tick **25628**, hash `af97749ecc55b32a` (104 kills, 1 lost — Stag felled at tick
24243, `lost_reason` stampede); 1-4 at tick **25020**, hash `4ee44542c00ce362` (134 kills, 0
lost — all 19 Sporecaps felled, walls soak the globs); 1-5 at tick
**26100**, hash `0f6579f2eb23b0e6` (147
kills, 2 lost — both flora slimed by Sporecaps, `lost_reason` spat); 1-6 at tick **26619**, hash
`98a7e57164fafcd3` (146 kills, 1 lost — Stag felled at tick 24900, stampede). The round-5
Sporecap pass changed only 1-4, 1-5 and 1-6 (the gardens that contain Sporecaps); 1-1 … 1-3 are
identical to the round-4 pass.
`tools/slice_demo.gd` replays all six. The M1 greybox baseline (`5737741cd5b69934`) and the M0
sim demo (`7e8d6adb3b676355`) are unchanged.

---

## 11. Events

Events are `SimEvent { type: StringName, tick: int, data: Dictionary }`, drained with
`drain_events()`. v3 payloads are backward-compatible supersets of v2 where keys overlap.

| Type | Emitted in | `data` keys |
|---|---|---|
| `enemy_spawned` | Phase 5 | `enemy_id`, `kind`, `lane`, `x`, `hp`, `max_hp`, `speed`, `armor`, `behavior`, `flying`, `wave_index`, `parent_id` (0 for regular spawns) |
| `enemy_hit` | Damage (phases 7–9) | `enemy_id`, `kind`, `lane`, `x`, `amount`, `raw_damage`, `armor_absorbed`, `weak_point`, `hp`, `source`, `source_flora_id` |
| `enemy_died` | Damage | `enemy_id`, `kind`, `lane`, `x`, `source`, `source_flora_id` |
| `enemy_removed` | Phase 10 | `enemy_id`, `kind`, `lane`, `reason` (`"wardstone"` or `"breach"`) |
| `enemy_burrowed` | Phase 9 (burrower) | `enemy_id`, `kind`, `lane`, `x` (new position), `flora_id` (the tunneled blocker), `column` |
| `enemy_spat` | Phase 9 (spitter) | `enemy_id`, `kind`, `lane`, `x` (spitter position), `flora_id`, `target_kind`, `column`, `target_x`, `damage`, `hp` (target HP after the hit) — emitted right after the matching `flora_hit`; damage is already applied |
| `enemy_split` | Damage (Bloater death) | `enemy_id`, `kind`, `lane`, `x`, `resolve_tick`, `children` |
| `boss_telegraph` | Phase 9 (charger) | `enemy_id`, `kind`, `lane`, `x`, `duration_ticks`, `phase` |
| `boss_charge_started` | Phase 9 (charger) | `enemy_id`, `kind`, `lane`, `x`, `speed`, `phase` |
| `boss_impact` | Phase 9 (charger) | `enemy_id`, `kind`, `lane`, `x`, `flora_id`, `column`, `destroyed`, `stagger_ticks`, `phase` |
| `boss_staggered` | Phase 9 (charger) | `enemy_id`, `kind`, `lane`, `x`, `duration_ticks` |
| `boss_phase_changed` | Damage (charger ≤ half HP) | `enemy_id`, `kind`, `lane`, `x`, `phase` (2), `hp`, `max_hp` |
| `wardstone_triggered` | Phase 10 | `lane`, `trigger_enemy_id`, `enemy_ids` (Array[int]) |
| `lane_breached` | Phase 10 | `lane`, `enemy_id`, `kind` |
| `flora_planted` | Phase 3 | `flora_id`, `kind`, `lane`, `column`, `x`, `cost`, `hp`, `max_hp` |
| `flora_removed` | Phase 3 (shovel) | `flora_id`, `kind`, `lane`, `column`, `x`, `reason: "shovel"` |
| `flora_hit` | Phases 9 / Stag impact (bite or spore glob) | `flora_id`, `kind`, `lane`, `column`, `x`, `damage`, `hp`, `enemy_id` |
| `flora_died` | Phases 9 / Stag impact | `flora_id`, `kind`, `lane`, `column`, `x`, `reason` (`"eaten"`, `"stampede"` or `"spat"`), `enemy_id` |
| `flora_pulsed` | Phase 7 (pulser / hazard) | `flora_id`, `kind`, `behavior` (`"pulser"` / `"hazard"`), `lane`, `column`, `x`, `radius_lanes`, `radius_columns`, `chill_ticks`, `hit_enemy_ids` |
| `flora_healed` | Phase 3 (Raincall) | `flora_id`, `kind`, `lane`, `column`, `x`, `amount`, `hp` |
| `beam_fired` | Phase 7 (beam) | `flora_id`, `kind`, `lane`, `column`, `x`, `hit_enemy_ids` |
| `ability_used` | Phase 3 | common: `ability`, `cooldown_ticks`; Dawnlance: `lane`, `hit_enemy_ids`, `damage`; Raincall: `healed_flora_ids`, `chilled_enemy_ids`, `chill_ticks` |
| `dusk_changed` | Phase 2 | `phase`, `name`, `tick` |
| `projectile_fired` | Phase 7 | `projectile_id`, `kind`, `lane`, `x`, `target_id`, `source_flora_id`, `is_lobbed`, plus `impact_x` and `flight_ticks` for lobbed shots |
| `projectile_impact` | Phase 8 | `projectile_id`, `kind`, `lane`, `x`, `hit_enemy_ids` (Array[int]), `source_flora_id`, `is_lobbed` |
| `lumen_spawned` | Phase 6 / Phase 7 (producer) | `drop_id`, `lane`, `x`, `value`, `expires_tick`, `source` (`"sky"` or `"lanternbud"`), `source_flora_id` |
| `lumen_collected` | Phase 3 | `drop_id`, `value`, `lumen` (new total), `lane`, `x`, `expires_tick` |
| `lumen_expired` | Phase 6 | `drop_id`, `lane`, `x` |
| `wave_started` | Phase 4 | `wave_index`, `total_waves`, `enemy_count`, `start_tick` |
| `wave_cleared` | Phase 12 | `wave_index`, `total_waves` |
| `battle_won` | Phase 12 | `tick`, `waves` |
| `command_rejected` | Phase 3 | `type` (attempted command type), `reason`, plus context: `drop_id` (collect), `flora`/`lane`/`column` (plant), `lane`/`column` (shovel), `ability`/`lane` (use_ability) |

Ordering guarantees within a tick follow the phase order above; within a phase, entities are
processed in array order.

---

## 12. Test coverage map (M2)

| File | Covers |
|---|---|
| `tests/unit/test_sim_rng.gd` | PCG32 reference vector, seed/stream behavior, bounds, uniformity sanity, state save/restore/clone |
| `tests/unit/test_sim_grid.gd` | Grid dimensions, terrain round-trip, rejection of bad writes, plantability, terrain codes, coordinate helpers |
| `tests/unit/test_battle_sim_movement.gd` | Spawn scheduling/tie stability, invalid specs, fixed-step movement |
| `tests/unit/test_wardstones.gd` | Trigger timing, lane-wide sweep, event order, same-tick multi-lane, disarmed breach, post-loss no-op |
| `tests/unit/test_lumen.gd` | Sky-drop schedule, RNG order, TTL/expiry, collect semantics, expiry-tick grace, cap/zero-RNG skip, rejections |
| `tests/unit/test_flora_cards.gd` | Starting Lumen, planting, card recharge, timer start, every rejection reason and its order, ready-tick boundary, FIFO command batches, shovel semantics |
| `tests/unit/test_flora_production.gd` | Lanternbud first/repeat drops, TTL expiry (including with sky Lumen disabled), collection, drop-cap hold/retry, independent producer timers |
| `tests/unit/test_thistle_combat.gd` | Shooter tick math, fire cadence, target selection/ties, armor and minimum-1 damage, despawn, blocker engagement/bites/death, phase ordering (flora before enemies) |
| `tests/unit/test_cinderbloom.gd` | Lobbed flight and target tracking, ±1 lane splash, inclusive radius boundary, dead-target impact, armor ignore, multi-kill |
| `tests/unit/test_waves_win.gd` | Wave lifecycle events, victory timing and freeze, Wardstone sweep win, breach defeating wave clear, invalid waves, wave+raw spawn coexistence, `get_wave_status` |
| `tests/unit/test_m1_content.gd` | Default loadout, flora/enemy definition values, fresh catalogue objects, greybox level shape and first ticks |
| `tests/unit/test_m2_content.gd` | M2 catalog roster and definitions (8 flora, 9 enemies incl. Sporecap and Cairnback stats/badges/cue; only the Sporecap is a `spit`/`attack_range` enemy), ability definitions, level well-formedness, seed pins, time-of-day ladder order, per-level `card_pool` / recommended six, Sporecap presence/absence and `enemy_spat` per level, full deterministic SliceBot wins of 1-1 … 1-6 with the recommended six (tick/hash/kill/lost-reason baselines) |
| `tests/unit/test_briefing_loadout.gd` | Briefing data and hand-off: 6 slots, pools (6/7/8) and recommended six per level, `loadout_rejection` reasons and order, `resolve_loadout` freshness/fallback, wave-driven enemy preview order and fields, EnemyDef taxonomy rows for all 9 enemies (all five toughness classes and the Spitter damage class present), time-of-day ladder labels and theme palettes (old ids gone), `BattleLaunch` loadout validation/fallback, sim loadout hash sensitivity and a full battle won with a custom (reversed) six, briefing scene/script load checks |
| `tests/unit/test_m2_terrain.gd` | Terrain layout loading, stone/pond plantability, pond slowdown, shade production and regeneration, high-ground range and projectile speed |
| `tests/unit/test_m2_dusk_abilities.gd` | Dusk phase boundaries and events, sky Lumen interval scaling, Frostfern/Heartroot moonlit bonuses, Deep Night speed, Dawnlance and Raincall rules/rejections/cooldowns, hash coverage |
| `tests/unit/test_m2_flora.gd` | Frostfern 3×3 pulse, Twinbell alternating/fallback lanes and `hits_air`, Caltrop hazard trigger/cooldown/chill, Heartroot charge and piercing beam, range limits |
| `tests/unit/test_m2_enemies.gd` | Gloam Moth flight and air targeting, Burrower tunnel/stone block, Bloater split conditions and pending children, Stag state machine, weak point, phase 2 and summons, chill immunity, Sporecap standoff/target choice/spit cadence/`"spat"` death/retarget, no spitting from the mist road and no biting, Caltrop ignored as a target but still thorn-damaging and chilling it |
| `tests/unit/test_m2_integration.gd` | ArtLibrary (all hand-illustrated sprites load at 256×256, heights, unknown fallbacks), SfxDirector (sound definitions, synthesised 16-bit PCM, cached, looping music), Audio bridge null-safety, ProgressStore (first/best clears, reset, corrupt file, scratch path), BattleLaunch hand-off/fallback, level seeds and `next_level_id` |
| `tests/unit/test_determinism_m1.gd` | Greybox bot run twice identical (hash/history/events/log), replay from log, second seed, scripted multi-command session replay |
| `tests/unit/test_determinism.gd` | M0: equal-seed equality, divergence, full replay from command log, hash sensitivity, log isolation, long run |
| `tests/unit/test_battle_layout.gd` | Presentation layout math: board bounds, world-x mapping against column centers, lane centers, cell round-trips, out-of-grid sentinel, Wardstone positions |
| `tests/unit/test_settings_store.gd` | Defaults, validation, clamping, signal behavior, save/load, corrupt/schema handling, reset |
| `tests/unit/test_project_config.gd` | Project identity/version, main scene, battle scene files, autoloads, renderer/HDR baseline, input map bindings |

**Performance budget:** sim tick p99 ≤ 1,000 µs (plan §4.4). `tools/sim_bench.gd` is the
regression check; `tools/greybox_demo.gd` proves the M1 greybox level is completable by a rules-only
bot, and `tools/slice_demo.gd` proves all six M2 Hearthgarden gardens are completable by the
SliceBot. See `CHANGELOG.md` for the latest measured results.

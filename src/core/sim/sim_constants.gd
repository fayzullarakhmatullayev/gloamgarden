class_name SimConstants
extends RefCounted
## Shared constants for the deterministic simulation.
##
## Units:
## - Time is measured in integer ticks at 60 Hz.
## - Horizontal position (`pos_x`) is measured in 1/1000 of a grid column,
##   relative to the left edge of column 0. Column `c` spans
##   [c * 1000, (c + 1) * 1000); its center is `c * 1000 + 500`.
## - The threshold (the garden steps / Wardstones) is at x <= 0.
## - Enemies enter from the right at x = 9500 (just past column 8).

const SIM_VERSION: int = 2

const TICK_RATE: int = 60
const GRID_LANES: int = 5
const GRID_COLUMNS: int = 9

const POS_UNITS_PER_COLUMN: int = 1000
const COLUMN_CENTER_OFFSET: int = 500
const SPAWN_X: int = 9500
const THRESHOLD_X: int = 0

const DEFAULT_ENEMY_SPEED: int = 3
const DEFAULT_ENEMY_HP: int = 100
const DEFAULT_ENEMY_DAMAGE: int = 10
const DEFAULT_ENEMY_ATTACK_INTERVAL: int = 30
const DEFAULT_LUMEN_VALUE: int = 25

## An enemy in column c engages a flora there once pos_x <= c * 1000 + 750.
const FLORA_CONTACT_OFFSET: int = 750
## Direct projectiles hit an enemy when within this horizontal distance.
const PROJECTILE_HIT_RADIUS: int = 200
## Direct projectiles are removed once they pass this x without hitting anything.
const PROJECTILE_DESPAWN_X: int = 10200


static func seconds_to_ticks(seconds: float) -> int:
	return roundi(seconds * float(TICK_RATE))


static func ticks_to_seconds(ticks: int) -> float:
	return float(ticks) / float(TICK_RATE)


static func column_center_x(column: int) -> int:
	return column * POS_UNITS_PER_COLUMN + COLUMN_CENTER_OFFSET


## x position at which an enemy in `column` is in biting range of that cell's flora.
static func flora_contact_x(column: int) -> int:
	return column * POS_UNITS_PER_COLUMN + FLORA_CONTACT_OFFSET


## Column index containing `pos_x`, clamped to [0, GRID_COLUMNS - 1].
## Positions left of column 0 return 0 so view code never indexes out of bounds.
static func x_to_column(pos_x: int) -> int:
	if pos_x < 0:
		return 0
	return mini(pos_x / POS_UNITS_PER_COLUMN, GRID_COLUMNS - 1)


## Column containing `pos_x`, or -1 when `pos_x` is outside the playable grid
## (e.g. enemies still on the mist road, x >= 9000).
static func x_to_grid_column(pos_x: int) -> int:
	if pos_x < 0 or pos_x >= GRID_COLUMNS * POS_UNITS_PER_COLUMN:
		return -1
	return pos_x / POS_UNITS_PER_COLUMN

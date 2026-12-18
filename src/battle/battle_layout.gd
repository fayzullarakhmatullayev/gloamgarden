class_name BattleLayout
extends RefCounted
## Shared 1920x1080 layout math for the greybox battle scene.
## Pure functions so the controller, world view, and HUD agree on coordinates.

const TILE_W: float = 150.0
const TILE_H: float = 132.0
const ORIGIN: Vector2 = Vector2(450.0, 140.0)
const VIEW_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const TOP_BAR_HEIGHT: float = 84.0
const BOTTOM_BAR_HEIGHT: float = 228.0
const DROP_CLICK_RADIUS: float = 46.0
const WARDSTONE_OFFSET_X: float = 46.0
## Ticks a sky Lumen star takes to fall from the top of the playfield to its resting nook (0.53 s).
const DROP_FALL_TICKS: int = 32
## Ticks a Lanternbud's star takes to fade/pop in beside the plant (0.30 s).
const DROP_APPEAR_TICKS: int = 18
## Resting nook inside a plot, relative to its centre: the open ground at the lower-right
## corner, beside the plant rather than on top of it.
const DROP_REST_OFFSET: Vector2 = Vector2(TILE_W * 0.33, TILE_H * 0.30)


static func board_size() -> Vector2:
	return Vector2(float(SimConstants.GRID_COLUMNS) * TILE_W, float(SimConstants.GRID_LANES) * TILE_H)


static func board_rect() -> Rect2:
	return Rect2(ORIGIN, board_size())


## Converts a simulation x position (1/1000 column units) to screen x.
static func world_x(pos_x: float) -> float:
	return ORIGIN.x + (pos_x / float(SimConstants.POS_UNITS_PER_COLUMN)) * TILE_W


static func lane_center_y(lane: int) -> float:
	return ORIGIN.y + (float(lane) + 0.5) * TILE_H


## Screen position for something at sim (pos_x, lane) sitting on the lane floor.
static func world_pos(pos_x: int, lane: int) -> Vector2:
	return Vector2(world_x(float(pos_x)), lane_center_y(lane))


static func cell_center(lane: int, column: int) -> Vector2:
	return Vector2(ORIGIN.x + (float(column) + 0.5) * TILE_W, lane_center_y(lane))


static func cell_rect(lane: int, column: int) -> Rect2:
	return Rect2(ORIGIN.x + float(column) * TILE_W, ORIGIN.y + float(lane) * TILE_H, TILE_W, TILE_H)


## Where a Lumen star comes to rest: the open ground nook in the lower-right corner of its
## plot, so it never sits on top of a plant's head (Lanternbud's golden bulb included).
static func drop_rest_pos(lane: int, pos_x: int) -> Vector2:
	return world_pos(pos_x, lane) + DROP_REST_OFFSET


## Screen position of a Lumen star at `now_tick`. A sky star falls from the top of the
## playfield (ease-in like gravity); a Lanternbud star simply appears in its nook
## (the view fades/grows it there, so its position is the nook from tick one). Pure
## function of the sim clock, so the view and click detection always agree.
static func drop_visual_pos(lane: int, pos_x: int, spawn_tick: int, now_tick: int, from_sky: bool = true) -> Vector2:
	var rest: Vector2 = drop_rest_pos(lane, pos_x)
	if not from_sky:
		return rest
	var t: float = clampf(float(now_tick - spawn_tick) / float(DROP_FALL_TICKS), 0.0, 1.0)
	if t >= 1.0:
		return rest
	var start := Vector2(rest.x, ORIGIN.y - 34.0)
	return start.lerp(rest, t * t)


## 0..1 intro progress of a drop at `now_tick`: fall progress for a sky star
## (`DROP_FALL_TICKS`), fade-in progress for a Lanternbud star (`DROP_APPEAR_TICKS`).
static func drop_fall_progress(spawn_tick: int, now_tick: int, from_sky: bool = true) -> float:
	var duration: int = DROP_FALL_TICKS if from_sky else DROP_APPEAR_TICKS
	return clampf(float(now_tick - spawn_tick) / float(duration), 0.0, 1.0)


## Visual position of a specific drop. Sky drops fall from the top; Lanternbud
## drops (source &"lanternbud") fade in at their ground nook beside the plant.
static func drop_pos(drop: SimLumenDrop, now_tick: int) -> Vector2:
	return drop_visual_pos(drop.lane, drop.pos_x, drop.spawn_tick, now_tick, drop.source != &"lanternbud")


## True when the drop is a sky star (falls from the top) rather than a Lanternbud star.
static func drop_falls_from_top(drop: SimLumenDrop) -> bool:
	return drop.source != &"lanternbud"


## Returns Vector2i(lane, column), or Vector2i(-1, -1) when outside the grid.
static func cell_at(world_position: Vector2) -> Vector2i:
	var local: Vector2 = world_position - ORIGIN
	if local.x < 0.0 or local.y < 0.0:
		return Vector2i(-1, -1)
	var column: int = int(local.x / TILE_W)
	var lane: int = int(local.y / TILE_H)
	if column < 0 or column >= SimConstants.GRID_COLUMNS or lane < 0 or lane >= SimConstants.GRID_LANES:
		return Vector2i(-1, -1)
	return Vector2i(lane, column)


static func wardstone_center(lane: int) -> Vector2:
	return Vector2(ORIGIN.x - WARDSTONE_OFFSET_X, lane_center_y(lane))

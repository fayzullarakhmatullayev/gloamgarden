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

class_name SimGrid
extends RefCounted
## The 5 x 9 battlefield: terrain layout only. Placement rules and flora live
## in later milestones; M0 provides terrain storage and occupancy queries.

enum Terrain {
	LOAM,        ## Default soil. Any ground flora may be planted.
	STONE,       ## Cannot be planted on; blocks burrowers.
	POND,        ## Aquatic flora only; ground enemies are slowed.
	SHADE,       ## Lumen production halved; Gloam enemies regenerate.
	HIGH_GROUND, ## Ranged flora gain +1 range and +15% projectile speed.
}

const TERRAIN_NAMES: Dictionary = {
	Terrain.LOAM: "loam",
	Terrain.STONE: "stone",
	Terrain.POND: "pond",
	Terrain.SHADE: "shade",
	Terrain.HIGH_GROUND: "high_ground",
}

## Single-character terrain codes used by level configs ("terrain_rows").
## '.' and 'L' are loam, 'S' stone, 'P' pond, 'D' shade (dark), 'H' high ground.
const TERRAIN_CHARS: Dictionary = {
	".": Terrain.LOAM,
	"L": Terrain.LOAM,
	"S": Terrain.STONE,
	"P": Terrain.POND,
	"D": Terrain.SHADE,
	"H": Terrain.HIGH_GROUND,
}


## Terrain id for a single-character code, or -1 when the code is unknown.
static func terrain_from_char(code: String) -> int:
	return int(TERRAIN_CHARS.get(code.to_upper(), -1))


## Builds a grid from an array of row strings (lane 0 first). Rows shorter
## than the grid width or unknown characters leave those cells as loam.
static func from_rows(rows: Array, lanes: int = SimConstants.GRID_LANES, columns: int = SimConstants.GRID_COLUMNS) -> SimGrid:
	var built: SimGrid = SimGrid.new(lanes, columns)
	for lane in mini(rows.size(), built.lanes()):
		var row: String = str(rows[lane])
		for column in mini(row.length(), built.columns()):
			var terrain: int = terrain_from_char(row[column])
			if terrain >= 0:
				built.set_terrain(lane, column, terrain)
	return built

var _lanes: int
var _columns: int
var _tiles: PackedByteArray


func _init(lanes: int = SimConstants.GRID_LANES, columns: int = SimConstants.GRID_COLUMNS, default_terrain: int = Terrain.LOAM) -> void:
	_lanes = maxi(lanes, 1)
	_columns = maxi(columns, 1)
	_tiles.resize(_lanes * _columns)
	_tiles.fill(default_terrain)


func lanes() -> int:
	return _lanes


func columns() -> int:
	return _columns


func in_bounds(lane: int, column: int) -> bool:
	return lane >= 0 and lane < _lanes and column >= 0 and column < _columns


func get_terrain(lane: int, column: int) -> int:
	if not in_bounds(lane, column):
		return Terrain.STONE
	return _tiles[lane * _columns + column]


## Sets terrain for a cell. Returns false for out-of-bounds cells or unknown
## terrain ids, leaving the grid unchanged.
func set_terrain(lane: int, column: int, terrain: int) -> bool:
	if not in_bounds(lane, column):
		return false
	if not TERRAIN_NAMES.has(terrain):
		return false
	_tiles[lane * _columns + column] = terrain
	return true


## True when general ground flora may be planted on this cell. Ponds are
## reserved for aquatic flora and stone cannot be planted at all.
func is_plantable(lane: int, column: int) -> bool:
	if not in_bounds(lane, column):
		return false
	match get_terrain(lane, column):
		Terrain.LOAM, Terrain.SHADE, Terrain.HIGH_GROUND:
			return true
		_:
			return false


func terrain_name(terrain: int) -> String:
	return str(TERRAIN_NAMES.get(terrain, "unknown"))

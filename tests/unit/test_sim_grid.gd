extends "res://tests/framework/test_case.gd"


func test_default_grid_is_five_by_nine_loam() -> void:
	var grid := SimGrid.new()
	assert_eq(grid.lanes(), 5)
	assert_eq(grid.columns(), 9)
	for lane in grid.lanes():
		for column in grid.columns():
			assert_eq(grid.get_terrain(lane, column), SimGrid.Terrain.LOAM)
			assert_true(grid.is_plantable(lane, column))


func test_terrain_round_trip_for_every_type() -> void:
	var grid := SimGrid.new()
	var terrains: Array[int] = [
		SimGrid.Terrain.STONE,
		SimGrid.Terrain.POND,
		SimGrid.Terrain.SHADE,
		SimGrid.Terrain.HIGH_GROUND,
		SimGrid.Terrain.LOAM,
	]
	for i in terrains.size():
		assert_true(grid.set_terrain(2, i, terrains[i]), "set terrain %d" % terrains[i])
		assert_eq(grid.get_terrain(2, i), terrains[i])
	assert_eq(grid.get_terrain(3, 0), SimGrid.Terrain.LOAM, "other cells are untouched")


func test_invalid_terrain_writes_are_rejected() -> void:
	var grid := SimGrid.new()
	assert_false(grid.set_terrain(-1, 0, SimGrid.Terrain.STONE))
	assert_false(grid.set_terrain(5, 0, SimGrid.Terrain.STONE))
	assert_false(grid.set_terrain(0, -1, SimGrid.Terrain.STONE))
	assert_false(grid.set_terrain(0, 9, SimGrid.Terrain.STONE))
	assert_false(grid.set_terrain(0, 0, 99), "unknown terrain id")
	assert_false(grid.set_terrain(0, 0, -1), "unknown terrain id")
	assert_eq(grid.get_terrain(0, 0), SimGrid.Terrain.LOAM, "grid unchanged after rejected writes")
	assert_eq(grid.get_terrain(99, 99), SimGrid.Terrain.STONE, "out-of-bounds reads are safe")


func test_plantability_by_terrain() -> void:
	var grid := SimGrid.new()
	grid.set_terrain(0, 0, SimGrid.Terrain.STONE)
	grid.set_terrain(0, 1, SimGrid.Terrain.POND)
	grid.set_terrain(0, 2, SimGrid.Terrain.SHADE)
	grid.set_terrain(0, 3, SimGrid.Terrain.HIGH_GROUND)
	assert_false(grid.is_plantable(0, 0), "stone cannot be planted")
	assert_false(grid.is_plantable(0, 1), "ponds are reserved for aquatic flora")
	assert_true(grid.is_plantable(0, 2), "shade accepts ground flora")
	assert_true(grid.is_plantable(0, 3), "high ground accepts ground flora")
	assert_false(grid.is_plantable(-1, 0), "out-of-bounds is not plantable")


func test_terrain_names() -> void:
	var grid := SimGrid.new()
	assert_eq(grid.terrain_name(SimGrid.Terrain.LOAM), "loam")
	assert_eq(grid.terrain_name(SimGrid.Terrain.STONE), "stone")
	assert_eq(grid.terrain_name(SimGrid.Terrain.POND), "pond")
	assert_eq(grid.terrain_name(SimGrid.Terrain.SHADE), "shade")
	assert_eq(grid.terrain_name(SimGrid.Terrain.HIGH_GROUND), "high_ground")
	assert_eq(grid.terrain_name(12345), "unknown")


func test_custom_dimensions() -> void:
	var grid := SimGrid.new(2, 3)
	assert_eq(grid.lanes(), 2)
	assert_eq(grid.columns(), 3)
	assert_true(grid.in_bounds(1, 2))
	assert_false(grid.in_bounds(2, 0))
	assert_false(grid.in_bounds(0, 3))


func test_coordinate_helpers() -> void:
	assert_eq(SimConstants.column_center_x(0), 500)
	assert_eq(SimConstants.column_center_x(8), 8500)

	assert_eq(SimConstants.x_to_grid_column(0), 0)
	assert_eq(SimConstants.x_to_grid_column(999), 0)
	assert_eq(SimConstants.x_to_grid_column(1000), 1)
	assert_eq(SimConstants.x_to_grid_column(8500), 8)
	assert_eq(SimConstants.x_to_grid_column(8999), 8)
	assert_eq(SimConstants.x_to_grid_column(9000), -1, "mist road is outside the grid")
	assert_eq(SimConstants.x_to_grid_column(9500), -1)
	assert_eq(SimConstants.x_to_grid_column(-1), -1, "threshold is outside the grid")

	assert_eq(SimConstants.x_to_column(-50), 0, "clamped for view indexing")
	assert_eq(SimConstants.x_to_column(9500), 8, "clamped for view indexing")

	assert_eq(SimConstants.seconds_to_ticks(1.0), 60)
	assert_eq(SimConstants.seconds_to_ticks(0.5), 30)
	assert_almost_eq(SimConstants.ticks_to_seconds(90), 1.5)

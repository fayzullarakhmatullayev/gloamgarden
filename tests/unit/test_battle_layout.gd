extends "res://tests/framework/test_case.gd"
## Pure-math tests for BattleLayout: the shared coordinate agreement between
## the simulation's fixed-point field and the greybox view / HUD layout.


func test_board_geometry() -> void:
	assert_eq(BattleLayout.board_size(), Vector2(9.0 * 150.0, 5.0 * 132.0))
	assert_eq(BattleLayout.board_rect(), Rect2(Vector2(450.0, 140.0), Vector2(1350.0, 660.0)))
	# The board sits between the top bar and the bottom bar at 1920x1080.
	assert_true(BattleLayout.ORIGIN.y >= BattleLayout.TOP_BAR_HEIGHT, "board starts below the top bar")
	assert_true(
		BattleLayout.ORIGIN.y + BattleLayout.board_size().y <= BattleLayout.VIEW_SIZE.y - BattleLayout.BOTTOM_BAR_HEIGHT,
		"board ends above the bottom bar")
	assert_true(BattleLayout.ORIGIN.x + BattleLayout.board_size().x <= BattleLayout.VIEW_SIZE.x, "board fits horizontally")


func test_world_x_maps_column_units_to_board() -> void:
	assert_eq(BattleLayout.world_x(0.0), BattleLayout.ORIGIN.x)
	assert_eq(BattleLayout.world_x(1000.0), BattleLayout.ORIGIN.x + BattleLayout.TILE_W)
	assert_eq(BattleLayout.world_x(8500.0), BattleLayout.ORIGIN.x + 8.5 * BattleLayout.TILE_W)
	assert_eq(BattleLayout.world_x(9000.0), BattleLayout.ORIGIN.x + BattleLayout.board_size().x)
	# Column centers from the simulation land on the visual tile centers.
	for column in SimConstants.GRID_COLUMNS:
		var center_x: float = BattleLayout.world_x(float(SimConstants.column_center_x(column)))
		assert_eq(center_x, BattleLayout.ORIGIN.x + (float(column) + 0.5) * BattleLayout.TILE_W, "column %d centre" % column)


func test_lane_centers() -> void:
	for lane in SimConstants.GRID_LANES:
		var expected: float = BattleLayout.ORIGIN.y + (float(lane) + 0.5) * BattleLayout.TILE_H
		assert_eq(BattleLayout.lane_center_y(lane), expected, "lane %d centre" % lane)
		assert_true(BattleLayout.lane_center_y(lane) > BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H, "centre below lane top")
		assert_true(BattleLayout.lane_center_y(lane) < BattleLayout.ORIGIN.y + float(lane + 1) * BattleLayout.TILE_H, "centre above lane bottom")


func test_cell_center_matches_world_pos_and_roundtrips() -> void:
	for lane in SimConstants.GRID_LANES:
		for column in SimConstants.GRID_COLUMNS:
			var center: Vector2 = BattleLayout.cell_center(lane, column)
			var sim_center: Vector2 = BattleLayout.world_pos(SimConstants.column_center_x(column), lane)
			assert_eq(center, sim_center, "cell (%d,%d) centre agrees with sim column centre" % [lane, column])
			assert_eq(BattleLayout.cell_at(center), Vector2i(lane, column), "cell_at roundtrip (%d,%d)" % [lane, column])


func test_cell_at_inside_corners_is_inclusive_upper_bound() -> void:
	for lane in SimConstants.GRID_LANES:
		for column in SimConstants.GRID_COLUMNS:
			var rect: Rect2 = BattleLayout.cell_rect(lane, column)
			assert_eq(BattleLayout.cell_at(rect.position), Vector2i(lane, column), "top-left of (%d,%d)" % [lane, column])
			assert_eq(BattleLayout.cell_at(rect.end - Vector2(0.01, 0.01)), Vector2i(lane, column), "bottom-right of (%d,%d)" % [lane, column])


func test_cell_at_outside_grid_returns_sentinel() -> void:
	assert_eq(BattleLayout.cell_at(BattleLayout.ORIGIN - Vector2(0.01, 0.01)), Vector2i(-1, -1), "just above-left")
	assert_eq(BattleLayout.cell_at(BattleLayout.ORIGIN + Vector2(-5.0, 50.0)), Vector2i(-1, -1), "left of grid (wardstone side)")
	assert_eq(BattleLayout.cell_at(BattleLayout.ORIGIN + Vector2(50.0, -5.0)), Vector2i(-1, -1), "above grid")
	var past_right: Vector2 = BattleLayout.ORIGIN + Vector2(BattleLayout.board_size().x + 0.01, 50.0)
	assert_eq(BattleLayout.cell_at(past_right), Vector2i(-1, -1), "right of grid (mist road)")
	var past_bottom: Vector2 = BattleLayout.ORIGIN + Vector2(50.0, BattleLayout.board_size().y + 0.01)
	assert_eq(BattleLayout.cell_at(past_bottom), Vector2i(-1, -1), "below grid")
	assert_eq(BattleLayout.cell_at(Vector2(-20.0, -20.0)), Vector2i(-1, -1), "origin of the screen")


func test_wardstones_sit_left_of_the_first_column() -> void:
	for lane in SimConstants.GRID_LANES:
		var stone: Vector2 = BattleLayout.wardstone_center(lane)
		assert_eq(stone.x, BattleLayout.ORIGIN.x - BattleLayout.WARDSTONE_OFFSET_X)
		assert_eq(stone.y, BattleLayout.lane_center_y(lane))
		assert_true(stone.x < BattleLayout.ORIGIN.x, "wardstone is left of the grid")
		assert_eq(BattleLayout.cell_at(stone), Vector2i(-1, -1), "wardstone is not on a plantable cell")

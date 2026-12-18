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


func test_lumen_star_rests_in_its_ground_nook_not_on_the_plant() -> void:
	# Every Lumen star (sky or Lanternbud) rests in the lower-right ground nook of
	# its plot: inside the plot, down and to the right of the plant's centre — never
	# on top of a plant's head, so it stays visible over any flora.
	for lane in SimConstants.GRID_LANES:
		for column in SimConstants.GRID_COLUMNS:
			var pos_x: int = SimConstants.column_center_x(column)
			var center: Vector2 = BattleLayout.cell_center(lane, column)
			var rest: Vector2 = BattleLayout.drop_rest_pos(lane, pos_x)
			assert_eq(rest, center + BattleLayout.DROP_REST_OFFSET, "rest is the nook offset (%d,%d)" % [lane, column])
			var rect: Rect2 = BattleLayout.cell_rect(lane, column)
			assert_true(rect.has_point(rest), "nook stays inside plot (%d,%d)" % [lane, column])
			assert_true(rest.x >= center.x + BattleLayout.TILE_W * 0.28, "nook is right of the plant's body (%d,%d)" % [lane, column])
			assert_true(rest.y >= center.y + BattleLayout.TILE_H * 0.22, "nook is below the plant's head (%d,%d)" % [lane, column])
			# The star's body (outline included, ~1.27 x 1.20 x 19 px) must not
			# reach into the neighbouring plot on the right or below.
			assert_true(rest.x + 29.0 <= rect.end.x + 4.0, "star stays in its own plot (%d,%d)" % [lane, column])
			assert_true(rest.y + 29.0 <= rect.end.y + 4.0, "star stays in its own lane (%d,%d)" % [lane, column])


func test_lumen_star_falls_from_the_top_of_the_playfield() -> void:
	assert_true(BattleLayout.DROP_FALL_TICKS > 0, "the drop has a visible fall")
	for lane in SimConstants.GRID_LANES:
		for column in SimConstants.GRID_COLUMNS:
			var pos_x: int = SimConstants.column_center_x(column)
			var rest: Vector2 = BattleLayout.drop_rest_pos(lane, pos_x)
			var spawn_tick: int = 400
			var at_spawn: Vector2 = BattleLayout.drop_visual_pos(lane, pos_x, spawn_tick, spawn_tick)
			assert_eq(at_spawn.x, rest.x, "falls straight down (%d,%d)" % [lane, column])
			assert_eq(at_spawn.y, BattleLayout.ORIGIN.y - 34.0, "starts at the top of the playfield (%d,%d)" % [lane, column])
			assert_true(at_spawn.y < rest.y, "starts above its resting nook (%d,%d)" % [lane, column])
			assert_true(at_spawn.y < BattleLayout.lane_center_y(lane), "starts above the lane (%d,%d)" % [lane, column])
			var mid: Vector2 = BattleLayout.drop_visual_pos(lane, pos_x, spawn_tick, spawn_tick + BattleLayout.DROP_FALL_TICKS / 2)
			assert_true(mid.y > at_spawn.y and mid.y < rest.y, "mid-fall is strictly between top and nook (%d,%d)" % [lane, column])
			var landed: Vector2 = BattleLayout.drop_visual_pos(lane, pos_x, spawn_tick, spawn_tick + BattleLayout.DROP_FALL_TICKS)
			assert_eq(landed, rest, "lands in its nook exactly at the end of the fall (%d,%d)" % [lane, column])
			assert_eq(BattleLayout.drop_visual_pos(lane, pos_x, spawn_tick, spawn_tick + BattleLayout.DROP_FALL_TICKS + 80), rest, "stays put after landing")
	assert_eq(BattleLayout.drop_fall_progress(10, 0), 0.0, "progress clamps to 0 before spawn")
	assert_eq(BattleLayout.drop_fall_progress(10, 10 + BattleLayout.DROP_FALL_TICKS), 1.0, "progress reaches 1 at landing")
	assert_eq(BattleLayout.drop_fall_progress(10, 10 + BattleLayout.DROP_FALL_TICKS * 4), 1.0, "progress clamps to 1 after landing")


func test_lanternbud_stars_appear_in_their_nook_instead_of_falling_from_the_top() -> void:
	# Sky stars fall from the top; Lanternbud stars (source "lanternbud") fade/pop in
	# at their ground nook from the first tick and never come from the sky.
	var pos_x: int = SimConstants.column_center_x(2)
	var lane: int = 2
	var rest: Vector2 = BattleLayout.drop_rest_pos(lane, pos_x)
	var bud_drop := SimLumenDrop.new()
	bud_drop.lane = lane
	bud_drop.pos_x = pos_x
	bud_drop.spawn_tick = 480
	bud_drop.source = &"lanternbud"
	bud_drop.source_flora_id = 7
	assert_false(BattleLayout.drop_falls_from_top(bud_drop), "Lanternbud star does not fall from the top")
	assert_true(BattleLayout.drop_falls_from_top(SimLumenDrop.new()), "a fresh drop defaults to a sky star")
	for age in [0, 1, 5, BattleLayout.DROP_APPEAR_TICKS - 1]:
		assert_eq(BattleLayout.drop_pos(bud_drop, 480 + age), rest, "Lanternbud star sits at its nook while fading in (age %d)" % age)
	assert_eq(BattleLayout.drop_pos(bud_drop, 480 + BattleLayout.DROP_APPEAR_TICKS + 200), rest, "Lanternbud star stays in its nook")
	assert_eq(BattleLayout.drop_fall_progress(480, 480, false), 0.0, "fade-in starts at 0")
	assert_eq(BattleLayout.drop_fall_progress(480, 480 + BattleLayout.DROP_APPEAR_TICKS, false), 1.0, "fade-in completes at DROP_APPEAR_TICKS")
	assert_true(BattleLayout.DROP_APPEAR_TICKS > 0 and BattleLayout.DROP_APPEAR_TICKS < BattleLayout.DROP_FALL_TICKS, "the fade-in is quicker than the sky fall")
	var sky_drop := SimLumenDrop.new()
	sky_drop.lane = lane
	sky_drop.pos_x = pos_x
	sky_drop.spawn_tick = 120
	sky_drop.source = &"sky"
	assert_true(BattleLayout.drop_falls_from_top(sky_drop), "sky star falls from the top")
	assert_eq(BattleLayout.drop_pos(sky_drop, 120).y, BattleLayout.ORIGIN.y - 34.0, "sky star starts at the top of the playfield")
	assert_eq(BattleLayout.drop_pos(sky_drop, 120 + BattleLayout.DROP_FALL_TICKS), rest, "sky star lands in the same nook")

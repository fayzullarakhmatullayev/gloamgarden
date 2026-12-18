extends "res://tests/framework/test_case.gd"
## M2 enemies: Gloam Moth (flying), Burrower (tunnels under the first blocker),
## Bloater (splits on death unless chilled or felled quickly), the Sporecap
## (ranged Spitter), and the Rootbound Stag mini-boss (charge telegraph, stagger,
## weak point, phase 2).


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _cfg(extra: Dictionary = {}) -> Dictionary:
	var config := {
		"starting_lumen": 1000,
		"lumen_enabled": false,
		"flora_defs": M2Catalog.flora_defs(),
		"enemy_defs": M2Catalog.enemy_defs(),
		"loadout": M2Catalog.full_loadout(),
	}
	config.merge(extra, true)
	return config


## Flora defs with free, zero-recharge Bramble Bulwarks for multi-wall tests.
func _free_bulwark_defs() -> Dictionary:
	var defs: Dictionary = M2Catalog.flora_defs()
	var wall: FloraDef = defs[&"bramble_bulwark"] as FloraDef
	wall.cost = 0
	wall.recharge_ticks = 0
	return defs


# ---------------------------------------------------------------------------
# Gloam Moth
# ---------------------------------------------------------------------------

func test_gloam_moth_flies_over_blockers_and_reaches_the_wardstone() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloam_moth", "x": 5500}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 0, "column": 4})
	var flora_hits: int = 0
	var triggered: Array[SimEvent] = []
	for _i in 1100:
		sim.tick()
		for event in sim.drain_events():
			match event.type:
				BattleSim.EVENT_FLORA_HIT:
					flora_hits += 1
				BattleSim.EVENT_WARDSTONE_TRIGGERED:
					triggered.append(event)
	assert_eq(flora_hits, 0, "the moth never bites or gets blocked")
	assert_eq(sim.get_flora_at(0, 4).hp, 400)
	assert_eq(triggered.size(), 1)
	assert_eq(triggered[0].tick, 1100, "5500 / 5 = 1100 ticks to reach the threshold")
	assert_eq(triggered[0].data["lane"], 0)
	assert_eq(triggered[0].data["enemy_ids"], [1] as Array[int])
	assert_eq(sim.enemies.size(), 0)


func test_gloam_moth_cannot_be_hit_by_ground_only_attacks() -> void:
	# Cinderbloom: only a moth on the field -> never fires.
	var only_moth := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloam_moth", "x": 1600, "speed": 1}],
	}))
	only_moth.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 0, "column": 0})
	var only_fired: int = 0
	for _i in 200:
		only_moth.tick()
		for event in only_moth.drain_events():
			if event.type == BattleSim.EVENT_PROJECTILE_FIRED:
				only_fired += 1
	assert_eq(only_fired, 0, "Cinderbloom has no ground target")
	assert_eq(only_moth.enemies[0].hp, 50)

	# Splash: the ember aimed at the ground Gloamling leaves the moth untouched even
	# though it sits inside the splash radius.
	var splash := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 0, "kind": "gloam_moth", "x": 1600, "speed": 1},  # id 1
			{"tick": 1, "lane": 0, "kind": "gloamling", "x": 1600, "speed": 1},  # id 2
		],
	}))
	splash.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 0, "column": 0})
	var hit_ids: Array[int] = []
	for _i in 70:
		splash.tick()
		for event in splash.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_HIT:
				hit_ids.append(int(event.data["enemy_id"]))
	assert_eq(hit_ids, [2] as Array[int], "only the ground enemy takes the splash")
	assert_eq(splash.find_enemy(1).hp, 50)
	assert_eq(splash.find_enemy(2).hp, 55)


# ---------------------------------------------------------------------------
# Burrower
# ---------------------------------------------------------------------------

func test_burrower_tunnels_under_the_first_blocker_then_is_stopped_by_the_next() -> void:
	var sim := BattleSim.new(1, _cfg({
		"flora_defs": _free_bulwark_defs(),
		"spawns": [{"tick": 1, "lane": 0, "kind": "burrower", "x": 4751}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 0, "column": 4})  # first wall
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 0, "column": 2})  # second wall
	sim.tick()  # tick 1
	var events: Array[SimEvent] = sim.drain_events()
	var burrowed: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_BURROWED)
	assert_eq(burrowed.size(), 1)
	assert_eq(burrowed[0].tick, 1)
	assert_eq(int(burrowed[0].data["flora_id"]), 1, "tunnelled under the wall at column 4")
	assert_eq(int(burrowed[0].data["column"]), 4)
	var enemy: SimEnemy = sim.enemies[0]
	assert_eq(enemy.pos_x, 3748, "4748 - 1000: passed under the whole column in one action")
	assert_true(enemy.burrow_used)
	assert_eq(_events_of(events, BattleSim.EVENT_FLORA_HIT).size(), 0, "no bite on the tunnelled wall")
	assert_eq(sim.get_flora_at(0, 4).hp, 400)

	sim.advance(332)  # ticks 2..333: walks left to 2752, just outside the second wall's reach
	assert_eq(enemy.pos_x, 2752)
	assert_eq(sim.get_flora_at(0, 2).hp, 400)
	sim.tick()  # tick 334: steps into contact with the second wall and bites it
	assert_eq(enemy.pos_x, 2749)
	assert_eq(sim.get_flora_at(0, 2).hp, 392, "the second blocker holds: 8 damage bite")
	assert_true(enemy.burrow_used)
	sim.tick()  # tick 335: still stuck at the second wall
	assert_eq(enemy.pos_x, 2749)
	assert_eq(sim.get_flora_at(0, 2).hp, 392, "bite cooldown 30 ticks")


func test_burrower_does_not_tunnel_under_non_blockers_or_over_stone() -> void:
	# Thistle Slinger in the way: the Burrower simply bites it.
	var thistle := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "burrower", "x": 4751}],
	}))
	thistle.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 4})
	thistle.tick()
	var thistle_events: Array[SimEvent] = thistle.drain_events()
	assert_eq(_events_of(thistle_events, BattleSim.EVENT_ENEMY_BURROWED).size(), 0)
	assert_eq(thistle.enemies[0].pos_x, 4748)
	assert_eq(thistle.get_flora_at(0, 4).hp, 72, "normal bite: 80 - 8")
	assert_false(thistle.enemies[0].burrow_used)

	# STONE in the cell directly left of the blocker blocks the tunnel.
	var stone := BattleSim.new(1, _cfg({
		"terrain_rows": ["..S......", ".........", ".........", ".........", "........."],
		"spawns": [{"tick": 1, "lane": 0, "kind": "burrower", "x": 3751}],
	}))
	stone.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 0, "column": 3})
	stone.tick()
	var stone_events: Array[SimEvent] = stone.drain_events()
	assert_eq(_events_of(stone_events, BattleSim.EVENT_ENEMY_BURROWED).size(), 0)
	assert_eq(stone.enemies[0].pos_x, 3748, "cannot tunnel: stops and bites like any walker")
	assert_false(stone.enemies[0].burrow_used)
	assert_eq(stone.get_flora_at(0, 3).hp, 392)


func test_burrower_tunnelling_under_column_zero_lands_on_the_steps() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "burrower", "x": 751}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 0, "column": 0})
	sim.tick()
	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(_events_of(events, BattleSim.EVENT_ENEMY_BURROWED).size(), 1)
	var triggered: Array[SimEvent] = _events_of(events, BattleSim.EVENT_WARDSTONE_TRIGGERED)
	assert_eq(triggered.size(), 1, "748 - 1000 = -252 reaches the threshold on the same tick")
	assert_eq(triggered[0].data["enemy_ids"], [1] as Array[int])
	assert_eq(sim.get_flora_at(0, 0).hp, 400, "the wall is untouched")
	assert_eq(sim.enemies.size(), 0)


# ---------------------------------------------------------------------------
# Bloater
# ---------------------------------------------------------------------------

func test_bloater_splits_into_two_gloamlings_thirty_ticks_after_death() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "bloater", "x": 4000, "speed": 1, "hp": 20}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	sim.advance(69)
	var events_69: Array[SimEvent] = sim.drain_events()
	assert_eq(_events_of(events_69, BattleSim.EVENT_ENEMY_DIED).size(), 0, "not dead yet at tick 69")
	assert_eq(sim.enemies.size(), 1)
	sim.tick()  # tick 70: lethal hit (69 ticks after spawn -> not a quick kill)
	var events_70: Array[SimEvent] = sim.drain_events()
	var died: Array[SimEvent] = _events_of(events_70, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].data["kind"], &"bloater")
	var splits: Array[SimEvent] = _events_of(events_70, BattleSim.EVENT_ENEMY_SPLIT)
	assert_eq(splits.size(), 1)
	assert_eq(int(splits[0].data["resolve_tick"]), 100)
	assert_eq(int(splits[0].data["children"]), 2)
	assert_eq(sim.enemies.size(), 0, "no children yet: the split resolves at tick 100")

	sim.advance(29)  # tick 99
	assert_eq(sim.enemies.size(), 0)
	sim.tick()  # tick 100: the two children appear
	var events_100: Array[SimEvent] = sim.drain_events()
	var spawned: Array[SimEvent] = _events_of(events_100, BattleSim.EVENT_ENEMY_SPAWNED)
	assert_eq(spawned.size(), 2)
	assert_eq(spawned[0].data["kind"], &"gloamling")
	assert_eq(spawned[1].data["kind"], &"gloamling")
	assert_eq(int(spawned[0].data["parent_id"]), 1)
	assert_eq([int(spawned[0].data["x"]), int(spawned[1].data["x"])], [3811, 4051], "death x 3931 minus / plus 120")
	assert_eq(sim.enemies.size(), 2)
	assert_eq(sim.enemies[0].id, 2)
	assert_eq(sim.enemies[0].lane, 0)
	assert_eq(sim.enemies[0].pos_x, 3808, "spawned at 3811 then moved 3 units in the enemy phase")
	assert_eq(sim.enemies[1].pos_x, 4048)


func test_bloater_does_not_split_when_chilled_at_death_or_killed_quickly() -> void:
	# Chilled at death: Frostfern at (2, 4) chills the Bloater on tick 1 (area
	# covers columns 3..5, so the Bloater starts at x = 3900 in column 3, out of
	# contact with the Frostfern itself); the thistle's shot lands on tick 67,
	# past the 60-tick quick-kill window, while the 150-tick chill still has 84
	# ticks left.
	var chilled := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "bloater", "x": 3900, "speed": 1, "hp": 20}],
	}))
	chilled.enqueue_command({"type": "plant_flora", "flora": "frostfern", "lane": 2, "column": 4})
	chilled.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 0})
	var chilled_splits: int = 0
	var chilled_death_tick: int = -1
	for _i in 130:
		chilled.tick()
		for event in chilled.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_SPLIT:
				chilled_splits += 1
			elif event.type == BattleSim.EVENT_ENEMY_DIED and chilled_death_tick == -1:
				chilled_death_tick = event.tick
	assert_eq(chilled_death_tick, 67)
	assert_eq(chilled_splits, 0, "a chilled Bloater dies without splitting")
	assert_eq(chilled.enemies.size(), 0, "no children appeared by tick 130")
	assert_eq(chilled.get_flora_at(2, 4).hp, 80, "the Bloater never reached the Frostfern")

	# Quick kill: the same shot lands on tick 4, only 3 ticks after spawning.
	var quick := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "bloater", "x": 1000, "speed": 1, "hp": 20}],
	}))
	quick.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 0})
	var quick_splits: int = 0
	var quick_death_tick: int = -1
	for _i in 130:
		quick.tick()
		for event in quick.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_SPLIT:
				quick_splits += 1
			elif event.type == BattleSim.EVENT_ENEMY_DIED and quick_death_tick == -1:
				quick_death_tick = event.tick
	assert_eq(quick_death_tick, 4)
	assert_eq(quick_splits, 0, "felled inside 60 ticks of spawning: no split")
	assert_eq(quick.enemies.size(), 0)


func test_bloater_split_keeps_the_wave_open_until_the_children_are_dealt_with() -> void:
	var enemy_defs: Dictionary = M2Catalog.enemy_defs()
	var child_def: EnemyDef = enemy_defs[&"gloamling"] as EnemyDef
	child_def.max_hp = 20  # children die to a single thistle hit
	var sim := BattleSim.new(1, _cfg({
		"enemy_defs": enemy_defs,
		"waves": [{
			"start_tick": 1,
			"spawns": [{"delay": 0, "lane": 0, "kind": "bloater", "x": 4000, "speed": 1, "hp": 20}],
		}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	var wave_cleared_tick: int = -1
	var death_ticks: Array[int] = []
	var won_tick: int = -1
	for _i in 400:
		sim.tick()
		for event in sim.drain_events():
			match event.type:
				BattleSim.EVENT_ENEMY_DIED:
					death_ticks.append(event.tick)
				BattleSim.EVENT_WAVE_CLEARED:
					wave_cleared_tick = event.tick
				BattleSim.EVENT_BATTLE_WON:
					won_tick = event.tick
		if event_index_finished(sim):
			break
	assert_eq(death_ticks[0], 70, "the Bloater dies first")
	assert_eq(wave_cleared_tick, 246, "only after both children spawned (tick 100) and died (ticks 163 and 246)")
	assert_eq(sim.waves[0]["total_spawns"], 3, "the split children were added to the wave")
	assert_eq(sim.waves[0]["spawned"], 3)
	assert_true(sim.is_won)
	assert_eq(won_tick, wave_cleared_tick)
	assert_eq(sim.enemies_killed, 3)


func event_index_finished(sim: BattleSim) -> bool:
	return sim.is_won or sim.is_lost


# ---------------------------------------------------------------------------
# The Rootbound Stag
# ---------------------------------------------------------------------------

func test_rootbound_stag_telegraphs_charges_stamps_the_wall_and_exposes_its_weak_point() -> void:
	var sim := BattleSim.new(1, _cfg({
		"abilities": {"dawnlance": {"cooldown_ticks": 500, "damage": 150, "ignores_armor": true}},
		"spawns": [{"tick": 1, "lane": 2, "kind": "rootbound_stag", "x": 9500}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 2, "column": 4})
	var stag: SimEnemy = null
	var telegraphs: Array[SimEvent] = []
	var charge_starts: Array[SimEvent] = []
	var impacts: Array[SimEvent] = []
	var staggers: Array[SimEvent] = []
	for _i in 761:
		sim.tick()
		for event in sim.drain_events():
			match event.type:
				BattleSim.EVENT_BOSS_TELEGRAPH:
					telegraphs.append(event)
				BattleSim.EVENT_BOSS_CHARGE_STARTED:
					charge_starts.append(event)
				BattleSim.EVENT_BOSS_IMPACT:
					impacts.append(event)
				BattleSim.EVENT_BOSS_STAGGERED:
					staggers.append(event)
		if sim.enemies.size() > 0 and stag == null:
			stag = sim.enemies[0]
		if _i == 299:
			assert_eq(stag.boss_state, SimEnemy.BOSS_TELEGRAPH, "wind-up begins when the 300-tick timer runs out")
			assert_eq(stag.pos_x, 9200, "walked slowly (speed 1) for 300 ticks")
			assert_eq(stag.boss_timer, 90)
		if _i == 388:  # end of tick 389: one wind-up tick left
			assert_eq(stag.boss_state, SimEnemy.BOSS_TELEGRAPH)
			assert_eq(stag.boss_timer, 1)
			assert_eq(impacts.size(), 0)
		if _i == 389:  # end of tick 390: the wind-up finished, the Stag is charging
			assert_eq(stag.boss_state, SimEnemy.BOSS_CHARGE)
			assert_eq(stag.boss_timer, 0)
			assert_eq(charge_starts.size(), 1)
	# Tick 761 has just finished inside the loop: the charge connected with the wall.
	assert_eq(telegraphs.size(), 1)
	assert_eq(telegraphs[0].tick, 300)
	assert_eq(int(telegraphs[0].data["duration_ticks"]), 90)
	assert_eq(telegraphs[0].data["phase"], 1)
	assert_eq(charge_starts.size(), 1)
	assert_eq(charge_starts[0].tick, 390)
	assert_eq(int(charge_starts[0].data["speed"]), 12)
	assert_eq(int(charge_starts[0].data["x"]), 9200)
	assert_eq(impacts.size(), 1)
	assert_eq(impacts[0].tick, 761)
	assert_eq(int(impacts[0].data["column"]), 4)
	assert_true(bool(impacts[0].data["destroyed"]), "500 charge damage destroys the 400 HP wall")
	assert_eq(int(impacts[0].data["stagger_ticks"]), 150)
	assert_eq(staggers.size(), 1)
	assert_eq(staggers[0].tick, 761)
	assert_eq(sim.get_flora_at(2, 4), null, "the wall was stamped out")
	assert_eq(stag.pos_x, 4748, "stopped just inside the wall's column")
	assert_eq(stag.boss_state, SimEnemy.BOSS_STAGGERED)
	assert_eq(stag.boss_timer, 150)
	assert_eq(stag.hp, 900, "no damage taken yet")

	# Tick 762: plant a Thistle Slinger in the freed cell and fire Dawnlance.
	# While staggered the Stag takes 3/2 damage (raw * 3 / 2) and armor is ignored.
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 4})
	sim.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": 2})
	sim.tick()  # tick 762
	var events_762: Array[SimEvent] = sim.drain_events()
	var hits_762: Array[SimEvent] = _events_of(events_762, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits_762.size(), 2)
	assert_eq(int(hits_762[0].data["amount"]), 225, "Dawnlance 150 * 3 / 2 on the weak point")
	assert_eq(int(hits_762[0].data["raw_damage"]), 225)
	assert_eq(int(hits_762[0].data["armor_absorbed"]), 0)
	assert_true(bool(hits_762[0].data["weak_point"]))
	assert_eq(hits_762[0].data["source"], &"dawnlance")
	assert_eq(int(hits_762[1].data["amount"]), 30, "Thistle 20 * 3 / 2: the Stag's armor 8 is ignored")
	assert_true(bool(hits_762[1].data["weak_point"]))
	assert_eq(stag.hp, 900 - 225 - 30)
	# Stagger countdown: set to 150 on tick 761, decremented once on tick 762.
	assert_eq(stag.boss_state, SimEnemy.BOSS_STAGGERED)
	assert_eq(stag.boss_timer, 149)

	sim.advance(148)  # ticks 763..910: boss_timer = 1
	assert_eq(stag.boss_state, SimEnemy.BOSS_STAGGERED)
	assert_eq(stag.boss_timer, 1)
	sim.tick()  # tick 911: recovers and starts the 420-tick charge cooldown
	assert_eq(stag.boss_state, SimEnemy.BOSS_WALK)
	assert_eq(stag.boss_timer, 420)


func test_rootbound_stag_second_charge_runs_to_the_threshold_and_triggers_the_wardstone() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "rootbound_stag", "x": 9500}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 2, "column": 4})
	var telegraph_ticks: Array[int] = []
	var triggered: Array[SimEvent] = []
	for _i in 1800:
		sim.tick()
		for event in sim.drain_events():
			match event.type:
				BattleSim.EVENT_BOSS_TELEGRAPH:
					telegraph_ticks.append(event.tick)
				BattleSim.EVENT_WARDSTONE_TRIGGERED:
					triggered.append(event)
		if sim.enemies.size() == 0 and sim.current_tick > 1000:
			break
	# First cycle: walk 300 (to 9200), telegraph 90, charge 371 ticks to x = 4748 (tick 761),
	# stagger 150 (to tick 911), cooldown 420 (to tick 1331), telegraph at 1331.
	assert_eq(telegraph_ticks, [300, 1331] as Array[int])
	assert_eq(triggered.size(), 1)
	assert_eq(triggered[0].tick, 1782, "charge reaches x <= 0 on tick 1782")
	assert_eq(triggered[0].data["lane"], 2)
	assert_eq((triggered[0].data["enemy_ids"] as Array).size(), 1)
	assert_eq(sim.enemies_spawned, 1)
	assert_eq(sim.enemies_killed, 0, "the Wardstone removed the Stag rather than killing it")


func test_rootbound_stag_phase_two_summons_skitters_and_charges_faster() -> void:
	# Boss with 60 HP: three thistle hits (12 damage each through armor 8, ticks
	# 145, 228 and 310) drop it to 24 HP, which is <= half of 60 and triggers
	# phase 2 on tick 310.
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "rootbound_stag", "x": 9500, "hp": 60}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 2})
	var phase_events: Array[SimEvent] = []
	var spawns: Array[SimEvent] = []
	var charge_starts: Array[SimEvent] = []
	var died: Array[SimEvent] = []
	for _i in 470:
		sim.tick()
		for event in sim.drain_events():
			match event.type:
				BattleSim.EVENT_BOSS_PHASE_CHANGED:
					phase_events.append(event)
				BattleSim.EVENT_ENEMY_SPAWNED:
					if event.tick > 1:
						spawns.append(event)
				BattleSim.EVENT_BOSS_CHARGE_STARTED:
					charge_starts.append(event)
				BattleSim.EVENT_ENEMY_DIED:
					died.append(event)
	assert_eq(phase_events.size(), 1)
	assert_eq(phase_events[0].tick, 310)
	assert_eq(phase_events[0].data["phase"], 2)
	assert_eq(int(phase_events[0].data["hp"]), 24)
	assert_eq(phase_events[0].data["kind"], &"rootbound_stag")
	assert_eq(spawns.size(), 2, "the phase change immediately summons two Skitters")
	assert_eq(spawns[0].tick, 311, "queued as pending children, spawned at the next spawn step")
	assert_eq(spawns[0].data["kind"], &"skitter")
	assert_eq(int(spawns[0].data["parent_id"]), 1)
	assert_eq(int(spawns[0].data["lane"]), 1)
	assert_eq(int(spawns[0].data["x"]), 9500)
	assert_eq(int(spawns[1].data["lane"]), 3)
	assert_eq(charge_starts.size(), 1)
	assert_eq(charge_starts[0].tick, 390, "the wind-up already in progress ends on its original schedule")
	assert_eq(int(charge_starts[0].data["speed"]), 14, "phase 2 charge speed")
	assert_eq(charge_starts[0].data["phase"], 2)
	assert_eq(died.size(), 1, "the Stag falls to the next two thistle hits during the charge")
	assert_eq(died[0].tick, 458)
	assert_eq(sim.enemies_killed, 1)
	assert_eq(sim.enemies.size(), 2, "the summoned Skitters remain")


func test_rootbound_stag_phase_two_summon_cadence_uses_the_only_adjacent_lane_at_the_edge() -> void:
	var sim := BattleSim.new(1, _cfg({
		"abilities": {"dawnlance": {"cooldown_ticks": 100000, "damage": 30, "ignores_armor": true}},
		"spawns": [{"tick": 1, "lane": 0, "kind": "rootbound_stag", "x": 9500, "hp": 60}],
	}))
	sim.tick()  # tick 1: the Stag spawns
	sim.drain_events()
	sim.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": 0})
	sim.tick()  # tick 2 command phase: 30 damage -> 30 HP = half -> phase 2
	var first_spawns: Array[SimEvent] = []
	for event in sim.drain_events():
		if event.type == BattleSim.EVENT_ENEMY_SPAWNED:
			first_spawns.append(event)
	assert_eq(first_spawns.size(), 2, "both summons go to lane 1 (the only adjacent lane to lane 0)")
	assert_eq([int(first_spawns[0].data["lane"]), int(first_spawns[1].data["lane"])], [1, 1])
	assert_eq([first_spawns[0].tick, first_spawns[1].tick], [2, 2])
	var stag: SimEnemy = sim.find_enemy(1)
	assert_eq(stag.boss_phase, 2)
	assert_eq(stag.boss_summon_timer, 479, "480 at the phase change, decremented once in the enemy phase of tick 2")

	var later_spawns: Array[SimEvent] = []
	for _i in 488:
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_SPAWNED:
				later_spawns.append(event)
	assert_eq(later_spawns.size(), 2, "one more summon batch after the 480-tick interval")
	assert_eq([later_spawns[0].tick, later_spawns[1].tick], [482, 482], "timer hits 0 in enemy phase 481; pending spawns resolve at 482")
	assert_eq([int(later_spawns[0].data["lane"]), int(later_spawns[1].data["lane"])], [1, 1])
	assert_true(sim.find_enemy(1) != null, "the Stag is still alive (walking, then telegraphing/charging)")


# ---------------------------------------------------------------------------
# Sporecap (Spitter)
# ---------------------------------------------------------------------------

func test_sporecap_stops_out_of_reach_and_spits_the_front_flora() -> void:
	# A Sporecap walks until the rightmost non-hazard flora ahead in its lane
	# is within 2200 units (2.2 columns), stands still and spits a 16-damage
	# glob every 60 ticks. It never bites: every flora hit it causes is a spit.
	var sim := BattleSim.new(1, _cfg({
		"flora_defs": _free_bulwark_defs(),
		"spawns": [{"tick": 1, "lane": 2, "kind": "sporecap", "x": 7600}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 2, "column": 4})  # front
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 2, "column": 1})  # behind
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 1, "column": 4})  # other lane

	var log: Array[SimEvent] = []
	for _i in 299:
		sim.tick()
		log.append_array(sim.drain_events())
	var enemy: SimEnemy = sim.enemies[0]
	assert_eq(enemy.kind, &"sporecap")
	assert_eq(enemy.behavior, &"spitter")
	assert_eq(enemy.pos_x, 6703, "still walking: 7600 - 3 * 299")
	assert_eq(_events_of(log, BattleSim.EVENT_ENEMY_SPAT).size(), 0, "no spore glob out of range")
	assert_eq(_events_of(log, BattleSim.EVENT_FLORA_HIT).size(), 0)

	sim.tick()  # tick 300: 6703 -> 6700 = wall (4500) + 2200, in range: first spit
	log.append_array(sim.drain_events())
	assert_eq(enemy.pos_x, 6700, "stops exactly at attack range")
	var spats: Array[SimEvent] = _events_of(log, BattleSim.EVENT_ENEMY_SPAT)
	assert_eq(spats.size(), 1)
	assert_eq(spats[0].tick, 300)
	var d: Dictionary = spats[0].data
	assert_eq(int(d["enemy_id"]), enemy.id)
	assert_eq(d["kind"], &"sporecap")
	assert_eq(int(d["lane"]), 2)
	assert_eq(int(d["x"]), 6700)
	assert_eq(d["target_kind"], &"bramble_bulwark")
	assert_eq(int(d["column"]), 4, "targets the front-most flora, not the col-1 wall")
	assert_eq(int(d["target_x"]), 4500)
	assert_eq(int(d["damage"]), 16)
	assert_eq(int(d["hp"]), 384)
	assert_eq(sim.get_flora_at(2, 4).hp, 384)
	assert_eq(sim.get_flora_at(2, 1).hp, 400, "the wall behind is not targeted")
	assert_eq(sim.get_flora_at(1, 4).hp, 400, "the other lane is not targeted")

	# 60-tick cadence and stand-still: spits again at 360, 420, ...
	for _i in 60:
		sim.tick()
		log.append_array(sim.drain_events())
	spats = _events_of(log, BattleSim.EVENT_ENEMY_SPAT)
	assert_eq(spats.size(), 2, "one glob per 60 ticks")
	assert_eq(spats[1].tick, 360)
	assert_eq(int(spats[1].data["hp"]), 368)
	assert_eq(enemy.pos_x, 6700, "the Sporecap never closes into biting range")

	# 25 globs (25 * 16 = 400) fell the wall at tick 300 + 24 * 60 = 1740.
	for _i in 1380:  # ticks 361..1740
		sim.tick()
		log.append_array(sim.drain_events())
	spats = _events_of(log, BattleSim.EVENT_ENEMY_SPAT)
	assert_eq(spats.size(), 25)
	assert_eq(spats[24].tick, 1740)
	assert_eq(int(spats[24].data["hp"]), 0)
	assert_eq(sim.get_flora_at(2, 4), null, "the front wall is slimed")
	var died: Array[SimEvent] = _events_of(log, BattleSim.EVENT_FLORA_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 1740)
	assert_eq(died[0].data["reason"], "spat")
	assert_eq(int(died[0].data["enemy_id"]), enemy.id)
	assert_eq(int(died[0].data["column"]), 4)
	var hits: Array[SimEvent] = _events_of(log, BattleSim.EVENT_FLORA_HIT)
	assert_eq(hits.size(), 25, "every flora hit was a spit; the Sporecap never bites")
	assert_eq(sim.flora_lost_count, 1)
	assert_eq(enemy.pos_x, 6700)

	# With the front wall gone the far wall at col 1 is 5200 away: it walks
	# again, covering 3000 units in 1000 ticks, and spits from 3700.
	sim.tick()  # tick 1741
	log.append_array(sim.drain_events())
	assert_eq(enemy.pos_x, 6697, "resumes walking once nothing is in spit range")
	for _i in 999:  # ticks 1742..2740
		sim.tick()
		log.append_array(sim.drain_events())
	spats = _events_of(log, BattleSim.EVENT_ENEMY_SPAT)
	assert_eq(spats.size(), 26)
	assert_eq(spats[25].tick, 2740, "1000 ticks of walking, then it spits at once")
	assert_eq(int(spats[25].data["column"]), 1)
	assert_eq(int(spats[25].data["x"]), 3700)
	assert_eq(int(spats[25].data["hp"]), 384)
	assert_eq(enemy.pos_x, 3700)


func test_sporecap_cannot_spit_from_the_mist_road_and_never_bites_the_edge_wall() -> void:
	# Spawned on the mist road (x >= 9000) with a wall at the right-hand edge
	# of the lawn, the Sporecap must step onto the lawn before it can spit,
	# and it stops there: 8998 is well short of the col-8 contact point (8750).
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "sporecap", "x": 9100}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 2, "column": 8})
	var log: Array[SimEvent] = []
	for _i in 33:
		sim.tick()
		log.append_array(sim.drain_events())
	var enemy: SimEnemy = sim.enemies[0]
	assert_eq(enemy.pos_x, 9001, "still on the mist road after 33 ticks: 9100 - 3 * 33")
	assert_eq(_events_of(log, BattleSim.EVENT_ENEMY_SPAT).size(), 0, "no spitting from off the lawn")
	assert_eq(_events_of(log, BattleSim.EVENT_FLORA_HIT).size(), 0)
	sim.tick()  # tick 34: 9001 -> 8998 (on the lawn), and the wall is 498 away: spit
	log.append_array(sim.drain_events())
	assert_eq(enemy.pos_x, 8998)
	var spats: Array[SimEvent] = _events_of(log, BattleSim.EVENT_ENEMY_SPAT)
	assert_eq(spats.size(), 1)
	assert_eq(spats[0].tick, 34, "first on-lawn tick")
	assert_eq(int(spats[0].data["x"]), 8998)
	assert_eq(int(spats[0].data["column"]), 8)
	assert_eq(int(spats[0].data["hp"]), 384)
	for _i in 60:
		sim.tick()
		log.append_array(sim.drain_events())
	spats = _events_of(log, BattleSim.EVENT_ENEMY_SPAT)
	assert_eq(spats.size(), 2)
	assert_eq(spats[1].tick, 94)
	assert_eq(enemy.pos_x, 8998, "stands at the lawn's edge instead of walking to the wall")
	assert_eq(sim.get_flora_at(2, 8).hp, 368)
	assert_eq(_events_of(log, BattleSim.EVENT_FLORA_HIT).size(), 2, "two spits, zero bites")


func test_sporecap_ignores_caltrop_as_a_target_and_thorns_still_cut_it() -> void:
	# Only a Caltrop Creeper at col 6 and a wall at col 1 in the lane: the
	# Caltrop is within reach but is never a target, so the Sporecap walks
	# over the thorns (taking 8 damage and a chill pulse every 30 ticks) all
	# the way to 1500 + 2200 = 3700 before its first glob flies.
	var sim := BattleSim.new(1, _cfg({
		"flora_defs": _free_bulwark_defs(),
		"spawns": [{"tick": 1, "lane": 0, "kind": "sporecap", "x": 6900}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "caltrop_creeper", "lane": 0, "column": 6})
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 0, "column": 1})
	var log: Array[SimEvent] = []
	var first_spat: SimEvent = null
	for _i in 3000:
		sim.tick()
		for event in sim.drain_events():
			log.append(event)
			if event.type == BattleSim.EVENT_ENEMY_SPAT and first_spat == null:
				first_spat = event
		if first_spat != null:
			break
	assert_true(first_spat != null, "the Sporecap reaches the wall and spits")
	assert_eq(int(first_spat.data["column"]), 1, "globs go to the wall, never the Caltrop")
	assert_eq(first_spat.data["target_kind"], &"bramble_bulwark")
	var spat_x: int = int(first_spat.data["x"])
	assert_true(spat_x <= 3700 and spat_x > 3690, "stopped at the range edge (1500 + 2200), past the thorns: %d" % spat_x)
	var enemy: SimEnemy = sim.enemies[0]
	assert_eq(enemy.pos_x, spat_x, "stands still at the range edge")
	var caltrop: SimFlora = sim.get_flora_at(0, 6)
	assert_true(caltrop != null and caltrop.alive)
	assert_eq(caltrop.hp, 60, "the Caltrop is untouched")
	# The thorns cut the Sporecap while it crossed column 6: 8 damage per pulse.
	var thorn_hits: Array[SimEvent] = []
	var thorn_damage: int = 0
	for event in _events_of(log, BattleSim.EVENT_ENEMY_HIT):
		if int(event.data["enemy_id"]) == enemy.id and event.data["source"] == &"caltrop":
			thorn_hits.append(event)
			thorn_damage += int(event.data["amount"])
	assert_true(thorn_hits.size() >= 10, "every 30 ticks in the thorn column cuts the Sporecap")
	assert_eq(thorn_damage, thorn_hits.size() * 8)
	assert_eq(enemy.hp, 200 - thorn_damage, "the thorns are the only damage it took")
	# The pulses only land while it is inside column 6 [6000, 7000).
	for hit in thorn_hits:
		var hit_x: int = int(hit.data["x"])
		assert_true(hit_x >= 6000 and hit_x < 7000, "thorns bite inside their own column")

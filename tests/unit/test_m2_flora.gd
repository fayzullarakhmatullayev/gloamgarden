extends "res://tests/framework/test_case.gd"
## M2 flora: Frostfern chill pulse, Twinbell dual-lane shots, Caltrop Creeper
## hazard, Heartroot piercing beam.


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


# ---------------------------------------------------------------------------
# Frostfern
# ---------------------------------------------------------------------------

func test_frostfern_pulse_chills_ground_enemies_in_the_3x3_area_only() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3500, "speed": 3},  # id 1, in area
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 3500, "speed": 1},  # id 2, adjacent lane
			{"tick": 1, "lane": 3, "kind": "gloamling", "x": 3500, "speed": 1},  # id 3, adjacent lane
			{"tick": 1, "lane": 4, "kind": "gloamling", "x": 3500, "speed": 3},  # id 4, two lanes away
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 2500, "speed": 3},  # id 5, column 2 (out)
			{"tick": 1, "lane": 2, "kind": "gloam_moth", "x": 3500, "speed": 1},  # id 6, flying (out)
		],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "frostfern", "lane": 2, "column": 4})
	sim.tick()  # tick 1: planted, pulses immediately
	var pulses: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_FLORA_PULSED)
	assert_eq(pulses.size(), 1)
	assert_eq(pulses[0].data["behavior"], &"pulser")
	assert_eq(pulses[0].data["lane"], 2)
	assert_eq(pulses[0].data["column"], 4)
	assert_eq(int(pulses[0].data["chill_ticks"]), 150)
	var hit_ids: Array = pulses[0].data["hit_enemy_ids"]
	assert_eq(hit_ids, [1, 2, 3] as Array[int])

	var e1: SimEnemy = sim.enemies[0]
	var e2: SimEnemy = sim.enemies[1]
	var e3: SimEnemy = sim.enemies[2]
	var e4: SimEnemy = sim.enemies[3]
	var e5: SimEnemy = sim.enemies[4]
	var e6: SimEnemy = sim.enemies[5]
	assert_eq(e1.chill_ticks_left, 149, "applied in the flora phase, ticked down once in the enemy phase")
	assert_eq(e2.chill_ticks_left, 149)
	assert_eq(e3.chill_ticks_left, 149)
	assert_eq(e4.chill_ticks_left, 0, "two lanes away is outside the 3x3 area")
	assert_eq(e5.chill_ticks_left, 0, "column 2 is outside the 3x3 area")
	assert_eq(e6.chill_ticks_left, 0, "flyers are not chilled by the pulse")
	assert_eq(e1.pos_x, 3498, "chilled speed 3 -> floor(3 * 2 / 3) = 2")
	assert_eq(e4.pos_x, 3497, "unchilled speed stays 3")
	assert_eq(e6.pos_x, 3499, "flyer speed is not chilled")


func test_frostfern_repulses_every_180_ticks_refreshing_without_stacking() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3500, "speed": 1}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "frostfern", "lane": 2, "column": 4})
	sim.tick()  # tick 1: first pulse
	sim.drain_events()
	var enemy: SimEnemy = sim.enemies[0]
	sim.advance(149)  # tick 150: last chilled action this pulse
	assert_eq(enemy.chill_ticks_left, 0)
	assert_eq(enemy.pos_x, 3500 - 150, "chilled (min 1) the whole time")
	sim.advance(30)  # tick 180: still before the second pulse
	assert_eq(enemy.chill_ticks_left, 0)
	sim.tick()  # tick 181: second pulse
	var pulses: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_FLORA_PULSED)
	assert_eq(pulses.size(), 1)
	assert_eq(pulses[0].tick, 181)
	assert_eq(enemy.chill_ticks_left, 149, "refreshed to 150 then ticked down once; never stacked")


func test_frostfern_moonlit_bonus_extends_chill_after_dusk() -> void:
	var sim := BattleSim.new(1, _cfg({
		"dusk_tick": 1,
		"spawns": [{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3500, "speed": 1}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "frostfern", "lane": 2, "column": 4})
	sim.tick()
	var pulses: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_FLORA_PULSED)
	assert_eq(pulses.size(), 1)
	assert_eq(int(pulses[0].data["chill_ticks"]), 225, "150 * 3 / 2")
	assert_eq(sim.enemies[0].chill_ticks_left, 224)


func test_frostfern_does_not_chill_the_rootbound_stag() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "rootbound_stag", "x": 3500, "speed": 1}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "frostfern", "lane": 2, "column": 4})
	sim.tick()
	var pulses: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_FLORA_PULSED)
	assert_eq(pulses.size(), 1)
	assert_eq((pulses[0].data["hit_enemy_ids"] as Array).size(), 0, "mini-bosses are immune to chill")
	assert_eq(sim.enemies[0].chill_ticks_left, 0)


# ---------------------------------------------------------------------------
# Twinbell
# ---------------------------------------------------------------------------

func test_twinbell_alternates_own_lane_and_nearest_adjacent_lane() -> void:
	# Twinbell at (2, 2): pos 2500, damage 18, interval 90, petal speed 45.
	var sim := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3500, "speed": 1},
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 3400, "speed": 1},
			{"tick": 1, "lane": 3, "kind": "gloamling", "x": 3600, "speed": 1},
		],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 2, "column": 2})
	var fired: Array[SimEvent] = []
	for _i in 300:
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_PROJECTILE_FIRED:
				fired.append(event)
	assert_eq(fired.size(), 4, "shots on ticks 1, 91, 181, 271")
	assert_eq([fired[0].tick, fired[1].tick, fired[2].tick, fired[3].tick], [1, 91, 181, 271])
	assert_eq([int(fired[0].data["lane"]), int(fired[1].data["lane"]), int(fired[2].data["lane"]), int(fired[3].data["lane"])], [2, 1, 2, 1])
	assert_eq(fired[0].data["kind"], &"petal")
	assert_eq(sim.get_flora_at(2, 2).alt_adjacent, false, "four shots: back to preferring its own lane")
	assert_eq(sim.get_flora_at(2, 2).attack_cooldown, 61, "set to 90 on tick 271, decremented ticks 272..300")

	# Adjacent tie-break: equal distance prefers the lower lane index.
	var tie := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 3400, "speed": 1},
			{"tick": 1, "lane": 3, "kind": "gloamling", "x": 3400, "speed": 1},
		],
	}))
	tie.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 2, "column": 2})
	var tie_lanes: Array[int] = []
	for _i in 100:
		tie.tick()
		for event in tie.drain_events():
			if event.type == BattleSim.EVENT_PROJECTILE_FIRED:
				tie_lanes.append(int(event.data["lane"]))
	assert_eq(tie_lanes, [1, 1] as Array[int], "own lane is empty so both shots go to adjacent; tie picks lane 1")

	# Nearest adjacent lane wins when distances differ (lane 3 enemy closer to the threshold).
	var near := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3500, "speed": 1},
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 3500, "speed": 1},
			{"tick": 1, "lane": 3, "kind": "gloamling", "x": 3200, "speed": 1},
		],
	}))
	near.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 2, "column": 2})
	var near_lanes: Array[int] = []
	for _i in 100:
		near.tick()
		for event in near.drain_events():
			if event.type == BattleSim.EVENT_PROJECTILE_FIRED:
				near_lanes.append(int(event.data["lane"]))
	assert_eq(near_lanes, [2, 3] as Array[int])


func test_twinbell_falls_back_to_own_lane_when_adjacent_lanes_are_empty() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3500, "speed": 1}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 2, "column": 2})
	var lanes: Array[int] = []
	for _i in 95:
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_PROJECTILE_FIRED:
				lanes.append(int(event.data["lane"]))
	assert_eq(lanes, [2, 2] as Array[int], "keeps trying the adjacent lane first, falls back to its own lane")
	assert_true(sim.get_flora_at(2, 2).alt_adjacent, "still wants the adjacent lane next")


func test_only_air_capable_attacks_hit_gloam_moths() -> void:
	# Thistle Slinger (ground only) shoots straight past the moth at the Gloamling behind it.
	var sim := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "gloam_moth", "x": 3500, "speed": 1},
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 4000, "speed": 1},
		],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 2})
	sim.tick()
	var fired: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1)
	assert_eq(int(fired[0].data["target_id"]), 2, "the Gloamling is the thistle's target, not the moth")
	assert_false(sim.projectiles[0].hits_air)
	var moth: SimEnemy = sim.enemies[0]
	var gloamling: SimEnemy = sim.enemies[1]
	var hits_on_moth: int = 0
	var hits_on_gloamling: int = 0
	for _i in 60:  # ticks 2..61: one shot lands (tick 27); the next is only fired on tick 85
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_HIT:
				if int(event.data["enemy_id"]) == 1:
					hits_on_moth += 1
				elif int(event.data["enemy_id"]) == 2:
					hits_on_gloamling += 1
	assert_eq(hits_on_moth, 0, "thorns pass through flyers")
	assert_eq(hits_on_gloamling, 1)
	assert_eq(moth.hp, 50)
	assert_eq(gloamling.hp, 80)

	# Twinbell fires a petal at the nearest flying enemy and damages it.
	var twin := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 2, "kind": "gloam_moth", "x": 3500, "speed": 1}],
	}))
	twin.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 2, "column": 2})
	twin.tick()
	assert_true(twin.projectiles[0].hits_air)
	var twin_hits: Array[SimEvent] = []
	for _i in 60:
		twin.tick()
		for event in twin.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_HIT:
				twin_hits.append(event)
	assert_eq(twin_hits.size(), 1)
	assert_eq(twin_hits[0].data["kind"], &"gloam_moth")
	assert_eq(int(twin_hits[0].data["amount"]), 18)


# ---------------------------------------------------------------------------
# Caltrop Creeper
# ---------------------------------------------------------------------------

func test_caltrop_does_not_block_and_pulses_on_ground_enemies_in_its_cell() -> void:
	# Tough Gloamling (500 HP) walks across column 4 from right to left.
	# Chilled on the very first pulse it moves 2 units/tick, so it stays inside
	# [4000, 5000) for ticks 1..451 and is pulsed on ticks 1, 31, ..., 451.
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloamling", "x": 4900, "speed": 3, "hp": 500}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "caltrop_creeper", "lane": 0, "column": 4})
	var pulses: Array[SimEvent] = []
	var hits: Array[SimEvent] = []
	var flora_hits: Array[SimEvent] = []
	for _i in 460:
		sim.tick()
		for event in sim.drain_events():
			match event.type:
				BattleSim.EVENT_FLORA_PULSED:
					pulses.append(event)
				BattleSim.EVENT_ENEMY_HIT:
					hits.append(event)
				BattleSim.EVENT_FLORA_HIT:
					flora_hits.append(event)
	var caltrop: SimFlora = sim.get_flora_at(0, 4)
	assert_true(caltrop != null and caltrop.alive, "the creeper survives: enemies never bite it")
	assert_eq(caltrop.hp, 60)
	assert_eq(flora_hits.size(), 0, "the Gloamling walked straight through instead of biting")
	var enemy: SimEnemy = sim.enemies[0]
	assert_eq(enemy.pos_x, 3980, "4900 - 460 ticks at the chilled speed of 2")
	assert_true(enemy.pos_x < 4000, "it left the cell")
	assert_eq(pulses.size(), 16, "ticks 1 + 30k for k = 0..15")
	assert_eq(pulses[0].tick, 1)
	assert_eq(pulses[1].tick, 31)
	assert_eq(pulses[15].tick, 451)
	assert_eq(int(pulses[0].data["chill_ticks"]), 45)
	assert_eq((pulses[0].data["hit_enemy_ids"] as Array), [1] as Array[int])
	assert_eq(hits.size(), 16)
	for hit in hits:
		assert_eq(int(hit.data["amount"]), 8)
		assert_eq(hit.data["source"], &"caltrop")
	assert_eq(enemy.hp, 500 - 8 * 16)


func test_caltrop_can_fell_a_walker_standing_on_its_thorns() -> void:
	# Default 100 HP Gloamling: the 13th pulse (tick 361) is lethal.
	var sim := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloamling", "x": 4900, "speed": 3}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "caltrop_creeper", "lane": 0, "column": 4})
	var pulses: int = 0
	var hits: int = 0
	var died: Array[SimEvent] = []
	for _i in 380:
		sim.tick()
		for event in sim.drain_events():
			match event.type:
				BattleSim.EVENT_FLORA_PULSED:
					pulses += 1
				BattleSim.EVENT_ENEMY_HIT:
					hits += 1
				BattleSim.EVENT_ENEMY_DIED:
					died.append(event)
	assert_eq(pulses, 13)
	assert_eq(hits, 13)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 361)
	assert_eq(died[0].data["source"], &"caltrop")
	assert_eq(sim.enemies.size(), 0, "dead enemy was compacted away")
	assert_eq(sim.enemies_killed, 1)


func test_caltrop_ignores_flyers_and_uses_half_open_column_bounds() -> void:
	# Flyer hovering in the cell: no pulses at all.
	var fly := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloam_moth", "x": 4900, "speed": 1}],
	}))
	fly.enqueue_command({"type": "plant_flora", "flora": "caltrop_creeper", "lane": 0, "column": 4})
	var fly_pulses: int = 0
	for _i in 60:
		fly.tick()
		for event in fly.drain_events():
			if event.type == BattleSim.EVENT_FLORA_PULSED:
				fly_pulses += 1
	assert_eq(fly_pulses, 0)
	assert_eq(fly.enemies[0].hp, 50)

	# x = 5000 belongs to column 5: immune. x = 4000 belongs to column 4: hit.
	var right_edge := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloamling", "x": 5001, "speed": 1}],
	}))
	right_edge.enqueue_command({"type": "plant_flora", "flora": "caltrop_creeper", "lane": 0, "column": 4})
	var edge_first_pulse_tick: int = -1
	for _i in 6:
		right_edge.tick()
		for event in right_edge.drain_events():
			if event.type == BattleSim.EVENT_FLORA_PULSED and edge_first_pulse_tick == -1:
				edge_first_pulse_tick = event.tick
	# x: tick 1 -> 5000 (col 5), tick 2 -> 4999 (col 4): first pulse on tick 3.
	assert_eq(edge_first_pulse_tick, 3)

	var left_edge := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloamling", "x": 4000, "speed": 1}],
	}))
	left_edge.enqueue_command({"type": "plant_flora", "flora": "caltrop_creeper", "lane": 0, "column": 4})
	left_edge.tick()
	var left_pulses: Array[SimEvent] = _events_of(left_edge.drain_events(), BattleSim.EVENT_FLORA_PULSED)
	assert_eq(left_pulses.size(), 1, "x = 4000 is inside column 4")


# ---------------------------------------------------------------------------
# Heartroot
# ---------------------------------------------------------------------------

func test_heartroot_charges_420_ticks_then_pierces_every_enemy_ahead_in_its_lane() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3000, "speed": 1},   # id 1, dies
			{"tick": 1, "lane": 2, "kind": "barkback", "x": 3500, "speed": 1},    # id 2, armor ignored
			{"tick": 1, "lane": 2, "kind": "gloam_moth", "x": 4000, "speed": 1},  # id 3, flyer, dies
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 3000, "speed": 1},   # id 4, other lane
		],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "heartroot", "lane": 2, "column": 0})
	sim.tick()
	var heartroot: SimFlora = sim.get_flora_at(2, 0)
	assert_eq(heartroot.charge_timer, 419, "420 set on plant, one charge tick elapsed on the plant tick")
	sim.drain_events()
	sim.advance(418)  # tick 419: charge_timer = 1
	assert_eq(heartroot.charge_timer, 1)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_BEAM_FIRED).size(), 0, "no beam before the charge completes")
	sim.tick()  # tick 420: charge completes and fires immediately
	var events: Array[SimEvent] = sim.drain_events()
	var beams: Array[SimEvent] = _events_of(events, BattleSim.EVENT_BEAM_FIRED)
	assert_eq(beams.size(), 1)
	assert_eq(beams[0].tick, 420)
	assert_eq(beams[0].data["kind"], &"heartroot")
	assert_eq(beams[0].data["lane"], 2)
	assert_eq(beams[0].data["hit_enemy_ids"], [1, 2, 3] as Array[int])
	assert_eq(heartroot.charge_timer, 420, "next charge begins on the fire tick")

	var hits: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits.size(), 3)
	for hit in hits:
		assert_eq(int(hit.data["amount"]), 120)
		assert_eq(int(hit.data["raw_damage"]), 120)
		assert_eq(int(hit.data["armor_absorbed"]), 0, "the beam ignores armor")
		assert_eq(hit.data["source"], &"beam")
	# The beam event precedes every damage event.
	var beam_offset: int = events.find(beams[0])
	var first_hit_offset: int = events.find(hits[0])
	assert_true(beam_offset < first_hit_offset)

	var died: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 2)
	assert_eq([int(died[0].data["enemy_id"]), int(died[1].data["enemy_id"])], [1, 3])
	assert_eq(died[0].data["source"], &"beam")
	var barkback: SimEnemy = sim.find_enemy(2)
	assert_eq(barkback.hp, 100, "220 - 120; armor never reduced the beam")
	var other_lane: SimEnemy = sim.find_enemy(4)
	assert_eq(other_lane.hp, 100, "other lanes are untouched")


func test_heartroot_holds_a_ready_beam_until_an_enemy_enters_its_lane() -> void:
	var sim := BattleSim.new(1, _cfg({
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3500, "speed": 1},   # id 1, behind the Heartroot (col 3, no flora)
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 9000, "speed": 1},   # id 2, ahead but far
			{"tick": 430, "lane": 2, "kind": "gloamling", "x": 6000, "speed": 1}, # id 3, enters the lane later
		],
	}))
	# Heartroot at (2, 4): pos 4500. The enemy at 3500 is behind it and never targeted.
	sim.enqueue_command({"type": "plant_flora", "flora": "heartroot", "lane": 2, "column": 4})
	var first_beam_tick: int = -1
	var first_beam_hits: Array = []
	for _i in 420:
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_BEAM_FIRED and first_beam_tick == -1:
				first_beam_tick = event.tick
				first_beam_hits = event.data["hit_enemy_ids"]
	assert_eq(first_beam_tick, 420, "fired as soon as the charge finished, at the far enemy ahead")
	assert_eq(first_beam_hits, [2] as Array[int], "the enemy behind the Heartroot is not hit")
	assert_eq(sim.get_flora_at(2, 4).charge_timer, 420)

	# Second charge: on tick 430 the newly spawned enemy enters the lane while the
	# beam is still charging (charges started on ticks 421..430), so it fires when
	# the charge finishes on tick 840.
	var second_beam_tick: int = -1
	var second_beam_hits: Array = []
	for _i in 500:
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_BEAM_FIRED:
				second_beam_tick = event.tick
				second_beam_hits = event.data["hit_enemy_ids"]
		if second_beam_tick != -1:
			break
	assert_eq(second_beam_tick, 840)
	assert_eq(second_beam_hits, [3] as Array[int], "the late spawn ahead is hit; the enemy behind still is not")

	# Holding: a Heartroot with no target stays at charge_timer 0 and fires the
	# tick an enemy appears ahead.
	var hold := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 500, "lane": 2, "kind": "gloamling", "x": 6000, "speed": 1}],
	}))
	hold.enqueue_command({"type": "plant_flora", "flora": "heartroot", "lane": 2, "column": 0})
	hold.advance(499)
	assert_eq(hold.get_flora_at(2, 0).charge_timer, 0, "fully charged after 420 ticks, waiting")
	assert_eq(_events_of(hold.drain_events(), BattleSim.EVENT_BEAM_FIRED).size(), 0)
	hold.tick()  # tick 500: spawn happens before the flora phase
	var hold_beams: Array[SimEvent] = _events_of(hold.drain_events(), BattleSim.EVENT_BEAM_FIRED)
	assert_eq(hold_beams.size(), 1)
	assert_eq(hold_beams[0].tick, 500)


func test_heartroot_moonlit_bonus_shortens_charges_from_dusk_onward() -> void:
	# Planted at Dusk (tick 1 is already Dusk): first charge takes 300 ticks.
	var dusk_sim := BattleSim.new(1, _cfg({
		"dusk_tick": 1,
		"spawns": [{"tick": 1, "lane": 2, "kind": "barkback", "x": 3500, "speed": 1, "hp": 1000}],
	}))
	dusk_sim.enqueue_command({"type": "plant_flora", "flora": "heartroot", "lane": 2, "column": 0})
	var fire_ticks: Array[int] = []
	for _i in 300:
		dusk_sim.tick()
		for event in dusk_sim.drain_events():
			if event.type == BattleSim.EVENT_BEAM_FIRED:
				fire_ticks.append(event.tick)
	assert_eq(fire_ticks, [300] as Array[int])
	assert_eq(dusk_sim.get_flora_at(2, 0).charge_timer, 300, "recharge at Dusk is also 300")

	# Planted in Golden Hour with Dusk arriving mid-charge: the running charge
	# keeps its 420-tick duration, the next one takes 300.
	var mid := BattleSim.new(1, _cfg({
		"dusk_tick": 200,
		"spawns": [{"tick": 1, "lane": 2, "kind": "barkback", "x": 3500, "speed": 1, "hp": 1000}],
	}))
	mid.enqueue_command({"type": "plant_flora", "flora": "heartroot", "lane": 2, "column": 0})
	var mid_ticks: Array[int] = []
	for _i in 730:
		mid.tick()
		for event in mid.drain_events():
			if event.type == BattleSim.EVENT_BEAM_FIRED:
				mid_ticks.append(event.tick)
	assert_eq(mid_ticks, [420, 720] as Array[int], "420 first, then 300 more after Dusk")

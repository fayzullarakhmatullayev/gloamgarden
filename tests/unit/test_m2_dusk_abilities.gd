extends "res://tests/framework/test_case.gd"
## M2 Dusk cycle (Golden Hour -> Dusk -> Deep Night) and Heartroot abilities
## (Dawnlance, Raincall): phases, transition events, sky Lumen cadence, Deep
## Night speed rules, ability validation, damage/heal/chill payloads, cooldowns.


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _m2_cfg(extra: Dictionary = {}) -> Dictionary:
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
# Dusk cycle
# ---------------------------------------------------------------------------

func test_dusk_cycle_reports_phases_and_emits_transition_events() -> void:
	var sim := BattleSim.new(1, _m2_cfg({"dusk_tick": 100, "deep_night_tick": 200}))
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_GOLDEN_HOUR)
	assert_eq(sim.get_dusk_phase_name(), "golden_hour")
	assert_false(sim.is_after_dusk())

	sim.advance(99)
	assert_eq(sim.current_tick, 99)
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_GOLDEN_HOUR, "Dusk has not begun yet")
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_DUSK_CHANGED).size(), 0)

	sim.tick()  # tick 100: Dusk begins
	var dusk_events: Array[SimEvent] = sim.drain_events()
	var changed: Array[SimEvent] = _events_of(dusk_events, BattleSim.EVENT_DUSK_CHANGED)
	assert_eq(changed.size(), 1)
	assert_eq(changed[0], dusk_events[0], "the phase change is signalled before commands or anything else in the tick")
	assert_eq(changed[0].tick, 100)
	assert_eq(changed[0].data["phase"], SimConstants.DUSK_DUSK)
	assert_eq(changed[0].data["name"], "dusk")
	assert_eq(int(changed[0].data["tick"]), 100)
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_DUSK)
	assert_eq(sim.get_dusk_phase_name(), "dusk")
	assert_true(sim.is_after_dusk())

	sim.advance(99)  # ticks 101..199
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_DUSK)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_DUSK_CHANGED).size(), 0, "no repeat event while the phase holds")

	sim.tick()  # tick 200: Deep Night begins
	changed = _events_of(sim.drain_events(), BattleSim.EVENT_DUSK_CHANGED)
	assert_eq(changed.size(), 1)
	assert_eq(changed[0].tick, 200)
	assert_eq(changed[0].data["phase"], SimConstants.DUSK_DEEP_NIGHT)
	assert_eq(changed[0].data["name"], "deep_night")
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_DEEP_NIGHT)
	assert_eq(sim.get_dusk_phase_name(), "deep_night")
	assert_true(sim.is_after_dusk())

	sim.advance(50)  # ticks 201..250
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_DEEP_NIGHT)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_DUSK_CHANGED).size(), 0, "Deep Night is the final phase")


func test_dusk_cycle_defaults_and_degenerate_configurations() -> void:
	# No cycle configured: Golden Hour forever, no events.
	var plain := BattleSim.new(1, _m2_cfg())
	plain.advance(500)
	assert_eq(plain.get_dusk_phase(), SimConstants.DUSK_GOLDEN_HOUR)
	assert_false(plain.is_after_dusk())
	assert_eq(_events_of(plain.drain_events(), BattleSim.EVENT_DUSK_CHANGED).size(), 0)

	# Negative dusk_tick is treated as disabled.
	var negative := BattleSim.new(1, _m2_cfg({"dusk_tick": -10, "deep_night_tick": 50}))
	negative.advance(300)
	assert_eq(negative.get_dusk_phase(), SimConstants.DUSK_GOLDEN_HOUR)

	# Dusk without a Deep Night tick: Dusk lasts to the end of the battle.
	var dusk_only := BattleSim.new(1, _m2_cfg({"dusk_tick": 50}))
	dusk_only.advance(300)
	assert_eq(dusk_only.get_dusk_phase(), SimConstants.DUSK_DUSK)
	var changed: Array[SimEvent] = _events_of(dusk_only.drain_events(), BattleSim.EVENT_DUSK_CHANGED)
	assert_eq(changed.size(), 1)
	assert_eq(changed[0].tick, 50)
	assert_eq(changed[0].data["name"], "dusk")

	# deep_night_tick <= dusk_tick disables Deep Night entirely.
	var equal := BattleSim.new(1, _m2_cfg({"dusk_tick": 50, "deep_night_tick": 50}))
	equal.advance(300)
	assert_eq(equal.get_dusk_phase(), SimConstants.DUSK_DUSK, "deep_night_tick == dusk_tick: no Deep Night")
	var earlier := BattleSim.new(1, _m2_cfg({"dusk_tick": 50, "deep_night_tick": 30}))
	earlier.advance(300)
	assert_eq(earlier.get_dusk_phase(), SimConstants.DUSK_DUSK, "deep_night_tick < dusk_tick: no Deep Night")
	assert_eq(_events_of(earlier.drain_events(), BattleSim.EVENT_DUSK_CHANGED).size(), 1, "only the Dusk transition is announced")


func test_sky_lumen_slows_at_dusk_and_deep_night() -> void:
	# first 20, base interval 100. Dusk at tick 100, Deep Night at tick 200.
	# 20 (golden, +100) -> 120 (dusk, +150) -> 270 (deep night, +200) -> 470.
	var sim := BattleSim.new(1, _m2_cfg({
		"lumen_enabled": true,
		"starting_lumen": 0,
		"lumen_first_tick": 20,
		"lumen_interval_ticks": 100,
		"lumen_ttl_ticks": 400,
		"lumen_value": 25,
		"lumen_max_drops": 40,
		"dusk_tick": 100,
		"deep_night_tick": 200,
	}))
	sim.advance(500)
	var drops: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	var ticks: Array[int] = []
	for drop in drops:
		ticks.append(drop.tick)
		assert_eq(drop.data["source"], &"sky")
		assert_eq(int(drop.data["value"]), 25)
	assert_eq(ticks, [20, 120, 270, 470] as Array[int])


# ---------------------------------------------------------------------------
# Deep Night speed rules
# ---------------------------------------------------------------------------

func test_deep_night_speeds_up_non_boss_enemies_only() -> void:
	# Dusk at tick 1, Deep Night at tick 2 (must be strictly greater than Dusk).
	var sim := BattleSim.new(1, _m2_cfg({
		"dusk_tick": 1,
		"deep_night_tick": 2,
		"spawns": [
			{"tick": 1, "lane": 0, "kind": "gloamling", "x": 5000},
			{"tick": 1, "lane": 1, "kind": "gloam_moth", "x": 5000},
			{"tick": 1, "lane": 2, "kind": "rootbound_stag", "x": 9500},
		],
	}))
	sim.tick()  # tick 1: Dusk (no speed bonus yet)
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_DUSK)
	assert_eq(sim.find_enemy(1).pos_x, 4997, "Gloamling speed 3")
	assert_eq(sim.find_enemy(2).pos_x, 4995, "Gloam Moth speed 5")
	assert_eq(sim.find_enemy(3).pos_x, 9499, "Rootbound Stag speed 1")
	sim.tick()  # tick 2: Deep Night (+1 speed for non-bosses)
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_DEEP_NIGHT)
	assert_eq(sim.find_enemy(1).pos_x, 4993, "3 + 1 = 4")
	assert_eq(sim.find_enemy(2).pos_x, 4989, "5 + 1 = 6: flyers are sped up too")
	assert_eq(sim.find_enemy(3).pos_x, 9498, "the mini-boss is exempt from the Deep Night bonus")
	sim.tick()
	assert_eq(sim.find_enemy(1).pos_x, 4989)
	assert_eq(sim.find_enemy(2).pos_x, 4983)
	assert_eq(sim.find_enemy(3).pos_x, 9497)


func test_deep_night_bonus_applies_before_pond_halving_and_chill() -> void:
	# Pond at lane 1, column 5. A speed-3 Gloamling normally crawls at 1/tick in
	# water; at Deep Night it is 3 + 1 = 4, halved -> 2.
	var pond := BattleSim.new(1, _m2_cfg({
		"terrain_rows": [".........", ".....P...", ".........", ".........", "........."],
		"dusk_tick": 1,
		"deep_night_tick": 2,
		"spawns": [{"tick": 1, "lane": 1, "kind": "gloamling", "x": 5500, "speed": 3}],
	}))
	pond.tick()  # tick 1 (Dusk): pond max(3 / 2, 1) = 1
	assert_eq(pond.find_enemy(1).pos_x, 5499)
	pond.tick()  # tick 2 (Deep Night): (3 + 1) / 2 = 2
	assert_eq(pond.find_enemy(1).pos_x, 5497)
	pond.tick()
	assert_eq(pond.find_enemy(1).pos_x, 5495)

	# Chill: a speed-5 Gloamling would move 5 * 2 / 3 = 3; at Deep Night
	# (5 + 1) * 2 / 3 = 4.
	var chilled := BattleSim.new(1, _m2_cfg({
		"dusk_tick": 1,
		"deep_night_tick": 2,
		"spawns": [{"tick": 1, "lane": 1, "kind": "gloamling", "x": 5500, "speed": 5}],
	}))
	chilled.enqueue_command({"type": "plant_flora", "flora": "frostfern", "lane": 1, "column": 4})
	chilled.tick()  # tick 1 (Dusk): chilled on the same tick by the Frostfern pulse
	assert_eq(chilled.find_enemy(1).chill_ticks_left, 224, "moonlit pulse at Dusk: 150 * 3 / 2 = 225 applied, 1 tick burned at the end of the tick")
	assert_eq(chilled.find_enemy(1).pos_x, 5497, "5 * 2 / 3 = 3")
	chilled.tick()  # tick 2 (Deep Night): (5 + 1) * 2 / 3 = 4
	assert_eq(chilled.find_enemy(1).pos_x, 5493)
	chilled.tick()
	assert_eq(chilled.find_enemy(1).pos_x, 5489)


# ---------------------------------------------------------------------------
# Ability plumbing
# ---------------------------------------------------------------------------

func test_ability_queries_and_validation() -> void:
	# A level without abilities (default M1-style config) offers none.
	var plain := BattleSim.new(1, {"starting_lumen": 0, "lumen_enabled": false})
	assert_false(plain.has_ability(&"dawnlance"))
	assert_false(plain.has_ability(&"raincall"))
	assert_eq(plain.get_ability_def(&"dawnlance"), {})
	assert_eq(plain.get_ability_cooldown_remaining(&"dawnlance"), -1)
	plain.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": 0})
	plain.tick()
	var rejected: Array[SimEvent] = _events_of(plain.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["type"], &"use_ability")
	assert_eq(rejected[0].data["reason"], &"unknown_ability")
	assert_eq(rejected[0].data["ability"], &"dawnlance")
	assert_eq(int(rejected[0].data["lane"]), 0)

	# M2 abilities: real definitions, ready from tick 0.
	var sim := BattleSim.new(1, _m2_cfg({"abilities": M2Catalog.abilities()}))
	assert_true(sim.has_ability(&"dawnlance"))
	assert_true(sim.has_ability(&"raincall"))
	assert_false(sim.has_ability(&"sunbeam"))
	assert_false(sim.get_ability_def(&"sunbeam").size() > 0)
	assert_eq(int(sim.get_ability_def(&"dawnlance")["damage"]), 150)
	assert_eq(int(sim.get_ability_def(&"dawnlance")["cooldown_ticks"]), 2700)
	assert_eq(int(sim.get_ability_def(&"raincall")["heal_percent"]), 35)
	assert_eq(int(sim.get_ability_def(&"raincall")["chill_ticks"]), 240)
	assert_eq(sim.get_ability_ready_tick(&"dawnlance"), 0)
	assert_eq(sim.get_ability_cooldown_remaining(&"dawnlance"), 0)
	assert_eq(sim.get_ability_cooldown_remaining(&"sunbeam"), -1)

	# Dawnlance requires a valid lane; rejected casts do not consume the cooldown.
	sim.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": 5})
	sim.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": -1})
	sim.enqueue_command({"type": "use_ability", "ability": "dawnlance"})
	sim.tick()  # tick 1
	var events: Array[SimEvent] = sim.drain_events()
	rejected = _events_of(events, BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 3)
	for event in rejected:
		assert_eq(event.data["reason"], &"invalid_lane")
		assert_eq(event.data["type"], &"use_ability")
		assert_eq(event.data["ability"], &"dawnlance")
	assert_eq(int(rejected[0].data["lane"]), 5)
	assert_eq(int(rejected[1].data["lane"]), -1)
	assert_eq(int(rejected[2].data["lane"]), -1, "a missing lane defaults to -1")
	assert_eq(_events_of(events, BattleSim.EVENT_ABILITY_USED).size(), 0)
	assert_eq(sim.get_ability_ready_tick(&"dawnlance"), 0, "rejected casts leave the ability ready")

	# Raincall needs no lane; an unknown ability is rejected with that name.
	sim.enqueue_command({"type": "use_ability", "ability": "raincall"})
	sim.enqueue_command({"type": "use_ability", "ability": "sunbeam"})
	sim.tick()  # tick 2
	events = sim.drain_events()
	var used: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ABILITY_USED)
	assert_eq(used.size(), 1)
	assert_eq(used[0].data["ability"], &"raincall")
	assert_eq(sim.get_ability_ready_tick(&"raincall"), 2 + 3600)
	rejected = _events_of(events, BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], &"unknown_ability")
	assert_eq(rejected[0].data["ability"], &"sunbeam")


func test_ability_cooldown_blocks_early_reuse_until_the_ready_tick() -> void:
	var sim := BattleSim.new(1, _m2_cfg({
		"abilities": {"raincall": {"cooldown_ticks": 600, "heal_percent": 35, "chill_ticks": 240}},
	}))
	sim.enqueue_command({"type": "use_ability", "ability": "raincall"})
	sim.enqueue_command({"type": "use_ability", "ability": "raincall"})  # same tick: too early
	sim.tick()  # tick 1
	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(_events_of(events, BattleSim.EVENT_ABILITY_USED).size(), 1)
	var rejected: Array[SimEvent] = _events_of(events, BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], &"ability_not_ready")
	assert_eq(rejected[0].data["ability"], &"raincall")
	assert_eq(sim.get_ability_ready_tick(&"raincall"), 601)
	assert_eq(sim.get_ability_cooldown_remaining(&"raincall"), 600)

	sim.advance(598)  # ticks 2..599
	assert_eq(sim.current_tick, 599)
	assert_eq(sim.get_ability_cooldown_remaining(&"raincall"), 2)
	sim.drain_events()

	sim.enqueue_command({"type": "use_ability", "ability": "raincall"})
	sim.tick()  # tick 600: one tick early -> rejected
	events = sim.drain_events()
	assert_eq(sim.current_tick, 600)
	assert_eq(_events_of(events, BattleSim.EVENT_ABILITY_USED).size(), 0)
	rejected = _events_of(events, BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], &"ability_not_ready")
	assert_eq(sim.get_ability_cooldown_remaining(&"raincall"), 1)

	sim.enqueue_command({"type": "use_ability", "ability": "raincall"})
	sim.tick()  # tick 601 == ready tick -> accepted
	events = sim.drain_events()
	assert_eq(_events_of(events, BattleSim.EVENT_ABILITY_USED).size(), 1, "ready tick is 1 + 600 = 601")
	assert_eq(sim.get_ability_ready_tick(&"raincall"), 1201)

	# Exact boundary: waiting until current_tick == ready tick is accepted.
	var boundary := BattleSim.new(1, _m2_cfg({
		"abilities": {"raincall": {"cooldown_ticks": 10, "heal_percent": 35, "chill_ticks": 240}},
	}))
	boundary.enqueue_command({"type": "use_ability", "ability": "raincall"})
	boundary.tick()  # tick 1 -> ready at 11
	boundary.advance(9)  # tick 10: remaining 1
	boundary.drain_events()
	boundary.enqueue_command({"type": "use_ability", "ability": "raincall"})
	boundary.tick()  # tick 11 == ready tick
	events = boundary.drain_events()
	assert_eq(boundary.current_tick, 11)
	assert_eq(_events_of(events, BattleSim.EVENT_ABILITY_USED).size(), 1)
	assert_eq(_events_of(events, BattleSim.EVENT_COMMAND_REJECTED).size(), 0)
	assert_eq(boundary.get_ability_ready_tick(&"raincall"), 21)


# ---------------------------------------------------------------------------
# Dawnlance
# ---------------------------------------------------------------------------

func test_dawnlance_strikes_every_enemy_in_the_lane_and_ignores_armor() -> void:
	var sim := BattleSim.new(1, _m2_cfg({
		"abilities": {"dawnlance": {"cooldown_ticks": 500, "damage": 150, "ignores_armor": true}},
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "gloamling", "x": 6000, "speed": 1},   # id 1
			{"tick": 1, "lane": 2, "kind": "gloam_moth", "x": 3000, "speed": 1},  # id 2 (flying)
			{"tick": 1, "lane": 2, "kind": "barkback", "x": 8000, "speed": 1},    # id 3 (armor 5)
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 6000, "speed": 1},   # id 4 (other lane)
		],
	}))
	sim.tick()  # tick 1: spawns
	sim.drain_events()
	sim.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": 2})
	sim.tick()  # tick 2: the lance lands
	var events: Array[SimEvent] = sim.drain_events()
	var used: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ABILITY_USED)
	assert_eq(used.size(), 1)
	assert_eq(used[0].tick, 2)
	assert_eq(used[0].data["ability"], &"dawnlance")
	assert_eq(int(used[0].data["lane"]), 2)
	assert_eq(used[0].data["hit_enemy_ids"], [1, 2, 3] as Array[int], "ground and flying, in spawn order, lane 2 only")
	assert_eq(int(used[0].data["damage"]), 150)
	assert_eq(int(used[0].data["cooldown_ticks"]), 500)

	var hits: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits.size(), 3)
	var hit_ids: Array[int] = []
	for hit in hits:
		hit_ids.append(int(hit.data["enemy_id"]))
		assert_eq(int(hit.data["amount"]), 150)
		assert_eq(int(hit.data["raw_damage"]), 150)
		assert_eq(int(hit.data["armor_absorbed"]), 0)
		assert_eq(hit.data["source"], &"dawnlance")
	assert_eq(hit_ids, [1, 2, 3] as Array[int])
	assert_true(events.find(used[0]) < events.find(hits[0]), "ability_used is emitted before the damage lands")

	var died: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 2, "Gloamling (100) and Moth (50) fall; the Barkback (220) survives")
	assert_eq([int(died[0].data["enemy_id"]), int(died[1].data["enemy_id"])], [1, 2])
	assert_eq(died[0].data["source"], &"dawnlance")
	assert_eq(died[0].data["kind"], &"gloamling")
	assert_eq(died[1].data["kind"], &"gloam_moth")
	assert_eq(sim.find_enemy(3).hp, 70, "armor 5 did not absorb any of the 150")
	assert_eq(sim.find_enemy(4).hp, 100, "the other lane is untouched")
	assert_eq(sim.get_ability_ready_tick(&"dawnlance"), 502)
	assert_eq(sim.get_ability_cooldown_remaining(&"dawnlance"), 500)


func test_dawnlance_consumes_its_cooldown_even_with_no_targets_and_does_not_weaken_the_stag_early() -> void:
	# Empty lane: still accepted, still sets the cooldown, no hits.
	var empty := BattleSim.new(1, _m2_cfg({
		"abilities": {"dawnlance": {"cooldown_ticks": 500, "damage": 150, "ignores_armor": true}},
	}))
	empty.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": 0})
	empty.tick()
	var events: Array[SimEvent] = empty.drain_events()
	var used: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ABILITY_USED)
	assert_eq(used.size(), 1)
	assert_eq(used[0].data["hit_enemy_ids"], [] as Array[int])
	assert_eq(_events_of(events, BattleSim.EVENT_ENEMY_HIT).size(), 0)
	assert_eq(empty.get_ability_ready_tick(&"dawnlance"), 501)
	assert_eq(_events_of(events, BattleSim.EVENT_COMMAND_REJECTED).size(), 0)

	# Against the Stag while it is walking (not staggered): full 150, no 3/2 weak point.
	var stag_sim := BattleSim.new(1, _m2_cfg({
		"abilities": {"dawnlance": {"cooldown_ticks": 500, "damage": 150, "ignores_armor": true}},
		"spawns": [{"tick": 1, "lane": 3, "kind": "rootbound_stag", "x": 9500}],
	}))
	stag_sim.tick()  # tick 1: spawns
	stag_sim.drain_events()
	stag_sim.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": 3})
	stag_sim.tick()  # tick 2
	events = stag_sim.drain_events()
	var hits: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits.size(), 1)
	assert_eq(int(hits[0].data["amount"]), 150, "armor 8 is ignored, but no weak-point bonus while walking")
	assert_eq(int(hits[0].data["raw_damage"]), 150)
	assert_eq(int(hits[0].data["armor_absorbed"]), 0)
	assert_false(bool(hits[0].data["weak_point"]))
	assert_eq(hits[0].data["source"], &"dawnlance")
	assert_eq(stag_sim.find_enemy(1).hp, 750)
	assert_eq(stag_sim.find_enemy(1).boss_state, SimEnemy.BOSS_WALK)


# ---------------------------------------------------------------------------
# Raincall
# ---------------------------------------------------------------------------

func test_raincall_heals_flora_and_chills_every_non_boss_enemy() -> void:
	# Two Barkbacks (id 1 lane 0, id 2 lane 2; 14 damage, 36-tick cooldown) bite
	# a Bramble Bulwark (400 HP) and a Twinbell (80 HP) at ticks 1, 37 and 73.
	# A Thistle Slinger is unharmed, a Gloam Moth (id 3) flies in lane 3 and the
	# Rootbound Stag (id 4) walks in lane 4. Raincall is cast on tick 74.
	var sim := BattleSim.new(1, _m2_cfg({
		"abilities": {"raincall": {"cooldown_ticks": 600, "heal_percent": 35, "chill_ticks": 240}},
		"spawns": [
			{"tick": 1, "lane": 0, "kind": "barkback", "x": 4740, "speed": 1},    # id 1
			{"tick": 1, "lane": 2, "kind": "barkback", "x": 4740, "speed": 1},    # id 2
			{"tick": 1, "lane": 3, "kind": "gloam_moth", "x": 7000, "speed": 1},  # id 3 (flying)
			{"tick": 1, "lane": 4, "kind": "rootbound_stag", "x": 9500},          # id 4 (boss)
		],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "bramble_bulwark", "lane": 0, "column": 4})
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 1, "column": 0})
	sim.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 2, "column": 4})
	sim.advance(73)
	sim.drain_events()
	var wall: SimFlora = sim.get_flora_at(0, 4)
	var thistle: SimFlora = sim.get_flora_at(1, 0)
	var twinbell: SimFlora = sim.get_flora_at(2, 4)
	assert_eq(wall.hp, 358, "three Barkback bites of 14")
	assert_eq(thistle.hp, 80, "never touched")
	assert_eq(twinbell.hp, 38, "three Barkback bites of 14")

	sim.enqueue_command({"type": "use_ability", "ability": "raincall"})
	sim.tick()  # tick 74
	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(wall.hp, 400, "358 + 140 capped at 400")
	assert_eq(twinbell.hp, 66, "38 + 28 (35% of 80), uncapped")
	assert_eq(thistle.hp, 80)

	var healed: Array[SimEvent] = _events_of(events, BattleSim.EVENT_FLORA_HEALED)
	assert_eq(healed.size(), 2, "only the damaged flora are healed")
	assert_eq(wall.id, 1)
	assert_eq(thistle.id, 2)
	assert_eq(twinbell.id, 3)
	assert_eq(int(healed[0].data["flora_id"]), 1)
	assert_eq(healed[0].data["kind"], &"bramble_bulwark")
	assert_eq(int(healed[0].data["lane"]), 0)
	assert_eq(int(healed[0].data["column"]), 4)
	assert_eq(int(healed[0].data["x"]), 4500)
	assert_eq(int(healed[0].data["amount"]), 42, "the cap limits the effective heal: 358 + 140 = 400")
	assert_eq(int(healed[0].data["hp"]), 400)
	assert_eq(int(healed[1].data["flora_id"]), 3)
	assert_eq(healed[1].data["kind"], &"twinbell")
	assert_eq(int(healed[1].data["amount"]), 28)
	assert_eq(int(healed[1].data["hp"]), 66)

	var used: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ABILITY_USED)
	assert_eq(used.size(), 1)
	assert_eq(used[0].data["ability"], &"raincall")
	assert_eq(used[0].data["healed_flora_ids"], [1, 3] as Array[int])
	assert_eq(used[0].data["chilled_enemy_ids"], [1, 2, 3] as Array[int], "Barkbacks and the Moth; the Stag is immune")
	assert_eq(int(used[0].data["chill_ticks"]), 240)
	assert_eq(int(used[0].data["cooldown_ticks"]), 600)
	assert_true(events.find(healed[1]) < events.find(used[0]), "heal events precede ability_used")

	assert_eq(sim.find_enemy(1).chill_ticks_left, 239, "240 applied, decremented once at the end of the tick")
	assert_eq(sim.find_enemy(2).chill_ticks_left, 239)
	assert_eq(sim.find_enemy(3).chill_ticks_left, 239, "Raincall is the one chill that reaches flyers")
	assert_eq(sim.find_enemy(4).chill_ticks_left, 0, "the mini-boss is immune")
	assert_eq(sim.get_ability_ready_tick(&"raincall"), 74 + 600)

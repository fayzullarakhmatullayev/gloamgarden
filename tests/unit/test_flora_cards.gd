extends "res://tests/framework/test_case.gd"


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _quiet_config(starting_lumen: int = 1000, extra: Dictionary = {}) -> Dictionary:
	var config := {
		"starting_lumen": starting_lumen,
		"lumen_enabled": false,
	}
	config.merge(extra, true)
	return config


func test_starting_lumen_defaults_clamps_and_applies() -> void:
	assert_eq(BattleSim.new(1).lumen, 0)
	assert_eq(BattleSim.new(1, {"starting_lumen": -40}).lumen, 0)
	assert_eq(BattleSim.new(1, {"starting_lumen": 150}).lumen, 150)
	var sim := BattleSim.new(1, {"starting_lumen": 75, "lumen_enabled": false})
	sim.advance(10)
	assert_eq(sim.lumen, 75, "no passive lumen income")


func test_plant_flora_deducts_lumen_starts_recharge_and_creates_flora() -> void:
	var sim := BattleSim.new(1, _quiet_config())
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 3})
	sim.tick()  # tick 1

	assert_eq(sim.current_tick, 1)
	assert_eq(sim.lumen, 900)
	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.flora_planted_count, 1)

	var plant: SimFlora = sim.flora[0]
	assert_eq(plant.id, 1)
	assert_eq(plant.kind, &"thistle_slinger")
	assert_eq(plant.lane, 2)
	assert_eq(plant.column, 3)
	assert_eq(plant.pos_x, 3500)
	assert_eq(plant.hp, 80)
	assert_eq(plant.max_hp, 80)
	assert_true(plant.alive)
	assert_eq(plant.attack_cooldown, 0)
	assert_eq(plant.produce_timer, -1)
	assert_eq(sim.get_flora_at(2, 3), plant)
	assert_eq(sim.get_flora_at(2, 2), null)
	assert_eq(sim.find_flora_by_id(1), plant)
	assert_eq(sim.get_card_ready_tick(&"thistle_slinger"), 301)
	assert_eq(sim.get_card_cooldown_remaining(&"thistle_slinger"), 300)
	assert_eq(sim.get_card_cooldown_remaining(&"lanternbud"), 0, "unused cards stay ready")

	var events: Array[SimEvent] = sim.drain_events()
	var planted: Array[SimEvent] = _events_of(events, BattleSim.EVENT_FLORA_PLANTED)
	assert_eq(planted.size(), 1)
	assert_eq(planted[0].tick, 1)
	assert_eq(int(planted[0].data["flora_id"]), 1)
	assert_eq(planted[0].data["kind"], &"thistle_slinger")
	assert_eq(int(planted[0].data["lane"]), 2)
	assert_eq(int(planted[0].data["column"]), 3)
	assert_eq(int(planted[0].data["x"]), 3500)
	assert_eq(int(planted[0].data["cost"]), 100)
	assert_eq(int(planted[0].data["hp"]), 80)
	assert_eq(int(planted[0].data["max_hp"]), 80)

	var log: Array[Dictionary] = sim.get_command_log()
	assert_eq(log.size(), 1)
	assert_eq(int(log[0]["tick"]), 1)
	assert_eq(log[0]["command"]["flora"], "thistle_slinger")


func test_producer_starts_with_first_produce_timer() -> void:
	var sim := BattleSim.new(1, _quiet_config())
	sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 0, "column": 0})
	sim.tick()  # command phase plants with timer 480, flora phase ticks it to 479
	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.flora[0].produce_timer, 479, "producer timer ticks down in the same tick it is planted")
	assert_eq(sim.lumen, 950)


func test_rejection_unknown_flora_and_not_in_loadout() -> void:
	var sim := BattleSim.new(1, _quiet_config(1000, {"loadout": ["thistle_slinger"]}))

	sim.enqueue_command({"type": "plant_flora", "flora": "daisy", "lane": 0, "column": 0})
	sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 0, "column": 0})
	sim.tick()

	assert_eq(sim.flora.size(), 0)
	assert_eq(sim.lumen, 1000)
	assert_eq(sim.flora_planted_count, 0)
	assert_eq(sim.get_plant_rejection(&"daisy", 0, 0), &"unknown_flora")
	assert_eq(sim.get_plant_rejection(&"lanternbud", 0, 0), &"not_in_loadout")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 0, 0), &"")

	var rejected: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 2)
	assert_eq(rejected[0].tick, 1)
	assert_eq(rejected[0].data["type"], &"plant_flora")
	assert_eq(rejected[0].data["reason"], "unknown_flora")
	assert_eq(rejected[0].data["flora"], &"daisy")
	assert_eq(rejected[1].data["reason"], "not_in_loadout")
	assert_eq(rejected[1].data["flora"], &"lanternbud")
	assert_eq(int(rejected[1].data["lane"]), 0)
	assert_eq(int(rejected[1].data["column"]), 0)


func test_rejection_out_of_bounds_and_not_plantable() -> void:
	var sim := BattleSim.new(1, _quiet_config())
	sim.grid.set_terrain(1, 1, SimGrid.Terrain.POND)
	sim.grid.set_terrain(4, 8, SimGrid.Terrain.STONE)

	assert_eq(sim.get_plant_rejection(&"thistle_slinger", -1, 0), &"out_of_bounds")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 5, 0), &"out_of_bounds")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 0, -1), &"out_of_bounds")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 0, 9), &"out_of_bounds")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 1, 1), &"not_plantable")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 4, 8), &"not_plantable")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 4, 0), &"")

	var attempts := [
		{"type": "plant_flora", "flora": "thistle_slinger", "lane": 5, "column": 0},
		{"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 9},
		{"type": "plant_flora", "flora": "thistle_slinger", "lane": 1, "column": 1},
	]
	for command in attempts:
		sim.enqueue_command(command)
	sim.tick()

	assert_eq(sim.flora.size(), 0)
	assert_eq(sim.lumen, 1000)
	var rejected: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 3)
	assert_eq(rejected[0].data["reason"], "out_of_bounds")
	assert_eq(rejected[1].data["reason"], "out_of_bounds")
	assert_eq(rejected[2].data["reason"], "not_plantable")
	assert_eq(rejected[2].data["flora"], &"thistle_slinger")


func test_rejection_cell_occupied_and_card_recharging() -> void:
	var sim := BattleSim.new(1, _quiet_config())
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	sim.tick()  # tick 1
	sim.drain_events()

	assert_eq(sim.get_plant_rejection(&"lanternbud", 0, 0), &"cell_occupied", "occupancy beats other checks")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 0, 0), &"cell_occupied")
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 0, 1), &"card_recharging")

	# Cell occupied: a ready card is rejected without spending anything.
	sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 0, "column": 0})
	sim.tick()  # tick 2
	# Card recharging: same card on an empty cell is rejected.
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 1})
	sim.tick()  # tick 3

	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.flora_planted_count, 1)
	assert_eq(sim.lumen, 900)
	assert_eq(sim.get_card_ready_tick(&"thistle_slinger"), 301)
	assert_eq(sim.get_card_ready_tick(&"lanternbud"), 0)
	var rejected: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 2)
	assert_eq(rejected[0].data["reason"], "cell_occupied")
	assert_eq(rejected[0].tick, 2)
	assert_eq(rejected[1].data["reason"], "card_recharging")
	assert_eq(rejected[1].tick, 3)


func test_rejection_not_enough_lumen() -> void:
	var sim := BattleSim.new(1, _quiet_config(50))
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 0, 0), &"not_enough_lumen")
	assert_eq(sim.get_plant_rejection(&"bramble_bulwark", 0, 0), &"", "exact cost is enough")

	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 0, "column": 0})
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 1})
	sim.tick()

	assert_eq(sim.flora.size(), 0)
	assert_eq(sim.lumen, 50)
	assert_eq(sim.get_card_cooldown_remaining(&"cinderbloom"), 0, "rejected card stays ready")
	var rejected: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 2)
	assert_eq(rejected[0].data["reason"], "not_enough_lumen")
	assert_eq(rejected[1].data["reason"], "not_enough_lumen")


func test_card_becomes_ready_exactly_at_ready_tick() -> void:
	var sim := BattleSim.new(1, _quiet_config())
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	sim.tick()  # tick 1 → ready at tick 301
	assert_eq(sim.get_card_ready_tick(&"thistle_slinger"), 301)
	sim.drain_events()

	sim.advance(298)  # tick 299
	assert_eq(sim.current_tick, 299)
	assert_eq(sim.get_card_cooldown_remaining(&"thistle_slinger"), 2)

	# A command queued at tick 299 executes at tick 300 and is rejected.
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 1})
	sim.tick()  # tick 300
	assert_eq(sim.current_tick, 300)
	assert_eq(sim.get_card_cooldown_remaining(&"thistle_slinger"), 1)
	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.lumen, 900)
	var rejected: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].tick, 300)
	assert_eq(rejected[0].data["reason"], "card_recharging")

	# Queued at tick 300, executed at tick 301: the card is ready.
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 1})
	sim.tick()  # tick 301
	assert_eq(sim.current_tick, 301)
	assert_eq(sim.flora.size(), 2)
	assert_eq(sim.lumen, 800)
	assert_eq(sim.get_card_ready_tick(&"thistle_slinger"), 601)
	assert_eq(sim.get_card_cooldown_remaining(&"thistle_slinger"), 300)
	assert_eq(sim.get_flora_at(0, 1).id, 2)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_FLORA_PLANTED).size(), 1)

	# Commands queued while the battle runs execute in FIFO order on the same tick.
	sim.advance(300)  # tick 601, card ready again
	sim.drain_events()
	var before: int = sim.lumen
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 2})
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 3})
	sim.tick()  # tick 602: first succeeds, second hits cell-ready? no: recharge → rejected
	assert_eq(sim.current_tick, 602)
	assert_eq(sim.lumen, before - 100)
	assert_eq(sim.flora.size(), 3)
	assert_eq(sim.get_flora_at(0, 2).id, 3)
	assert_eq(sim.get_flora_at(0, 3), null)
	assert_eq(sim.get_card_ready_tick(&"thistle_slinger"), 902)
	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(_events_of(events, BattleSim.EVENT_FLORA_PLANTED).size(), 1)
	var rejected2: Array[SimEvent] = _events_of(events, BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected2.size(), 1)
	assert_eq(rejected2[0].data["reason"], "card_recharging")
	var log: Array[Dictionary] = sim.get_command_log()
	assert_eq(int(log[log.size() - 2]["tick"]), 602)
	assert_eq(int(log[log.size() - 1]["tick"]), 602)


func test_shovel_removes_flora_without_refund_or_card_reset() -> void:
	var sim := BattleSim.new(1, _quiet_config())
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 2})
	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 4, "column": 4})
	sim.tick()  # tick 1: lumen 1000 - 100 - 150 = 750
	sim.drain_events()
	var thistle: SimFlora = sim.get_flora_at(2, 2)
	var cinder: SimFlora = sim.get_flora_at(4, 4)
	assert_ne(thistle, null)
	assert_ne(cinder, null)

	sim.enqueue_command({"type": "shovel", "lane": 2, "column": 2})
	sim.tick()  # tick 2

	assert_eq(sim.lumen, 750, "shovel gives no refund")
	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.get_flora_at(2, 2), null)
	assert_eq(sim.get_flora_at(4, 4), cinder, "other flora are untouched")
	assert_eq(sim.find_flora_by_id(thistle.id), null)
	assert_eq(sim.flora_lost_count, 1)
	assert_eq(sim.get_card_ready_tick(&"thistle_slinger"), 301, "shovel does not reset the card")
	assert_eq(sim.get_card_ready_tick(&"cinderbloom"), 721, "other cards are unaffected")

	var events: Array[SimEvent] = sim.drain_events()
	var removed: Array[SimEvent] = _events_of(events, BattleSim.EVENT_FLORA_REMOVED)
	assert_eq(removed.size(), 1)
	assert_eq(removed[0].tick, 2)
	assert_eq(int(removed[0].data["flora_id"]), thistle.id)
	assert_eq(removed[0].data["kind"], &"thistle_slinger")
	assert_eq(int(removed[0].data["lane"]), 2)
	assert_eq(int(removed[0].data["column"]), 2)
	assert_eq(int(removed[0].data["x"]), 2500)
	assert_eq(removed[0].data["reason"], "shovel")
	assert_eq(_events_of(events, BattleSim.EVENT_FLORA_DIED).size(), 0, "shoveling is not a death")

	# The thistle card is still recharging, but the never-used Lanternbud card
	# can immediately replant the emptied cell.
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 2, 2), &"card_recharging")
	assert_eq(sim.get_plant_rejection(&"lanternbud", 2, 2), &"")
	sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 2, "column": 2})
	sim.tick()  # tick 3
	assert_eq(sim.lumen, 700)
	assert_eq(sim.flora.size(), 2)
	assert_eq(sim.get_flora_at(2, 2).kind, &"lanternbud")
	assert_eq(sim.get_flora_at(2, 2).id, 3, "flora ids keep increasing after a shovel")
	assert_eq(sim.get_card_ready_tick(&"lanternbud"), 453)


func test_shovel_on_empty_or_invalid_cell_is_rejected() -> void:
	var sim := BattleSim.new(1, _quiet_config())
	sim.enqueue_command({"type": "shovel", "lane": 1, "column": 1})
	sim.enqueue_command({"type": "shovel", "lane": -1, "column": 0})
	sim.enqueue_command({"type": "shovel", "lane": 0, "column": 99})
	sim.tick()

	assert_eq(sim.flora_lost_count, 0)
	var rejected: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 3)
	for event in rejected:
		assert_eq(event.data["type"], &"shovel")
		assert_eq(event.data["reason"], "no_flora")
	assert_eq(int(rejected[0].data["lane"]), 1)
	assert_eq(int(rejected[0].data["column"]), 1)
	assert_eq(int(rejected[1].data["lane"]), -1)
	assert_eq(int(rejected[2].data["column"]), 99)

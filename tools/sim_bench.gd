extends SceneTree
## Headless simulation tick benchmark (M0 performance budget check).
##
## Usage:
##   godot --headless --path . --script res://tools/sim_bench.gd
##
## Budget from docs/PLAN.md section 4.4: simulation tick p99 <= 1 ms.
## The scenario keeps 80 enemies marching while Lumen drops spawn and a bot
## collects them, measuring only BattleSim.tick() (event draining excluded).

const TICKS: int = 5000
const ENEMY_COUNT: int = 80
const ENEMY_SPEED: int = 1
const ENEMY_START_X: int = 9000
const P99_BUDGET_USEC: float = 1000.0


func _init() -> void:
	var spawns: Array = []
	for i in ENEMY_COUNT:
		spawns.append({
			"tick": 1 + i,
			"lane": i % 5,
			"kind": "bench_enemy",
			"x": ENEMY_START_X,
			"speed": ENEMY_SPEED,
			"hp": 1000,
		})

	var sim := BattleSim.new(1337, {
		"spawns": spawns,
		"lumen_enabled": true,
		"lumen_first_tick": 30,
		"lumen_interval_ticks": 30,
		"lumen_ttl_ticks": 900,
		"lumen_max_drops": 64,
	})

	var samples: Array[float] = []
	var event_count: int = 0

	for t in range(1, TICKS + 1):
		if t % 60 == 0:
			for drop in sim.lumen_drops:
				sim.enqueue_command({"type": "collect_lumen", "drop_id": drop.id})

		var start_usec: int = Time.get_ticks_usec()
		sim.tick()
		var elapsed_usec: int = Time.get_ticks_usec() - start_usec

		# Drain outside the measured window so the queue does not grow forever.
		event_count += sim.drain_events().size()
		samples.append(float(elapsed_usec))

	samples.sort()
	var count: int = samples.size()
	var total: float = 0.0
	for value in samples:
		total += value
	var average: float = total / float(count)
	var p50: float = samples[_percentile_index(count, 0.50)]
	var p95: float = samples[_percentile_index(count, 0.95)]
	var p99: float = samples[_percentile_index(count, 0.99)]
	var worst: float = samples[count - 1]
	var passed: bool = p99 <= P99_BUDGET_USEC

	print("=== Gloamgarden sim tick benchmark ===")
	print("scenario: %d ticks, %d enemies marching, Lumen active, bot collects every 60 ticks" % [TICKS, ENEMY_COUNT])
	print("final state: tick=%d alive=%d spawned=%d lost=%s lumen_collected=%d events=%d" % [
		sim.current_tick, sim.enemies.size(), sim.enemies_spawned, str(sim.is_lost), sim.lumen_collected_total, event_count,
	])
	print("tick time (microseconds): avg=%.2f  p50=%.2f  p95=%.2f  p99=%.2f  max=%.2f" % [average, p50, p95, p99, worst])
	print("state hash: %s" % sim.get_state_hash())
	print("budget: p99 <= %.0f us -> %s" % [P99_BUDGET_USEC, "PASS" if passed else "FAIL"])
	quit(0 if passed else 1)


func _percentile_index(count: int, fraction: float) -> int:
	return clampi(int(ceil(float(count) * fraction)) - 1, 0, count - 1)

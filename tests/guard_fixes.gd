extends SceneTree
## Mechanical regression guards for bugs fixed in 4.2.0.
const Battle := preload("res://sim/battle.gd")
const BattleQueue := preload("res://game/battle_queue.gd")
const Army := preload("res://roles/army.gd")
const Lens := preload("res://game/lens.gd")
const Vault := preload("res://game/vault.gd")
const Scenario := preload("res://game/scenarios.gd")

var failures := 0

func check(ok: bool, label: String) -> void:
	if ok:
		return
	failures += 1
	print("FAIL guard_fixes: ", label)

func _flat(_x: float, _z: float) -> float:
	return 0.0

func _initialize() -> void:
	# 1. Army session_id prevents BattleQueue ring-slot swaps from wiping gait states.
	var army := Army.new()
	root.add_child(army)
	var roster := [
		Scenario.entry(0, 0, Vector2(-6.0, 0.0)),
		Scenario.entry(1, 0, Vector2(6.0, 0.0)),
	]
	var sim_a := Battle.new()
	sim_a.setup(roster, 0, 101)
	var slot_a := Battle.new()
	var slot_b := Battle.new()
	BattleQueue.copy_visible(sim_a, slot_a)
	BattleQueue.copy_visible(sim_a, slot_b)
	check(slot_a.units[0].get_instance_id() != slot_b.units[0].get_instance_id(), "distinct ring slots")
	army.sync(slot_a.units, 0.0, _flat, 0.0, true, 1, 0)
	var phase0 := army.states[0].y
	sim_a.step()
	BattleQueue.copy_visible(sim_a, slot_b)
	army.sync(slot_b.units, sim_a.time, _flat, 0.0, true, 1, 0)
	check(army.states.size() == 2 and army.states[0].y != phase0, "session_id preserves gait across slot swap")
	var phase_before_reset := army.states[0].y
	army.sync(slot_a.units, 0.0, _flat, 0.0, true, 2, 0)
	check(army.states[0].y == phase0 and army.states[0].y != phase_before_reset, "new session_id resets gait")
	army.queue_free()

	# 2. Lens.reset() clears director search timer and sample tick.
	var lens := Lens.new()
	lens.next_search = 99.5
	lens.last_sample = 420
	lens.reset(false)
	check(lens.next_search == 0.0 and lens.last_sample == -10, "lens reset clears search state")
	lens.free()

	# 3. Vault.read("voyage") normalizes JSON floats back to ints.
	var vault := Vault.new()
	vault.root = "user://guard_fixes_%d_" % OS.get_process_id()
	check(vault.store("voyage", {"seed": 12345, "picks": [1, 4], "losses": 2, "streak": 1}), "vault store voyage")
	var loaded := vault.read("voyage")
	check(typeof(loaded.get("seed")) == TYPE_INT and typeof(loaded.get("losses")) == TYPE_INT and typeof(loaded.get("streak")) == TYPE_INT, "vault voyage ints")
	check(loaded.get("picks", []).size() == 2 and typeof(loaded.picks[0]) == TYPE_INT and typeof(loaded.picks[1]) == TYPE_INT, "vault voyage picks ints")

	# 4. motion.gdshaderinc must not shadow outer vec2 anchor with a local float anchor.
	var f := FileAccess.open("res://roles/motion.gdshaderinc", FileAccess.READ)
	check(f != null, "read motion.gdshaderinc")
	if f:
		var src := f.get_as_text()
		f.close()
		check(src.find("float anchor") == -1, "no float anchor shadowing in motion.gdshaderinc")

	# 5. Zero-distance ranged unit firing does not produce NaN velocity or direction.
	var edge := Battle.new()
	edge.setup([
		Scenario.entry(0, 2, Vector2(-3.0, 0.0)),
		Scenario.entry(1, 0, Vector2(3.0, 0.0)),
	], 0, 77)
	edge.units[0].pos = Vector2(0.0, 0.0)
	edge.units[1].pos = Vector2(0.0, 0.0)
	edge.units[0].cooldown = 0.0
	for _t in 10:
		edge.step()
	var all_finite := true
	for u in edge.units:
		all_finite = all_finite and u.pos.is_finite() and u.dir.is_finite() and u.vel.is_finite()
	for s in edge.shots:
		all_finite = all_finite and s.pos.is_finite() and s.dir.is_finite() and is_finite(s.vy)
	check(all_finite, "zero-distance shot stays finite")

	# 6. All three Plans.PROBLEMS order puzzles reverse outcome under their solution order.
	var puzzle_cases := [
		[0, 0, [1, 0]],
		[8, 1, [0, 3]],
		[12, 0, [1, 0]],
	]
	for pc in puzzle_cases:
		var cid: int = pc[0]
		var leader: int = pc[1]
		var sol: Array = pc[2]
		var layout := Scenario.make(cid)
		var base_sim := Battle.new()
		base_sim.setup(layout, Scenario.MAP_IDS[cid], 7412 + cid * 317, 0, [0, 0])
		while base_sim.winner < 0 and base_sim.tick < 4600:
			base_sim.step()
		var sol_sim := Battle.new()
		sol_sim.setup(layout, Scenario.MAP_IDS[cid], 7412 + cid * 317, 0, sol)
		while sol_sim.winner < 0 and sol_sim.tick < 4600:
			sol_sim.step()
		check(base_sim.winner != leader and sol_sim.winner == leader, "puzzle %d reversal (%d -> %d)" % [cid, base_sim.winner, sol_sim.winner])

	print("GUARD_FIXES failures=", failures)
	quit(1 if failures else 0)

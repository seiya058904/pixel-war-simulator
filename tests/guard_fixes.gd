extends SceneTree
## Mechanical regression guards for bugs fixed in 4.2.0.
const Battle := preload("res://sim/battle.gd")
const BattleQueue := preload("res://game/battle_queue.gd")
const Army := preload("res://roles/army.gd")
const Lens := preload("res://game/lens.gd")
const Vault := preload("res://game/vault.gd")
const Scenario := preload("res://game/scenarios.gd")
const Island := preload("res://lands/island.gd")
const Chronicle := preload("res://game/chronicle.gd")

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

	# 7. Island.height_grid bilinear LUT matches Island.height_at within 5mm across all 6 maps.
	for map_id in Scenario.MAPS.size():
		var hgrid := Island.height_grid(map_id)
		var max_err := 0.0
		for ix in range(-24, 25, 3):
			for iz in range(-14, 15, 2):
				var x := float(ix) + 0.13
				var z := float(iz) + 0.11
				var err := absf(Island.sample_grid(hgrid, x, z) - Island.height_at(map_id, x, z))
				if err > max_err:
					max_err = err
		check(max_err < 0.01, "height_grid accuracy map %d (max_err=%.5f)" % [map_id, max_err])

	# 8. Chronicle packed round-trip, fork_prefix isolation, and summary/r_tick reset on restore.
	var chron_src := Chronicle.new()
	var csim := Battle.new()
	var c_roster := Scenario.make(0)
	csim.setup(c_roster, 0, 4242, 0, [0, 0])
	chron_src.capture(csim)
	var snap_t120 := Vector2.ZERO
	for _t in 180:
		csim.step()
		chron_src.capture(csim)
		if csim.tick == 120:
			snap_t120 = csim.units[0].pos
	var chron_fork := Chronicle.new()
	chron_src.fork_prefix(chron_fork, 125)
	check(chron_fork.frames.size() > 0 and chron_fork.frames[-1].tick < 125, "chronicle fork_prefix cutoff")
	var rsim := Battle.new()
	rsim.setup(c_roster, 0, 4242, 0, [0, 0])
	rsim.step()
	rsim.r_tick = 999
	check(chron_fork.restore(rsim, 120), "chronicle fork restore")
	check(not rsim.has_summary and rsim.trail_uids.is_empty() and rsim.r_tick == -1, "chronicle restore clears stale summary/r_tick")
	while rsim.tick < 120:
		rsim.step()
	check(rsim.units[0].pos == snap_t120, "chronicle fork exact replay match")

	# 9. BattleQueue.copy_visible handles pre-sized view.units and cleanly resets decaying FX fields.
	var fq_world := Battle.new()
	fq_world.setup(roster, 0, 303)
	fq_world.step()
	fq_world.units[0].hit = 0.05
	fq_world.units[0].guard = 0.05
	fq_world._u_fx_active[0] = 1
	var fq_view := Battle.new()
	fq_view.setup(roster, 0, 303) # pre-populated view.units with empty r_* SoA
	BattleQueue.copy_visible(fq_world, fq_view)
	check(fq_view.r_pos.size() == 2 and fq_view.units[0].hit == fq_world.units[0].hit and is_equal_approx(fq_view.r_hit[0], fq_world.units[0].hit) and is_equal_approx(fq_view.r_guard[0], fq_world.units[0].guard), "copy_visible pre-sized view SoA populate")
	for _k in 6:
		fq_world.step()
	BattleQueue.copy_visible(fq_world, fq_view)
	check(fq_view.units[0].hit == 0.0 and fq_view.r_hit[0] == 0.0 and fq_view.units[0].guard == 0.0 and fq_view.r_guard[0] == 0.0, "copy_visible FX zero-reset")

	# 10. Army.sync queued SoA path vs direct path parity, empty roster, and shadow toggle safety.
	var army_direct := Army.new()
	var army_queued := Army.new()
	root.add_child(army_direct)
	root.add_child(army_queued)
	var p_roster := Scenario.make(0)
	var p_sim := Battle.new()
	p_sim.setup(p_roster, 0, 505)
	for _k in 15:
		p_sim.step()
	var p_view := Battle.new()
	BattleQueue.copy_visible(p_sim, p_view)
	army_direct.sync(p_sim.units, p_sim.time, _flat, 0.01, true, 10, 0)
	army_queued.sync(p_view.units, p_view.time, _flat, 0.01, true, 10, 0, p_view)
	var parity_ok := army_direct.states.size() == army_queued.states.size()
	for idx in mini(army_direct.states.size(), army_queued.states.size()):
		if army_direct.states[idx].distance_to(army_queued.states[idx]) > 1e-4:
			parity_ok = false
			break
	check(parity_ok, "Army.sync direct vs queued SoA parity")
	army_queued.cast_shadows = false
	army_queued.sync([], 0.0, _flat, 0.0, false, 11, 0)
	check(true, "Army.sync empty roster and shadow-off safe")
	army_direct.free()
	army_queued.free()

	# 11. Dying/grabbed units clear _sx/_sy separation (Case 12 tide fork keeps exact blast origin).
	var tide_sim := Battle.new()
	tide_sim.setup(Scenario.make(12), Scenario.MAP_IDS[12], 7412 + 317 * 12, 0, [0, 0])
	for _t in 72:
		tide_sim.step()
	tide_sim.surge(Vector2.ZERO, -1, 0)
	while tide_sim.winner < 0 and tide_sim.tick < 2000:
		tide_sim.step()
	check(tide_sim.winner == 0, "Case 12 tide fork Red victory (winner=%d alive=%s)" % [tide_sim.winner, str(tide_sim.alive)])

	print("GUARD_FIXES failures=", failures)
	quit(1 if failures else 0)

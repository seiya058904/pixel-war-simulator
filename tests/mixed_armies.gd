extends "res://tests/field_stability.gd"
## Dense legal formations. Exercise every class on each side, on each map.
const LIGHT := [0, 1, 2, 4, 6, 8, 10, 12, 13, 15]
const HEAVY := [[7], [14], [3, 9], [5, 11]]

func deployment(map_id: int) -> Array:
	var out := []
	for team in 2:
		var kinds := {}
		var edge := S.CENTER_GAP
		for column in 20:
			var pool: Array = HEAVY[column - 4] if column >= 4 and column < 8 else LIGHT
			var radius := 0.0
			for k in pool:
				radius = maxf(radius, Battle.RADIUS[k])
			var pitch := radius * 2.0 + 0.005
			var count := floori(28.0 / pitch)
			for row in count:
				if out.size() == (team + 1) * 500:
					break
				var kind: int = pool[(row + column + team) % pool.size()]
				var p := Vector2((edge + radius) * (team * 2 - 1), (row - (count - 1) * .5) * pitch).snapped(Vector2(.01, .01))
				var clear := true
				for rock in Battle.rocks(map_id):
					if p.distance_to(rock) < Battle.ROCK_RADIUS + Battle.RADIUS[kind]:
						clear = false
				if clear:
					out.append(S.entry(team, kind, p, (row + column) % 5))
					kinds[kind] = true
			edge += pitch
		verify(kinds.size() == 16 and out.size() == (team + 1) * 500, "class coverage and capacity")
	for i in out.size():
		var u: Dictionary = out[i]
		var p := Vector2(u.x, u.z)
		var valid: bool = absf(p.x) >= S.CENTER_GAP and absf(p.x) <= 24 - Battle.RADIUS[u.kind] and absf(p.y) <= 14 - Battle.RADIUS[u.kind]
		for j in i:
			var other: Dictionary = out[j]
			if p.distance_to(Vector2(other.x, other.z)) + .00001 < Battle.RADIUS[u.kind] + Battle.RADIUS[other.kind]:
				valid = false
				break
		verify(valid, "formation bounds and spacing")
	return out

func _initialize() -> void:
	for arena in 6:
		test_name = S.MAPS[arena]
		var layout := deployment(arena)
		if failures:
			print("invalid formation ", arena, " ", layout.size(), " failures ", failures)
			quit(1)
			return
		run_case(layout, arena, 41000 + arena, S.MAPS[arena], [0, 1, 2, 4, 8, 15][arena], [arena % 4, (arena + 2) % 4])
		print(test_name, " ticks ", b.tick, " winner ", b.winner, " survivors ", b.alive, " failures ", failures)
	print("checks ", checks, " failures ", failures, " max lift ", max_lift, " events ", event_totals)
	quit(int(failures > 0))

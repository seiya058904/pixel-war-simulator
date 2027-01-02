extends RefCounted
## Army-wide decisions are surveyed five times a second. Each plan reads the
## same pre-movement positions. Only numbers and vectors go into saved frames.
## Depth is measured in the team's direction of advance, so both teams use
## exactly the same triggers and can react to a change on either shore.

const PINCER := 1
const FEINT := 2
const RESERVE := 3
const REAR := 2
const BAIT := 3
const PERIOD := 6

static func deploy(units: Array, team: int, plan: int) -> Dictionary:
	var forward := 1.0 - 2.0 * team
	var army := []
	var home := Vector2.ZERO
	for u in units:
		if u.team == team:
			army.append(u)
			home += u.pos
	var n := army.size()
	if n == 0:
		return {}
	home /= n
	# The stable ID breaks ties in drawn files and in perfectly stacked tests.
	if plan == PINCER:
		army.sort_custom(func(a, b): return a.uid < b.uid if a.pos.y == b.pos.y else a.pos.y < b.pos.y)
		var size := maxi(1, roundi(n * 0.26))
		for i in size:
			army[i].squad = -1
			if n > 1:
				army[n - 1 - i].squad = 1
	else:
		army.sort_custom(func(a, b): return a.uid < b.uid if a.pos.x == b.pos.x else a.pos.x * forward > b.pos.x * forward)
		if plan == FEINT:
			for i in maxi(1, roundi(n * 0.38)):
				army[i].squad = BAIT
		elif n > 1:
			for i in maxi(1, roundi(n * 0.28)):
				army[n - 1 - i].squad = REAR
	return {"home":home, "initial":n, "since":0, "goals":[Vector2.ZERO, Vector2.ZERO],
		"line":clampf(home.x * forward + 3.5, -15.0, -4.2), "lane":1}

static func _lane(z: float) -> int:
	return 0 if z < -3.8 else (2 if z > 3.8 else 1)

## Returns the focus of the next phase, or INF to continue the current one.
## Time limits let the formation abandon an unsuccessful manoeuvre, for
## example when neither army takes the bait or a wing is pinned behind rocks.
static func survey(units: Array, team: int, plan: int, phase: int, state: Dictionary, tick: int) -> Vector2:
	var forward := 1.0 - 2.0 * team
	var elapsed := tick - int(state.since)
	var friendly := 0
	var leading := -INF
	var enemy_front := INF
	var centre := Vector2.ZERO
	var opposition := 0
	var a0 := 0.0; var a1 := 0.0; var a2 := 0.0
	var t0 := 0.0; var t1 := 0.0; var t2 := 0.0
	var p0 := Vector2.ZERO; var p1 := Vector2.ZERO; var p2 := Vector2.ZERO
	var r0 := Vector2.ZERO; var r1 := Vector2.ZERO
	var w0 := 0.0; var w1 := 0.0
	var active := 0
	var ready := 0
	var point := Vector2.ZERO
	var is_pincer := plan == PINCER
	var is_feint := plan == FEINT
	var is_reserve := plan == RESERVE
	var goals: Array = state.goals
	var g0: Vector2 = goals[0]
	var g1: Vector2 = goals[1]
	var line_limit: float = float(state.line) + 0.7
	for u in units:
		var pos: Vector2 = u.pos
		var depth := pos.x * forward
		if u.team != team:
			opposition += 1
			centre += pos
			if depth < enemy_front:
				enemy_front = depth
			if is_pincer:
				# Seek the back rank on the relevant shore. A lone enemy
				# battery attracts both wings if the opposite side is empty.
				var priority := (4.0 if u.reach > 5.0 else 1.0) * clampf(1.0 + 0.07 * depth, 0.25, 2.5)
				if pos.y >= 0.0:
					r1 += pos * priority
					w1 += priority
				else:
					r0 += pos * priority
					w0 += priority
			else:
				var strength := float(u.hp) * clampf(1.0 - 0.07 * depth, 0.25, 2.5)
				var py := pos.y
				if py < -3.8:
					t0 += strength
					p0 += pos * strength
				elif py > 3.8:
					t2 += strength
					p2 += pos * strength
				else:
					t1 += strength
					p1 += pos * strength
			continue
		friendly += 1
		var sq: int = u.squad
		if sq != REAR:
			if depth > leading:
				leading = depth
			if is_reserve:
				var py := pos.y
				if py < -3.8: a0 += float(u.hp)
				elif py > 3.8: a2 += float(u.hp)
				else: a1 += float(u.hp)
		if is_pincer and sq != 0:
			active += 1
			if phase == 1 and depth > -1.2 and pos.y * sq >= 4.6:
				ready += 1
			elif phase == 2 and pos.distance_squared_to(g1 if sq > 0 else g0) < 13.0:
				ready += 1
		elif is_feint and sq == BAIT:
			active += 1
			point += pos
			if depth <= line_limit:
				ready += 1
		elif is_reserve and sq == REAR:
			active += 1
			point += pos
			if phase == 2 and pos.distance_squared_to(g0) < 14.0:
				ready += 1
	if opposition == 0 or friendly == 0:
		return Vector2.INF
	centre /= opposition
	# If a whole wing group, vanguard or reserve was eliminated before the
	# signal, regroup survivors directly. Do not report a fictitious charge.
	if active == 0:
		state.regroup = true
		return centre
	point /= active
	var gap := enemy_front - leading
	var losses := friendly < int(state.initial)
	var reach := [r0, r1]
	var weight := Vector2(w0, w1)
	var allies := Vector3(a0, a1, a2)
	var threat := Vector3(t0, t1, t2)
	var pressure := [p0, p1, p2]
	if plan == PINCER:
		for side in 2:
			var rear: Vector2 = reach[side] / weight[side] if weight[side] > 0.0 else centre
			if phase == 0 or (phase == 1 and ready * 3 < active and elapsed < 216 and not (losses and gap < 2.5)):
				var shore := (2.0 * side - 1.0) * clampf(absf(rear.y) + 6.0, 8.2, 11.8)
				state.goals[side] = Vector2(forward * clampf(enemy_front + 4.8, 1.6, 8.0), shore)
			else:
				state.goals[side] = rear
		if phase == 0:
			return Vector2.ZERO
		if phase == 1 and (ready * 3 >= active or elapsed >= 216 or (losses and gap < 2.5)):
			return (state.goals[0] + state.goals[1]) * 0.5
		if phase == 2 and (ready * 2 >= active or friendly * 2 < int(state.initial) or elapsed >= 210):
			return centre
		return Vector2.INF

	# Evaluate losses against the advancing enemy on three independent lanes.
	# Reserves do not count towards the existing defence of their own lane.
	var weakest := 1
	var score := -1.0
	for i in [1, 0, 2]:
		var demand := threat[i] / sqrt(160.0 + allies[i])
		if demand > score:
			score = demand
			weakest = i
	var danger: Vector2 = pressure[weakest] / threat[weakest] if threat[weakest] > 0.0 else centre
	if plan == FEINT:
		if phase == 0:
			return Vector2(0.0, centre.y)
		if phase == 1 and (gap < 4.6 or leading >= 0.2 or losses or elapsed >= 210):
			state.line = clampf(point.x * forward - 4.8, -21.0, -3.0)
			return Vector2(forward * state.line, point.y)
		if phase == 2 and (elapsed >= 114 or (elapsed >= 30 and (ready * 2 >= active or enemy_front < state.line + 2.8))):
			return Vector2(forward * enemy_front, danger.y)
	elif plan == RESERVE:
		if phase == 0:
			return point
		if phase == 1 and (gap < 4.3 or losses or elapsed >= 240):
			state.lane = weakest
			state.goals[0] = Vector2(forward * clampf(enemy_front - 0.8, -19.0, 15.0), danger.y)
			return state.goals[0]
		if phase == 2 and (ready * 2 >= active or elapsed >= 216 or threat[state.lane] == 0.0):
			return centre
	return Vector2.INF

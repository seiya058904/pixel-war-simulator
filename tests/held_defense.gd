extends SceneTree
## Controlled contacts using the real fixed-step attack and grip solvers.
const B := preload("res://sim/battle.gd")
const S := preload("res://game/scenarios.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func encounter(kind: int, defender: int, held: bool) -> void:
	var b := B.new()
	var distance := 3.2 if kind == 10 else 1.8
	b.setup([S.entry(0, kind, Vector2(-distance, 0)), S.entry(1, defender, Vector2.ZERO),
			S.entry(0, 14, Vector2(0, -1.5))], 0, 73, B.SILENT_BELL)
	var attacker := b.units[0]
	var target := b.units[1]
	var bear := b.units[2]
	target.action = 0.85
	if held:
		bear.action = 0.68
		bear.target = target.uid
		# Last fraction of a downward arc when the bear first makes contact.
		target.lift = 0.05
		target.rise = -1.0
	attacker.action = 0.56
	attacker.target = target.uid
	attacker.charging = kind == 3
	b.step()
	var label := "kind=%d defender=%d held=%s" % [kind, defender, held]
	check((target.held_by == bear.uid) == held, "grip " + label)
	check(not held or target.rise == 0.0, "vertical momentum " + label)
	check(b.guards[1] == int(not held), "parry " + label)
	check((attacker.hp == attacker.max_hp) == held, "counterdamage " + label)
	check((target.hp < target.max_hp) == held, "incoming damage " + label)

func guard_replacement(state: String) -> void:
	var b := B.new()
	b.setup([S.entry(0, 9, Vector2(-1.4, 0)), S.entry(0, 9, Vector2(-1.4, 1.8)),
			S.entry(0, 1, Vector2.ZERO), S.entry(1, 14, Vector2(-1.4, -1.5))], 0, 73, B.SILENT_BELL)
	var guard := b.units[0]
	var friend := b.units[2]
	friend.protector = guard.uid
	if state == "held":
		b._grab(b.units[3], guard)
	elif state == "stunned":
		guard.stun = 0.3
	b.step()
	check(friend.protector == (0 if state == "ready" else 1), "cover replacement " + state)

func _initialize() -> void:
	for state in ["held", "stunned", "ready"]:
		guard_replacement(state)
	for held in [false, true]:
		encounter(3, 1, held)
		encounter(3, 9, held)
		encounter(10, 9, held)
	print("Held and free defenders: 33 checks, ", failures, " failures")
	quit(int(failures > 0))

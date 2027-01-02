extends Node3D

const Figure = preload("res://roles/figurine.gd")
const Motion = preload("res://roles/dance.gdshader")
const Shade = preload("res://roles/shade.gd")
const Distant = preload("res://roles/distant.gdshader")
const ShadowDistant = preload("res://roles/shadow_distant.gdshader")
const Battle = preload("res://sim/battle.gd")
const Island = preload("res://lands/island.gd")
const Field = preload("res://lands/field.gd")
const SIZES = [1.0, .97, .95, 1., .96, 1.0, .96, 1.55, .97, 1.13, .99, 1.02, .99, .87, 1.34, 1.03]
# Extra half-width, lead foot offset and resting spine angle, in local space.
# Width and lead are shared between the terrain probes and the vertex shader.
const STANCE := [
	Vector3(.056,-.076,-.049),Vector3(.036,.096,-.055),Vector3(.016,-.112,.034),Vector3.ZERO,
	Vector3(.008,-.028,.032),Vector3(.077,.089,-.028),Vector3(.024,.06,.055),Vector3(.092,.064,-.086),
	Vector3(.078,.131,-.178),Vector3(.071,-.086,-.076),Vector3(.069,.114,-.089),Vector3(.058,-.037,.013),
	Vector3(.018,-.107,.041),Vector3(.046,.098,-.143),Vector3(.121,-.062,-.106),Vector3(.047,-.106,-.056)
]
static var type_count:int=Battle.TYPES.size()
static var _sizes_p := PackedFloat32Array()
static var _stance_x := PackedFloat32Array()
static var _stance_y := PackedFloat32Array()
static var _stance_z := PackedFloat32Array()

static var shapes := {}
static var palette: ImageTexture
var groups := {}
var materials := {}
var shade_groups := {}
var shade_materials := {}
var near_nodes := {}
var far_nodes := {}
var compact_shadows := false
var cast_shadows := true
var _last_sub_a := Vector4.INF
var _last_sub_b := Vector4.INF
var cached_tick := -1.
var cached_size := 0
var _hybrid_tick := -1.
var _hybrid_size := 0
var _hybrid_eye := Vector3.INF
var _hybrid_fwd := Vector3.INF
var states := PackedVector4Array()
var footprints := PackedVector3Array()
var _var_cache := PackedFloat32Array()
var _var_bits := PackedInt32Array()
var last_clock := -1.0
var first_actor := 0
var detail_range := 19.0
var focus_uid := -1
var focus_partner := -1
const FADE_OUT := 2.45 # The simulation advances fallen spirits for 2.50 s.
const FLOATS_PER_INST := 20

# Per-kind pre-allocated MultiMesh buffers (20 floats/instance) and uid buckets.
var _near_bufs: Array[PackedFloat32Array] = []
var _far_bufs: Array[PackedFloat32Array] = []
var _cast_bufs: Array[PackedFloat32Array] = []
var _near_ids: Array[PackedInt32Array] = []
var _far_ids: Array[PackedInt32Array] = []
var _off_ids: Array[PackedInt32Array] = []
var _hyb_ids: Array[PackedInt32Array] = []
var _near_cnt := PackedInt32Array()
var _far_cnt := PackedInt32Array()
var _off_cnt := PackedInt32Array()
var _hyb_cnt := PackedInt32Array()

# Internal fallback SoA for direct (non-BattleQueue) calls, cached across hybrid sub-ticks.
var _soa_tick := -1.0
var _soa_first := -1
var _soa_count := 0
var _own_pos := PackedVector2Array()
var _own_dir := PackedVector2Array()
var _own_vel := PackedVector2Array()
var _own_shove := PackedVector2Array()
var _own_impact := PackedVector2Array()
var _own_grip_origin := PackedVector2Array()
var _own_hp := PackedFloat32Array()
var _own_dead := PackedFloat32Array()
var _own_lift := PackedFloat32Array()
var _own_rise := PackedFloat32Array()
var _own_action := PackedFloat32Array()
var _own_swing := PackedFloat32Array()
var _own_hit := PackedFloat32Array()
var _own_guard := PackedFloat32Array()
var _own_land := PackedFloat32Array()
var _own_sway := PackedFloat32Array()
var _own_tumble := PackedFloat32Array()
var _own_spin := PackedFloat32Array()
var _own_hoist := PackedFloat32Array()
var _own_held_by := PackedInt32Array()
var _own_grip := PackedInt32Array()
var _own_target := PackedInt32Array()
var _own_attacks := PackedInt32Array()
var _own_kind := PackedByteArray()
var _own_team := PackedByteArray()
var _own_flags := PackedByteArray()

# Active read-only worker bindings (pure PackedArrays; zero Unit object access on workers).
var _w_pos: PackedVector2Array
var _w_dir: PackedVector2Array
var _w_vel: PackedVector2Array
var _w_shove: PackedVector2Array
var _w_impact: PackedVector2Array
var _w_grip_origin: PackedVector2Array
var _w_hp: PackedFloat32Array
var _w_dead: PackedFloat32Array
var _w_lift: PackedFloat32Array
var _w_rise: PackedFloat32Array
var _w_action: PackedFloat32Array
var _w_swing: PackedFloat32Array
var _w_hit: PackedFloat32Array
var _w_guard: PackedFloat32Array
var _w_land: PackedFloat32Array
var _w_sway: PackedFloat32Array
var _w_tumble: PackedFloat32Array
var _w_spin: PackedFloat32Array
var _w_hoist: PackedFloat32Array
var _w_held_by: PackedInt32Array
var _w_grip: PackedInt32Array
var _w_target: PackedInt32Array
var _w_attacks: PackedInt32Array
var _w_kind: PackedByteArray
var _w_team: PackedByteArray
var _w_flags: PackedByteArray
var _w_hgrid: PackedFloat32Array
var _w_use_hgrid := false
var _w_ground: Callable
var _w_substep := 0.0
var _w_far_sub := 0.0
var _w_dt := 0.0
var _w_damp := 0.0
var _w_partner := -1
var _w_focus := -1
var _w_far_extrap := false
var _w_shade := false
var _w_unit_count := 0

static func _init_tables() -> void:
	if _sizes_p.size() == type_count:
		return
	_sizes_p.resize(type_count)
	_stance_x.resize(type_count)
	_stance_y.resize(type_count)
	_stance_z.resize(type_count)
	for k in type_count:
		_sizes_p[k] = float(SIZES[k])
		var st: Vector3 = STANCE[k]
		_stance_x[k] = st.x
		_stance_y[k] = st.y
		_stance_z[k] = st.z

func _init_kind_buffers() -> void:
	if not _near_bufs.is_empty():
		return
	_init_tables()
	_near_cnt.resize(type_count)
	_far_cnt.resize(type_count)
	_off_cnt.resize(type_count)
	_hyb_cnt.resize(type_count)
	for _k in type_count:
		_near_bufs.append(PackedFloat32Array())
		_far_bufs.append(PackedFloat32Array())
		_cast_bufs.append(PackedFloat32Array())
		var a := PackedInt32Array(); a.resize(32); _near_ids.append(a)
		var b := PackedInt32Array(); b.resize(32); _far_ids.append(b)
		var c := PackedInt32Array(); c.resize(16); _off_ids.append(c)
		var d := PackedInt32Array(); d.resize(32); _hyb_ids.append(d)

func reset_session() -> void:
	cached_tick = -1.0
	_hybrid_tick = -1.0
	_soa_tick = -1.0
	states.clear()
	footprints.clear()

static func _fast_height(bounds: Vector4, shear: float, wave: float, x: float, z: float) -> float:
	var dx := absf(x - z * shear)
	var dz := absf(z)
	var shore := maxf(maxf(bounds.x - dx, dx - bounds.y), maxf(bounds.z - dz, dz - bounds.w))
	var ford := 1.0 - smoothstep(-0.75, 0.86, shore)
	var swell := 0.12 * sin(0.36 * x + 0.29 * z) * cos(0.29 * z - 0.41 * x) + 0.13 * cos(0.31 * z + 0.11 * x)
	return swell + 0.48 * smoothstep(10.0, 25.0, absf(x)) + wave * sin(0.39 * z) - ford * 0.16

static func _held_sample(bear: Battle.Unit, target: Battle.Unit, substep: float) -> Vector4:
	var p := target.pos
	var h := target.lift
	var spin := target.tumble
	if substep > .0:
		var progress := clampf(bear.hoist + substep / (.30 * bear.swing),.0,1.)
		var origin := Battle.grip_offset(bear.grip_origin,bear.dir,bear.hoist)
		var offset := Battle.grip_offset(bear.grip_origin,bear.dir,progress)
		p += (bear.vel + bear.shove)*substep + Vector2(offset.x-origin.x,offset.z-origin.z)
		h = offset.y
		spin = .20*smoothstep(.35,1.,progress)
	return Vector4(p.x,h,p.y,spin)

func _held_sample_soa(bear_id: int, tgt_id: int, substep: float) -> Vector4:
	var p := _w_pos[tgt_id]
	var h := _w_lift[tgt_id]
	var spin := _w_tumble[tgt_id]
	if substep > 0.0:
		var b_hoist := _w_hoist[bear_id]
		var progress := clampf(b_hoist + substep / (0.30 * _w_swing[bear_id]), 0.0, 1.0)
		var b_ori := _w_grip_origin[bear_id]
		var b_dir := _w_dir[bear_id]
		var origin := Battle.grip_offset(b_ori, b_dir, b_hoist)
		var offset := Battle.grip_offset(b_ori, b_dir, progress)
		p += (_w_vel[bear_id] + _w_shove[bear_id]) * substep + Vector2(offset.x - origin.x, offset.z - origin.z)
		h = offset.y
		spin = 0.20 * smoothstep(0.35, 1.0, progress)
	return Vector4(p.x, h, p.y, spin)

func _paw_target_soa(bear_id: int, model: Transform3D, substep: float, phase: float) -> float:
	if (_w_flags[bear_id] & 8) != 0:
		return -0.5
	var g_uid := _w_grip[bear_id]
	var captured := g_uid >= 0
	var uid := g_uid if captured else _w_target[bear_id]
	if uid < 0 or uid >= _w_unit_count:
		return phase
	var tk := _w_kind[uid]
	if not captured and (_w_action[bear_id] < 0.66 or tk == 7 or _w_hp[uid] <= 0.0 or _w_lift[uid] > 0.1 or _w_pos[uid].distance_squared_to(_w_pos[bear_id]) > 3.24):
		return phase
	var point := _held_sample_soa(bear_id, uid, substep if captured else 0.0)
	var centre := (0.876 if tk == 3 else 0.715) * _sizes_p[tk]
	var gy := Island.sample_grid(_w_hgrid, point.x, point.z) if _w_use_hgrid else float(_w_ground.call(point.x, point.z))
	var aim := model.affine_inverse() * Vector3(point.x, gy + point.y + centre, point.z)
	var x := clampi(roundi(aim.x / 0.016) + 32, 0, 63)
	var y := clampi(roundi(aim.y * 100.0), 0, 255)
	var z := clampi(roundi(aim.z * 100.0) + 185, 0, 255)
	var width := 3 if (tk == 3 or tk == 14) else (2 if tk == 9 else (0 if tk == 13 else 1))
	return -float(1 + x + (y << 6) + (z << 14) + (width << 22))

static func _sole(kind: int, leg: int, phase: float, pace: float, attack: float, brace: float) -> Vector3:
	var st: Vector3 = STANCE[kind]
	return _sole_fast(kind == 3, st.x, st.y, leg, phase, pace, attack, brace)

func _plant(id: int, kind: int, model: Transform3D, phase: float, pace: float, attack: float, brace: float) -> Vector2:
	var st: Vector3 = STANCE[kind]
	return _plant_soa(id, kind == 3, st.x, st.y, model, phase, pace, attack, brace)

static func _near_signal(u: Battle.Unit, units: Array, fix: Vector2) -> float:
	var hit_axis := clampi(roundi(u.dir.cross(u.impact_dir) * 7.0) + 8, 1, 15)
	var prepare := 0
	if u.kind == 0 or u.kind == 1 or u.kind == 9:
		if u.target >= 0 and u.target < units.size() and u.hp > 0.0 and u.held_by < 0 and u.stun <= 0.0:
			var incoming: Battle.Unit = units[u.target]
			if incoming.target == u.uid and incoming.action > 0.28 and incoming.action < 0.94 and incoming.hp > 0.0 and incoming.team != u.team:
				var delta: Vector2 = incoming.pos - u.pos
				if delta.length_squared() < 10.56 and delta.dot(u.dir) > 0.24:
					prepare = roundi(15.0 * (smoothstep(0.28, 0.53, incoming.action) - smoothstep(0.61, 0.94, incoming.action)))
	var variant := (u.attacks + int(u.action > 0.55)) & 1
	var x := clampi(roundi(fix.x * 256.0) + 64, 0, 127)
	var z := clampi(roundi(fix.y * 256.0) + 64, 0, 127)
	return float(u.team + (x << 1) + (z << 8) + (hit_axis << 15) + (prepare << 19) + (variant << 23))

static func _sole_fast(horse: bool, st_x: float, st_y: float, leg: int, phase: float, pace: float, attack: float, brace: float) -> Vector3:
	var side := -1.0 if (leg & 1) == 0 else 1.0
	var u := fposmod(phase / PI + (1.0 if leg == 1 or leg == 2 else 0.0), 2.0)
	var wave := u * 2.0 - 1.0 if u < 1.0 else 1.0 - 2.0 * smoothstep(1.0, 2.0, u)
	if horse:
		return Vector3(side * 0.214, 0.0, (0.427 if leg <= 1 else -0.316) + 0.432 * pace * wave - 0.036)
	var ready := smoothstep(0.0, 0.255, 1.0 - attack) - smoothstep(0.598, 0.998, 1.0 - attack)
	var spread := st_x * (1.0 - 0.72 * pace) + 0.042 * ready + 0.048 * brace
	var lead := st_y * (1.0 - pace) + (0.087 if st_y > 0.0 else -0.087) * ready - 0.062 * brace
	return Vector3(side * (0.177 + spread), 0.0, 0.316 * pace * wave + side * lead - 0.037)

func _footing_soa(horse: bool, st_x: float, st_y: float, model: Transform3D, phase: float, pace: float, attack: float, brace: float, correction: Vector2) -> float:
	var mask := 31 if horse else 255
	var quantum := 0.009 if horse else 0.0015
	var bits := roundi(15.0 * pace if horse else 255.0 * pace)
	var inv_up := 1.0 / maxf(0.45, model.basis.y.y)
	var use_hg := _w_use_hgrid
	var hgrid := _w_hgrid
	var half_m := (mask + 1) >> 1
	var shift := 5 if horse else 8
	var legs := 4 if horse else 2
	for leg in legs:
		var local := _sole_fast(horse, st_x, st_y, leg, phase, pace, attack, brace)
		if fposmod(phase / PI + (1.0 if leg == 1 or leg == 2 else 0.0), 2.0) < 1.0:
			local.x += correction.x
			local.z += correction.y
		var foot := model * local
		var gh := Island.sample_grid(hgrid, foot.x, foot.z) if use_hg else float(_w_ground.call(foot.x, foot.z))
		var delta := (gh - foot.y) * inv_up
		var byte_v := clampi(roundi(delta / quantum) + half_m, 0, mask)
		bits = (bits << shift) | byte_v
	return -float(bits + 1)

func _plant_soa(id: int, horse: bool, st_x: float, st_y: float, model: Transform3D, phase: float, pace: float, attack: float, brace: float) -> Vector2:
	var leg := 0 if phase < PI else 1
	var world := model * _sole_fast(horse, st_x, st_y, leg, phase, pace, attack, brace)
	var anchor := footprints[id]
	if anchor.y != leg + 1:
		footprints[id] = Vector3(world.x, leg + 1, world.z)
		return Vector2.ZERO
	var error := model.basis.inverse() * Vector3(anchor.x - world.x, 0.0, anchor.z - world.z)
	var t := fposmod(phase / PI, 1.0)
	var load := smoothstep(0.0, 0.14, t) - smoothstep(0.81, 1.0, t)
	var shift := Vector2(error.x, error.z).limit_length(0.213) * load * smoothstep(0.19, 0.72, pace)
	return Vector2(roundf(shift.x * 256.0), roundf(shift.y * 256.0)) / 256.0

func _near_signal_soa(id: int, kind: int, team: int, dir: Vector2, hp: float, held_by: int, action: float, fix: Vector2) -> float:
	var hit_axis := clampi(roundi(dir.cross(_w_impact[id]) * 7.0) + 8, 1, 15)
	var prepare := 0
	if kind == 0 or kind == 1 or kind == 9:
		var tgt := _w_target[id]
		if tgt >= 0 and tgt < _w_unit_count and hp > 0.0 and held_by < 0 and (_w_flags[id] & 32) == 0:
			if _w_target[tgt] == id and _w_hp[tgt] > 0.0 and _w_team[tgt] != team:
				var inc_act := _w_action[tgt]
				if inc_act > 0.28 and inc_act < 0.94:
					var delta := _w_pos[tgt] - _w_pos[id]
					if delta.length_squared() < 10.56 and delta.dot(dir) > 0.24:
						prepare = roundi(15.0 * (smoothstep(0.28, 0.53, inc_act) - smoothstep(0.61, 0.94, inc_act)))
	var variant := (_w_attacks[id] + int(action > 0.55)) & 1
	var x := clampi(roundi(fix.x * 256.0) + 64, 0, 127)
	var z := clampi(roundi(fix.y * 256.0) + 64, 0, 127)
	return float(team + (x << 1) + (z << 8) + (hit_axis << 15) + (prepare << 19) + (variant << 23))

func _bank_soa(model: Transform3D, var_bits: int) -> float:
	var across := model * Vector3(0.21, 0.0, 0.0)
	var along := model * Vector3(0.0, 0.0, 0.21)
	var unit := 0.21 * maxf(0.45, model.basis.y.y)
	var ha: float
	var hb: float
	if _w_use_hgrid:
		var hg := _w_hgrid
		ha = Island.sample_grid(hg, across.x, across.z)
		hb = Island.sample_grid(hg, along.x, along.z)
	else:
		ha = float(_w_ground.call(across.x, across.z))
		hb = float(_w_ground.call(along.x, along.z))
	var roll := atan((ha - across.y) / unit)
	var pitch := atan((along.y - hb) / unit)
	var x := clampi(roundi(roll * 256.0) + 128, 0, 255)
	var z := clampi(roundi(pitch * 256.0) + 128, 0, 255)
	return -float(1 + x + (z << 8) + var_bits)

func _batch(slot: int, shadow := false) -> MultiMesh:
	var lookup := shade_groups if shadow else groups
	if lookup.has(slot):
		return lookup[slot]
	var kind := slot % type_count
	var key := slot + type_count if shadow else slot
	if not shapes.has(key):
		shapes[key] = Shade.new().make(kind) if shadow else Figure.new().make(kind, slot < type_count)
	var mat: ShaderMaterial
	if shadow:
		if not shade_materials.has(slot):
			var smat := ShaderMaterial.new()
			smat.shader = ShadowDistant
			smat.set_shader_parameter(&"kind", kind)
			smat.set_shader_parameter(&"stance", STANCE[kind])
			smat.set_shader_parameter(&"strike_rate", 1.0 / float(Battle.SWING[kind]))
			shade_materials[slot] = smat
		mat = shade_materials[slot]
	else:
		if not materials.has(slot):
			if not palette:
				palette = Figure.palette()
			var dmat := ShaderMaterial.new()
			dmat.shader = Motion if slot < type_count else Distant
			dmat.set_shader_parameter(&"palette", palette)
			dmat.set_shader_parameter(&"kind", kind)
			dmat.set_shader_parameter(&"stance", STANCE[kind])
			if slot >= type_count:
				dmat.set_shader_parameter(&"strike_rate", 1.0 / float(Battle.SWING[kind]))
			materials[slot] = dmat
		mat = materials[slot]
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = shapes[key]
	batch.custom_aabb = AABB(Vector3(-30.0, -4.0, -20.0), Vector3(60.0, 28.0, 40.0))
	node.multimesh = batch
	node.material_override = mat
	node.extra_cull_margin = 2.5
	if shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif slot >= type_count:
		far_nodes[slot] = node
		if compact_shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		near_nodes[slot] = node
		if compact_shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	lookup[slot] = batch
	return batch

func _caster_mode(compact: bool) -> void:
	if compact == compact_shadows: return
	compact_shadows = compact
	var setting := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if compact else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for node: MultiMeshInstance3D in near_nodes.values():
		node.cast_shadow = setting
	for node: MultiMeshInstance3D in far_nodes.values():
		node.cast_shadow = setting
	if not compact:
		for m: MultiMesh in shade_groups.values(): m.visible_instance_count = 0

static func _motion(team: int, vel: Vector2, short_swing: bool) -> float:
	var x := clampi(roundi(vel.x * 48.0) + 1024, 0, 2047)
	var z := clampi(roundi(vel.y * 48.0) + 1024, 0, 2047)
	return -float(1 + x + (z << 11) + (team << 22) + (8388608 if short_swing else 0))

static func _cadence(variation: float, angular: float, rise: float) -> float:
	var walk := clampi(roundi(angular * 5.0) + 128, 0, 255)
	var vertical := clampi(roundi(rise * 8.0) + 128, 0, 255)
	return float(walk + (vertical << 8) + (roundi(variation * 255.0) << 16))

static func _opponent(uid: int, units: Array) -> int:
	if uid < 0 or uid >= units.size(): return -1
	var fighter: Battle.Unit = units[uid]
	if fighter.hp <= 0.0 or fighter.target < 0 or fighter.target >= units.size(): return -1
	var foe: Battle.Unit = units[fighter.target]
	if foe.team == fighter.team or foe.hp <= 0.0 or foe.pos.distance_squared_to(fighter.pos) > 10.24: return -1
	return fighter.target

static func _subject(uid: int, units: Array, view: Transform3D, ground: Callable, dt: float) -> Vector4:
	if uid < 0 or uid >= units.size(): return Vector4.ZERO
	var u: Battle.Unit = units[uid]
	if u.dead_time > 1.65: return Vector4.ZERO
	var point := u.pos + (u.vel + u.shove) * dt
	var height: float = ground.call(point.x, point.y)
	var scale_factor: float = SIZES[u.kind]
	height += maxf(0.0, u.lift + u.rise * dt) + lerpf(0.856 if u.kind != 3 else 1.14, 0.36, smoothstep(0.02, 0.49, u.dead_time)) * scale_factor
	var v := view * Vector3(point.x, height, point.y)
	if v.z >= -0.45 or v.z < -19.0: return Vector4.ZERO
	return Vector4(v.x, v.y, -v.z, 0.79 * scale_factor)

func _uniforms(clock: float, dt: float, first: Vector4, second: Vector4) -> void:
	var sub_changed := first != _last_sub_a or second != _last_sub_b
	_last_sub_a = first
	_last_sub_b = second
	for slot: int in materials:
		var mat: ShaderMaterial = materials[slot]
		mat.set_shader_parameter(&"clock", clock)
		if slot >= type_count:
			mat.set_shader_parameter(&"sample_offset", dt)
		elif sub_changed:
			mat.set_shader_parameter(&"subject_a", first)
			mat.set_shader_parameter(&"subject_b", second)
	for slot: int in shade_materials:
		var smat: ShaderMaterial = shade_materials[slot]
		smat.set_shader_parameter(&"clock", clock)
		smat.set_shader_parameter(&"sample_offset", dt)

func _pack_own_soa(units: Array) -> int:
	var max_uid := units.size()
	for u: Battle.Unit in units:
		if u.uid >= max_uid:
			max_uid = u.uid + 1
	if _own_pos.size() < max_uid:
		var grow := maxi(max_uid, maxi(32, _own_pos.size() * 2))
		_own_pos.resize(grow); _own_dir.resize(grow); _own_vel.resize(grow)
		_own_shove.resize(grow); _own_impact.resize(grow); _own_grip_origin.resize(grow)
		_own_hp.resize(grow); _own_dead.resize(grow); _own_lift.resize(grow)
		_own_rise.resize(grow); _own_action.resize(grow); _own_swing.resize(grow)
		_own_hit.resize(grow); _own_guard.resize(grow); _own_land.resize(grow)
		_own_sway.resize(grow); _own_tumble.resize(grow); _own_spin.resize(grow)
		_own_hoist.resize(grow); _own_held_by.resize(grow); _own_grip.resize(grow)
		_own_target.resize(grow); _own_attacks.resize(grow)
		_own_kind.resize(grow); _own_team.resize(grow); _own_flags.resize(grow)
	var p := _own_pos; var d := _own_dir; var v := _own_vel
	var sh := _own_shove; var imp := _own_impact; var go := _own_grip_origin
	var hpa := _own_hp; var dead := _own_dead; var lf := _own_lift
	var rs := _own_rise; var act := _own_action; var sw := _own_swing
	var hit := _own_hit; var grd := _own_guard; var lnd := _own_land
	var swy := _own_sway; var tmb := _own_tumble; var spn := _own_spin
	var hst := _own_hoist; var hby := _own_held_by; var grp := _own_grip
	var tgt := _own_target; var atk := _own_attacks
	var knd := _own_kind; var tm := _own_team; var flg := _own_flags
	for u: Battle.Unit in units:
		var id := u.uid
		var hp := u.hp
		hpa[id] = hp
		knd[id] = u.kind
		tm[id] = u.team
		if hp <= 0.0:
			var dt_d := u.dead_time
			dead[id] = dt_d
			if dt_d >= FADE_OUT:
				continue
		else:
			dead[id] = 0.0
		p[id] = u.pos; d[id] = u.dir; v[id] = u.vel
		act[id] = u.action; sw[id] = u.swing; tgt[id] = u.target; atk[id] = u.attacks
		var u_lift := u.lift; var u_rise := u.rise; var u_hit := u.hit
		var u_guard := u.guard; var u_land := u.land; var u_sway := u.sway
		var u_shove := u.shove; var u_held := u.held_by; var u_grip := u.grip
		var u_tumble := u.tumble; var u_frost := u.frost; var u_rally := u.rally; var u_armed := u.armed
		var u_threw := u.threw
		var fl := 0
		if u_frost > 0.0: fl |= 1
		if u_rally > 0.0: fl |= 2
		if u_armed > 0.0: fl |= 4
		if u_threw: fl |= 8
		if u.stun > 0.0: fl |= 32
		if hp <= 0.0 or fl != 0 or u_lift != 0.0 or u_rise != 0.0 or u_hit > 0.0 or u_guard > 0.0 or u_land > 0.0 or u_sway > 0.0 or u_shove != Vector2.ZERO or u_held >= 0 or u_grip >= 0 or u_tumble != 0.0:
			fl |= 16
			sh[id] = u_shove; imp[id] = u.impact_dir; go[id] = u.grip_origin
			lf[id] = u_lift; rs[id] = u_rise; hit[id] = u_hit; grd[id] = u_guard
			lnd[id] = u_land; swy[id] = u_sway; tmb[id] = u_tumble; spn[id] = u.spin_rate
			hst[id] = u.hoist; hby[id] = u_held; grp[id] = u_grip
		else:
			hby[id] = -1; grp[id] = -1
		flg[id] = fl
	return max_uid

func _bind_soa(units: Array, tick_clock: float, first: int, fixed_step: bool, sim_world) -> int:
	var unit_count := units.size()
	if sim_world != null and sim_world.r_tick == sim_world.tick and sim_world.r_count == unit_count and unit_count > 0:
		_w_pos = sim_world.r_pos; _w_dir = sim_world.r_dir; _w_vel = sim_world.r_vel
		_w_shove = sim_world.r_shove; _w_impact = sim_world.r_impact; _w_grip_origin = sim_world.r_grip_origin
		_w_hp = sim_world.r_hp; _w_dead = sim_world.r_dead; _w_lift = sim_world.r_lift
		_w_rise = sim_world.r_rise; _w_action = sim_world.r_action; _w_swing = sim_world.r_swing
		_w_hit = sim_world.r_hit; _w_guard = sim_world.r_guard; _w_land = sim_world.r_land
		_w_sway = sim_world.r_sway; _w_tumble = sim_world.r_tumble; _w_spin = sim_world.r_spin
		_w_hoist = sim_world.r_hoist; _w_held_by = sim_world.r_held_by; _w_grip = sim_world.r_grip
		_w_target = sim_world.r_target; _w_attacks = sim_world.r_attacks
		_w_kind = sim_world.r_kind; _w_team = sim_world.r_team; _w_flags = sim_world.r_flags
		_w_unit_count = unit_count
		return unit_count
	if not fixed_step or _soa_tick != tick_clock or _soa_first != first or _soa_count != unit_count:
		_soa_count = _pack_own_soa(units)
		_soa_tick = tick_clock
		_soa_first = first
	_w_pos = _own_pos; _w_dir = _own_dir; _w_vel = _own_vel
	_w_shove = _own_shove; _w_impact = _own_impact; _w_grip_origin = _own_grip_origin
	_w_hp = _own_hp; _w_dead = _own_dead; _w_lift = _own_lift
	_w_rise = _own_rise; _w_action = _own_action; _w_swing = _own_swing
	_w_hit = _own_hit; _w_guard = _own_guard; _w_land = _own_land
	_w_sway = _own_sway; _w_tumble = _own_tumble; _w_spin = _own_spin
	_w_hoist = _own_hoist; _w_held_by = _own_held_by; _w_grip = _own_grip
	_w_target = _own_target; _w_attacks = _own_attacks
	_w_kind = _own_kind; _w_team = _own_team; _w_flags = _own_flags
	_w_unit_count = _soa_count
	return _soa_count

func _ensure_batch_cap(batch: MultiMesh, buf: PackedFloat32Array, needed: int) -> PackedFloat32Array:
	if batch.instance_count < needed:
		batch.instance_count = maxi(8, ceili(needed * 1.33))
	var want := batch.instance_count * FLOATS_PER_INST
	if buf.size() != want:
		buf.resize(want)
	return buf

func sync(units: Array, clock: float, ground: Callable, substep := .0, fixed_step := false, session_id := -1, island_id := -1, sim_world = null) -> void:
	# Extrapolate at most one fixed tick. This only affects the rendered
	# transform, never movement, contact or target selection in the simulator.
	_init_kind_buffers()
	substep = clampf(substep, 0.0, 1.0 / 30.0)
	var unit_count := units.size()
	var first: int = session_id if session_id >= 0 else (0 if unit_count == 0 else units[0].get_instance_id())
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position if cam else Vector3.ZERO
	var cam_fwd := -cam.global_basis.z if cam else Vector3.FORWARD
	var coarse := fixed_step and unit_count >= 128 and eye.y >= detail_range + 1.0
	var shade := unit_count >= 128 and cast_shadows
	var offset := substep if (coarse or (fixed_step and unit_count >= 128)) else 0.0
	if coarse and cached_tick == clock and states.size() >= unit_count and first_actor == first and cached_size == unit_count and shade == compact_shadows:
		_uniforms(clock + substep, substep, Vector4.ZERO, Vector4.ZERO)
		return
	var use_hgrid := island_id >= 0 and island_id < Field.FORDS.size()
	_w_use_hgrid = use_hgrid
	if use_hgrid:
		_w_hgrid = Island.height_grid(island_id)
	_w_ground = ground
	var hybrid_reuse := (not coarse and fixed_step and unit_count >= 128
		and _hybrid_tick == clock and _hybrid_size == unit_count
		and first_actor == first and shade == compact_shadows
		and states.size() >= unit_count
		and eye.distance_squared_to(_hybrid_eye) < 2.25 and cam_fwd.dot(_hybrid_fwd) > 0.992)
	if hybrid_reuse:
		var subject_a_h := Vector4.ZERO
		var subject_b_h := Vector4.ZERO
		var partner_h := focus_partner
		if cam and focus_uid >= 0:
			var view_h := cam.global_transform.affine_inverse()
			subject_a_h = _subject(focus_uid, units, view_h, ground, substep)
			if partner_h < 0 and subject_a_h.w > 0.0:
				partner_h = _opponent(focus_uid, units)
			subject_b_h = _subject(partner_h, units, view_h, ground, substep)
		var sub_clock := clock + substep
		var dt_h := clampf(sub_clock - last_clock, 0.0, 0.1)
		last_clock = sub_clock
		_bind_soa(units, clock, first, true, sim_world)
		_w_substep = substep
		_w_dt = dt_h
		_w_damp = 1.0 - exp(-26.0 * dt_h)
		_w_partner = partner_h
		_w_focus = focus_uid
		_w_shade = false
		var total_near := 0
		for kind in type_count:
			var cnt := _hyb_cnt[kind]
			if cnt > 0:
				total_near += cnt
				var b := _batch(kind, false)
				_near_bufs[kind] = _ensure_batch_cap(b, _near_bufs[kind], cnt)
		if total_near > 0:
			if use_hgrid and total_near >= 384:
				var grp_h := WorkerThreadPool.add_group_task(_worker_near_only, type_count, -1, false)
				WorkerThreadPool.wait_for_group_task_completion(grp_h)
			else:
				for kind in type_count:
					if _hyb_cnt[kind] > 0:
						_worker_near_only(kind)
			for kind in type_count:
				var cnt := _hyb_cnt[kind]
				if cnt > 0:
					var b: MultiMesh = groups[kind]
					b.buffer = _near_bufs[kind]
					b.visible_instance_count = cnt
		_uniforms(sub_clock, substep, subject_a_h, subject_b_h)
		return
	_caster_mode(shade)
	cached_tick = clock if coarse else -1.0
	cached_size = unit_count
	var hybrid_mode := not coarse and fixed_step and unit_count >= 128
	var tick_clock := clock
	if coarse: substep = 0.0
	clock += substep
	var dt := clampf(clock - last_clock, 0.0, 0.1)
	if clock + offset < last_clock or clock - last_clock > 0.36 or first != first_actor:
		states.clear()
		_hybrid_tick = -1.0
		_soa_tick = -1.0
	if states.is_empty() or coarse:
		footprints.clear()
	first_actor = first
	last_clock = clock
	var subject_a := Vector4.ZERO
	var subject_b := Vector4.ZERO
	var partner := focus_partner
	if not coarse and cam and focus_uid >= 0:
		var view := cam.global_transform.affine_inverse()
		subject_a = _subject(focus_uid, units, view, ground, substep)
		if partner < 0 and subject_a.w > 0.0: partner = _opponent(focus_uid, units)
		subject_b = _subject(partner, units, view, ground, substep)
	var max_id := _bind_soa(units, tick_clock, first, fixed_step, sim_world)
	if states.size() < max_id:
		states.resize(max_id)
	if not coarse and footprints.size() < max_id:
		footprints.resize(max_id)
	if _var_cache.size() < max_id:
		var old_len := _var_cache.size()
		_var_cache.resize(max_id)
		_var_bits.resize(max_id)
		for vid in range(old_len, max_id):
			var bv := fposmod(vid * 0.618, 1.0)
			_var_cache[vid] = bv
			_var_bits[vid] = roundi(bv * 255.0) << 16
	_near_cnt.fill(0)
	_far_cnt.fill(0)
	_off_cnt.fill(0)
	var w_hp := _w_hp
	var w_dead := _w_dead
	var w_pos := _w_pos
	var w_lift := _w_lift
	var w_kind := _w_kind
	var dense: bool = unit_count == max_id and (unit_count == 0 or (units[0].uid == 0 and units[unit_count - 1].uid == unit_count - 1))
	if coarse:
		for i in unit_count:
			var uid: int = i if dense else units[i].uid
			if w_hp[uid] <= 0.0 and w_dead[uid] >= FADE_OUT:
				continue
			var k := w_kind[uid]
			var fc := _far_cnt[k]
			var farr := _far_ids[k]
			if fc >= farr.size():
				farr.resize(maxi(32, fc * 2))
				_far_ids[k] = farr
			farr[fc] = uid
			_far_cnt[k] = fc + 1
	else:
		var eye_x := eye.x
		var eye_z := eye.z
		var eye_y2 := eye.y * eye.y
		var close2 := detail_range * detail_range
		var fringe2 := (detail_range + 0.9) * (detail_range + 0.9)
		var use_frustum := cam != null and unit_count >= 64
		var p0x := 0.0; var p0y := 0.0; var p0z := 0.0; var p0d := 0.0
		var p1x := 0.0; var p1y := 0.0; var p1z := 0.0; var p1d := 0.0
		var p2x := 0.0; var p2y := 0.0; var p2z := 0.0; var p2d := 0.0
		var p3x := 0.0; var p3y := 0.0; var p3z := 0.0; var p3d := 0.0
		var p4x := 0.0; var p4y := 0.0; var p4z := 0.0; var p4d := 0.0
		var p5x := 0.0; var p5y := 0.0; var p5z := 0.0; var p5d := 0.0
		if use_frustum:
			var fr := cam.get_frustum()
			if fr.size() == 6:
				var pl: Plane = fr[0]; p0x = pl.normal.x; p0y = pl.normal.y; p0z = pl.normal.z; p0d = pl.d + 5.5
				pl = fr[1]; p1x = pl.normal.x; p1y = pl.normal.y; p1z = pl.normal.z; p1d = pl.d + 5.5
				pl = fr[2]; p2x = pl.normal.x; p2y = pl.normal.y; p2z = pl.normal.z; p2d = pl.d + 5.5
				pl = fr[3]; p3x = pl.normal.x; p3y = pl.normal.y; p3z = pl.normal.z; p3d = pl.d + 5.5
				pl = fr[4]; p4x = pl.normal.x; p4y = pl.normal.y; p4z = pl.normal.z; p4d = pl.d + 5.5
				pl = fr[5]; p5x = pl.normal.x; p5y = pl.normal.y; p5z = pl.normal.z; p5d = pl.d + 5.5
			else:
				use_frustum = false
		var st_arr := states
		var fp_arr := footprints
		for i in unit_count:
			var uid: int = i if dense else units[i].uid
			if w_hp[uid] <= 0.0 and w_dead[uid] >= FADE_OUT:
				continue
			var p := w_pos[uid]
			var ux := p.x
			var uz := p.y
			var k := w_kind[uid]
			if use_frustum:
				var uy := w_lift[uid] + 1.0
				if (p0x * ux + p0y * uy + p0z * uz > p0d
					or p1x * ux + p1y * uy + p1z * uz > p1d
					or p2x * ux + p2y * uy + p2z * uz > p2d
					or p3x * ux + p3y * uy + p3z * uz > p3d
					or p4x * ux + p4y * uy + p4z * uz > p4d
					or p5x * ux + p5y * uy + p5z * uz > p5d):
					fp_arr[uid] = Vector3.ZERO
					if shade:
						var oc := _off_cnt[k]
						var oarr := _off_ids[k]
						if oc >= oarr.size():
							oarr.resize(maxi(32, oc * 2))
							_off_ids[k] = oarr
						oarr[oc] = uid
						_off_cnt[k] = oc + 1
					continue
			var dx := eye_x - ux
			var dz := eye_z - uz
			var distance := dx * dx + dz * dz + eye_y2
			var far := distance > close2
			if far and distance < fringe2:
				far = st_arr[uid].w != 1.0
			if far:
				fp_arr[uid] = Vector3.ZERO
				var fc := _far_cnt[k]
				var farr := _far_ids[k]
				if fc >= farr.size():
					farr.resize(maxi(32, fc * 2))
					_far_ids[k] = farr
				farr[fc] = uid
				_far_cnt[k] = fc + 1
			else:
				var nc := _near_cnt[k]
				var narr := _near_ids[k]
				if nc >= narr.size():
					narr.resize(maxi(32, nc * 2))
					_near_ids[k] = narr
				narr[nc] = uid
				_near_cnt[k] = nc + 1
	var far_gpu_extrap := coarse or hybrid_mode
	_w_substep = substep
	_w_far_sub = 0.0 if far_gpu_extrap else substep
	_w_dt = dt
	_w_damp = 1.0 - exp(-26.0 * dt)
	_w_partner = partner
	_w_focus = focus_uid
	_w_far_extrap = far_gpu_extrap
	_w_shade = shade
	# Pre-allocate MultiMesh instances & float buffers on main thread before dispatching workers.
	for kind in type_count:
		var far_slot := type_count + kind
		var nc := _near_cnt[kind]
		var fc := _far_cnt[kind]
		var oc := _off_cnt[kind]
		if hybrid_mode:
			_hyb_cnt[kind] = nc
			if nc > 0:
				var hdst := _hyb_ids[kind]
				if hdst.size() < nc:
					hdst.resize(maxi(32, nc))
					_hyb_ids[kind] = hdst
				var nsrc := _near_ids[kind]
				for j in nc:
					hdst[j] = nsrc[j]
		if nc > 0:
			var nb := _batch(kind, false)
			_near_bufs[kind] = _ensure_batch_cap(nb, _near_bufs[kind], nc)
		elif groups.has(kind) and groups[kind].visible_instance_count != 0:
			groups[kind].visible_instance_count = 0
		if fc > 0:
			var fb := _batch(far_slot, false)
			_far_bufs[kind] = _ensure_batch_cap(fb, _far_bufs[kind], fc)
		elif groups.has(far_slot) and groups[far_slot].visible_instance_count != 0:
			groups[far_slot].visible_instance_count = 0
		var total_cast := nc + fc + oc
		if shade and total_cast > 0:
			var cb := _batch(far_slot, true)
			_cast_bufs[kind] = _ensure_batch_cap(cb, _cast_bufs[kind], total_cast)
		elif shade_groups.has(far_slot) and shade_groups[far_slot].visible_instance_count != 0:
			shade_groups[far_slot].visible_instance_count = 0
	if use_hgrid and unit_count >= 384:
		var grp := WorkerThreadPool.add_group_task(_worker_kind, type_count, -1, false)
		WorkerThreadPool.wait_for_group_task_completion(grp)
	else:
		for kind in type_count:
			_worker_kind(kind)
	# Upload contiguous MultiMesh buffers in one engine call per active batch.
	for kind in type_count:
		var far_slot := type_count + kind
		var nc := _near_cnt[kind]
		var fc := _far_cnt[kind]
		var oc := _off_cnt[kind]
		if nc > 0:
			var nb: MultiMesh = groups[kind]
			nb.buffer = _near_bufs[kind]
			nb.visible_instance_count = nc
		if fc > 0:
			var fb: MultiMesh = groups[far_slot]
			fb.buffer = _far_bufs[kind]
			fb.visible_instance_count = fc
		var total_cast := nc + fc + oc
		if shade and total_cast > 0:
			var cb: MultiMesh = shade_groups[far_slot]
			cb.buffer = _cast_bufs[kind]
			cb.visible_instance_count = total_cast
	if hybrid_mode:
		_hybrid_tick = tick_clock
		_hybrid_size = unit_count
		_hybrid_eye = eye
		_hybrid_fwd = cam_fwd
	else:
		_hybrid_tick = -1.0
	_uniforms(tick_clock + offset if far_gpu_extrap else clock, offset, subject_a, subject_b)

func _worker_near_only(kind: int) -> void:
	var cnt := _hyb_cnt[kind]
	if cnt == 0:
		return
	_fill_near_buf(kind, _hyb_ids[kind], cnt, _near_bufs[kind], _cast_bufs[kind], false, false)

func _worker_kind(kind: int) -> void:
	var nc := _near_cnt[kind]
	var fc := _far_cnt[kind]
	var oc := _off_cnt[kind]
	var do_cast := _w_shade and (nc + fc + oc) > 0
	var cbuf := _cast_bufs[kind]
	if nc > 0:
		_fill_near_buf(kind, _near_ids[kind], nc, _near_bufs[kind], cbuf, do_cast, _w_far_extrap)
	if fc > 0:
		_fill_far_buf(kind, _far_ids[kind], fc, _far_bufs[kind], cbuf, nc, false, do_cast, _w_far_sub, _w_far_extrap)
	if oc > 0 and do_cast:
		_fill_far_buf(kind, _off_ids[kind], oc, _far_bufs[kind], cbuf, nc + fc, true, true, 0.0, _w_far_extrap)

func _fill_near_buf(kind: int, ids: PackedInt32Array, cnt: int, buf: PackedFloat32Array, cbuf: PackedFloat32Array, write_cast: bool, cast_extrap: bool) -> void:
	var stature := _sizes_p[kind]
	var st_x := _stance_x[kind]
	var st_y := _stance_y[kind]
	var centre := (0.876 if kind == 3 else 0.715) * stature
	var stride := PI / ((0.864 if kind == 3 else 0.632) * stature)
	var is_horse := kind == 3
	var is_wrestler := kind == 14
	var is_shield := kind == 0 or kind == 9
	var is_hammer := kind == 7
	var substep := _w_substep
	var has_sub := substep > 0.0
	var dt := _w_dt
	var has_dt := dt > 0.0
	var dt8 := dt * 8.0
	var damp := _w_damp
	var partner := _w_partner
	var focus := _w_focus
	var use_hg := _w_use_hgrid
	var hgrid := _w_hgrid
	var ground := _w_ground
	var unit_count := _w_unit_count
	var w_pos := _w_pos; var w_dir := _w_dir; var w_vel := _w_vel
	var w_shove := _w_shove; var w_impact := _w_impact
	var w_hp := _w_hp; var w_dead := _w_dead; var w_lift := _w_lift
	var w_rise := _w_rise; var w_action := _w_action; var w_swing := _w_swing
	var w_hit := _w_hit; var w_guard := _w_guard; var w_land := _w_land
	var w_sway := _w_sway; var w_tumble := _w_tumble; var w_spin := _w_spin
	var w_held := _w_held_by; var w_target := _w_target
	var w_kind := _w_kind; var w_team := _w_team; var w_flags := _w_flags
	var st_arr := states; var fp_arr := footprints
	var vc := _var_cache; var vb := _var_bits
	var base := 0
	for i in cnt:
		var id := ids[i]
		var p := w_pos[id]
		var dir := w_dir[id]
		var vel := w_vel[id]
		var speed := vel.length()
		var hp := w_hp[id]
		var fl := w_flags[id]
		var has_fx := (fl & 16) != 0
		var life := w_dead[id] + substep if hp <= 0.0 else 0.0
		var lift := w_lift[id] if has_fx else 0.0
		var rise := w_rise[id] if has_fx else 0.0
		var attack := w_action[id]
		var swing := w_swing[id]
		var flash := w_hit[id] if has_fx else 0.0
		var block := w_guard[id] if has_fx else 0.0
		var bounce := w_land[id] if has_fx else 0.0
		var held_by := w_held[id] if has_fx else -1
		var held := held_by >= 0 and held_by < unit_count
		var sway := w_sway[id] if has_fx else 0.0
		var turn := w_tumble[id] if has_fx else 0.0
		var shove := w_shove[id] if has_fx else Vector2.ZERO
		var flags := float(fl & 7) if life <= 0.0 else 0.0
		if held:
			var carried := _held_sample_soa(held_by, id, substep)
			p = Vector2(carried.x, carried.z)
			lift = carried.y
			turn = carried.w
		elif has_sub:
			p += (vel + shove) * substep
			if lift > 0.0 or rise > 0.0:
				lift = maxf(0.0, lift + rise * substep)
			if turn > 0.0:
				turn = minf(1.0, turn + substep * w_spin[id])
		if has_sub:
			if attack > 0.0:
				attack = maxf(0.0, attack - substep / swing)
			if life == 0.0:
				flash -= substep * 4.6
			if block > 0.0: block = maxf(0.0, block - substep * 4.0)
			if bounce > 0.0: bounce = maxf(0.0, bounce - substep * 3.4)
		var knock := smoothstep(0.012, 0.49, life) if life > 0.0 else 0.0
		var gone := smoothstep(1.57, FADE_OUT, life) if life > 1.57 else 0.0
		var scale_factor := stature * (1.0 - 0.92 * gone)
		var px := p.x; var pz := p.y
		var y := Island.sample_grid(hgrid, px, pz) if use_hg else float(ground.call(px, pz))
		y += lift + knock * (0.32 * scale_factor) - 0.22 * gone
		var yaw := atan2(-dir.x, -dir.y)
		var state := st_arr[id]
		if state.w == 0.0:
			state = Vector4(yaw, fposmod(id * 1.348, TAU), 0.0, 1.0)
		state.w = 1.0
		var rush := minf(speed / 1.64, 1.0) * (1.0 - knock)
		if lift > 0.0: rush *= 1.0 - smoothstep(0.0, 0.23, lift)
		if has_dt:
			state.x = lerp_angle(state.x, yaw, damp)
		var backwards := -1.0 if dir.dot(vel) < -0.2 else 1.0
		var angular := 0.0
		if speed > 0.015 or state.z > 0.0:
			state.z = move_toward(state.z, rush, dt8)
			angular = minf(22.0, speed * stride / maxf(0.18, state.z)) * backwards
			state.y = fposmod(state.y + angular * dt, TAU)
		st_arr[id] = state
		var model: Transform3D
		if knock > 0.0 or lift > 0.0 or flash > 0.0 or bounce > 0.0 or sway > 0.0:
			var body := Basis(Vector3.UP, state.x)
			var axis2 := w_impact[id] if has_fx else Vector2.ZERO
			if axis2.length_squared() < 0.001:
				axis2 = -dir
			var axis := Vector3(axis2.y, 0.0, -axis2.x).normalized()
			var flinch := maxf(0.0, flash) * (1.0 - block) * (1.0 - knock)
			var tilt := knock * (1.52 + 0.1 * sin(id * 5.12) - 0.17 * bounce) + minf(0.96, lift) * 0.49 * (1.0 - knock)
			tilt += flinch * 0.17 + (sway * 0.26 - bounce * 0.14) * (1.0 - knock)
			if held:
				tilt = 0.0
			elif turn > 0.0:
				tilt *= 1.0 - 0.94 * sin(turn * PI)
			body = Basis(axis, tilt) * body * Basis(Vector3.UP, knock * 0.67 * sin(id * 4.15))
			if turn > 0.0 or held:
				var spin := Basis(axis, TAU * turn)
				var pivot := Vector3.UP * centre
				var delta := pivot - spin * pivot
				px += delta.x; pz += delta.z; y += delta.y
				body = spin * body
			if knock > 0.0:
				y += sin(knock * PI) * 0.072 * scale_factor
			elif bounce > 0.0:
				body = body.scaled(Vector3(1.0 + bounce * 0.048, 1.0 - bounce * 0.105, 1.0 + bounce * 0.048))
			model = Transform3D(body.scaled(Vector3.ONE * scale_factor), Vector3(px, y, pz))
			var mb := model.basis
			buf[base] = mb.x.x; buf[base + 1] = mb.y.x; buf[base + 2] = mb.z.x; buf[base + 3] = px
			buf[base + 4] = mb.x.y; buf[base + 5] = mb.y.y; buf[base + 6] = mb.z.y; buf[base + 7] = y
			buf[base + 8] = mb.x.z; buf[base + 9] = mb.y.z; buf[base + 10] = mb.z.z; buf[base + 11] = pz
		else:
			var ca := cos(state.x) * scale_factor
			var sa := sin(state.x) * scale_factor
			model = Transform3D(Basis(Vector3(ca, 0.0, -sa), Vector3(0.0, scale_factor, 0.0), Vector3(sa, 0.0, ca)), Vector3(px, y, pz))
			buf[base] = ca; buf[base + 1] = 0.0; buf[base + 2] = sa; buf[base + 3] = px
			buf[base + 4] = 0.0; buf[base + 5] = scale_factor; buf[base + 6] = 0.0; buf[base + 7] = y
			buf[base + 8] = -sa; buf[base + 9] = 0.0; buf[base + 10] = ca; buf[base + 11] = pz
		var elevation := minf(1.0, lift)
		var planted := lift <= 0.0 and life <= 0.0 and not held
		if planted and is_shield:
			var tgt := w_target[id]
			if tgt >= 0 and tgt < unit_count:
				var fk := w_kind[tgt]
				if (fk == 0 or fk == 9) and w_hp[tgt] > 0.0 and w_lift[tgt] < 0.05 and dir.dot(w_dir[tgt]) < -0.52:
					var gap := w_pos[tgt] - p
					if gap.length_squared() < 5.29 and gap.dot(dir) > 0.12:
						elevation = -maxf(0.505, gap.length() / (stature + _sizes_p[fk]) - 0.026)
		if planted and is_hammer and attack > 0.0:
			var tgt := w_target[id]
			if tgt >= 0 and tgt < unit_count:
				var hit_at := w_pos[tgt] - (w_vel[tgt] + w_shove[tgt]) * maxf(0.0, 0.55 - attack) * swing
				elevation = -maxf(0.62, (hit_at - p).length() / stature)
		var base_var := vc[id]
		var variation := base_var
		var gait := state.y
		if is_wrestler and attack > 0.0:
			gait = _paw_target_soa(id, model, substep, gait)
		var fix := Vector2.ZERO
		var need_anchor := state.z < 0.999 or absf(dir.cross(vel)) > 0.018 or absf(angle_difference(yaw, state.x)) > 0.015 or shove.length_squared() > 0.01 or attack > 0.0 or block > 0.0
		if planted and state.z > 0.19 and gait >= 0.0 and need_anchor:
			fix = _plant_soa(id, is_horse, st_x, st_y, model, gait, state.z, attack, block)
		else:
			fp_arr[id] = Vector3.ZERO
		if planted:
			variation = _bank_soa(model, vb[id])
		var team := w_team[id]
		var code := _near_signal_soa(id, kind, team, dir, hp, held_by, attack, fix)
		var marked := id == focus or id == partner
		buf[base + 12] = code
		buf[base + 13] = -1.0 - knock if marked else knock
		buf[base + 14] = elevation
		buf[base + 15] = variation
		var cue := roundf(clampf(flash - life * 4.6, 0.0, 1.0) * 31.0) if flash > 0.0 else 0.0
		if block > 0.0 or bounce > 0.0 or flags > 0.0:
			cue += roundf(block * 31.0) * 32.0 + roundf(bounce * 31.0) * 1024.0 + flags * 32768.0
		if sway > 0.0: cue += roundf(clampf(sway, 0.0, 1.0) * 31.0) * 262144.0
		if held: cue += 8388608.0
		var pace := state.z
		if planted:
			pace = _footing_soa(is_horse, st_x, st_y, model, maxf(0.0, gait), pace, attack, block, fix)
		buf[base + 16] = gait
		buf[base + 17] = pace
		buf[base + 18] = attack
		buf[base + 19] = cue
		if write_cast:
			cbuf[base] = buf[base]; cbuf[base + 1] = buf[base + 1]; cbuf[base + 2] = buf[base + 2]; cbuf[base + 3] = buf[base + 3]
			cbuf[base + 4] = buf[base + 4]; cbuf[base + 5] = buf[base + 5]; cbuf[base + 6] = buf[base + 6]; cbuf[base + 7] = buf[base + 7]
			cbuf[base + 8] = buf[base + 8]; cbuf[base + 9] = buf[base + 9]; cbuf[base + 10] = buf[base + 10]; cbuf[base + 11] = buf[base + 11]
			var scode: float
			var svar: float
			if cast_extrap:
				var vx := clampi(roundi((vel.x + shove.x) * 48.0) + 1024, 0, 2047)
				var vz := clampi(roundi((vel.y + shove.y) * 48.0) + 1024, 0, 2047)
				scode = -float(1 + vx + (vz << 11) + (team << 22) + (8388608 if (is_horse and swing < 0.3) else 0))
				svar = float(clampi(roundi(angular * 5.0) + 128, 0, 255) + (clampi(roundi(rise * 8.0) + 128, 0, 255) << 8) + vb[id])
			else:
				scode = float(team)
				svar = base_var
			cbuf[base + 12] = scode; cbuf[base + 13] = knock; cbuf[base + 14] = elevation; cbuf[base + 15] = svar
			cbuf[base + 16] = gait; cbuf[base + 17] = state.z; cbuf[base + 18] = attack; cbuf[base + 19] = cue
		base += FLOATS_PER_INST

func _fill_far_buf(kind: int, ids: PackedInt32Array, cnt: int, fbuf: PackedFloat32Array, cbuf: PackedFloat32Array, cast_offset: int, shadow_only: bool, write_cast: bool, substep: float, gpu_extrap: bool) -> void:
	var stature := _sizes_p[kind]
	var centre := (0.876 if kind == 3 else 0.715) * stature
	var stride := PI / ((0.864 if kind == 3 else 0.632) * stature)
	var is_horse := kind == 3
	var is_wrestler := kind == 14
	var has_sub := substep > 0.0
	var dt := _w_dt
	var has_dt := dt > 0.0
	var dt8 := dt * 8.0
	var damp := _w_damp
	var use_hg := _w_use_hgrid
	var hgrid := _w_hgrid
	var ground := _w_ground
	var unit_count := _w_unit_count
	var write_batch := not shadow_only
	var w_pos := _w_pos; var w_dir := _w_dir; var w_vel := _w_vel
	var w_shove := _w_shove; var w_impact := _w_impact
	var w_hp := _w_hp; var w_dead := _w_dead; var w_lift := _w_lift
	var w_rise := _w_rise; var w_action := _w_action; var w_swing := _w_swing
	var w_hit := _w_hit; var w_guard := _w_guard; var w_land := _w_land
	var w_sway := _w_sway; var w_tumble := _w_tumble; var w_spin := _w_spin
	var w_held := _w_held_by; var w_team := _w_team; var w_flags := _w_flags
	var st_arr := states; var vc := _var_cache; var vb := _var_bits
	var fbase := 0
	var cbase := cast_offset * FLOATS_PER_INST
	for i in cnt:
		var id := ids[i]
		var p := w_pos[id]
		var dir := w_dir[id]
		var vel := w_vel[id]
		var speed := vel.length()
		var hp := w_hp[id]
		var fl := w_flags[id]
		# Ultra-fast path for normal upright alive units with no active combat FX (~80-90% of large armies).
		if not has_sub and hp > 0.0 and (fl & 16) == 0:
			var px := p.x; var pz := p.y
			var y := Island.sample_grid(hgrid, px, pz) if use_hg else float(ground.call(px, pz))
			var yaw := atan2(-dir.x, -dir.y)
			var state := st_arr[id]
			if state.w == 0.0:
				state = Vector4(yaw, fposmod(id * 1.348, TAU), 0.0, 2.0)
			else:
				state.w = 2.0
			if has_dt:
				state.x = lerp_angle(state.x, yaw, damp)
			var angular := 0.0
			if speed > 0.015 or state.z > 0.0:
				var rush := minf(speed * 0.6097561, 1.0)
				state.z = move_toward(state.z, rush, dt8)
				angular = minf(22.0, speed * stride / maxf(0.18, state.z)) * (-1.0 if dir.dot(vel) < -0.2 else 1.0)
				state.y = fposmod(state.y + angular * dt, TAU)
			st_arr[id] = state
			var sx := state.x
			var ca := cos(sx) * stature
			var sa := sin(sx) * stature
			var attack := w_action[id]
			var gait := state.y
			if is_wrestler and attack > 0.0:
				var m_w := Transform3D(Basis(Vector3(ca, 0.0, -sa), Vector3(0.0, stature, 0.0), Vector3(sa, 0.0, ca)), Vector3(px, y, pz))
				gait = _paw_target_soa(id, m_w, 0.0, gait)
			var team := w_team[id]
			var code: float
			var variation: float
			if gpu_extrap:
				var vx := clampi(roundi(vel.x * 48.0) + 1024, 0, 2047)
				var vz := clampi(roundi(vel.y * 48.0) + 1024, 0, 2047)
				code = -float(1 + vx + (vz << 11) + (team << 22) + (8388608 if (is_horse and w_swing[id] < 0.3) else 0))
				variation = float(clampi(roundi(angular * 5.0) + 128, 0, 255) + 32768 + vb[id])
			else:
				code = float(team)
				variation = vc[id]
			if write_batch:
				fbuf[fbase] = ca; fbuf[fbase + 1] = 0.0; fbuf[fbase + 2] = sa; fbuf[fbase + 3] = px
				fbuf[fbase + 4] = 0.0; fbuf[fbase + 5] = stature; fbuf[fbase + 6] = 0.0; fbuf[fbase + 7] = y
				fbuf[fbase + 8] = -sa; fbuf[fbase + 9] = 0.0; fbuf[fbase + 10] = ca; fbuf[fbase + 11] = pz
				fbuf[fbase + 12] = code; fbuf[fbase + 13] = 0.0; fbuf[fbase + 14] = 0.0; fbuf[fbase + 15] = variation
				fbuf[fbase + 16] = gait; fbuf[fbase + 17] = state.z; fbuf[fbase + 18] = attack; fbuf[fbase + 19] = 0.0
			if write_cast:
				cbuf[cbase] = ca; cbuf[cbase + 1] = 0.0; cbuf[cbase + 2] = sa; cbuf[cbase + 3] = px
				cbuf[cbase + 4] = 0.0; cbuf[cbase + 5] = stature; cbuf[cbase + 6] = 0.0; cbuf[cbase + 7] = y
				cbuf[cbase + 8] = -sa; cbuf[cbase + 9] = 0.0; cbuf[cbase + 10] = ca; cbuf[cbase + 11] = pz
				cbuf[cbase + 12] = code; cbuf[cbase + 13] = 0.0; cbuf[cbase + 14] = 0.0; cbuf[cbase + 15] = variation
				cbuf[cbase + 16] = gait; cbuf[cbase + 17] = state.z; cbuf[cbase + 18] = attack; cbuf[cbase + 19] = 0.0
			fbase += FLOATS_PER_INST
			cbase += FLOATS_PER_INST
			continue
		var has_fx := (fl & 16) != 0
		var life := w_dead[id] + substep if hp <= 0.0 else 0.0
		var lift := w_lift[id] if has_fx else 0.0
		var rise := w_rise[id] if has_fx else 0.0
		var attack := w_action[id]
		var swing := w_swing[id]
		var flash := w_hit[id] if has_fx else 0.0
		var block := w_guard[id] if has_fx else 0.0
		var bounce := w_land[id] if has_fx else 0.0
		var sway := w_sway[id] if has_fx else 0.0
		var held_by := w_held[id] if has_fx else -1
		var held := held_by >= 0 and held_by < unit_count
		var turn := w_tumble[id] if has_fx else 0.0
		var shove := w_shove[id] if has_fx else Vector2.ZERO
		var flags := float(fl & 7) if life <= 0.0 else 0.0
		if held:
			var carried := _held_sample_soa(held_by, id, substep)
			p = Vector2(carried.x, carried.z)
			lift = carried.y
			turn = carried.w
		elif has_sub:
			p += (vel + shove) * substep
			if lift > 0.0 or rise > 0.0:
				lift = maxf(0.0, lift + rise * substep)
			if turn > 0.0:
				turn = minf(1.0, turn + substep * w_spin[id])
		if has_sub:
			if attack > 0.0:
				attack = maxf(0.0, attack - substep / swing)
			if life == 0.0:
				flash -= substep * 4.6
			if block > 0.0: block = maxf(0.0, block - substep * 4.0)
			if bounce > 0.0: bounce = maxf(0.0, bounce - substep * 3.4)
		var knock := smoothstep(0.012, 0.49, life) if life > 0.0 else 0.0
		var gone := smoothstep(1.57, FADE_OUT, life) if life > 1.57 else 0.0
		var scale_factor := stature * (1.0 - 0.92 * gone)
		var px := p.x; var pz := p.y
		var y := Island.sample_grid(hgrid, px, pz) if use_hg else float(ground.call(px, pz))
		y += lift + knock * (0.32 * scale_factor) - 0.22 * gone
		var yaw := atan2(-dir.x, -dir.y)
		var state := st_arr[id]
		if state.w == 0.0:
			state = Vector4(yaw, fposmod(id * 1.348, TAU), 0.0, 2.0)
		state.w = 2.0
		var rush := minf(speed / 1.64, 1.0) * (1.0 - knock)
		if lift > 0.0: rush *= 1.0 - smoothstep(0.0, 0.23, lift)
		if has_dt:
			state.x = lerp_angle(state.x, yaw, damp)
		var backwards := -1.0 if dir.dot(vel) < -0.2 else 1.0
		var angular := 0.0
		if speed > 0.015 or state.z > 0.0:
			state.z = move_toward(state.z, rush, dt8)
			angular = minf(22.0, speed * stride / maxf(0.18, state.z)) * backwards
			state.y = fposmod(state.y + angular * dt, TAU)
		st_arr[id] = state
		var r00: float; var r01: float; var r02: float
		var r10: float; var r11: float; var r12: float
		var r20: float; var r21: float; var r22: float
		var model: Transform3D
		var need_model := is_wrestler and attack > 0.0
		if knock > 0.0 or lift > 0.0 or flash > 0.0 or bounce > 0.0 or sway > 0.0:
			var body := Basis(Vector3.UP, state.x)
			var axis2 := w_impact[id] if has_fx else Vector2.ZERO
			if axis2.length_squared() < 0.001:
				axis2 = -dir
			var axis := Vector3(axis2.y, 0.0, -axis2.x).normalized()
			var flinch := maxf(0.0, flash) * (1.0 - block) * (1.0 - knock)
			var tilt := knock * (1.52 + 0.1 * sin(id * 5.12) - 0.17 * bounce) + minf(0.96, lift) * 0.49 * (1.0 - knock)
			tilt += flinch * 0.17 + (sway * 0.26 - bounce * 0.14) * (1.0 - knock)
			if held:
				tilt = 0.0
			elif turn > 0.0:
				tilt *= 1.0 - 0.94 * sin(turn * PI)
			body = Basis(axis, tilt) * body * Basis(Vector3.UP, knock * 0.67 * sin(id * 4.15))
			if turn > 0.0 or held:
				var spin := Basis(axis, TAU * turn)
				var pivot := Vector3.UP * centre
				var delta := pivot - spin * pivot
				px += delta.x; pz += delta.z; y += delta.y
				body = spin * body
			if knock > 0.0:
				y += sin(knock * PI) * 0.072 * scale_factor
			elif bounce > 0.0:
				body = body.scaled(Vector3(1.0 + bounce * 0.048, 1.0 - bounce * 0.105, 1.0 + bounce * 0.048))
			var sb := body.scaled(Vector3.ONE * scale_factor)
			r00 = sb.x.x; r01 = sb.y.x; r02 = sb.z.x
			r10 = sb.x.y; r11 = sb.y.y; r12 = sb.z.y
			r20 = sb.x.z; r21 = sb.y.z; r22 = sb.z.z
			if need_model:
				model = Transform3D(sb, Vector3(px, y, pz))
		else:
			var ca := cos(state.x) * scale_factor
			var sa := sin(state.x) * scale_factor
			r00 = ca; r01 = 0.0; r02 = sa
			r10 = 0.0; r11 = scale_factor; r12 = 0.0
			r20 = -sa; r21 = 0.0; r22 = ca
			if need_model:
				model = Transform3D(Basis(Vector3(ca, 0.0, -sa), Vector3(0.0, scale_factor, 0.0), Vector3(sa, 0.0, ca)), Vector3(px, y, pz))
		var elevation := minf(1.0, lift)
		var gait := state.y
		if need_model:
			gait = _paw_target_soa(id, model, substep, gait)
		var team := w_team[id]
		var code: float
		var variation: float
		if gpu_extrap:
			var vx := clampi(roundi((vel.x + shove.x) * 48.0) + 1024, 0, 2047)
			var vz := clampi(roundi((vel.y + shove.y) * 48.0) + 1024, 0, 2047)
			code = -float(1 + vx + (vz << 11) + (team << 22) + (8388608 if (is_horse and swing < 0.3) else 0))
			variation = float(clampi(roundi(angular * 5.0) + 128, 0, 255) + (clampi(roundi(rise * 8.0) + 128, 0, 255) << 8) + vb[id])
		else:
			code = float(team)
			variation = vc[id]
		var cue := roundf(clampf(flash - life * 4.6, 0.0, 1.0) * 31.0) if flash > 0.0 else 0.0
		if block > 0.0 or bounce > 0.0 or flags > 0.0:
			cue += roundf(block * 31.0) * 32.0 + roundf(bounce * 31.0) * 1024.0 + flags * 32768.0
		if sway > 0.0: cue += roundf(clampf(sway, 0.0, 1.0) * 31.0) * 262144.0
		if held: cue += 8388608.0
		if write_batch:
			fbuf[fbase] = r00; fbuf[fbase + 1] = r01; fbuf[fbase + 2] = r02; fbuf[fbase + 3] = px
			fbuf[fbase + 4] = r10; fbuf[fbase + 5] = r11; fbuf[fbase + 6] = r12; fbuf[fbase + 7] = y
			fbuf[fbase + 8] = r20; fbuf[fbase + 9] = r21; fbuf[fbase + 10] = r22; fbuf[fbase + 11] = pz
			fbuf[fbase + 12] = code; fbuf[fbase + 13] = knock; fbuf[fbase + 14] = elevation; fbuf[fbase + 15] = variation
			fbuf[fbase + 16] = gait; fbuf[fbase + 17] = state.z; fbuf[fbase + 18] = attack; fbuf[fbase + 19] = cue
		if write_cast:
			cbuf[cbase] = r00; cbuf[cbase + 1] = r01; cbuf[cbase + 2] = r02; cbuf[cbase + 3] = px
			cbuf[cbase + 4] = r10; cbuf[cbase + 5] = r11; cbuf[cbase + 6] = r12; cbuf[cbase + 7] = y
			cbuf[cbase + 8] = r20; cbuf[cbase + 9] = r21; cbuf[cbase + 10] = r22; cbuf[cbase + 11] = pz
			cbuf[cbase + 12] = code; cbuf[cbase + 13] = knock; cbuf[cbase + 14] = elevation; cbuf[cbase + 15] = variation
			cbuf[cbase + 16] = gait; cbuf[cbase + 17] = state.z; cbuf[cbase + 18] = attack; cbuf[cbase + 19] = cue
		fbase += FLOATS_PER_INST
		cbase += FLOATS_PER_INST

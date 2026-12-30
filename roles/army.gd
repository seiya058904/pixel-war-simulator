extends Node3D

const Figure = preload("res://roles/figurine.gd")
const Motion = preload("res://roles/dance.gdshader")
const Shade = preload("res://roles/shade.gd")
const Distant = preload("res://roles/distant.gdshader")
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

static var shapes := {}
static var palette: ImageTexture
var groups := {}
var materials := {}
var shade_groups := {}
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
var _hybrid_near: Array[Array] = []
var _offscreen_shade: Array[Array] = []
var states := PackedVector4Array()
var footprints := PackedVector3Array()
var _var_cache := PackedFloat32Array()
var _var_bits := PackedInt32Array()
var slots: Array[Array] = []
var last_clock := -1.0
var first_actor := 0
var detail_range := 19.0
var focus_uid := -1
var focus_partner := -1
const FADE_OUT := 2.45 # The simulation advances fallen spirits for 2.50 s.

func reset_session() -> void:
	cached_tick = -1.0
	_hybrid_tick = -1.0
	states.clear()
	footprints.clear()

static func _fast_height(bounds: Vector4, shear: float, wave: float, x: float, z: float) -> float:
	var dx := absf(x - z * shear)
	var dz := absf(z)
	var shore := maxf(maxf(bounds.x - dx, dx - bounds.y), maxf(bounds.z - dz, dz - bounds.w))
	var ford := 1.0 - smoothstep(-0.75, 0.86, shore)
	var swell := 0.12 * sin(0.36 * x + 0.29 * z) * cos(0.29 * z - 0.41 * x) + 0.13 * cos(0.31 * z + 0.11 * x)
	return swell + 0.48 * smoothstep(10.0, 25.0, absf(x)) + wave * sin(0.39 * z) - ford * 0.16

# One kinematic arc drives both the recipient and the wrestler's targets at
# *the same* sub-tick. Start from the simulation's constrained position so
# clamping beside a rock or at a boundary is retained at t=0.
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

# Sign distinguishes an active grasp from the ordinary positive gait phase.
# The thrower is planted while grasping. -0.5 is the over-shoulder follow-through.
static func _paw_target(bear: Battle.Unit, units: Array, model: Transform3D, ground: Callable, substep: float, phase: float) -> float:
	if bear.threw:
		return -.5
	var captured := bear.grip >= 0
	var uid := bear.grip if captured else bear.target
	if uid < 0 or uid >= units.size() or not units[uid] is Battle.Unit:
		return phase
	var target: Battle.Unit = units[uid]
	if not captured and (bear.action < .66 or target.kind==7 or target.hp<=.0 or target.lift>.1 or target.pos.distance_squared_to(bear.pos)>3.24):
		return phase
	var point := _held_sample(bear,target,substep if captured else .0)
	var centre: float = (.876 if target.kind==3 else .715)*SIZES[target.kind]
	var aim := model.affine_inverse() * Vector3(point.x,ground.call(point.x,point.z)+point.y+centre,point.z)
	var x := clampi(roundi(aim.x/.016)+32,0,63)
	var y := clampi(roundi(aim.y*100.),0,255)
	var z := clampi(roundi(aim.z*100.)+185,0,255)
	var width := 3 if target.kind in [3,14] else (2 if target.kind==9 else (0 if target.kind==13 else 1))
	return -float(1+x+(y<<6)+(z<<14)+(width<<22))

# During support the sole moves back linearly at the actor's forward speed.
# During swing the boot eases through the return path. Keep this curve in
# step with stride_z in dance.gdshader, including the braced lead foot.
static func _sole(kind: int, leg: int, phase: float, pace: float, attack: float, brace: float) -> Vector3:
	var horse := kind==3
	var side := -1. if leg%2==0 else 1.
	var u := fposmod(phase/PI+(1. if leg==1 or leg==2 else .0),2.)
	var wave := u*2.-1. if u<1. else 1.-2.*smoothstep(1.,2.,u)
	if horse:
		return Vector3(side*.214,.0,(.427 if leg<=1 else -.316)+.432*pace*wave-.036)
	var ready := smoothstep(.0,.255,1.-attack)-smoothstep(.598,.998,1.-attack)
	var stance: Vector3 = STANCE[kind]
	var spread := stance.x*(1.-.72*pace)+.042*ready+.048*brace
	var lead := stance.y*(1.-pace)+(.087 if stance.y>.0 else -.087)*ready-.062*brace
	return Vector3(side*(.177+spread),.0,.316*pace*wave+side*lead-.037)

# Only the detailed models query individual foot heights. A negative value
# in the pace channel stores either two 8-bit boots or four 5-bit hooves.
static func _footing(kind: int, model: Transform3D, phase: float, pace: float, attack: float, brace: float, ground: Callable, correction:=Vector2.ZERO) -> float:
	var horse := kind==3
	var mask := 31 if horse else 255
	var quantum := .009 if horse else .0015
	var bits := roundi(15.*pace if horse else 255.*pace)
	for leg in (4 if horse else 2):
		var local:=_sole(kind,leg,phase,pace,attack,brace)
		if fposmod(phase/PI+(1. if leg==1 or leg==2 else .0),2.)<1.:
			local+=Vector3(correction.x,.0,correction.y)
		var foot := model * local
		var delta: float = (ground.call(foot.x,foot.z)-foot.y)/maxf(.45,model.basis.y.y)
		var byte := clampi(roundi(delta/quantum)+(mask+1)/2,0,mask)
		bits = (bits << (5 if horse else 8)) | byte
	return -float(bits+1)

# Track the active support foot (diagonal pair on a mount) in world XZ.
# The correction eases away before toe-off and has a finite reach. A shove
# can therefore slide a boot rather than leaving it behind on the ground.
func _plant(id:int,kind:int,model:Transform3D,phase:float,pace:float,attack:float,brace:float)->Vector2:
	var leg:=0 if phase<PI else 1
	var world:=model*_sole(kind,leg,phase,pace,attack,brace)
	var anchor:=footprints[id]
	if anchor.y!=leg+1:
		footprints[id]=Vector3(world.x,leg+1,world.z)
		return Vector2.ZERO
	var error:=model.basis.inverse()*Vector3(anchor.x-world.x,.0,anchor.z-world.z)
	var t:=fposmod(phase/PI,1.)
	var load:=smoothstep(.0,.14,t)-smoothstep(.81,1.,t)
	var shift:=Vector2(error.x,error.z).limit_length(.213)*load*smoothstep(.19,.72,pace)
	return Vector2(roundf(shift.x*256.),roundf(shift.y*256.))/256.

# A detail-only colour channel carries the support correction, signed
# impact direction, shield preparation and alternating stroke. All are
# functions of the sampled fight, not animation clips on a separate timer.
static func _near_signal(u:Battle.Unit,units:Array,fix:Vector2)->float:
	var hit_axis:=clampi(roundi(u.dir.cross(u.impact_dir)*7.)+8,1,15)
	var prepare:=0
	if u.kind==0 or u.kind==1 or u.kind==9:
		if u.target>=0 and u.target<units.size() and u.hp>.0 and u.held_by<0 and u.stun<=.0:
			var incoming:Battle.Unit=units[u.target]
			if incoming.target==u.uid and incoming.action>.28 and incoming.action<.94 and incoming.hp>.0 and incoming.team!=u.team:
				var delta:Vector2=incoming.pos-u.pos
				if delta.length_squared()<10.56 and delta.dot(u.dir)>.24:
					prepare=roundi(15.*(smoothstep(.28,.53,incoming.action)-smoothstep(.61,.94,incoming.action)))
	var variant:=(u.attacks+int(u.action>.55))&1
	var x:=clampi(roundi(fix.x*256.)+64,0,127)
	var z:=clampi(roundi(fix.y*256.)+64,0,127)
	return float(u.team+(x<<1)+(z<<8)+(hit_axis<<15)+(prepare<<19)+(variant<<23))

# Measure a small local tangent at the root. The packed angles orient each
# sole about its own height sample, also compensating for a tilting body.
static func _bank(model: Transform3D, ground: Callable, seed_value: float) -> float:
	var across := model * Vector3(.21,.0,.0)
	var along := model * Vector3(.0,.0,.21)
	var unit := .21*maxf(.45,model.basis.y.y)
	var roll := atan((ground.call(across.x,across.z)-across.y)/unit)
	var pitch := atan((along.y-ground.call(along.x,along.z))/unit)
	var x := clampi(roundi(roll*256.)+128,0,255)
	var z := clampi(roundi(pitch*256.)+128,0,255)
	return -float(1+x+(z<<8)+(roundi(seed_value*255.)<<16))

func _batch(slot: int, shadow := false) -> MultiMesh:
	var lookup:=shade_groups if shadow else groups
	if lookup.has(slot):
		return lookup[slot]
	var kind := slot % type_count
	var key:=slot+type_count if shadow else slot
	if not shapes.has(key):
		shapes[key] = Shade.new().make(kind) if shadow else Figure.new().make(kind, slot < type_count)
	if not materials.has(slot):
		if not palette:
			palette = Figure.palette()
		var mat := ShaderMaterial.new()
		mat.shader = Motion if slot < type_count else Distant
		mat.set_shader_parameter("palette", palette)
		mat.set_shader_parameter("kind", kind)
		mat.set_shader_parameter("stance", STANCE[kind])
		if slot >= type_count:
			mat.set_shader_parameter("strike_rate",1./float(Battle.SWING[kind]))
		materials[slot] = mat
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = shapes[key]
	batch.custom_aabb = AABB(Vector3(-30.0, -4.0, -20.0), Vector3(60.0, 28.0, 40.0))
	node.multimesh = batch
	node.material_override = materials[slot]
	node.extra_cull_margin = 2.5
	if shadow:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif slot>=type_count:
		far_nodes[slot]=node
		if compact_shadows:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		near_nodes[slot]=node
		if compact_shadows:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	lookup[slot] = batch
	return batch

func _caster_mode(compact:bool)->void:
	if compact==compact_shadows:return
	compact_shadows=compact
	var setting := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if compact else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for node:MultiMeshInstance3D in near_nodes.values():
		node.cast_shadow=setting
	for node:MultiMeshInstance3D in far_nodes.values():
		node.cast_shadow=setting
	if not compact:
		for m:MultiMesh in shade_groups.values():m.visible_instance_count=0

# At high altitude a view change cannot promote any unit into the detailed
# ring. Supply one pose per logic tick and advance between ticks in the
# vertex shader, including horizontal knockback, rise, gait and attack.
# Encode 11+11+1+1 and 8+8+8 bits in two float32 channels. The colour of
# an ordinary instance is nonnegative, so the shader can tell the two apart.
static func _motion(team:int,vel:Vector2,short_swing:bool)->float:
	var x:=clampi(roundi(vel.x*48.)+1024,0,2047)
	var z:=clampi(roundi(vel.y*48.)+1024,0,2047)
	return -float(1+x+(z<<11)+(team<<22)+(8388608 if short_swing else 0))

static func _cadence(variation:float,angular:float,rise:float)->float:
	var walk:=clampi(roundi(angular*5.)+128,0,255)
	var vertical:=clampi(roundi(rise*8.)+128,0,255)
	return float(walk+(vertical<<8)+(roundi(variation*255.)<<16))

static func _opponent(uid:int,units:Array)->int:
	if uid<0 or uid>=units.size():return -1
	var fighter:Battle.Unit=units[uid]
	if fighter.hp<=0. or fighter.target<0 or fighter.target>=units.size():return -1
	var foe:Battle.Unit=units[fighter.target]
	if foe.team==fighter.team or foe.hp<=0. or foe.pos.distance_squared_to(fighter.pos)>10.24:return -1
	return fighter.target

static func _subject(uid:int,units:Array,view:Transform3D,ground:Callable,dt:float)->Vector4:
	if uid<0 or uid>=units.size():return Vector4.ZERO
	var u:Battle.Unit=units[uid]
	if u.dead_time>1.65:return Vector4.ZERO
	var point:=u.pos+(u.vel+u.shove)*dt
	var height:float=ground.call(point.x,point.y)
	var scale_factor:float=SIZES[u.kind]
	height+=maxf(.0,u.lift+u.rise*dt)+lerpf(.856 if u.kind!=3 else 1.14,.36,smoothstep(.02,.49,u.dead_time))*scale_factor
	var v:=view*Vector3(point.x,height,point.y)
	if v.z>=-.45 or v.z< -19.:return Vector4.ZERO
	return Vector4(v.x,v.y,-v.z,.79*scale_factor)

func _uniforms(clock:float,dt:float,first:Vector4,second:Vector4)->void:
	var sub_changed := first != _last_sub_a or second != _last_sub_b
	_last_sub_a = first
	_last_sub_b = second
	for slot:int in materials:
		var mat:ShaderMaterial=materials[slot]
		mat.set_shader_parameter(&"clock",clock)
		if slot>=type_count:
			mat.set_shader_parameter(&"sample_offset",dt)
		elif sub_changed:
			mat.set_shader_parameter(&"subject_a",first)
			mat.set_shader_parameter(&"subject_b",second)

func sync(units: Array, clock: float, ground: Callable, substep := .0, fixed_step := false, session_id := -1, island_id := -1) -> void:
	# Extrapolate at most one fixed tick. This only affects the rendered
	# transform, never movement, contact or target selection in the simulator.
	substep = clampf(substep,.0,1.0/30.)
	var first: int = session_id if session_id >= 0 else (0 if units.is_empty() else units[0].get_instance_id())
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position if cam else Vector3.ZERO
	var cam_fwd := -cam.global_basis.z if cam else Vector3.FORWARD
	var coarse:=fixed_step and units.size()>=128 and eye.y>=detail_range+1.
	var shade:=units.size()>=128 and cast_shadows
	var offset:=substep if (coarse or (fixed_step and units.size()>=128)) else .0
	if coarse and cached_tick==clock and states.size()>=units.size() and first_actor==first and cached_size==units.size() and shade==compact_shadows:
		_uniforms(clock+substep,substep,Vector4.ZERO,Vector4.ZERO)
		return
	var use_fast_h := island_id >= 0 and island_id < Field.FORDS.size()
	var h_bounds: Vector4 = Field.FORDS[island_id] if use_fast_h else Vector4.ZERO
	var h_shear: float = float(Field.SHEAR[island_id]) if use_fast_h else 0.0
	var h_wave: float = float(Island.WAVES[island_id]) if use_fast_h else 0.0
	var hybrid_reuse := (not coarse and fixed_step and units.size()>=128
		and _hybrid_tick==clock and _hybrid_size==units.size()
		and first_actor==first and shade==compact_shadows
		and states.size()>=units.size()
		and eye.distance_squared_to(_hybrid_eye)<2.25 and cam_fwd.dot(_hybrid_fwd)>0.992)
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
		var damp_h := 1.0 - exp(-26.0 * dt_h)
		for slot in type_count:
			var near_list: Array = _hybrid_near[slot]
			if near_list.is_empty():
				continue
			_write_near_batch(slot, near_list, units, ground, substep, dt_h, damp_h, partner_h, use_fast_h, h_bounds, h_shear, h_wave, null, false)
		_uniforms(sub_clock, substep, subject_a_h, subject_b_h)
		return
	_caster_mode(shade)
	cached_tick=clock if coarse else -1.
	cached_size=units.size()
	var hybrid_mode := not coarse and fixed_step and units.size()>=128
	var tick_clock := clock
	if coarse:substep=.0
	clock += substep
	var dt := clampf(clock - last_clock, 0.0, .1)
	if clock+offset < last_clock or clock-last_clock>.36 or first!=first_actor:
		# A seek, redeployment or compendium swap may reuse the same UID.
		# Never inherit the previous unit's stride or heading.
		states.clear()
		_hybrid_tick = -1.0
	if states.is_empty() or coarse:
		footprints.clear()
	first_actor=first
	last_clock = clock
	var subject_a:=Vector4.ZERO
	var subject_b:=Vector4.ZERO
	var partner:=focus_partner
	if not coarse and cam and focus_uid>=0:
		var view:=cam.global_transform.affine_inverse()
		subject_a=_subject(focus_uid,units,view,ground,substep)
		# Keep the opposing shield visible even when it stands between the
		# camera and the selected fighter. Explicit replay pairs take priority.
		if partner<0 and subject_a.w>0.:partner=_opponent(focus_uid,units)
		subject_b=_subject(partner,units,view,ground,substep)
	# Reuse the bucket storage. Unit IDs are stable and dense for a match
	# (including summons). Zero W denotes a never-rendered pose.
	if slots.is_empty():
		for i in type_count*2:
			slots.append([])
		for i in type_count:
			_offscreen_shade.append([])
			_hybrid_near.append([])
	var unit_count := units.size()
	if states.size() < unit_count:
		states.resize(unit_count)
	if not coarse and footprints.size() < unit_count:
		footprints.resize(unit_count)
	if _var_cache.size() < unit_count:
		var old_len := _var_cache.size()
		_var_cache.resize(unit_count)
		_var_bits.resize(unit_count)
		for vid in range(old_len, unit_count):
			var bv := fposmod(vid * .618, 1.)
			_var_cache[vid] = bv
			_var_bits[vid] = roundi(bv * 255.) << 16
	var states_len := states.size()
	var fp_len := footprints.size()
	var vc_len := _var_cache.size()
	if coarse:
		for u:Battle.Unit in units:
			if u.hp <= 0.0 and u.dead_time >= FADE_OUT:
				continue
			var uid: int = u.uid
			if uid >= states_len:
				states_len = uid + 1
				states.resize(states_len)
			if uid >= vc_len:
				var old_vc := vc_len
				vc_len = uid + 1
				_var_cache.resize(vc_len)
				_var_bits.resize(vc_len)
				for vid in range(old_vc, vc_len):
					var bv := fposmod(vid * .618, 1.)
					_var_cache[vid] = bv
					_var_bits[vid] = roundi(bv * 255.) << 16
			slots[type_count + u.kind].append(u)
	else:
		var eye_x := eye.x
		var eye_z := eye.z
		var eye_y2 := eye.y * eye.y
		var close2 := detail_range * detail_range
		var fringe2 := (detail_range + .9) * (detail_range + .9)
		# Frustum cull visible instances (with 5.5m margin for smooth 1/30s orbits)
		# while routing off-screen units to shadow-only casters so shadows never pop.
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
		for u:Battle.Unit in units:
			if u.hp <= 0.0 and u.dead_time >= FADE_OUT:
				continue
			var uid: int = u.uid
			if uid >= states_len:
				states_len = uid + 1
				states.resize(states_len)
			if uid >= fp_len:
				fp_len = uid + 1
				footprints.resize(fp_len)
			if uid >= vc_len:
				var old_vc := vc_len
				vc_len = uid + 1
				_var_cache.resize(vc_len)
				_var_bits.resize(vc_len)
				for vid in range(old_vc, vc_len):
					var bv := fposmod(vid * .618, 1.)
					_var_cache[vid] = bv
					_var_bits[vid] = roundi(bv * 255.) << 16
			var ux := u.pos.x
			var uz := u.pos.y
			if use_frustum:
				var uy := u.lift + 1.0
				if (p0x * ux + p0y * uy + p0z * uz > p0d
					or p1x * ux + p1y * uy + p1z * uz > p1d
					or p2x * ux + p2y * uy + p2z * uz > p2d
					or p3x * ux + p3y * uy + p3z * uz > p3d
					or p4x * ux + p4y * uy + p4z * uz > p4d
					or p5x * ux + p5y * uy + p5z * uz > p5d):
					footprints[uid] = Vector3.ZERO
					if shade: _offscreen_shade[u.kind].append(u)
					continue
			var dx := eye_x - ux
			var dz := eye_z - uz
			var distance := dx * dx + dz * dz + eye_y2
			# Retain the detailed figure over a small fringe. This keeps bobbing
			# heads and orbiting cameras from toggling meshes every other frame.
			var far := distance > close2
			if far and distance < fringe2:
				far = states[uid].w != 1.
			if far: footprints[uid] = Vector3.ZERO
			slots[u.kind + (type_count if far else 0)].append(u)
	var damp := 1.-exp(-26.*dt)
	var far_gpu_extrap := coarse or hybrid_mode
	var far_sub := 0.0 if far_gpu_extrap else substep
	for kind in type_count:
		var far_slot := type_count + kind
		var near_units: Array = slots[kind]
		var far_units: Array = slots[far_slot]
		var off_units: Array = _offscreen_shade[kind]
		if hybrid_mode:
			_hybrid_near[kind].assign(near_units)
		var total_cast := near_units.size() + far_units.size() + off_units.size()
		var caster: MultiMesh = null
		if shade and total_cast > 0:
			caster = _batch(far_slot, true)
			if caster.instance_count < total_cast:
				caster.instance_count = maxi(8, ceili(total_cast * 1.33))
			if caster.visible_instance_count != total_cast:
				caster.visible_instance_count = total_cast
		elif shade_groups.has(far_slot) and shade_groups[far_slot].visible_instance_count != 0:
			shade_groups[far_slot].visible_instance_count = 0
		# Single-pass pose write: every unit's pose is computed exactly ONCE.
		if near_units.is_empty():
			if groups.has(kind) and groups[kind].visible_instance_count != 0:
				groups[kind].visible_instance_count = 0
		else:
			_write_near_batch(kind, near_units, units, ground, substep, dt, damp, partner, use_fast_h, h_bounds, h_shear, h_wave, caster, far_gpu_extrap)
		var cast_off := near_units.size()
		near_units.clear()
		if far_units.is_empty():
			if groups.has(far_slot) and groups[far_slot].visible_instance_count != 0:
				groups[far_slot].visible_instance_count = 0
		else:
			_write_far_batch(far_slot, far_units, units, ground, far_sub, dt, damp, far_gpu_extrap, false, use_fast_h, h_bounds, h_shear, h_wave, caster, cast_off)
		cast_off += far_units.size()
		far_units.clear()
		if not off_units.is_empty():
			if caster:
				_write_far_batch(far_slot, off_units, units, ground, 0.0, dt, damp, far_gpu_extrap, true, use_fast_h, h_bounds, h_shear, h_wave, caster, cast_off)
			off_units.clear()
	if hybrid_mode:
		_hybrid_tick = tick_clock
		_hybrid_size = units.size()
		_hybrid_eye = eye
		_hybrid_fwd = cam_fwd
	else:
		_hybrid_tick = -1.0
	_uniforms(tick_clock + offset if far_gpu_extrap else clock, offset, subject_a, subject_b)

func _write_near_batch(slot: int, set_of_units: Array, units: Array, ground: Callable, substep: float, dt: float, damp: float, partner: int, use_fast_h: bool, h_bounds: Vector4, h_shear: float, h_wave: float, caster: MultiMesh, cast_extrap: bool) -> void:
	var batch := _batch(slot)
	var cnt := set_of_units.size()
	if batch.instance_count < cnt:
		batch.instance_count = maxi(8, ceili(cnt * 1.33))
	if batch.visible_instance_count != cnt:
		batch.visible_instance_count = cnt
	var kind: int = slot
	var stature: float = SIZES[kind]
	var centre := (.876 if kind == 3 else .715) * stature
	var stride: float = PI / ((.864 if kind == 3 else .632) * stature)
	var bx0 := h_bounds.x; var bx1 := h_bounds.y; var bz0 := h_bounds.z; var bz1 := h_bounds.w
	var has_wave := h_wave != 0.0
	var is_horse := kind == 3
	var is_wrestler := kind == 14
	var is_shield := kind == 0 or kind == 9
	var is_hammer := kind == 7
	var dt8 := dt * 8.0
	var unit_count := units.size()
	for i in cnt:
		var u: Battle.Unit = set_of_units[i]
		var id: int = u.uid
		var p: Vector2 = u.pos
		var dir: Vector2 = u.dir
		var vel: Vector2 = u.vel
		var speed := vel.length()
		var life: float = u.dead_time + substep if u.hp <= .0 else .0
		var lift: float = u.lift
		var attack: float = u.action
		var flash: float = u.hit
		var block: float = u.guard
		var bounce: float = u.land
		var held: bool = u.held_by >= 0 and u.held_by < unit_count
		var sway: float = u.sway
		var turn: float = u.tumble
		var flags := 0.
		if life <= .0:
			if u.frost > .0: flags += 1.
			if u.rally > .0: flags += 2.
			if u.armed > .0: flags += 4.
		if held:
			var carried := _held_sample(units[u.held_by], u, substep)
			p = Vector2(carried.x, carried.z)
			lift = carried.y
			turn = carried.w
		elif substep > .0:
			p += (vel + u.shove) * substep
			if lift > .0 or u.rise > .0:
				lift = maxf(.0, lift + u.rise * substep)
			if turn > .0:
				turn = minf(1., turn + substep * u.spin_rate)
		if substep > .0:
			if attack > .0:
				attack = maxf(.0, attack - substep / u.swing)
			if life == .0:
				flash -= substep * 4.6
			if block > .0: block = maxf(.0, block - substep * 4.)
			if bounce > .0: bounce = maxf(.0, bounce - substep * 3.4)
		var knock := smoothstep(.012, .49, life) if life > .0 else .0
		var gone := smoothstep(1.57, FADE_OUT, life) if life > 1.57 else .0
		var scale_factor := stature * (1.0 - .92 * gone)
		var px := p.x; var pz := p.y
		var y: float
		if use_fast_h:
			var adx := absf(px - pz * h_shear)
			var adz := absf(pz)
			var shore := maxf(maxf(bx0 - adx, adx - bx1), maxf(bz0 - adz, adz - bz1))
			var ford := 1.0 - smoothstep(-0.75, 0.86, shore)
			y = 0.12 * sin(0.36 * px + 0.29 * pz) * cos(0.29 * pz - 0.41 * px) + 0.13 * cos(0.31 * pz + 0.11 * px) + 0.48 * smoothstep(10.0, 25.0, absf(px)) - ford * 0.16
			if has_wave: y += h_wave * sin(0.39 * pz)
		else:
			y = ground.call(px, pz)
		y += lift + knock * (.32 * scale_factor) - .22 * gone
		var yaw := atan2(-dir.x, -dir.y)
		var state := states[id]
		if state.w == .0:
			state = Vector4(yaw, fposmod(id * 1.348, TAU), .0, 1.0)
		state.w = 1.0
		var rush := minf(speed / 1.64, 1.) * (1. - knock)
		if lift > .0: rush *= 1. - smoothstep(.0, .23, lift)
		if dt > 0.0:
			state.x = lerp_angle(state.x, yaw, damp)
		var backwards := -1.0 if dir.dot(vel) < -.2 else 1.0
		var angular := .0
		if speed > .015 or state.z > .0:
			state.z = move_toward(state.z, rush, dt8)
			angular = minf(22., speed * stride / maxf(.18, state.z)) * backwards
			state.y = fposmod(state.y + angular * dt, TAU)
		states[id] = state
		var model: Transform3D
		if knock > .0 or lift > .0 or flash > .0 or bounce > .0 or sway > .0:
			var body := Basis(Vector3.UP, state.x)
			var axis2: Vector2 = u.impact_dir
			if axis2.length_squared() < .001:
				axis2 = -dir
			var axis := Vector3(axis2.y, 0, -axis2.x).normalized()
			var flinch := maxf(.0, flash) * (1. - block) * (1. - knock)
			var tilt := knock * (1.52 + .1 * sin(id * 5.12) - .17 * bounce) + minf(.96, lift) * .49 * (1. - knock)
			tilt += flinch * .17 + (sway * .26 - bounce * .14) * (1. - knock)
			if held:
				tilt = .0
			elif turn > .0:
				tilt *= 1. - .94 * sin(turn * PI)
			body = Basis(axis, tilt) * body * Basis(Vector3.UP, knock * .67 * sin(id * 4.15))
			if turn > .0 or held:
				var spin := Basis(axis, TAU * turn)
				var pivot := Vector3.UP * centre
				var delta := pivot - spin * pivot
				px += delta.x
				pz += delta.z
				y += delta.y
				body = spin * body
			if knock > .0:
				y += sin(knock * PI) * .072 * scale_factor
			elif bounce > .0:
				body = body.scaled(Vector3(1. + bounce * .048, 1. - bounce * .105, 1. + bounce * .048))
			model = Transform3D(body.scaled(Vector3.ONE * scale_factor), Vector3(px, y, pz))
		else:
			var ca := cos(state.x) * scale_factor
			var sa := sin(state.x) * scale_factor
			model = Transform3D(Basis(Vector3(ca, 0.0, -sa), Vector3(0.0, scale_factor, 0.0), Vector3(sa, 0.0, ca)), Vector3(px, y, pz))
		batch.set_instance_transform(i, model)
		var elevation := minf(1., lift)
		var planted := lift <= .0 and life <= .0 and not held
		if planted and is_shield and u.target >= 0 and u.target < unit_count:
			var foe: Battle.Unit = units[u.target]
			if (foe.kind == 0 or foe.kind == 9) and foe.hp > .0 and foe.lift < .05 and dir.dot(foe.dir) < -.52:
				var gap: Vector2 = foe.pos - p
				if gap.length_squared() < 5.29 and gap.dot(dir) > .12:
					elevation = -maxf(.505, gap.length() / (stature + float(SIZES[foe.kind])) - .026)
		if planted and is_hammer and attack > .0 and u.target >= 0 and u.target < unit_count:
			var foe: Battle.Unit = units[u.target]
			var hit_at := foe.pos - (foe.vel + foe.shove) * maxf(.0, .55 - attack) * u.swing
			elevation = -maxf(.62, (hit_at - p).length() / stature)
		var base_var: float = _var_cache[id]
		var variation := base_var
		var gait := state.y
		if is_wrestler and attack > .0:
			gait = _paw_target(u, units, model, ground, substep, gait)
		var fix := Vector2.ZERO
		var need_anchor := state.z < .999 or absf(dir.cross(vel)) > .018 or absf(angle_difference(yaw, state.x)) > .015 or u.shove.length_squared() > .01 or attack > .0 or block > .0
		if planted and state.z > .19 and gait >= .0 and need_anchor:
			fix = _plant(id, kind, model, gait, state.z, attack, block)
		else:
			footprints[id] = Vector3.ZERO
		if planted:
			variation = _bank(model, ground, variation)
		var code := _near_signal(u, units, fix)
		var marked := id == focus_uid or id == partner
		var pigment := Color(code, -1. - knock if marked else knock, elevation, variation)
		batch.set_instance_color(i, pigment)
		var cue := roundf(clampf(flash - life * 4.6, .0, 1.) * 31.) if flash > .0 else .0
		if block > .0 or bounce > .0 or flags > .0:
			cue += roundf(block * 31.) * 32. + roundf(bounce * 31.) * 1024. + flags * 32768.
		if sway > .0: cue += roundf(clampf(sway, 0., 1.) * 31.) * 262144.
		if held: cue += 8388608.
		var pace := state.z
		if planted:
			pace = _footing(kind, model, maxf(.0, gait), pace, attack, block, ground, fix)
		batch.set_instance_custom_data(i, Color(gait, pace, attack, cue))
		if caster:
			var scode: float
			var svar: float
			if cast_extrap:
				var vx := clampi(roundi((vel.x + u.shove.x) * 48.) + 1024, 0, 2047)
				var vz := clampi(roundi((vel.y + u.shove.y) * 48.) + 1024, 0, 2047)
				scode = -float(1 + vx + (vz << 11) + (u.team << 22) + (8388608 if (is_horse and u.swing < .3) else 0))
				svar = float(clampi(roundi(angular * 5.) + 128, 0, 255) + (clampi(roundi(u.rise * 8.) + 128, 0, 255) << 8) + _var_bits[id])
			else:
				scode = float(u.team)
				svar = base_var
			caster.set_instance_transform(i, model)
			caster.set_instance_color(i, Color(scode, knock, elevation, svar))
			caster.set_instance_custom_data(i, Color(gait, state.z, attack, cue))

func _write_far_batch(slot: int, set_of_units: Array, units: Array, ground: Callable, substep: float, dt: float, damp: float, gpu_extrap: bool, shadow_only: bool, use_fast_h: bool, h_bounds: Vector4, h_shear: float, h_wave: float, caster: MultiMesh, cast_offset: int) -> void:
	var batch: MultiMesh = null
	var cnt := set_of_units.size()
	if not shadow_only:
		batch = _batch(slot, false)
		if batch.instance_count < cnt:
			batch.instance_count = maxi(8, ceili(cnt * 1.33))
		if batch.visible_instance_count != cnt:
			batch.visible_instance_count = cnt
	var kind: int = slot - type_count
	var stature: float = SIZES[kind]
	var centre := (.876 if kind == 3 else .715) * stature
	var stride: float = PI / ((.864 if kind == 3 else .632) * stature)
	var bx0 := h_bounds.x; var bx1 := h_bounds.y; var bz0 := h_bounds.z; var bz1 := h_bounds.w
	var has_wave := h_wave != 0.0
	var is_horse := kind == 3
	var is_wrestler := kind == 14
	var has_sub := substep > .0
	var has_dt := dt > .0
	var dt8 := dt * 8.0
	var unit_count := units.size()
	var has_batch := batch != null
	var has_caster := caster != null
	for i in cnt:
		var u: Battle.Unit = set_of_units[i]
		var id: int = u.uid
		var p: Vector2 = u.pos
		var dir: Vector2 = u.dir
		var vel: Vector2 = u.vel
		var speed := vel.length()
		var hp: float = u.hp
		var lift: float = u.lift
		var flash: float = u.hit
		var bounce: float = u.land
		var sway: float = u.sway
		var held_by: int = u.held_by
		# Fast path for normal alive upright units (no lift/flinch/bounce/sway/held)
		# with GPU sub-tick extrapolation (substep == 0): ~85-90% of large-battle units.
		if not has_sub and hp > .0 and lift == .0 and flash <= .0 and bounce == .0 and sway == .0 and held_by < 0:
			var px := p.x; var pz := p.y
			var y: float
			if use_fast_h:
				var adx := absf(px - pz * h_shear)
				var adz := absf(pz)
				var shore := maxf(maxf(bx0 - adx, adx - bx1), maxf(bz0 - adz, adz - bz1))
				var ford := 1.0 - smoothstep(-0.75, 0.86, shore)
				y = 0.12 * sin(0.36 * px + 0.29 * pz) * cos(0.29 * pz - 0.41 * px) + 0.13 * cos(0.31 * pz + 0.11 * px) + 0.48 * smoothstep(10.0, 25.0, absf(px)) - ford * 0.16
				if has_wave: y += h_wave * sin(0.39 * pz)
			else:
				y = ground.call(px, pz)
			var yaw := atan2(-dir.x, -dir.y)
			var state := states[id]
			if state.w == .0:
				state = Vector4(yaw, fposmod(id * 1.348, TAU), .0, 2.0)
			else:
				state.w = 2.0
			if has_dt:
				state.x = lerp_angle(state.x, yaw, damp)
			var angular := .0
			if speed > .015 or state.z > .0:
				var rush := minf(speed * 0.6097561, 1.)
				state.z = move_toward(state.z, rush, dt8)
				angular = minf(22., speed * stride / maxf(.18, state.z)) * (-1.0 if dir.dot(vel) < -.2 else 1.0)
				state.y = fposmod(state.y + angular * dt, TAU)
			states[id] = state
			var sx := state.x
			var ca := cos(sx) * stature
			var sa := sin(sx) * stature
			var model := Transform3D(Basis(Vector3(ca, 0.0, -sa), Vector3(0.0, stature, 0.0), Vector3(sa, 0.0, ca)), Vector3(px, y, pz))
			var attack: float = u.action
			var gait := state.y
			if is_wrestler and attack > .0:
				gait = _paw_target(u, units, model, ground, 0.0, gait)
			var code: float
			var variation: float
			if gpu_extrap:
				var vx := clampi(roundi((vel.x + u.shove.x) * 48.) + 1024, 0, 2047)
				var vz := clampi(roundi((vel.y + u.shove.y) * 48.) + 1024, 0, 2047)
				code = -float(1 + vx + (vz << 11) + (u.team << 22) + (8388608 if (is_horse and u.swing < .3) else 0))
				variation = float(clampi(roundi(angular * 5.) + 128, 0, 255) + (clampi(roundi(u.rise * 8.) + 128, 0, 255) << 8) + _var_bits[id])
			else:
				code = float(u.team)
				variation = _var_cache[id]
			var cue := .0
			var block: float = u.guard
			if block > .0:
				cue = roundf(block * 31.) * 32.
			if u.frost > .0 or u.rally > .0 or u.armed > .0:
				var fl := 0.
				if u.frost > .0: fl += 1.
				if u.rally > .0: fl += 2.
				if u.armed > .0: fl += 4.
				cue += fl * 32768.
			var pigment := Color(code, 0.0, 0.0, variation)
			var packed := Color(gait, state.z, attack, cue)
			if has_batch:
				batch.set_instance_transform(i, model)
				batch.set_instance_color(i, pigment)
				batch.set_instance_custom_data(i, packed)
			if has_caster:
				var ci := cast_offset + i
				caster.set_instance_transform(ci, model)
				caster.set_instance_color(ci, pigment)
				caster.set_instance_custom_data(ci, packed)
			continue
		var life: float = u.dead_time + substep if hp <= .0 else .0
		var attack: float = u.action
		var block: float = u.guard
		var held: bool = held_by >= 0 and held_by < unit_count
		var turn: float = u.tumble
		var flags := 0.
		if life <= .0:
			if u.frost > .0: flags += 1.
			if u.rally > .0: flags += 2.
			if u.armed > .0: flags += 4.
		if held:
			var carried := _held_sample(units[held_by], u, substep)
			p = Vector2(carried.x, carried.z)
			lift = carried.y
			turn = carried.w
		elif has_sub:
			p += (vel + u.shove) * substep
			if lift > .0 or u.rise > .0:
				lift = maxf(.0, lift + u.rise * substep)
			if turn > .0:
				turn = minf(1., turn + substep * u.spin_rate)
		if has_sub:
			if attack > .0:
				attack = maxf(.0, attack - substep / u.swing)
			if life == .0:
				flash -= substep * 4.6
			if block > .0: block = maxf(.0, block - substep * 4.)
			if bounce > .0: bounce = maxf(.0, bounce - substep * 3.4)
		var knock := smoothstep(.012, .49, life) if life > .0 else .0
		var gone := smoothstep(1.57, FADE_OUT, life) if life > 1.57 else .0
		var scale_factor := stature * (1.0 - .92 * gone)
		var px := p.x; var pz := p.y
		var y: float
		if use_fast_h:
			var adx := absf(px - pz * h_shear)
			var adz := absf(pz)
			var shore := maxf(maxf(bx0 - adx, adx - bx1), maxf(bz0 - adz, adz - bz1))
			var ford := 1.0 - smoothstep(-0.75, 0.86, shore)
			y = 0.12 * sin(0.36 * px + 0.29 * pz) * cos(0.29 * pz - 0.41 * px) + 0.13 * cos(0.31 * pz + 0.11 * px) + 0.48 * smoothstep(10.0, 25.0, absf(px)) - ford * 0.16
			if has_wave: y += h_wave * sin(0.39 * pz)
		else:
			y = ground.call(px, pz)
		y += lift + knock * (.32 * scale_factor) - .22 * gone
		var yaw := atan2(-dir.x, -dir.y)
		var state := states[id]
		if state.w == .0:
			state = Vector4(yaw, fposmod(id * 1.348, TAU), .0, 2.0)
		state.w = 2.0
		var rush := minf(speed / 1.64, 1.) * (1. - knock)
		if lift > .0: rush *= 1. - smoothstep(.0, .23, lift)
		if has_dt:
			state.x = lerp_angle(state.x, yaw, damp)
		var backwards := -1.0 if dir.dot(vel) < -.2 else 1.0
		var angular := .0
		if speed > .015 or state.z > .0:
			state.z = move_toward(state.z, rush, dt8)
			angular = minf(22., speed * stride / maxf(.18, state.z)) * backwards
			state.y = fposmod(state.y + angular * dt, TAU)
		states[id] = state
		var model: Transform3D
		if knock > .0 or lift > .0 or flash > .0 or bounce > .0 or sway > .0:
			var body := Basis(Vector3.UP, state.x)
			var axis2: Vector2 = u.impact_dir
			if axis2.length_squared() < .001:
				axis2 = -dir
			var axis := Vector3(axis2.y, 0, -axis2.x).normalized()
			var flinch := maxf(.0, flash) * (1. - block) * (1. - knock)
			var tilt := knock * (1.52 + .1 * sin(id * 5.12) - .17 * bounce) + minf(.96, lift) * .49 * (1. - knock)
			tilt += flinch * .17 + (sway * .26 - bounce * .14) * (1. - knock)
			if held:
				tilt = .0
			elif turn > .0:
				tilt *= 1. - .94 * sin(turn * PI)
			body = Basis(axis, tilt) * body * Basis(Vector3.UP, knock * .67 * sin(id * 4.15))
			if turn > .0 or held:
				var spin := Basis(axis, TAU * turn)
				var pivot := Vector3.UP * centre
				var delta := pivot - spin * pivot
				px += delta.x
				pz += delta.z
				y += delta.y
				body = spin * body
			if knock > .0:
				y += sin(knock * PI) * .072 * scale_factor
			elif bounce > .0:
				body = body.scaled(Vector3(1. + bounce * .048, 1. - bounce * .105, 1. + bounce * .048))
			model = Transform3D(body.scaled(Vector3.ONE * scale_factor), Vector3(px, y, pz))
		else:
			var ca := cos(state.x) * scale_factor
			var sa := sin(state.x) * scale_factor
			model = Transform3D(Basis(Vector3(ca, 0.0, -sa), Vector3(0.0, scale_factor, 0.0), Vector3(sa, 0.0, ca)), Vector3(px, y, pz))
		var elevation := minf(1., lift)
		var gait := state.y
		if is_wrestler and attack > .0:
			gait = _paw_target(u, units, model, ground, substep, gait)
		var code: float
		var variation: float
		if gpu_extrap:
			var vx := clampi(roundi((vel.x + u.shove.x) * 48.) + 1024, 0, 2047)
			var vz := clampi(roundi((vel.y + u.shove.y) * 48.) + 1024, 0, 2047)
			code = -float(1 + vx + (vz << 11) + (u.team << 22) + (8388608 if (is_horse and u.swing < .3) else 0))
			variation = float(clampi(roundi(angular * 5.) + 128, 0, 255) + (clampi(roundi(u.rise * 8.) + 128, 0, 255) << 8) + _var_bits[id])
		else:
			code = float(u.team)
			variation = _var_cache[id]
		var pigment := Color(code, knock, elevation, variation)
		var cue := roundf(clampf(flash - life * 4.6, .0, 1.) * 31.) if flash > .0 else .0
		if block > .0 or bounce > .0 or flags > .0:
			cue += roundf(block * 31.) * 32. + roundf(bounce * 31.) * 1024. + flags * 32768.
		if sway > .0: cue += roundf(clampf(sway, 0., 1.) * 31.) * 262144.
		if held: cue += 8388608.
		var packed := Color(gait, state.z, attack, cue)
		if has_batch:
			batch.set_instance_transform(i, model)
			batch.set_instance_color(i, pigment)
			batch.set_instance_custom_data(i, packed)
		if has_caster:
			var ci := cast_offset + i
			caster.set_instance_transform(ci, model)
			caster.set_instance_color(ci, pigment)
			caster.set_instance_custom_data(ci, packed)





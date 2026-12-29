extends Node3D

const Figure = preload("res://roles/figurine.gd")
const Motion = preload("res://roles/dance.gdshader")
const Shade = preload("res://roles/shade.gd")
const Distant = preload("res://roles/distant.gdshader")
const Battle = preload("res://sim/battle.gd")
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
var far_nodes := {}
var compact_shadows := false
var cast_shadows := true
var cached_tick := -1.
var cached_size := 0
var states := PackedVector4Array()
var footprints := PackedVector3Array()
var slots: Array[Array] = []
var last_clock := -1.0
var first_actor := 0
var detail_range := 19.0
var focus_uid := -1
var focus_partner := -1
const FADE_OUT := 2.45 # The simulation advances fallen spirits for 2.50 s.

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
	node.multimesh = batch
	node.material_override = materials[slot]
	node.extra_cull_margin = 2.5
	if shadow:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif slot>=type_count:
		far_nodes[slot]=node
		if compact_shadows:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	lookup[slot] = batch
	return batch

func _caster_mode(compact:bool)->void:
	if compact==compact_shadows:return
	compact_shadows=compact
	for node:MultiMeshInstance3D in far_nodes.values():
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if compact else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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
	for slot:int in materials:
		var mat:ShaderMaterial=materials[slot]
		mat.set_shader_parameter(&"clock",clock)
		if slot>=type_count:
			mat.set_shader_parameter(&"sample_offset",dt)
		else:
			mat.set_shader_parameter(&"subject_a",first)
			mat.set_shader_parameter(&"subject_b",second)

func sync(units: Array, clock: float, ground: Callable, substep := .0, fixed_step := false) -> void:
	# Extrapolate at most one fixed tick. This only affects the rendered
	# transform, never movement, contact or target selection in the simulator.
	substep = clampf(substep,.0,1.0/30.)
	var first: int = 0 if units.is_empty() else units[0].get_instance_id()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position if cam else Vector3.ZERO
	var coarse:=fixed_step and units.size()>=128 and eye.y>=detail_range+1.
	var shade:=units.size()>=128 and cast_shadows
	var offset:=substep if coarse else .0
	if coarse and cached_tick==clock and states.size()>=units.size() and first_actor==first and cached_size==units.size() and shade==compact_shadows:
		_uniforms(clock+offset,offset,Vector4.ZERO,Vector4.ZERO)
		return
	_caster_mode(shade)
	cached_tick=clock if coarse else -1.
	cached_size=units.size()
	if coarse:substep=.0
	clock += substep
	var dt := clampf(clock - last_clock, 0.0, .1)
	if clock+offset < last_clock or clock-last_clock>.36 or first!=first_actor:
		# A seek, redeployment or compendium swap may reuse the same UID.
		# Never inherit the previous unit's stride or heading.
		states.clear()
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
	if states.size() < units.size():
		states.resize(units.size())
	if not coarse and footprints.size()<units.size():footprints.resize(units.size())
	var eye_xz := Vector2(eye.x,eye.z)
	var eye_y2 := eye.y*eye.y
	var close2 := detail_range*detail_range
	var fringe2 := (detail_range+.9)*(detail_range+.9)
	for u:Battle.Unit in units:
		if u.hp <= 0.0 and u.dead_time >= FADE_OUT:
			continue
		var distance := eye_xz.distance_squared_to(u.pos)+eye_y2
		var uid: int = u.uid
		if uid>=states.size():
			states.resize(uid+1)
		if not coarse and uid>=footprints.size():footprints.resize(uid+1)
		# Retain the detailed figure over a small fringe. This keeps bobbing
		# heads and orbiting cameras from toggling meshes every other frame.
		var far := distance > close2
		if far and distance < fringe2:
			far = states[uid].w != 1.
		if not coarse and far:footprints[uid]=Vector3.ZERO
		var slot: int = u.kind + (type_count if far else 0)
		slots[slot].append(u)
	var damp := 1.-exp(-26.*dt)
	for slot in slots.size():
		var set_of_units: Array = slots[slot]
		if set_of_units.is_empty():
			if groups.has(slot) and groups[slot].visible_instance_count != 0:
				groups[slot].visible_instance_count=0
			if shade_groups.has(slot) and shade_groups[slot].visible_instance_count!=0:
				shade_groups[slot].visible_instance_count=0
			continue
		var batch := _batch(slot)
		var caster:MultiMesh=_batch(slot,true) if shade and slot>=type_count else null
		if batch.instance_count < set_of_units.size():
			batch.instance_count = maxi(8, ceili(set_of_units.size() * 1.33))
		if batch.visible_instance_count!=set_of_units.size():
			batch.visible_instance_count = set_of_units.size()
		if caster:
			if caster.instance_count!=batch.instance_count:caster.instance_count=batch.instance_count
			if caster.visible_instance_count!=set_of_units.size():caster.visible_instance_count=set_of_units.size()
		var lod := 2.0 if slot >= type_count else 1.0
		var kind: int = slot % type_count
		var stature: float = SIZES[kind]
		var centre := (.876 if kind == 3 else .715)*stature
		var stride: float = PI/((.864 if kind==3 else .632)*stature)
		for i in set_of_units.size():
			var u:Battle.Unit = set_of_units[i]
			var id: int = u.uid
			var p: Vector2 = u.pos
			var dir: Vector2 = u.dir
			var vel: Vector2 = u.vel
			var speed := vel.length()
			var life: float = u.dead_time+substep if u.hp <= .0 else .0
			var lift: float = u.lift
			var attack: float = u.action
			var flash: float = u.hit
			var block: float = u.guard
			var bounce: float = u.land
			var held: bool = u.held_by >= 0 and u.held_by < units.size()
			var sway: float = u.sway
			var turn: float = u.tumble
			var flags := 0.
			if life<=.0:
				if u.frost > .0: flags += 1.
				if u.rally > .0: flags += 2.
				if u.armed > .0: flags += 4.
			if held:
				var carried := _held_sample(units[u.held_by],u,substep)
				p = Vector2(carried.x,carried.z)
				lift = carried.y
				turn = carried.w
			elif substep > .0:
				p += (vel + u.shove)*substep
				if lift > .0 or u.rise > .0:
					lift = maxf(.0, lift + u.rise*substep)
				if turn>.0:
					turn=minf(1.,turn+substep*u.spin_rate)
			if substep > .0:
				if attack > .0:
					attack = maxf(.0,attack-substep/u.swing)
				if life == .0:
					flash -= substep*4.6
				if block > .0: block=maxf(.0,block-substep*4.)
				if bounce > .0: bounce=maxf(.0,bounce-substep*3.4)
			var knock := smoothstep(.012,.49,life) if life>.0 else .0
			var gone := smoothstep(1.57,FADE_OUT,life) if life>1.57 else .0
			var scale_factor := stature * (1.0 - .92*gone)
			var y: float = ground.call(p.x,p.y)
			y += lift + knock * (.32 * scale_factor) - .22 * gone
			var yaw := atan2(-dir.x,-dir.y)
			var state := states[id]
			if state.w==.0:
				state = Vector4(yaw, fposmod(id * 1.348, TAU), .0, lod)
			state.w = lod
			var rush := minf(speed/1.64,1.)*(1.-knock)
			if lift>.0: rush*=1.-smoothstep(.0,.23,lift)
			if dt > 0.0:
				state.x = lerp_angle(state.x,yaw,damp)
			var backwards := -1.0 if dir.dot(vel) < -.2 else 1.0
			var angular:=.0
			if speed > .015 or state.z > .0:
				state.z = move_toward(state.z,rush,dt*8.0)
				angular=minf(22.,speed*stride/maxf(.18,state.z))*backwards
				state.y = fposmod(state.y+angular*dt,TAU)
			states[id] = state
			var body := Basis(Vector3.UP, state.x)
			if knock > .0 or lift > .0 or flash > .0 or bounce > .0 or sway>.0:
				# Pitch around the actual horizontal impulse, rather than
				# always falling flat on one's back. End-over-end motion uses
				# a chest pivot. Simulation coordinates are never changed.
				var axis2: Vector2 = u.impact_dir
				if axis2.length_squared()<.001:
					axis2 = -dir
				var axis := Vector3(axis2.y,0,-axis2.x).normalized()
				var flinch := maxf(.0,flash)*(1.-block)*(1.-knock)
				var tilt := knock*(1.52+.1*sin(id*5.12)-.17*bounce)+minf(.96,lift)*.49*(1.-knock)
				tilt += flinch*.17 + (sway*.26 - bounce*.14)*(1.-knock)
				if held:
					tilt = .0
				elif turn > .0:
					tilt *= 1.-.94*sin(turn*PI)
				body = Basis(axis,tilt)*body*Basis(Vector3.UP, knock*.67*sin(id*4.15))
				if turn > .0 or held:
					# Reserve the chest pivot for the somersault alone. At
					# turn=1 it returns to the same root as the next frame,
					# even if the actor was killed and lands on one shoulder.
					var spin := Basis(axis,TAU*turn)
					var pivot := Vector3.UP*centre
					var delta := pivot - spin*pivot
					p += Vector2(delta.x,delta.z)
					y += delta.y
					body = spin * body
				if knock>.0:
					# Damped heel bounce at the end of a forward or sideways fall.
					y += sin(knock*PI)*.072*scale_factor
				elif bounce > .0:
					body = body.scaled(Vector3(1.+bounce*.048,1.-bounce*.105,1.+bounce*.048))
			var model := Transform3D(body.scaled(Vector3.ONE*scale_factor), Vector3(p.x,y,p.y))
			batch.set_instance_transform(i,model)
			var elevation := minf(1.,lift)
			# On the ground the unused lift channel can carry the two
			# opposing shields' contact plane. Elbows yield as they close.
			var planted := lod==1. and lift<=.0 and life<=.0 and not held
			if planted and (kind==0 or kind==9) and u.target>=0 and u.target<units.size():
				var foe:Battle.Unit = units[u.target]
				if (foe.kind==0 or foe.kind==9) and foe.hp>.0 and foe.lift<.05 and dir.dot(foe.dir)<-.52:
					var gap: Vector2=foe.pos-p
					if gap.length_squared()<5.29 and gap.dot(dir)>.12:
						elevation=-maxf(.505,gap.length()/(stature+float(SIZES[foe.kind]))-.026)
			if planted and kind==7 and attack>.0 and u.target>=0 and u.target<units.size():
				var foe:Battle.Unit=units[u.target]
				var hit_at:=foe.pos-(foe.vel+foe.shove)*maxf(.0,.55-attack)*u.swing
				elevation=-maxf(.62,(hit_at-p).length()/stature)
			var variation := fposmod(id*.618,1.)
			var gait := state.y
			if kind==14 and attack>.0:
				gait=_paw_target(u,units,model,ground,substep,gait)
			var fix:=Vector2.ZERO
			if lod==1.:
				# At full, straight speed the analytic stride already locks the
				# sole. Release acceleration history to avoid a stale toe anchor.
				var need_anchor:=state.z<.999 or absf(dir.cross(vel))>.018 or absf(angle_difference(yaw,state.x))>.015 or u.shove.length_squared()>.01 or attack>.0 or block>.0
				if planted and state.z>.19 and gait>=.0 and need_anchor:
					fix=_plant(id,kind,model,gait,state.z,attack,block)
				else:
					footprints[id]=Vector3.ZERO
			if planted:
				variation=_bank(model,ground,variation)
			var code:=float(u.team)
			if lod==1.:code=_near_signal(u,units,fix)
			if coarse:
				code=_motion(u.team,vel+u.shove,kind==3 and u.swing<.3)
				variation=_cadence(variation,angular,u.rise)
			var marked:=id==focus_uid or id==partner
			var pigment:=Color(code,-1.-knock if marked and lod==1. else knock,elevation,variation)
			batch.set_instance_color(i,pigment)
			# Exactly 24 bits: three 5-bit physical envelopes, three status
			# flags, five bits of stagger, and the captive flag.
			var cue := roundf(clampf(flash-life*4.6,.0,1.)*31.) if flash>.0 else .0
			if block > .0 or bounce > .0 or flags > .0:
				cue += roundf(block*31.)*32.+roundf(bounce*31.)*1024.+flags*32768.
			if sway>.0: cue+=roundf(clampf(sway,0.,1.)*31.)*262144.
			if held: cue+=8388608.
			var pace := state.z
			if planted:
				pace=_footing(kind,model,maxf(.0,gait),pace,attack,block,ground,fix)
			var packed:=Color(gait,pace,attack,cue)
			batch.set_instance_custom_data(i,packed)
			if caster:
				caster.set_instance_transform(i,model)
				caster.set_instance_color(i,pigment)
				caster.set_instance_custom_data(i,packed)
		set_of_units.clear()
	_uniforms(clock+offset,offset,subject_a,subject_b)





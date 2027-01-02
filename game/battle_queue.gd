extends RefCounted
## One producer owns the real simulation and the event index until join.
## Only completed display copies cross the thread boundary. A slot stays
## read-only until the consumer advances past it, even with a paused camera.
const B = preload("res://sim/battle.gd")
const Rows = preload("res://game/frame_rows.gd")
const Reel = preload("res://game/reel.gd")
const SIZE = 8
const CUTOVER = 240
var thread:=Thread.new()
var space:=Semaphore.new()
var ready:=Semaphore.new()
var stop:=Semaphore.new()
var slots:Array[B]=[]
var read_index:=-1
var active:=false
var max_us:=0
var starved:=0
var produced:=0

func launch(world:B,record:Reel)->bool:
	slots.clear()
	for i in SIZE:
		var view:=B.new()
		view.rules=world.rules
		view.map_id=world.map_id
		view.seed_value=world.seed_value
		view.orders.assign(world.orders)
		slots.append(view)
		space.post()
	active=thread.start(_produce.bind(world,record))==OK
	if not active:
		slots.clear()
	return active

func _produce(world:B,record:Reel)->void:
	var index:=0
	while true:
		space.wait()
		if stop.try_wait():return
		var start:=Time.get_ticks_usec()
		world.step()
		record.track(world)
		if world.winner>=0:
			# Return the authoritative state for settling and post-match inspection.
			slots[index]=world
		else:
			copy_visible(world,slots[index])
		max_us=maxi(max_us,Time.get_ticks_usec()-start)
		produced+=1
		ready.post()
		if world.winner>=0:return
		index=(index+1)%SIZE

static func copy_visible(world:B,view:B)->void:
	view.tick=world.tick
	view.time=world.time
	view.high_tide=world.high_tide
	view.has_summary=world.has_summary
	view.live_center=world.live_center
	view.live_min=world.live_min
	view.live_max=world.live_max
	view.trail_uids=world.trail_uids.duplicate()
	view.alive.assign(world.alive)
	view.charge.assign(world.charge)
	view.rings.assign(world.rings)
	view.collisions.assign(world.collisions)
	view.presence.assign(world.presence)
	view.phases.assign(world.phases)
	view.order_points.assign(world.order_points)
	view.events.assign(world.events)
	var actors:=view.units
	var src_units:=world.units
	var target_count:=src_units.size()
	var old_count:=actors.size()
	var r_pos:=view.r_pos
	var r_dir:=view.r_dir
	var r_vel:=view.r_vel
	var r_shove:=view.r_shove
	var r_impact:=view.r_impact
	var r_grip_origin:=view.r_grip_origin
	var r_hp:=view.r_hp
	var r_dead:=view.r_dead
	var r_lift:=view.r_lift
	var r_rise:=view.r_rise
	var r_action:=view.r_action
	var r_swing:=view.r_swing
	var r_hit:=view.r_hit
	var r_guard:=view.r_guard
	var r_land:=view.r_land
	var r_sway:=view.r_sway
	var r_tumble:=view.r_tumble
	var r_spin:=view.r_spin
	var r_hoist:=view.r_hoist
	var r_held_by:=view.r_held_by
	var r_grip:=view.r_grip
	var r_target:=view.r_target
	var r_attacks:=view.r_attacks
	var r_kind:=view.r_kind
	var r_team:=view.r_team
	var r_flags:=view.r_flags
	var slot_fx:=view._slot_fx_dirty
	if old_count<target_count:
		actors.resize(target_count)
		for i in range(old_count,target_count):
			var from:=src_units[i]
			var to:=B.Unit.new()
			to.uid=from.uid
			to.ability=from.ability
			to.kind=from.kind
			to.team=from.team
			to.max_hp=from.max_hp
			to.summoned=from.summoned
			to.radius=from.radius
			to.reach=from.reach
			to.origin=from.origin
			to.mass=from.mass
			actors[i]=to
	var old_r:=r_pos.size()
	if old_r<target_count:
		r_pos.resize(target_count)
		r_dir.resize(target_count)
		r_vel.resize(target_count)
		r_shove.resize(target_count)
		r_impact.resize(target_count)
		r_grip_origin.resize(target_count)
		r_hp.resize(target_count)
		r_dead.resize(target_count)
		r_lift.resize(target_count)
		r_rise.resize(target_count)
		r_action.resize(target_count)
		r_swing.resize(target_count)
		r_hit.resize(target_count)
		r_guard.resize(target_count)
		r_land.resize(target_count)
		r_sway.resize(target_count)
		r_tumble.resize(target_count)
		r_spin.resize(target_count)
		r_hoist.resize(target_count)
		r_held_by.resize(target_count)
		r_grip.resize(target_count)
		r_target.resize(target_count)
		r_attacks.resize(target_count)
		r_kind.resize(target_count)
		r_team.resize(target_count)
		r_flags.resize(target_count)
		slot_fx.resize(target_count)
		view.r_pos=r_pos; view.r_dir=r_dir; view.r_vel=r_vel; view.r_shove=r_shove
		view.r_impact=r_impact; view.r_grip_origin=r_grip_origin; view.r_hp=r_hp; view.r_dead=r_dead
		view.r_lift=r_lift; view.r_rise=r_rise; view.r_action=r_action; view.r_swing=r_swing
		view.r_hit=r_hit; view.r_guard=r_guard; view.r_land=r_land; view.r_sway=r_sway
		view.r_tumble=r_tumble; view.r_spin=r_spin; view.r_hoist=r_hoist
		view.r_held_by=r_held_by; view.r_grip=r_grip; view.r_target=r_target; view.r_attacks=r_attacks
		view.r_kind=r_kind; view.r_team=r_team; view.r_flags=r_flags; view._slot_fx_dirty=slot_fx
		for i in range(old_r,target_count):
			var from:=src_units[i]
			r_kind[i]=from.kind
			r_team[i]=from.team
			r_held_by[i]=-1
			r_grip[i]=-1
			r_flags[i]=0
			slot_fx[i]=0
	var world_fx:=world._u_fx_active
	var use_fx_hint:=world.tick>0 and world_fx.size()>=target_count
	for i in target_count:
		var from:=src_units[i]
		var to:=actors[i]
		var hp:=from.hp
		if hp<=0.0:
			var dt_dead:=from.dead_time
			if to.dead_time>=2.5 and dt_dead>=2.5:
				r_hp[i]=0.0
				r_dead[i]=dt_dead
				continue
			var pos:=from.pos; var dir:=from.dir; var vel:=from.vel
			var lift:=from.lift; var shove:=from.shove; var rise:=from.rise
			var imp:=from.impact_dir; var land:=from.land; var tumble:=from.tumble
			var act:=from.action; var hit:=from.hit; var guard:=from.guard
			var grip:=from.grip; var held:=from.held_by; var sway:=from.sway
			to.hp=0.0; to.pos=pos; to.dir=dir; to.vel=vel
			to.lift=lift; to.dead_time=dt_dead; to.shove=shove; to.rise=rise
			to.impact_dir=imp; to.land=land; to.tumble=tumble; to.action=act
			to.hit=hit; to.guard=guard; to.grip=grip; to.held_by=held; to.sway=sway
			to.damage=from.damage; to.healing=from.healing; to.kills=from.kills
			r_hp[i]=0.0; r_dead[i]=dt_dead; r_pos[i]=pos; r_dir[i]=dir; r_vel[i]=vel
			r_shove[i]=shove; r_impact[i]=imp; r_lift[i]=lift; r_rise[i]=rise
			r_action[i]=act; r_swing[i]=from.swing; r_hit[i]=hit; r_guard[i]=guard
			r_land[i]=land; r_sway[i]=sway; r_tumble[i]=tumble; r_spin[i]=from.spin_rate
			r_held_by[i]=held; r_grip[i]=grip; r_target[i]=from.target; r_attacks[i]=from.attacks
			r_flags[i]=16
			slot_fx[i]=1
			continue
		var pos:=from.pos; var dir:=from.dir; var vel:=from.vel
		var act:=from.action; var tgt:=from.target; var sw:=from.swing; var atk:=from.attacks
		to.pos=pos; to.dir=dir; to.vel=vel; to.hp=hp; to.action=act
		to.target=tgt; to.cooldown=from.cooldown; to.swing=sw; to.attacks=atk
		to.damage=from.damage; to.healing=from.healing; to.kills=from.kills
		r_pos[i]=pos; r_dir[i]=dir; r_vel[i]=vel; r_hp[i]=hp
		r_action[i]=act; r_swing[i]=sw; r_target[i]=tgt; r_attacks[i]=atk
		if use_fx_hint and world_fx[i]==0:
			if slot_fx[i]!=0:
				to.hit=0.0; to.lift=0.0; to.dead_time=0.0; to.stun=0.0
				to.shove=Vector2.ZERO; to.rise=0.0; to.charging=false; to.guard=0.0
				to.impact_dir=Vector2.ZERO; to.land=0.0; to.tumble=0.0
				to.frost=0.0; to.rally=0.0; to.armed=0.0; to.spin_rate=0.0
				to.grip=-1; to.held_by=-1; to.grip_origin=Vector2.ZERO; to.hoist=0.0
				to.threw=false; to.sway=0.0
				r_shove[i]=Vector2.ZERO; r_impact[i]=Vector2.ZERO; r_grip_origin[i]=Vector2.ZERO
				r_dead[i]=0.0; r_lift[i]=0.0; r_rise[i]=0.0; r_hit[i]=0.0
				r_guard[i]=0.0; r_land[i]=0.0; r_sway[i]=0.0; r_tumble[i]=0.0
				r_spin[i]=0.0; r_hoist[i]=0.0; r_held_by[i]=-1; r_grip[i]=-1
				r_flags[i]=0
				slot_fx[i]=0
			continue
		var hit:=from.hit; var lift:=from.lift; var shove:=from.shove; var rise:=from.rise
		var guard:=from.guard; var imp:=from.impact_dir; var land:=from.land; var tumble:=from.tumble
		var frost:=from.frost; var rally:=from.rally; var armed:=from.armed; var spin:=from.spin_rate
		var grip:=from.grip; var held:=from.held_by; var gori:=from.grip_origin; var hoist:=from.hoist
		var threw:=from.threw; var sway:=from.sway
		to.hit=hit; to.lift=lift; to.dead_time=0.0; to.stun=from.stun
		to.shove=shove; to.rise=rise; to.charging=from.charging; to.guard=guard
		to.impact_dir=imp; to.land=land; to.tumble=tumble; to.frost=frost
		to.rally=rally; to.armed=armed; to.spin_rate=spin; to.grip=grip
		to.held_by=held; to.grip_origin=gori; to.hoist=hoist; to.threw=threw; to.sway=sway
		r_shove[i]=shove; r_impact[i]=imp; r_grip_origin[i]=gori
		r_dead[i]=0.0; r_lift[i]=lift; r_rise[i]=rise; r_hit[i]=hit
		r_guard[i]=guard; r_land[i]=land; r_sway[i]=sway; r_tumble[i]=tumble
		r_spin[i]=spin; r_hoist[i]=hoist; r_held_by[i]=held; r_grip[i]=grip
		var fl:=16
		if frost>0.0: fl|=1
		if rally>0.0: fl|=2
		if armed>0.0: fl|=4
		if threw: fl|=8
		if from.stun>0.0: fl|=32
		r_flags[i]=fl
		slot_fx[i]=1
	view.r_count=target_count
	view.r_tick=world.tick
	var shots:=view.shots
	var src_shots:=world.shots
	var sc:=src_shots.size()
	shots.resize(sc)
	for i in sc:
		var dst:B.Shot=shots[i]
		if not dst:
			dst=B.Shot.new()
			shots[i]=dst
		Rows.copy_shot(src_shots[i],dst,actors)

func advance(wait_for_frame:bool)->B:
	if not ready.try_wait():
		starved+=1
		if not wait_for_frame:return null
		ready.wait()
	var previous:=read_index
	read_index=(read_index+1)%SIZE
	var view:=slots[read_index]
	if previous!=-1:space.post()
	if view.winner>=0:close()
	return view

func close()->void:
	if not active:return
	stop.post()
	space.post()
	thread.wait_to_finish()
	active=false
	slots.clear()

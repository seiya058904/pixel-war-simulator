extends RefCounted
## One producer owns the real simulation and the event index until join.
## Only completed display copies cross the thread boundary. A slot stays
## read-only until the consumer advances past it, even with a paused camera.
const B = preload("res://sim/battle.gd")
const Rows = preload("res://game/frame_rows.gd")
const Reel = preload("res://game/reel.gd")
const SIZE = 5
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
	for i in SIZE:
		var view:=B.new()
		view.rules=world.rules
		view.map_id=world.map_id
		view.seed_value=world.seed_value
		view.orders.assign(world.orders)
		slots.append(view)
		space.post()
	active=thread.start(_produce.bind(world,record))==OK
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
	for i in target_count:
		var from:=src_units[i]
		var to:=actors[i]
		if from.hp<=0.0:
			if to.dead_time>=2.5 and from.dead_time>=2.5:continue
			to.hp=0.0
			to.pos=from.pos
			to.dir=from.dir
			to.vel=from.vel
			to.lift=from.lift
			to.dead_time=from.dead_time
			to.shove=from.shove
			to.rise=from.rise
			to.impact_dir=from.impact_dir
			to.land=from.land
			to.tumble=from.tumble
			to.action=from.action
			to.hit=from.hit
			to.guard=from.guard
			to.grip=from.grip
			to.held_by=from.held_by
			to.sway=from.sway
			to.damage=from.damage
			to.healing=from.healing
			to.kills=from.kills
			continue
		to.pos=from.pos
		to.dir=from.dir
		to.vel=from.vel
		to.hp=from.hp
		to.action=from.action
		to.hit=from.hit
		to.lift=from.lift
		to.dead_time=from.dead_time
		to.damage=from.damage
		to.healing=from.healing
		to.kills=from.kills
		to.stun=from.stun
		to.target=from.target
		to.cooldown=from.cooldown
		to.shove=from.shove
		to.rise=from.rise
		to.charging=from.charging
		to.attacks=from.attacks
		to.swing=from.swing
		to.guard=from.guard
		to.impact_dir=from.impact_dir
		to.land=from.land
		to.tumble=from.tumble
		to.frost=from.frost
		to.rally=from.rally
		to.armed=from.armed
		to.spin_rate=from.spin_rate
		to.grip=from.grip
		to.held_by=from.held_by
		to.grip_origin=from.grip_origin
		to.hoist=from.hoist
		to.threw=from.threw
		to.sway=from.sway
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

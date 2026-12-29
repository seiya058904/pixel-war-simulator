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
	while actors.size()<world.units.size():actors.append(B.Unit.new())
	for i in actors.size():
		var from:=world.units[i]
		var to:=actors[i]
		if to.dead_time>=2.5 and from.dead_time>=2.5:continue
		Rows.copy_unit(from,to)
	var shots:=view.shots
	shots.resize(world.shots.size())
	for i in shots.size():
		if not shots[i]:shots[i]=B.Shot.new()
		Rows.copy_shot(world.shots[i],shots[i],actors)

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

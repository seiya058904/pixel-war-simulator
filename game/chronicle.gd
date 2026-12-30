extends RefCounted
## A bounded in-memory ring of seek points. A snapshot contains values only,
## including the PRNG stream. Restoring never shares a unit with the verdict.
const B=preload("res://sim/battle.gd")
const Rows=preload("res://game/frame_rows.gd")
const STATS=["alive","damage","healing","kills","rings","charge","launches","collisions","guards","rescues","spent","presence","_arrow_screen","_turtles","_marks","phases","order_points","_orders_state"]
var restored_events:Array=[]
var frames:Array[Dictionary]=[]
var recent:Array=[]
var frozen:Dictionary={}
var next:=0
var rows:=0
var hits:=0
var worst:=0
var ticks_loaded:=0

func clear()->void:
	frames.clear()
	frozen.clear()
	recent.clear()
	restored_events.clear()
	next=0
	rows=0
	hits=0
	worst=0
	ticks_loaded=0

func ids(list:Array)->PackedInt32Array:
	var n:=list.size()
	var result:=PackedInt32Array()
	result.resize(n)
	for i in n:result[i]=list[i].uid
	return result

func capture(s:B)->void:
	if not s.events.is_empty():recent.append([s.tick,s.events.duplicate()])
	while not recent.is_empty() and recent[0][0]+52<s.tick:recent.pop_front()
	if s.tick<next or s.winner>=0:return
	var start:=Time.get_ticks_usec()
	# More frequent when a single step is expensive. Bodies at rest
	# share their immutable row across later checkpoints.
	var live_n:=s._live.size()
	next=s.tick+(32 if live_n>1500 else (16 if live_n>325 else (24 if live_n>95 else 55)))
	var actors:Array=[]
	var projectiles:Array=[]
	for u:B.Unit in s.units:
		if frozen.has(u.uid):
			actors.append(frozen[u.uid])
		else:
			var row:=Rows.take_unit(u)
			actors.append(row)
			rows+=1
			if u.hp<=0. and u.dead_time>2.5:frozen[u.uid]=row
	for shot:B.Shot in s.shots:projectiles.append(Rows.take_shot(shot))
	var point:={"tick":s.tick,"time":s.time,"tide":s.high_tide,"state":s._random.state,"units":actors,"shots":projectiles,"events":recent.duplicate(),
		"live":ids(s._live),"dying":ids(s._dying),"fallen":[ids(s._fallen[0]),ids(s._fallen[1])],"wardens":ids(s._wardens)}
	for key in STATS:point[key]=s.get(key).duplicate(true)
	frames.append(point)
	if frames.size()>112:
		var compact:Array[Dictionary]=[]
		for i in range(0,frames.size(),2):compact.append(frames[i])
		frames=compact
	worst=maxi(worst,Time.get_ticks_usec()-start)

func fill(dst:Array,pool:Array,source:PackedInt32Array)->void:
	dst.clear()
	for id in source:dst.append(pool[id])

func restore(s:B,goal:int,fx=null)->bool:
	# Caller already initialized the world with this battle's map, seed, rules and plans.
	var choice:Dictionary={}
	for i in range(frames.size()-1,-1,-1):
		if frames[i].tick<=goal:
			choice=frames[i]
			break
	if choice.is_empty() or (s.tick<=goal and s.tick>=choice.tick):return false
	var f:=choice
	restored_events=f.events.duplicate()
	s._clear_grid()
	s.tick=f.tick
	s.time=f.time
	s.winner=-1
	s._random.state=f.state
	s.high_tide=f.tide
	for name in STATS:s.set(name,f[name].duplicate(true))
	s.units.resize(f.units.size())
	for i in f.units.size():
		if not s.units[i]:s.units[i]=B.Unit.new()
		Rows.put_unit(f.units[i],s.units[i])
	fill(s._live,s.units,f.live)
	fill(s._dying,s.units,f.dying)
	fill(s._wardens,s.units,f.wardens)
	for team in 2:fill(s._fallen[team],s.units,f.fallen[team])
	s.shots.clear()
	for row in f.shots:
		var shot=B.Shot.new()
		Rows.put_shot(row,shot,s.units)
		s.shots.append(shot)
	s.events.clear()
	if fx:
		fx.clear()
		for step in f.events:
			for e in step[1]:
				if e.type!="order":fx.add_event(e,step[0]*B.STEP)
	hits+=1
	ticks_loaded+=s.tick
	return true

extends SceneTree
## Independent consumer. Test rendered values against a single-thread world.
const B=preload("res://sim/battle.gd")
const Q=preload("res://game/battle_queue.gd")
const S=preload("res://game/scenarios.gd")
const R=preload("res://game/reel.gd")
const Fields=preload("res://game/frame_rows.gd")
var errors:=0
var seen:=0
var fighters:=0
var bolts:=0
var events:=0
var stable:=0
var pauses:=0

func verify(ok:bool,msg:String)->void:
	seen+=1
	if not ok:
		if errors<10:print("FAIL ",msg)
		errors+=1
func match_units(u:B.Unit,v:B.Unit)->bool:
	return u.uid==v.uid and u.hp==v.hp and u.pos==v.pos and u.dir==v.dir and u.dead_time==v.dead_time and u.action==v.action and u.guard==v.guard and u.grip==v.grip and u.shove==v.shove and u.lift==v.lift and u.sway==v.sway and u.hit==v.hit
func sample(s:B)->Array:
	var snap:=[s.tick,s.winner,s.time,s.alive.duplicate(),s.collisions.duplicate(),s.events.duplicate(true)]
	for v in s.units:snap.append(Fields.take_unit(v))
	for v in s.shots:snap.append(Fields.take_shot(v))
	return snap
func compare(id:int,orders:Array)->void:
	var same:=S.make(id)
	var direct:=B.new()
	var producer:=B.new()
	var reel:=R.new()
	for obj:B in [direct,producer]:obj.setup(same,S.MAP_IDS[id],7412+317*id,0,orders)
	var q:=Q.new()
	if not q.launch(producer,reel):
		verify(false,"launch")
		return
	var view:B
	while direct.winner<0 and direct.tick<5000:
		direct.step()
		view=q.advance(true)
		if view.tick%163==1:
			var copy:=sample(view)
			OS.delay_msec(40)
			verify(copy==sample(view),"paused view mutated")
			pauses+=1
		verify(view.tick==direct.tick and view.time==direct.time and view.winner==direct.winner and view.orders==direct.orders and view.order_points==direct.order_points and view.phases==direct.phases and view.presence==direct.presence and view.high_tide==direct.high_tide and view.charge==direct.charge and view.alive==direct.alive and view.rings==direct.rings and view.collisions==direct.collisions,"visible HUD @ "+str(direct.tick))
		verify(view.events==direct.events and view.units.size()==direct.units.size() and view.shots.size()==direct.shots.size(),"events mismatch @ "+str(direct.tick))
		events+=direct.events.size()
		for u:B.Unit in direct.units:
			if not match_units(u,view.units[u.uid]):
				verify(false,"unit %d / %d in %d"%[u.uid,direct.tick,id])
			fighters+=1
		for i in direct.shots.size():
			var v:=view.shots[i]
			if Fields.take_shot(v)!=Fields.take_shot(direct.shots[i]) or v.source!=view.units[v.source.uid]:
				verify(false,"shot %d / %d in %d"%[i,direct.tick,id])
			bolts+=1
	q.close()
	verify(view!=null and view==producer and not q.thread.is_started() and not q.active and q.produced==direct.tick and direct.winner>=0,"not joined")
	verify(sample(view)==sample(direct) and view.damage==direct.damage and view.kills==direct.kills and view.healing==direct.healing and view._random.state==direct._random.state,"final mismatch")
	print("world ",id," orders ",orders," elapsed ticks ",direct.tick," winner ",direct.winner," survivors ",direct.alive," checkpoints ",reel.tape.frames.size()," failed so far ",errors)
func cancel()->void:
	var roster:=S.make(3)
	var recorder:=R.new()
	var costs:Array[int]=[]
	for i in 36:
		var q:=Q.new()
		var b:=B.new()
		b.setup(roster,0,1000+i)
		if not q.launch(b,recorder):
			verify(false,"launch_cancel")
			return
		if i%4==0:OS.delay_msec(90)
		if i%4==1:q.advance(true)
		if i%4==2:
			for j in 7:q.advance(false)
		var t:=Time.get_ticks_usec()
		q.close()
		q.close()
		costs.append(Time.get_ticks_usec()-t)
		verify(q.slots.is_empty() and not q.active and not q.thread.is_started(),"join failed")
		var n:=recorder.tape.frames.size()
		OS.delay_msec(3)
		verify(recorder.tape.frames.size()==n,"record after close")
		recorder.clear()
		stable+=1
	costs.sort()
	print("cancelled ",stable," median_us ",costs[costs.size()/2]," max_us ",costs[-1])
func _initialize()->void:
	cancel()
	compare(3,[0,0])
	compare(3,[1,3])
	compare(10,[1,2])
	print("HUD and lifecycle checks ",seen," fighter rows ",fighters," shot rows ",bolts," events ",events," delayed views ",pauses," mismatches ",errors)
	quit(1 if errors else 0)

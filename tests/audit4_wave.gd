extends SceneTree
## Drive production Undertow, Reel and Chronicle without creating a graphical scene.
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const Rows=preload("res://game/frame_rows.gd")
const Reel=preload("res://game/reel.gd")
const Wave=preload("res://game/undertow.gd")
const Vault=preload("res://game/vault.gd")
var errors:=0
var tests:=0
var missing:=0

class Model:
	const BattleQueue=preload("res://game/battle_queue.gd")
	var stream:=BattleQueue.new()
	var roster:=[]
	var map_id:=0
	var rng_seed:=0
	var active_case:=0
	var rules:=0
	var voyage:={"active":false}
	var watching_last:=false
	var plans:=preload("res://game/plans.gd").new()
	var budget:=0
	var reel:=Reel.new()
	var sim:=B.new()
	var wave:=Wave.new()
	var army:={"states":{}}
	var fx:=Overlay.new()
	var hud:=Overlay.new()
	var score:=Overlay.new()
	var lens:=Overlay.new()
	var mode:="result"
	var panel:=""
	var toast_left:=0.
	var focus:=-1
	var paused:=false
	var accumulator:=0.
	var director:=false
	var director_time:=0.
	var speed:=2
	var linger:=.0
	var anim:=0.
	var notice_count:=0
	var spells:=[]
	var journal:=[]
	var tally:=[0,0]
	var cost:=[0,0]
	var prior:={"test":true}
	var memory:={"test":true}
	const SPEEDS=[.25,.5,1.,2.,4.]
	func scene_screen(n):mode=n;fx.clear()
	func notice(_s,_t:=2.0):notice_count+=1
	func consume(_e):pass
	func switch_map(_i):map_id=_i
	func refresh():
		tally=[0,0];cost=[0,0]
		for e in roster:
			tally[e.team]+=1
			cost[e.team]+=B.TYPES[e.kind].cost
	func start_war(_r):pass
	func configure(id:int):
		active_case=id
		roster=S.make(id)
		map_id=S.MAP_IDS[id]
		rng_seed=7412+id*317
		refresh()
		sim.setup(roster,map_id,rng_seed,rules,plans.orders)
		journal.append(tally.duplicate())
	func play()->void:
		while sim.winner<0 and sim.tick<4500:
			if stream.active:sim=stream.advance(true)
			else:
				sim.step()
				reel.track(sim)
			for e in sim.events:
				if e.type=="bell":spells.append([sim.time,e.team])
				elif e.type=="order":plans.remember(e,sim.tick)
			if sim.tick%30==0:journal.append(sim.alive.duplicate())
		journal.append(sim.alive.duplicate())
		reel.choose()
		mode="result"
	func seek(t:int)->void:
		if wave.aiming:wave.locate(self,t)
		else:reel.seek(self,t,false)
		for n in 420:
			reel.advance(self,0.)
			if reel.target<0:return

class Overlay:
	var events:=[]
	var distance:=0.
	var tilt:=0.
	var yaw:=0.
	var aim:=Vector3.ZERO
	var shake:=0.
	var director_cut:=-1
	func add_event(e,t):events.append([roundi(t*30.),e])
	func clear():events.clear()
	func reset(_a,_b):pass
	func unhook():pass
	func switch(_b):pass
	func invalidate():pass
	func snap():pass
	func play(_a,_b,_c):pass

func check(ok:bool,what:String):
	tests+=1
	if ok:return
	errors+=1
	if errors<12:print("FAIL ",what)
func fingerprint(s:B)->Array:
	var values:Array=[s.tick,s.time,s.winner,s.alive.duplicate(),s.damage.duplicate(),s.kills.duplicate(),s.rings.duplicate(),s.charge.duplicate(),s.healing.duplicate(),s.phases.duplicate(),s._random.state]
	for u in s.units:values.append(Rows.take_unit(u))
	for p in s.shots:values.append(Rows.take_shot(p))
	return values
func quick(g)->Array:
	return [g.active_case,g.map_id,g.rng_seed,g.plans.signature(g),g.plans.orders.duplicate(),g.tally.duplicate(),g.cost.duplicate(),g.memory.duplicate(),g.prior.duplicate(),g.budget]
func gates():
	var g:=Model.new()
	g.configure(8)
	g.plans.orders=[3,1]
	var initial:=quick(g)
	for n in 3:
		g.wave.start(g,n)
	g.wave.leave(g)
	check(quick(g)==initial,"draft")
	g.sim.tick=12
	for k in 2:
		if k==0:g.voyage.active=true
		else:g.plans.problem=0
		g.wave.choose(g)
		check(not g.wave.aiming,"gate")
		if k==0:g.voyage.active=false
		else:g.plans.problem=-1
	g.budget=1000
	g.wave.choose(g)
	check(not g.wave.aiming,"trial")
	g.budget=0
	g.watching_last=true
	g.wave.choose(g)
	check(not g.wave.aiming,"historical")
	var v:=Vault.new()
	for mask in [-1,.5,8,16,"0",false,null]:check(not v._valid("waves",{"earned":mask}),"badge bounds")
	for mask in 8:check(v._valid("waves",{"earned":mask}),"badge valid")
	print("gates, badge validation and draft checks ",tests," failures ",errors)

func trial(id:int,instant:int,x:float,sign_:int,orders:Array):
	var g:=Model.new()
	g.plans.orders=orders.duplicate()
	g.configure(id)
	g.play()
	var original:=fingerprint(g.sim)
	var ref:=B.new()
	ref.setup(g.roster,g.map_id,g.rng_seed,g.rules,orders)
	var point:=Vector2(x,0)
	var expected:={}
	var expected_fx:Array=[]
	while ref.winner<0 and ref.tick<4500:
		ref.step()
		if ref.tick==instant:ref.surge(point,sign_,1-g.sim.winner)
		if ref.tick in [1,instant,instant-1,instant+1,instant+55] or ref.tick%97==16 or ref.winner>=0:
			expected[ref.tick]=fingerprint(ref)
		if ref.tick<=instant and ref.tick+52>=instant:
			for ev in ref.events:
				if ev.type!="order":expected_fx.append([ref.tick,ev.duplicate(true)])
	g.wave.choose(g)
	g.seek(instant)
	g.wave.place(g,point)
	g.wave.sign_=sign_
	g.wave.cast(g)
	check(g.wave.forked,"casting "+str(id))
	if not g.wave.forked:return
	var in_fork:=fingerprint(g.sim)
	g.wave.cast(g)
	check(fingerprint(g.sim)==in_fork and g.wave.tries==1,"repeat")
	g.play()
	check(fingerprint(g.sim)==expected[ref.tick],"live vs no-checkpoint fork "+str(id))
	var shot=g.sim
	g.reel.begin(g,-1)
	var keys:=expected.keys()
	keys.reverse()
	keys.append_array([instant+1,instant-1,ref.tick,1,instant])
	for t in keys:
		g.seek(t)
		check(fingerprint(g.sim)==expected[t],"seek %d / %d now %d"%[id,t,g.sim.tick])
	var recent:=g.fx.events.filter(func(row):return row[0]<=instant and row[0]+52>=instant)
	var absent:int=0
	for event in expected_fx:
		if event not in recent:absent+=1
	missing+=absent
	print("wave id ",id," tick ",instant," force ",sign_," pos ",point," winner ",shot.winner," result ",shot.alive," end ",ref.tick," seeks ",keys.size()," pre-impact and simultaneous events ",expected_fx.size()," absent after seek ",absent)
	g.reel.close(g)
	g.wave.choose(g)
	g.seek(1)
	g.wave.restore(g)
	check(fingerprint(g.sim)==original,"original report")
func _initialize():
	gates()
	trial(10,90,-2.,-1,[0,0])
	trial(12,72,0.,-1,[0,0])
	trial(0,108,4.,-1,[0,0])
	trial(10,216,-2.,1,[0,0])
	trial(15,120,-1.,1,[1,3])
	trial(3,153,0.,1,[1,3])
	print("checks ",tests," logic mismatches ",errors," events absent after seek ",missing)
	quit(1 if errors else 0)


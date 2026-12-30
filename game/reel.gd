extends RefCounted
## Index actual events as the battle plays. Rebuild a separate simulation for
## any review position; never mutate the battle report, draft or match history.
const B = preload("res://sim/battle.gd")
const EVENTS := {
	"repel":["铁壁反顶",99],"surge":["借潮",139],"throw":["倒海摔",96],"crash":["连环撞击",83],"charge":["破阵冲锋",90],
	"bell":["潮钟震荡",105],"smash":["巨鲸撼海",92],"blast":["烈火冲击",76],
	"hook":["回溪钩",89],"frost":["霜翎",74],"bolt":["逐潮雷",66],
	"dash":["穿叶奇袭",79],"brace":["铁壁援护",50],"block":["盾反",45],"summon":["英灵归阵",84],
	"land":["落地",42],"drum":["奔雷鼓",71],"slash":["白刃战",27],"death":["战线告破",36]
}
var replay_events:Array=[]
var cast_tick:=-1
var cast_point:=Vector2.ZERO
var cast_dir:=1
var cast_team:=0
var tape:=preload("res://game/chronicle.gd").new()
var take:Dictionary={}
var tracking:Array=[]
var candidates:Dictionary={}
var picks:Array=[]
var outcome
var target:=-1
var tag:=""
var mark:=-1
var scrubbing:=false
var resume:=false
var pending:=false
var elevation:=0.

func clear()->void:
	replay_events.clear()
	cast_tick=-1
	tape.clear()
	tracking.clear()
	release_camera()
	candidates.clear()
	picks.clear()
	outcome=null
	target=-1
	mark=-1
	tag=""
	scrubbing=false

func release_camera()->void:
	take={}
	elevation=0.

func track(s)->void:
	tape.capture(s)
	for j in range(tracking.size()-1,-1,-1):
		var c:Dictionary=tracking[j]
		var age:int=s.tick-c.tick
		if age in [10,21,32]:
			var u=s.units[c.duet[1]]
			c.travel.append({"spot":u.pos,"eye":u.lift+.89,"actors":nearby(s,u.pos,c.duet)})
		if age>=32:tracking.remove_at(j)
	if s.events.is_empty():return
	var best:=0
	var winner:Dictionary={}
	var slot:int=s.tick/44
	for e in s.events:
		if not EVENTS.has(e.type) or e.team<0:continue
		var weight:int=EVENTS[e.type][1]
		if e.type=="blast" and e.kind==13:weight+=15
		if weight>best:
			best=weight
			winner=e
	if not winner.is_empty():
		var score:=best+mini(16,s.events.size()*2)
		if not candidates.has(slot) or candidates[slot].rank<score:
			var label:String=EVENTS[winner.type][0]
			if winner.type=="blast" and winner.kind==13:label="燧鼠引爆"
			var duet:Array=[]
			if winner.type=="throw" and mini(winner.actor,winner.victim)>=0:duet=[winner.actor,winner.victim]
			var c:={"actors":nearby(s,winner.pos,duet),"rank":score,"tick":s.tick,"pos":winner.pos,"from":winner.from_pos,"type":winner.type,"name":label,"team":winner.team,"travel":[],"duet":duet}
			if not duet.is_empty():
				c.from=c.pos+s.units[duet[0]].dir
				tracking.append(c)
			candidates[slot]=c

func nearby(s,point:Vector2,duet:Array)->Array:
	var actors:Array[Vector3]=[]
	for u:B.Unit in s._live:
		if u.hp<=0. or u.uid in duet or u.pos.distance_squared_to(point)>100.:continue
		var top:float=2.65 if u.kind in [7,14] else 1.82
		actors.append(Vector3(u.pos.x,u.pos.y,u.lift+top))
	return actors

func choose()->void:
	picks.clear()
	for j in 3:
		var rating:=-1
		var candidate:Dictionary={}
		for c in candidates.values():
			var points:int=c.rank
			for chosen in picks:
				if c.type==chosen.type:points-=42
				if absi(c.tick-chosen.tick)<64:points=-100
				if c.pos.distance_squared_to(chosen.pos)<5.:points-=7
			if points>rating:
				candidate=c
				rating=points
		if candidate.is_empty():break
		picks.append(candidate)
	picks.sort_custom(func(a,b):return a.tick<b.tick)

func begin(g,index:int)->void:
	if not outcome:
		replay_events.clear()
		outcome=g.sim
		g.scene_screen("war")
		g.sim=B.new()
		g.sim.setup(g.roster,g.map_id,g.rng_seed,g.rules,g.plans.orders)
		g.score.switch(true)
		g.linger=0.
	g.director=false
	g.focus=-1
	g.speed=1
	g.lens.shake=0.
	g.lens.unhook()
	release_camera()
	if index>=0 and index<picks.size():
		var c:Dictionary=picks[index]
		take=c
		tag=c.name
		mark=c.tick
		var at:Vector2=c.pos
		elevation=.42 if c.type=="throw" else .13
		var across:Vector2=c.from-at
		if across.length_squared()>0.1 and across.length()<9.:at+=across*(.08 if c.type=="throw" else .46)
		g.lens.aim=Vector3(at.x,1.,at.y)
		g.lens.distance=clampf(5.8+sqrt(float(g.roster.size()))*.26,6.1,14.8)
		g.lens.tilt=.32+smoothstep(65.,300.,g.roster.size())*.29
		g.lens.yaw=clampf(atan2(across.y,absf(across.x)+.01),-.8,.8)*(-1 if across.x>0 else 1)
		if c.type=="bell":g.lens.distance=19.
		if c.type=="surge":g.lens.distance=14.6
		g.lens.vantage(c.actors,g.sim,at,across.normalized(),1.+elevation,c.travel)
		if c.type in ["bell","surge"]:g.lens.tilt=.63
		g.lens.aim.y=g.height(at.x,at.y)+1.+elevation
		g.lens.snap()
		seek(g,maxi(0,mark-28),true)
	else:
		tag="全场"
		elevation=0.
		mark=-1
		g.lens.reset(false,true)
		seek(g,0,true)

func seek(g,to:int,play:bool)->void:
	if not outcome:return
	resume=play
	g.paused=true
	g.focus=-1
	g.accumulator=0.
	target=clampi(to,0,outcome.tick)
	g.lens.unhook()
	pending=true

func load_point(g)->void:
	pending=false
	if tape.restore(g.sim,target,g.fx):
		replay_events=tape.restored_events.duplicate()
		if g.army is Object and g.army.has_method(&"reset_session"):g.army.reset_session()
		else:g.army.states.clear()
	elif target<g.sim.tick:
		replay_events.clear()
		g.fx.clear()
		g.sim.setup(g.roster,g.map_id,g.rng_seed,g.rules,g.plans.orders)
		if g.army is Object and g.army.has_method(&"reset_session"):g.army.reset_session()
		else:g.army.states.clear()

func replay_step(s:B)->void:
	s.step()
	if s.tick==cast_tick:s.surge(cast_point,cast_dir,cast_team)
	if not s.events.is_empty():replay_events.append([s.tick,s.events.duplicate()])
	while not replay_events.is_empty() and replay_events[0][0]+52<s.tick:replay_events.pop_front()

func advance(g,dt:float)->void:
	if g.panel!="":return
	if target>=0:
		var until:=Time.get_ticks_usec()+10900
		if pending:load_point(g)
		while g.sim.tick<target and g.sim.winner<0:
			replay_step(g.sim)
			if target-g.sim.tick<53:
				for e in g.sim.events:
					if e.type!="order":g.fx.add_event(e,g.sim.time)
			if Time.get_ticks_usec()>until:return
		target=-1
		g.paused=not resume
		if scrubbing:g.paused=true
	if not g.paused:
		g.accumulator=minf(.35,g.accumulator+dt*g.SPEEDS[g.speed])
		while g.accumulator>=B.STEP and g.sim.winner<0:
			replay_step(g.sim)
			g.consume(true)
			g.accumulator-=B.STEP
		if g.sim.winner>=0:
			g.paused=true
			g.accumulator=0.
			if g.sim.tick!=outcome.tick or g.sim.damage!=outcome.damage:g.notice("重演结果与战报不同")
		if g.director:g.director_time+=dt

	if not take.is_empty() and not take.duet.is_empty() and absi(g.sim.tick-mark)<=49 and maxi(take.duet[0],take.duet[1])<g.sim.units.size():
		g.lens.follow_pair(g.sim,take.duet)
		elevation=g.lens.extra_height

func maneuver(g,i:int)->void:
	var entry:Array=g.plans.round_events[i]
	begin(g,-1)
	mark=entry[0]
	tag=B.ORDER_PHASES[g.sim.orders[entry[1]]][entry[2]]
	g.lens.distance=36.
	g.lens.tilt=.99
	g.lens.yaw=.0
	g.lens.snap()
	seek(g,maxi(0,mark-24),true)

func close(g)->void:
	if not outcome:return
	g.sim=outcome
	outcome=null
	target=-1
	scrubbing=false
	g.scene_screen("result")
	g.director=false
	g.score.switch(false)
	g.hud.invalidate()

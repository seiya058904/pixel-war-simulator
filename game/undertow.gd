extends RefCounted
## A single reversible fork from a completed, unmodified battle.
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const Reel=preload("res://game/reel.gd")
const CASES=[10,12,0]
const TITLES=["冰上角力","引火入阵","截断援军"]
const CLUES=["抓投前聚拢敌人，让巨鲸打到更多目标。","在燧鼠起爆前，把弓手卷进火线。","别让炮手安稳地留在后排。"]
var lesson:=-1
var old:Dictionary={}
var original:Dictionary={}
var aiming:=false
var forked:=false
var instant:=-1
var point:=Vector2.ZERO
var sign_:=-1
var side:=0
var tries:=0
var affected:=[0,0]
var best:=-1
var opening:=false
var cine_until:=-1
var badges:=0

func special()->bool:return lesson>=0 or forked or aiming
func allowed(g)->bool:
	return not (g.budget or g.voyage.active or g.watching_last or g.plans.problem>=0) and g.sim.tick>2

func start(g,index:int)->void:
	if lesson<0:
		old={"map":g.map_id,"case":g.active_case,"budget":g.budget,"units":g.roster,"seed":g.rng_seed,
			"rules":g.rules,"tally":g.tally,"cost":g.cost,"orders":g.plans.orders,"prior":g.prior,"memory":g.memory}
	clear_trial()
	lesson=index
	if index==1:sign_=1
	g.active_case=CASES[index]
	g.rng_seed=7412+317*g.active_case
	g.plans.orders=[0,0]
	g.budget=0
	g.rules=0
	g.prior={}
	g.memory={}
	g.switch_map(S.MAP_IDS[g.active_case])
	g.roster=S.make(g.active_case)
	g.refresh()
	g.start_war(true)
	opening=true
	g.speed=3
	g.notice("先看原局   ·   战后倒回战场，借一次潮浪翻盘",3.7)

func clear_trial()->void:
	original={}
	opening=false
	forked=false
	aiming=false
	cine_until=-1
	instant=-1
	tries=0
	best=-1
	sign_=-1
	point=Vector2.ZERO

func leave(g)->void:
	clear_trial()
	if lesson<0:return
	lesson=-1
	g.switch_map(old.map)
	g.active_case=old.case
	g.budget=old.budget
	g.roster=old.units
	g.rng_seed=old.seed
	g.rules=old.rules
	g.tally=old.tally
	g.cost=old.cost
	g.plans.orders=old.orders
	g.prior=old.prior
	g.memory=old.memory
	old={}

func store_original(g)->void:
	original={"reel":g.reel,"sim":g.sim,"journal":g.journal,"spells":g.spells,"orders":g.plans.round_events}
	side=1-g.sim.winner if g.sim.winner!=2 else 0

func restore(g)->void:
	if original.is_empty():return
	g.stream.close()
	if g.reel.outcome:g.reel.close(g)
	g.reel=original.reel
	g.sim=original.sim
	g.journal=original.journal
	g.spells=original.spells
	g.plans.round_events=original.orders
	forked=false
	aiming=false
	cine_until=-1
	g.scene_screen("result")
	g.director=false
	g.score.switch(false)
	g.hud.invalidate()

func choose(g)->void:
	if g.mode!="result" or not allowed(g):return
	opening=false
	if original.is_empty():store_original(g)
	if forked:restore(g)
	g.reel.begin(g,-1)
	g.director=false
	g.paused=true
	aiming=true
	if instant<0:
		instant=[90,72,108][lesson] if lesson>=0 else mini(102,maxi(1,g.reel.outcome.tick/3))
		point=Vector2.ZERO
		if lesson<0 and not g.reel.picks.is_empty():
			var pick:Dictionary=g.reel.picks[0]
			instant=maxi(1,pick.tick-11)
			point=pick.pos.snapped(Vector2(.25,.25))
			sign_=1
	g.lens.tilt=1.02
	g.lens.distance=clampf(23.+sqrt(float(g.roster.size()))*.5,24.,40.)
	g.lens.yaw=.0
	g.lens.aim=Vector3(point.x,.4,point.y+1.05)
	g.lens.snap()
	locate(g,instant)
	g.toast_left=0.
	g.hud.invalidate()

func locate(g,tick:int)->void:
	if not aiming:return
	instant=clampi(tick,1,maxi(1,g.reel.outcome.tick-1))
	g.reel.seek(g,instant,false)

func place(g,p:Vector2)->void:
	if not p.is_finite():return
	point=p.clamp(-B.HALF_SIZE,B.HALF_SIZE).snapped(Vector2(.25,.25))
	g.score.play("place",.52,1.12)
	recount(g)

func recount(g)->void:
	affected=[0,0]
	for u:B.Unit in g.sim.units:
		if u.hp>0. and u.pos.distance_squared_to(point)<B.SURGE_RADIUS*B.SURGE_RADIUS:
			affected[u.team]+=1

func cast(g)->void:
	if not aiming or g.reel.target>=0 or g.sim.tick!=instant or g.sim.winner>=0:return
	recount(g)
	if affected[0]+affected[1]==0:
		g.notice("圈内还没有战士，请换个落点")
		return
	var source:Reel=original.reel
	# Prefix checkpoints are immutable. The fork owns all later rows and events.
	source.outcome=null
	source.release_camera()
	g.reel=Reel.new()
	g.reel.cast_tick=instant
	g.reel.cast_point=point
	g.reel.cast_dir=sign_
	g.reel.cast_team=side
	for f in source.tape.frames:
		if f.tick>=instant:break
		g.reel.tape.frames.append(f)
	g.reel.tape.recent=source.replay_events.duplicate()
	g.journal=original.journal.slice(0,int(instant/30.)+1)
	g.spells=original.spells.filter(func(e):return e[0]<=instant/30.)
	g.plans.round_events=original.orders.filter(func(e):return e[0]<=instant)
	aiming=false
	forked=true
	tries+=1
	g.sim.events.clear()
	g.sim.surge(point,sign_,side)
	g.reel.track(g.sim)
	g.consume(true)
	if g.roster.size()>=g.BattleQueue.CUTOVER:
		g.stream.close()
		var world:B=g.sim
		var view:=B.new()
		view.rules=world.rules
		view.map_id=world.map_id
		view.seed_value=world.seed_value
		view.orders.assign(world.orders)
		g.BattleQueue.copy_visible(world,view)
		g.stream=g.BattleQueue.new()
		if g.stream.launch(world,g.reel):g.sim=view
	g.score.switch(true)
	g.paused=false
	g.speed=2
	g.accumulator=0.
	g.linger=0.
	g.anim=0.
	g.focus=-1
	g.director=true
	g.director_time=0.
	g.lens.unhook()
	g.lens.director_cut=-1
	cine_until=instant+54
	g.hud.invalidate()

func aim_action(g)->bool:
	if not forked or g.reel.outcome or g.sim.tick>=cine_until:return false
	var p:=smoothstep(0.,1.,1.-(cine_until-g.sim.tick)/54.)
	g.lens.aim=Vector3(point.x,.8,point.y)
	g.lens.distance=lerpf(14.8,10.8,p)
	g.lens.tilt=lerpf(.74,.34,p)
	g.lens.yaw=lerpf(-.19,.29,p)
	g.lens.clear_path(g.sim,point)
	g.lens.director_cut=0
	g.director_time=3.1
	return true

func finish(g)->void:
	if not forked:return
	if g.sim.winner!=side:return
	best=maxi(best,g.sim.alive[side])
	if lesson>=0 and not badges&(1<<lesson):
		badges|=1<<lesson
		if not g.store.store("waves",{"earned":badges}):g.notice("借潮印记未能保存")

func handle(g,cmd:String,val:int)->bool:
	match cmd:
		"wave":start(g,val)
		"aim":choose(g)
		"repulse":sign_=val
		"origin":restore(g)
		"cast":cast(g)
		"nudge":locate(g,instant+val)
		"refocus":
			g.lens.aim=Vector3(point.x,.4,point.y+1.)
			g.lens.distance=26.
			g.lens.tilt=1.02
			g.lens.yaw=.0
		_:return false
	return true

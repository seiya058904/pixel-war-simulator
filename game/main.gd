extends Node3D

const B = preload("res://sim/battle.gd")
const S = preload("res://game/scenarios.gd")
const Island = preload("res://lands/island.gd")
const Army = preload("res://roles/army.gd")
const Lens = preload("res://game/lens.gd")
const Fx = preload("res://game/particles.gd")
const Score = preload("res://game/score.gd")
const Vault = preload("res://game/vault.gd")
const Catalog=preload("res://game/catalog.gd")
const Hud = preload("res://game/hud.gd")
const SPEEDS := [.25,.5,1.,2.,4.]
const SIDES := ["朱军","青军"]
const SHAKE_POWER := {"surge":.194,"repel":.126,"bell":.173,"smash":.152,"blast":.115,"throw":.099,"land":.06,"crash":.068,"charge":.082}
const BattleQueue=preload("res://game/battle_queue.gd")
var stream:=BattleQueue.new()
var blocking:=false
var sim:=B.new()
var plans:=preload("res://game/plans.gd").new()
var depot:=preload("res://game/depot.gd").new()
var drill:=preload("res://game/practice.gd").new()
var wave:=preload("res://game/undertow.gd").new()
var gentle:=false
var reel:=preload("res://game/reel.gd").new()
var chapter:=0
var voyage:=preload("res://game/voyage.gd").new()
var aboard:Dictionary={}
var scored:=false
var detail_bank:=0
var prior:Dictionary={}
var memory:Dictionary={}
var land
var army:=Army.new()
var lens:=Lens.new()
var fx:=Fx.new()
var detail_base:=21.
var next_ui:=0.
var army_epoch:=1
var _last_war_ui:Array=[]
var _map_rocks:Array[Vector2]=[]
var _map_hgrid:=PackedFloat32Array()
var _wui_valid:=false
var _wui_tick:=-1
var _wui_flags:=-1
var _wui_focus:=-2
var _wui_target:=-2
var _wui_fps:=-1
var _wui_hover:=""
var _wui_size:=Vector2.ZERO
var score:=Score.new()
var store:=Vault.new()
var hud:=Hud.new()
var options:=Vault.DEFAULTS.duplicate()
var mode:="home"
var panel:=""
var last_panel:=""
var anim:=0.
var clock:=0.
var map_id:=-1
var roster:Array=[]
var active_case:=-1
var rng_seed:=7412
var pick_kind:=0
var side:=0
var stance:=0
var form:=0
var budget:=0
var rules:=0
var seed_text:=""
var tally:=[0,0]
var cost:=[0,0]
var history:Array=[]
var future:Array=[]
var journal:Array=[]
var spells:Array=[]
var slots:Array=[]
var confirm_index:=-1
var click_mode:=0
var checkpoint:=false
var old_pos:=Vector2.INF
var cursor:=Vector2.INF
var preview:Array=[]
var mouse:=Vector2.ZERO
var spinning:=false
var panning:=false
var speed:=2
var accumulator:=0.
var paused:=false
var director:=false
var cinema:=false
var director_time:=0.
var focus:=-1
var linger:=0.
var tide:=0.
var toast:=""
var toast_left:=0.
var stage:Array=[]
var hero_angle:=0.
var last_battle:Dictionary={}
var has_board:=false
var demo:Node
var quick_play:=false
var autosave_wait:=-1.
var qa:=false
var restore:Dictionary={}
var shutting_down:=false
var watching_last:=false
var draft:Dictionary={}

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	blocking=OS.has_feature("movie") or "--fixed-fps" in OS.get_cmdline_args()
	qa="--trial4" in args or "--v4" in args or "--rush" in args or "--lens" in args or "--paths" in args or "--v3" in args or "--focus" in args or "--orders" in args or "--duet" in args or "--study" in args or "--v2" in args or "--verify" in args or "--film" in args or "--tour" in args or "--bench" in args or "--soak" in args
	if "--review" in args:store.root="user://review_%s_"%OS.get_process_id()
	elif qa:store.root="user://verify_%s_"%OS.get_process_id()
	else:
		var data:=store.read("config")
		if not data.is_empty(): options=data
		last_battle=store.read("last")
		restore=store.read("autosave")
	gentle="--gentle" in args
	if not qa and Engine.max_fps==0:Engine.max_fps=60 if gentle else 144
	wave.badges=int(store.read("waves").get("earned",0))
	plans.seals=int(store.read("seals").get("earned",0))
	var route:Dictionary=store.read("voyage")
	if route.is_empty():voyage.create(8193)
	else:voyage.load_log(route)
	get_tree().auto_accept_quit=false
	get_window().min_size=Vector2i(960,540)
	add_child(score)
	add_child(lens)
	add_child(army)
	add_child(fx)
	var layer:=CanvasLayer.new()
	add_child(layer)
	hud.g=self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	switch_map(0)
	add_child(depot)
	apply_settings()
	open_home()
	if qa:
		lens.freeze_controls=true
		demo=load("res://game/verification.gd").new()
		add_child(demo)
		demo.begin(self,args)
	print("PIXEL_WAR_READY 4.2.2 ",RenderingServer.get_video_adapter_name())

func _exit_tree()->void:
	stream.close()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_WM_GO_BACK_REQUEST:
		shutdown()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		stop_drag()
		if mode=="war" and not qa: paused=true

func shutdown()->void:
	if shutting_down:return
	shutting_down=true
	stream.close()
	if has_board:save_auto()
	if not qa:save_settings()
	set_process(false)
	set_process_input(false)
	score.set_process(false)
	for p in score.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer3D:
			p.stop()
			p.stream=null
	await get_tree().create_timer(.15).timeout
	get_tree().quit()

func stop_drag()->void:
	reel.scrubbing=false
	spinning=false
	panning=false
	click_mode=0
	checkpoint=false
	old_pos=Vector2.INF

func height(x:float,z:float)->float:
	return Island.sample_grid(_map_hgrid,x,z) if not _map_hgrid.is_empty() else Island.height_at(map_id,x,z)

func switch_map(which:int)->void:
	if map_id==which:return
	if land:
		remove_child(land)
		land.queue_free()
	map_id=which
	_map_rocks=B.rocks(which)
	_map_hgrid=Island.height_grid(which)
	land=Island.new()
	add_child(land)
	land.build(which)
	score.region=which
	fx.prepare(height,which)
	tide=0.
	quality()

func quality()->void:
	var tier:=0 if gentle else int(options.quality)
	get_viewport().scaling_3d_scale=[.68,.86,1.][tier]
	get_viewport().msaa_3d=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][tier]
	detail_base=[10.,15.,21.][tier]
	army.detail_range=detail_base
	army.cast_shadows=tier>0
	fx.limit=[48,88,135][tier]
	for child in land.get_children():
		if child is WorldEnvironment:child.environment.ssao_enabled=tier>0
		if child is DirectionalLight3D:child.shadow_enabled=tier>0 and child.name==&"Sun"

func apply_settings()->void:
	score.vol=options.music*.1
	score.fx=options.sound*.1
	quality()
	if not gentle and not qa and not "--review" in OS.get_cmdline_user_args():
		var full:=get_window().mode==Window.MODE_FULLSCREEN
		if full!=options.full:get_window().mode=Window.MODE_FULLSCREEN if options.full else Window.MODE_WINDOWED

func save_settings()->void:
	if not store.store("config",options):notice("设置未能写入，请检查磁盘空间")
func notice(s:String,seconds:=2.1)->void:
	toast=s
	toast_left=seconds
	_wui_valid=false
func record()->Dictionary:
	return {"map":map_id,"seed":rng_seed,"case":active_case,"rules":rules,"plans":plans.orders.duplicate(),"units":roster.duplicate(true),"stamp":Time.get_datetime_string_from_system(false,true).left(16)}
func save_auto()->void:
	autosave_wait=-1.
	if drill.active or wave.special() or qa or not has_board or watching_last or voyage.active or plans.problem>=0:return
	restore=record()
	if not store.store("autosave",restore):notice("自动存档失败，请检查磁盘空间")

func restore_board(data:Dictionary)->void:
	prior.clear()
	memory.clear()
	active_case=data.case
	rules=int(data.get("rules",0))
	plans.orders=data.get("plans",[0,0]).duplicate()
	budget=S.BUDGETS[active_case] if active_case>=0 else 0
	rng_seed=data.seed
	switch_map(data.map)
	roster=data.units.duplicate(true)
	history.clear()
	future.clear()
	side=0
	deploy(true)

func preset(i:int)->void:
	end_review()
	prior.clear()
	memory.clear()
	if i>=0:
		for j in S.PAGES.size():
			if i in S.PAGES[j]:chapter=j
	active_case=i
	rules=0
	plans.orders=[0,0]
	budget=S.BUDGETS[i] if i>=0 else 0
	side=0
	pick_kind=0
	form=0
	stance=0
	history.clear()
	future.clear()
	rng_seed=7412+maxi(i,0)*317
	switch_map(S.MAP_IDS[i] if i>=0 else 0)
	roster=S.make(i)
	deploy(true)
	if i>=0:notice(S.NOTES[i],3.5)

func scene_screen(name_:String)->void:
	stream.close()
	army_epoch+=1
	_last_war_ui.clear()
	mode=name_
	overlay("")
	anim=.0
	toast_left=0.
	cinema=false
	focus=-1
	stop_drag()
	fx.clear()
	fx.visible=name_ in ["edit","war","result"]
	paused=false

func overlay(name_:String)->void:
	panel=name_
	confirm_index=-1
	stop_drag()
	if name_=="files":
		slots.clear()
		for i in 4:slots.append(store.read("slot"+str(i)))
	hud.invalidate()

func launch_leg(choice:int)->void:
	if voyage.active or voyage.done() or mode!="home" or panel!="voyage":return
	aboard={"map":map_id,"case":active_case,"budget":budget,"roster":roster,"seed":rng_seed,"rules":rules,"tally":tally,"cost":cost}
	voyage.active=true
	plans.start_route()
	voyage.signed=voyage.offers[choice]
	voyage.leg=voyage.picks.size()+1
	scored=false
	active_case=-1
	rules=0
	budget=0
	rng_seed=voyage.battle_seed()
	switch_map(voyage.map_index())
	roster=voyage.roster(choice)
	refresh()
	start_war(true)
	notice("海路远征   /   第 %d 战    ·    %s 加入朱军"%[voyage.leg,voyage.TEAMS[voyage.signed][0]])

func suspend_route()->void:
	if not voyage.active:return
	voyage.active=false
	plans.end_route()
	switch_map(aboard.map)
	active_case=aboard.case
	budget=aboard.budget
	roster=aboard.roster
	rng_seed=aboard.seed
	rules=aboard.rules
	tally=aboard.tally
	cost=aboard.cost
	aboard.clear()

func open_home()->void:
	if reel.outcome:reel.close(self)
	drill.leave(self)
	wave.leave(self)
	plans.leave_puzzle(self)
	suspend_route()
	end_review()
	if has_board:save_auto()
	score.switch(false)
	scene_screen("home")
	hero_angle=0.
	show_figures()
	if store.issues.get("autosave",false):notice("上次存档有损坏，已忽略无效记录",4.)

func figure(k:int,t:int,x:float,z:float,angle:float)->void:
	var actor:=B.Unit.new()
	actor.kind=k
	actor.team=t
	actor.uid=stage.size()
	actor.pos=Vector2(x-10.,z)
	actor.dir=Vector2(sin(angle),cos(angle))
	actor.hp=B.TYPES[k].hp
	actor.max_hp=actor.hp
	actor.swing=B.SWING[k]
	stage.append(actor)

func show_figures()->void:
	army_epoch+=1
	stage.clear()
	if mode=="book":figure(pick_kind,side,0.,6.,hero_angle-.37)
	else:
		figure(0,0,.45,6.65,-.44)
		figure(10,0,2.54,5.62,-.54)
		figure(8,1,-.96,5.21,.5)
		figure(7,1,1.24,4.20,-.23)
		figure(11,0,-2.29,3.84,.12)

func deploy(reset:=false)->void:
	if reel.outcome:reel.close(self)
	wave.leave(self)
	end_review()
	if budget>0:side=0
	has_board=true
	score.switch(false)
	scene_screen("edit")
	lens.reset(true,reset)
	refresh()

func refresh()->void:
	army_epoch+=1
	tally=[0,0]
	cost=[0,0]
	for u in roster:
		tally[u.team]+=1
		cost[u.team]+=B.TYPES[u.kind].cost
	sim.setup(roster,map_id,rng_seed,rules,plans.orders)
	autosave_wait=.72

func start_war(repeat:=false)->void:
	if tally[0]==0 or tally[1]==0:
		notice("两军都需要至少一名战士")
		return
	if budget>0 and cost[0]>budget:
		notice("朱军超出军费")
		return
	stream.close()
	reel.clear()
	if not drill.active and not wave.special():plans.begin(self)
	else:plans.round_events.clear()
	scene_screen("war")
	if not repeat and not drill.active and not wave.special() and not qa and not voyage.active and plans.problem<0:
		save_auto()
		last_battle=record()
		if not store.store("last",last_battle):notice("对战记录写入失败")
	stream=BattleQueue.new()
	if roster.size()>=BattleQueue.CUTOVER:
		var world:=B.new()
		world.setup(roster,map_id,rng_seed,rules,plans.orders)
		var view:=B.new()
		view.rules=world.rules
		view.map_id=world.map_id
		view.seed_value=world.seed_value
		view.orders.assign(world.orders)
		BattleQueue.copy_visible(world,view)
		if stream.launch(world,reel):
			sim=view
		else:
			sim=world
	else:
		sim.setup(roster,map_id,rng_seed,rules,plans.orders)
	speed=2
	linger=0.
	director=true
	director_time=0.
	accumulator=0.
	journal=[[tally[0],tally[1]]]
	spells.clear()
	lens.reset(false)
	score.switch(true)
	score.play("drum")
	notice("潮钟静默  ·  击溃敌军" if rules&B.SILENT_BELL else "争夺中央潮钟  ·  圈内人数占优即可蓄能",2.7)

	if drill.active:drill.begin(self)

func finish()->void:
	reel.choose()
	if not drill.active and not wave.special():plans.end(self)
	wave.finish(self)
	toast_left=0.
	if voyage.active and not scored:
		scored=true
		voyage.resolve(sim.winner==0)
		if not store.store("voyage",voyage.state()):notice("远征进度保存失败")
	if not drill.active and not wave.special() and not watching_last and not voyage.active:
		prior=memory.duplicate(true)
		memory={"plans":plans.orders.duplicate(),"winner":sim.winner,"alive":sim.alive.duplicate(),"tick":sim.tick,"cost":cost.duplicate(),"map":map_id,"seed":rng_seed,"rules":rules}
	mode="result"
	cinema=false
	anim=0.
	director=false
	reel.release_camera()
	lens.unhook()
	journal.append(sim.alive.duplicate())
	score.switch(false)
	score.play("win")
	if budget>0 and sim.winner==0 and not watching_last:
		options.stars |= (1<<S.TRIALS.find(active_case))
		save_settings()
	hud.invalidate()

func history_point()->void:
	history.append([roster.duplicate(true),map_id,rng_seed,rules,plans.orders.duplicate()])
	if history.size()>48:history.pop_front()
	future.clear()
func undo(redo:bool)->void:
	var src:=future if redo else history
	var dst:=history if redo else future
	if src.is_empty():return
	dst.append([roster.duplicate(true),map_id,rng_seed,rules,plans.orders.duplicate()])
	var prev:Array=src.pop_back()
	roster=prev[0]
	switch_map(prev[1])
	rng_seed=prev[2]
	rules=prev[3]
	plans.orders=prev[4].duplicate()
	refresh()
func valid_point(p:Vector2,k:int,t:int)->bool:
	if not p.is_finite():return false
	var radius:float=B.RADIUS[k]
	if p.x*(t*2-1)<S.CENTER_GAP or absf(p.x)>24.-radius or absf(p.y)>14.-radius:return false
	var rr2:=(1.65+radius)*(1.65+radius)
	for rock in _map_rocks:
		if rock.distance_squared_to(p)<rr2:return false
	for entry in roster:
		if absf(entry.x-p.x)<1.8 and Vector2(entry.x,entry.z).distance_squared_to(p)<pow(radius+B.RADIUS[entry.kind],2.):return false
	return true
func brush_points()->Array:
	var list:=[]
	if not cursor.is_finite() or absf(cursor.x)>30. or absf(cursor.y)>19.: return list
	var available:int=budget-cost[side]
	var space:=S.LIMIT-roster.size()
	for p in S.brush(form,side,cursor.snapped(Vector2(.1,.1)),pick_kind):
		var can:bool=space>0 and (not budget or available>=B.TYPES[pick_kind].cost) and valid_point(p,pick_kind,side)
		if can:
			space-=1
			available-=B.TYPES[pick_kind].cost
		list.append([p,can])
	return list

func paint()->void:
	if (budget>0 and side!=0) or click_mode==0 or not cursor.is_finite() or hud.blocked(mouse):return
	if old_pos.is_finite() and old_pos.distance_to(cursor)<(.55 if click_mode==2 else 1.09):return
	old_pos=cursor
	var changed:=false
	if click_mode==2:
		var best:=1.45
		var which:=-1
		for i in roster.size():
			var e:Dictionary=roster[i]
			if budget>0 and e.team==1:continue
			var d:=Vector2(e.x,e.z).distance_squared_to(cursor)
			if d<best:
				which=i
				best=d
		if which!=-1:
			if not checkpoint:history_point()
			roster.remove_at(which)
			changed=true
	else:
		for pair in brush_points():
			if not pair[1]:continue
			if not checkpoint and not changed:history_point()
			roster.append(S.entry(side,pick_kind,pair[0],stance))
			changed=true
		if not changed and not checkpoint:
			if roster.size()>=S.LIMIT:notice("战场已满  ·  最多 1000 名")
			elif budget and cost[0]+B.TYPES[pick_kind].cost>budget:notice("剩余军费不足")
			elif cursor.x*(side*2-1)<S.CENTER_GAP:notice("请在%s一侧布阵"%SIDES[side])
			else:notice("位置被占用或超出边界",1.2)
	if changed:
		checkpoint=true
		score.play("place",.7,1.14 if click_mode==1 else .67)
		refresh()

func surprise()->void:
	if budget>0:return
	history_point()
	rng_seed=randi_range(1,999999)
	var dice:=RandomNumberGenerator.new()
	dice.seed=rng_seed
	roster.clear()
	for army_id in 2:
		var funds:=5600
		for r in 8:
			var pool:Array=[[0,1,9,14,7,13],[0,1,10,9],[3,8,13],[2,12,15,6],[4,11],[5,6,15],[0,1,2],[0,13]][r]
			var kind:int=pool[dice.randi_range(0,pool.size()-1)]
			var amount:=dice.randi_range(4,7)
			var order:=2 if r==2 else (3 if r<2 and dice.randf()<.56 else 0)
			for j in amount:
				var pos:=Vector2((7.9+r*2.1)*(2*army_id-1),(j-(amount-1)*.5)*2.63)
				if r==2:pos.y+=3.6*signf(pos.y+.1)
				var price:int=B.TYPES[kind].cost
				if funds>=price and valid_point(pos,kind,army_id):
					roster.append(S.entry(army_id,kind,pos,order))
					funds-=price
	refresh()
	notice("两军已重组  ·  每侧军费上限 5600  ·  可撤销")

func modify(command:String,which:=-1)->void:
	if budget>0 and side!=0:return
	if budget>0 and command not in ["clear","undo","redo"]:
		notice("试炼中仅可编辑朱军阵容")
		return
	match command:
		"undo","redo":undo(command=="redo")
		"clear":
			history_point()
			roster=roster.filter(func(u):return u.team!=side)
			refresh()
		"mirror":
			if tally[side]>S.LIMIT/2:
				notice("镜像后超过 1000 名上限")
				return
			history_point()
			var own:=roster.filter(func(u):return u.team==side)
			roster=own.duplicate(true)
			for e in own:
				e.team=1-side
				e.x=-e.x
				if valid_point(Vector2(e.x,e.z),e.kind,e.team):roster.append(e)
			if own.size()*2!=roster.size():notice("已跳过岩石旁或过密的镜像位置")
			refresh()
		"map":
			history_point()
			switch_map(which if which>=0 else (map_id+1)%S.MAPS.size())
			var n:=roster.size()
			roster=roster.filter(func(u):
				for p in B.rocks(map_id):
					if p.distance_to(Vector2(u.x,u.z))<B.RADIUS[u.kind]+1.65:return false
				return true)
			refresh()
			if roster.size()<n: notice("岩石占位移除 %d 名  ·  可撤销"%(n-roster.size()))
			else:notice(S.GROUND[map_id])
		"seed":
			history_point()
			rng_seed=randi_range(1,999999)
			refresh()
			notice("新种子  %06d"%rng_seed)
func select_actor(position_2d:Vector2)->void:
	var nearest:=pow(clampf(900./lens.zoom,24.,90.),2.)
	focus=-1
	director=false
	reel.release_camera()
	lens.unhook()
	for u in sim.units:
		if u.hp<=0.:continue
		var p:=fx.ground(u.pos,.85+u.lift)
		if lens.is_position_behind(p):continue
		var d:=lens.unproject_position(p).distance_squared_to(position_2d)
		if d<nearest:
			nearest=d
			focus=u.uid
	if focus>=0:
		lens.distance=minf(lens.distance,9.)
		lens.tilt=.29

func end_review()->void:
	if not watching_last:return
	watching_last=false
	if not draft.data.is_empty():
		var data:Dictionary=draft.data
		active_case=data.case
		rules=int(data.get("rules",0))
		plans.orders=data.get("plans",[0,0]).duplicate()
		budget=S.BUDGETS[active_case] if active_case>=0 else 0
		rng_seed=data.seed
		switch_map(data.map)
		roster=data.units.duplicate(true)
		history=draft.history
		future=draft.future
		pick_kind=draft.kind
		side=draft.side
		stance=draft.stance
		form=draft.form
		has_board=bool(draft.get("has",true))
		refresh()
	elif not draft.is_empty():
		has_board=bool(draft.get("has",false))
	draft.clear()

func close_panel()->void:
	if panel in ["settings","guide"] and last_panel!="":
		overlay(last_panel)
		last_panel=""
	else:overlay("")

func action(cmd:String)->void:
	if cmd.is_empty() or cmd=="_":return
	if cmd!="cast":score.play("click",.44)
	var key:=cmd.get_slice(":",0)
	var value:=cmd.get_slice(":",1).to_int()
	hud.invalidate()
	if drill.handle(self,key,value):return
	if wave.handle(self,key,value):return
	if mode=="result" and key in ["replay","gallery","council","edit"] and not wave.special():wave.clear_trial()
	if mode=="result" and wave.opening:wave.opening=false
	match key:
		"challenges":
			if mode!="home":open_home()
			overlay("challenges")
		"puzzle":plans.puzzle(self,value)
		"pair":plans.matrix(self,value)
		"council":
			if mode in ["edit","result"] and not drill.active and not wave.special() and not voyage.active and not watching_last:
				plans.prepare(self)
				overlay("council")
		"squad":
			if not budget and plans.problem<0:plans.squad=value
		"directive":plans.pick(value,budget>0 or plans.problem>=0)
		"decree":plans.commit(self,mode=="result")
		"portorder":plans.cycle_naval(value)
		"voyage":
			if voyage.active:open_home()
			voyage.confirm=false
			overlay("voyage")
		"sail":launch_leg(value)
		"newroute":
			if not voyage.confirm and not voyage.done():
				voyage.confirm=true
			else:
				voyage.create(randi_range(1,999999))
				if not store.store("voyage",voyage.state()):notice("远征进度保存失败")
		"sandbox":preset(0)
		"continue":
			if has_board:deploy(true)
			elif not restore.is_empty(): restore_board(restore)
		"new":preset(-1)
		"gallery":overlay("gallery")
		"chapter":chapter=value
		"grounds":
			if not budget:overlay("grounds")
			else:notice("试炼使用固定战场")
		"island":
			overlay("")
			if value!=map_id:modify("map",value)
		"surprise":surprise()
		"bank":
			pick_kind=Catalog.unit(value,Catalog.row(pick_kind))
			if mode=="book":
				hero_angle=0.
				show_figures()
		"ledger":detail_bank=value
		"maneuver":reel.maneuver(self,value)
		"reel":
			overlay("")
			reel.begin(self,value)
		"report":
			if wave.aiming:wave.restore(self)
			else:reel.close(self)
		"jump":
			if reel.outcome:reel.seek(self,sim.tick+value,false)
		"rules":
			if budget:notice("试炼使用固定战场规则")
			else:
				seed_text=""
				overlay("rules")
		"rule":
			if not budget and value in [0,1,2,3]:
				history_point()
				rules^=1<<value
				refresh()
		"default":
			if not budget:
				if rules:history_point()
				rules=0
				seed_text=""
				refresh()
		"apply":
			if seed_text!="" and seed_text.to_int()==0:
				seed_text=""
				notice("种子范围为 1 到 999999")
				overlay("")
				return
			if not budget and seed_text.to_int()>0:
				if rng_seed!=seed_text.to_int():history_point()
				rng_seed=seed_text.to_int()
				seed_text=""
				refresh()
			overlay("")
		"case":preset(value)
		"menu":overlay("menu")
		"home":open_home()
		"quit":
			shutdown()
		"guide","settings":
			last_panel=panel
			overlay(key)
		"files":overlay("files")
		"detail":
			detail_bank=0
			overlay("detail")
		"close":close_panel()
		"book":
			quick_play=mode=="edit"
			scene_screen("book")
			hero_angle=0.
			show_figures()
		"back":
			if quick_play:
				if budget:side=0
				deploy(true)
			else:open_home()
		"kind":
			pick_kind=value
			if mode=="book":
				hero_angle=0.
				show_figures()
		"side":
			if budget and mode=="edit":
				notice("试炼只能布置朱军")
				return
			side=value
			if mode=="book":show_figures()
		"form":form=value
		"stance":stance=value
		"undo","redo","mirror","clear","map","seed":modify(key)
		"reset":
			focus=-1
			director=false
			reel.release_camera()
			lens.unhook()
			lens.reset(mode=="edit")
		"go":start_war()
		"edit":
			if drill.active:drill.show(self)
			elif wave.lesson>=0:open_home()
			elif plans.problem>=0:action("challenges")
			elif voyage.active:
				open_home()
				overlay("voyage")
			else:deploy()
		"replay":
			if wave.forked:
				reel.begin(self,-1)
				speed=2
				director=true
				director_time=0.
			else:start_war(true)
		"last":
			if last_battle.is_empty():return
			# A historical battle must never replace the player's active draft.
			draft={"has":has_board,"data":record() if has_board else restore.duplicate(true),
				"history":history.duplicate(true),"future":future.duplicate(true),
				"side":side,"kind":pick_kind,"form":form,"stance":stance}
			restore_board(last_battle)
			watching_last=true
			autosave_wait=-1.
			start_war(true)
		"pause":paused=not paused
		"speed":
			paused=false
			speed=value
		"director":
			focus=-1
			reel.release_camera()
			lens.unhook()
			director=not director
			director_time=0.
			lens.director_cut=-1
		"clean":cinema=not cinema
		"load":
			if not slots[value].is_empty():restore_board(slots[value])
		"save":
			if not slots[value].is_empty() and confirm_index!=value:
				confirm_index=value
				return
			if store.store("slot"+str(value),record()):
				overlay("files")
				notice("阵容已保存")
			else:notice("保存失败，旧存档仍可读取")
		"music","sound","quality","shake","bars","full","fps":
			match key:
				"music","sound":options[key]=clampi(options[key]+value,0,10)
				"quality":options.quality=(options.quality+1)%3
				_:options[key]=not options[key]
			apply_settings()
			save_settings()

func _input(ev:InputEvent)->void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k:int=ev.keycode
		if k==KEY_ESCAPE:
			if panel!="":action("close")
			elif mode=="drill":action("home")
			elif mode=="book":action("back")
			elif cinema:action("clean")
			elif wave.aiming:action("origin")
			elif reel.outcome:action("report")
			elif mode=="result":action("edit")
			elif mode!="home":action("menu")
			return
		if panel=="council":
			if k in [KEY_ENTER,KEY_KP_ENTER]:action("decree")
			elif k==KEY_TAB:action("squad:"+str(1-plans.squad))
			elif k>=KEY_1 and k<=KEY_4:action("directive:"+str(k-KEY_1))
			return
		if panel=="rules":
			if k==KEY_ENTER or k==KEY_KP_ENTER:action("apply")
			elif k==KEY_BACKSPACE:seed_text=seed_text.left(maxi(0,seed_text.length()-1))
			elif seed_text.length()<6:
				if k>=KEY_0 and k<=KEY_9:seed_text+=str(k-KEY_0)
				if k>=KEY_KP_0 and k<=KEY_KP_9:seed_text+=str(k-KEY_KP_0)
			return
		if panel!="":return
		if mode=="drill" and k in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
			action("training")
			return
		if wave.aiming:
			match k:
				KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:action("cast")
				KEY_LEFT:action("nudge:-1" if ev.shift_pressed else "nudge:-15")
				KEY_RIGHT:action("nudge:1" if ev.shift_pressed else "nudge:15")
				KEY_TAB:action("repulse:"+str(-wave.sign_))
				KEY_R:action("refocus")
				KEY_F1:action("guide")
			return
		if k==KEY_G and mode in ["edit","result"]:action("council")
		elif k==KEY_F1:action("guide")
		elif k==KEY_F11 and not gentle:action("full")
		elif mode=="home" and k in [KEY_ENTER,KEY_KP_ENTER]:action("continue" if has_board or not restore.is_empty() else "sandbox")
		elif mode=="result" and k==KEY_SPACE:action("replay")
		elif mode=="war":
			match k:
				KEY_SPACE:action("pause")
				KEY_LEFT:action("jump:-60")
				KEY_RIGHT:action("jump:60")
				KEY_R:action("reset")
				KEY_C:action("director")
				KEY_H:action("clean")
				KEY_MINUS,KEY_BRACKETLEFT:action("speed:"+str(maxi(0,speed-1)))
				KEY_EQUAL,KEY_BRACKETRIGHT:action("speed:"+str(mini(4,speed+1)))
		elif mode in ["edit","book"]:
			if k>=KEY_1 and k<KEY_1+Catalog.count(Catalog.page(pick_kind)):action("kind:"+str(Catalog.unit(Catalog.page(pick_kind),k-KEY_1)))
			elif k==KEY_V:action("bank:"+str(Catalog.next(pick_kind)))
			elif k==KEY_TAB:action("side:"+str(1-side))
			elif mode=="edit":
				match k:
					KEY_Z:if ev.ctrl_pressed:action("redo" if ev.shift_pressed else "undo")
					KEY_Y:if ev.ctrl_pressed:action("redo")
					KEY_R:action("reset")
					KEY_F:action("form:"+str((form+1)%4))
					KEY_T:action("stance:"+str((stance+1)%S.STANCES.size()))
					KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:action("go")
		return
	if not ev is InputEventMouse:return
	mouse=ev.position
	if ev is InputEventMouseButton:
		var id:int=ev.button_index
		if not ev.pressed:
			if id in [1,2,3]:stop_drag()
			return
		var cmd:String=hud.at(mouse)
		if id==1 and cmd=="scrub" and reel.outcome:
			reel.scrubbing=true
			scrub()
			return
		if cmd!="":
			if id==1:action(cmd)
			return
		if panel!="":return
		if mode=="book" and id==1:spinning=true
		if mode not in ["edit","war"]:return
		cursor=lens.pick(mouse,height)
		if wave.aiming and id==1:
			wave.place(self,cursor)
			return
		if id in [4,5]:
			director=false
			reel.release_camera()
			lens.unhook()
			lens.wheel(id==4,cursor if focus<0 else Vector2.INF)
		elif id==3 or (id==2 and (mode=="war" or ev.alt_pressed)):
			director=false
			reel.release_camera()
			lens.unhook()
			panning=ev.shift_pressed
			spinning=not panning
			if panning:focus=-1
		elif mode=="edit" and id in [1,2]:
			click_mode=id
			paint()
		elif mode=="war" and id==1:select_actor(mouse)
	elif ev is InputEventMouseMotion:
		if reel.scrubbing and reel.outcome:scrub()
		elif spinning and mode=="book":hero_angle+=ev.relative.x*.012
		elif spinning:lens.rotate_by(ev.relative)
		elif panning:lens.pan(-ev.relative*lens.zoom*.0011)
		elif click_mode!=0:
			cursor=lens.pick(mouse,height)
			paint()

func scrub()->void:
	var v:=clampf((mouse.x-hud.cx+418.)/836.,0.,1.)
	if wave.aiming:wave.locate(self,roundi(v*reel.outcome.tick))
	else:reel.seek(self,roundi(v*reel.outcome.tick),false)

func consume(rewound:=false,indexed:=false)->void:
	if not rewound and not indexed:reel.track(sim)
	for e in sim.events:
		var etype: String = e.type
		if etype=="order":
			if not rewound:plans.remember(e,sim.tick)
			score.field(e,lens,sim.units.size(),speed)
			continue
		if drill.active and not rewound:
			if etype=="repel":drill.blocks+=1
			elif etype=="throw":drill.throws+=1
		if etype=="grab" and director and not drill.active:lens.catch_action(sim,e)
		fx.add_event(e,sim.time)
		if options.shake and SHAKE_POWER.has(etype):
			var d:=Vector2(lens.at.x,lens.at.z).distance_to(e.pos)
			var power:float=SHAKE_POWER[etype]
			if etype=="bell" or d<9.:lens.punch(e.pos,power if etype=="bell" else power*clampf(1.-d/12.,.0,1.))
		if etype=="tide":
			notice("涨潮  ·  涉水减速，雷击传导增强" if sim.high_tide else "退潮  ·  浅滩通行加快")
		elif etype=="bell":
			notice("%s敲响潮钟  ·  震退敌军，鼓舞全军"%SIDES[e.team],2.4)
			if not rewound:spells.append([sim.time,e.team])
		score.field(e,lens,sim.units.size(),speed)
	if not rewound and sim.tick%30==0:journal.append(sim.alive.duplicate())

func tick_war(dt:float)->void:
	if reel.outcome:
		var seeking:bool=reel.target>=0
		reel.advance(self,dt)
		if wave.aiming and seeking and reel.target<0:wave.recount(self)
	elif not paused and panel=="":
		if sim.winner<0:
			accumulator=minf(.35,accumulator+dt*SPEEDS[speed])
			while accumulator>=B.STEP and sim.winner<0:
				var queued:=stream.active
				if queued:
					var view:=stream.advance(blocking)
					if not view:break
					sim=view
				else:
					sim.step(B.STEP)
				consume(false,queued)
				accumulator-=B.STEP
		else:
			linger+=dt
			sim.settle(dt)
			if linger>1.28:finish()
		if director:director_time+=dt
	lens.extra_height=reel.elevation if reel.outcome else 0.
	if director and not drill.camera(self) and not wave.aim_action(self):lens.automatic(sim,director_time)
	if focus>=0:
		if focus>=sim.units.size():
			focus=-1
		else:
			var u=sim.units[focus]
			lens.aim=Vector3(u.pos.x,1.,u.pos.y)
			lens.extra_height=u.lift*.72
			if u.dead_time>1.6:
				focus=-1
				notice("跟随的战士已阵亡")
				lens.distance=20.

var _home_signature:Array=[]
func _process(dt:float)->void:
	clock+=dt
	anim+=dt
	if mode=="result" and wave.opening and anim>1.4 and panel=="":wave.choose(self)
	toast_left-=dt
	if autosave_wait>0.:
		autosave_wait-=dt
		if autosave_wait<=0.:save_auto()
	if wave.aiming:
		lens.distance=clampf(lens.distance,13.,54.)
		lens.tilt=maxf(.64,lens.tilt)
	if mode!="war":lens.extra_height=0.
	var on_stage:=mode in ["home","book"]
	if on_stage:
		lens.stage(mode,clock,pick_kind,height,hero_angle)
		if mode=="book":
			var a:=hero_angle+(.42 if pick_kind in [1,5,13] else -.37)+sin(anim*.67)*.34
			stage[0].dir=Vector2(sin(a),cos(a))
			stage[0].action=maxf(.0,1.-fmod(anim+2.9,4.)/B.SWING[pick_kind])
	else:
		if panel=="" and mode not in ["drill","result"] and lens.controls(dt):
			director=false
			reel.release_camera()
			lens.unhook()
			focus=-1
		if mode=="war":tick_war(dt)
	score.flush_hits(lens)
	lens.filming=director or reel.outcome!=null
	lens.update(dt,height,on_stage,0 if gentle else options.quality)
	tide=move_toward(tide,1. if mode in ["war","edit"] and sim.high_tide else 0.,dt*1.5)
	land.set_tide(tide,lens.zoom if mode=="war" else .0)
	army.focus_uid=-1
	army.focus_partner=-1
	if on_stage:
		army.detail_range=detail_base
		army.sync(stage,clock,height,.0,false,army_epoch,map_id)
	elif mode!="result":
		var battle:=mode=="war"
		var crowd:=smoothstep(235.,700.,sim.alive[0]+sim.alive[1])
		army.detail_range=detail_base*(1.-.255*crowd)
		var now:=sim.time+linger if battle else clock
		if battle:
			army.focus_uid=focus
			var pair:Array=reel.take.get("duet",[]) if reel.outcome else lens.duet
			if pair.size()==2:
				army.focus_uid=pair[0]
				army.focus_partner=pair[1]
			elif director and lens.zoom<14.:
				army.focus_uid=lens.subject
		var running:=battle and sim.winner<0
		army.sync(sim.units,now,height,minf(accumulator,B.STEP) if running else 0.,running,army_epoch,map_id,sim)
		preview.clear()
		if mode=="edit" and panel=="" and not hud.blocked(mouse):
			cursor=lens.pick(mouse,height)
			preview=brush_points()
		fx.update_view(sim,now,clock,lens,battle,preview,side,focus)
	# The 3D scene still animates. Reuse the menu's canvas commands once its slide and hover finish.
	if mode=="home" and panel=="" and anim>=.5 and hud.fade>=1. and toast_left<=0. and not options.fps and not hud.hitboxes.is_empty():
		_wui_valid=false
		var home_state:=[hud.size,hud.hover,has_board or not restore.is_empty(),last_battle.is_empty(),plans.seals,wave.badges]
		if _home_signature==home_state:return
		_home_signature=home_state
	else:
		_home_signature.clear()
	if mode=="war" and panel=="" and not wave.aiming and not hud.hitboxes.is_empty():
		var bars_on:bool=options.bars and (focus>=0 or (lens.zoom<=24. and sim.alive[0]+sim.alive[1]<=125))
		if bars_on:
			_wui_valid=false
			if clock<next_ui:return
			next_ui=clock+.016
		else:
			var wf:=(1 if paused else 0)|(speed<<1)|(16 if director else 0)|(32 if cinema else 0)|(64 if hud.fade<1. else 0)|(128 if toast_left>0. else 0)|(256 if anim<6. else 0)
			var wfps:=int(clock*4.) if options.fps else 0
			if _wui_valid and _wui_tick==sim.tick and _wui_flags==wf and _wui_focus==focus and _wui_target==reel.target and _wui_fps==wfps and _wui_hover==hud.hover and _wui_size==hud.size:
				return
			_wui_valid=true
			_wui_tick=sim.tick
			_wui_flags=wf
			_wui_focus=focus
			_wui_target=reel.target
			_wui_fps=wfps
			_wui_hover=hud.hover
			_wui_size=hud.size
	else:
		_wui_valid=false
	hud.queue_redraw()

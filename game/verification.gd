extends Node
## Only runs when invoked with an explicit verification argument. Never opens a player save.
var g
var out:String
var file:FileAccess
var failed:=false
var frames:=0
var frame_time:=0.

func begin(game,args:PackedStringArray)->void:
	g=game
	out="user://qa_%d/"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	file=FileAccess.open(out+"results.txt",FileAccess.WRITE)
	log_msg("QA "+ProjectSettings.globalize_path(out)+" "+str(args))
	launch.call_deferred(args)

func log_msg(s:String)->void:
	print(s)
	if file:
		file.store_line(s)
		file.flush()

func check(v:bool,s:String)->void:
	log_msg(("PASS " if v else "FAIL ")+s)
	if not v:failed=true
func wait(n:int)->void:
	for i in n:await get_tree().process_frame

func snap(name_:String)->void:
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(out+name_+".png")==OK,"frame "+name_+" "+str(image.get_size()))

func key(k:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=k
	event.pressed=true
	get_viewport().push_input(event,true)
	event.pressed=false
	get_viewport().push_input(event,true)
	await wait(2)
func click(p:Vector2,button:=1)->void:
	var e:=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=button
	e.pressed=true
	get_viewport().push_input(e,true)
	e.pressed=false
	get_viewport().push_input(e,true)
	await wait(2)
func ui(id:String)->void:
	for spec in g.hud.hitboxes:
		if spec[0]==id:
			await click(spec[1].get_center())
			return
	check(false,"control "+id)
	await wait(2)

func launch(args:PackedStringArray)->void:
	var vp:=get_viewport()
	log_msg("Renderer %s on %s, %s, %s, window %s"%[RenderingServer.get_current_rendering_method(),RenderingServer.get_video_adapter_name(),OS.get_processor_name(),Engine.get_version_info().string,get_window().size])
	if "--trial4" in args:
		await practice()
	elif "--v4" in args:
		await borrowed()
	elif "--rush" in args:
		await shield_test()
	elif "--lens" in args:
		await lens_test()
	elif "--paths" in args:
		await timed_review()
	elif "--orders" in args:
		await puzzle_test(true)
	elif "--v3" in args:
		await council_test()
		await puzzle_test(false)
	elif "--focus" in args:
		await grab_cut(true)
	elif "--duet" in args:
		await twins()
	elif "--v2" in args:
		await wait(20)
		await new_features()
	elif "--study" in args:
		await study()
	elif "--film" in args:
		await capture()
	elif "--soak" in args:
		await soak("--endurance" in args)
	elif "--bench" in args:
		await benchmark()
	elif "--tour" in args:
		await tour()
	else:
		await verify()
	log_msg("spatial voices "+str(g.score.played))
	log_msg("QA_END "+("FAIL" if failed else "PASS"))
	file.close()
	g.shutdown()

func verify()->void:
	await wait(25)
	await snap("home")
	await ui("gallery")
	await snap("gallery")
	await ui("new")
	check(g.roster.is_empty() and g.mode=="edit","empty field")
	await ui("rules")
	await ui("rule:0")
	await ui("rule:1")
	await ui("rule:2")
	await ui("rule:3")
	await key(KEY_2)
	await key(KEY_7)
	await snap("rules")
	await key(KEY_ENTER)
	check(g.mode=="edit" and g.panel=="" and g.rng_seed==27 and g.rules==15,"sandbox rules + typed seed")
	await ui("form:1")
	var p:Vector2=g.lens.unproject_position(g.fx.ground(Vector2(-8.,0.)))
	await click(p)
	check(g.tally==[5,0],"brush five")
	await click(p,2)
	check(g.tally==[4,0],"erase")
	await ui("undo")
	await ui("mirror")
	check(g.tally==[5,5],"undo mirror")
	await ui("files")
	await ui("save:0")
	check(g.slots.size()==4 and not g.slots[0].is_empty(),"write")
	await ui("close")
	await ui("clear")
	await ui("files")
	await ui("load:0")
	check(g.tally==[5,5] and g.rules==15 and g.rng_seed==27 and g.sim.units[0].max_hp==356 and g.sim.high_tide,"restore rules and formation")
	await ui("book")
	await ui("kind:7")
	await wait(18)
	await snap("whale")
	await key(KEY_ESCAPE)
	await ui("gallery")
	await ui("case:4")
	await key(KEY_TAB)
	check(g.side==0 and g.budget>0 and g.rules==0,"trial lock")
	await ui("gallery")
	await ui("case:0")
	await wait(25)
	await snap("deploy")
	await key(KEY_SPACE)
	await ui("pause")
	var tick:int=g.sim.tick
	await wait(12)
	check(g.sim.tick==tick and g.mode=="war","pause")
	await ui("speed:4")
	await ui("director")
	await ui("director")
	var end:=Time.get_ticks_msec()+40000
	while g.mode=="war" and Time.get_ticks_msec()<end:
		await wait(1)
	check(g.mode=="result","battle settled")
	if g.mode!="result":return
	var first:=[g.sim.winner,g.sim.tick,g.sim.damage.duplicate(),g.sim.rings.duplicate()]
	log_msg("End stats "+str(first))
	await wait(24)
	await snap("result")
	await ui("detail")
	await wait(10)
	await snap("detail")
	await ui("close")
	await ui("replay")
	await ui("speed:4")
	while g.mode=="war" and Time.get_ticks_msec()<end:
		await wait(1)
	check(first==[g.sim.winner,g.sim.tick,g.sim.damage,g.sim.rings] and g.mode=="result","same-seed playback")
	await ui("home")
	await ui("settings")
	await ui("quality")
	check(g.options.quality==0,"quality")
	await snap("settings")
	await ui("close")
	await ui("guide")
	await snap("guide")
	await key(KEY_ESCAPE)
	check(g.mode=="home" and g.panel=="","return")

func new_features()->void:
	await ui("gallery")
	await ui("chapter:1")
	await wait(10)
	await snap("chapter2")
	await ui("case:10")
	await wait(9)
	await ui("bank:1")
	await ui("kind:14")
	await ui("stance:4")
	check(g.pick_kind==14 and g.stance==4 and g.map_id==5,"new unit and breakthrough")
	await snap("second_bank")
	await ui("grounds")
	await wait(14)
	await snap("islands")
	await ui("island:3")
	check(g.map_id==3,"terrain picker")
	await ui("undo")
	check(g.map_id==5,"undo terrain")
	var restore=g.roster.duplicate(true)
	var old=g.rng_seed
	await ui("surprise")
	check(g.tally[0]>=10 and g.tally[1]>=10 and maxi(g.cost[0],g.cost[1])<=5600,"random cap")
	await ui("undo")
	check(g.roster==restore and g.rng_seed==old,"undo random")
	await ui("files")
	await ui("save:1")
	await ui("close")
	await ui("clear")
	await ui("files")
	await ui("load:1")
	check(g.roster.size()==restore.size() and g.map_id==5,"read new kinds and map")
	await ui("rules")
	await key(KEY_ENTER)
	check(g.mode=="edit" and g.panel=="","confirm populated rules without starting")
	for enter in [KEY_ENTER,KEY_KP_ENTER]:
		await ui("menu")
		await ui("home")
		var draft=g.roster.duplicate(true)
		await key(enter)
		check(g.mode=="edit" and g.roster==draft and g.map_id==5,"enter continues active draft "+str(enter))
	await ui("go")
	check(g.director,"auto director")
	await ui("speed:4")
	while g.mode=="war":await wait(1)
	await wait(15)
	await snap("reel_report")
	var cached=g.sim
	var count:int=g.reel.picks.size()
	check(count>0,"scored contact markers")
	if not count:return
	await ui("detail")
	await ui("ledger:1")
	await snap("ledger")
	await ui("close")
	await ui("reel:0")
	while g.reel.target>=0:await wait(1)
	check(g.sim!=cached and g.reel.outcome==cached and g.speed==1,"protected replay")
	await wait(68)
	await snap("moment")
	await ui("scrub")
	while g.reel.target>=0:await wait(1)
	check(absi(g.sim.tick-cached.tick/2)<=1 and g.paused,"seek middle")
	await key(KEY_LEFT)
	while g.reel.target>=0:await wait(1)
	check(absi(g.sim.tick-cached.tick/2+60)<=1 and g.paused,"back two seconds")
	await key(KEY_RIGHT)
	while g.reel.target>=0:await wait(1)
	check(absi(g.sim.tick-cached.tick/2)<=1,"forward two seconds")
	await ui("speed:4")
	while g.sim.winner<0:await wait(1)
	check(g.sim.damage==cached.damage and g.sim.tick==cached.tick and g.sim.collisions==cached.collisions,"replay identical after seek")
	await key(KEY_ESCAPE)
	check(g.mode=="result" and g.sim==cached,"report object unchanged")
	await ui("edit")
	await ui("gallery")
	await ui("chapter:2")
	await wait(8)
	await snap("chapter3")
	await ui("case:23")
	await ui("grounds")
	await key(KEY_TAB)
	check(g.budget>0 and g.side==0 and g.active_case==23 and g.panel=="" and g.map_id==5,"last trial locked")
	await ui("menu")
	await ui("home")
	check(g.mode=="home","V2 return")
	var sandbox=g.roster.duplicate(true)
	var before:int=g.rng_seed
	await ui("voyage")
	await wait(11)
	await snap("voyage")
	var leg:=0
	for slot in [0,2,1,2,0]:
		await ui("sail:"+str(slot))
		if g.mode!="war":
			check(false,"unable to sail")
			return
		await ui("speed:4")
		while g.mode=="war":await wait(1)
		leg+=1
		check(g.sim.winner==0 and g.voyage.picks.size()==leg,"sail %d win"%leg)
		if leg==1:
			await ui("replay")
			await ui("speed:4")
			while g.mode=="war":await wait(1)
			check(g.voyage.picks.size()==1,"replay cannot duplicate route win")
		await ui("voyage")
		await wait(10)
		if leg==2:await snap("voyage3")
		if leg==5:await snap("clear")
	check(g.voyage.done() and g.store.read("voyage").picks.size()==5,"charter saved")
	await ui("close")
	await ui("continue")
	check(g.rng_seed==before and g.roster==sandbox and g.budget>0,"voyage protected draft")
	await ui("menu")
	await ui("home")

func study()->void:
	await wait(28)
	await snap("home")
	for i in [10,8,9,14,13,11,12,15,0,1,2,3]:
		g.preset(i)
		await wait(13)
		g.toast_left=0.
		await wait(2)
		await snap("board"+str(i))
		g.start_war()
		var trigger:=0
		for instant in [2.6,4.4,5.38,6.1,7.8,9.75,11.]:
			while g.mode=="war" and g.sim.time<instant:await wait(1)
			if g.mode!="war":break
			await snap(["advance","early","battle","surge","clash","heavy","late"][trigger]+str(i))
			trigger+=1
			g.cinema=true
		g.speed=4
		while g.mode=="war":await wait(1)
		await wait(17)
		await snap("result"+str(i))
		log_msg("STUDY "+str(i)+" "+str(g.reel.picks.map(func(x):return [x.name,x.tick,x.team])))
		if i in [10,9,8,14,15]:
			for m in g.reel.picks.size():
				g.action("reel:"+str(m))
				g.cinema=true
				while g.reel.target>=0:await wait(1)
				while g.sim.tick<g.reel.mark+4 and g.sim.winner<0:await wait(1)
				await snap("act%d_%d"%[i,m])
				await wait(14)
				await snap("fall%d_%d"%[i,m])
				g.action("report")

func tour()->void:
	await wait(28)
	await snap("home")
	await ui("gallery")
	await wait(9)
	await snap("gallery")
	await ui("close")
	await ui("book")
	for i in g.B.TYPES.size():
		if i and not g.Catalog.row(i):await ui("bank:"+str(g.Catalog.page(i)))
		await ui("kind:"+str(i))
		await wait(15)
		await snap("book"+str(i))
	await ui("back")
	for i in 4:
		g.preset(i)
		await wait(18)
		g.toast_left=0.
		await wait(2)
		await snap("board"+str(i))
		g.start_war()
		if not g.director:g.action("director")
		while g.mode=="war" and g.sim.time<2.6:await wait(1)
		await snap("advance"+str(i))
		g.cinema=true
		while g.mode=="war" and g.sim.time<5.4:await wait(1)
		await snap("battle"+str(i))
		while g.mode=="war" and g.sim.time<7.8:await wait(1)
		await snap("clash"+str(i))
		while g.mode=="war" and g.sim.time<10.2:await wait(1)
		await snap("surge"+str(i))
		g.speed=4
		while g.mode=="war":await wait(1)
		await wait(15)
		await snap("result"+str(i))
		if i==3:
			await ui("detail")
			await wait(12)
			await snap("detail3")

func benchmark()->void:
	await wait(40)
	for n in [0,2,3,3,15]:
		g.options.quality=2 if n!=3 or frames==0 else 0
		g.preset(n)
		g.quality()
		await wait(23)
		g.start_war()
		if not g.director:g.action("director")
		await wait(5)
		var timings:Array=[]
		var start:=Time.get_ticks_usec()
		var last:=start
		var peak:=0
		var calls:=0
		while g.mode=="war" and g.sim.time<minf(12.,8. if n!=3 else 12.):
			await get_tree().process_frame
			var now:=Time.get_ticks_usec()
			timings.append((now-last)*.001)
			last=now
			peak=maxi(peak,Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			calls=maxi(calls,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			if now-start>45000000:break
		var count:=timings.size()
		var over16:=timings.filter(func(x):return x>16.667).size()
		var over33:=timings.filter(func(x):return x>33.333).size()
		log_msg("Stalls over 16.67 ms = %d ; over 33.33 ms = %d"%[over16,over33])
		timings.sort()
		var sec:float=(last-start)*.000001
		log_msg("preset=%d units=%d quality=%d samples=%d wall=%.3fs sim=%.2fs meanFPS=%.2f p50=%.3fms p95=%.3fms p99=%.3fms worst=%.3fms maxPrimitives=%d maxDraws=%d"%[n,g.roster.size(),g.options.quality,count,sec,g.sim.time,count/sec,timings[count/2],timings[int(count*.95)],timings[int(count*.99)],timings[-1],peak,calls])
		if n==3:
			log_msg("producer queued %s starvation=%d"%[g.stream.active,g.stream.starved])
			frames+=1
		await snap("bench_%s_%s"%[n,g.options.quality])
func soak(endurance:bool)->void:
	var queue_ticks:=0
	var misses:=0
	var worst_job:=0
	var start:=Time.get_ticks_msec()
	var i:=0
	var duration:=7200000 if endurance else 900000
	while Time.get_ticks_msec()-start<duration:
		var n:int=[0,9,10,3,1,8,2,3,15,14,11,12,13,3][i%14]
		g.preset(n)
		if endurance:
			g.options.quality=i%3
			g.quality()
			log_msg("endurance round=%d quality=%d map=%d"%[i,g.options.quality,g.map_id])
		if i%3==1:g.plans.orders=[1,3]
		if i%3==2:g.plans.orders=[2,1]
		log_msg("Orders "+str(g.plans.orders))
		await wait(4)
		g.start_war()
		if not g.director:g.action("director")
		g.speed=3
		var ts:=Time.get_ticks_usec()
		var samples:=PackedInt64Array()
		var slow:=0
		var stalls:=0
		while g.mode=="war":
			await get_tree().process_frame
			var now:=Time.get_ticks_usec()
			var usec:=now-ts
			ts=now
			samples.append(usec)
			if usec>25000:slow+=1
			if usec>33333:stalls+=1
			if g.sim.time>160.:break
		queue_ticks+=g.stream.produced
		misses+=g.stream.starved
		worst_job=maxi(worst_job,g.stream.max_us)
		if g.roster.size()>=g.BattleQueue.CUTOVER and (g.stream.active or g.sim.tick!=g.stream.produced):
			check(false,"queue not drained at result")
		samples.sort()
		var count:=samples.size()
		log_msg("round=%d case=%d frames=%d p50=%.3fms p95=%.3fms p99=%.3fms worst=%.3fms over25=%d over33=%d"%[i,n,count,samples[count/2]*.001,samples[int(count*.95)]*.001,samples[int(count*.99)]*.001,samples[-1]*.001,slow,stalls])
		check(g.mode=="result" and g.sim.winner>=0,"soak %d %d tick %d winner %d"%( [i,n,g.sim.tick,g.sim.winner] ))
		await wait(5)
		log_msg("t=%.2fs events=%d objects=%d nodes=%d mem=%.3fMiB VRAM=%.3fMiB"%[(Time.get_ticks_msec()-start)*.001,g.fx.bursts.size(),Performance.get_monitor(Performance.OBJECT_COUNT),Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.])
		if endurance and i%7==0:
			var expected:=[g.sim.winner,g.sim.tick,g.sim.damage.duplicate(),g.sim.rings.duplicate()]
			g.action("replay")
			check(g.mode=="war","endurance replay started")
			g.speed=3
			while g.mode=="war" and g.sim.time<=160.:await wait(1)
			check(g.mode=="result" and expected==[g.sim.winner,g.sim.tick,g.sim.damage,g.sim.rings],"endurance replay identical")
			await wait(5)
			g.open_home()
			await wait(6)
		i+=1
	log_msg("queue consumed %d delayed polls %d max worker us %d"%[queue_ticks,misses,worst_job])
	log_msg("Sound phrases %d, blocked transients %d"%[g.score.changes,g.score.muffled])

func twins()->void:
	# Match the V1 movie's opening clock, same input, same cameras enabled.
	await wait(60)
	g.preset(0)
	g.toast_left=0.
	await wait(52)
	g.start_war()
	await wait(108)
	g.cinema=true
	await wait(100)
	g.speed=1
	await wait(124)
	g.speed=2
	await wait(60)

func note(part:String)->void:
	log_msg("SHOT "+part+" engine_frame "+str(Engine.get_process_frames())+" tick "+str(g.sim.tick))

func fixed_shot(point:Vector2,angle:float,pitch:float,distance:float)->void:
	g.director=false
	g.lens.aim=Vector3(point.x,g.height(point.x,point.y)+.81,point.y)
	g.lens.yaw=angle
	g.lens.tilt=pitch
	g.lens.distance=distance
	g.lens.snap()

func capture()->void:
	# An uninterrupted engine capture. Actions, camera moves and time controls
	# select viewpoints only. No actor, hit, position or outcome is scripted.
	note("menu")
	await wait(69)
	await ui("gallery")
	await ui("chapter:1")
	await wait(48)
	await ui("case:10")
	await ui("bank:1")
	g.toast_left=0.
	await wait(47)
	note("ice")
	await ui("go")
	await wait(82)
	g.cinema=true
	await wait(144)
	g.speed=3
	await wait(96)
	g.speed=4
	while g.mode=="war":await wait(1)
	note("report")
	await wait(63)
	await grab_cut(false)
	g.action("report")
	g.preset(9)
	g.start_war()
	g.cinema=true
	note("hook")
	fixed_shot(Vector2(.0,.8),-.37,.37,12.)
	await wait(44)
	g.speed=1
	await wait(68)
	g.speed=2
	g.lens.yaw=.22
	g.lens.distance=10.2
	await wait(83)
	g.preset(8)
	g.start_war()
	g.cinema=true
	fixed_shot(Vector2(-2.3,0.),.36,.28,11.7)
	note("powder")
	await wait(76)
	g.speed=1
	g.lens.yaw=-.13
	await wait(88)
	g.speed=2
	g.lens.distance=15.
	await wait(80)
	g.speed=3
	await wait(78)
	g.preset(1)
	g.start_war()
	g.cinema=true
	note("cavalry")
	await wait(97)
	g.speed=1
	await wait(97)
	g.preset(2)
	g.start_war()
	g.cinema=true
	note("whales")
	await wait(212)
	g.preset(3)
	g.toast_left=0.
	await wait(38)
	g.start_war()
	note("festival")
	await wait(86)
	g.cinema=true
	await wait(195)
	g.speed=3
	await wait(228)
	g.speed=4
	g.cinema=false
	while g.mode=="war":await wait(1)
	note("final")
	check(g.sim.tick==1660 and g.stream.produced==g.sim.tick and g.sim.winner==0 and mini(g.sim.alive[0],g.sim.alive[1])==0,"thousand full battle "+str(g.sim.alive))
	await wait(93)

func grab_cut(verify_only:bool)->void:
	if verify_only:
		await wait(25)
		g.preset(10)
		g.start_war()
		g.speed=4
		while g.mode=="war":await wait(1)
		await wait(13)
	var index:=-1
	for i in g.reel.picks.size():
		var c:Dictionary=g.reel.picks[i]
		log_msg("marker %s %s"%[c.name,c.tick])
		if c.type=="throw":index=i
	check(index>=0,"recorded a real throw")
	if index<0:return
	await ui("reel:"+str(index))
	while g.reel.target>=0:await wait(1)
	note("throw")
	await wait(19)
	g.speed=0
	g.cinema=true
	for frame in [-10,-5,1,10,21,31,42]:
		while g.sim.tick<g.reel.mark+frame and g.sim.winner<0:await wait(1)
		if verify_only:await snap("pair"+str(frame))
	g.speed=1
	await wait(21)
	note("landing")

func council_test(movie:bool=false)->void:
	await wait(32)
	await ui("gallery")
	await ui("case:0")
	await wait(30)
	if not movie:
		await snap("setup")
		await key(KEY_G)
		await key(KEY_TAB)
		await key(KEY_4)
		await key(KEY_ENTER)
		check(g.plans.orders==[0,3],"keyboard selects blue reserve")
		await ui("undo")
		check(g.plans.orders==[0,0],"undo restores orders")
		await ui("redo")
		check(g.plans.orders==[0,3],"redo restores orders")
		await ui("files")
		await ui("save:0")
		await wait(9)
		await snap("storage")
		await ui("close")
		await ui("undo")
		await ui("files")
		await ui("load:0")
		check(g.plans.orders==[0,3] and g.mode=="edit","order round trip")
		await ui("gallery")
		await ui("case:0")
	var hash1:String=g.plans.signature(g)
	for j in 2:
		if j==0:await ui("go")
		else:
			await ui("council")
			await wait(19)
			if not movie:await snap("council")
			await ui("directive:1")
			await wait(75 if movie else 18)
			if not movie:await snap("decree")
			await ui("decree")
		if g.mode!="war":
			check(false,"orders must start war")
			return
		if not movie or j==0:await ui("speed:4")
		else:await ui("speed:3")
		while g.sim.time<4. and g.mode=="war":await wait(1)
		if not movie:await snap("phase"+str(j))
		while g.mode=="war":await wait(1)
		await wait(71 if movie else 16)
		log_msg("same layout %s orders=%s winner=%d alive=%s ticks=%d phases=%s"%[g.plans.signature(g),g.plans.orders,g.sim.winner,g.sim.alive,g.sim.tick,g.plans.round_events])
		check(g.sim.winner==1-j and hash1==g.plans.signature(g),"only change red order for a reversal "+str(j))
		if not movie:await snap("decision"+str(j))
		if j==1:check(g.sim.phases[0]>=2,"pincer progressed")
	await key(KEY_G)
	await wait(83 if movie else 17)
	check(g.plans.history().size()==2,"two plans in notebook")
	if movie:return
	await snap("notebook")
	await key(KEY_ESCAPE)
	await ui("maneuver:1")
	while g.reel.target>=0:await wait(1)
	check(g.reel.tag=="夹击后阵" and absi(g.sim.tick-g.plans.round_events[1][0]+24)<=3,"tactical chart starts at phase")
	await wait(55)
	await snap("phaseReview")
	await ui("report")
	await ui("reel:-1")
	await ui("scrub")
	while g.reel.target>=0:await wait(1)
	check(g.reel.tape.hits>0 and g.sim.orders==[1,0],"review restored order from checkpoint")
	await ui("speed:4")
	while g.sim.winner<0:await wait(1)
	check(g.sim.damage==g.reel.outcome.damage and g.sim.alive==g.reel.outcome.alive,"review from middle retains outcome")
	await ui("report")
	await ui("edit")
	await ui("gallery")
	await ui("case:4")
	await ui("council")
	await key(KEY_TAB)
	await key(KEY_3)
	await wait(10)
	await snap("locked")
	await ui("decree")
	check(g.plans.orders==[2,0] and g.budget>0,"enemy plan locked in trial")
	await ui("menu")
	await ui("home")
	await ui("voyage")
	await ui("portorder:1")
	await wait(12)
	await snap("convoy")
	await ui("sail:0")
	check(g.plans.orders==[1,0] and g.sim.orders==[1,0],"sailing with pincer")
	await ui("voyage")
	await ui("close")
	await key(KEY_ENTER)
	check(g.plans.orders==[2,0],"sailing did not overwrite sandbox")
	log_msg("prewarm islands %d latest %d ms peak publish %d us"%[g.depot.baked,g.depot.ready_in,g.depot.peak])
	log_msg("sound phrases %d occluded contacts %d"%[g.score.changes,g.score.muffled])
	await grab_cut(true)

func puzzle_test(movie:bool)->void:
	if movie:await wait(57)
	else:
		g.open_home()
		await wait(12)
	var original:=str(g.plans.signature(g))
	await ui("challenges")
	await wait(89 if movie else 14)
	if not movie:await snap("challenges")
	for j in (1 if movie else 3):
		await ui("puzzle:"+str(j))
		if g.mode!="war":
			check(false,"challenge "+str(j))
			return
		var before:String=g.plans.signature(g)
		for turn in 2:
			if turn==1:
				await key(KEY_G)
				await wait(35 if movie else 9)
				await ui("pair:"+str([4,3,4][j]))
				await wait(69 if movie else 9)
				if j==1:await snap("blueOrder")
				await ui("decree")
				check(g.plans.signature(g)==before,"fixed units and seed")
			if movie and turn==1:await wait(176)
			await ui("speed:3" if movie else "speed:4")
			while g.mode=="war":await wait(1)
			await wait(75 if movie else 14)
			log_msg("puzzle %d orders %s outcome %d troops %s"%( [j,g.plans.orders,g.sim.winner,g.sim.alive] ))
			check((g.sim.winner==g.plans.leader())==(turn==1),"reverse "+str(j)+" / "+str(turn))
			if j==0 and not movie:await snap("puzzle"+str(turn))
		await ui("challenges")
		await wait(63 if movie else 14)
		check(g.plans.seals&(1<<j)!=0,"earned a seal "+str(j))
	if movie:return
	await snap("seals")
	await ui("close")
	check(g.plans.signature(g)==original and g.store.read("seals").earned==7,"protected sandbox and saved all three seals")

func timed_review()->void:
	await wait(70)
	for frame in 720:
		if g.depot.ready_in>0:break
		await wait(1)
	check(g.depot.ready_in>0,"worker joined before warm measurements")
	var times:=[]
	for j in 30:
		var t0:=Time.get_ticks_usec()
		g.switch_map([5,2,4,1,3,0][j%6])
		times.append((Time.get_ticks_usec()-t0)*.001)
		await wait(2)
	times.sort()
	log_msg("main-thread switch %d x warm p50 %.3f p95 %.3f worst %.3f ms, cached after %d ms"%[times.size(),times[15],times[28],times[-1],g.depot.ready_in])
	g.preset(3)
	g.start_war()
	g.speed=4
	while g.mode=="war":await wait(1)
	await wait(15)
	var result=g.sim
	log_msg("record %d frames %d rows max cost %.3f ms"%[g.reel.tape.frames.size(),g.reel.tape.rows,g.reel.tape.worst*.001])
	await ui("reel:-1")
	await wait(10)
	times.clear()
	for i in 36:
		var x:=((i*23+19)%37)/37.
		var to:=roundi(result.tick*x)
		var t0:=Time.get_ticks_usec()
		var p:=Vector2(g.hud.cx-418.+x*836.,g.hud.h-128.)
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=1
		e.pressed=true
		get_viewport().push_input(e,true)
		e.pressed=false
		get_viewport().push_input(e,true)
		await RenderingServer.frame_post_draw
		while g.reel.target>=0:await RenderingServer.frame_post_draw
		var ms:float=(Time.get_ticks_usec()-t0)*.001
		times.append(ms)
		check(g.sim.tick==to and g.paused,"seek %d / %d took %.3f ms"%[g.sim.tick,to,ms])
		if i in [3,13,28]:await snap("timeline"+str(i))
		await wait(2)
	times.sort()
	log_msg("event to frame %d seeks p50 %.3f p95 %.3f worst %.3f ms hits %d"%[times.size(),times[18],times[34],times[-1],g.reel.tape.hits])
	await ui("speed:4")
	while g.sim.winner<0:await wait(1)
	check(g.sim.tick==result.tick and g.sim.damage==result.damage and g.sim.collisions==result.collisions,"1k after 36 actual seeks")

func wait_seek()->void:
	for i in 420:
		if g.reel.target<0:break
		await wait(1)
	check(g.reel.target<0,"seek settled")

func result_wait()->void:
	for i in 2600:
		if g.mode=="result":break
		await wait(1)
	check(g.mode=="result","battle resolved")
	await wait(14)

func borrowed()->void:
	await wait(44)
	await snap("home")
	g.preset(8)
	g.plans.orders=[2,1]
	var start:String=g.plans.signature(g)
	g.open_home()
	await wait(28)
	await ui("wave:0")
	for j in 3:
		if j>0:await ui("wave:"+str(j))
		if g.wave.lesson!=j:check(false,"wave index");return
		note("first"+str(j))
		await result_wait()
		var first=g.sim
		var target:int=1-first.winner
		var before:=[first.tick,first.damage.duplicate(),first.alive.duplicate()]
		for i in 80:
			if g.wave.aiming:break
			await wait(1)
		await wait_seek()
		if not g.wave.aiming:check(false,"automatic time selection");return
		note("select"+str(j))
		await wait(21)
		await snap("aim"+str(j))
		await key(KEY_RIGHT)
		await wait_seek()
		await key(KEY_LEFT)
		await wait_seek()
		await key(KEY_TAB)
		await key(KEY_TAB)
		await ui("repulse:-1")
		var pos:=Vector2([-2.,0.,4.][j],0.)
		await click(g.lens.unproject_position(g.fx.ground(pos,.0)))
		await wait(18)
		await snap("point"+str(j))
		check(g.wave.point.distance_to(pos)<.13,"point "+str(g.wave.point))
		note("release"+str(j))
		if j==0:await key(KEY_SPACE)
		else:await ui("cast")
		if not g.wave.forked:check(false,"fork");return
		await wait(8)
		await snap("release"+str(j))
		await wait(15)
		await snap("swell"+str(j))
		await wait(42)
		await ui("speed:4")
		await result_wait()
		note("finish"+str(j))
		log_msg("fork %d at %d %s direction %d before %s now %s tick %d"%[j,g.wave.instant,g.wave.point,g.wave.sign_,before[2],g.sim.alive,g.sim.tick])
		check(g.sim.winner==target,"turn the tide "+str(j))
		check(g.wave.tries==1 and g.wave.best==g.sim.alive[target],"branch history "+str(j))
		await snap("turn"+str(j))
		var second=g.sim
		await ui("replay")
		await wait_seek()
		await ui("speed:4")
		for i in 1800:
			if g.sim.winner>=0:break
			await wait(1)
		check(g.sim.tick==second.tick and g.sim.damage==second.damage and g.sim.alive==second.alive,"fork deterministic")
		await key(KEY_ESCAPE)
		await ui("aim")
		await wait_seek()
		await key(KEY_ESCAPE)
		check(g.sim==first and before==[first.tick,first.damage,first.alive],"original verdict preserved")
	await ui("home")
	check(start==g.plans.signature(g) and g.plans.orders==[2,1],"draft preserved")
	check(g.store.read("waves").get("earned",0)==7,"three tide seals")
	g.preset(12)
	g.start_war()
	g.speed=4
	await result_wait()
	await ui("aim")
	await wait_seek()
	await ui("scrub")
	await wait_seek()
	check(absi(g.sim.tick-g.reel.outcome.tick/2)<=1 and g.wave.aiming,"sandbox seek")
	await ui("cast")
	await wait(4)
	if g.wave.forked:await ui("origin")
	else:await key(KEY_ESCAPE)
	await ui("edit")
	check(g.mode=="edit" and not g.wave.special(),"sandbox return")

func shield_test()->void:
	await wait(16)
	g.preset(-1)
	var r:Array=[]
	g.S.line(r,0,14,4.2,3,2.5)
	g.S.line(r,0,9,8.,3,2.5,0.,1)
	g.S.line(r,1,1,4.2,3,2.5)
	g.roster=r
	g.rng_seed=73
	g.refresh()
	g.start_war()
	g.cinema=true
	fixed_shot(Vector2(-3.,.0),-.55,.315,10.)
	var said:={}
	var last:=-1
	while g.sim.tick<190 and g.mode=="war":
		await wait(1)
		var now:int=g.sim.tick
		if now==last:continue
		last=now
		if now==45:g.speed=0
		if now==62:g.lens.aim.x=-4.7
		if now==75:g.lens.yaw=-.45;g.lens.tilt=.43;g.lens.distance=8.2
		if now==86:g.lens.aim.x=-6.24
		if now==110:g.speed=1
		for e in g.sim.events:
			if e.type in ["repel","throw","crash","grab"]:
				said[e.type]=said.get(e.type,0)+1
				note(e.type)
		if now in [46,66,75,84,89,97,101,107,116,145]:await snap("hit"+str(now))
	check(said.get("repel",0)>=3,"shield redirects "+str(said))

func lens_test()->void:
	await wait(26)
	for n in [9,2,3]:
		g.preset(n)
		g.start_war()
		g.cinema=true
		note("auto"+str(n))
		for frame in 440:
			await wait(1)
			if g.mode!="war":break
			if frame in [65,121,154,186,229,289,329,362,414]:await snap("auto%d_%d"%[n,frame])
			if frame%5==0:log_msg("cam %d %d %.3f %.3f %.3f %.3f %.3f"%[n,g.sim.tick,g.lens.yaw,g.lens.tilt,g.lens.zoom,g.lens.at.x,g.lens.at.z])
		g.open_home()
	await wait(10)

func practice()->void:
	await wait(28)
	g.preset(10)
	var original:String=g.plans.signature(g)
	g.open_home()
	await wait(34)
	await snap("return4")
	await ui("drill")
	if not g.drill.active:check(false,"drill screen");return
	await wait(22)
	await snap("drill")
	await ui("spot:2")
	await ui("pick:3")
	await ui("rank:1")
	check(g.drill.layout.opponent==3 and g.tally==[8,4],"swap and expand")
	await snap("another")
	await ui("restoreDrill")
	await wait(25)
	for i in 2:
		if i:
			for j in 4:await ui("depth:-1")
			check(g.drill.layout.depth==6.,"support depth")
			await snap("shift")
		note("trial"+str(i))
		await ui("training")
		if g.mode!="war":check(false,"training start");return
		if not i:
			while g.sim.tick<45:await wait(1)
			g.cinema=true
			while g.sim.tick<68:await wait(1)
			await snap("scoop")
			while g.sim.tick<81:await wait(1)
			await snap("lift")
			while g.sim.tick<103:await wait(1)
			await snap("contact")
			while g.sim.tick<114:await wait(1)
			await snap("rebound")
			await wait(20)
			g.cinema=false
			await wait(3)
		else:await wait(204)
		await ui("speed:4")
		await result_wait()
		log_msg("drill %s throws=%d blocks=%d tick=%d"%[g.drill.layout.depth,g.drill.throws,g.drill.blocks,g.sim.tick])
		check(g.drill.blocks==(4 if i==0 else 0),"shield timing "+str(i))
		await snap("drillresult"+str(i))
		await ui("drill")
		await wait(19)
	await key(KEY_ESCAPE)
	check(g.mode=="home" and original==g.plans.signature(g),"drill preserved board")
	await ui("continue")
	check(g.active_case==10 and g.tally==[10,9],"continue after practice")

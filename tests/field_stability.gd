extends SceneTree
## Seeded endurance and state invariants. This is a logical-time test, not
## a substitute for recording long sessions in a rendered game window.
const Battle := preload("res://sim/battle.gd")
const S := preload("res://game/scenarios.gd")
var b := Battle.new()
var rng := RandomNumberGenerator.new()
var failures := 0
var checks := 0
var event_totals := {}
var max_lift := 0.0
var test_name := ""

func verify(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	if failures<12:
		print("FAIL ",label," case=",test_name," t=",b.tick)

func sample() -> void:
	var life := [0,0]
	var possible := [0.0,0.0]
	var left := [0.0,0.0]
	var cured := [0.0,0.0]
	var summons := [0,0]
	var shamans := [0,0]
	var valid := true
	var rocks := Battle.rocks(b.map_id)
	for u: Battle.Unit in b.units:
		if u.hp > 0.0:
			life[u.team]+=1
		if u.summoned:
			summons[u.team]+=1
		if u.kind==4:
			shamans[u.team]+=1
		possible[u.team]+=u.max_hp
		left[u.team]+=u.hp
		cured[u.team]+=u.healing
		valid = valid and u.uid<b.units.size() and b.units[u.uid]==u and u.pos.is_finite() and u.dir.is_finite() and u.vel.is_finite()
		valid = valid and absf(u.pos.x)<24.001-u.radius and absf(u.pos.y)<14.001-u.radius
		valid = valid and u.action>=0.0 and u.action<=1.0 and u.hp>=0.0 and u.hp<=u.max_hp+.00001 and u.lift>=0.0 and is_finite(u.lift)
		valid = valid and u.hit>=0.0 and u.hit<=1.0 and u.target<b.units.size() and u.stun>=0.0 and u.buff>=0.0
		valid = valid and u.impact_dir.is_finite() and u.shove.is_finite() and is_finite(u.rise) and u.land>=0.0 and u.land<=1.0 and u.tumble>=0.0 and u.tumble<=1.0
		valid = valid and u.guard>=0.0 and u.guard<=1.0 and u.rally>=0.0 and u.armed>=0.0 and u.frost>=0.0
		valid = valid and u.hoist>=0.0 and u.hoist<=1.0 and u.sway>=0.0 and u.sway<=1.0
		if u.grip>=0:
			var target:=b.units[u.grip]
			valid = valid and u.hp>0 and u.kind==14 and u.held_by<0 and target.held_by==u.uid and target.hoist==u.hoist and u.team!=target.team
		elif u.held_by>=0:
			var holder:=b.units[u.held_by]
			valid = valid and u.hp>0 and holder.grip==u.uid and u.action==0.0 and u.rise==0.0 and u.kind!=7
		else:
			valid = valid and u.hoist==0.0
		for rock: Vector2 in rocks:
			valid = valid and u.pos.distance_to(rock)>1.649+u.radius
		max_lift=maxf(max_lift,u.lift)
	for s: Battle.Shot in b.shots:
		valid = valid and s.pos.is_finite() and is_finite(s.vy) and s.height>0.0 and s.dir.is_finite() and s.kind in [2,5,15]
	verify(valid,"finite state, bounds and stable ids")
	verify(life==b.alive,"alive counter")
	verify(b.high_tide==(floori(b.tick/300.0)%2==1 or (b.rules & Battle.PERMANENT_TIDE)!=0),"tide cadence")
	for t in 2:
		verify(summons[t]<=shamans[t],"summon limit")
		verify(absf(cured[t]-b.healing[t])<0.00001,"healing counter")
		verify(b.charge[t]>=0.0 and b.charge[t]<1.0,"charge interval")
		if b.time<=120.0:
			verify(absf(left[t]+b.damage[1-t]+b.spent[t]-possible[t]-b.healing[t])<.0001,"HP conservation")

func run_case(layout: Array, map_id: int, value: int, label: String, rules:=0, plans:=[]) -> void:
	test_name=label
	b.setup(layout, map_id, value, rules, plans)
	verify(b.units.size()==layout.size() and b.tick==0 and b.winner==-1 and b.shots.is_empty() and b.events.is_empty() and b.phases==[0,0] and b.orders==(plans if not plans.is_empty() else [0,0]),"reset")
	b.step(0.0)
	verify(b.tick==0 and b.time==0.0,"zero-step pause")
	sample()
	var changes:=[0,0]
	for i in 4300:
		b.step()
		for e in b.events:
			event_totals[e.type]=int(event_totals.get(e.type,0))+1
			if e.type=="order":
				verify(e.value>changes[e.team] and e.value==b.phases[e.team] and e.value<=3 and b.orders[e.team]!=0 and e.pos.is_finite(),"monotone order phase")
				changes[e.team]=int(e.value)
			elif e.type in ["throw","grab","hook","smash","charge","repel"]:
				verify(e.actor>=0 and e.victim>=0 and b.units[e.actor].team==e.team and b.units[e.victim].team!=e.team,"combat event targets")
		if b.tick%15==0: sample()
		if b.winner>=0:break
	sample()
	verify(b.winner>=0 and b.winner<=2 and b.shots.is_empty() and changes==b.phases,"terminal step")
	var t := b.tick
	var verdict := b.winner
	b.step()
	verify(b.tick==t and b.winner==verdict and b.events.is_empty(),"idempotent settlement")

func fixture() -> void:
	run_case([],0,1,"empty")
	verify(b.winner==2,"empty draw")
	run_case([S.entry(0,2,Vector2(-23.95,13.95))],0,2,"solo")
	verify(b.winner==0,"solo victory")
	for map_id in 3:
		var centre := Battle.rocks(map_id)[0]
		run_case([S.entry(0,0,centre),S.entry(1,0,centre)],map_id,43,"overlap")
		verify(b.time<60.0,"coincident centre resolved")
		run_case([S.entry(0,2,centre-Vector2(3,0)),S.entry(1,2,centre+Vector2(3,0))],map_id,985,"archer")
		verify(b.time<60.0,"blocked archers relocate")
		run_case([S.entry(0,0,Vector2(-20,0),1),S.entry(1,0,Vector2(20,0),1)],map_id,9,"hold")
		verify(b.time>30.0 and b.time<90.0,"defenders break camp")
		var casters: Array=[]
		for side in 2:
			S.line(casters,side,4,9.0,6)
		run_case(casters,map_id,15,"healer mirror")
		verify(b.time<120.0,"healer stalemate")
	var caster := [S.entry(0,6,Vector2(-3.0,5.0))]
	for i in 5: caster.append(S.entry(1,1,Vector2(.6,4.4+i),1))
	b.setup(caster,1,387)
	for u in b.units:
		u.cooldown = 0.0
	b.tick = 299
	var hits := 0
	for tick in 15:
		b.step()
		for effect in b.events:
			if effect.type=="bolt":hits+=1
	verify(hits==5,"high tide chain reaches five")
	b.setup(caster,1,387)
	for u in b.units:
		u.cooldown = 0.0
	hits = 0
	for tick in 15:
		b.step()
		for effect in b.events:
			if effect.type=="bolt":hits+=1
	verify(hits==3,"low tide chain reaches three")
	var wave := [S.entry(0,0,Vector2(-3.1,0),1),S.entry(1,0,Vector2(16,0),1)]
	b.setup(wave,0,791)
	for i in 260:b.step()
	verify(b.rings==[1,0] and b.units[0].buff>0 and b.units[1].hp<b.units[1].max_hp and b.units[1].lift>0,"bell and airborne shock")
	b.setup([],0,0)

func roster(index: int) -> Array:
	var out: Array = []
	rng.seed = 690001+index
	for t in 2:
		var width := rng.randi_range(4,13)
		var rows := rng.randi_range(1,4)
		for j in rows:
			var x := (8.4 + 2.3*j+rng.randf_range(0,1))*(2*t-1)
			var order := 1 if index%9==0 else rng.randi_range(0,4)
			for i in width:
				var z := (i - (width-1)*.5)*1.85
				out.append(S.entry(t,rng.randi_range(0,15),Vector2(x,z),order))
	return out

func _initialize() -> void:
	var user_args := OS.get_cmdline_user_args()
	var rounds := 360 if user_args.has("soak") else 24
	var shard_idx := 0
	var shard_total := 1
	for a in user_args:
		if a.begins_with("--shard="):
			var parts := a.substr(8).split("/")
			if parts.size() == 2:
				shard_idx = int(parts[0])
				shard_total = maxi(1, int(parts[1]))
	var start := Time.get_ticks_msec()
	if shard_idx == 0:
		fixture()
	var fixture_count := checks
	var fixture_failures := failures
	print("fixture checks=",fixture_count," failed=",fixture_failures)
	var before := OS.get_static_memory_usage()
	var object_before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var counts := [0,0,0]
	var total := 0
	var max_ticks := 0
	var late := 0
	var elapsed: Array[float]=[]
	var changes := 0
	var high := 0
	var executed := 0
	for i in rounds:
		if i % shard_total != shard_idx:
			continue
		var group := roster(i)
		var pair:=((i * 5) + floori(i / 16.0)) % 16
		run_case(group,i%6,2179+i*139,"round "+str(i), (i*7) % 16, [pair % 4, floori(pair / 4.0)])
		total += b.tick
		max_ticks=maxi(max_ticks,b.tick)
		if b.time>120.0: late+=1
		if b.winner>=0:counts[b.winner]+=1
		changes+=group.size()
		high=maxi(high,group.size())
		elapsed.append(b.time)
		executed += 1
		if executed % 60 == 0:
			print("rounds=",executed," seconds=",total/30.0," failures=",failures)
	b.setup([],0,0)
	var after := OS.get_static_memory_usage()
	var object_after := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	print("Events ",event_totals)
	var wall := (Time.get_ticks_msec()-start)*.001
	elapsed.sort()
	var median_s := elapsed[floori(elapsed.size() * .5)] if not elapsed.is_empty() else 0.0
	var output := PackedStringArray([
		"# 战斗逻辑连续运行与状态检查",
		"Godot %s Windows headless。同一个 Battle 实例反复 setup，使用 30 Hz 模拟步长，无窗口与实际等待。以下时间区分模拟推进量与真实耗时。" % Engine.get_version_info().string,
		"- 定向检查 %d 条，失败 %d 条。空队、单队、岩心重叠、岩石阻箭、双坚守、铃巫互疗、涨落潮雷链、潮钟击飞均纳入。" % [fixture_count,fixture_failures],
		"- 连续 %d 场随机混编，六张地图轮换，16 种规则按 (7i) %% 16 轮换，双方各选四种军令之一，兵种和布阵指令从 16 和 5 种中组合，累计投入 %d 名初始单位，最多 %d 人同场。布局种子 690001 + i，对战种子 2179 + 139i，每第九场双方均采用坚守布阵。" % [executed,changes,high],
		"- 共 %d 个逻辑步，模拟 %.2f 分钟。含定向检查和状态检查的真实耗时 %.2f 秒。" % [total,total/1800.0,wall],
		"- 朱胜 %d，青胜 %d，平局 %d。战长中位 %.2f 秒，最长 %.2f 秒，进入决胜耗血期 %d 场。" % [counts[0],counts[1],counts[2],median_s,max_ticks/30.0,late],
		"- 每半秒及开战、结算时检查有效坐标、碰撞边界、生命与治疗守恒、统计、角色状态、弹道、召唤上限、抓取双方绑定。另逐事件检查军令阶段、抓投、钩索、锤击和冲阵的双方身份，验证重复开局与重复结算。总计 %d 条断言，失败 %d 条。抽样最大离地 %.2f 米。" % [checks,failures,max_lift],
		"- 对象监视器初值 %d，末值 %d。Godot 静态内存计数前后相差 %d 字节。这两次读数包含引擎和测试脚本本身，不能据此证明不存在泄漏。" % [object_before,object_after,after-before],
		"未测长期 GPU 驱动、音频、渲染内存与人类游玩疲劳。脚本默认短测 24 局，加 -- soak 执行 360 局。"
	])
	var suffix := "" if shard_total == 1 else "_s%d" % shard_idx
	var dest := ("res://qa/v4/field/stability%s.md" % suffix) if rounds>24 else ("res://qa/v4/field/short%s.md" % suffix)
	var report := FileAccess.open(dest,FileAccess.WRITE)
	report.store_line("\n\n".join(output))
	report.close()
	print("\n".join(output))
	quit(1 if failures else 0)

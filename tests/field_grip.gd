extends SceneTree
## Check the public battle and checkpoint paths. Force injection is confined
## to interruption probes, so the ordinary throw is a legal deployment.
const B := preload("res://sim/battle.gd")
const S := preload("res://game/scenarios.gd")
const C := preload("res://game/chronicle.gd")
const Rows := preload("res://game/frame_rows.gd")
var b := B.new()
var errors := 0
var checks := 0
var report := FileAccess.open("res://qa/v4/field/grip.md",FileAccess.WRITE)
var log_file := FileAccess.open("res://qa/v4/field/grip.csv",FileAccess.WRITE)

func check(ok: bool, title: String, note: String) -> void:
	checks += 1
	errors += int(not ok)
	var text := "|%s|%s|%s|" % [title, "通过" if ok else "失败", note]
	report.store_line(text)
	print(text)

func restart(kind := 0) -> void:
	b.setup([S.entry(0,14,Vector2(-4.2,0)),S.entry(1,kind,Vector2(4.2,0))],0,73)

func mark() -> int:
	var state := [b.tick,b._random.state,b.damage,b.healing,b.kills,b.launches,b.rings,b.collisions,b.guards,b.phases,b._orders_state,b.order_points]
	for u in b.units: state.append(Rows.take_unit(u))
	for s in b.shots: state.append(Rows.take_shot(s))
	return hash(state)

func replay(label: String, target: int) -> void:
	var stash := C.new()
	stash.capture(b)
	var signature := mark()
	var captured := b.tick
	var original := 0
	while b.winner < 0 and b.tick < target:
		b.step()
		original = hash([original,b.events,mark()])
	var end := b.tick
	var restored := stash.restore(b,captured)
	var equal := signature == mark() and b.tick == captured
	var after := 0
	while b.winner < 0 and b.tick < target:
		b.step()
		after = hash([after,b.events,mark()])
	check(restored and equal and after==original and b.tick==end, label,"从第 %d 步恢复，逐步比对至 %d 步，指纹 %d / %d" % [captured,end,original,after])

func contact() -> void:
	restart()
	var bear := b.units[0]
	var foe := b.units[1]
	var start := 0
	var release := 0
	var ground := 0
	var count := 0
	var mismatch := 0
	var max_error := 0.0
	var height := 0.0
	var clean := true
	var before := 0.0
	var dealt := 0.0
	var ids := true
	for i in 144:
		b.step()
		for e in b.events:
			if e.type in ["grab","throw","land"] and e.victim==1:
				ids = ids and e.actor==0
				match e.type:
					"grab":
						start = b.tick
						before = foe.hp
					"throw":
						release = b.tick
						dealt = before - foe.hp
						clean = clean and bear.threw and bear.grip<0 and foe.held_by<0 and foe.shove.dot(bear.dir)<0 and foe.rise>0.0
					"land":
						if ground==0:ground = b.tick
		if bear.grip>=0:
			count+=1
			if bear.grip!=1 or foe.held_by!=0 or bear.hoist!=foe.hoist or foe.action!=0.0:mismatch+=1
			var expected := B.grip_offset(bear.grip_origin,bear.dir,bear.hoist)
			var actual := Vector3(foe.pos.x-bear.pos.x,foe.lift,foe.pos.y-bear.pos.y)
			max_error = maxf(max_error,actual.distance_to(expected))
			clean = clean and foe.hp==before and bear.attacks==0
		height = maxf(height,foe.lift)
		log_file.store_line("%d,%.5f,%d,%d,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f" % [b.tick,1.0-bear.action,bear.grip,foe.held_by,bear.hoist,bear.pos.x,foe.pos.x,foe.lift,foe.rise,foe.tumble,foe.sway,foe.land,foe.hp])
		if ground>0:break
	check(start>0 and count>=8 and mismatch==0 and max_error<0.0001,"双向抓取与抬升","第 %d 步抓住，保持 %d 步，受击者与抓取约束的最大位置误差 %.7f 米" % [start,count,max_error])
	check(clean and release-start==count and dealt>0 and bear.attacks==1,"释放时结算一次","第 %d 步松手，此前目标未扣血。释放扣血 %.2f，抛出后峰高 %.2f 米" % [release,dealt,height])
	check(ground>release and ids and foe.pos.x<bear.pos.x and foe.tumble==1.0,"越肩、翻转、落地及事件双方","第 %d 步落地，熊与目标横坐标 %.2f、%.2f 米" % [ground,bear.pos.x,foe.pos.x])
	restart()
	for j in start+4:b.step()
	replay("恢复抓取中间帧",ground+12)

func interrupted(mode: int) -> void:
	restart()
	var bear := b.units[0]
	var foe := b.units[1]
	for i in 110:
		b.step()
		if bear.hoist>0.5:break
	var linked := bear.grip>=0
	if mode==0:
		b._hurt(foe,bear,1.0,Vector2.LEFT,4.0,0.65,true)
	elif mode==1:
		b._hurt(foe,bear,999.0,Vector2.LEFT,2.0,0.0,true)
	else:
		b._hurt(bear,foe,999.0,Vector2.RIGHT,2.0,0.0,true)
	var launched := false
	for i in 24:
		b.step()
		if b.winner>=0:b.settle(B.STEP)
		for e in b.events:
			if e.type=="throw":launched=true
	check(linked and bear.grip<0 and foe.held_by<0 and not launched and bear.attacks==0 and foe.hoist==0 and bear.hoist==0,["投手受控","投手阵亡","目标阵亡"][mode],"约束双方已分离，结算摔投 %d 次" % bear.attacks)

func contested() -> void:
	b.setup([S.entry(0,14,Vector2(-1.25,-0.8)),S.entry(0,14,Vector2(-1.25,0.8)),S.entry(1,0,Vector2.ZERO)],0,73,8)
	for u in b.units:u.cooldown = 0.0
	var grabs := 0
	var throws := 0
	for i in 29:
		b.step()
		for e in b.events:
			grabs += int(e.type=="grab")
			throws += int(e.type=="throw")
	check(grabs==1 and throws==1,"两熊同刻争抢同一目标","抓住 %d 次，完成 %d 次" % [grabs,throws])

func _initialize() -> void:
	report.store_line("# 抓投、打断与回放\n")
	report.store_line("枫潮庭、种子 73，朱熊与青蟹盾各离中线 4.2 米。双方初始进军，使用真实自动攻击。下表三项中断试验在抬起过半时额外注入受击。双熊抢人是贴身、首冷却清零的独立碰撞测试。回放使用游戏的战斗快照和字段表，逐步比对单位、弹道、军令、随机数、战果与全部事件。[抓投轨迹](grip.csv)。\n")
	report.store_line("|检查|结果|记录|\n|---|---|---|")
	log_file.store_line("tick,attack_progress,grip,held_by,hoist,actor_x,victim_x,lift,rise,tumble,sway,land,hp")
	contact()
	for i in 3:interrupted(i)
	contested()
	b.setup(S.make(10),S.MAP_IDS[10],7412+10*317,0,[3,2])
	for i in 170:
		b.step()
		if b.phases[1]==2:break
	replay("恢复撤退中的两军与钩索",4300)
	b.setup(S.make(15),S.MAP_IDS[15],7412+15*317,0,[1,3])
	for i in 145:b.step()
	replay("恢复混编的合围与增援",4300)
	report.store_line("\n共 %d 项，失败 %d 项。位置误差针对模拟体中心，不代表最终画面的手掌接触精度。" % [checks,errors])
	report.close()
	log_file.close()
	quit(errors)

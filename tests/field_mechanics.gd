extends SceneTree
# Deterministic fixtures. "impact" probes directly inject the same push pulse
# to compare surfaces, masses and contacts without differences in AI aim.
const B := preload("res://sim/battle.gd")
const S := preload("res://game/scenarios.gd")
var b := B.new()
var failed := 0
var checks := 0
var events := {}
var event_ticks := {}
var peak := 0.0
var spin := 0.0
var rebound := false
var land := 0.0
var furthest := 0.0
var seen_rally := 0
var traces := PackedStringArray()
var report := FileAccess.open("res://qa/v4/field/mechanics.md",FileAccess.WRITE)
func ok(test: bool, title: String, finding) -> void:
	checks += 1
	if not test: failed += 1
	var msg := "|%s|%s|%s|" % [title,"通过" if test else "失败",finding]
	report.store_line(msg)
	print(msg)

func reset(layout:Array, map:=0, rules:=8) -> void:
	b.setup(layout,map,7319,rules)
	peak=0.0
	spin=0.0
	rebound=false
	land=0.0
	furthest=0.0
	seen_rally=0
	events={}
	event_ticks={}
	for u in b.units:
		u.cooldown=0.0

func play(count:int, target:=1, trace:="") -> void:
	var u:=b.units[target]
	for i in count:
		b.step()
		peak=maxf(peak,u.lift)
		furthest=maxf(furthest,u.pos.x-u.origin.x)
		spin=maxf(spin,u.tumble)
		land=maxf(land,u.land)
		rebound=rebound or (u.bounced and u.rise>0.0)
		var rallied:=0
		for ally in b.units:
			if ally.team==0 and ally.rally>0:
				rallied+=1
		seen_rally=maxi(rallied,seen_rally)
		for e in b.events:
			events[e.type]=events.get(e.type,0)+1
			if not event_ticks.has(e.type):
				event_ticks[e.type]=[]
			event_ticks[e.type].append(b.tick)
		if not trace.is_empty():
			traces.append("%s,%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f" % [trace,b.tick,u.pos.x,u.pos.y,u.lift,u.rise,u.shove.x,u.tumble,u.land,u.stun,u.hp])
		if b.winner>=0:break

func p(team:int,k:int,x:float,z:=0.0,stance:=1)->Dictionary:
	return S.entry(team,k,Vector2(x,z),stance)

func pulse(target:int, map:int, force:float, trail:String, x:=-9.0) -> Array:
	reset([p(0,7,-19.),p(1,target,x)],map)
	b._hurt(b.units[0],b.units[1],11.0,Vector2.RIGHT,force,0.36,true)
	play(44,1,trail)
	return [furthest,peak,spin,land,rebound]

func _initialize():
	report.store_line("# 战斗机制定向实测\n\nGodot Windows headless，固定 30 Hz，种子 7319。除特别标注外，关闭潮钟，首攻冷却归零。脉冲试验用战斗系统实际受击接口注入指定方向冲量，隔离 AI 站位和命中差异。其余试验使用实际单位动作和伤害。连续轨迹见 mechanics.csv。\n")
	report.store_line("|样本|判定|实测|\n|---|---|---|")
	traces.append("probe,tick,x,z,lift,rise,shove_x,tumble,land,stun,hp")
	var light := pulse(2,0,10.2,"fox")
	var heavy := pulse(7,0,10.2,"whale")
	ok(light[0]>heavy[0] and light[1]>heavy[1],"同向冲量 10.2，狐弓与巨鲸","最大水平位移 %.2f / %.2f 米，离地 %.2f / %.2f 米" % [light[0],heavy[0],light[1],heavy[1]])
	ok(light[2]>0.99 and light[3]>0.6 and light[4] and not heavy[4],"翻转、着地和反弹","狐弓翻转相位 %.2f，着地强度 %.2f，反弹 %s，巨鲸反弹 %s" % [light[2],light[3],light[4],heavy[4]])
	var dry:=pulse(1,0,4.1,"grass",-10.5)
	var ice:=pulse(1,5,4.1,"ice",-10.5)
	ok(ice[0]>dry[0]*1.65,"同一贴地冲量 4.1，草地与冰道","最大水平位移 %.2f / %.2f 米" % [dry[0],ice[0]])
	reset([p(0,7,-15.),p(1,1,0.),p(1,1,1.13),p(1,1,2.25)])
	b._hurt(b.units[0],b.units[1],10.0,Vector2.RIGHT,11.8,0.5,true)
	play(25,1,"relay")
	ok(b.collisions[0]==2 and b.units[2].hp<121 and b.units[3].hp<121,"一击撞散两名后排，传递上限两跳","连撞 %d，接力受伤 %.2f / %.2f" % [b.collisions[0],121-b.units[2].hp,121-b.units[3].hp])
	reset([p(0,7,-16.),p(1,1,22.9)])
	b._hurt(b.units[0],b.units[1],12.0,Vector2.RIGHT,12.0,0.4,true)
	play(3,1,"wall")
	ok(b.collisions[0]==1 and b.units[1].shove.x<0,"岛边碰撞反弹","撞击 %d，反向水平速度 %.2f" % [b.collisions[0],b.units[1].shove.x])
	reset([p(0,7,-16.),p(1,1,0.)])
	for i in 15:
		b._hurt(b.units[0],b.units[1],1.0,Vector2.RIGHT,0.0,0.22,true)
		b.step()
	ok(b.units[1].stun<=0 and b.units[1].recover>0,"连续 15 帧受控，恢复期防止永控","硬直 %.3f 秒，保护期剩 %.2f 秒" % [b.units[1].stun,b.units[1].recover])
	reset([p(0,8,-5.,0.,0),p(1,0,-3.),p(1,2,1.2)])
	play(12,2,"dash")
	ok(events.has("dash") and b.units[0].pos.x > b.units[1].pos.x and b.units[2].hp<78,"螳刃越过盾兵，突袭狐弓","刺客 x=%.2f，盾兵 x=%.2f，弓手余血 %.1f" % [b.units[0].pos.x,b.units[1].pos.x,b.units[2].hp])
	reset([p(0,1,-2.),p(1,2,.2),p(1,9,.35,1.95)])
	play(12)
	ok(events.has("brace") and b.units[2].hp<266,"龟卫援护","援护 %d 次，弓手与龟卫分摊后失血 %.2f / %.2f" % [b.rescues[1],78-b.units[1].hp,266-b.units[2].hp])
	reset([p(0,10,-3.),p(1,1,3.)])
	play(26,1,"pull")
	var pull:=b.units[1].pos.x
	reset([p(0,10,-3.),p(1,7,3.)])
	play(26,0,"reverse")
	ok(pull<1.0 and b.units[0].pos.x>-1.0 and b.units[1].shove.length()==0.0 and b.units[1].hp==b.units[1].max_hp,"蛙钩拉枪卫，碰到巨鲸改拉自己","枪卫 x=%.2f，反拉蛙钩 x=%.2f，巨鲸承受拉速 %.2f" % [pull,b.units[0].pos.x,b.units[1].shove.length()])
	reset([p(0,11,-4.),p(1,1,3.0),p(0,1,-3.,1.5),p(0,1,-3.,-1.5),p(0,1,-3.,7.)])
	play(15)
	ok(seen_rally==2 and b.units[4].rally==0.0,"鹿鼓范围增援","近处受益 %d 名，远处鼓舞剩时 %.2f 秒" % [seen_rally,b.units[4].rally])
	reset([p(0,12,-4.,4.),p(1,1,0.,4.),p(1,1,1.9,4.),p(1,1,-4.,9.)],2)
	play(14)
	ok(b.units[1].frost>b.units[2].frost and b.units[2].frost>0.0 and b.units[3].frost==0.0,"冰鹤扇面与水域增幅","涉水 / 干地 / 侧后方余霜 %.2f / %.2f / %.2f 秒" % [b.units[1].frost,b.units[2].frost,b.units[3].frost])
	reset([p(0,13,-.95),p(1,1,.95),p(1,1,1.4,1.3)])
	play(20)
	ok(events.has("fuse") and events.has("blast") and b.units[0].hp<=0.0 and b.units[1].hp<121.0 and b.units[2].hp<121.0,"燧鼠点火与溅射","事件步 %s，敌军余血 %.2f / %.2f" % [event_ticks,b.units[1].hp,b.units[2].hp])
	reset([p(0,13,-.85),p(1,13,.85),p(1,1,2.3)])
	play(3)
	b._hurt(b.units[2],b.units[0],999.0,Vector2.LEFT,0.0,0.0,true)
	play(3)
	ok(events.get("blast",0)==2 and b.winner==1,"击败引燃者后连环引爆","爆炸 %d 次，胜方 %d" % [events.get("blast",0),b.winner])
	reset([p(0,14,-.85),p(1,1,.85)])
	play(36,1,"throw")
	ok(events.has("throw") and b.units[1].pos.x < b.units[0].pos.x and peak>1.46,"熊相扑过肩摔","被摔者初始 x=0.85，末 x=%.2f，峰高 %.2f 米" % [b.units[1].pos.x,peak])
	reset([p(0,15,-4.),p(1,7,4.)])
	play(20)
	ok(events.get("shoot",0)==3,"风鸢连弩三次独立发射","发射步 %s" % str(event_ticks.get("shoot",[])))
	reset([p(0,3,-8.,0.,0),p(1,1,.5)])
	play(70,0,"brace")
	ok(b.guards[1]>0 and peak>0.5,"枪阵架枪拒马，冲骑反弹","架枪 %d，冲骑反弹高度 %.2f 米" % [b.guards[1],peak])
	var lanes:=[]
	for order in [0,1,2,3,4]:
		reset([p(0,3,-14.,7.,order),p(1,0,14.,7.)])
		play(54)
		lanes.append(b.units[0].pos)
	ok(lanes[1].x<-13.9 and lanes[2].y>8.0 and lanes[3].x<lanes[0].x and lanes[4].y<6.0,"五种战术，进军、坚守、侧袭、护阵、突破","1.8 秒位置依次为 %s" % str(lanes))
	var routes:=[]
	for map_id in [0,4]:
		reset([p(0,3,-13.,0.,0),p(1,0,16.)],map_id)
		play(45)
		routes.append(b.units[0].pos.x)
	ok(routes[1]>routes[0],"同骑兵在枫庭与金沙快道","1.5 秒时 x=%.2f / %.2f" % routes)
	var history:=FileAccess.open("res://qa/v4/field/mechanics.csv",FileAccess.WRITE)
	history.store_line("\n".join(traces))
	history.close()
	var result:="总计 %d 项，失败 %d 项。精确坐标仅对应此机器与版本。" % [checks,failed]
	report.store_line("\n"+result)
	report.close()
	print(result)
	quit(1 if failed else 0)

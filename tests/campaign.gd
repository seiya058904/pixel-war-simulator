extends SceneTree
const S=preload("res://game/scenarios.gd")
const B=preload("res://sim/battle.gd")
const V=preload("res://game/vault.gd")
const FRONT=[0,1,9,3,7,8,10,13,14]
const BACK=[2,5,6,10,11,12,15,8,3,1]
const STEPS=[[-8.,0.],[-12.,0.],[-8.,-8.],[-8.,8.],[-15.,0.],[-12.,8.]]
var rng:=RandomNumberGenerator.new()
var errors:=0
var vault:=V.new()

func valid(p:Vector2,k:int,map:int,units:Array)->bool:
	if p.x> -2.5 or p.x< -24.+B.RADIUS[k] or absf(p.y)>14.-B.RADIUS[k]:return false
	for rock in B.rocks(map):
		if p.distance_to(rock)<1.65+B.RADIUS[k]:return false
	for e in units:
		if Vector2(e.x,e.z).distance_to(p)<B.RADIUS[k]+B.RADIUS[e.kind]:return false
	return true

func create(id:int,plan:Array,shake:=false)->Dictionary:
	var units:=S.make(id)
	var cost:=0
	var pos:=0
	var caption:=""
	for k in plan:
		var loc:=Vector2(STEPS[pos][0],STEPS[pos][1])
		if shake:loc+=(Vector2(rng.randf_range(-.4,.4),rng.randf_range(-.4,.4))).snapped(Vector2(.1,.1))
		pos+=1
		var family:int=k%16
		var stance:=int(k/16.)
		var ok:=false
		for v in S.brush(1,0,loc,family):
			if cost+B.TYPES[family].cost>S.BUDGETS[id]:break
			if not valid(v,family,S.MAP_IDS[id],units):continue
			cost+=B.TYPES[family].cost
			units.append(S.entry(0,family,v,stance))
			ok=true
		if ok:caption+=B.TYPES[family].name+str(loc)+" "+S.STANCES[stance]+"，"
	return {"units":units,"cost":cost,"label":caption.trim_suffix("，")}

func play(id:int,items:Array,seed_offset:=0)->Array:
	var sim=B.new()
	sim.setup(items,S.MAP_IDS[id],7412+id*317+seed_offset)
	while sim.winner==-1 and sim.tick<4600:sim.step()
	if sim.winner<0:errors+=1
	return [sim.winner,sim.tick,sim.alive,sim.launches,sim.collisions]

func _initialize():
	var shard_idx := 0
	var shard_total := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shard="):
			var parts := a.substr(8).split("/")
			if parts.size() == 2:
				shard_idx = int(parts[0])
				shard_total = maxi(1, int(parts[1]))
	vault.root="user://qa_v4_caps_%d_"%OS.get_process_id()
	rng.seed=1772
	if shard_idx == 0:
		for id in S.NAMES.size():
			var m:int=S.MAP_IDS[id]
			var team:=S.make(id)
			var config:={"units":team,"map":m,"case":id,"seed":7412+id*317,"stamp":"trial","rules":0}
			if not vault.store("roster",config) or vault.read("roster").units.size()!=team.size():errors+=1
			for unit in team:
				for rock in B.rocks(m):
					if Vector2(unit.x,unit.z).distance_to(rock)<B.RADIUS[unit.kind]+1.65:
						print("BAD STONE ",id," ",unit)
						errors+=1
			if id in S.FREE:
				var end:=play(id,team)
				if end!=play(id,vault.read("roster").units):errors+=1
				print("FREE ",id," ",S.NAMES[id]," ",end)
	var suffix := "" if shard_total == 1 else "_s%d" % shard_idx
	var audit:=FileAccess.open("res://qa/v4/trials%s.md" % suffix,FileAccess.WRITE)
	var csv:=FileAccess.open("res://qa/v4/plans%s.csv" % suffix,FileAccess.WRITE)
	csv.store_line("trial,formations,cost,winner,tick,alive_red,alive_blue")
	audit.store_line("# 试炼与落点容错\n\n每笔为五人横列，左到右依次落笔，军费不足时按实际笔刷停在最后一个可放位置。每个方案取原阵和 16 轮落点偏移，偏移在横纵各 ±0.4 米内按 0.1 米取整。种子、青军和地形不变。搜索用正式笔刷与模拟，未模拟鼠标。不同关卡尝试的方案数量不同，命中率不能视为玩家难度。\n\n|试炼|军费|落笔顺序与战术|朱余|偏移胜场|搜索胜场/尝试|\n|---|---|---|---:|---:|---:|")
	var solved:=0
	for ti in S.TRIALS.size():
		if ti % shard_total != shard_idx:
			continue
		var id:int=S.TRIALS[ti]
		var wins:=0
		var tested:=0
		var best:=[]
		var margin:=-1
		var unique:={}
		for i in 130:
			var front:int=FRONT[i%FRONT.size()]
			var back:int=BACK[(i/FRONT.size()+i%FRONT.size())%BACK.size()]
			var plan:Array[int]=[front,back,0 if i%3 else 1,0 if i%3 else 1,6,8]
			if i>=90:
				plan[0]=front+16*[0,3,4,1][i%4]
				plan[1]=back
				plan[2]=8+2*16
				plan[3]=3+2*16
			var start:=create(id,plan)
			if unique.has(start.label):continue
			unique[start.label]=true
			var result:=play(id,start.units)
			tested+=1
			csv.store_line("%s,%s,%s,%s,%s,%s,%s"%[id,str(plan).replace(",","/"),start.cost,result[0],result[1],result[2][0],result[2][1]])
			if result[0]==0:
				wins+=1
				var value:int=result[2][0]
				if value>margin:
					best=plan
					margin=value
			if tested>=38 and wins>=4:break
		if best.is_empty():
			print("UNSOLVED ",id," ",tested)
			errors+=1
			continue
		solved+=1
		var stable:=0
		for j in 16:
			if play(id,create(id,best,true).units)[0]==0:stable+=1
		var state:=create(id,best)
		var row:="|%s|%d / %d|%s|%s|%s / 16|%s / %s|"%[S.NAMES[id],state.cost,S.BUDGETS[id],state.label,margin,stable,wins,tested]
		audit.store_line(row)
		print(row)
	print("SOLVED ",solved," ERRORS ",errors)
	quit(errors)

extends SceneTree
const S=preload("res://game/scenarios.gd")
const B=preload("res://sim/battle.gd")
const STEPS=[[-8.,0.],[-12.,0.],[-8.,-8.],[-8.,8.],[-15.,0.],[-12.,8.]]
var rng:=RandomNumberGenerator.new()
var errors:=0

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

# Plans are the actual solutions printed in qa/v2/trials.md. No searching
# or changing the seed to compensate for a balance regression.
const ANSWERS := [
	[9,6,0],[0,2,1,1,6],[13,2,0,0,6,8],[9,6,0,0,6],
	[0,2,1],[9,6,0],[13,1,0,0,6],[8,8,0,0],
	[13,1,0,0,6,8],[9,5,0,0,6,8],[13,1,0,0,6,8],[7,6,0,0,6,8]
]
func _initialize():
	var result:=FileAccess.open("res://qa/v4/field/trials.md",FileAccess.WRITE)
	result.store_line("# 军费试炼旧解回归\n")
	result.store_line("逐一复用 V2 试炼解 的兵种、横列落笔顺序、军费、默认种子和地图，双方自由交锋。使用实际五人横列与圆形占位检查，附加横纵各 ±0.4 米内按 0.1 米取整的 16 次扰动，伪随机种子 1772。只断言原阵可胜，扰动结果仅作敏感度参考。\n")
	result.store_line("|试炼|落笔|军费|朱军余兵|扰动胜场|原阵|\n|---|---|---:|---:|---:|---|")
	rng.seed=1772
	for index in S.TRIALS.size():
		var id:int=S.TRIALS[index]
		var units:=create(id,ANSWERS[index])
		var verdict:=play(id,units.units)
		var passed:bool=verdict[0]==0 and units.cost<=S.BUDGETS[id]
		if not passed:errors+=1
		var shake_wins:=0
		for i in 16:
			if play(id,create(id,ANSWERS[index],true).units)[0]==0:shake_wins+=1
		var row:="|%s|%s|%d / %d|%d|%d / 16|%s|"%[S.NAMES[id],units.label,units.cost,S.BUDGETS[id],verdict[2][0],shake_wins,"通过" if passed else "失败"]
		result.store_line(row)
		print(row)
	result.store_line("\n共 %d 局，失败或超时 %d 项。"%[S.TRIALS.size()*17,errors])
	result.close()
	quit(errors)

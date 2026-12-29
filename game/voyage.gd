extends RefCounted
## Five battles, one persistent army. The whole route can be reconstructed
## from the seed and the chartered companies. Defeat lets you re-draft.
const S=preload("res://game/scenarios.gd")
const TEAMS := [
	["海门枪阵",1,4,0,2,3,"架枪截骑，盾兵顶在前头。"],
	["听涛重甲",9,2,2,3,3,"重盾掩护游射，适合正面相持。"],
	["追潮快骑",3,3,8,1,2,"冲向两翼并截住后排。"],
	["破冰渔队",10,2,14,1,0,"钩索拉近，摔投拆阵。"],
	["落日炮队",5,2,0,3,1,"炮火覆盖密集步兵，怕快骑。"],
	["冰雷二仪",6,2,12,1,0,"扇形减速，水道传雷。"],
	["烟火商旅",13,4,8,1,4,"火药桶冲入中路，刺客补刀。"],
	["撼海战鼓",7,1,11,1,4,"重锤开路，鼓声为同伴加速。"],
	["松风医队",4,2,0,3,3,"治疗并召回英灵，弥补消耗。"],
	["飞羽游团",15,2,2,2,0,"两组远射交替，擅长追杀。"],
	["月下刃舞",8,3,3,1,2,"直击薄弱后方，不宜硬闯重盾。"],
	["铁壁霜锋",12,2,9,1,3,"重盾与冰扇延缓对方推进。"]
]
const STOPS:=5
var seed_id:=0
var picks:Array=[]
var offers:Array[int]=[]
var foes:Array[int]=[]
var route:Array[int]=[]
var signed:=-1
var active:=false
var confirm:=false
var losses:=0
var streak:=0
var leg:=0

func create(number:int,drafted:Array=[],defeats:=0,retry:=0)->void:
	seed_id=number
	picks=drafted.duplicate()
	losses=defeats
	streak=retry
	confirm=false
	signed=-1
	prepare()

func state()->Dictionary:
	return {"seed":seed_id,"picks":picks.duplicate(),"losses":losses,"streak":streak}

func load_log(value:Dictionary)->void:
	var accepted:Array=[]
	for k in value.picks:accepted.append(int(k))
	create(int(value.seed),accepted,int(value.losses),int(value.streak))

func prepare()->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_id
	var atlas:=range(S.MAPS.size())
	route.clear()
	for i in STOPS:
		route.append(atlas.pop_at(rng.randi_range(0,atlas.size()-1)))
	foes.clear()
	offers.clear()
	if done():return
	rng.seed=seed_id*99+picks.size()*17239
	var available:=range(TEAMS.size())
	for i in picks.size()+1:
		foes.append(available.pop_at(rng.randi_range(0,available.size()-1)))
	rng.seed=seed_id*65+streak*209+picks.size()*19
	# Cards remain available independently of the enemy's hiring.
	available=range(TEAMS.size())
	for k in picks:available.erase(k)
	for i in 3:
		offers.append(available.pop_at(rng.randi_range(0,available.size()-1)))

func done()->bool:return picks.size()>=STOPS
func map_index()->int:return route[mini(STOPS-1,picks.size())]
func battle_seed()->int:return 1+(seed_id*113+picks.size()*739)%999999
func crew(army:Array,side:int,out:Array)->void:
	var ranked:=army.duplicate()
	ranked.sort_custom(func(a,b):return priority(a)<priority(b))
	for i in ranked.size():
		var row:Array=TEAMS[ranked[i]]
		var x:=8.40+float(i)*3.29
		var offset:float=0. if row[5]!=2 else (-6.6 if i%2 else 6.6)
		# Split each company into two sub-ranks. Keep companions close enough
		# for protection yet clear of the next rank and every terrain blocker.
		for half in 2:
			var kind:int=row[1+half*2]
			var order:int=row[5]
			var here:=x+(.81 if kind in [2,4,5,6,10,11,12,15] else -.81)
			if half and ((row[1] in [2,4,5,6,10,11,12,15])==(kind in [2,4,5,6,10,11,12,15])):
				here=x+(-.81 if kind in [2,4,5,6,10,11,12,15] else .81)
			S.line(out,side,kind,here,row[2+half*2],1.74,offset,order)

func priority(i:int)->int:
	return [2,0,4,3,8,6,1,2,9,7,5,1][i]

func roster(choice:int)->Array:
	var out:=[]
	crew(picks+[offers[choice]],0,out)
	crew(foes,1,out)
	if streak>0:S.line(out,0,0,23.5,mini(streak*2,8),1.55)
	return out

func resolve(victory:bool)->void:
	if victory:
		picks.append(signed)
		streak=0
	else:
		losses+=1
		streak+=1
	prepare()

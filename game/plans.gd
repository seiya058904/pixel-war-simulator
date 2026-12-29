extends RefCounted
## Side-wide orders, independent of the local stance painted on each unit.
## The notebook is indexed by the complete deployment so rematches are comparable.
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const PROBLEMS=[
	[0,0,"夺回潮钟","两翼有骑兵，正面却有炮火。让谁先接敌？",3],
	[8,1,"踏过火线","我方骑士跑得比盾兵快，燧鼠等在正前方。",13],
	[12,0,"越过霜阵","对岸弓手严阵以待。如何把燧鼠送到跟前？",12]
]
var problem:=-1
var seals:=0
var previous:Dictionary={}
var orders:Array=[0,0]
var draft:Array=[0,0]
var squad:=0
var naval:=0
var logbook:Dictionary={}
var board:=""
var round_events:Array=[]
var voyage_orders:=[0,0]

func signature(g)->String:
	# Position in the simulation is Vector2. Hash its actual float components so
	# a JSON round trip of a formation (1.13 vs 1.1300000000000001) stays identical.
	var rows:=[]
	for u in g.roster:
		var p:=Vector2(u.x,u.z)
		rows.append([int(u.team),int(u.kind),int(u.stance),p.x,p.y])
	return JSON.stringify([g.map_id,g.rng_seed,g.rules,rows],"",true,true).sha256_text()

func prepare(g)->void:
	draft=orders.duplicate()
	squad=g.side if g.mode=="edit" and not g.budget else 0
	if problem>=0:squad=leader()
	board=signature(g)

func begin(g)->void:
	round_events.clear()
	if g.voyage.active or g.watching_last:return
	board=signature(g)

func end(g)->void:
	if g.voyage.active or g.watching_last or board.is_empty():return
	if not logbook.has(board):
		if logbook.size()>=20:logbook.erase(logbook.keys()[0])
		logbook[board]={}
	var b=g.sim
	logbook[board][key(orders)]={"winner":b.winner,"alive":b.alive.duplicate(),"time":b.time,"bells":b.rings.duplicate()}

	if problem>=0 and b.winner==leader() and not seals&(1<<problem):
		seals|=1<<problem
		if not g.store.store("seals",{"earned":seals}):g.notice("破局进度未能写入")

func key(pair:Array)->int:return pair[0]*B.ORDER_NAMES.size()+pair[1]
func history()->Dictionary:return logbook.get(board,{})
func pick(idx:int,locked:bool)->void:
	if locked and squad!=leader():return
	if idx>=0 and idx<B.ORDER_NAMES.size():draft[squad]=idx

func commit(g,rematch:bool)->void:
	if g.budget or problem>=0:draft[1-leader()]=0
	if draft!=orders:
		if problem<0:
			g.history_point()
			g.autosave_wait=.72
		orders=draft.duplicate()
	g.overlay("")
	if rematch:g.start_war()
	else:
		g.refresh()
		g.notice("朱军  "+B.ORDER_NAMES[orders[0]]+"    ·    青军  "+B.ORDER_NAMES[orders[1]])

func cycle_naval(value:int)->void:
	naval=posmod(naval+value,B.ORDER_NAMES.size())

func start_route()->void:
	voyage_orders=orders.duplicate()
	orders=[naval,0]
func end_route()->void:
	orders=voyage_orders.duplicate()

func remember(event:Dictionary,tick:int)->void:
	round_events.append([tick,event.team,int(event.value)])

func leader()->int:return PROBLEMS[problem][1] if problem>=0 else 0

func matrix(g,index:int)->void:
	var pair:=[int(index/B.ORDER_NAMES.size()),index%B.ORDER_NAMES.size()]
	if (g.budget or problem>=0) and pair[1-leader()]!=0:return
	draft=pair

# Puzzle battles borrow only the playfield. Do not clear the undo stack, change
# the last saved replay, or replace the sandbox by autosaving the demonstration.
func puzzle(g,i:int)->void:
	if problem>=0 or g.mode!="home" or g.panel!="challenges":return
	previous={"map":g.map_id,"case":g.active_case,"budget":g.budget,"units":g.roster,"seed":g.rng_seed,
		"rules":g.rules,"tally":g.tally,"cost":g.cost,"plans":orders,"prior":g.prior,"memory":g.memory}
	problem=i
	g.prior={}
	g.memory={}
	g.active_case=PROBLEMS[i][0]
	g.rng_seed=7412+g.active_case*317
	g.rules=0
	g.budget=0
	orders=[0,0]
	g.switch_map(S.MAP_IDS[g.active_case])
	g.roster=S.make(g.active_case)
	g.refresh()
	g.start_war(true)
	g.notice("先看原局   ·   战报按 G，改%s军令翻盘"%g.SIDES[leader()],4.)

func leave_puzzle(g)->void:
	if problem<0:return
	problem=-1
	g.switch_map(previous.map)
	g.active_case=previous.case
	g.budget=previous.budget
	g.roster=previous.units
	g.rng_seed=previous.seed
	g.rules=previous.rules
	g.tally=previous.tally
	g.cost=previous.cost
	orders=previous.plans
	g.memory=previous.memory
	g.prior=previous.prior
	previous={}

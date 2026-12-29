extends RefCounted
const B=preload("res://sim/battle.gd")
const Lineup=preload("res://game/lineup.gd")
const DEFAULT=preload("res://assets/backstop.tres")
const LABELS=["朱军先锋","朱军后排","青军对手"]
var layout:Lineup=DEFAULT.duplicate()
var selected:=1
var page:=1
var old:Dictionary={}
var active:=false
var blocks:=0
var last:=-1
var throws:=0

func show(g)->void:
	if not active:
		if g.mode!="home":return
		old={"map":g.map_id,"case":g.active_case,"budget":g.budget,"units":g.roster,"seed":g.rng_seed,"prior":g.prior,
			"memory":g.memory,"rules":g.rules,"tally":g.tally,"cost":g.cost,"orders":g.plans.orders}
		active=true
		g.active_case=-1
		g.plans.orders=[0,0]
		g.prior={}
		g.memory={}
		g.budget=0
		g.rules=0
		g.switch_map(0)
	if g.reel.outcome:g.reel.close(g)
	if g.mode in ["result","war"]:last=blocks
	g.scene_screen("drill")
	g.score.switch(false)
	g.lens.unhook()
	g.lens.tilt=.415
	g.lens.distance=15.1
	g.lens.yaw=-.14
	g.lens.aim=Vector3(-1.8,1.1,1.33)
	g.lens.snap()
	populate(g)

func populate(g)->void:
	g.lens.distance=15.1+maxi(0,layout.ranks-3)*1.4+maxf(.0,layout.depth-8.)*.46
	g.roster=layout.roster()
	g.rng_seed=layout.pattern
	g.refresh()
	g.autosave_wait=-1.

func leave(g)->void:
	if not active:return
	active=false
	g.switch_map(old.map)
	g.active_case=old.case
	g.budget=old.budget
	g.roster=old.units
	g.rng_seed=old.seed
	g.rules=old.rules
	g.tally=old.tally
	g.cost=old.cost
	g.plans.orders=old.orders
	g.memory=old.memory
	g.prior=old.prior
	old={}

func handle(g,cmd:String,n:int)->bool:
	if cmd=="drill":show(g);return true
	if g.mode!="drill":return false
	match cmd:
		"training":
			g.start_war(true)
		"spot":
			selected=n
			page=g.Catalog.page(layout.values()[n])
		"pick":layout.choose(selected,n)
		"leaf":page=n
		"rank":layout.ranks=clampi(layout.ranks+n,1,5)
		"depth":layout.depth=clampf(layout.depth+.5*n,6.,10.)
		"restoreDrill":
			layout=DEFAULT.duplicate()
			selected=1
			page=g.Catalog.page(layout.support)
			last=-1
		_:return false
	if cmd in ["pick","rank","depth","restoreDrill"]:populate(g)
	return true

func begin(g)->void:
	throws=0
	blocks=0
	g.toast_left=0.
	g.speed=1
	g.lens.distance=13.4
	g.lens.aim=Vector3(-1.9,.85,.0)

func camera(g)->bool:
	if not active or g.reel.outcome or g.sim.tick>153 or layout.attacker!=14:return false
	var n:float=g.sim.time
	var track:=smoothstep(1.98,3.04,n)
	var depth:=layout.depth
	g.lens.yaw=-.46+.095*sin(n)
	g.lens.tilt=.38+track*.062
	g.lens.distance=lerpf(13.4,8.52+.8*(layout.ranks-3),smoothstep(.5,2.7,n))
	g.lens.aim=Vector3(lerpf(-1.5,-depth+.84,track),1.,.0)
	g.lens.extra_height=.23+.45*sin(smoothstep(2.,3.31,n)*PI)
	g.lens.director_cut=0
	g.director_time=3.7
	return true

func paint(h)->void:
	var g=h.g
	var x:float=h.cx-670.
	var y:float=h.h-235.
	h.gradient(0.,0.,h.w,175.,Color(h.INK,.87),Color(h.INK,0.),true)
	h.btn("home","返回",35,29,111,50)
	h.btn("restoreDrill","重置阵容",h.w-182,29,142,50)
	h.frame(h.cx-489,16,978,75)
	h.txt("练兵场",h.cx-452,53,27,h.GOLD,true)
	h.txt("每排",h.cx-298,53,18,h.LIGHT)
	h.btn("rank:-1","−",h.cx-230,31,48,45)
	h.txt("%d 名"%layout.ranks,h.cx-131,53,20,h.GOLD,true,1)
	h.btn("rank:1","+",h.cx-80,31,48,45)
	h.txt("后排离中线",h.cx+63,53,18,h.LIGHT)
	h.btn("depth:-1","−",h.cx+191,31,48,45)
	h.txt("%.1f 米"%layout.depth,h.cx+312,53,21,h.GOLD,true,1)
	h.btn("depth:1","+",h.cx+392,31,48,45)
	var info:="让盾手守在落点。把后排从 8 米挪到 6 米，比较反顶次数。"
	if layout.attacker!=14 or layout.support!=9:info="每排人数相同，朱军后排坚守。换将后，观察谁能打穿防线。"
	if last>=0:info="上次反顶 %d 次    ·    %s"%[last,info]
	h.plate(h.cx-416.,104.,832.,42.,Color(h.INK,.82))
	h.txt(info,h.cx,124,18,h.LIGHT,true,1)
	h.gradient(0,y-140.,h.w,375.,Color(h.INK,0.),Color(h.INK,.9),true)
	h.frame(x-16,y-16,1372,235,h.DARK)
	for i in 3:
		var k:int=layout.values()[i]
		var id:="spot:"+str(i)
		var left:float=x+317.*i
		var team:Color=h.TEAM[1 if i==2 else 0]
		h.plate(left,y,300,85,h.GOLD if i==selected else (h.PALE if id==h.hover else h.LINE))
		h.plate(left+2,y+2,296,81,Color("244355") if i==selected else h.PANE)
		h.portrait(k,left+8,y+7,71)
		h.txt(LABELS[i],left+97,y+25,17,team,true)
		h.txt(B.TYPES[k].name,left+97,y+57,21,h.LIGHT,true)
		h.txt("换将",left+275,y+42,16,h.GOLD if i==selected else h.PALE,true,2)
		h.register(id,left,y,300,85)
	h.btn("training","开始试阵   ›",x+951,y,386,85,true,26)
	for i in g.Catalog.LABELS.size():
		h.btn("leaf:"+str(i),g.Catalog.LABELS[i],x,y+101+i*54,162,47,page==i,18)
	for i in g.Catalog.count(page):
		var k:int=g.Catalog.unit(page,i)
		var left:float=x+180+145.*i
		var id:="pick:"+str(k)
		var chosen:bool=layout.values()[selected]==k
		h.plate(left,y+101,137,102,h.GOLD if chosen else (h.LIGHT if h.hover==id else h.LINE))
		h.plate(left+2,y+103,133,98,h.PANE)
		h.portrait(k,left+36,y+107,65)
		h.txt(B.TYPES[k].name,left+68,y+185,17,h.GOLD if chosen else h.LIGHT,chosen,1)
		h.register(id,left,y+101,137,102)

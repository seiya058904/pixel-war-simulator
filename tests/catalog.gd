extends SceneTree
# Content relationships that might otherwise break only when a player selects a late page.
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const C=preload("res://game/catalog.gd")
const H=preload("res://game/hud.gd")
const A=preload("res://roles/army.gd")
const P=preload("res://game/plans.gd")
const V=preload("res://game/vault.gd")
const F=preload("res://game/voyage.gd")
const L=preload("res://lands/island.gd")
var errors:=0
var checks:=0

func require(value:bool,name_:String)->void:
	checks+=1
	if not value:
		errors+=1
		printerr("FAIL "+name_)

func _initialize()->void:
	var n:=B.TYPES.size()
	for values in [B.RADIUS,B.SWING,B.MASS,C.BIOS,C.TALES,A.SIZES,A.STANCE]:
		require(values.size()==n,"per-unit table")
	require(C.SHEETS.size()==C.LABELS.size() and C.LABELS.size()==ceili(float(n)/C.WIDTH),"portrait pages")
	require(A.type_count==n,"mesh bank")
	var names:={}
	for i in n:
		var d:Dictionary=B.TYPES[i]
		require(not names.has(d.name),"distinct name")
		names[d.name]=true
		require(C.unit(C.page(i),C.row(i))==i and C.row(i)<C.count(C.page(i)),"ID to atlas and back")
		for field in ["cost","hp","damage","speed","reach","interval"]:require(d[field]>0.,"stat "+field)
		require(C.TALES[i]!="" and C.BIOS[i]!="" and d.skill!="" and d.desc!="","unit copy")
		require(B.SWING[i]>0. and B.RADIUS[i]>0. and B.MASS[i]>0.,"combat scalars")
	for page in C.SHEETS:
		require(page.get_width()==2*page.get_height() and page.get_height()>40,"4 by 2 square portrait cells in normalized UVs")
	for source in [H.ISLES,S.GROUND]:
		require(source.size()==S.MAPS.size(),"island count")
	require(L.CACHE_LIMIT==S.MAPS.size(),"cache covers maps")
	for source in [S.NOTES,S.BUDGETS,S.PICT,S.MAP_IDS]:require(source.size()==S.NAMES.size(),"scenario count")
	for id in S.NAMES.size():
		require(S.PAGES.filter(func(a):return id in a).size()==1,"chapter")
		require(S.PICT[id]>=0 and S.PICT[id]<n,"poster")
		require(S.MAP_IDS[id] in range(S.MAPS.size()),"island")
		require((id in S.TRIALS)==(S.BUDGETS[id]>0),"budget")
	for row in F.TEAMS:
		require(row[1] in range(n) and row[3] in range(n) and row[5] in range(S.STANCES.size()),"crew")
	require(B.ORDER_HINTS.size()==B.ORDER_NAMES.size() and B.ORDER_PHASES.size()==B.ORDER_NAMES.size(),"order copy")
	require(B.ORDER_NAMES.size()==preload("res://game/council.gd").NAMES.size(),"matrix")
	for q in P.PROBLEMS:require(q[0] in S.FREE and q[1] in [0,1] and q[4] in range(n),"puzzle")
	const W=preload("res://game/undertow.gd")
	const Drill=preload("res://game/practice.gd")
	require(W.CASES.size()==W.TITLES.size() and W.CASES.size()==W.CLUES.size(),"wave scenarios")
	for kind in W.CASES:require(kind in S.FREE,"no free wins from ranked trials")
	var form=Drill.DEFAULT.duplicate()
	for count in range(1,6):
		form.ranks=count
		for step in 9:
			form.depth=6.+.5*step
			var roster:Array=form.roster()
			require(roster.size()==count*3,"training count")
			for i in roster.size():
				var u=roster[i]
				for j in i:
					var q=roster[j]
					require(Vector2(u.x-q.x,u.z-q.z).length()>1.64,"starting separation")
	for k in n:
		for selected in 3:
			form.choose(selected,k)
			require(form.values()[selected]==k,"practice selection")
	for k in n:
		require(B.TYPES[k].ability in B.Skill.values(),"known skill")
	var store:=V.new()
	store.root="user://qa_migration_%s_"%OS.get_process_id()
	var data:={"case":0,"map":0,"seed":7412,"stamp":"legacy","units":S.make(0)}
	require(store.store("slot0",data) and store.read("slot0").plans==[0,0],"legacy board without orders")
	data.plans=[2,1]
	require(store.store("slot0",data) and store.read("slot0").plans==[2,1],"new orders")
	for bad in [false,null,[0],[0,-1],[0.2,0],[0,4],[1,1,1],["0",0]]:
		data.plans=bad
		require(not store.store("slot0",data),"reject malformed order")
	require(store.read("slot0").plans==[2,1],"last good survives")
	data.case=4
	data.map=S.MAP_IDS[4]
	data.seed=8680
	data.units=S.make(4)
	data.plans=[0,1]
	require(not store.store("slot0",data),"cannot change opponent in a trial")
	require(not store.store("seals",{"earned":8}),"bad seals")
	print("AUDIT checks=",checks," failures=",errors)
	quit(1 if errors else 0)

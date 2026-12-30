extends RefCounted
## Two generations per save. A failed write can never overwrite the latest valid copy.
const Battle := preload("res://sim/battle.gd")
const Scenario := preload("res://game/scenarios.gd")
const DEFAULTS := {"music":6,"sound":7,"quality":2,"shake":true,"bars":true,"full":false,"stars":0,"fps":false}
const CURRENT := "user://v4_"
var root := CURRENT
const LEGACY := ["user://v3_", "user://v2_", "user://"]
var issues := {}
const FORMAT := 1

func _file(key:String, index:int) -> String:
	return root + key + ["_a.sav","_b.sav"][index]

func _valid(key:String, data:Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY: return false
	if key=="waves":return _whole(data.get("earned"),0,(1<<preload("res://game/undertow.gd").CASES.size())-1)
	if key=="seals":return _whole(data.get("earned"),0,(1<<preload("res://game/plans.gd").PROBLEMS.size())-1)
	if key=="voyage":
		if not _whole(data.get("seed"),1,999999) or not _whole(data.get("losses"),0,2147483647) or not _whole(data.get("streak"),0,int(data.losses)):return false
		if typeof(data.get("picks"))!=TYPE_ARRAY or data.picks.size()>5:return false
		var seen:={}
		for n in data.picks:
			if not _whole(n,0,preload("res://game/voyage.gd").TEAMS.size()-1) or seen.has(int(n)):return false
			seen[int(n)]=true
		return true
	if key == "config":
		for k in DEFAULTS:
			if not data.has(k): return false
			if typeof(DEFAULTS[k]) == TYPE_BOOL:
				if typeof(data[k]) != TYPE_BOOL: return false
			elif not _whole(data[k],0,4095 if k=="stars" else (2 if k=="quality" else 10)): return false
		return true
	if not _whole(data.get("map"),0,Scenario.MAPS.size()-1) or not _whole(data.get("seed"),1,999999): return false
	if not _whole(data.get("case"),-1,Scenario.NAMES.size()-1): return false
	if not _whole(data.get("rules",0),0,15):return false
	var plans=data.get("plans",[0,0])
	if typeof(plans)!=TYPE_ARRAY or plans.size()!=2:return false
	for plan in plans:
		if not _whole(plan,0,Battle.ORDER_NAMES.size()-1):return false
	if int(data.case) in Scenario.TRIALS and int(plans[1])!=0:return false
	if int(data.case) in Scenario.TRIALS and (data.get("rules",0)!=0 or data.map!=Scenario.MAP_IDS[int(data.case)] or data.seed!=7412+317*data.case):return false
	if typeof(data.get("stamp")) != TYPE_STRING or data.stamp.length() > 32: return false
	if typeof(data.get("units")) != TYPE_ARRAY or data.units.size() > Scenario.LIMIT: return false
	for u in data.units:
		if typeof(u) != TYPE_DICTIONARY or not _whole(u.get("team"),0,1) or not _whole(u.get("kind"),0,Battle.TYPES.size()-1) or not _whole(u.get("stance"),0,Scenario.STANCES.size()-1): return false
		if not _number(u.get("x")) or not _number(u.get("z")): return false
		if absf(u.x)>24.0 or absf(u.z)>14.0 or (1.-2.*u.team)*u.x > -Scenario.CENTER_GAP: return false
	return true

func _number(v:Variant) -> bool:
	return (v is int or v is float) and is_finite(v)
func _whole(v:Variant, low:int,high:int) -> bool:
	return _number(v) and v>=low and v<=high and int(v)==v

func _read(key:String,i:int) -> Dictionary:
	var path:=_file(key,i)
	if not FileAccess.file_exists(path): return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>524288: return {}
	var blob := f.get_as_text()
	f.close()
	var j:=JSON.new()
	if j.parse(blob)!=OK or not j.data is Dictionary: return {}
	var doc:Dictionary=j.data
	if doc.get("format")!=FORMAT or not _whole(doc.get("revision"),1,2147483647): return {}
	var raw=doc.get("payload")
	if not raw is String or raw.sha256_text()!=doc.get("digest"): return {}
	if j.parse(raw)!=OK or not _valid(key,j.data): return {}
	return {"data":j.data,"rev":int(doc.revision),"idx":i}

func _latest(key:String) -> Dictionary:
	var a:=_read(key,0)
	var b:=_read(key,1)
	issues[key]=(a.is_empty() and FileAccess.file_exists(_file(key,0))) or (b.is_empty() and FileAccess.file_exists(_file(key,1)))
	return a if a.get("rev",0)>b.get("rev",0) else b

func read(key:String) -> Dictionary:
	var obj:Dictionary = _latest(key).get("data",{})
	# Each slot reads the newest available version. Never write old generations.
	if obj.is_empty() and root==CURRENT and not issues.get(key,false):
		for path in LEGACY:
			root=path
			obj=_latest(key).get("data",{})
			if not obj.is_empty() or issues.get(key,false):break
		root=CURRENT
	if obj.is_empty(): return {}
	if key in ["seals","waves"]:return {"earned":int(obj.earned)}
	if key=="voyage":
		obj.seed=int(obj.seed)
		obj.losses=int(obj.losses)
		obj.streak=int(obj.streak)
		var clean_picks:Array=[]
		for k in obj.picks:clean_picks.append(int(k))
		obj.picks=clean_picks
		return obj
	if key=="config":
		for k in DEFAULTS:
			if typeof(DEFAULTS[k])==TYPE_INT: obj[k]=int(obj[k])
	else:
		obj.rules=int(obj.get("rules",0))
		var plans:Array=obj.get("plans",[0,0])
		obj.plans=[int(plans[0]),int(plans[1])]
		for k in ["map","case","seed"]: obj[k]=int(obj[k])
		for u in obj.units:
			for k in ["kind","team","stance"]: u[k]=int(u[k])
	return obj

func store(key:String,data:Dictionary) -> bool:
	if not _valid(key,data): return false
	var prev:=_latest(key)
	var idx:int=1-prev.get("idx",1)
	var rev:int=prev.get("rev",0)+1
	var raw:=JSON.stringify(data,"",true,true)
	var blob:=JSON.stringify({"format":FORMAT,"revision":rev,"payload":raw,"digest":raw.sha256_text()})
	var f:=FileAccess.open(_file(key,idx),FileAccess.WRITE)
	if not f: return false
	f.store_string(blob)
	f.flush()
	f.close()
	return _read(key,idx).get("rev",0)==rev

extends SceneTree
## A test-only save namespace. Never load or overwrite the player profile.
const V=preload("res://game/vault.gd")
const S=preload("res://game/scenarios.gd")
var checks:=0
var bad:=0
func check(p:bool,s:String)->void:
	checks+=1
	if not p:
		bad+=1
		print("FAIL ",s)
func _initialize()->void:
	const BASE="res://qa/v4/audit/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE))
	var box:=V.new()
	box.root=BASE+"sample_%d_%d_"%[OS.get_process_id(),Time.get_ticks_usec()]
	check(V.CURRENT=="user://v4_" and V.LEGACY[0]=="user://v3_","legacy key order")
	if not box.read("waves").is_empty() or box.issues.waves:
		quit(2)
		return
	for mask in [1,3,7]:
		check(box.store("waves",{"earned":mask}),"earned "+str(mask))
		var cold:=V.new()
		cold.root=box.root
		check(cold.read("waves").get("earned")==mask,"cold "+str(mask))
	check(not box.store("waves",{"earned":8}),"mask overflow")
	check(box.read("waves").get("earned")==7,"rejected save preserved")
	var old:={"map":0,"seed":8363,"case":3,"stamp":"2026-12-29","units":S.make(3)}
	check(box.store("slot0",old),"legacy roster")
	var legacy:=box.read("slot0")
	check(legacy.rules==0 and legacy.plans==[0,0] and legacy.units.size()==1000,"backfill")
	old.plans=[1,3]
	old.rules=7
	check(box.store("slot0",old),"current roster")
	var now:=box.read("slot0")
	check(now.rules==7 and now.plans==[1,3] and now.units.size()==1000,"current")
	check(box.store("slot1",old),"independent slot")
	# Simulate an interrupted second generation in a *new* test path.
	var missing:=box._file("slot1",1)
	if FileAccess.file_exists(missing):
		quit(2)
		return
	var f:=FileAccess.open(missing,FileAccess.WRITE)
	f.store_string("{\"format\":1,\"revision\":2,\"payload\":")
	f.close()
	var other:=V.new()
	other.root=box.root
	check(other.read("slot1")==now and other.issues.slot1,"truncated generation")
	check(other.read("slot0")==now and not other.issues.slot0,"independent slot still valid")
	check(other.read("waves")=={"earned":7},"badges isolated")
	print("fresh save cases ",checks," mismatches ",bad," units ",now.units.size()," legacy rules ",legacy.rules," current rules ",now.rules," badges ",other.read("waves"))
	quit(bad)

extends SceneTree
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const V=preload("res://game/vault.gd")
var errors:=0
func check(ok:bool, msg:String)->void:
	if not ok:
		errors+=1
		printerr(msg)
func run_trial(config:Dictionary)->Array:
	var b:=B.new()
	b.setup(config.units,config.map,config.seed,config.get("rules",0))
	var events:=0
	var peak:=0.
	for i in 4600:
		if b.winner!=-1:break
		b.step(B.STEP)
		if i%12==0:
			for u in b.units:
				peak=maxf(peak,u.lift)
				check(u.pos.is_finite() and u.lift>=0 and u.lift<14,"invalid trajectory")
		if b.high_tide:events+=1
	check(b.winner>=0,"unfinished")
	if config.rules&8:check(b.rings==[0,0],"bell rang in silent mode")
	if config.rules&1:check(events==b.tick,"permanent tide broke")
	check(b.units[0].max_hp==(356. if config.rules&4 else 178.),"HP flag")
	return [b.tick,b.winner,b.kills,b.damage,b.rings,peak]

func _initialize():
	var vault:=V.new()
	vault.root="user://qa_lab_%d_"%OS.get_process_id()
	var d:={"map":0,"case":0,"seed":7412,"units":S.make(0),"stamp":"lab"}
	for m in 16:
		d.rules=m
		check(vault.store("lab",d),"store")
		var readback:=vault.read("lab")
		var r:=run_trial(d)
		check(r==run_trial(readback),"trajectory changed")
		print(m," ",r)
		if m==0:check(r[0]>30 and r[0]<4300 and r[2][0]+r[2][1]>25,"base battle ended prematurely or stalled")
	d.rules=16
	check(not vault.store("lab",d),"invalid flags")
	d.rules=3
	d.case=4
	d.map=1
	d.seed=8680
	check(not vault.store("lab",d),"challenge rule injection")
	print("16 rule combinations, 32 runs; failures=",errors)
	quit(errors)
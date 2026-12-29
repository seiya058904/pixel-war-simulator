extends SceneTree
## Separate processes share a test-specific prefix, assigned before _ready.
var g
var bad:=false
func _initialize():
	call_deferred("probe")

func check(p:bool,s:String):
	print("PASS " if p else "FAIL ",s)
	bad=bad or not p

func play(cmd:String):
	g.action(cmd)
	await process_frame
	g.action("speed:4")
	for step in 1600:
		await process_frame
		if g.mode!="war":break
	check(g.mode=="result","reached result for "+cmd)

func probe():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0] not in ["reopen_write","reopen_read"] or not args[1].is_valid_identifier():
		quit(2)
		return
	g=load("res://main.tscn").instantiate()
	var prefix="user://test_reopen_"+args[1]+"_"
	g.store.root=prefix
	root.add_child(g)
	await process_frame
	print("PROCESS ",OS.get_process_id()," ",args[0]," ",g.store.root)
	if g.store.root!=prefix:
		quit(3)
		return
	check(g.mode=="home" and not g.qa,"normal menu")
	g.lens.freeze_controls=true
	if args[0]=="reopen_write":
		if not g.restore.is_empty() or not g.voyage.picks.is_empty():
			quit(4)
			return
		g.preset(10)
		g.action("council")
		g.action("directive:3")
		g.action("decree")
		g.action("files")
		g.action("save:2")
		g.action("close")
		await play("go")
		g.preset(15)
		g.action("council")
		g.action("directive:2")
		g.action("decree")
		g.action("rules")
		g.action("rule:1")
		g.seed_text="98765"
		g.action("apply")
		check(g.rules==2 and g.rng_seed==98765,"custom seed and modifiers")
		g.action("bars")
		g.open_home()
		g.action("voyage")
		await play("sail:0")
		check(g.voyage.picks==[8],"won and charted first island")
		g.open_home()
	else:
		check(not g.options.bars,"options survived")
		check(g.voyage.picks==[8] and g.voyage.seed_id==8193,"read voyage on second boot")
		check(g.last_battle.get("case")==10 and g.last_battle.plans==[3,0],"voyage did not replace last ordinary battle")
		g.action("continue")
		check(g.active_case==15 and g.map_id==5 and g.rules==2 and g.rng_seed==98765 and g.roster.size()==114,"continue 114 units and conditions")
		g.open_home()
		g.action("voyage")
		await play("sail:2")
		check(g.voyage.picks==[8,10],"won island two after cold restart")
		g.open_home()
		g.action("continue")
		check(g.roster.size()==114 and g.rules==2 and g.plans.orders==[2,0],"restored draft after sailing")
		g.action("files")
		g.action("load:2")
		check(g.active_case==10 and g.roster.size()==19 and g.rng_seed==10582 and g.plans.orders==[3,0],"manual save survived")
	print("REOPEN ", "FAIL" if bad else "PASS")
	g.shutdown()

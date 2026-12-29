extends SceneTree
const Lens=preload("res://game/lens.gd")
const Battle=preload("res://sim/battle.gd")
const Cases=preload("res://game/scenarios.gd")
const Army=preload("res://roles/army.gd")
const Score=preload("res://game/score.gd")
var errors:=0

func check(ok:bool,label:String)->void:
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var lens:=Lens.new()
	root.add_child(lens)
	var world:=Battle.new()
	world.setup(Cases.make(9),Cases.MAP_IDS[9],7412+9*317)
	var flat:=func(_x,_z):return 0.
	var last:=Vector3.ZERO
	var peak:=0.
	var from:=Vector3.ZERO
	var wide:=0.
	for tick in range(1,251):
		world.step()
		for event in world.events:
			if event.type=="grab":lens.catch_action(world,event)
		lens.automatic(world,tick*Battle.STEP)
		lens.update(Battle.STEP,flat,false,1)
		if tick==196:from=lens.at
		if tick==201:
			print("196-201 displacement ",from.distance_to(lens.at))
			check(from.distance_to(lens.at)<1.,"hold landing")
		if tick>196:
			peak=maxf(peak,last.distance_to(lens.at))
			wide=maxf(wide,lens.zoom)
		last=lens.at
	print("peak per tick ",peak," widest ",wide," final ",last)
	check(peak<1.2 and wide>12. and last.x< -4.,"smooth wide crossing to left flank")
	lens.unhook()
	check(lens.handoff_start<0.,"release")
	lens.at=Vector3(18.,1.,0.)
	lens.automatic(world,11.31)
	check(lens.handoff_start>=0. and lens.at.distance_to(lens.aim)<.01,"ordinary cross-field shot")
	lens.reset(false)
	check(lens.handoff_start<0.,"reset clears crossing")
	var first:=Battle.Unit.new()
	var second:=Battle.Unit.new()
	first.kind=7
	second.kind=14
	first.hp=100.
	second.hp=100.
	first.team=0
	second.team=1
	first.target=1
	second.pos=Vector2(2.,0.)
	check(Army._opponent(0,[first,second])==1,"protect opposing heavy")
	second.pos=Vector2(8.,0.)
	check(Army._opponent(0,[first,second])==-1,"ignore distant opponent")
	var mix:=Score.new()
	root.add_child(mix)
	lens.at=Vector3.ZERO
	for gap in [18.,1.]:
		mix.field({"type":"slash","actor":1,"victim":2,"value":1.,"pos":Vector2(gap,0.)},lens,1000,2)
	check(mix.contacts.slash.pos.x==1. and mix.contacts.slash.power>.9,"foreground slash priority")
	mix.flush_hits(lens)
	check(mix.slash_space>.4 and mix.played.slash==1,"short crowd duck")
	mix._process(.2)
	check(mix.slash_space==0.,"crowd recovery")
	for voice in mix.get_children():
		voice.stop()
	mix.queue_free()
	await create_timer(.35).timeout
	print("presentation errors ",errors)
	quit(1 if errors else 0)

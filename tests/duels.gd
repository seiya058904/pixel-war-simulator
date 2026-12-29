extends SceneTree
## Supplemental study. Same game scene, legal deployments and clock as release.
## No actor edits after deployment. Run headless to get event times only.
const S=preload("res://game/scenarios.gd")
const B=preload("res://sim/battle.gd")
# Island, red, blue, depth from center, rules, blue stance, slow cue, release, exit.
const BOUTS=[
	[0,14,0,4.2,0,0,45,96,127],
	[1,3,1,5.4,0,1,53,89,118],
	[3,10,7,5.4,0,0,25,98,112],
	[2,7,0,4.5,2,0,51,88,119],
	[4,13,9,5.5,0,0,31,68,108]
]
const SEED=73
var g
func _initialize():
	if DisplayServer.get_name()=="headless":
		for q in BOUTS:
			var b=B.new()
			b.setup(formation(q),q[0],SEED,q[4])
			print("STUDY ",q)
			while b.winner<0 and b.tick<150:
				b.step()
				for e in b.events:
					print(b.tick," ",e.type," at ",e.pos," units ",b.units[0].pos," and ",b.units[1].pos)
		quit()
	elif "--review" in OS.get_cmdline_user_args():
		call_deferred("shoot")
	else:quit(2)
func formation(q:Array)->Array:
	var lane:=4. if q[0]==1 else 0.
	return [S.entry(0,q[1],Vector2(-q[3],lane)),S.entry(1,q[2],Vector2(q[3],lane),q[5])]
func shoot():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.qa=true
	g.lens.freeze_controls=true
	for q in BOUTS:
		print("BOUT ",q," frame ",Engine.get_process_frames())
		g.preset(-1)
		g.switch_map(q[0])
		g.rng_seed=SEED
		g.rules=q[4]
		for e in formation(q):
			if not g.valid_point(Vector2(e.x,e.z),e.kind,e.team):
				print("FAIL invalid deployment")
				quit(3)
				return
			g.roster.append(e)
		g.refresh()
		g.start_war()
		g.director=false
		g.cinema=true
		g.lens.yaw=-.16
		g.lens.tilt=.205
		g.lens.distance=1.83*q[3]
		g.lens.aim=Vector3(0.,1.,4. if q[0]==1 else 0.)
		g.lens.snap()
		var stamp:=-1
		var limit:=0
		while g.mode=="war" and g.sim.tick<q[8] and g.linger<.86 and limit<460:
			var t:int=g.sim.tick
			limit+=1
			if t!=stamp:
				for e in g.sim.events:print(Engine.get_process_frames()," tick ",t," ",e.type)
				stamp=t
			g.speed=0 if t>=q[6] and t<q[7] else 2
			var a=g.sim.units[0]
			var b=g.sim.units[1]
			var mid:Vector2=(a.pos+b.pos)*.5
			g.lens.aim=Vector3(mid.x,1.,mid.y)
			g.lens.distance=clampf(3.42+a.pos.distance_to(b.pos)*.68+maxf(a.lift,b.lift)*.59,5.,12.)
			g.lens.yaw=lerpf(-.24,.19,float(t)/q[8])+(.17 if q[0]==1 else 0.)
			await process_frame
	print("STUDIES_DONE ",Engine.get_process_frames())
	g.shutdown()

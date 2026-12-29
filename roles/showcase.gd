# Standalone off-screen figurine showcase and animation check.
extends SceneTree

const Army = preload("res://roles/army.gd")
const Battle = preload("res://sim/battle.gd")
const Island = preload("res://lands/island.gd")
var world := Node3D.new()
var cam := Camera3D.new()
var army := Army.new()
var actors := []

func _initialize() -> void:
	call_deferred("shoot")

func soldier(kind: int, team: int, x: float, z: float, yaw: float) -> void:
	var u:=Battle.Unit.new()
	u.kind=kind
	u.team=team
	u.pos=Vector2(x,z)
	u.dir=Vector2(sin(yaw),-cos(yaw))
	u.uid=actors.size()
	u.hp=1.
	u.swing=.7
	actors.append(u)

func shoot() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/v4/roles"))
	if "--review" in args:
		var passed:=await review_staging()
		quit(0 if passed else 1)
		return
	root.add_child(world)
	world.add_child(army)
	var light := DirectionalLight3D.new()
	world.add_child(light)
	light.light_energy = 1.77
	light.light_color = Color("ffeddb")
	light.rotation_degrees = Vector3(-47, 143, 0)
	light.shadow_enabled = true
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bacce9")
	env.ambient_light_energy = .47
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .87
	env.tonemap_white = 4.
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("eadbc7")
	env.ssao_enabled = true
	env.ssao_radius = .21
	env.ssao_intensity = 2.1
	sky.environment = env
	world.add_child(sky)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200.,200.)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b8a68c")
	plane.material = mat
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.28
	cam.position = Vector3(0,2.3,-7.7)
	cam.look_at(Vector3(0,.814,0))
	if args.size()>0 and args[0]=="poses":
		if state_checks() and grip_checks() and support_checks():
			quit(0)
		else:
			quit(1)
		return
	if args.size()>0 and args[0]=="veil":
		var passed:=await veil_test()
		quit(0 if passed else 1)
		return
	if args.size() > 0 and args[0] == "motion":
		await contact_test()
		quit()
		return
	if args.size() > 0 and args[0] == "march":
		await uphill_test(floor_mesh)
		quit()
		return
	if args.size() > 0 and args[0] == "bench":
		await field_test(args)
		quit()
		return
	var kind := 0 if args.is_empty() else args[0].to_int()
	if kind == -5:
		cam.size = 7.42
		cam.position = Vector3(.0,4.39,-11.5)
		cam.look_at(Vector3(.0,1.44,.0))
		for j in 8:
			soldier(7, j/4, (1.54-(j%4))*3.12, 5.75 if j<4 else -5.26, -.49)
			if (j%4)==1 or (j%4)==3: actors[j].hit=1.
			if (j%4)>=2: actors[j].frost=1.
	elif kind < -2:
		cam.size = 5.73
		cam.position = Vector3(0,4.24,-11.5)
		cam.look_at(Vector3(0,.944,0.))
		for j in 8:
			var row_offset := 8 if kind == -4 else 0
			soldier(j+row_offset, j%2, (1.50-(j%4))*2.61, 4.45 if j<4 else -4., -1.46)
	elif kind < 0:
		cam.size = 6.09
		cam.position = Vector3(.0,5.04,-10.5)
		cam.look_at(Vector3(.0,1.03,.0))
		for j in 8:
			soldier(j + (8 if kind==-2 else 0), j%2, (1.55-(j%4))*2.54, 4.10 if j<4 else -4.02, -.49 if j in [0,1,3,4,5] else .45)
	else:
		if kind in [1,3,4,6,7,8,9,10,11,12,14,15]:
			cam.size = 2.76 if kind not in [7,14] else 3.69
			cam.look_at(Vector3(.0,cam.size*.42,.0))
		soldier(kind,0,cam.size*.43,0.,-.39)
		soldier(kind,1,-cam.size*.43,0.,.63)
	var stage := args[1] if args.size()>1 else ""
	for who in actors:
		if stage=="load":
			who.action=.693
		elif stage=="impact":
			who.action=.514
		elif stage=="guard":
			who.guard=1.
			who.hit=.53
		elif stage=="run":
			who.vel=who.dir*2.42
		elif stage=="fallen":
			who.hit=1.0
			who.hp=0.0
			who.dead_time=.44
		elif stage=="far":
			army.detail_range=.0
	army.sync(actors,.0,func(_x,_z): return 0.)
	army.sync(actors,.13,func(_x,_z): return 0.)
	for i in Army.shapes:
		print(i, "  ", Army.shapes[i].get_surface_count(), " surfaces / ", Army.shapes[i].surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, " triangles")
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("res://qa/v4/roles/role_%s%s.png" % [kind,stage])
	quit()

# Two deliberately crowded foregrounds. Toggle the sightline on exactly
# the same paused tick with the same sun, depth and actor transforms.
func veil_test()->bool:
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.fov=35.
	cam.position=Vector3(.0,1.72,-5.6)
	cam.look_at(Vector3(.0,.926,.0))
	var flat:=func(_x,_z):return .0
	var sheet:=Image.create(root.size.x*2,root.size.y*2,false,Image.FORMAT_RGB8)
	for row in 2:
		actors=[]
		soldier(0 if row==0 else 14,0,-.753,.0,PI*.5)
		soldier(9,1,.753,.0,-PI*.5)
		actors[0].target=1
		actors[0].action=.62
		actors[1].target=0
		actors[1].guard=.82
		actors[1].hit=.78
		actors[1].impact_dir=Vector2.RIGHT
		if row==0:
			soldier(7,1,-.601,-1.411,PI*.39)
		else:
			soldier(9,1,-1.131,-1.337,PI*.29)
			soldier(9,1,.957,-1.417,-PI*.33)
			soldier(0,0,.011,-2.5,PI*.73)
		var baseline:Image
		for col in 2:
			army.focus_uid=0 if col else -1
			army.focus_partner=1 if col else -1
			army.sync(actors,1.,flat)
			for i in 4:await process_frame
			await RenderingServer.frame_post_draw
			var shot:=root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,root.size),Vector2i(root.size.x*col,root.size.y*row))
			if col==0:
				baseline=shot
			else:
				var differences:=0
				for y in range(root.size.y/4,root.size.y*3/4,2):
					for x in range(root.size.x/4,root.size.x*3/4,2):
						var c:=shot.get_pixel(x,y)-baseline.get_pixel(x,y)
						if absf(c.r)+absf(c.g)+absf(c.b)>.15:differences+=1
				print("row ",row," centre half every 2px, absolute RGB sum over .15: ",differences)
				if differences<100:
					printerr("FAIL missing foreground peel")
					return false
	var error:=sheet.save_png("res://qa/v4/roles/veil.png")
	print("Two frozen poses, no focus / paired focus. Save ",error)
	return error==OK

# Measures only rendering and character state transfer. Keep separate from
# full-match testing: no pathfinding, combat, HUD, music or island rendering.
func field_test(args: PackedStringArray) -> void:
	var total := args[1].to_int()
	var cols := ceili(sqrt(total*1.59))
	cam.position = Vector3(.0,51.,-46.)
	cam.look_at(Vector3.ZERO)
	cam.size = 1.14*cols
	for i in total:
		var side := (i%cols)*2/cols
		soldier(i%16,side,(i%cols-.5*cols)*1.79,(i/cols-.31*cols)*1.85, .58 if side == 0 else -.58)
		actors[i].vel = actors[i].dir*2.43
		actors[i].shove = Vector2.ZERO
		actors[i].rise = .0
		actors[i].swing = .7
	var terrain := func(_x,_z): return 0.
	var first := Time.get_ticks_usec()
	army.sync(actors,.0,terrain)
	var warm := Time.get_ticks_usec()-first
	var tris := 0
	for slot in army.groups:
		var batch: MultiMesh = army.groups[slot]
		tris += batch.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3*batch.visible_instance_count
	print("Forward+ ", root.size, " actors=",total, " meshes=",army.groups.size(), " triangles=",tris, " unprimed sync us=",warm)
	var costs := PackedFloat64Array()
	var periods := PackedFloat64Array()
	var prev := Time.get_ticks_usec()
	for i in 185:
		for u in actors:
			u.action = maxf(.0,1.-fposmod(i*.013+u.uid*.231,1.7))
		var start := Time.get_ticks_usec()
		army.sync(actors,i*.013,terrain,.015)
		var cost := Time.get_ticks_usec()-start
		await process_frame
		await RenderingServer.frame_post_draw
		var end := Time.get_ticks_usec()
		if i >= 35:
			costs.append(cost*.001)
			periods.append((end-prev)*.001)
		prev = end
	periods.sort()
	costs.sort()
	root.get_texture().get_image().save_png("res://qa/v4/roles/bench%s.png" % total)
	print("Submitted primitives: ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("150 samples. Period median %.3f ms p95 %.3f ms. CPU sync median %.3f ms p95 %.3f ms." % [periods[75],periods[142],costs[75],costs[142]])
	for u in actors:
		u.hp = 0.
		u.dead_time = 2.5
	army.sync(actors,3.,terrain)
	for batch in army.groups.values():
		assert(batch.visible_instance_count == 0)
	print("PASS: exhausted death timers leave no visible instances.")

# Uses the actual title and compendium entry points and the game's isolated
# review data prefix. No scene, lighting or framing is replaced here.
func review_staging() -> bool:
	cam.free()
	army.free()
	world.free()
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	if not game.has_method("show_figures"):
		printerr("FAIL main scene did not load")
		return false
	for kind in range(-1,16):
		if kind == 0:
			game.action("book")
		if kind >= 0:
			game.pick_kind = kind
			game.side = kind%2
			game.show_figures()
		for i in 12:
			await RenderingServer.frame_post_draw
		var saved:=root.get_texture().get_image().save_png("res://qa/v4/roles/live_%s.png" % kind)
		if saved!=OK or (kind>=0 and (game.mode!="book" or game.stage[0].kind!=kind)):
			printerr("FAIL compendium entry ",kind," save=",saved)
			return false
	for channel in game.score.get_children():
		if channel is AudioStreamPlayer or channel is AudioStreamPlayer3D:
			channel.stop()
	game.queue_free()
	# A fixed-FPS capture can advance 12 frames in a few milliseconds.
	# Give the independent audio mixer real time to drain its stop queue.
	for frame in 24:
		OS.delay_msec(9)
		await process_frame
	print("PASS staged title and 16 compendium entries")
	return true

# A clearly visible matte ramp makes it easy to inspect the support feet.
# The analytic six-island sweep below runs separately on actual terrain.
func uphill_test(floor_mesh: MeshInstance3D) -> void:
	var ramp := .146
	floor_mesh.rotation.z=atan(ramp)
	var terrain:=func(x,_z): return x*ramp
	var sheet:=Image.create(root.size.x*3,root.size.y*4,false,Image.FORMAT_RGB8)
	var b:=Battle.new()
	for row in 4:
		var kind:int=[0,14,8,3][row]
		cam.size=2.90 if kind in [3,14] else 2.25
		b.setup([{"kind":kind,"team":row%2,"x":-2.,"z":.0}],0,726)
		var actor:=b.units[0]
		actor.vel=actor.dir*2.26
		var index:=0
		for frame in 38:
			actor.pos+=actor.vel/60.
			var x:=actor.pos.x
			var y:=x*ramp
			cam.position=Vector3(x+2.87,y+2.18,-8.6)
			cam.look_at(Vector3(x,y+cam.size*.413,.0))
			army.sync(b.units,frame/60.,terrain)
			if frame not in [13,20,27]:
				continue
			await process_frame
			await RenderingServer.frame_post_draw
			var shot:=root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,root.size),Vector2i(index*root.size.x,row*root.size.y))
			index+=1
	var saved:=sheet.save_png("res://qa/v4/roles/march.png")
	print("Ramp y=.146x; speed=2.26 m/s; frames=13,20,27 at 60Hz; roles=0,14,8,3; save=",saved)


# Run the actual two-party simulation in a controlled studio set, no VFX.
# Record every contact in the log and sample its surrounding time window.
func contact_test() -> void:
	var battle = load("res://sim/battle.gd").new()
	for case in [
		["whale",7,8,2.91,0,0,19,4,5.2],
		["bear",14,0,3.34,0,0,34,4,5.15],
		["clinch",14,0,3.34,0,0,43,1,3.73],
		["brace",14,7,.85,0,1,5,2,3.34],
		["recover",14,0,3.34,0,0,76,2,3.24],
		["fall",14,0,3.34,0,0,74,2,4.36],
		["lance",3,1,5.22,0,1,43,3,4.1],
		["guard",0,9,3.61,0,0,39,2,3.04],
		["shot",15,9,5.51,0,1,5,3,3.4],
		["rat",13,11,3.,0,1,29,3,5.06],
	]:
		cam.size=case[8]
		var probe := [
			{"team":0,"kind":case[1],"x":-case[3],"z":.0,"stance":0},
			{"team":1,"kind":case[2],"x":case[3],"z":.0,"stance":case[5]}
		]
		battle.setup(probe,0,73,case[4])
		if case[0]=="brace":
			battle.units[0].cooldown=0.
			battle.units[1].cooldown=3.
		if case[0]=="fall":
			battle.units[1].hp=17.
		var t: int = case[6]
		var sheet := Image.create(root.size.x*3,root.size.y*4,false,Image.FORMAT_RGB8)
		var frames := 0
		var anchor := .0
		for i in range(t+case[7]*11+1):
			if battle.winner<0:
				battle.step()
				for evt in battle.events:
					print(case[0]," ",i," ",evt)
			else:
				battle.settle(1./30.)
			if i<t: continue
			var x: float = .5*(battle.units[0].pos.x+battle.units[1].pos.x)
			if case[0]=="shot":
				x=battle.units[0].pos.x if i<=20 else battle.units[1].pos.x
			if case[0] in ["recover","fall"]:
				x=battle.units[1].pos.x
			anchor = x if i==t or case[0]=="shot" else lerpf(anchor,x,.39)
			cam.position=Vector3(anchor,3.21,-11.091)
			if case[0]=="clinch":
				cam.position=Vector3(anchor+4.,3.41,8.2)
			if case[0] in ["recover","fall"]:
				cam.position=Vector3(anchor+2.9,2.96,-8.5)
			cam.look_at(Vector3(anchor,cam.size*.4,0.))
			army.sync(battle.units,i/30.,func(_x,_z): return .0)
			if (i-t)%case[7]==0:
				await process_frame
				await RenderingServer.frame_post_draw
				var shot:=root.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,root.size),Vector2i(frames%3*root.size.x,frames/3*root.size.y))
				frames+=1
		var err:=sheet.save_png("res://qa/v4/roles/contact_"+case[0]+".png")
		print(case[0]," frames=",frames," save=",err)
		assert(err==OK and frames==12)



func state_checks() -> bool:
	var b = load("res://sim/battle.gd").new()
	var roster := [{"team":0,"kind":0,"x":-.8,"z":.0},{"team":1,"kind":14,"x":.8,"z":.0}]
	var flat := func(_x,_z): return .0
	b.setup(roster,0,7412)
	var a= b.units[0]
	a.vel=Vector2.RIGHT*3.
	a.hit=.88
	a.lift=.71
	a.rise=2.
	a.tumble=.123
	a.spin_rate=1.22
	a.impact_dir=Vector2.RIGHT
	a.action=.67
	a.guard=.81
	a.land=.19
	a.frost=.41
	a.rally=.72
	army.sync(b.units,1.,flat,.013)
	var first:MultiMesh=army.groups[0]
	var pose:=first.get_instance_transform(0)
	var cue:=first.get_instance_custom_data(0)
	var prev:=army.states.duplicate()
	for i in 30:
		army.sync(b.units,1.,flat,.013)
	if first.get_instance_transform(0)!=pose or first.get_instance_custom_data(0)!=cue or army.states!=prev:
		printerr("FAIL paused frame changed")
		return false
	print("PASS identical paused transform and channels after 30 syncs")
	if not pose.is_finite() or not is_equal_approx(a.action,.67) or not is_equal_approx(a.tumble,.123) or a.pos!=Vector2(-.8,0.):
		printerr("FAIL render changed gameplay")
		return false
	print("PASS rendering did not change action, tumble or position")
	if int(cue.a)>>15 != 3:
		printerr("FAIL cue packing ",cue)
		return false
	print("PASS status envelope decoded ",cue)
	a.dir=Vector2.UP
	a.vel=Vector2.ZERO
	a.lift=0.
	a.hit=0.
	a.tumble=0.
	a.land=0.
	army.sync(b.units,1.033,flat)
	army.sync(b.units,.03,flat)
	if not first.get_instance_transform(0).basis.is_equal_approx(Basis.IDENTITY) or army.states[0].z!=.0:
		printerr("FAIL rewind did not clear old orientation and speed")
		return false
	print("PASS rewind cleared pose")
	a.dir=Vector2.DOWN
	army.sync(b.units,30.,flat)
	if not first.get_instance_transform(0).basis.is_equal_approx(Basis(Vector3.UP,PI)):
		printerr("FAIL large forward seek retains a stale heading")
		return false
	print("PASS large forward seek snapped yaw")
	b.setup(roster.slice(0,1),0,1234)
	army.sync(b.units,30.012,flat)
	if not first.get_instance_transform(0).basis.is_equal_approx(Basis(Vector3.UP,-PI*.5)) or army.groups[14].visible_instance_count!=0:
		printerr("FAIL changing the roster kept stale geometry")
		return false
	print("PASS new subjects can reuse UIDs and discard old batches")
	army.states.clear()
	b.units[0].uid=1099
	army.sync(b.units,30.025,flat)
	if army.states.size()!=1100:
		printerr("FAIL sparse unit ID")
		return false
	print("PASS sparse UID 1099 after explicit clear")
	for i in 16:
		roster[0].kind=i
		b.setup(roster.slice(0,1),0,2493)
		for distance in [21.,.0,21.]:
			army.detail_range=distance
			army.sync(b.units,30.10+i*.03,flat)
			var visible:=0
			for batch in army.groups.values():visible+=batch.visible_instance_count
			if visible!=1:
				printerr("FAIL stale level of detail ",i)
				return false
	if army.groups.size()!=32:
		printerr("FAIL expected all 32 meshes")
		return false
	print("PASS 16 near/far/near swaps with exactly one visible actor each time")
	army.sync([],31.,flat)
	for batch in army.groups.values():
		if batch.visible_instance_count!=0:
			printerr("FAIL empty stage")
			return false
	print("PASS empty stage")
	return true

# Compare the packed target actually sent to the vertex shader to the chest
# pivot of the independently submitted captive. This checks the input to
# the sleeve solver, not triangle-level collision between two costumes.
func grip_checks() -> bool:
	var b := Battle.new()
	var count := 0
	var max_error := .0
	var throws := 0
	for island in 6:
		var terrain := func(x,z): return Island.height_at(island,x,z)
		for kind in 16:
			var axis := Vector2.RIGHT.rotated(.71*island+.31*kind)*.835
			b.setup([{"kind":14,"team":0,"x":-axis.x,"z":-axis.y,"stance":1},
					{"kind":kind,"team":1,"x":axis.x,"z":axis.y,"stance":1}],island,7319)
			b.units[0].cooldown=.0
			b.units[1].cooldown=3.
			for frame in 23:
				b.step()
				var bear := b.units[0]
				var target := b.units[1]
				for event in b.events:
					if event.type=="throw":
						throws+=1
				if bear.grip<0:
					continue
				for step in [.0,.00833333,.01666667,.025,.0332]:
					army.sync(b.units,b.time,terrain,step)
					var catcher:MultiMesh=army.groups[14]
					var guest:MultiMesh=army.groups[kind]
					var index:=1 if kind==14 else 0
					var channels:=catcher.get_instance_custom_data(0)
					var bits:=int(-channels.r-1.)
					if bits<0 or (int(guest.get_instance_custom_data(index).a)>>23)!=1:
						printerr("FAIL missing paired pose ",island," ",kind," ",frame)
						return false
					var centre:=Vector3(((bits&63)-32)*.016,((bits>>6)&255)*.01,(((bits>>14)&255)-185)*.01)
					var midpoint:=catcher.get_instance_transform(0)*centre
					var pivot:=guest.get_instance_transform(index)*(Vector3.UP*(.876 if kind==3 else .715))
					var difference:=midpoint.distance_to(pivot)
					max_error=maxf(max_error,difference)
					count+=1
					if difference>.016 or not midpoint.is_finite() or target.held_by!=0:
						printerr("FAIL grip ",island," ",kind," ",frame," ",step," delta=",difference," m ",centre)
						return false
	print("Grip pairs=",throws," subframe samples=",count," max midpoint/pivot distance=",max_error," m")
	if throws!=90 or count<3600:
		printerr("FAIL expected 15 liftable opponents on each of six islands")
		return false
	print("PASS 15 recipients on all islands and six resisted throws")
	return true

func support_checks() -> bool:
	var b:=Battle.new()
	var boots:=0
	var hooves:=0
	var max_boot:=.0
	var max_hoof:=.0
	var max_slide:=.0
	var y_gap:=.0
	for island in 6:
		var terrain := func(x,z): return Island.height_at(island,x,z)
		for kind in 16:
			b.setup([{"kind":kind,"team":0,"x":-1.78,"z":3.32}],island,8048)
			var u:=b.units[0]
			u.dir=Vector2.RIGHT.rotated(.49*island+.13*kind)
			u.vel=u.dir*2.11
			var previous:=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
			var planted:=[false,false,false,false]
			for frame in 60:
				u.pos+=u.vel/60.
				army.sync(b.units,frame/60.,terrain)
				if frame<12:
					continue
				var batch:MultiMesh=army.groups[kind]
				var model:=batch.get_instance_transform(0)
				var cues:=batch.get_instance_custom_data(0)
				var detail:=int(batch.get_instance_color(0).r)
				var shift_xz:=Vector3(((detail>>1)&127)-64,0,((detail>>8)&127)-64)/256.
				var code:=int(-cues.g-1.)
				if code<0:
					printerr("FAIL absent ground probes ",island," ",kind)
					return false
				var first_height:=.0
				for leg in (4 if kind==3 else 2):
					var fixed:=fposmod(cues.r/PI+(1. if leg==1 or leg==2 else .0),2.)<1.
					var local:=Army._sole(kind,leg,cues.r,1.,.0,.0)
					var point:=model*(local+shift_xz if fixed else local)
					var shift:=float(((code>>((3-leg)*5))&31)-16)*.009 if kind==3 else float(((code>>((1-leg)*8))&255)-128)*.0015
					point.y+=shift*model.basis.y.y
					var error:=absf(point.y-terrain.call(point.x,point.z))
					if leg==0:first_height=shift
					else:y_gap=maxf(y_gap,absf(shift-first_height))
					if kind==3:
						max_hoof=maxf(max_hoof,error)
						hooves+=1
					else:
						max_boot=maxf(max_boot,error)
						boots+=1
					var now:=Vector2(point.x,point.z)
					if fixed and planted[leg]:
						max_slide=maxf(max_slide,now.distance_to(previous[leg]))
					previous[leg]=now
					planted[leg]=fixed
	print("Support samples boots=",boots," hooves=",hooves," max terrain error m=",max_boot," / ",max_hoof," max local support gap=",y_gap," max 60Hz planted drift m=",max_slide)
	if max_boot>.0013 or max_hoof>.005 or max_slide>.0001 or y_gap<.03:
		printerr("FAIL support offset packing or stride")
		return false
	print("PASS 16 formations on all six terrain functions at steady 2.11 m/s")
	return true




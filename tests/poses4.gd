extends SceneTree

# CPU transfer check. The headless renderer intentionally does not read
# instance buffers back. Use roles/showcase.gd -- poses on a real GPU too.
const Army=preload("res://roles/army.gd")
const Battle=preload("res://sim/battle.gd")
const Island=preload("res://lands/island.gd")
const Figure=preload("res://roles/figurine.gd")
const Shade=preload("res://roles/shade.gd")
var army:=Army.new()
var eye:=Camera3D.new()
var troops:Array[Battle.Unit]=[]
var faults:=0

func check(ok:bool,reason:String)->void:
	if not ok:
		faults+=1
		if faults<5:printerr("FAIL ",reason)

func _initialize()->void:
	call_deferred("run_checks")

func run_checks()->void:
	root.add_child(army)
	root.add_child(eye)
	eye.current=true
	eye.position=Vector3(0,27,30)
	eye.look_at(Vector3.ZERO)
	for i in 1000:
		var u:=Battle.Unit.new()
		u.uid=i
		u.kind=i%16
		u.team=i%40/20
		u.pos=Vector2(i%40-19.5,i/40-12.5)
		u.hp=1.
		u.dir=Vector2.RIGHT if u.team==0 else Vector2.LEFT
		u.vel=u.dir*2.34
		u.swing=Battle.SWING[u.kind]
		troops.append(u)
	var far_vertices:=0
	var far_faces:=0
	var detail_faces:=0
	var caster_faces:=0
	for i in 16:
		var f:=Figure.new()
		f.make(i,false)
		far_faces+=f.indices.size()/3
		far_vertices+=f.points.size()
		var shadow:=Shade.new()
		shadow.make(i)
		caster_faces+=shadow.indices.size()/3
		check(shadow.indices.size()<f.indices.size()/3,"caster unexpectedly large")
		check(shadow.codes.size()==shadow.points.size() and shadow.weights.size()==shadow.points.size(),"caster channels")
		f=Figure.new()
		f.make(i,true)
		detail_faces+=f.indices.size()/3
	print("16 figures, visible geometry. Near tris ",detail_faces,". Far tris ",far_faces,". Far vertices ",far_vertices,". Caster tris ",caster_faces)
	bits_test()
	anchor_test()
	transition_test()
	for fixed in [false,true]:
		benchmark(fixed)
	print("POSES4 errors=",faults)
	quit(int(faults>0))

func bits_test()->void:
	var worst:=.0
	var worst_phase:=.0
	var worst_height:=.0
	for i in range(4096):
		var side:=i%2
		var short_charge:=i%4>=2
		var v:=Vector2(cos(float(i)),sin(i*.33))*20.99
		var spin:=sin(i*.11)*21.99
		var rise:=cos(i*.444)*15.
		var word:=Color(Army._motion(side,v,short_charge),0,0,Army._cadence(fposmod(i*.618,1.),spin,rise))
		var speed:=int(-word.r-1.)
		var pulse:=int(word.a)
		check((speed>>22)&1==side and ((speed>>23)>0)==short_charge,"motion bits")
		var decoded:=Vector2((speed&2047)-1024,((speed>>11)&2047)-1024)/48.
		worst=maxf(worst,v.distance_to(decoded)*Battle.STEP)
		worst_phase=maxf(worst_phase,absf((float(pulse&255)-128.)*.2-spin)*Battle.STEP)
		worst_height=maxf(worst_height,absf((float((pulse>>8)&255)-128.)*.125-rise)*Battle.STEP)
		var u:=troops[i%1000]
		u.action=float(i%100)/100.
		u.attacks=i%3
		var offset:=Vector2((i%107)-53,((i*19)%107)-53)/256.
		var tag:=int(Color(Army._near_signal(u,troops,offset),0,0).r)
		var actual:=Vector2(((tag>>1)&127)-64,((tag>>8)&127)-64)/256.
		check(actual==offset and (tag&1)==u.team,"near contact packing")
		check((tag>>23)==((u.attacks+int(u.action>.55))&1),"strike parity")
	print("4096 float32 records. One tick abs max error in XZ m ",worst," rise m ",worst_height," phase rad ",worst_phase)
	check(worst<.0005 and worst_phase<.0034 and worst_height<.0021,"velocity precision")
	var defender:=troops[0]
	var striker:=troops[1]
	defender.target=1
	striker.target=0
	striker.team=1
	striker.action=.62
	check((int(Army._near_signal(defender,troops,Vector2.ZERO))>>19)&15>=14,"anticipate attack")
	striker.target=-1
	check((int(Army._near_signal(defender,troops,Vector2.ZERO))>>19)&15==0,"attack on another actor")
	defender.target=-1
	striker.team=0

func anchor_test()->void:
	var count:=0
	var steady:=.0
	var adjusted:=.0
	var peak:=.0
	army.footprints.resize(16)
	for kind in 16:
		var previous:=Vector3.ZERO
		var tracked:=Vector3.ZERO
		var last_leg:=-1
		var planted:=false
		var scale:float=Army.SIZES[kind]
		var step:float=.864 if kind==3 else .632
		var pos:=Vector3.ZERO
		for frame in 360:
			var at:=frame/60.
			var angle:=.42*sin(3.1*at)
			var axis:=Basis(Vector3.UP,angle)
			var model:=Transform3D(axis.scaled(Vector3.ONE*scale),pos)
			var phase:=fposmod(2.11*at*PI/(scale*step),TAU)
			var leg:=int(phase>=PI)
			var sole:=Army._sole(kind,leg,phase,1.,.0,.0)
			var foot:=model*sole
			var correction:=army._plant(kind,kind,model,phase,1.,.0,.0)
			var firm:=model*(sole+Vector3(correction.x,0.,correction.y))
			var load:=fposmod(phase/PI,1.)
			var active:=load>.19 and load<.78
			peak=maxf(peak,correction.length())
			if active and planted and leg==last_leg:
				steady+=previous.distance_to(foot)
				adjusted+=tracked.distance_to(firm)
				count+=1
			previous=foot
			tracked=firm
			last_leg=leg
			planted=active
			pos+=axis*Vector3(.29,0.,-2.11)/60.
	print("Turn and lateral motion. Loaded intervals ",count," at 60Hz. Mean probe drift in m raw ",steady/count," locked ",adjusted/count," max applied XZ correction ",peak)
	check(count>2700 and adjusted<steady*.6 and peak<.216,"plant drift")

func transition_test()->void:
	var flat:=func(_x,_z):return .0
	army.sync(troops,.20,flat,.01,true)
	var first:=army.states.duplicate()
	army.sync(troops,.20,flat,.03,true)
	check(army.states==first and army.cached_tick==.20,"duplicate tick")
	check(army.shade_groups.size()==16 and army.compact_shadows,"far casters")
	army.cast_shadows=false
	army.sync(troops,.20,flat,.03,true)
	check(not army.compact_shadows,"quality change invalidation")
	army.cast_shadows=true
	eye.position=Vector3(0,2,5)
	eye.look_at(Vector3.ZERO)
	army.sync(troops,.20,flat,.03,true)
	check(army.cached_tick<.0 and army.groups.size()==32,"same-tick zoom")
	army.sync(troops,.20,flat,.03,true)
	army.sync(troops,.13,flat,.02,true)
	army.sync([],.0,flat)
	eye.position=Vector3(0,27,30)
	eye.look_at(Vector3.ZERO)
	army.sync(troops,.20,flat,.03,true)
	check(army.states==first,"cached tick after reset")
	print("Cache checks for repeated substep, caster toggle, same-tick close camera, rewind, empty and re-entry")

func benchmark(fixed:bool)->void:
	var terrain:=func(x,z):return Island.height_at(0,x,z)
	var full:=PackedInt64Array()
	var partial:=PackedInt64Array()
	var total:=0
	for i in 252:
		var tick:=i/6
		if i%6==0:
			for u in troops:
				u.pos+=u.vel/30.
				u.action=maxf(0.,1.-fposmod(float(tick)/30.+u.uid*.131,1.63))
		var t:=Time.get_ticks_usec()
		army.sync(troops,tick/30.,terrain,(i%6)/180.,fixed)
		var cost:=Time.get_ticks_usec()-t
		if i<12:continue
		total+=cost
		if i%6==0:full.append(cost)
		else:partial.append(cost)
	full.sort()
	partial.sort()
	print("1000 units, 240 calls at 180Hz, fixed=",fixed," median full/sub/us ",full[20],"/",partial[100]," overall mean/us ",total/240.," p95 full/sub ",full[38],"/",partial[190]," groups ",army.groups.size())

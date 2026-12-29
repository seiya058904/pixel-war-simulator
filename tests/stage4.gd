extends SceneTree
# Local CPU timings are for the effect builder, not graphics performance.
# Optionally unpack the older source to compare both on identical events.
const Isle=preload("res://lands/island.gd")
const Ground=preload("res://lands/field.gd")
const Battle=preload("res://sim/battle.gd")
const Cases=preload("res://game/scenarios.gd")
const Fx=preload("res://game/particles.gd")
const LEGACY="res://qa/v3/source_check/像素战争模拟器-3.0.0-源码与验收资料/game/particles.gd"
var camera:=Camera3D.new()
var total:=0
var failures:=0
var compare:=false

class Trace extends Fx:
	var triangles:=0
	var farthest:=.0
	var valid:=true
	func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color)->void:
		triangles+=1
		for q:Vector3 in [a,b,c]:
			if not q.is_finite() or absf(q.y)>15.:valid=false
			farthest=maxf(farthest,Vector2(q.x,q.z).length())
		if not is_finite(tint.r+tint.g+tint.b+tint.a):valid=false
		super.tri(a,b,c,tint)

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,note:String)->void:
	total+=1
	if not ok:
		failures+=1
		print("FAIL ",note)

func run()->void:
	compare="compare" in OS.get_cmdline_user_args() and FileAccess.file_exists(LEGACY)
	root.add_child(camera)
	camera.current=true
	camera.fov=43.
	print("Engine ",Engine.get_version_info().string," ",DisplayServer.get_name()," ",OS.get_processor_name()," paired=",compare)
	boundaries()
	for i in 3:
		bench(3,215)
	bench(10,207)
	bench(9,179)
	check(total>1031,"bench and effects both ran")
	print("checks ",total," failures ",failures)
	quit(1 if failures else 0)

func boundaries()->void:
	var fx:=Trace.new()
	root.add_child(fx)
	var sim:=Battle.new()
	camera.position=Vector3(0.,9.,20.)
	camera.look_at(Vector3.UP)
	for k in 6:
		var island:=Isle.new()
		root.add_child(island)
		island.build(k)
		var light:DirectionalLight3D=island.get_node("Sun")
		check(light.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,"shadow cascades")
		island.set_tide(2.,6.4)
		check(island.glaze.get_shader_parameter("surge")==1.,"clamped tide")
		check(is_equal_approx(island.glaze.get_shader_parameter("focus_depth"),6.4),"close focus")
		island.set_tide(0.,42.)
		check(island.glaze.get_shader_parameter("focus_depth")==0.,"no cutout for aerial view")
		island.free()
		var ground:=func(x,z):return Isle.height_at(k,x,z)
		fx.prepare(ground,k)
		sim.setup(Cases.make(3),k,8363,0)
		for quality in [48,88,135]:
			fx.limit=quality
			for direction in [-1.,1.]:
				fx.clear()
				var pulse:={"team":0,"kind":-1,"type":"surge","pos":Vector2.ZERO,"from_pos":Vector2.ZERO,"value":direction}
				fx.add_event(pulse,.0)
				fx.farthest=.0
				fx.update_view(sim,.06,.06,camera,true,[],0,-1)
				var initial:=fx.farthest
				fx.farthest=.0
				fx.update_view(sim,.62,.62,camera,true,[],0,-1)
				check((fx.farthest-initial)*direction>2.6,"wave direction")
				check(fx.visible_fx.get("surge")==1,"pulse drawn")
				pulse.type="bell"
				fx.add_event(pulse,.62)
				pulse.type="repel"
				pulse.from_pos=Vector2(-1.,0.)
				pulse.value=8.
				fx.add_event(pulse,.62)
				pulse.type="crash"
				for n in 400:fx.add_event(pulse,.62)
				fx.update_view(sim,.62,.62,camera,true,[],0,-1)
				check(fx.visible_fx.has("repel") and fx.visible_fx.has("surge") and fx.visible_fx.has("bell"),"all three priorities")
				check(fx.bursts.size()==quality*2,"bounded queue")
				check(fx.visible_fx.get("crash",0)<=1,"stacked impacts")
				var n0:=fx.triangles
				fx.update_view(sim,.62,.62,camera,true,[],0,-1)
				check(fx.triangles==n0,"paused mesh reuse")
				fx.update_view(sim,2.6,2.6,camera,true,[],0,-1)
				check(fx.bursts.is_empty() and not fx.bell.visible,"expire")
				check(fx.valid,"all vertices and colors finite")
		print("island=",k," cumulative_triangles=",fx.triangles," checks=",total," failures=",failures)
	fx.free()

func bench(id:int,frames:int)->void:
	var k:int=Cases.MAP_IDS[id]
	var sim:=Battle.new()
	sim.setup(Cases.make(id),k,7412+317*id,0)
	var h:=func(x,z):return Isle.height_at(k,x,z)
	var current:=Fx.new()
	var nodes:=[current]
	var data:=[PackedInt32Array()]
	if compare:
		nodes.append(load(LEGACY).new())
		data.append(PackedInt32Array())
	for node in nodes:
		root.add_child(node)
		node.prepare(h,k)
	camera.position=Vector3(0.,9.,25.) if id==3 else Vector3(-1.7,4.,9.1)
	camera.look_at(Vector3(0.,1.2,0.))
	var peak:=0
	for f in frames:
		sim.step()
		var index:=f%nodes.size()
		for _n in nodes.size():
			var fx=nodes[index]
			var t0:=Time.get_ticks_usec()
			for event in sim.events:
				if event.type!="order":fx.add_event(event,sim.time)
			fx.update_view(sim,sim.time,sim.time,camera,true,[],0,-1)
			data[index].append(Time.get_ticks_usec()-t0)
			index=(index+1)%nodes.size()
		peak=maxi(peak,current._rendered)
		check(current.bursts.size()<=current.limit*2,"queue")
		if id==3 and f==111:print("tick112 ",current.visible_fx)
	for i in nodes.size():
		var d:PackedInt32Array=data[i]
		d.sort()
		var n:=d.size()
		var sum:=0
		for dt in d:sum+=dt
		print("case=",id," v4" if i==0 else " v3"," n=",n," fx_us mean=",sum/n," p50=",d[n/2]," p95=",d[int(.95*n)]," p99=",d[int(.99*n)]," max=",d[n-1])
		nodes[i].free()
	print("peak_visible_v4 ",peak)

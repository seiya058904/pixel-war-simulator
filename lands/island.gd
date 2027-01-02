## The six islands share a 48 × 28 deployment rectangle. All props are built
## from world-space facets in three batches, so scatter never adds draw calls.
extends Node3D

const F := preload("res://lands/facets.gd")
const WIND := preload("res://lands/wind.gdshader")
const SKY := preload("res://lands/canopy.gdshader")
const GLAZE := preload("res://lands/porcelain.gdshader")
const SEA := preload("res://lands/ocean.gdshader")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const WATER := -2.65
const Field := preload("res://lands/field.gd")
const Garden := preload("res://lands/gardens.gd")
const BLOCKS := Field.BLOCKS
const SOIL:Array[Color] = [Color("879c4b"), Color("bfdae7"), Color("896e72"),Color("568977"),Color("d4a577"),Color("697991")]
const SOD:Array[Color] = [Color("cfba52"), Color("f2f7fa"), Color("ca906b"),Color("a6ce79"),Color("f0cf97"),Color("a4b6c0")]
const LOW:Array[Color] = [Color("537d42"), Color("8cb6d4"), Color("604b64"),Color("2f6865"),Color("b47b68"),Color("514e6a")]
const STONE:Array[Color] = [Color("676575"),Color("546687"), Color("48405b"),Color("4a696b"),Color("b26348"),Color("41435d")]
const ROCK:Array[Color] = [Color("373f51"), Color("364464"), Color("2e273d"),Color("263d48"),Color("62363b"),Color("23314b")]
const ROAD:Array[Color] = [Color("ab956e"), Color("8ba8bc"), Color("927070"),Color("959f78"),Color("cb8062"),Color("6b889b")]
const VEIN:Array[Color] = [Color("dbb868"), Color("e4bc7e"), Color("ea9063"),Color("e8c984"),Color("f8d575"),Color("7de2f6")]
const INK := Color("233347")
const CINNABAR := Color("d63f28")
const GILT := Color("ffa941")
const ROPE := Color("f6c978")
const BRANCH := Color("483138")
const IVORY := Color("fff4d4")
const WAVES:=[.0,.08,.16,.14,.11,.038]
var kind:int
var ash := RandomNumberGenerator.new()
var land:F
var details:F
var vast:F
var glaze:ShaderMaterial
var _last_tide:=-1.
var _last_depth:=-1.

const HG_X0 := -28.0
const HG_Z0 := -18.0
const HG_STEP := 0.25
const HG_INV := 4.0
const HG_W := 225
const HG_H := 145
static var _hgrids: Array[PackedFloat32Array] = []

## Smooth terrain and the shallow strip are sampled here by the renderer.
static func height_at(map_id:int,x:float,z:float)->float:
	var bounds:Vector4=Field.FORDS[map_id]
	var dx:=absf(x-z*float(Field.SHEAR[map_id]))
	var dz:=absf(z)
	var shore:=maxf(maxf(bounds.x-dx,dx-bounds.y),maxf(bounds.z-dz,dz-bounds.w))
	var ford := 1.-smoothstep(-.75,.86,shore)
	var swell := .12*sin(.36*x+.29*z)*cos(.29*z-.41*x)+.13*cos(.31*z+.11*x)
	var wave:float=WAVES[map_id]
	return swell+.48*smoothstep(10.,25.,absf(x))+wave*sin(.39*z)-ford*.16

## Precomputed 0.25m bilinear terrain grid (130 KB/map, <3mm max error, lock-free for WorkerThreadPool).
static func height_grid(map_id:int)->PackedFloat32Array:
	var id:=clampi(map_id,0,CACHE_LIMIT-1)
	if _hgrids.size()<CACHE_LIMIT:
		_hgrids.resize(CACHE_LIMIT)
	var g:PackedFloat32Array=_hgrids[id]
	if g.size()==HG_W*HG_H:
		return g
	g=PackedFloat32Array()
	g.resize(HG_W*HG_H)
	var bounds:Vector4=Field.FORDS[id]
	var bx0:=bounds.x; var bx1:=bounds.y; var bz0:=bounds.z; var bz1:=bounds.w
	var shear:float=float(Field.SHEAR[id])
	var wave:float=float(WAVES[id])
	var has_wave:=wave!=0.0
	var idx:=0
	for iz in HG_H:
		var z:=HG_Z0+float(iz)*HG_STEP
		var az:=absf(z)
		var z_shear:=z*shear
		var z029:=0.29*z
		var z031:=0.31*z
		var wterm:=wave*sin(0.39*z) if has_wave else 0.0
		var s_z:=maxf(bz0-az,az-bz1)
		for ix in HG_W:
			var x:=HG_X0+float(ix)*HG_STEP
			var adx:=absf(x-z_shear)
			var shore:=maxf(maxf(bx0-adx,adx-bx1),s_z)
			var ford:=1.0-smoothstep(-0.75,0.86,shore)
			var swell:=0.12*sin(0.36*x+z029)*cos(z029-0.41*x)+0.13*cos(z031+0.11*x)
			g[idx]=swell+0.48*smoothstep(10.0,25.0,absf(x))+wterm-ford*0.16
			idx+=1
	_hgrids[id]=g
	return g

static func sample_grid(grid:PackedFloat32Array,x:float,z:float)->float:
	var fx:=clampf((x-HG_X0)*HG_INV,0.0,223.9999)
	var fz:=clampf((z-HG_Z0)*HG_INV,0.0,143.9999)
	var ix:=int(fx)
	var iz:=int(fz)
	var tx:=fx-float(ix)
	var tz:=fz-float(iz)
	var row0:=iz*HG_W+ix
	var row1:=row0+HG_W
	var h0:=grid[row0]+(grid[row0+1]-grid[row0])*tx
	var h1:=grid[row1]+(grid[row1+1]-grid[row1])*tx
	return h0+(h1-h0)*tz

func pt(x:float,z:float,dy:=0.) -> Vector3:
	return Vector3(x,height_at(kind,x,z)+dy,z)

func r(a:float,b:float) -> float:
	return ash.randf_range(a,b)

# Only the main thread touches the cache. An off-tree baker prepares one
# island at a time. It owns fresh ArrayMesh resources until the main thread
# has joined the worker. It never accesses a live node or shared resource.
const CACHE_LIMIT:=6
static var _shelf:Dictionary={}
var _lamps:Array=[]
var _parts:Array=[]

static func cached(id:int)->bool:
	return _shelf.has(id)

static func clear_cache()->void:
	_shelf.clear()

func publish()->void:
	# A player may have opened this island before the worker returned.
	if not _parts.is_empty() and not cached(kind):
		_shelf[kind]=[_parts,_lamps]
	_lamps=[]
	_parts=[]

func _restore()->void:
	var entry:Array=_shelf[kind]
	for part in entry[0]:
		var mesh:=MeshInstance3D.new()
		mesh.name=part[0]
		mesh.mesh=part[1]
		mesh.cast_shadow=part[2]
		mesh.custom_aabb=part[3]
		mesh.material_override=_wind_material() if mesh.name==&"Winds" else glaze
		add_child(mesh)
	for point in entry[1]:
		_halo(point[0],point[1])

func _wind_material()->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=WIND
	mat.set_shader_parameter("biome",kind)
	return mat

func build(map_id:int) -> void:
	kind=clampi(map_id,0,CACHE_LIMIT-1)
	_last_tide=-1.
	_last_depth=-1.
	glaze=ShaderMaterial.new()
	glaze.shader=GLAZE
	glaze.set_shader_parameter("ford",[Color("269f9f"),Color("398ab2"),Color("d46342"),Color("238fa2"),Color("288fb2"),Color("375d87")][kind])
	glaze.set_shader_parameter("stream_rim",[Color("acdd9f"), Color("d3f2f6"), Color("ffc35f"),Color("98f0bb"),Color("9fded8"),Color("6bbad9")][kind])
	glaze.set_shader_parameter("wetness",.94)
	glaze.set_shader_parameter("bounds",Field.FORDS[kind])
	glaze.set_shader_parameter("shear",Field.SHEAR[kind])
	glaze.set_shader_parameter("biome",kind)
	glaze.set_shader_parameter("drive",Field.DRIVE)
	glaze.set_shader_parameter("rink",Field.RINK)
	var a:Vector2=BLOCKS[kind][0]
	var b:Vector2=BLOCKS[kind][1]
	glaze.set_shader_parameter("boulders", Vector4(a.x,a.y,b.x,b.y))
	if BLOCKS[kind].size()>2:
		var c:Vector2=BLOCKS[kind][2]
		var d:Vector2=BLOCKS[kind][3]
		glaze.set_shader_parameter("extra_rocks",Vector4(c.x,c.y,d.x,d.y))
	glaze.set_shader_parameter("moss",SOD[kind])
	glaze.set_shader_parameter("fire",[Color("ffc478"),Color("ffc888"),Color("ff9c61"),Color("ffcd86"),Color("ffb059"),Color("92f4ff")][kind])
	_sky()
	_shore()
	if not cached(kind):
		bake(kind)
		publish()
	_restore()

func bake(map_id:int)->void:
	kind=clampi(map_id,0,CACHE_LIMIT-1)
	ash.seed=18564+kind*47
	_lamps=[]
	land=F.new()
	details=F.new()
	vast=F.new()
	_platform()
	_avenue()
	if kind<3:
		_shrines()
		_rocks()
		_landmarks()
	else:
		Garden.new(self).populate()
	_gardens()
	_skyline()
	_carpet()
	var off:=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var air:=_weather()
	_riverside()
	_parts=[
		[&"Winds",air.make_mesh(),off,AABB(Vector3(-52,-5,-56),Vector3(110,28,88))],
		[&"Shrine",land.make_mesh(),GeometryInstance3D.SHADOW_CASTING_SETTING_ON,AABB()],
		[&"Outliers",vast.make_mesh(),off,AABB()],
		[&"Meadow",details.make_mesh(),off,AABB()]
	]
	land=null
	vast=null
	details=null

func _sky()->void:
	var env:=Environment.new()
	var sky:=Sky.new()
	var atmosphere:=ShaderMaterial.new()
	atmosphere.shader=SKY
	atmosphere.set_shader_parameter("biome",kind)
	atmosphere.set_shader_parameter("zenith",[Color("3584d4"),Color("3e6287"),Color("292343"),Color("177084"),Color("4f9ac8"),Color("0c1940")][kind])
	atmosphere.set_shader_parameter("horizon",[Color("b7e6fb"),Color("b9d9f3"),Color("e98061"),Color("bce8ba"),Color("fff1c6"),Color("855a8a")][kind])
	atmosphere.set_shader_parameter("clouds",[Color("fff9e6"),Color("d8e7fd"),Color("532d56"),Color("d9ffdd"),Color("ffdec7"),Color("305b88")][kind])
	atmosphere.set_shader_parameter("setting",[Color("fffacc"),Color("fff2d2"),Color("ff852f"),Color("fff3bd"),Color("fff4b1"),Color("e6fbff")][kind])
	atmosphere.set_shader_parameter("eclipse",1. if kind==2 else 0.)
	sky.sky_material=atmosphere
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=[Color("bdcef1"), Color("a3c8e9"), Color("bdacc9"),Color("bde5ea"),Color("cee7f8"),Color("abb5e3")][kind]
	env.ambient_light_energy=[.47,.59,.63,.49,.51,.69][kind]
	env.ambient_light_sky_contribution=.0
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.87
	env.tonemap_white=4.
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=39.
	env.fog_depth_end=121.
	env.fog_depth_curve=1.66
	env.fog_density=.91
	env.fog_light_color=[Color("b0dbeb"), Color("c0daed"), Color("ab7295"),Color("94cbb7"),Color("f0c7a0"),Color("7875aa")][kind]
	env.fog_sky_affect=.03
	env.ssao_enabled=true
	env.ssao_radius=.93
	env.ssao_intensity=2.35
	env.ssao_power=1.97
	env.glow_enabled=true
	env.glow_intensity=.43
	env.glow_strength=.82
	env.glow_bloom=.04
	env.glow_hdr_threshold=1.48
	var weather:=WorldEnvironment.new()
	weather.name="Weather"
	weather.environment=env
	add_child(weather)
	var sun:=DirectionalLight3D.new()
	sun.name="Sun"
	sun.light_color=[Color("fff0c8"),Color("ffdfbb"),Color("ffb884"),Color("fff0bc"),Color("fff3d1"),Color("cceeff")][kind]
	sun.light_energy=[1.72,1.39,1.66,1.54,1.55,1.26][kind]
	sun.shadow_enabled=true
	sun.rotation_degrees=Vector3([-41.,-36.,-33.,-40.,-47.,-34.][kind], [-117.,-121.,154.,-121.,-128.,114.][kind],0.)
	# At 3-15 metres we need the fine pass. Beyond that the entire table
	# fits in one far pass. Avoid drawing every soldier into four slices.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.18
	sun.directional_shadow_max_distance=94.
	sun.directional_shadow_blend_splits=true
	sun.shadow_blur=.93
	sun.shadow_bias=.028
	sun.shadow_normal_bias=.75
	add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.name="Rim"
	fill.rotation_degrees=Vector3(-24,24,0)
	fill.light_color=[Color("aedff2"),Color("bde2ff"),Color("ff9068"),Color("a4d6d4"),Color("f5cad0"),Color("efb2ca")][kind]
	fill.light_energy=[.4,.43,.46,.39,.4,.39][kind]
	add_child(fill)

func _shore()->void:
	var surf:=ShaderMaterial.new()
	surf.shader=SEA
	surf.set_shader_parameter("biome",kind)
	surf.set_shader_parameter("deep",[Color("0e759c"), Color("234e83"), Color("3d2954"),Color("145466"),Color("2088ae"),Color("121e4c")][kind])
	surf.set_shader_parameter("tide",[Color("2dc6c7"), Color("42a5cc"), Color("ae4c54"),Color("43ad96"),Color("52c8bc"),Color("49489d")][kind])
	surf.set_shader_parameter("glint",[Color("c8fcf1"), Color("defaff"), Color("ffb359"),Color("def7b2"),Color("f4fbcd"),Color("a2f0ff")][kind])
	var water:=F.new()
	var o:=U*WATER
	water.quad(o-X*190-Z*190,o+X*190-Z*190,o+X*190+Z*190,o-X*190+Z*190,Color.WHITE)
	water.attach(self,surf,"Water",false)

## Slight jitter gives outlines a cut-paper profile. Match cliffs to the exact
## vertex strip of the top surface, even at clipped corners.
func _platform()->void:
	const W:=68
	const H:=44
	var rows:Array[PackedVector3Array]=[]
	land.tag=Vector2(0,1)
	for j in H+1:
		var row:=PackedVector3Array()
		for i in W+1:
			var x:=lerpf(-26.8,26.8,float(i)/W)
			var z:=lerpf(-17.2,17.2,float(j)/H)
			var edge:=maxf(.0,absf(x)+absf(z)-40.8)*.45
			x+=r(-.19,.19)-signf(x)*edge
			z+=r(-.19,.19)-signf(z)*edge
			if i==0 or i==W:
				x+=sin(z*1.07)*.26+cos(z*1.4)*.21
			if j==0 or j==H:
				z+=sin(x*.91)*.36+sin(x*.49)*.32
			var p:=pt(x,z)
			row.append(p)
			if i>0 and j>0:
				var a:=rows[j-1][i-1]
				var b:=rows[j-1][i]
				var d:=row[i-1]
				var wave:=sin(x*.59+z*.28)+sin(z*.78-x*.31)+.35*sin(x*2.+z*.4)
				var pigment:=SOIL[kind].lerp(SOD[kind],maxf(0.,wave)*.21)
				pigment=pigment.lerp(LOW[kind],maxf(0.,-wave)*.17)
				var ao:=0.
				for stone:Vector2 in BLOCKS[kind]:
					ao=maxf(ao,1.-smoothstep(1.4,3.3,stone.distance_to(Vector2(x-.4,z-.4))))
				pigment=pigment.lerp(LOW[kind],ao)
				if ash.randi()%2:
					land.tri(a,b,p,pigment*r(.965,1.025))
					land.tri(p,d,a,pigment*r(.965,1.025))
				else:
					land.tri(a,b,d,pigment*r(.965,1.025))
					land.tri(b,p,d,pigment*r(.965,1.025))
		rows.append(row)
	land.tag=Vector2.ZERO
	var edge_line:=rows[0].duplicate()
	for j in range(1,H):
		edge_line.append(rows[j][W])
	for i in range(W,-1,-1):
		edge_line.append(rows[H][i])
	for j in range(H-1,-1,-1):
		edge_line.append(rows[j][0])
	var bottom:=Vector3.ZERO
	var lip:=Vector3.ZERO
	var face:=Vector3.ZERO
	var prev:=Vector3.ZERO
	for p in edge_line:
		var offset:=Vector3(p.x,0,p.z).normalized()
		var q:=p-U*r(.16,.43)+offset*.06
		var h:=p-U*r(.54,.73)-offset*.04
		var b:=Vector3(p.x,WATER-.7,p.z)+offset*r(-.13,.56)
		if prev!=Vector3.ZERO:
			land.quad(lip,q,p,prev,LOW[kind]*r(.77,1.09))
			land.quad(face,h,q,lip,ROCK[kind]*r(.73,.88))
			land.quad(bottom,b,h,face,STONE[kind]*r(.69,1.01))
		bottom=b
		face=h
		lip=q
		prev=p
		if ash.randf()<.4:
			var c:=b+U*r(.5,1.38)+offset*r(.0,1.1)
			land.gem(c,Vector3(r(.7,1.7),r(.55,1.58),r(.84,1.73)),STONE[kind]*r(.7,.98),r(0.,1.2),6)
		if ash.randf()<.42:
			var o:=b+offset*r(1.1,2.9)+U*.58
			details.gem(o,Vector3(r(.21,1.),r(.3,.61),r(.33,.88)),ROCK[kind],r(.0,2.),5)

func _avenue()->void:
	# The road fragments sit below the 5 cm ritual overlay.
	for side in [-1.,1.]:
		for i in 19:
			if i>2 and i<12 and ash.randf()<.48:
				continue
			for j in range(-2,3):
				if ash.randf()>.83-.1*absf(j):
					continue
				var x:float=side*(4.73+i*1.14)+(.27 if j%2 else -.22)
				var z:=j*.68
				if Field.shore(kind,x,z)<.69 or Field.road(kind,Vector2(x,z)) or Field.ice(kind,Vector2(x,z)):
					continue
				var c:=ROAD[kind].lerp(SOIL[kind],r(.22,.53))
				var w:=r(.47,.55)
				var h:=r(.26,.33)
				var a:=pt(x-w,z-h,.026)
				var b:=pt(x+w,z-h,.026)
				var d:=pt(x-w,z+h,.026)
				var e:=pt(x+w,z+h,.026)
				details.quad(a,b,e,d,c)
				details.quad(d,e,e-U*.045,d-U*.045,c*.77)
				details.quad(a,d,d-U*.045,a-U*.045,c*.8)
	for i in BLOCKS[kind].size():
		var b:Vector2=BLOCKS[kind][i]
		land.tag=Vector2(0.,float(5+i))
		_keeper(pt(b.x,b.y,-.038),i)
	land.tag=Vector2.ZERO

# Painted boundary stones wear small fox masks around the ford. Every part
# shares a tag to fade the entire sculpture when a pursuit shot passes through.
func _keeper(o:Vector3,index:int)->void:
	var c:=STONE[kind].lerp(ROAD[kind],.25)
	var top:=SOD[kind].lerp(SOIL[kind],.43)
	var foot:=ROCK[kind].lerp(c,.26)
	var gold:=VEIN[kind]
	var front:float=1. if o.z<1. else -1.
	var face:=Z*front
	land.block(o+U*.11,Vector3(2.13,.55,2.28),foot)
	land.block(o+U*.26,Vector3(2.64,.31,1.68),c*.88)
	land.block(o+U*.48,Vector3(1.99,.19,1.91),foot*.87)
	for i in 8:
		var ray:=Vector3(cos(i*.785),0,sin(i*.785))
		var pos:=o+ray*r(1.,1.31)
		var h:=r(.32,.74)
		var w:=r(.39,.71)
		var color:=c*r(.84,1.08)
		land.block(pos+U*(h*.5-.089),Vector3(w,h+.18,.6),color)
		if i%2==0:
			land.block(pos+U*h,Vector3(w+.01,.13,.61),top)
	land.block(o+U*.92,Vector3(1.49,.82,1.31),c)
	land.block(o+U*.69,Vector3(1.59,.15,1.44),gold)
	land.block(o+U*1.16,Vector3(1.41,.66,1.57),c.lightened(.09))
	land.block(o+U*1.52,Vector3(1.8,.17,1.72),foot)
	land.block(o+U*1.7,Vector3(1.91,.22,1.84),c)
	land.block(o+U*1.86,Vector3(1.54,.14,1.47),top)
	land.block(o+U*1.98,Vector3(1.08,.18,.92),top.lightened(.1))
	for s in [-1.,1.]:
		var side:Vector3=X*s
		if kind==3 or kind==0:
			land.block(o+U*1.96+side*.75,Vector3(.23,.52,.42),top)
			land.block(o+U*2.21+side*.81,Vector3(.11,.19,.24),gold)
		for z in [-1.,1.]:
			var panel:Vector3=o+Z*.79*z+U*1.2
			land.block(panel+side*.35,Vector3(.46,.26,.078),INK)
			land.block(panel+side*.54+U*.092,Vector3(.14,.22,.084),INK)
			land.block(panel+side*.31,Vector3(.19,.11,.14),gold.lightened(.23))
			land.block(panel+side*.21-U*.31,Vector3(.15,.19,.073),foot)
			land.block(o+U*.53+side*.42+Z*.78*z,Vector3(.154,.31,.075),IVORY)
	if kind==5 or kind==4:
		land.block(o+U*2.07,Vector3(.46,.16,.46),foot)
		land.shaft(o+U*2.13,o+U*2.49,.31,.0,gold,4)
	for j in 5:
		var x:=r(-.64,.64)
		var p:=o+U*1.84+X*x+face*r(.46,.85)
		var h:=r(.1,.36)
		land.block(p+U*h*.5,Vector3(.116,h,.095),top.lerp(gold,.22))
		if (j+index)%3==0:
			land.block(p+U*h,Vector3(.15,.11,.14),IVORY)

func _flame(o:Vector3,scale:float)->void:
	land.tag=Vector2(0,3)
	land.block(o,Vector3(.57,.58,.57)*scale,Color("ffe697"))
	land.tag=Vector2.ZERO
	for i in [-1,1]:
		for j in [-1,1]:
			land.block(o+Vector3(.28*i,0,.28*j)*scale,Vector3(.077,.64,.077)*scale,BRANCH)
		land.block(o+Vector3(0,0,.29*i)*scale,Vector3(.55,.033,.06)*scale,BRANCH)
		land.block(o+Vector3(.29*i,0,0)*scale,Vector3(.06,.033,.55)*scale,BRANCH)

func _lantern(o:Vector3,s:float)->void:
	land.block(o+U*.09*s,Vector3(.83,.29,.83)*s,ROCK[kind])
	land.block(o+U*.26*s,Vector3(.72,.1,.72)*s,STONE[kind])
	land.shaft(o+U*.28*s,o+U*.97*s,.39*s,.22*s,STONE[kind],5)
	land.block(o+U*.96*s,Vector3(.68,.10,.68)*s,ROCK[kind])
	land.block(o+U*1.08*s,Vector3(.86,.16,.86)*s,ROAD[kind])
	_flame(o+U*1.44*s,s)
	land.block(o+U*1.78*s,Vector3(.68,.13,.68)*s,INK)
	land.shaft(o+U*1.8*s,o+U*2.14*s,.8*s,.26*s,STONE[kind] if kind!=1 else SOD[kind],4,true,1.,PI*.25)
	land.block(o+U*2.17*s,Vector3(.42,.10,.42)*s,INK)
	land.gem(o+U*2.31*s,Vector3(.135,.18,.135)*s,GILT,0.,5)

	if kind>0 or o.z<0:
		_halo(o+U*1.38*s,s)

func _halo(o:Vector3,s:float)->void:
	if land:
		_lamps.append([o,s])
		return
	var glow:=OmniLight3D.new()
	glow.light_color=[Color("ffc576"),Color("ffb459"),Color("ff963c"),Color("ffd65a"),Color("ffc46d"),Color("69dbff")][kind]
	glow.light_energy=[.65,1.34,1.72,1.3,.64,2.12][kind]
	glow.omni_range=4.25*s
	glow.omni_attenuation=.58
	glow.distance_fade_enabled=true
	glow.distance_fade_begin=70.
	glow.distance_fade_length=18.
	glow.position=o
	add_child(glow)

func _gate(o:Vector3,s:float,tint:Color)->void:
	for side in [-1.,1.]:
		var leg:Vector3=o+X*side*2.5*s
		var pillar:Vector3=o+X*side*2.26*s+U*5.4*s
		land.block(leg+U*.17*s,Vector3(1.52,.54,1.5)*s,STONE[kind])
		land.block(leg+U*.52*s,Vector3(1.04,.24,1.08)*s,ROAD[kind])
		land.shaft(leg+U*.58*s,pillar,.375*s,.295*s,tint,10)
		land.shaft(leg+U*.56*s,leg+U*1.49*s,.421*s,.38*s,INK,10)
		for h in [.69,1.39,3.86,4.38,5.13]:
			var p:=leg.lerp(pillar,h/5.4)
			land.shaft(p-U*.064*s,p+U*.064*s,.401*s,.401*s,GILT,10)
		var top:Vector3=o+Vector3(3.3*side,4.042,0)*s
		land.block(top,Vector3(.175,.54,.56)*s,INK)
		land.block(top+U*.13*s,Vector3(.21,.1,.58)*s,GILT)
		var prev:=o+U*3.24*s
		for i in range(1,10):
			var t:=float(i)/9.
			var next:=o+Vector3(t*2.34*side,3.24+.61*t*t,0)*s
			land.shaft(prev,next,.066*s,.076*s,ROPE,5,false)
			if i in [2,6]:
				land.shaft(next,next-U*.31*s,.024*s,.024*s,GILT,5)
				land.shaft(next-U*.31*s,next-U*.56*s,.102*s,.156*s,GILT,6)
				land.shaft(next-U*.56*s,next-U*.64*s,.162*s,.178*s,INK,6)
			if i in [1,4,7]:
				land.block(next+Vector3(.04,-.17,0)*s,Vector3(.115,.38,.026)*s,IVORY)
				land.block(next+Vector3(-.03,-.44,0)*s,Vector3(.155,.25,.029)*s,IVORY)
			prev=next
	land.block(o+U*4.08*s,Vector3(7.25,.37,.475)*s,tint)
	land.block(o+U*5.28*s,Vector3(7.96,.43,.79)*s,tint)
	for side in [-1.,1.]:
		var last:=o+U*5.63*s
		for k in range(1,7):
			var t:=float(k)/6.
			var next:=o+Vector3(side*t*4.4,5.63+.48*pow(t,4.),0)*s
			land.shaft(last,next,.33*s,.33*s,INK,4,true,3.74,PI*.25)
			land.shaft(last+U*.31*s,next+U*.31*s,.16*s,.16*s,ROCK[kind] if kind!=1 else SOD[kind],4,true,6.65,PI*.25)
			land.shaft(last+Z*.88*s,next+Z*.88*s,.04*s,.04*s,GILT,5)
			last=next
		land.shaft(last,last+Vector3(side*.32,.53,0)*s,.35*s,.21*s,INK,4,true,3.24,PI*.25)
		land.gem(last+Vector3(side*.32,.54,0)*s,Vector3(.15,.21,.19)*s,GILT,0.,6)
	land.block(o+U*4.82*s+Z*.42*s,Vector3(1.04,1.44,.22)*s,GILT)
	land.block(o+U*4.82*s+Z*.57*s,Vector3(.89,1.25,.17)*s,INK)
	land.shaft(o+U*4.86*s+Z*.67*s,o+U*4.86*s+Z*.69*s,.36*s,.36*s,GILT,8)
	land.shaft(o+U*4.86*s+Z*.69*s,o+U*4.86*s+Z*.79*s,.19*s,.19*s,tint,4)

func _pagoda(o:Vector3,s:float,tiers:int,mesh:F)->void:
	mesh.block(o+U*.19*s,Vector3(3.52,.52,3.53)*s,STONE[kind])
	for floor_index in tiers:
		var b:=o+U*2.7*floor_index*s
		var f:float=s*(1.-.085*floor_index)
		mesh.block(b+U*.61*s,Vector3(3.1,.44,3.1)*f,INK)
		mesh.tag=Vector2(0,3)
		mesh.block(b+U*1.52*s,Vector3(2.37,1.45,2.37)*f,Color("ffbb66"))
		mesh.tag=Vector2.ZERO
		for i in range(-2,3):
			var a:=.62*i*f
			for side in [-1.,1.]:
				var k:=.245 if absi(i)==2 else .087
				mesh.block(b+U*1.53*s+Vector3(a,0,side*1.24*f),Vector3(k*f,2.27*s,k*f),CINNABAR)
				mesh.block(b+U*1.53*s+Vector3(side*1.24*f,0,a),Vector3(k*f,2.27*s,k*f),BRANCH)
		for h in [.8,1.35,2.14,2.44]:
			mesh.block(b+U*h*s,Vector3(2.76,.14,2.76)*f,CINNABAR)
		var cap:=b+U*2.5*s
		mesh.block(cap,Vector3(3.53,.23,3.53)*f,BRANCH)
		mesh.shaft(cap,cap+U*.88*s,3.13*f,1.44*f,INK,4,true,1.,PI*.25)
		mesh.shaft(cap+U*.17*s,cap+U*.99*s,3.19*f,1.41*f,SOD[kind] if kind==1 else Color("3e5162"),4,true,1.,PI*.25)
		for a in [-1.,1.]:
			for b2 in [-1.,1.]:
				var p:Vector3=cap+Vector3(a*2.26,.28,b2*2.26)*f
				mesh.shaft(p,cap+U*1.27*s,.12*f,.12*f,GILT,5)
				mesh.shaft(p-U*.54*f,p,.16*f,.058*f,GILT,6)
				mesh.shaft(p,p+Vector3(.19*a,.38,.19*b2)*f,.097*f,.03*f,GILT,5)
	var finial:=o+U*(.65+tiers*2.7)*s
	mesh.shaft(finial,finial+U*1.52*s,.22*s,.04*s,GILT,8)
	for i in 3:
		mesh.gem(finial+U*(.19+i*.32)*s,Vector3(.49,.113,.49)*s,GILT,0.,8)

func _outcrop(o:Vector3,width:float,depth:float,top:float)->void:
	var base:=o+U*(WATER-1.)
	var c:=STONE[kind]
	land.gem(base+U*(top-WATER)*.29,Vector3(width,(top-WATER)*.68,depth),ROCK[kind],.28,9)
	land.shaft(base,o+U*top,width*.89,width*.82,c,9,true,depth/width)
	land.shaft(o+U*(top-.27),o+U*(top+.045),width*.84,width*.79,SOIL[kind],9,true,depth/width)
	for i in 16:
		var a:=i*TAU/16.
		if i==4 and absf(o.x)<15.:
			continue
		var p:=o+Vector3(width*cos(a)*.91,0,depth*sin(a)*.84)
		var sz:=r(.85,1.6)
		var h:=r(top*.56,top*1.14)
		var t:=p+U*h
		land.shaft(p+U*WATER,t,sz*1.44,sz,c*r(.72,1.12),5,true,.83,a)
		if i%3 or kind==1:
			land.gem(t,Vector3(sz,.26,sz*.92),SOIL[kind]*r(.85,1.15),a,6)

func _shrines()->void:
	for side in [-1.,1.]:
		var x:float=side*10.
		var z:float=-20.1 if side<0 else -20.65
		var width:float=6.3 if side<0 else 5.5
		var top:=2.68 if side<0 else 1.89
		_outcrop(Vector3(x,0,z),width,5.08,top)
		if kind==1 and side<0:
			_pagoda(Vector3(x,top,z),1.07,2,land)
		elif kind==2 and side>0:
			_moon_wheel(Vector3(x,top,z))
		else:
			_gate(Vector3(x,top,z),1.13 if side<0 else .91,CINNABAR if side<0 else Color("df8227"))
		for i in 9:
			var p:=Vector3(x+r(-.07,.07),top-i*(top-.12)/8.,z+3.68+i*.317)
			land.block(p-U*.37,Vector3(r(2.75,3.15),.74,.33),STONE[kind])
			land.block(p-U*.05,Vector3(r(2.82,3.29),.15,.362),ROAD[kind] if i%4 else STONE[kind].lightened(.28))
		for d in [-1.,1.]:
			_lantern(Vector3(x+2.14*d,top+.03,z+2.),.83)
			_lantern(pt(x+2.44*d,-15.12),.83)
		_outcrop(Vector3(side*21.9,0,-19.82),5.94,5.24,1.54)
		if side<0 and kind==1:
			_gate(Vector3(side*22.,1.54,-20.),.89,CINNABAR)
		elif side<0:
			_pagoda(Vector3(side*22.,1.54,-20.),1.26,2,land)
		else:
			_pagoda(Vector3(side*23.4,1.58,-19.7),.97,1,land)
		for i in 9:
			var p:=Vector3(side*26.6,0,-14.+i*3.28)
			land.gem(p,Vector3(r(1.34,2.21),r(.72,2.6),r(1.37,2.61)),STONE[kind]*r(.81,1.26),r(0.,1.4),6)
			if i%3==0:
				_lantern(pt(side*25.2,p.z),r(.79,1.11))
		for i in [4.25,15.7,21.3]:
			_lantern(pt(side*i,15.62),r(.69,1.02))
		for i in 11:
			var p:=Vector3(side*r(6.3,24.1),-.24,r(16.3,17.23))
			var h:=r(.41,1.06)
			land.gem(p,Vector3(r(.51,1.15),h,r(.66,1.28)),STONE[kind],i*.32,6)
			land.gem(p+U*h*.82,Vector3(r(.5,.95),.27,r(.43,.91)),LOW[kind].lerp(SOD[kind],.41),i*.41,6)
	for i in 10:
		var p:=Vector3(.065*sin(i*3.7),.12-i*.305,17.34+i*.54)
		land.block(p-U*.44,Vector3(5.76,.96,.64),STONE[kind])
		land.block(p,Vector3(r(5.59,5.93),.15,.61),ROAD[kind])
		for sign_x in [-1.,1.]:
			var end:Vector3=p+X*2.87*sign_x
			land.block(end,Vector3(.36,.61,.58),STONE[kind])
			land.block(end+U*.25,Vector3(.42,.15,.61),SOD[kind] if kind==1 else ROAD[kind])

func _tree(o:Vector3,s:float,maple:bool,mesh:F)->void:
	var angle:=r(0.,TAU)
	var dir:=Vector3(cos(angle),0,sin(angle))
	var bend:=o+(U*1.63+dir*.35)*s
	var stem:=bend+(U*.96-dir*.45)*s
	var tip:=stem+(U*.93-dir*.31)*s
	mesh.shaft(o-U*.25*s,bend,.36*s,.27*s,BRANCH,7)
	mesh.shaft(bend,stem,.28*s,.21*s,BRANCH,7)
	mesh.shaft(stem,tip,.225*s,.178*s,BRANCH,6)
	for i in 4:
		var a:=angle+i*PI*.5
		mesh.shaft(o+U*.62*s,o+Vector3(cos(a)*.82,-.02,sin(a)*.82)*s,.18*s,.13*s,BRANCH,5)
	for i in 6:
		var a:=angle+i*2.44
		var d:=Vector3(cos(a),0,sin(a))
		var branch:=bend if i<2 else stem if i<4 else tip
		var elbow:=branch+(U*.29+d*(1.47-i*.167))*s
		var last:=elbow+(U*r(.59,1.23)+d*r(.08,.56))*s
		mesh.shaft(branch,elbow,.166*s,.103*s,BRANCH,5)
		mesh.shaft(elbow,last,.115*s,.07*s,BRANCH,5)
		for k in 3:
			var leaf:=last+Vector3(cos(a+k*2.01)*.71,k*.20,sin(a+k*2.01)*.71)*s
			var pigment:=Color("bd2d26").lerp(Color("ff8020"),r(.08,.96)) if maple else Color("386139").lerp(Color("bfc834"),r(.14,.88))
			if kind==1:
				pigment=Color("903039") if maple else Color("32546a")
			if kind==2:
				pigment=Color("a5313e").lerp(Color("ec6c45"),ash.randf()) if maple else Color("384253")
			var size:=Vector3(r(.82,1.41),r(.46,.8) if maple else r(.26,.53),r(.9,1.38))*s
			mesh.tag=Vector2(.08*s,4.)
			# Connected terraced clouds, stepped at a different scale from needles.
			var snow:=kind==1
			var w:=size.x
			var h:=size.y
			var l:=size.z
			var cap:=SOD[kind] if snow else pigment.lightened(.11)
			mesh.block(leaf,Vector3(1.93*w,h,1.13*l),pigment)
			mesh.block(leaf+U*.05*h,Vector3(1.34*w,h,1.79*l),pigment.darkened(.064))
			mesh.block(leaf+U*.57*h,Vector3(1.75*w,.61*h,1.09*l),cap)
			mesh.block(leaf+U*.67*h,Vector3(1.26*w,.74*h,1.63*l),cap)
			if maple or snow:
				mesh.block(leaf+U*.96*h,Vector3(w,.44*h,l*.89),cap.lightened(.1))
			if mesh==land:
				_leaves(leaf,size,pigment,a,maple)
			mesh.tag=Vector2.ZERO

func _gardens()->void:
	if kind<3:
		for side in [-1.,1.]:
			_tree(Vector3(side*16.55,1.41,-18.45),1.37,side<0,land)
			_tree(Vector3(side*6.39,2.13,-19.88),.87,side>0,land)
			_tree(Vector3(side*26.22,.92,-15.02),1.68,side>0,land)
			_tree(pt(side*26.,-7.41),1.1,true,land)
			_tree(pt(side*25.92,5.91),1.08,false,land)
			_tree(pt(side*24.01,14.89),1.41,true,land)
			_tree(pt(side*18.75,15.64),.87,true,land)
	for i in (730 if kind<4 else 510):
		var x:=r(-25.83,25.83)
		var z:=r(-16.16,16.16)
		if Field.shore(kind,x,z)<.27 or Field.road(kind,Vector2(x,z)) or Field.ice(kind,Vector2(x,z)):
			continue
		if absf(z)<1.93 and ash.randf()>.23:
			continue
		var edge:=absf(x)>23.8 or absf(z)>13.55
		var wet:=sin(z*1.45+x*.47)+sin(x*1.72)
		if wet<-.74 and not edge:
			continue
		var h:=r(.11,.236) if not edge else r(.19,.48)
		var pigment:=LOW[kind].lerp(SOD[kind],r(.21,.99))
		if kind==4:
			pigment=pigment.lerp(Color("6e9238"),.54)
		for k in range(6 if not edge else 9):
			var o:=pt(x+r(-.55,.55),z+r(-.34,.34),-.025)
			var b:=Vector3(r(.013,.066),0,r(-.048,.048))
			var tip:=Vector3(r(-.083,.09),h*r(.7,1.56),r(-.083,.087))
			details.tri(o-b,o+b,o+tip,pigment,U)
			details.attrs[details.attrs.size()-1]=Vector2(1,2)
			details.attrs[details.attrs.size()-2]=Vector2(0,2)
			details.attrs[details.attrs.size()-3]=Vector2(0,2)
		if ash.randf()<.19:
			var tint:=IVORY if i%3 else GILT
			for k in 4:
				var o:=pt(x+r(-.32,.31),z+r(-.27,.28),h*.7)
				details.gem(o,Vector3(.056,.036,.056),tint,r(0.,3.),4)
		elif ash.randf()<.19:
			details.gem(pt(x,z),Vector3(r(.088,.18),.082,r(.077,.14)),ROAD[kind],r(0.,3.),5)

func _skyline()->void:
	# Terraced silhouettes: broad alluvial mesas on the sand, hexagonal blue
	# ice needles offshore, three- to five-step limestone pillars elsewhere.
	for i in 38:
		var a:=i*2.399
		var d:=r(55.,112.)
		var p:=Vector3(sin(a)*d,WATER-1.,cos(a)*d)
		var h:=r(7.,28.)*smoothstep(21.,67.,d)
		var w:=r(2.7,6.21)
		var c:=STONE[kind].lerp(Color("40516a"),.43)
		var cap:=SOD[kind].lerp(SOIL[kind],.54)
		if kind==4:
			c=Color("ae653c")
			cap=Color("ecbc70")
			h*=.81
			w*=1.68
		elif kind==5:
			c=Color("3c5281")
			cap=Color("99d0e8")
		elif kind==2:
			c=Color("473653")
			cap=Color("8e4b55")
		var steps:=4+i%3
		for j in steps:
			var f:=float(j)/steps
			var y:=h*f
			var z:=h*(float(j+1)/steps)
			var width:=w*(1.-f*.57)
			var top:=p+U*z
			var tint:=c.lerp(cap,.16*f)
			vast.block(p+U*(y+z)*.5,Vector3(width*2.08,z-y+.22,width*1.54),tint)
			vast.block(p+U*(y+z)*.5,Vector3(width*1.55,z-y+.18,width*1.98),tint.lightened(.047))
			vast.block(top,Vector3(width*2.1,.31,width*1.57),cap.darkened(.13 if kind!=1 else .0))
			vast.block(top,Vector3(width*1.61,.32,width*2.07),cap)
			if j+1==steps and kind==5 and i%4!=1:
				vast.shaft(top,top+U*width*2.43,width*1.04,.0,cap,4,true,1.,PI*.25)
		for j in 7:
			var b:=j*TAU/7.
			var v:=Vector3(cos(b),0,sin(b))
			var pos:=p+v*w*r(.76,1.27)
			var radius:=w*r(.28,.62)
			var peak:=h*r(.21,.78)
			var value:=c.lerp(cap,r(.0,.29))
			vast.block(pos+U*.5*peak,Vector3(radius*1.74,peak,radius*1.68),value)
			vast.block(pos+U*peak,Vector3(radius*1.79,.37,radius*1.72),cap)
			if kind==5 and (j+i)%3==0:
				vast.shaft(pos+U*peak,pos+U*(peak+radius*2.43),radius,.0,cap,4)
			if kind==2 and j%3==0:
				vast.tag=Vector2(0,3)
				vast.block(pos+U*(peak-.49),Vector3(radius*1.79,.13,radius*1.74),Color("f56b15"))
				vast.tag=Vector2.ZERO
		if i%5==0 and kind<4:
			_pagoda(p+U*(h+.11),minf(1.,w*.27),2,vast)
		elif i%4==0 and kind<4:
			_tree(p+U*h,.83,false,vast)
		elif i%4==0 and kind==4:
			vast.shaft(p+U*h,p+U*(h+w*1.05),w*.59,.0,cap,4,true,1.,PI*.25)

## strength is continuous so the director can warn of a flood as well as show it.
func set_tide(strength:float,focus_distance:=.0)->void:
	if not glaze:return
	if _last_tide!=strength:
		_last_tide=strength
		glaze.set_shader_parameter("surge",clampf(strength,0.,1.))
	# Past a medium shot no part of the board should disappear.
	var depth:=focus_distance if focus_distance<19. else .0
	if _last_depth!=depth:
		_last_depth=depth
		glaze.set_shader_parameter("focus_depth",depth)


func _leaves(o:Vector3,sz:Vector3,tint:Color,a:float,maple:bool)->void:
	for k in 6:
		var d:=a+k*2.41
		var ray:=Vector3(cos(d),0,sin(d))
		var size:=sz.x*r(.13,.38)
		var root:=o+(ray*r(.81,.95)+U*r(-.28,.27))*sz
		var shade:=tint.lerp(Color("ffa82a") if maple else Color("e0df5e"),r(.0,.31))
		if kind==1:
			shade=SOD[kind] if k%3 else tint
		if kind==2:
			shade=shade.darkened(.22)
		details.tag=Vector2(sz.x*.095,4.)
		details.block(root,Vector3(.93,1.06,1.13)*size,shade)
	details.tag=Vector2.ZERO

func _carpet()->void:
	for i in 175:
		var x:=r(-25.72,25.72)
		var z:=r(-16.1,16.1)
		if Field.shore(kind,x,z)<1.3 or Field.road(kind,Vector2(x,z)) or Field.ice(kind,Vector2(x,z)):
			continue
		var border:=absf(x)>20. or absf(z)>10.
		var tint:=Color("e75617").lerp(Color("ffa532"),ash.randf())
		if kind==3:
			tint=Color("6acb7e").lerp(Color("efcb7e"),ash.randf())
		elif kind==4:
			tint=Color("d88b49").lerp(Color("faf5af"),ash.randf())
		elif kind==5:
			tint=Color("92b2fe").lerp(Color("dbedff"),ash.randf())
		elif kind==1:
			tint=Color("b14538").lerp(Color("f1faff"),ash.randf())
		elif kind==2:
			tint=Color("d64f22").lerp(Color("ffc861"),ash.randf())
		for k in range(8 if border else 4):
			var p:=pt(x+r(-1.31,1.28),z+r(-.86,.85),.024)
			var a:=r(0.,TAU)
			var d:=Vector3(cos(a),0,sin(a))*r(.05,.119)
			var b:=d.cross(U)
			var t:=tint*r(.79,1.09)
			details.tri(p-d,p+d*1.36+U*.031,p+b,t,U)
			details.tri(p-d,p-b,p+d*1.36+U*.031,t.darkened(.12),U)
			details.tri(p-.12*d,p+b*1.24+U*.027,p+d*.96-b*.43,t,U)


func _riverside()->void:
	# All incidental marks stay on the dry bank and below a soldier's knee.
	# Sample after the main scatter so its deterministic layout never moves.
	for i in 110:
		var z:=r(-15.,15.)
		var basin:Vector4=Field.FORDS[kind]
		var side:float=-1. if i%2 else 1.
		var x:float=z*Field.SHEAR[kind]+side*(basin.y+r(.08,.4))
		if kind==4 and i%4<2:x=side*(basin.x-r(.09,.43))
		if Field.shore(kind,x,z)>.41 or Field.road(kind,Vector2(x,z)):continue
		if Field.ice(kind,Vector2(x,z)):continue
		var root:=pt(x,z,.018)
		var pale:=kind==1 or kind==5
		var blade:=LOW[kind].lerp(SOD[kind],r(.31,.85))
		if i%4==0:
			details.gem(root,Vector3(.134,.073,.086),STONE[kind].lerp(SOD[kind],.48),z,5)
		else:
			for j in 3:
				var a:=j*2.4+x
				var ray:=Vector3(cos(a),0.,sin(a))
				var fin:=ray.cross(U)*.046
				var tip:=root+ray*r(.06,.13)+U*r(.11,.27)
				details.tag=Vector2(0,2)
				details.tri(root-fin,root+fin,tip,blade,U)
				details.attrs[-1]=Vector2(.68,2.)
			details.tag=Vector2.ZERO
			if i%5==1:
				details.block(root+U*.115,Vector3(.076,.117,.094),IVORY if pale else GILT,z)
	for sign_x:float in [-1.,1.]:
		if kind==0:
			var root:=pt(4.78*sign_x,-15.8)
			var pole:=root+U*(5.3+.36*sign_x)
			land.shaft(root,pole,.083,.055,BRANCH,6)
			land.gem(pole+U*.035,Vector3(.134,.22,.135),GILT)
			for k in 2:
				_koi(pole-U*(.48+1.13*k),1.-.25*k,CINNABAR if (sign_x<0.)==(k==0) else Color("167494"))
		elif kind==4:
			var a:=Vector3(sign_x*10.,5.11,-17.59)
			var b:=Vector3(sign_x*18.7,5.68,-16.96)
			for base:Vector3 in [a,b]:
				land.shaft(base-U*5.93,base+U*.38,.071,.055,INK,6)
				land.gem(base+U*.45,Vector3(.169,.25,.178),GILT)
			var prev:=a
			for k in range(1,13):
				var f:=k/12.
				var pos:=a.lerp(b,f)-U*1.43*sin(PI*f)
				var tint:Color=[Color("007e88"),GILT,Color("cf442b"),IVORY][k%4]
				land.shaft(prev,pos,.035,.035,BRANCH,4,false)
				details.tag=Vector2(0,2)
				details.tri(prev,pos,prev.lerp(pos,.48)-U*.81,tint,Z)
				details.attrs[-1]=Vector2(2.35,2.)
				details.tag=Vector2.ZERO
				prev=pos

func _koi(top:Vector3,s:float,paint:Color)->void:
	# Hollow carp windsocks, held by the mouth and free to ripple at the tail.
	var mouth:=top+X*.55*s
	for k:float in [-1.,1.]:
		details.shaft(top,mouth+U*.31*s*k,.023,.018,ROPE,4,false)
	for i in 9:
		var a:=mouth+X*.253*s*i
		var width:=s*(.296+.041*sin(i*.53)-.016*i)
		var tint:=paint
		if i==0:tint=IVORY
		if i==3:tint=GILT
		if i==6 or i==8:tint=paint.darkened(.29)
		details.tag=Vector2(.028*i,13.)
		details.shaft(a-X*.025*s,a+X*.261*s,width,width-.012*s,tint,8,false,.94)
		if i==1:
			for k:float in [-1.,1.]:
				var pupil:=a+X*.163*s+U*.044*s+Z*width*k
				details.shaft(pupil,pupil+Z*.027*k,.111*s,.109*s,IVORY,7)
				details.shaft(pupil+Z*.027*k,pupil+Z*.044*k,.066*s,.065*s,INK,7)
		elif i in [4,5,7]:
			for k:float in [-1.,1.]:
				details.block(a+X*.16*s+Z*width*k,Vector3(.077,.129,.061)*s,IVORY)
	var fork:=mouth+X*2.23*s
	for k:float in [-1.,1.]:
		details.tri(fork-U*.19*s,fork+U*.19*s,fork+(X*.71+U*.39*k)*s,paint,Z)
		details.attrs[-1]=Vector2(.52,13.)
	details.tag=Vector2.ZERO

func _weather()->F:
	var air:=F.new()
	for i in [221,1100,383,317,241,594][kind]:
		var origin:=Vector3(r(-33.,26.),0.,r(-20.,21.))
		if absf(origin.z)<10. and absf(origin.x)<19. and ash.randf()>.48:
			continue
		var a:=r(0.,TAU)
		var sz:float=r(.68,1.36)*[.079,.045,.042,.053,.039,.041][kind]
		var span:=Vector3(sin(a),0,cos(a))*sz
		var y:=U*sz*r(.54,1.)
		var tint:=Color("ff6125").lerp(Color("ffc145"),ash.randf())
		if kind==1:
			tint=Color("f6fbff")
		elif kind==3:
			tint=Color("ecff92")
		elif kind==4:
			tint=Color("ffedb1")
		elif kind==5:
			tint=Color("abfaff")
		air.tag=Vector2(ash.randf(),0)
		air.tri(origin-span,origin+y,origin+span,tint,U)
		air.tri(origin-span,origin+span,origin-y,tint.darkened(.06),U)
	for i in 7:
		var o:=Vector3(r(-3.2,3.),r(-.61,.51),r(-1.8,1.8))
		var phase:=PI+r(-.14,.14)
		for side in [-1.,1.]:
			air.tag=Vector2(phase,2)
			air.tri(o+X*.36,o-X*.23,o+Z*.54*side,INK,U)
			air.tag=Vector2(phase,3)
			air.tri(o+Z*.97*side-X*.05,o+Z*.56*side+X*.04,o-X*.32,INK,U)
			air.attrs[air.attrs.size()-2]=Vector2(phase,2)
			air.attrs[air.attrs.size()-1]=Vector2(phase,2)
	if kind==1:
		for i in 33:
			var o:=Vector3(r(-34.,34.),0,r(-44.,-28.))
			air.tag=Vector2(ash.randf(),1)
			var s:=r(.23,.49)
			air.shaft(o,o+U*s*1.3,s*.62,s*.84,Color("ffb452"),5)
			air.shaft(o-U*.06,o+U*.05,s*.59,s*.64,CINNABAR,5)
			air.shaft(o+U*s*1.31,o+U*s*1.48,s*.88,s*.85,Color("ff6125"),5)
			air.shaft(o-U*s*.66,o-U*.058,s*.088,s*.077,Color("e99346"),4)
			air.block(o-U*s*.72,Vector3(.29,.21,.29)*s,Color("ffdd6d"))
	if kind==3:
		for side:float in [-1.,1.]:
			for j in 56:
				var p:=Vector3(side*10.21+r(-2.44,2.46),.26,r(-20.2,-18.45))
				var d:=r(.038,.114)
				air.tag=Vector2(ash.randf(),4.)
				air.tri(p-X*d,p+X*d,p+U*d*1.72,Color("aef9e6"))
	return air


func _rocks()->void:
	# Worn terraces and windbreak vegetation break up the cut-stone faces.
	for side in [-1.,1.]:
		for j in 35:
			var x:float=side*r(3.8,25.7)
			if absf(absf(x)-10.)<2.06:
				continue
			var z:=r(-17.08,-14.93)
			var o:=pt(x,z)
			var h:=r(.39,1.27)
			var stone:=Vector3(r(.41,1.18),h,r(.41,.96))
			var cap:=o+U*h*.82
			var c:=STONE[kind].lerp(ROAD[kind],r(.12,.38))
			land.gem(o,stone,c,r(0.,PI),6,.22)
			if j%4:
				land.gem(cap,stone*Vector3(.79,.26,.77),SOIL[kind].lerp(SOD[kind],ash.randf()),r(0.,PI),6)
			if j%3==0:
				_bush(cap,stone.x*.71,side>0 and j%2==0)
		for j in 21:
			var x:float=side*r(24.85,26.31)
			var z:=r(-14.5,14.46)
			var p:=pt(x,z)
			_bush(p,r(.51,1.02),j%3==0)
		for j in 11:
			_bush(pt(side*r(6.1,24.9),r(15.23,16.47)),r(.29,.81),j%2==0)

func _bush(o:Vector3,s:float,warm:bool)->void:
	var paint:=LOW[kind].lerp(SOD[kind],r(.3,.69))
	if warm:
		paint=Color("d53b16").lerp(Color("f9941f"),ash.randf())
	for k in 4:
		var p:=o+Vector3(cos(k*2.4),.51,sin(k*2.4))*.43*s
		var c:=paint.lerp(IVORY,.04*k)
		var size:=Vector3(.64,r(.33,.65),.61)*s
		land.tag=Vector2(.06,4)
		land.block(p,Vector3(size.x*1.61,size.y*1.54,size.z*1.08),c)
		land.block(p+U*.24*size.y,Vector3(size.x,size.y*1.45,size.z*1.48),c.lightened(.066))
		if kind==1:
			land.block(p+U*size.y*.71,size*Vector3(1.46,.63,1.37),SOD[kind])
		land.tag=Vector2.ZERO


func _landmarks()->void:
	if kind==1:
		# A winter ferry waits beyond lantern lines, surrounded by broken ice.
		_ferry(Vector3(1.4,WATER,-33.4),1.2)
		_ferry(Vector3(-28.1,WATER,29.4),.82)
		_ferry(Vector3(32.62,WATER,-3.77),.88)
		for i in 94:
			var a:=r(0.,TAU)
			var p:=Vector3(cos(a)*r(30.,49.),WATER,sin(a)*r(27.,42.))
			var w:=r(.46,2.25)
			details.tag=Vector2(a,12.)
			details.shaft(p-U*.29,p+U*.1,w*1.06,w,Color("95ccef"),6,true,.72,a)
			details.shaft(p+U*.1,p+U*.19,w,w*.96,Color("e1f7ff"),6,true,.72,a)
			details.tag=Vector2.ZERO
		for side in [-1.,1.]:
			_garland(Vector3(7.*side,4.89,-17.94),Vector3(17.77*side,4.56,-16.84),1.32,9)
			_garland(Vector3(25.23*side,4.43,-10.66),Vector3(25.21*side,4.21,2.48),1.49,8)
			for i in 17:
				var x:float=side*r(4.2,23.04)
				var p:=Vector3(x,r(-.34,-.06),17.84)
				p.z=17.2+sin(x*.91)*.36+sin(x*.49)*.32
				for j in 4:
					var q:=p+X*.18*j
					land.shaft(q,q-U*r(.24,1.11),r(.067,.13),0.,Color("b9ebff"),5)
	elif kind==2:
		for side in [-1.,1.]:
			_brazier(pt(side*6.91,-15.26),1.07)
			_brazier(pt(side*24.86,1.26),.97)
			_brazier(pt(side*7.82,15.83),.71)
			for i in 12:
				var z:float=side*(-18.13+i*3.54)
				var x:float=side*r(31.,40.)
				var p:=Vector3(x,WATER,z)
				var h:=r(1.35,6.36)
				var w:=r(.63,2.21)
				var point:Vector3=p+U*h+X*side*.59
				vast.shaft(p-U*.43,point,w*1.35,w*.67,ROCK[kind],6)
				vast.tag=Vector2(0,3)
				vast.shaft(point,point+U*.11,w*.67,w*.66,Color("ff8312"),6)
				vast.tag=Vector2.ZERO
				vast.shaft(point+U*.11,point+U*.88,w*.66,w*.49,STONE[kind],6)
	else:
		# Small vermilion banners in the garden, lacquered like the gate.
		for side in [-1.,1.]:
			_banner(pt(side*24.86,-3.04),1.,side)
			_banner(pt(side*24.73,9.26),.87,side)
			_banner(pt(side*18.16,-15.68),1.09,side)

func _banner(o:Vector3,s:float,side:float)->void:
	var top:=o+U*3.68*s
	var d:=Vector3(.95,0,.3*side)
	land.gem(o,Vector3(.44,.42,.45)*s,STONE[kind])
	land.shaft(o,top,.066*s,.061*s,BRANCH,6)
	land.gem(top,Vector3(.13,.23,.13)*s,GILT)
	var tip:=top-U*.36*s
	land.shaft(tip-d*.86*s,tip+d*.86*s,.044*s,.044*s,ROPE,5)
	var shade:=Color("ac252c") if side<0 else Color("116491")
	var prev:=tip
	for i in range(1,8):
		var p:=tip+Vector3(.09*sin(i*.66),-.335*i,.11+.16*cos(i*.74))*s
		land.tag=Vector2(.026*i,0)
		land.quad(prev-d*.57*s,prev+d*.57*s,p+d*.57*s,p-d*.57*s,shade if i!=6 else GILT)
		if i==3:
			land.shaft(p+Z*.13*s,p+Z*.156*s,.36*s,.36*s,GILT,7)
			land.shaft(p+Z*.158*s,p+Z*.168*s,.21*s,.21*s,shade,4)
		prev=p
	land.tag=Vector2.ZERO

func _garland(a:Vector3,b:Vector3,bow:float,count:int)->void:
	for p in [a,b]:
		land.shaft(p-U*4.35,p+U*.36,.081,.071,BRANCH,6)
		land.gem(p+U*.37,Vector3(.14,.21,.14),GILT,0.,5)
	var prev:=a
	for j in range(1,count+1):
		var t:=float(j)/count
		var q:=a.lerp(b,t)-U*bow*sin(PI*t)
		land.shaft(prev,q,.036,.036,BRANCH,5,false)
		if j<count:
			land.shaft(q-U*.19,q+U*.01,.073,.036,GILT,5)
			var bulb:=q-U*.51
			land.tag=Vector2(0,3)
			land.gem(bulb,Vector3(.27,.35,.27),Color("ff7d22") if j%2 else Color("ffcd63"),.2,8,.0)
			land.tag=Vector2.ZERO
			land.shaft(bulb-U*.34,bulb-U*.28,.13,.14,CINNABAR,6)
			land.shaft(bulb-U*.59,bulb-U*.34,.06,.036,CINNABAR,5)
		prev=q

func _ferry(o:Vector3,s:float)->void:
	# A battened sail on a pair of paper-thin panels, with a raised stem.
	vast.tag=Vector2(o.x,11.)
	vast.shaft(o-U*.54*s,o+U*.78*s,3.46*s,4.71*s,BRANCH,8,true,.29)
	vast.shaft(o+U*.79*s,o+U*.93*s,4.71*s,4.75*s,GILT,8,true,.29)
	vast.shaft(o+U*.91*s,o+U*1.14*s,4.73*s,4.59*s,INK,8,true,.29)
	for side in [-1.,1.]:
		var bow:Vector3=o+X*side*4.41*s+U*s
		vast.shaft(bow-X*side*.43*s,bow+Vector3(.52*side,1.09,0)*s,.39*s,.12*s,BRANCH,6)
		vast.gem(bow+Vector3(.52*side,1.09,0)*s,Vector3(.17,.23,.18)*s,GILT)
	for i in 2:
		var mast:=o+X*(-1.68+3.45*i)*s+U*.94*s
		var h:=5.92-2.*i
		vast.shaft(mast,mast+U*(h+1.2)*s,.124*s,.066*s,BRANCH,6)
		var left:=mast+Vector3(-1.24,.58,.23)*s
		var right:=mast+Vector3(1.83,.51,.23)*s
		for k in range(1,7):
			var t:=float(k)/6.
			var start:=mast+Vector3(-1.24+.52*t,.58+t*h,.23+.44*sin(PI*t))*s
			var end:=mast+Vector3(1.84-.51*t,.52+t*h,.23+.44*sin(PI*t))*s
			vast.quad(left,right,end,start,CINNABAR if i==0 else Color("e48031"))
			vast.shaft(start-X*.15*s,end+X*.15*s,.052*s,.052*s,BRANCH,5)
			left=start
			right=end
		vast.shaft(mast+U*(h+1.2)*s,o+Vector3(-3.9+i*8.,1.1,0)*s,.029*s,.029*s,BRANCH,5)
	vast.tag=Vector2.ZERO

func _moon_wheel(o:Vector3)->void:
	var center:=o+U*3.24
	var bronze:=Color("c16435")
	for side in [-1.,1.]:
		var root:Vector3=o+X*1.81*side
		land.shaft(root,root+U*1.26,1.18,.64,ROCK[kind],6)
		land.shaft(root+U*1.26,root+U*1.38,.67,.74,GILT,6)
	for i in 36:
		var a:=i*TAU/36.
		var b:=(i+1)*TAU/36.
		var start:=X*cos(a)+U*sin(a)
		var end:=X*cos(b)+U*sin(b)
		land.shaft(center+start*3.,center+end*3.,.34,.34,ROCK[kind],6)
		land.shaft(center+start*3.+Z*.32,center+end*3.+Z*.32,.13,.13,bronze,6)
		land.tag=Vector2(0,3)
		land.shaft(center+start*2.61,center+end*2.61,.093,.093,Color("ff821d"),6)
		land.tag=Vector2.ZERO
		if i%3==0:
			land.shaft(center+start*3.22,center+start*(4.01 if i%9 else 4.55),.24,.0,GILT,5)
			land.gem(center+start*3.+Z*.41,Vector3(.24,.24,.24),ROPE,a,5)
	for i in 3:
		var d:=i*TAU/3.+PI*.5
		var a:=X*cos(d)+U*sin(d)
		land.shaft(center+a*.57,center+a*2.69,.066,.066,GILT,6)
	land.shaft(center-Z*.32,center+Z*.34,.89,.88,bronze,8)
	land.shaft(center+Z*.34,center+Z*.51,.71,.71,INK,8)
	land.tag=Vector2(0,3)
	land.shaft(center+Z*.51,center+Z*.64,.41,.41,Color("ffb634"),4)
	land.tag=Vector2.ZERO
	_halo(center+Z*.82,1.11)

func _brazier(o:Vector3,s:float)->void:
	land.shaft(o-U*.04*s,o+U*.31*s,.77*s,.65*s,STONE[kind],8)
	land.shaft(o+U*.31*s,o+U*1.06*s,.52*s,.32*s,ROCK[kind],8)
	land.shaft(o+U*.96*s,o+U*1.48*s,.31*s,.77*s,INK,8)
	land.shaft(o+U*1.43*s,o+U*1.56*s,.77*s,.74*s,VEIN[kind],8)
	var center:=o+U*1.56*s
	for i in 8:
		var d:=Vector3(cos(i*PI*.25),0,sin(i*PI*.25))
		var pos:=center+d*.37*s
		land.tag=Vector2(.14 if i%2 else .23,3)
		land.shaft(pos,pos+U*r(.45,1.43)*s,.31*s,.0,Color("ff5e0a") if i%2 else Color("ffab24"),5)
	land.tag=Vector2(.11,3)
	land.shaft(center,center+U*1.53*s,.46*s,.0,Color("ffca61"),7)
	land.tag=Vector2.ZERO
	_halo(center+U*.36*s,s*1.26)




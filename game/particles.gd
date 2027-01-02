extends Node3D

const Seal=preload("res://game/sigil.gdshader")
const Field=preload("res://lands/field.gd")
const Island=preload("res://lands/island.gd")
const B=preload("res://sim/battle.gd")
const LIFE={"fuse":.52,"frost":.68,"drum":.91,"throw":.43,"grab":.29,"hook":.46,"dash":.27,"land":.35,"crash":.43,"repel":.54,"surge":1.04,"bell":1.72,"blast":.78,"heal":.62,"summon":1.06,"smash":.59,"charge":.54,"death":.59,"bolt":.28,"slash":.21}
const PRIMARY_SET={"smash":true,"bolt":true,"charge":true,"blast":true,"summon":true,"grab":true,"throw":true,"frost":true,"hook":true,"bell":true,"dash":true,"fuse":true,"drum":true,"crash":true,"repel":true,"surge":true}
const KEY_SET={"bell":true,"surge":true}
const DIRECTED_SET={"repel":true,"throw":true,"grab":true,"hook":true,"charge":true,"smash":true,"bell":true,"surge":true}
const KEEP_SET={"repel":true,"throw":true,"grab":true}
const MID_SET={"bolt":true,"hook":true,"frost":true}
const ANCHOR_P_SET={"hook":true,"heal":true,"grab":true,"bolt":true,"throw":true}
const ANCHOR_S_SET={"hook":true,"heal":true,"grab":true,"throw":true}
const WET_SET={"land":true,"crash":true,"blast":true,"smash":true,"charge":true,"bolt":true}
const DENSE_CAPS={"crash":6,"summon":12,"blast":9,"repel":4}
const SHADE=[Color("9c2e20"),Color("124797")]
const TC=[Color("ff5735"),Color("24daff")]
const LIGHT_STONE=Color("eacc98")
const GOLD=Color("ffd474")
const C_SEA=Color("289eb8")
const C_CAP=Color("99f5e4")
const C_ARROW_SHAFT=Color("593224")
const C_ARROW_TIP=Color("ffc75a")
const C_MORTAR_TAIL=Color("e95512")
const C_MORTAR_CORE=Color("562731")
const C_MORTAR_GLINT=Color("ffc04e")
const C_BOLT_OUTER=Color("6530ee")
const C_BOLT_INNER=Color("a3dfff")
const C_BOLT_FORK=Color("77e7ff")
const C_BOLT_SPARK=Color("7ddaff")
const C_BOLT_WET=Color("a9e7ff")
const C_BLAST_HOOP=Color("fa6217")
const C_BLAST_FIRE=Color("ff7622")
const C_BLAST_SPARK=Color("ffb743")
const C_DEBRIS_ROCK=Color("ad7145")
const C_DEBRIS_FIRE=Color("df4211")
const C_BLOCK_EDGE=Color("99cdec")
const C_HEAL_MINT=Color("6ae597")
const C_ICE_BRIGHT=Color("8fe7ff")
const C_ICE_DEEP=Color("3487ce")
const C_BRACE_LIGHT=Color("84cedf")
const C_BRACE_CHIP=Color("b6f0ff")
const C_CRASH_FLASH=Color("fff4c4")
const C_LAND_SHADE=Color("ab713f")
const C_SNOW_GRIT=Color("b9dbff")
const C_SNOW_SHADE=Color("588fcf")
const C_FISSURE_ICE=Color("1e314b")
const C_FISSURE_EARTH=Color("65382f")
const C_GLINT_ICE=Color("c2f7ff")
const C_GLINT_EARTH=Color("ffd775")
const C_ROPE_DARK=Color("321d2b")
const C_ROPE_LIGHT=Color("c48442")
const C_HOOK_DARK=Color("342239")
const C_THROW_DUST=Color("d79642")
const C_PARRY_HOT=Color("fff7cd")
const UP=Vector3.UP
var bell:=preload("res://game/tide_bell.gd").new()
var ink:=StandardMaterial3D.new()
var strokes:=ImmediateMesh.new()
var glint:=MeshInstance3D.new()
var seal:=MeshInstance3D.new()
var sig:=ShaderMaterial.new()
var heights:Callable
var bursts:Array=[]
var eye:Vector3
var count:=0
var limit:=135
var dense:=false
var seen_at:=-1.
var seen_focus:=-2
var seen_eye:=Vector3.INF
var seen_forward:=Vector3.INF
var seen_fov:=-1.
var seen_size:=Vector2.ZERO
var visible_fx:Dictionary={}
var _screen:Dictionary={}
var _cells:Dictionary={}
var _lens:Camera3D
var _size:Vector2
var _depth:Vector3
var _unit_size:float
var _rendered:int
var _map:int
var _actors:Array
var _high_tide:bool
var _right:Vector3
var _up:Vector3
var _mid:Vector2
var _perspective:=false
var _seen_preview:=-1
var _seen_side:=-1
var _seen_budget:=-1
var _fast_region:=-1
var _hgrid:=PackedFloat32Array()

func _ready() -> void:
	add_child(bell)
	ink.vertex_color_use_as_albedo=true
	ink.vertex_color_is_srgb=true
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	ink.render_priority=3
	glint.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.mesh=strokes
	add_child(glint)
	seal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sig.shader=Seal
	seal.material_override=sig
	add_child(seal)

func ground(pos:Vector2,h:float=0.) -> Vector3:
	var y:float=Island.sample_grid(_hgrid,pos.x,pos.y) if _fast_region>=0 and not _hgrid.is_empty() else (Island.height_at(_fast_region,pos.x,pos.y) if _fast_region>=0 else heights.call(pos.x,pos.y))
	return Vector3(pos.x,y+h,pos.y)

var seal_meshes:Dictionary={}

func prepare(h:Callable,region:int=-1) -> void:
	heights=h
	_fast_region=region if region>=0 and region<Field.FORDS.size() else -1
	_hgrid=Island.height_grid(_fast_region) if _fast_region>=0 else PackedFloat32Array()
	_seen_side=-1
	if region>=0 and seal_meshes.has(region):
		seal.mesh=seal_meshes[region]
		return
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 23:
		for j in 23:
			var uv:=Vector2(i,j)/22.
			st.set_uv(uv)
			st.add_vertex(ground((uv-Vector2(.5,.5))*9.,.052))
	for i in 22:
		for j in 22:
			for corner in [0,23,24,24,1,0]:st.add_index(i*23+j+corner)
	seal.mesh=st.commit()
	if region>=0:seal_meshes[region]=seal.mesh

func clear() -> void:
	seen_at=-1.
	_seen_side=-1
	count=0
	_actors=[]
	visible_fx.clear()
	bell.start=-5.
	bell.visible=false
	bursts.clear()
	strokes.clear_surfaces()

func add_event(e:Dictionary,time:float) -> void:
	var etype:String=e.type
	if etype=="bell":bell.play(time,e.team)
	if etype=="tide" or etype=="order" or (etype=="shoot" and e.kind!=5):return
	var major:bool=PRIMARY_SET.has(etype)
	if not major and bursts.size()>=(min(48,limit) if dense else limit):return
	if KEY_SET.has(etype):
		# A replay seek or simultaneous summons must never bury a decisive cue.
		for i in range(bursts.size()-1,-1,-1):
			if bursts[i][0]==etype:bursts.remove_at(i)
	if bursts.size()>=limit*2:
		var drop:=0
		# Preserve both global cues and the first few contacts even if a
		# volley overflows the queue in a single fixed step.
		while drop<bursts.size()-1:
			var tag:String=bursts[drop][0]
			if not KEY_SET.has(tag) and (drop>=5 or not KEEP_SET.has(tag)):break
			drop+=1
		bursts.remove_at(drop)
	var life:float=LIFE.get(etype,.34)
	if etype=="land" and e.value>=5. and not dense:life=.56
	var p:=ground(e.pos)
	var start:=p if e.pos==e.from_pos else ground(e.from_pos)
	var layer:=0 if DIRECTED_SET.has(etype) else (1 if major else 2)
	bursts.append([etype,p,start,e.team,time,life,e.value,float(count%953),e.kind,e.get("actor",-1),e.get("victim",-1),layer])
	seen_at=-1.
	count+=1

# Resolve current anchors after a pull or a grab. Older events without IDs
# still draw at their recorded positions.
func anchor(id:int,fallback:Vector3)->Vector3:
	if id<0 or id>=_actors.size():return fallback
	var u:B.Unit=_actors[id]
	return ground(u.pos,u.lift)

# Project the origin and budget its approximate area in screen space. A
# second grid in metres keeps neighbours grouped during an orbit or a zoom.
func reserve(p:Vector3,kind:String,layer:int)->bool:
	var relative:=p-eye
	var depth:=relative.dot(_depth)
	if depth<.55:return false
	var span:=_unit_size/depth
	var q:=_mid+Vector2(relative.dot(_right),-relative.dot(_up))*span if _perspective else _lens.unproject_position(p)/_size.y
	var margin:=minf(.32,span*(3. if layer==0 else 1.3))
	if q.x < -margin or q.y < -margin or q.x>_size.x/_size.y+margin or q.y>1.+margin:return false
	var cell:=Vector3i(floori(q.x*8.),floori(q.y*8.),layer)
	var cost:=clampi(ceili(span*span*92.),1,3)
	var used:int=_screen.get(cell,0)
	if used>0 and used+cost>(2 if dense or layer==2 else 4):return false
	if layer<2:
		# An open summoning crest should never suppress all impacts below it.
		var coord:=Vector3i(floori(p.x*.48),floori(p.z*.48),2 if kind=="summon" else layer)
		var n:int=_cells.get(coord,0)
		if n>=(1 if dense else 3):return false
		_cells[coord]=n+1
	_screen[cell]=used+cost
	visible_fx[kind]=visible_fx.get(kind,0)+1
	return true

func draw_bursts(at:float)->void:
	for i in range(bursts.size()-1,-1,-1):
		if at-bursts[i][4]>=bursts[i][5]:bursts.remove_at(i)
	_rendered=0
	var cap:=mini(limit,43 if dense else 78)
	for layer in 3:
		for b:Array in bursts:
			if b[11]!=layer:continue
			var tag:String=b[0]
			if not KEY_SET.has(tag):
				if _rendered>=cap:
					if layer==0:continue
					return
				if dense and DENSE_CAPS.has(tag) and visible_fx.get(tag,0)>=DENSE_CAPS[tag]:continue
				var center:Vector3=b[1]+UP*.85
				if MID_SET.has(tag):center=center.lerp(b[2]+UP*.85,.36)
				if not reserve(center,tag,1 if layer==2 else 0):continue
				_rendered+=1
			else:visible_fx[tag]=1
			effect(b,maxf(0.,at-b[4]))

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color) -> void:
	strokes.surface_set_color(tint)
	strokes.surface_add_vertex(a)
	strokes.surface_add_vertex(b)
	strokes.surface_add_vertex(c)

func line(a:Vector3,b:Vector3,w:float,tint:Color,taper:float=1.) -> void:
	var normal:=(b-a).cross(eye-a).normalized()*w
	tri(a-normal,a+normal,b+normal*taper,tint)
	if taper>.01:tri(a-normal,b+normal*taper,b-normal*taper,tint)

func hoop(center:Vector3,r:float,width:float,tint:Color,n:=28) -> void:
	var v:=Vector3(r,0.,0.)
	for i in range(1,n+1):
		var a:=TAU*i/n
		var u:=Vector3(cos(a)*r,0,sin(a)*r)
		line(center+v,center+u,width,tint)
		v=u

func shower(p:Vector3,n:int,u:float,tint:Color,phase:float,d:float) -> void:
	for i in n:
		var a:=i*2.4+phase
		var v:=Vector3(cos(a),.6+1.4*absf(sin(a*3.22))-u*1.6,sin(a))*d*(.4+.7*absf(sin(a*5.09)))
		var pt:=p+v*u
		line(pt,pt+v*.13,(1.-u)*(.017 if dense else .035)*minf(2.1,d),tint,0.)

# Eight-point lit fragments. Tint the three visible faces separately.
func chip(p:Vector3,r:float,c:Color)->void:
	if r<.003:return
	var dx:=Vector3.RIGHT*r*(-1. if p.x>eye.x else 1.)
	var dz:=Vector3.BACK*r*(-1. if p.z>eye.z else 1.)
	var high:=p+UP*r
	var low:=p-UP*r
	tri(high+dx+dz,high-dx+dz,high+dx-dz,c.lightened(.23))
	tri(high-dx-dz,high-dx+dz,high+dx-dz,c.lightened(.23))
	tri(high+dx+dz,high-dx+dz,low+dx+dz,c)
	tri(low-dx+dz,high-dx+dz,low+dx+dz,c)
	tri(high+dx+dz,high+dx-dz,low+dx+dz,c.darkened(.24))
	tri(low+dx-dz,high+dx-dz,low+dx+dz,c.darkened(.24))

func chips(p:Vector3,phase:float,t:float,amount:int,speed:float,base:Color,accent:Color)->void:
	for i in amount:
		var a:=phase+2.4*i
		var h:=absf(sin(a*15.))
		var v:=Vector3(sin(a),.0,cos(a))*(.6+.6*h)
		var point:=p+(v*t+UP*(t*(2.2+h*1.5)-3.4*t*t))*speed
		if point.y<p.y-.12:continue
		chip(point,(.043+.066*h)*(1.-t),base if i%3 else accent)

func ripple(p:Vector3,r:float,t:float,c:Color,n:int)->void:
	var angle:=TAU/n
	var inner:=r*(1.-(1.-t)*(1.-t))
	for i in n:
		var a:=i*angle
		var b:=a+angle*.81
		var v:=Vector3(cos(a),0.,sin(a))
		var w:=Vector3(cos(b),0.,sin(b))
		var outer:=inner+(.12+.08*sin(7.*i))*(1.-t)
		tri(p+v*inner,p+v*outer,p+w*inner,c)
		tri(p+w*inner,p+w*outer,p+v*outer,c)

func blade(p:Vector3,forward:Vector3,t:float,col:Color,h:float)->void:
	var v:=forward.normalized()
	var across:=v.cross(UP)
	var a:=p-v*.95
	var last:=a
	var edge:=a
	for i in 9:
		var f:=i/8.
		var theta:float=(f-.62)*1.77+(t-.4)*1.75
		var point:=v*cos(theta)+across*sin(theta)
		var next:=a+point*1.13+UP*(.5-f+.29-t*.65)*h
		var tip:=next-point*maxf(.015,sin(f*PI)*.275*(1.-t))
		if i:
			tri(edge,last,next,col)
			tri(edge,tip,next,col)
			line(last,next,.016*(1.-t),Color(GOLD,1.-t))
		last=next
		edge=tip

# Short sections of a vortex. The ends taper to keep the middle readable.
func curl(p:Vector3,r:float,a:float,span:float,rise:float,w:float,c:Color,n:=8)->void:
	var from:=p+Vector3(cos(a)*r,0.,sin(a)*r)
	for i in range(1,n+1):
		var f:=i/float(n)
		var angle:=a+f*span
		var to:=p+Vector3(cos(angle)*r,rise*f,sin(angle)*r)
		line(from,to,w*(.15+.85*sin(PI*(f-.5/n))),c,.0 if i==n else 1.)
		from=to

func spray(p:Vector3,t:float,phase:float,amp:float,detail:bool)->void:
	var dim:=1.-t
	var sea:=Color(C_SEA,dim*.81)
	var cap:=Color(C_CAP,dim)
	var swell:=amp*(1.13 if _high_tide else .89)
	ripple(p+UP*.086,swell*1.12,t,cap,12)
	for i in (8 if detail else 4):
		var a:=phase+2.4*i
		var dir:=Vector3(cos(a),0.,sin(a))
		var v:=dir.cross(UP)
		var wave:=dir*swell*t
		var top:=p+wave+UP*(.11+swell*(2.3+sin(3.7*a))*t*dim)
		var bottom:=p+wave*.77+UP*.06
		tri(bottom-v*.23,bottom+v*.23,top,sea)
		tri(top-v*.056,top+v*.04,bottom-v*.14,cap)
		if detail:chip(top+wave*.22+UP*.27*t,.065*dim,cap)

func shards(p:Vector3,t:float,phase:float,scale_:float,c:Color,accent:Color)->void:
	# Irregular cut fragments tumble in the plane of their flight.
	for j in 7:
		var a:=j*2.399+phase
		var h:=.64+.35*sin(a*4.11)
		var dir:=Vector3(sin(a),0.,cos(a))
		var spin:=a+t*(5.+6.*h)
		var r:=minf(1.5,scale_)*(.055+.084*h)*(1.-t)
		var q:=p+dir*(.23+t*(.69+h)*scale_)+UP*t*(3.2+1.3*h-4.3*t)*minf(scale_,1.52)
		if q.y<p.y-.12:continue
		var axis:=(dir*sin(spin)+UP*cos(spin))*r
		var face:=dir.cross(UP)*r
		var third:=axis.cross(face).normalized()*r
		var tip:=q+axis*1.6
		tri(tip,q+face,q+third,accent)
		tri(tip,q-face,q+third,c)
		tri(q-axis,q+face,q+third,c.darkened(.19))
		tri(q-axis,q-face,q+third,c)

func trail(sim:B)->void:
	var room:=24 if dense else 33
	if sim.has_summary:
		var all_u:=sim.units
		var t_uids:=sim.trail_uids
		for k in t_uids.size():
			var uid:=t_uids[k]
			if uid<0 or uid>=all_u.size():continue
			var u:B.Unit=all_u[uid]
			if u.hp<=0. and u.dead_time>1.:continue
			if u.lift>.24 or u.charging:
				var foot:=ground(u.pos,.15)
				if not reserve(foot+UP*(u.lift+.6),"trail",3):continue
				var tint:=Color(TC[u.team],.47)
				if u.lift>.24:
					var height:float=u.lift
					var travel:Vector2=(u.shove+u.vel).limit_length(13.)
					var v:=Vector3(travel.x,u.rise,travel.y)
					var top:=foot+UP*(height+.5)
					var end:=top-v*.108-UP*.105
					if v.length_squared()>6.:
						line(top,end,.135,tint,.0)
						line(top+UP*.21,end-v*.035,.047,Color(GOLD,.68),.0)
					if not dense:hoop(foot,.44,.039,Color(.12,.14,.18,.46),10)
				elif u.charging:
					var back:=Vector3(-u.dir.x,0.,-u.dir.y)
					for s in [-1.,1.]:
						var flag:Vector3=foot+back.cross(UP)*s*.43+UP*.62
						line(flag,flag+back*1.69,.092,tint,.0)
				room-=1
				if room<=0:break
		return
	for u:B.Unit in sim.units:
		if u.hp<=0. and u.dead_time>1.:continue
		if u.lift>.24 or u.charging:
			var foot:=ground(u.pos,.15)
			if not reserve(foot+UP*(u.lift+.6),"trail",3):continue
			var tint:=Color(TC[u.team],.47)
			if u.lift>.24:
				var height:float=u.lift
				var travel:Vector2=(u.shove+u.vel).limit_length(13.)
				var v:=Vector3(travel.x,u.rise,travel.y)
				var top:=foot+UP*(height+.5)
				var end:=top-v*.108-UP*.105
				if v.length_squared()>6.:
					line(top,end,.135,tint,.0)
					line(top+UP*.21,end-v*.035,.047,Color(GOLD,.68),.0)
				if not dense:hoop(foot,.44,.039,Color(.12,.14,.18,.46),10)
			elif u.charging:
				var back:=Vector3(-u.dir.x,0.,-u.dir.y)
				for s in [-1.,1.]:
					var flag:Vector3=foot+back.cross(UP)*s*.43+UP*.62
					line(flag,flag+back*1.69,.092,tint,.0)
			room-=1
			if room<=0:break

# Hinged water facets follow the real terrain. Two open spiral wakes convey
# push vs gather even from an oblique shot. Nothing spans the entire disk.
func breaker(p:Vector3,t:float,outward:bool,accent:Color,shadow:Color)->void:
	var sign_:float=1. if outward else -1.
	var motion:=minf(1.,t*1.24)
	var u:=motion*(1.77-.77*motion) if outward else motion*(.42+.58*motion)
	var travel:=u if outward else 1.-u
	var dim:=1.-smoothstep(.54,1.,t)
	var peak:=sin(PI*motion)
	var swell:=.18+.96*peak
	var r:=lerpf(.41,B.SURGE_RADIUS,travel)
	var roll:=t*sign_*.93
	var teal:=Color("03508a",.71*dim)
	var white:=Color("ddffff",.98*dim)
	var aqua:=Color("59f6ff",.75*dim)
	var banner:=Color("ffd983" if outward else "98ffdf",.96*dim)
	var body:=Color(shadow,.75*dim)
	var count_:=32 if limit==48 else 48
	var edge_ok:=false
	var ot:=p
	var ob:=p
	var oc:=p
	if not outward and t>.52:
		var a0:=smoothstep(.52,.92,t)
		var glow:=Color("fdf0ba",dim)
		for j in 6:
			var a1:=TAU*j/6.+t
			curl(p+UP*(.24+.26*a0),1.05+1.63*a0,a1,.67,.28,.085*dim,glow)
			chip(p+Vector3(cos(a1),.52+1.26*sin(a0*PI),sin(a1))*1.46,.105*dim,aqua)
	var center:=Vector2(p.x,p.z)
	for i in count_+1:
		var a:=TAU*i/count_+roll
		var spoke:=Vector3(cos(a),.0,sin(a))
		var push:=spoke*sign_
		var lobe:=.5+.5*cos(a*8.-roll*14.)
		var curl_height:=swell*(.19+.58*lobe)
		var along:=r+.10*peak*sin(a*12.-roll*21.)
		var point:=center+Vector2(spoke.x,spoke.z)*along
		var inside:=absf(point.x)<26.3 and absf(point.y)<16.68 and absf(point.x)+absf(point.y)<40.49
		var q:=ground(point,.11)
		var crest:=q+UP*curl_height+push*(.074+.21*peak)
		var back:=q-push*(.26+.49*peak)
		var toe:=q+push*.17
		if inside and edge_ok:
			tri(ob,back,oc,teal)
			tri(oc,back,crest,teal)
			tri(oc,crest,ot,Color(accent,.27*dim))
			tri(ot,crest,toe,Color(accent,.27*dim))
			line(oc,crest,.076*dim,body)
			line(oc+UP*.033,crest+UP*.033,.041*dim,white if lobe>.51 else aqua)
			if i%4<2:line(ob,back,.046*dim,banner)
			if i%(count_/8)==0:
				var side:=spoke.cross(UP)
				var head:=crest+push*(.24+peak*.44)+UP*.085
				line(crest+side*.32,head,.082*dim,banner,.41)
				line(crest-side*.32,head,.082*dim,banner,.41)
				if peak>.08:
					chip(crest+push*.2+UP*(peak*.54),.082*peak,white)
					chip(crest-push*.24+side*.18+UP*(peak*.95),.058*peak,aqua)
		oc=crest
		ob=back
		ot=toe
		edge_ok=inside
	var flash:=t*2.67 if outward else (t-.57)*2.34
	if flash>=0. and flash<1.:
		spray(p,flash,roll,1.42,limit>48)
		shower(p+UP*.21,8,flash,Color(GOLD,1.-flash),roll,1.68)

# A glancing flash on the shield plane, then two independent streams of
# sparks to the departing body. Do not cover the shield bearer's face.
func parry(p:Vector3,src:Vector3,t:float,accent:Color,shadow:Color,force:float,phase:float,detail:bool)->void:
	var out:=Vector3(p.x-src.x,.0,p.z-src.z).normalized()
	if out.is_zero_approx():out=Vector3.RIGHT
	var across:=out.cross(UP)
	var dim:=1.-t
	var rush:=t*(2.-t)
	var spread:=clampf(force*.12,.67,1.37)
	var origin:=p+UP*.97
	var face:=origin+out*(.08+.17*rush)
	var r:=.4+.38*rush
	var gold:=Color(GOLD,dim)
	var welt:=Color(accent,dim)
	var hot:=Color(C_PARRY_HOT,dim)
	var last:=face+UP*r
	for i in range(1,9):
		var a:=TAU*i/8.
		var next:=face+(UP*cos(a)+across*sin(a))*r
		line(last,next,.099*dim,shadow)
		line(last+out*.015,next+out*.015,.05*dim,hot)
		if detail:tri(face,last,next,Color(accent,.22*dim*dim))
		last=next
	for s:float in [-1.,1.]:
		var end:=face+across*s*.48
		var tip:=end+out*(.35+1.27*rush)*spread+UP*(.12+.53*t)
		line(end,tip,.123*dim,welt,0.)
		line(end+UP*.06,tip+UP*.07,.043*dim,hot,0.)
		if detail:chip(tip,.075*dim,gold)
	shower(origin,5,t,hot,phase,1.41)
	if detail:shards(p+UP*.19,t,phase,spread,welt,gold)

func effect(b:Array,age:float) -> void:
	var tag:String=b[0]
	var p:Vector3=b[1]
	var src:Vector3=b[2]
	if ANCHOR_P_SET.has(tag):p=anchor(b[10],p)
	if ANCHOR_S_SET.has(tag):src=anchor(b[9],src)
	if tag=="fuse":p=anchor(b[9],p)
	var t:=age/float(b[5])
	var dim:=1.-t
	var color:Color=TC[b[3]]
	var base:=p+UP*.88
	var phase:float=b[7]
	var fg:=Color(GOLD,dim)
	var near_detail:=limit>48 and eye.distance_squared_to(p)<(88. if dense else 440.)
	var dark:=Color(SHADE[b[3]],dim)
	var wet:bool=WET_SET.has(tag) and Field.wet(_map,Vector2(p.x,p.z))
	match tag:
		"surge":
			breaker(p,t,b[6]>0.,color,dark)
		"repel":
			parry(p,src,t,color,dark,b[6],phase,near_detail)
		"dash","throw","hook","grab":
			var points:=src+UP*1.02
			var offset:=base-points
			if b[0]=="grab":
				for s:float in [-1.,1.]:
					var claw:=offset.normalized().cross(UP)*s
					var grip:=base+claw*(.57+.34*dim)
					line(grip+UP*.23,grip,.051,Color(color,dim))
					line(grip,grip-claw*.26,.051,fg,0.)
			elif b[0]=="hook":
				# Run the rope from the forward coil to the target's front
				# shoulder. Keep the crook outside a broad turtle shield.
				var forward:=Vector3(offset.x,.0,offset.z).normalized()
				points+=forward*.44+forward.cross(UP)*.41-UP*.24
				offset=base-points
				var reach:=clampf(minf(t*9.,(1.-t)*2.65),0.,1.)
				var inset:=minf(.84,offset.length()*.48)
				var anchor:=points+offset*reach-offset.normalized()*inset*reach+UP*.11*reach
				var dir:=(anchor-points).normalized()
				var prev:=points
				for j in range(1,10):
					var next:=points.lerp(anchor,j/9.)+UP*(.36*sin(PI*j/9.)*sin(t*TAU))
					line(prev,next,.052,C_ROPE_DARK)
					line(prev+UP*.027,next+UP*.027,.023,C_ROPE_LIGHT)
					if j%2==0:chip(next,.06,color if j==6 else GOLD)
					prev=next
				var lateral:=(dir.cross(UP)+UP*.76).normalized()*.28
				var hook:=[anchor-dir*.33,anchor+dir*.07,anchor+dir*.24+lateral*.6,anchor+dir*.16+lateral*1.22,anchor-dir*.13+lateral*1.29,anchor-dir*.26+lateral*.8]
				for j in range(1,hook.size()):
					var tapered:=0. if j==5 else 1.
					line(hook[j-1],hook[j],.112,C_HOOK_DARK,tapered)
					line(hook[j-1],hook[j],.068,GOLD if j>=3 else color,tapered)
				chip(anchor-dir*.34,.107,color)
			elif b[0]=="throw":
				var throw_dir:=Vector3(offset.x,0.,offset.z).normalized()
				var side:=throw_dir.cross(UP)
				for s:float in [-1.,1.]:
					var last:=points
					for j in range(1,10):
						var u:=j/9.
						var a:=points.lerp(base,u)+side*s*(.65+.21*t)+UP*(1.19*sin(PI*u))
						if j>1:line(last,a,.062*dim*sin(PI*u),fg if s>0. else Color(color,dim))
						last=a
				chips(src+UP*.18,phase,t,4,1.7,C_THROW_DUST,LIGHT_STONE)
			else:
				line(points+UP*.21,base,.14*dim,Color(color,dim*.81),.0)
				blade(base,offset,t,Color(color,dim),-.9)
				blade(base,offset,t,Color(GOLD,dim),.93)
		"brace":
			var v:=(base-src-UP*.88).normalized()
			var shield:=v.cross(UP)*.5
			line(src+UP*.85,base,.075*dim,Color(color,dim))
			line(base-shield,base+shield,.096*dim,Color(C_BRACE_LIGHT,dim))
			chip(base,.14*dim,Color(C_BRACE_CHIP,dim))
		"frost":
			var front:=(p-src).normalized()
			var span:=front.cross(UP)
			var ice:=Color(C_ICE_BRIGHT,dim)
			var wave:float=b[6]*(1.-dim*dim)
			var teeth:=10 if near_detail else 6
			for j in range(teeth+1):
				var a:=j/float(teeth)*1.63-.815
				var v:=front*cos(a)+span*sin(a)
				var edge:=src+UP*.19+v*wave
				var rise:=(.24+.84*absf(sin(5.*a+phase)))*sin(PI*t)*(1. if near_detail else .58)
				var tip:=edge+UP*rise+v*.28
				var facet:=edge-span*.17
				tri(edge-v*1.17,facet,tip,Color(C_ICE_DEEP,dim*.77))
				tri(facet,edge+span*.17,tip,ice)
				line(edge-v*.74,tip,.04,Color(color,dim),.0)
				if near_detail:chip(tip+UP*.17,.055*dim,ice)
		"fuse":
			var center:=base+UP*.93
			chip(center,.117+.05*sin(t*29.),Color(2.2,.34,.065))
			shower(center,5,fmod(t*3.,1.),fg,phase,.67)
		"drum":
			ripple(p+UP*.2,b[6],t,Color(color,dim*.8),24)
			hoop(base+UP*.25,1.58*t+.21,.068*dim,fg,17)
			chips(base,phase,t,6,1.09,GOLD,color)
		"crash":
			# A short directional fan distinguishes a secondary collision
			# from a landing. Sparks follow the line of incoming momentum.
			var front:=Vector3(p.x-src.x,0,p.z-src.z).normalized()
			var side:=front.cross(UP)
			var force:=clampf(b[6]*.15,.7,1.55)
			var rush:=t*(2.-t)
			var contact:=base-front*.42
			var flash:=Color(C_CRASH_FLASH,dim)
			for j in range(-1,2):
				var ray:=front*(.49+.84*rush)+side*j*(.16+.77*rush)+UP*(.24+.36*sin(PI*t)+.13*j)
				var tip:=contact+ray*force
				line(contact+ray*.23,tip,.089*dim,Color(color,.92*dim),0.)
				line(contact+ray*.11+UP*.017,tip+UP*.041,.036*dim,flash,0.)
			if near_detail:
				var ring:=contact+front*rush*.83
				for j in 2:
					var v:=side*(1. if j else -1.)
					line(ring+UP*.43,ring+v*.47,.047*dim,fg)
					line(ring+v*.47,ring-UP*.43,.047*dim,fg)
				shards(contact-UP*.37,t,phase,force,Color(color,dim),fg)
				if wet:spray(p,t,phase,force*.8,false)
		"land":
			var shade:=Color(C_LAND_SHADE,dim)
			var amp:=clampf(b[6]*.18,.75,1.74)
			if wet:spray(p,t,phase,amp,near_detail)
			else:
				var snow:=_map==1 or Field.ice(_map,Vector2(p.x,p.z))
				var grit:=Color(C_SNOW_GRIT,dim) if snow else Color(LIGHT_STONE,dim)
				if snow:shade=Color(C_SNOW_SHADE,dim)
				ripple(p+UP*.14,amp,t,grit,13)
				if near_detail:shards(p+UP*.11,t,phase,amp,shade,grit)
				else:chips(p+UP*.11,phase,t,3,amp,shade,grit)
			if near_detail and not wet and b[6]>=5.:
				# Radial fractures catch light after the body hits the ice.
				var is_cold:=_map==1 or _map==5
				var glint:=Color(C_GLINT_ICE if is_cold else C_GLINT_EARTH,dim*.92)
				var fissure:=Color(C_FISSURE_ICE if is_cold else C_FISSURE_EARTH,dim*.8)
				var reach:=amp*minf(1.,t*4.2)
				for j in 7:
					var a:=phase+j*.897
					var v:=Vector3(cos(a),0,sin(a))
					var hit:=p+UP*.086
					var split:=hit+v*reach*.77
					var tip:=split+(v+v.cross(UP)*.64)*reach*(.29+.16*(j%2))
					var offset:=v.cross(UP)*.026+UP*.008
					line(hit+v*.27,split,.073*dim,fissure,.56)
					line(split,tip,.061*dim,fissure,.08)
					line(hit+v*.27+offset,split+offset,.038*dim,glint,.45)
					line(split+offset,tip+offset,.025*dim,glint,.08)
				for j in 4:curl(p+UP*.135,reach*1.16,j*PI*.5+.14*t,1.06,.0,.051*dim,glint,5)
		"slash","block","shoot":
			var edge:=Color(C_BLOCK_EDGE,dim) if tag=="block" else fg
			shower(base,3 if dense else 5,t,edge,phase,.95)
			if tag=="block":
				chips(base,phase,t,3,.75,fg,edge)
				if near_detail:
					var outward:=(src-p).normalized()
					var lateral:=outward.cross(UP)
					var guard:=base+outward*.38
					for i in 6:
						var f:=TAU*i/6.
						line(guard+(UP*cos(f)+lateral*sin(f))*.54,guard+(UP*cos(f+PI/3.)+lateral*sin(f+PI/3.))*.54,.039*dim,edge)
			elif near_detail and tag=="slash" and b[8]!=2 and b[8]!=15:
				if b[8]!=1:
					blade(base,(p-src).normalized(),t,Color(color,.62*dim),1. if int(phase)%2 else -1.)
				else:
					var lunge:=(p-src).normalized()
					line(base-lunge*.96,base+lunge*.33,.079*dim,Color(color,dim),0.)
					line(base-lunge*.77,base+lunge*.48,.03*dim,fg,0.)
			var side:=(p-src).normalized().cross(UP)
			var tip:=base+side*(t*1.3-.45)+UP*(.33-t*.7)
			line(tip,tip-side*.78+UP*.26,.051*dim,edge,.03)
		"blast","smash","charge":
			var radius:=clampf(b[6],1.2,3.)
			var out:=1.-pow(1.-t,3.)
			var at:=p+UP*.21
			ripple(at,radius,t,fg,18)
			var debris:=Color(C_DEBRIS_ROCK,dim) if tag!="blast" else Color(C_DEBRIS_FIRE,dim)
			if wet:spray(p,t,phase,radius*.76,near_detail)
			if near_detail:
				shards(at,t,phase,radius*.84,debris,fg)
				for i in 6:
					curl(at,radius*out+.05,i*PI/3.+t,.76,.05,.066*dim,Color(color,dim),5)
			else:chips(at,phase,t,4,radius*.96,debris,fg)
			if tag=="blast":
				hoop(at+UP*.33,radius*out*.68,.105*dim,Color(C_BLAST_HOOP,dim),16)
				for i in (3 if dense else 5):
					var a:=i*2.4
					var q:=at+Vector3(sin(a)*out,0,cos(a)*out)
					chip(q+UP*((.48+sin(a)*.23)*out*3.),(.17 if dense else .32)*dim,Color(C_BLAST_FIRE,dim*.86))
					chip(q+UP*((.62+sin(a)*.33)*out*3.),(.21 if dense else .37)*dim,Color(.32,.19,.18,.54*dim))
					if near_detail:
						var point:=q+UP*(.37+out*1.04)
						line(point,point+UP*dim*(.36+.61*absf(sin(a))),.125*dim,Color(C_BLAST_SPARK,dim),0.)
			shower(at,4 if dense else 10,t,fg,phase,radius*(1.02 if dense else 1.27))
		"bolt":
			var last:=src+UP*1.3
			var c_outer:=Color(C_BOLT_OUTER,.77*dim)
			var c_inner:=Color(C_BOLT_INNER,dim)
			var c_fork:=Color(C_BOLT_FORK,dim)
			for i in range(1,10):
				var dest:Vector3=(src+UP*1.3).lerp(base,i/9.)+Vector3(.11*sin(phase+i),sin(i*4.7+phase)*.31,.18*cos(i))*float(i!=9)
				line(last,dest,.105*dim,c_outer)
				line(last,dest,.032*dim,c_inner)
				if near_detail and i%3==1:
					var fork:=dest+Vector3(sin(phase+i),.51,cos(phase+i))*.64
					line(dest,fork,.037*dim,c_fork,.0)
					chip(fork,.061*dim,color)
				last=dest
			shower(base,4,t,Color(C_BOLT_SPARK,dim),phase,1.2)
			if wet and _high_tide:ripple(p+UP*.093,1.56,t,Color(C_BOLT_WET,dim),10)
		"summon":
			# A split, rising crest leaves the returning warrior visible.
			var crest:=p+UP*(1.56+(.65 if dense else 1.07)*(1.-dim*dim))
			var right:=UP.cross(eye-p).normalized()
			for s:float in [-1.,1.]:
				var edge:=crest+right*s*.22
				var tip:=crest+UP*.26
				var low:=crest-UP*.22
				line(low,edge,.061*dim,dark)
				line(edge,tip,.061*dim,dark)
				line(low,edge,.034*dim,Color(color,dim))
				line(edge,tip,.034*dim,Color(color,dim))
				if near_detail:
					curl(p+UP*(.21+t*1.1),.63,s*PI*.5+t*4.,2.58,.81,.059*dim,Color(color,dim))
			chip(crest,.085*dim,fg)
			if near_detail:
				ripple(p+UP*.09,1.4,t,Color(color,dim),16)
				shower(base,5,t,fg,phase,.98)
		"heal":
			var mint:=Color(C_HEAL_MINT,dim)
			curl(p+UP*(.15+t*1.18),.53*dim+.29,t*4.,5.03,.24,.033,mint,14)
			line(src+UP*1.18,base,.023*dim,mint)
			for i in (1 if dense else 3):
				var q:=p+Vector3(sin(t*5.+i*2.)*.49,.36+t*1.45+i*.28,cos(t*5.+i*2.)*.49)
				line(q-UP*.15,q+UP*.15,.045,mint)
				line(q-Vector3.RIGHT*.15,q+Vector3.RIGHT*.15,.045,mint)
		"bell":
			var center:=bell.to_global(Vector3.DOWN)
			var beat:=absf(cos(age*7.))*exp(-age*.9)
			for i in 4:
				curl(center+UP*(.17*cos(i*PI)-.46),1.34+.68*beat,i*PI*.5+t*4.,1.26,.67,.063*dim,Color(color,dim))
			for i in 3:
				var radius:=maxf(.0,t*25.-i*1.58)
				if radius>0:
					var wave:=p+UP*(.18+i*.19)
					hoop(wave,radius,.103*dim,dark,56)
					hoop(wave+UP*.025,radius,.058*dim,Color(color,dim),56)
			ripple(p+UP*.35,9.,t,Color(color,dim),42)
			chips(p+UP*2.8,phase,t,14,2.4,GOLD,color)
			shower(p,10,t,fg,phase,2.3)
		"death":
			shower(base,4,t,Color(color,dim),phase,1.33)

func update_view(sim:B,at:float,clock:float,cam:Camera3D,battle:bool,preview:Array,team:int,focus:int) -> void:
	bell.show_at(at if battle else -8.)
	seal.visible=not sim.rules&8
	dense=sim.alive[0]+sim.alive[1]>245
	eye=cam.global_position
	var side:=0 if sim.charge[0]>sim.charge[1] else 1
	var fraction:float=sim.charge[side] if battle else 0.
	# While the bell swings its floor seal always matches its owner.
	var ringing:=bell.visible and battle
	if ringing:side=bell.bell_side
	sig.set_shader_parameter("accent",TC[side] if ringing or fraction>.01 else GOLD)
	sig.set_shader_parameter("pulse",1.-smoothstep(.68,1.72,at-bell.start) if ringing else .0)
	sig.set_shader_parameter("charge",0. if ringing else fraction)
	sig.set_shader_parameter("clock",at if battle else clock)
	# The combat mesh depends on the fixed simulation step, not render FPS.
	# A sizeable orbit in pause still has to reorient the screen-facing strips.
	var basis:=cam.global_basis
	_depth=-basis.z
	_size=cam.get_viewport().get_visible_rect().size
	if _size.x<=0. or _size.y<=0.:return
	var preview_key:=-1 if battle else preview.hash()
	var same_step:=at==seen_at and focus==seen_focus if battle else _seen_preview==preview_key and _seen_side==team
	if same_step and _seen_budget==limit and eye.distance_squared_to(seen_eye)<.087 and _depth.dot(seen_forward)>.9998 and seen_fov==cam.fov and seen_size==_size:return
	_seen_preview=preview_key
	_seen_side=-1 if battle else team
	_seen_budget=limit
	seen_size=_size
	seen_fov=cam.fov
	seen_forward=_depth
	seen_at=at if battle else -1.
	seen_focus=focus
	seen_eye=eye
	strokes.clear_surfaces()
	strokes.surface_begin(Mesh.PRIMITIVE_TRIANGLES,ink)
	tri(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Color.TRANSPARENT)
	if battle:
		_map=sim.map_id
		_high_tide=sim.high_tide
		_actors=sim.units
		_lens=cam
		_right=basis.x
		_up=basis.y
		_mid=_size*(.5/_size.y)
		_perspective=cam.projection==Camera3D.PROJECTION_PERSPECTIVE and cam.h_offset==.0 and cam.v_offset==.0
		_unit_size=.5/tan(deg_to_rad(cam.fov*.5))
		if cam.keep_aspect==Camera3D.KEEP_WIDTH:_unit_size*=_size.x/_size.y
		_screen.clear()
		_cells.clear()
		visible_fx.clear()
		trail(sim)
		for s:B.Shot in sim.shots:
			var p:=ground(s.pos,s.height)
			if not reserve(p,"shot",2):continue
			var v:=Vector3(s.dir.x,s.vy*.066,s.dir.y).normalized()
			if s.kind==2 or s.kind==15:
				line(p-v*.86,p,.032,C_ARROW_SHAFT)
				line(p,p+v*.24,.073,C_ARROW_TIP,0.)
				line(p-v*.8,p-v*(1.17 if s.kind==15 else 1.43),.061,Color(TC[s.team],.87),0.)
			else:
				line(p,p-v*1.61,.174,Color(C_MORTAR_TAIL,.87),0.)
				line(p,p-v*.83,.106,GOLD,0.)
				chip(p,.136,C_MORTAR_CORE)
				chip(p+v*.073,.091,C_MORTAR_GLINT)
		draw_bursts(at)
		if focus>=0 and focus<sim.units.size():
			hoop(ground(sim.units[focus].pos,.12),.91,.05,Color(1.98,1.62,.65))
	else:
		for i in 2:
			var tint:=Color(TC[i],.76 if team==i else .39)
			var x:float=2.5*(i*2-1)
			for a in 28:
				line(ground(Vector2(x,a-14.),.12),ground(Vector2(x,a-13.32),.12),.054,tint)
			for z in [-13.7,13.7]:
				for a in 21:
					var x1:float=(a+2.5)*(i*2-1)
					line(ground(Vector2(x1,z),.08),ground(Vector2(x1+.8*(i*2-1),z),.08),.035,tint)
		for loc in preview:
			hoop(ground(loc[0],.123),.55,.065,TC[team] if loc[1] else Color(.25,.19,.17,.79),12)
	strokes.surface_end()

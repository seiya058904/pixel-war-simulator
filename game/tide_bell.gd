extends Node3D
# Suspended bronze bell with stepped enamel fretwork. The clapper and shell
# respond to the same timed impact, and oscillate in opposing directions.
const Builder:=preload("res://lands/facets.gd")
const U:=Vector3.UP
const GILT:=Color("ffb530")
const SUN:=Color("ffe58f")
const INK:=Color("442038")
const BRONZE:=Color("ab5722")
const ENAMEL:=[Color("ff3518"),Color("008fff")]
var bodies:Array[Node3D]=[]
var ribbons:Array[Node3D]=[]
var clapper:=Node3D.new()
var start:=-5.
var bell_side:=0

func _ready()->void:
	visible=false
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.34
	mat.metallic=.31
	mat.emission_enabled=true
	mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission=Color("fff0cc")
	mat.emission_energy_multiplier=.29
	for side in 2:
		var body:=Node3D.new()
		add_child(body)
		bodies.append(body)
		var f:=Builder.new()
		var col:Color=ENAMEL[side]
		for band in [[-1.82,-1.74,1.13,1.17,INK],[-1.74,-1.61,1.17,1.17,GILT],[-1.61,-1.54,1.17,1.08,SUN],
				[-1.54,-1.46,1.08,1.03,INK],[-1.46,-1.31,1.03,.9,col],[-1.31,-1.2,.94,.95,GILT],[-1.2,-.62,.89,.83,col],
				[-.62,-.53,.87,.87,INK],[-.53,-.36,.87,.8,col],[-.36,-.28,.83,.79,SUN],
				[-.28,-.11,.78,.5,GILT],[-.11,.04,.52,.35,BRONZE],[.03,.12,.4,.42,SUN]]:
			f.shaft(U*band[0],U*band[1],band[2],band[3],band[4],16,false)
		f.shaft(-U*1.79,-U*1.74,1.08,1.04,INK,16)
		for i in 8:
			var a:=TAU*i/8.
			var n:=Vector3(sin(a),0.,cos(a))
			var sideway:=Vector3(cos(a),0.,-sin(a))
			f.block(n*.867-U*.91,Vector3(.12,.56,.079),BRONZE,a)
			f.block(n*.883-U*.91,Vector3(.44,.14,.086),BRONZE,a)
			f.block(n*.91-U*.91,Vector3(.29,.29,.082),INK,a)
			var hub:=n*.96-U*.91
			f.shaft(hub,hub+n*.05,.146,.133,GILT,4 if side==0 else 8)
			f.shaft(hub+n*.05,hub+n*.085,.083,.078,col,4 if side==0 else 8)
			for x in [-1.,1.]:
				f.block(n*.876-U*1.13+sideway*x*.267,Vector3(.101,.095,.063),SUN,a)
			f.block(n*.87-U*.44,Vector3(.127,.134,.068),SUN,a)
			f.block(n*1.04-U*1.42,Vector3(.11,.105,.076),SUN,a)
		for i in 12:
			var a:=TAU*i/12.
			var b:=TAU*(i+1)/12.
			f.shaft(Vector3(sin(a),cos(a),0.)*.29+U*.31,Vector3(sin(b),cos(b),0.)*.29+U*.31,.091,.092,GILT,6)
		for i in [-1.,1.]:
			f.shaft(Vector3.ZERO,Vector3(.98*i,.21,-.05),.141,.099,col,5)
			f.shaft(Vector3(.97*i,.21,-.05),Vector3(1.42*i,-.29,.04),.1,.139,col,5)
			f.block(Vector3(1.42*i,-.34,.04),Vector3(.21,.14,.22),SUN)
			var tie:=Node3D.new()
			body.add_child(tie)
			tie.position=Vector3(1.42*i,-.36,.04)
			ribbons.append(tie)
			var fringe:=Builder.new()
			fringe.gem(-U*.105,Vector3(.135,.16,.13),col)
			fringe.shaft(-U*.19,-U*.27,.077,.096,GILT,6)
			for j in range(-1,2):
				var a:=Vector3(.056*j,-.27,0.)
				var b:=Vector3(.11*j,-.81+.12*absf(j),.057*j)
				fringe.shaft(a,b,.038,.061,col if j else SUN,4)
			fringe.attach(tie,mat,"Silk",false)
		f.attach(body,mat,"Lacquer",false)
	add_child(clapper)
	var tongue:=Builder.new()
	tongue.shaft(U*-.85,U*-1.91,.066,.1,BRONZE,7)
	tongue.gem(U*-2.03,Vector3(.29,.3,.29),GILT,0.,9,.0)
	tongue.gem(U*-2.23,Vector3(.124,.129,.124),SUN)
	tongue.attach(clapper,mat,"Ringer",false)

func play(at:float,side:int)->void:
	start=at
	bell_side=side
	for i in 2:bodies[i].visible=i==side

func show_at(now:float)->void:
	var t:=now-start
	visible=t>=0. and t<1.72
	if not visible:return
	var swell:=(.1+smoothstep(.0,.16,t)*.9)*(1.-smoothstep(1.18,1.72,t))
	position=U*(3.4+swell*1.13+.31*t)
	scale=Vector3.ONE*maxf(.002,swell)
	var strike:=1. if bell_side==0 else -1.
	bodies[bell_side].rotation.z=cos(t*12.)*.48*exp(-1.56*t)*strike
	for j in 2:
		ribbons[bell_side*2+j].rotation.z=-sin(t*12.-.68+j*.31)*.73*exp(-1.33*t)*strike
	rotation.y=.15+t*.89*strike
	clapper.rotation.z=-sin(t*15.)*.41*exp(-1.77*t)*strike

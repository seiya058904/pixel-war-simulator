## Shadow casters for distant formations. Each silhouette uses the same joint
## tags, scaled model, stride, impact and weapon motion as the visible mesh.
## Only the mass and shape of a projecting ornament matter in a sun cascade.
extends "res://roles/sculpt.gd"

func mass(part: int, a: Vector3, b: Vector3, start: float, end: float, sides := 5) -> void:
	joint = part
	rod(a,b,start,INK,sides,end)

func make(role:int) -> ArrayMesh:
	near_detail=false
	if role==3:
		offset=Vector3.UP*.48
	mass(BODY,Vector3(0,.3,0),Vector3(0,.946,0),.36,.35,6)
	mass(HEAD,Vector3(0,.94,0),Vector3(0,1.251,0),.31,.395,6)
	mass(HEAD,Vector3(0,1.237,0),Vector3(0,1.493,0),.422,.279,6)
	for side in [-1.,1.]:
		var hand:=SWORD if side<0 else SHIELD
		var step:=.35 if role==3 else .177
		mass(LEFT_BOOT if side<0 else RIGHT_BOOT,Vector3(step*side,.01,-.04),Vector3(step*side,.5,0),.166,.162,4)
		var p:=Vector3(side*.45,.67,-.28)
		if role==14:
			# The wrestler's sleeves are transformed from a shoulder space
			# rest mesh to world-space palms by the linked-arm solver.
			mass(BEAR_L if side<0 else BEAR_R,Vector3.ZERO,Vector3(0,0,-.55),.173,.135)
			course_at(hand, Vector3(side*.51,.655,-.294),Vector3(.32,.32,.35))
		else:
			bend=-1.
			mass(hand,Vector3(side*.348,.803,.042),p,.178,.131)
			bend=1.
		match role:
			0,2,8,10,11,13,14:
				mass(HEAD,Vector3(.292*side,1.346,.0),Vector3(.43*side,1.662,-.06),.124,.101,4)
			3:
				mass(HEAD,Vector3(.15*side,1.354,0),Vector3(.16*side,1.502,.66),.118,.059,4)
			6,15:
				var wing:=WING_L if role==6 else SAIL_L
				mass(wing+(1 if side>0 else 0),Vector3(side*.164,1.44,.17),Vector3(side*.94,1.383,.21),.201,.104,4)
			7,9:
				mass(CLOAK if role==7 else BODY,Vector3(side*.187,.749,.212),Vector3(side*.24,.328,.388),.239,.173)
			12:
				mass(FEELER,Vector3(side*.12,1.34,0),Vector3(side*.5,1.72,.31),.086,.042,4)
		if role==8:
			mass(hand,p,Vector3(.71*side,1.18,-.492),.068,.081,4)
	var fist:=Vector3(-.449,.68,-.294)
	match role:
		0:
			mass(SHIELD,Vector3(.41,.646,-.376),Vector3(.471,.646,-.549),.444,.411,8)
			mass(SWORD,fist,Vector3(-1.167,1.487,-.541),.068,.05,4)
		1:
			mass(SWORD,Vector3(-.372,.105,-.071),Vector3(-.637,2.049,-.914),.049,.057,4)
			mass(CLOAK,Vector3(0,.801,.257),Vector3(0,.421,.612),.308,.441)
		2:
			mass(SHIELD,Vector3(.292,.172,-.238),Vector3(.691,1.171,-.16),.063,.05,4)
		3:
			offset=Vector3.ZERO
			mass(MOUNT,Vector3(0,.575,.67),Vector3(0,.62,-.57),.337,.403,6)
			mass(BROW,Vector3(0,.733,-.517),Vector3(0,.645,-1.034),.339,.227)
			for j in 4:
				var foot:=Vector3(.214 if j%2 else -.214,0,.427 if j<2 else -.316)
				mass(TROT_A+j,foot,foot+Vector3.UP*.5,.112,.14,4)
		4: mass(SWORD,Vector3(-.37,.17,-.22),Vector3(-.659,1.8,-.421),.038,.069,4)
		5: mass(SWORD,Vector3(-.467,.943,.438),Vector3(-.467,1.22,-.906),.139,.218,6)
		7:
			mass(HEAD,Vector3(0,1.34,.437),Vector3(0,1.342,-.449),.18,.323,6)
			mass(SWORD,Vector3(-.256,.473,-.388),Vector3(-.835,1.114,-.288),.064,.058,4)
			mass(SWORD,Vector3(-1.063,.889,-.193),Vector3(-.562,1.314,-.348),.261,.255,6)
		9: course_at(SHIELD,Vector3(.427,.58,-.524),Vector3(.791,1.13,.186))
		10: mass(SWORD,fist,Vector3(-.591,1.09,-.631),.113,.175)
		11: mass(BODY,Vector3(0,.483,-.511),Vector3(0,.729,-.653),.348,.352,6)
		12: mass(SWORD,fist,Vector3(-.797,1.257,-.313),.059,.233,5)
		13: mass(BARREL,Vector3(-.389,.368,-.32),Vector3(-.528,.964,-.5),.211,.221)
		15:
			mass(SWORD,Vector3(-.53,.743,.114),Vector3(-.27,.844,-.912),.105,.091)
			mass(SWORD,Vector3(-.877,.846,-.773),Vector3(.256,.848,-.589),.06,.06,4)
	return finish()

func course_at(part:int,p:Vector3,size:Vector3)->void:
	joint=part
	course(p,size,INK)

## Hand-shaped landmarks for the outer three islands. All parts share the
## island's instanced terrain batches. Cut planes never enter deployment.
extends RefCounted

const F := preload("res://lands/facets.gd")
const X:=Vector3.RIGHT
const U:=Vector3.UP
const Z:=Vector3.BACK
const INK:=Color("213041")
const GOLD:=Color("ebaa43")
const CREAM:=Color("ffedad")
const RED:=Color("ae4330")
const PINE:=Color("144e43")
const JADE:=Color("45af7e")
const MAUVE:=Color("995a9b")
const LIME:=Color("bee777")
const WATER:=-2.65
var world
var land:F
var far:F
var fine:F

func _init(island)->void:
	world=island
	land=world.land
	far=world.vast
	fine=world.details

func r(a:float,b:float)->float:
	return world.r(a,b)

func populate()->void:
	match world.kind:
		3:_mist()
		4:_dunes()
		5:_haven()

func _dunes()->void:
	# Cerulean shutters and carved sunbirds overlook a gold-tile causeway.
	# No gate or pagoda silhouettes are shared with the northern shrines.
	for side in [-1.,1.]:
		world._outcrop(Vector3(side*13.2,0,-20.88),6.49,5.39,1.71)
		_ramp(Vector3(side*12.7,1.76,-17.04),4.12,7)
		_sandspire(Vector3(side*13.,1.76,-21.26),.97)
		_palm(Vector3(side*16.53,1.6,-19.18),1.31)
		_palm(Vector3(side*8.41,1.53,-19.89),.89)
		for j in 4:
			var o:Vector3=world.pt(side*(18.21+1.89*j),-15.66)
			_urn(o,r(.91,1.41))
		for j in 11:
			var p:Vector3=world.pt(side*r(25.11,26.02),-14.8+j*2.96)
			world._bush(p,r(.67,1.09),j%3==0)
			if j%3==0:
				_palm(p,r(.87,1.44))
			elif j%2==0:
				_urn(p,.94)
		for j in 10:
			var q:Vector3=world.pt(side*(7.69+j*1.72),r(15.7,16.56))
			if j%4==0: _palm(q,r(.76,1.18))
			else: _urn(q,r(.55,.97))
		for k in 2:
			var hut:=Vector3(side*(22.17+k*4.41),1.16,-20.66-k*.71)
			world._outcrop(Vector3(hut.x,0,hut.z),3.9,4.29,1.14)
			_market(hut,1.08,k==0)
		for k in 5:
			var q:=Vector3(side*r(29.,34.61),WATER,13.12+k*4.81)
			far.block(q,Vector3(r(1.24,4.24),r(1.04,4.09),r(1.1,3.64)),Color("c68363"))
			far.block(q+U*.86,Vector3(1.91,r(.85,1.57),1.72),Color("ecbd83"))
		for k in 5:
			var post:Vector3=world.pt(side*3.11,16.+k*.04)
			land.block(post-U*k*.5+Z*.38*k,Vector3(.42,.6,.47),GOLD if k==0 else RED)
		_urn(world.pt(side*3.11,-15.44),.87)
		_urn(world.pt(side*8.08,-15.34),.79)
		# Two barges moor outside the shallows.
		world._ferry(Vector3(side*33.2,WATER,side*5.74),.89)
	world._outcrop(Vector3(0,0,-23.2),4.21,5.46,2.01)
	_ramp(Vector3(0,2.07,-18.71),5.71,9)
	_sundial(Vector3(0,2.04,-21.9))
	for j in range(-3,4):
		if j==0:continue
		var p:=Vector3(j*.76,WATER,19.86+r(-.4,.4))
		far.block(p,Vector3(.88,r(.66,1.93),1.91),Color("b66542"))
	for i in range(12):
		var a:float=-19.+i*3.48
		var t:=Vector3(a,-.15,-29.-3.*sin(a))
		if absf(a)<6.:continue
		var w:=r(2.5,5.09)
		var h:=r(.13,3.47)
		far.block(t+U*(h*.5-1.98),Vector3(w,h+3.98,w*.84),Color("c38962"))
		far.block(t+U*h,Vector3(w*.91,.24,w*.78),Color("ecd38e"))

func _ramp(top:Vector3,width:float,count:int)->void:
	for j in count:
		var f:=float(j)/float(count)
		var y:=top.y*(1.-f)
		var p:=Vector3(top.x,y,lerpf(top.z,-14.74,f))
		land.block(p-U*(y*.5+.24),Vector3(width,y+.41,.54),Color("a05645"))
		land.block(p,Vector3(width+.14,.134,.52),Color("e5b480"))
		land.block(p+Z*.26-U*.08,Vector3(width*.27,.18,.074),Color("27727b"))
		for side in [-1.,1.]:
			land.block(p+X*width*.48*side+U*.18,Vector3(.45,.46,.56),GOLD if j==0 else Color("c37b54"))

func _market(o:Vector3,s:float,red:bool)->void:
	var c:=Color("c34537") if red else Color("2e858f")
	var wall:=Color("fedb9e")
	land.block(o+U*1.17*s,Vector3(3.76,2.45,3.08)*s,wall)
	land.block(o+U*2.46*s,Vector3(3.93,.22,3.21)*s,RED)
	land.block(o+U*2.68*s,Vector3(3.61,.31,2.97)*s,GOLD)
	for i in 3:
		var x:float=(i-1)*1.14
		land.block(o+Vector3(x,1.,1.56)*s,Vector3(.9,1.89,.19)*s,INK)
		land.block(o+Vector3(x,1.,1.67)*s,Vector3(.63,1.68,.13)*s,c)
	for j in 9:
		var top:=o+Vector3((j-4)*.44,2.19,1.51)*s
		var end:=top+(Z*1.38-U*.42)*s
		var tint:=c if j%2 else CREAM
		land.quad(top-X*.225*s,top+X*.225*s,end+X*.225*s,end-X*.225*s,tint)
		land.block(end-U*.13*s,Vector3(.45,.29,.086)*s,tint)
		if j==0 or j==8:
			land.block(end-U*1.01*s,Vector3(.1,2.03,.1)*s,INK)
	for k in 4:
		var w:=1.93-.3*k
		land.block(o+U*(2.94+k*.24)*s,Vector3(w,.28,w)*s,c)
	land.block(o+U*4.19*s,Vector3(.12,.94,.12)*s,GOLD)

func _palm(o:Vector3,s:float)->void:
	var a:=r(0.,TAU)
	var lean:=Vector3(cos(a),0.,sin(a))
	var prev:=o-U*.34
	for j in 11:
		var f:=j*.1
		var node:=o+(U*j*.456+lean*(1.-(1.-f)*(1.-f)))*s
		var d:=s*(.34-.12*f)
		land.shaft(prev,node,d,d+.062*s,Color("7a4133") if j%3 else Color("9e5339"),6)
		land.shaft(node-U*.08*s,node,d+.07*s,d+.055*s,Color("d19759"),6)
		prev=node
	for j in 11:
		var d:=lean.rotated(U,j*2.4)
		var e:=d.cross(U)
		var span:=r(1.58,2.88)*s
		var c:=PINE.lerp(Color("a9bd47"),r(.09,.82))
		var previous:=prev+U*.125*(j%4)*s
		for k in 8:
			var f:=k*.125
			var p:=prev+d*f*span+U*(sin(f*3.3)*.54-smoothstep(.21,.86,f)*.78+.125*(j%4))*s
			var q:=p+d*.14*span
			var w:float=s*(.16+.36*sin(f*3.14))
			land.tag=Vector2(f*.14*s,4.)
			if k>0:
				land.shaft(previous,p,.097*s,.086*s,c,4,false)
			land.block(p+d*span*.062,Vector3(.16*span,.13*s,w*.61),c,-atan2(d.z,d.x))
			previous=p
			for side in [-1.,1.]:
				var ext:Vector3=(e*side-U*.47+d*.29)*w
				fine.tag=Vector2(f*.14*s,4.)
				fine.quad(p,q,q+ext,p+ext,c.lightened(.09 if side<0 else .0),U)
		fine.tag=Vector2.ZERO
		land.tag=Vector2.ZERO
		if j%3==0:
			land.gem(prev+d*.32*s-U*.26*s,Vector3(.2,.28,.2)*s,Color("7f4238"),a,6)

func _urn(o:Vector3,s:float)->void:
	var paint:=Color("288692").lerp(Color("183f62"),r(.05,.54))
	var a:=o-U*.11*s
	for row in [[.0,.28,.34,.51],[.28,.7,.51,.5],[.7,.91,.5,.27],[.91,1.14,.27,.32]]:
		var z:float=row[1]
		land.shaft(a+U*float(row[0])*s,a+U*z*s,float(row[2])*s,float(row[3])*s,paint,8)
		land.shaft(a+U*(z-.044)*s,a+U*(z+.041)*s,(float(row[3])+.035)*s,(float(row[3])+.034)*s,GOLD,8)
	for i in 8:
		var d:=Vector3(cos(i*PI*.25),0,sin(i*PI*.25))
		fine.shaft(a+U*1.05*s,a+(U*r(1.27,1.87)+d*r(.38,.77))*s,.16*s,0.,JADE.lerp(LIME,r(.21,.73)),4)

func _sandspire(o:Vector3,s:float)->void:
	var terra:=Color("b86642")
	var blue:=Color("225973")
	for k in 6:
		var q:=o+U*.38*k*s
		var w:=5.78-.59*k
		land.block(q,Vector3(w,.41,w*.73)*s,terra if k%3 else Color("db9459"))
		land.block(q+U*.2*s,Vector3(w+.09,.11,w*.73+.09)*s,CREAM if k%3 else GOLD)
	land.block(o+U*3.03*s,Vector3(1.78,1.91,1.74)*s,blue)
	for i in range(9):
		var p:=o+U*(4.03+i*.52)*s
		var w:=1.67-i*.103
		land.block(p,Vector3(w,.56,w)*s,Color("f3c683") if i!=6 else blue)
		if i%3==0: land.block(p+U*.22*s,Vector3(w+.08,.124,w+.08)*s,GOLD)
		if i%2==1:
			land.block(p+Z*.51*w*s,Vector3(.22,.34,.08)*s,blue)
	land.shaft(o+U*8.48*s,o+U*9.71*s,.73*s,0.,GOLD,4,true,1.,PI*.25)
	for j in 3:
		var a:=o+Vector3(0,2.85+.27*j,.92)*s
		land.block(a,Vector3(.93 if j==1 else .52,.21,.14)*s,GOLD)

func _sundial(o:Vector3)->void:
	var night:=Color("185579")
	var turquoise:=Color("0e93a8")
	for k in 4:
		var w:=5.21-k*.59
		land.block(o+U*.39*k,Vector3(w,.42,2.58-.26*k),night if k%2 else GOLD)
	land.block(o+U*2.42,Vector3(1.86,2.36,1.54),night)
	for side in [-1.,1.]:
		var foot:Vector3=o+X*side*2.73
		_urn(foot,1.3)
		var prev:=o+U*3.61
		for i in 14:
			var f:=i/13.
			var tip:Vector3=o+X*side*(1.26+i*.5)+U*(3.21+3.23*f*f)
			var depth:=1.9-f*.78
			land.block(tip-U*depth*.44,Vector3(.55,depth,.51),night)
			for j in 3:
				var paint:=GOLD if j==0 else turquoise if j==1 else night
				var p:=tip-U*depth*(.28+.46*j)+Z*.38
				land.block(p,Vector3(.406,depth*.46,.29),paint)
				land.block(p-U*.232*depth,Vector3(.248,.13,.24),GOLD)
			land.shaft(prev,tip,.17,.17,CREAM,5)
			prev=tip
	var hub:=o+U*4.87+Z*.53
	land.shaft(hub-Z*.66,hub,2.43,2.43,night,24)
	land.shaft(hub,hub+Z*.18,2.28,2.19,GOLD,24)
	land.shaft(hub+Z*.18,hub+Z*.37,1.86,1.78,RED,24)
	land.shaft(hub+Z*.41,hub+Z*.53,1.36,1.31,CREAM,19)
	for j in 24:
		var angle:=j*PI/12.
		var dir:=Vector3(cos(angle),sin(angle),0)
		var len_:=3.37 if j%3==0 else 2.84
		land.shaft(hub+dir*2.34,hub+dir*len_,.26,.0,GOLD,4)
		land.shaft(hub+dir*1.64+Z*.36,hub+dir*1.64+Z*.48,.127,.112,CREAM,4)
	land.shaft(hub+Z*.55,hub+Z*.68,1.,.91,night,4)
	land.tag=Vector2(0,3)
	land.shaft(hub+Z*.69,hub+Z*.76,.58,.57,GOLD,4)
	land.tag=Vector2.ZERO

func _haven()->void:
	# A moored swallow-prow skyship floats beyond the ice. The beacons share a
	# three-point motif with the cloth constellations and shoreline lights.
	_skyship(Vector3(-1.6,1.14,-25.3),1.21)
	for side in [-1.,1.]:
		world._outcrop(Vector3(side*16.7,0,-21.22),6.34,5.6,1.64)
		_quay(Vector3(side*15.41,1.7,-17.79),5.41,8)
		_beacon(Vector3(side*17.4,1.71,-20.63),1.08 if side>0. else .84)
		world._garland(Vector3(side*16.83,5.37,-19.41),Vector3(side*6.24,2.76,-17.19),1.31,7)
		for j in 5:
			var p:Vector3=world.pt(side*(1.24+2.53*j),-16.51)
			p.y-=.07
			land.block(p-U*.57,Vector3(2.55,1.3,2.3),Color("382d50"))
			for k in range(-2,3):
				land.block(p+X*k*.5+U*.11,Vector3(.45,.11,2.35),Color("735470"))
			var post:=p-Z*.64
			land.block(post+U*.56,Vector3(.29,1.36,.29),Color("473246"))
			land.block(post+U*1.06,Vector3(.36,.23,.36),GOLD)
			if j%2==0:
				world._flame(post+U*1.49,.74)
			else:
				land.block(post+U*1.19,Vector3(.33,.13,.33),CREAM)
		for j in 16:
			var p:Vector3=world.pt(side*r(24.78,26.3),r(-15.4,15.1))
			if j%3==0:
				_pine(p,r(.62,1.32))
			else:
				_crystal(p,r(.51,1.46),land)
		for j in range(8):
			var p:Vector3=world.pt(side*(2.76+j*3.04),r(15.54,16.7))
			if j%3==0:
				_pine(p,r(.72,1.14))
			else:
				_crystal(p,r(.39,.83),land)
		for j in range(5):
			_pine(Vector3(side*r(18.97,22.03),r(.73,1.7),r(-22.,-16.8)),r(.75,1.38))
		for j in range(8):
			var p:Vector3=world.pt(side*(4.39+j*2.76),-15.02)
			if j!=4:
				_crystal(p,r(.38,.76),land)
		world._ferry(Vector3(side*36.72,WATER,-6.1+side*18.),1.)
	for j in 66:
		var a:=j*2.39
		var p:=Vector3(cos(a)*r(36.,49.),WATER,sin(a)*r(27.,43.))
		var w:=r(.84,3.27)
		far.tag=Vector2(a,12.)
		far.shaft(p-U*.73,p+U*.29,w*1.08,w,Color("7897d6"),6,true,.7,a)
		far.shaft(p+U*.28,p+U*.41,w,w*.86,Color("c2e7ef"),6,true,.7,a)
		far.tag=Vector2.ZERO
		if j%3==0:
			_crystal(p+U*.17,minf(w,2.),far)

func _quay(o:Vector3,w:float,n:int)->void:
	for i in n:
		var f:=float(i)/n
		var p:=Vector3(o.x,o.y*(1.-f),lerpf(o.z,-14.71,f))
		land.block(p-U*.68,Vector3(w,1.39,.58),INK)
		land.block(p+U*.03,Vector3(w+.07,.19,.49),Color("879cb0"))
		for s in [-1.,1.]:
			var a:Vector3=p+X*s*w*.46
			land.block(a+U*.11,Vector3(.28,.61,.61),Color("415875"))
			land.block(a+U*.41,Vector3(.29,.127,.48),Color("72cfdf"))

func _beacon(o:Vector3,s:float)->void:
	var navy:=Color("2d355d")
	var rose:=Color("ae4557")
	var mint:=Color("c5eeef")
	for i in 4:
		var w:=5.04-i*.59
		land.block(o+U*.31*i*s,Vector3(w,.34,w)*s,navy if i!=2 else GOLD)
	for j in 12:
		var w:=2.84-j*.109
		var p:=o+U*(1.28+.48*j)*s
		var tint:=rose if j%6<3 else mint
		land.block(p,Vector3(w,.53,w)*s,tint)
		if j%5==1:
			land.block(p+Z*w*.5*s,Vector3(.42,.51,.11)*s,navy)
			land.tag=Vector2(0,3)
			land.block(p+Z*(.5*w+.071)*s,Vector3(.24,.31,.05)*s,Color("a6fbff"))
			land.tag=Vector2.ZERO
	var b:=o+U*7.07*s
	land.block(b,Vector3(2.89,.34,2.89)*s,navy)
	land.block(b+U*.24*s,Vector3(2.65,.21,2.65)*s,GOLD)
	land.tag=Vector2(0,3)
	land.block(b+U*1.24*s,Vector3(1.73,1.82,1.78)*s,mint)
	land.tag=Vector2.ZERO
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			land.block(b+Vector3(.86*x,1.25,.89*z)*s,Vector3(.21,1.9,.21)*s,INK)
	for k in 5:
		var w:=2.91-.52*k
		land.block(b+U*(2.2+k*.27)*s,Vector3(w,.31,w)*s,navy if k%2==0 else rose)
	land.shaft(b+U*3.44*s,b+U*4.82*s,.162*s,.052*s,GOLD,5)
	world._halo(b+U*1.33*s,1.41)

func _pine(o:Vector3,s:float)->void:
	land.block(o+U*1.09*s,Vector3(.45,2.73,.47)*s,Color("422f45"))
	for i in 6:
		var w:=s*(2.57-.34*i)
		var b:=o+U*(1.2+i*.64)*s
		var c:=Color("345c7e").lerp(Color("5dd1da"),i*.077)
		for j in range(-1,2):
			var d:=Z*w*.32*j
			var size:=Vector3(w*(1.-absf(j)*.31),s*.52,w*.36)
			land.tag=Vector2(.049*s,4.)
			land.block(b+d,size,c)
			land.block(b+d+U*.28*s,size*Vector3(.94,.52,.99),Color("cbeff5"))
			land.tag=Vector2.ZERO
	land.block(o+U*4.91*s,Vector3(.41,.91,.43)*s,Color("dbf8fd"))

func _crystal(o:Vector3,s:float,mesh:F)->void:
	var blue:=Color("4174be")
	for j in 5:
		var ray:=Z.rotated(U,j*2.41)
		var base:=o+ray*s*.53-U*s*.19
		var length:=r(.54,1.54)*s*(2.01 if j==0 else 1.)
		var top:=base+U*length+ray*length*.22
		var d:=r(.21,.41)*s
		var c:=blue.lerp(Color("b8f6fb"),r(.25,.94))
		mesh.shaft(base,top,d,d*.83,c,5)
		mesh.shaft(top,top+(top-base)*.34,d*.84,.0,c.lightened(.24),5)
		mesh.tag=Vector2(0,3)
		mesh.shaft(top-U*.076*s,top,d*.87,d*.88,c.lightened(.26),5)
		mesh.tag=Vector2.ZERO

func _skyship(o:Vector3,s:float)->void:
	var plum:=Color("412949")
	var aquamarine:=Color("63e6ea")
	var pink:=Color("c45374")
	var blue:=Color("524ba7")
	var honey:=Color("e2a853")
	# Hull courses rise towards both ends. The upper gunwale carries windows.
	far.tag=Vector2(0,10.)
	for i in range(-13,14):
		var f:=absf(i)/13.
		var depth:=2.87-1.51*f*f
		var base:=o+Vector3(i*.64,f*f*f*2.02,0)*s
		var width:=.68*s
		far.block(base,Vector3(.68,1.7,depth)*s,plum)
		far.block(base+U*.84*s,Vector3(.68,.17,depth+.24)*s,honey)
		far.block(base+U*1.16*s,Vector3(.68,.4,depth+.11)*s,blue)
		far.block(base-U*.96*s,Vector3(.68,.41,depth*.66)*s,INK)
		if absf(i)<11.:
			var drop:=1.-f
			far.block(base-U*(1.09+drop*.21)*s,Vector3(.67,.41+.47*drop,depth*.43)*s,plum)
			far.block(base-U*(1.31+drop*.43)*s,Vector3(.67,.152,depth*.47)*s,aquamarine)
		if i%2==0:
			far.block(base+Z*depth*.5*s+U*.27*s,Vector3(.32,.42,.14)*s,CREAM)
			far.block(base+Z*depth*.5*s-U*.27*s,Vector3(.52,.21,.08)*s,honey)
		if i%3==0:
			var a:=base-Z*.4*s+U*1.49*s
			far.block(a,Vector3(width*.35,.48*s,width*.34),GOLD)
	for side in [-1.,1.]:
		var prev:Vector3=o+Vector3(8.3*side,2.37,0)*s
		for j in 8:
			var p:Vector3=prev+Vector3((.41-.093*j)*side,.32,0)*s
			far.shaft(prev,p,(.39-.031*j)*s,(.35-.031*j)*s,honey,4)
			prev=p
		far.shaft(prev,prev-U*1.79*s,.041*s,.041*s,GOLD,5)
		far.block(prev-U*1.74*s,Vector3(.49,.57,.49)*s,CREAM)
	for k in 3:
		var mast:=o+(X*(-4.31+k*4.39)+U*1.26)*s
		var h:float=[6.23,9.31,5.34][k]
		var tint:=pink if k!=1 else blue
		far.shaft(mast,mast+U*(h+1.34)*s,.16*s,.077*s,INK,7)
		var head:=mast+U*(h+1.19)*s
		for n in 5:
			far.tag=Vector2(n*.41,10.)
			var pennant:=head+X*n*.42*s+U*sin(n*1.3)*.21*s
			far.block(pennant,Vector3(.43,.55-n*.089,.115)*s,aquamarine if k==1 else GOLD)
		for j in range(1,11):
			var f:=j*.1
			var w:float=(4.57 if k==1 else 3.83)-1.46*f*f
			var bulge:float=sin(f*PI)*.72
			far.tag=Vector2(bulge,10.)
			var p:=mast+Vector3(-.36+f*.26,.48+f*h,bulge)*s
			far.block(p,Vector3(w,h*.109,.23)*s,tint)
			far.block(p+Z*.13*s+U*.047*h*s,Vector3(w+.153,.074,.11)*s,INK)
			if j==1 or j==10:
				far.block(p+Z*.16*s,Vector3(w,.26,.085)*s,honey)
			var crest:float=absf((5.5-j)/3.48)
			if crest<1.:
				for side in [-1.,1.]:
					var a:Vector3=p+X*side*(1.-crest)*w*.36*s+Z*.25*s
					far.block(a,Vector3(.49,.088*h,.09)*s,aquamarine if k==1 else CREAM)
			if j==5 or j==6:
				far.block(p+Z*.25*s,Vector3(.47,.079*h,.076)*s,honey)
		far.tag=Vector2(0,10.)
		for side in [-1.,1.]:
			var tip:Vector3=mast+(U*(h+.63)+X*.34*side)*s
			var foot:Vector3=mast+Vector3(2.91*side,.44,.0)*s
			far.shaft(tip,foot,.028*s,.039*s,CREAM,4,false)
	far.tag=Vector2.ZERO

func _mist()->void:
	# Jade moon gate, weathered waterfall terraces and bamboo groves.
	world._outcrop(Vector3(0,0,-22.),7.2,5.95,2.36)
	_jade(Vector3(0,2.36,-20.))
	for j in 10:
		var a:=Vector3(0,2.39-j*.24,-17.93+j*.33)
		land.block(a-U*.56,Vector3(5.,1.1,.41),INK)
		land.block(a,Vector3(5.29,.13,.38),Color("839686") if j%3 else Color("a4b69f"))
		for side in [-1.,1.]:
			var post:Vector3=a+X*side*2.59
			land.block(post,Vector3(.4,.49,.41),PINE)
			if j%3==0:
				land.block(post+U*.49,Vector3(.26,.54,.29),JADE)
				land.block(post+U*.83,Vector3(.33,.11,.33),GOLD)
	for side in [-1.,1.]:
		_veil(Vector3(side*10.21,0,-24.),7.4 if side<0 else 5.9)
		world._outcrop(Vector3(side*19.1,0,-21.26),6.81,5.62,2.87)
		world._pagoda(Vector3(side*18.31,2.91,-21.37),1.02,2 if side<0 else 1,land)
		_bamboo(Vector3(side*4.8,2.1,-19.61),1.12,6)
		_bamboo(Vector3(side*22.87,2.83,-18.98),1.3,9)
		_bamboo(Vector3(side*15.52,2.89,-17.23),.94,6)
		for i in 6:
			var p:Vector3=world.pt(side*r(25.,25.8),-14.8+i*5.48)
			_bamboo(p,r(.66,1.05),6)
		for i in 4:
			var p:Vector3=world.pt(side*(5.12+i*5.8),r(15.46,15.9))
			_bamboo(p,r(.51,.76),3)
			world._lantern(p-X*side*1.44,.78)
		for i in 12:
			var x:float=side*(4.69+i*1.79)
			var p:Vector3=world.pt(x,-15.62)
			world._bush(p,r(.63,1.34),false)
			if i%3==0:
				world._lantern(p+U*.43,1.)
		for i in 12:
			var o:=Vector3(side*r(30.2,42.),WATER,r(-31.,32.))
			_pad(o,r(.53,1.61),i%2==0)
	for i in 29:
		var o:=Vector3(r(-22.3,22.31),WATER,r(19.,31.))
		_pad(o,r(.78,2.1),i%4==0)

func _bamboo(p:Vector3,s:float,n:int)->void:
	for i in n:
		var root:=p+Vector3(r(-1.1,1.1),-.28,r(-.87,.87))
		var stem:=Vector3(r(-.13,.16),1.,r(-.13,.17))*s*r(.68,1.06)
		var d:=r(.12,.21)*s
		var col:=PINE.lerp(Color("98bd54"),r(.17,.7))
		var len_:=6+i%4
		land.shaft(root,root+stem*len_,d,d*.59,col,5)
		for j in range(1,len_):
			var node:=root+stem*j
			var w:=d*(1.21-j*.053)
			land.shaft(node,node+stem*.079,w,w,col.lightened(.23),5)
			if j<len_-3:continue
			for a in 2:
				var start:float=i+j*2.4+a*PI
				var dir:=X*cos(start)+Z*sin(start)
				var tip:=node+(dir*r(.58,1.31)+U*.32)*s
				var shade:=col.lightened(r(.03,.26))
				fine.shaft(node,tip,.043*s,.027*s,col,4,false)
				for k in 5:
					var ray:=dir.rotated(U,k*.72-1.44)
					var b:=tip.lerp(node,r(.0,.52))
					var blade:=ray*r(.42,.94)*s
					var q:=b+blade*.5+U*r(.0,.18)*s
					var span:=ray.cross(U)*r(.08,.17)*s
					fine.tag=Vector2(.097*s,4.)
					fine.quad(b,q+span,b+blade-U*.16*s,q-span,shade,U)
					fine.tag=Vector2.ZERO
		if i==0:
			world._flame(root+stem*(len_-3)+Z*.26,.76)

func _jade(o:Vector3)->void:
	var pivot:=o+U*3.45
	var c:=Color("1f6b55")
	# Pixel-stepped arch with twin recessed bands, spiral finials and tassels.
	for q in 4:
		var radial:=X.rotated(Z,PI*.5*q)
		var rise:=U.rotated(Z,PI*.5*q)
		for i in 12:
			var a:=i*PI/24.
			var b:=(i+1)*PI/24.
			var l:=radial*cos(a)+rise*sin(a)
			var h:=radial*cos(b)+rise*sin(b)
			land.shaft(pivot+l*3.44,pivot+h*3.44,.56,.56,c if i%3 else PINE,4,true,2.,.7854)
			land.shaft(pivot+l*3.48+Z*.48,pivot+h*3.48+Z*.48,.15,.15,JADE,4)
			land.shaft(pivot+l*2.89+Z*.38,pivot+h*2.89+Z*.38,.08,.08,CREAM,4)
			if i%3==0:
				var node:=pivot+l*3.48+Z*.59
				land.shaft(node,node+Z*.15,.23,.22,GOLD,4)
				land.shaft(node+Z*.16,node+Z*.21,.115,.118,PINE,4)
	for s in [-1.,1.]:
		var a:Vector3=o+X*s*3.24
		land.block(a+U*.14,Vector3(2.43,.41,2.51),INK)
		land.block(a+U*.45,Vector3(2.1,.26,2.25),JADE)
		land.block(a+U*1.11,Vector3(1.66,1.18,1.79),PINE)
		land.block(a+U*1.81,Vector3(1.93,.22,1.91),GOLD)
		world._lantern(a+U*1.91,.94)
		for i in 7:
			var x:float=(.57+i*.51)*s
			var b:=pivot+X*x+U*(3.78-.061*i*i)+Z*.32
			land.block(b,Vector3(.73,.37,.81),JADE.lerp(PINE,i*.1))
			for j in (3+i%3):
				var end:Vector3=b+U*(.32+j*.23)+X*s*(.21*j)
				land.block(end,Vector3(.37,.29,.63),GOLD if j==0 else LIME)
			_garland(b+Z*.55,r(.33,1.31),i%2==0)
	var knot:=pivot+U*2.65
	land.shaft(pivot+U*3.83,knot-U*1.1,.079,.061,GOLD,5)
	for i in 4:
		var a:=X.rotated(Z,i*PI/2.)
		var b:=X.rotated(Z,(i+1)*PI/2.)
		land.shaft(knot+a*.78,knot+b*.78,.14,.14,GOLD,4)
	world._flame(knot,.78)

func _garland(o:Vector3,s:float,bright:bool)->void:
	var c:=MAUVE if bright else Color("735992")
	for i in 6:
		var sz:=r(.17,.3)
		var center:=o-U*s*(i*.21)
		land.tag=Vector2(.039*i*.48,4.)
		land.block(center,Vector3(sz,s*.25,sz),c.lightened(.08*i))
		land.tag=Vector2.ZERO

func _veil(p:Vector3,h:float)->void:
	var front:=p+Z*2.36
	for i in range(-6,7):
		var o:=p+X*i*.87
		var high:=h+r(.63,2.98)*smoothstep(1.,6.,absf(i))
		var depth:=r(.61,1.22)*smoothstep(2.8,5.5,absf(i))
		var c:=PINE.lerp(INK,r(.34,.91))
		land.block(o+U*(high-3.)*.5,Vector3(.91,high+3.,4.68+depth),c)
		land.block(o+U*high,Vector3(.92,.34,4.8+depth),JADE.lerp(LIME,ash_tint(i)))
		if absi(i)<=2:
			var crest:=o+U*(high+.21)
			land.tag=Vector2(0,9)
			land.block(crest,Vector3(.91,.12,4.79),Color("4da690"))
			land.tag=Vector2.ZERO
		if absi(i)>2:
			var top:=o+Z*(2.41+.5*depth)+U*high
			_garland(top,r(1.07,2.4),i%2==0)
	# A darker continuous sheet sits behind the ribbons so grazing views
	# never show the black rock through straight gaps in the waterfall.
	land.tag=Vector2(0,9)
	var source:=front+U*(h+.18)+Z*.058
	var end:=front+Z*1.52
	var edge:=X*2.43
	land.quad(source-edge,source+edge,end+edge,end-edge,Color("2e827d"))
	land.tag=Vector2.ZERO
	for i in range(-9,10):
		var x:=i*.266
		var a:=front+U*(h+.19)+X*x+Z*(.22+.12*sin(i*2.6))
		var b:=front-U*.047+X*x+Z*1.69
		var c:=Color("348e8c").lerp(Color("a9e8ce"),r(.13,.77))
		land.tag=Vector2(0,9)
		var m:=a.lerp(b,.37)+Z*(.24+.07*cos(i*2.6))
		land.quad(a-X*.15,a+X*.15,m+X*.15,m-X*.15,c)
		land.quad(m-X*.15,m+X*.15,b+X*.15,b-X*.15,c.darkened(.09))
		land.tag=Vector2.ZERO
		land.block(b+Z*.48,Vector3(.31,.43,1.59),c.lightened(.29))
		for j in 3:
			var foam:=b+Vector3(r(-.17,.18),r(.18,.57),r(.14,.75))
			land.tag=Vector2(.13,4)
			land.block(foam,Vector3(r(.29,.58),r(.21,.56),r(.35,.61)),c.lightened(r(.23,.64)))
		land.tag=Vector2.ZERO
		if i%3==0:
			land.block(a,Vector3(.51,.18,.8),c.lightened(.14))

func ash_tint(i:int)->float:
	return .12+sin(float(i)*4.73)*.14

func _pad(o:Vector3,s:float,petals:bool)->void:
	far.tag=Vector2(o.x,12.)
	far.shaft(o-U*.06,o+U*.079,s,s,JADE,7,true,.71,r(0.,3.14))
	if not petals:
		far.tag=Vector2.ZERO
		return
	for i in 7:
		var a:=i*TAU/7.
		var point:=o+U*.13+Vector3(cos(a),0.,sin(a))*.61*s
		far.shaft(o+U*.11,point+U*.37*s,.18*s,.09*s,Color("e97692").lightened(.21*(i%3)),4)
	far.block(o+U*.27*s,Vector3(.34,.24,.34)*s,GOLD)
	far.tag=Vector2.ZERO

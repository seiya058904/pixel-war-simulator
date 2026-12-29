# Anatomical layers shared by the sixteen shrine spirits. Each part is built in
# joint space once, then animated in dance.gdshader as a single instanced mesh.
extends "res://roles/visitors.gd"

var role: int
var n: int

func make(kind: int, elaborate := true) -> ArrayMesh:
	role = kind
	near_detail = elaborate
	n = 12 if elaborate else 7
	if role == 3:
		offset = Vector3.UP * .48
	body()
	mask()
	knots()
	armour()
	if near_detail:
		livery()
	if role == 0:
		kabuto()
		claws()
		tide_shield()
		sabre()
	elif role == 1:
		heron()
	elif role == 2:
		fox()
	elif role == 3:
		rider()
	elif role == 4:
		bell_keeper()
	elif role == 5:
		gunner()
	elif role == 6:
		stormcaller()
	elif role == 7:
		whale()
	else:
		visitors(role)
	return finish()

# An articulated side-knot hangs clear of the lames. A dark cord borders
# the split ends so it can be read at arm's length on either uniform.
func livery()->void:
	var sign_x:float=-1. if role in [0,1,9,10,12,15] else 1.
	var root:=Vector3(.299*sign_x,.602,-.132)
	var mid:=root+Vector3(.037*sign_x,-.068,-.031)
	joint=KNOT
	var silk:=IVORY if role in [7,12,13] else BRIGHT
	rod(root,mid,.028,COPPER,5)
	squash(mid,Vector3(.048,.052,.045),GOLD,5)
	for k in 2:
		var tail:=mid+Vector3((.115-.072*k)*sign_x,-.184-.071*k,.062*k)
		sweep([mid,mid.lerp(tail,.38)+Vector3(sign_x*.028,.0,-.027),tail,tail+Vector3(.0,-.035,.009)],[.024,.047,.039,.033],[DEEP,silk,GOLD],4,.42)
	if role in [1,4,5,6,7,8,9,10,12,13,15]:return
	# Short brass-edged nape scales frame the tied ribbons in back view.
	joint=HEAD
	for s in [-1.,1.]:
		frame=Transform3D(Basis(Vector3.UP,PI-.44*s),Vector3(.144*s,1.112,.257))
		plate(Vector3.ZERO,[[-.102,.099],[.113,.087],[.131,-.026],[0,-.119],[-.134,-.014]],SHADE,GOLD,.061,.018)
		gem(Vector3(.0,.011,-.019),.062,.044,GOLD,.008)
		gem(Vector3(.0,.011,-.028),.035,.027,PAINT,.007)
	frame=Transform3D.IDENTITY

func body() -> void:
	for side in [-1.0,1.0]:
		joint = LEFT_BOOT if side < 0 else RIGHT_BOOT
		var boot := Vector3((.35 if role == 3 else .177) * side,0,0)
		if near_detail:
			lathe(boot, [
				[.016,.125,.173,-.037],[.065,.136,.183,-.042],[.148,.124,.157,-.045],
				[.19,.11,.105],[.28,.123,.13],[.328,.146,.15],[.48,.128,.12],
			], [BLACK, LEATHER, INK, SHADE, GOLD, CLOTH], 7)
			plate(boot + Vector3(0,.187,-.146), [[-.072,.089],[.072,.089],[.09,-.025],[0,-.068],[-.09,-.025]], INK, COPPER, .037)
			stamp(boot+Vector3(0,.201,-.174),.021,.026,["..2..",".212.","21112","..1.."],[GOLD,SUN])
			sweep([boot+Vector3(-.103,.085,-.123),boot+Vector3(-.055,.132,-.183),boot+Vector3(.0,.145,-.19),boot+Vector3(.055,.132,-.183),boot+Vector3(.103,.085,-.123)],[.022],[GOLD],4)
		else:
			lathe(boot,[[.01,.138,.186,-.045],[.152,.125,.159,-.042],[.48,.144,.135]], [LEATHER,INK],5)
		joint = LEFT_LAME if side < 0 else RIGHT_LAME
		frame = Transform3D(Basis(Vector3.UP, -side*.59) * Basis(Vector3.RIGHT, .31), Vector3(.185*side,.455,-.219))
		if role in [4,6,11,12]:
			plate(Vector3(.027*side,-.056,.0), [[-.128,.19],[.12,.19],[.2,-.156],[0,-.191],[-.203,-.154]], PAINT, INK, .075)
			plate(Vector3(.027*side,-.056,-.016), [[-.202,-.14],[0,-.175],[.201,-.132],[.2,-.156],[0,-.191],[-.203,-.154]], IVORY, BONE, .014,.019,Vector2(0,-.18))
			frame = Transform3D.IDENTITY
			continue
		if near_detail:
			plate(Vector3.ZERO, [[-.128,.15],[.114,.15],[.15,-.109],[0,-.156],[-.15,-.109]], DEEP, INK, .064)
		for j in (3 if near_detail else 1):
			var stretch: float = .0 if near_detail else .16
			plate(Vector3(0,.098 - j*.08,-.038+j*.008), [[-.123,.037],[.123,.037],[.129,-.033-stretch],[0,-.064-stretch],[-.129,-.033-stretch]], [PAINT,SHADE,PAINT][j], GOLD if j==2 else INK, .034, .022)
		if near_detail:
			for j in [-.077, .077]:
				gem(Vector3(j,.09,-.058), .015,.016,SUN,.005)
		frame = Transform3D.IDENTITY
	joint = BODY
	var chest: int = IVORY if role == 4 else PAINT
	var scarf: int = IVORY if role in [0,1,3,7] else BRIGHT
	if role in [4,6]:
		lathe(Vector3.ZERO,[[.218,.414,.343],[.272,.433,.357],[.551,.29,.223]], [DEEP,SHADE],n)
	lathe(Vector3.ZERO, [[.38,.291,.222],[.56,.316,.23],[.594,.294,.196],[.651,.31,.25],[.764,.328,.26],[.871,.318,.23],[.94,.236,.185]], [CLOTH,LEATHER,BONE,SHADE,chest,INK], n)
	if near_detail and role in [0,3,5,7]:
		plate(Vector3(0,.772,-.251), [[-.217,.042],[.217,.042],[.17,-.016],[0,-.071],[-.17,-.016]], DEEP, GOLD)
		gem(Vector3(0,.751,-.284),.052,.052, GOLD)
		gem(Vector3(0,.757,-.302),.021,.03, GEM,.011)
	elif near_detail:
		for s in [-1.,1.]:
			sweep([Vector3(s*.243,.879,-.15),Vector3(s*.137,.773,-.244),Vector3(-.05*s,.639,-.25)], [.039],[IVORY if role != 4 else BRIGHT],5,.62)
	course(Vector3(.0,.914,.0),Vector3(.612,.099,.544),scarf,.101)
	if near_detail:
		stamp(Vector3(.0,.913,-.269),.022,.019,["11112221111221111","11222221122211112","22211112221111222"],[scarf,BONE if scarf==IVORY else PAINT])
	for s in [-1.0,1.0]:
		if role == 14:
			# The wrestler's linked sleeves and closing paws replace the
			# generic weapon grip. Keep the shoulder plates on the torso.
			joint = BODY
			course(Vector3(.395*s,.816,.0),Vector3(.317,.184,.369),PAINT,.076,BRIGHT,GOLD)
			continue
		joint = SWORD if s < 0 else SHIELD
		bend = -1.
		var arm := Vector3(s*.356,.776,.0)
		if role in [4,6,2,11,12]:
			var trim: int = IVORY if role != 4 else BRIGHT
			sweep([arm,arm + Vector3(s*.074,-.129,-.09),arm+Vector3(s*.092,-.146,-.196),arm+Vector3(s*.092,-.146,-.234),arm+Vector3(s*.092,-.146,-.245)],[.108,.138,.167,.175,.156],[chest,chest,trim,INK],8,1.32, Vector3.UP)
		else:
			sweep([arm,arm + Vector3(s*.074,-.12,-.09),arm+Vector3(s*.092,-.105,-.266)],[.125,.112,.09],[INK,CLOTH])
		bend = 1.
		var hand := arm + Vector3(s*.092,-.105,-.286)
		course(hand,Vector3(.194,.191,.195),CLOTH,.042,IRON)
		if near_detail:
			for k in 3:
				var finger := hand + Vector3(.0,.046-k*.048,-.089)
				rod(finger+Vector3.LEFT*.059,finger+Vector3.RIGHT*.059,.027, LEATHER if role in [2,4,6] else IRON,5)
			rod(hand+Vector3(-.058*s,.069,-.064),hand+Vector3(-.089*s,.022,-.094),.035,LEATHER,6)
			rod(hand+Vector3.BACK*.074,hand+Vector3.BACK*.114,.113,GOLD,7)
			# Inset iron knuckle guards, visible on the outside of the fist.
			frame=Transform3D(Basis(Vector3.UP,-s*PI*.5),hand+Vector3(s*.093,.0,.0))
			plate(Vector3.ZERO,[[-.061,.065],[.061,.065],[.067,-.042],[.0,-.081],[-.067,-.042]],IRON,GOLD,.011,.012)
			gem(Vector3(.0,.0,-.014),.038,.049,SUN,.013)
			gem(Vector3(.0,.0,-.028),.014,.023,PAINT,.008)
			frame=Transform3D.IDENTITY
		if role in [4,6,2,11,12]:
			continue
		bend = 0.
		course(arm+Vector3.UP*.088,Vector3(.259,.094,.282),PAINT,.055,GOLD)
		course(arm,Vector3(.331,.094,.348),PAINT,.072,BRIGHT,SHADE)
		if near_detail:
			lathe(arm, [[-.096,.188,.205],[-.074,.184,.199],[-.038,.168,.177]], [GOLD,SHADE],7)
			stamp(arm+Vector3(s*.015,.008,-.181),.023,.022,[".11211.","...1...","1.121.1",".11211.","...1..."],[GOLD,SUN])
		bend = 1.
	if role in [1,2,4,7,9,11,12,13,14]:
		return
	joint = RIBBON
	for s in [-1.0,1.0]:
		var p := Vector3(.14*s,.938,.19)
		var end := Vector3(.28*s,.818 + s*.046,.776 - s*.104)
		var mid := Vector3(.246*s,.964,.474)
		bend = .85
		quad(p+Vector3.UP*.075,p-Vector3.UP*.075,mid-Vector3.UP*.076,mid+Vector3.UP*.076,PAINT,Vector3.RIGHT*s)
		quad(p+Vector3.UP*.075,p-Vector3.UP*.075,mid-Vector3.UP*.076,mid+Vector3.UP*.076,PAINT,Vector3.LEFT*s)
		# Weight kept identical on the seam.
		quad(mid+Vector3.UP*.076,mid-Vector3.UP*.076,end-Vector3.UP*.036,end+Vector3.UP*.106,BRIGHT,Vector3.RIGHT*s)
		quad(mid+Vector3.UP*.076,mid-Vector3.UP*.076,end-Vector3.UP*.036,end+Vector3.UP*.106,BRIGHT,Vector3.LEFT*s)
		bend = 1.

func knots() -> void:
	joint = BODY
	var cord: int = PAINT if role == 4 else IVORY
	var p := Vector3(0,.59,-.278)
	if near_detail:
		for s in [-1.,1.]:
			sweep([p+Vector3(s*.016,.012,-.018),p+Vector3(s*.072,.051,.003),p+Vector3(s*.129,.02,.007),p+Vector3(s*.122,-.035,.006),p+Vector3(s*.068,-.04,-.01),p+Vector3(.0,.017,-.028)],[.034],[cord],5,1.,Vector3.BACK,false)
			sweep([p+Vector3(s*.049,-.011,-.018),p+Vector3(s*.093,-.109,-.037),p+Vector3(s*.109,-.127,-.039),p+Vector3(s*.137,-.221,-.061)], [.016,.023,.028,.039],[cord,GOLD,cord],5)
	squash(p+Vector3.FORWARD*.034,Vector3(.062,.063,.059),cord,6)

# Scale courses on the back and small stitches on the front skirt read
# from opposite sides of the same formation.
func armour() -> void:
	if role not in [1,2,4,7,8,9,11,12,13,15]:
		joint=BODY
		for j in (3 if near_detail else 1):
			course(Vector3(0,.771-.146*j,.196+.017*j),Vector3(.524,.152 if near_detail else .354,.138),SHADE if j%2 else PAINT,.051,GOLD)
			if near_detail:
				course(Vector3(0,.706-.146*j,.256+.017*j),Vector3(.481,.024,.034),INK)
		if near_detail:
			frame=Transform3D(Basis(Vector3.UP,PI),Vector3(.0,.673,.293))
			stamp(Vector3.ZERO,.029,.047,["...1...",".12121.","1222221","..121..",".11.11."],[GOLD,SUN])
			frame=Transform3D.IDENTITY
	if near_detail and role not in [4,6,11,12]:
		for s in [-1.,1.]:
			joint=LEFT_LAME if s<.0 else RIGHT_LAME
			frame=Transform3D(Basis(Vector3.UP,-s*.59)*Basis(Vector3.RIGHT,.31),Vector3(.185*s,.455,-.219))
			stamp(Vector3(.0,.013,-.061),.018,.012,["11..11..11","22..22..22"],[GOLD,SUN])
			frame=Transform3D.IDENTITY
	joint=BODY

func mask() -> void:
	joint = HEAD
	course(Vector3(0,.985,0),Vector3(.496,.107,.486),INK,.128)
	course(Vector3(0,1.127,0),Vector3(.582,.209,.54),BLACK,.134)
	for side in [-1.0,1.0]:
		var p := Vector3(.117*side,1.102,-.279)
		joint = EYES
		if near_detail:
			# Wide-eyed scouts, narrow sentries, calm attendant spirits and
			# heavy brows are also visible while the book camera turns.
			var gaze := ["....111","..11221","1113221",".11221.","..111.."]
			if role in [2,10,13,15]:
				gaze = ["..111..",".13221.","1122211",".12221.","..111.."]
			elif role in [1,3,8]:
				gaze = [".....11","...1121","111322.","12221..",".111..."]
			elif role in [4,6,11,12]:
				gaze = [".......",".11111.","1123221","..1221.","...11.."]
			elif role in [7,9,14]:
				gaze = ["......1","...1111","1113221","122221.",".1111.."]
			stamp(p,.023,.019,gaze,[EYE,CORE,WHITE],side < .0,EYE)
		else:
			frame = Transform3D(Basis(Vector3.BACK,.26*side),p)
			course(Vector3.ZERO,Vector3(.148,.072,.032),EYE)
			frame = Transform3D.IDENTITY
		joint = HEAD
		if near_detail:
			stamp(Vector3(.111*side,1.018,-.255),.016,.028,["..11.11","11.22.."],[GOLD,SUN],side < .0,COPPER)
			frame = Transform3D(Basis(Vector3.UP,-side*.776),Vector3(side*.226,1.081,-.214))
			plate(Vector3.ZERO,[[-.037,.092],[.049,.074],[.047,-.041],[.0,-.084],[-.038,-.039]],DEEP,COPPER,.036,.013)
			stamp(Vector3(.0,.013,-.016),.014,.018,["..1..",".121.","11211","..1..",".121.","..1.."],[GOLD,SUN],side<.0,COPPER)
			frame = Transform3D.IDENTITY

func kabuto() -> void:
	joint = HEAD
	course(Vector3(0,1.205,-.039),Vector3(.746,.041,.741),GOLD,.163,SUN,COPPER)
	course(Vector3(0,1.246,-.026),Vector3(.72,.053,.704),SHADE,.143,PAINT,PAINT)
	course(Vector3(0,1.323,0),Vector3(.644,.123,.634),PAINT,.163,BRIGHT)
	course(Vector3(0,1.397,0),Vector3(.521,.072,.502),PAINT,.115,BRIGHT)
	course(Vector3(0,1.456,0),Vector3(.301,.056,.297),GOLD,.083,PAINT)
	course(Vector3(0,1.501,0),Vector3(.216,.05,.214),DEEP,.065,BRIGHT)
	for side in [-1.0,1.0]:
		frame = Transform3D(Basis(Vector3.UP,-side*1.18) * Basis(Vector3.RIGHT,.374),Vector3(.32*side,1.095,-.045))
		plate(Vector3.ZERO, [[-.201,.146],[.193,.146],[.196,-.094],[.057,-.158],[-.19,-.105]], INK, INK,.064)
		for j in (3 if near_detail else 0):
			plate(Vector3(0,.086 - j*.076,-.047+j*.008), [[-.197,.026],[.192,.025],[.209,-.041],[.0,-.071],[-.216,-.043]], [PAINT,SHADE,PAINT][j], GOLD if j==2 else INK, .034,.029)
		frame = Transform3D.IDENTITY
		if near_detail:
			for crown in [Vector3(.119,1.329,.32),Vector3(.079,1.408,.259)]:
				course(Vector3(crown.x*side,crown.y,0),Vector3(.027,.09,crown.z*2.),GOLD,.0,SUN)
			frame = Transform3D(Basis(Vector3.UP,-side*PI*.5),Vector3(.32*side,1.319,.0))
			stamp(Vector3.ZERO,.018,.022,["..1...1...1..",".121.121.121.","1121112111211","...111.111..."],[GOLD,SUN],side<.0,COPPER)
			frame = Transform3D.IDENTITY
			course(Vector3(.281*side,1.17,-.25),Vector3(.115,.127,.087),GOLD,.024,SUN)
			stamp(Vector3(.284*side,1.17,-.298),.024,.022,[".1.","121",".1."],[DEEP,BRIGHT])
	if near_detail:
		# Crest knot on top, used by both foot guard and rider.
		frame = Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(.0,1.531,.0))
		stamp(Vector3.ZERO,.019,.018,["..11111..",".1222221.","122111221","121131121","121333121","121131121","122111221",".1222221.","..11111.."],[GOLD,SUN,GLOW],false,COPPER)
		frame = Transform3D.IDENTITY
		stamp(Vector3(0,1.312,-.38),.03,.074,[
			"....2....","...212...","..21112..",".2113112.","211353112",
			"211343112",".2113112.","..21112..","...212..."
		],[GOLD,SUN,DEEP,GLOW,WHITE],false,COPPER)
		for s in [-1.,1.]:
			frame=Transform3D(Basis(Vector3.UP,-s*.708),Vector3(s*.254,1.298,-.244))
			plate(Vector3.ZERO,[[-.051,.056],[.053,.056],[.065,-.025],[.0,-.086],[-.068,-.026]],GOLD,COPPER,.034,.016)
			gem(Vector3(0,.006,-.018),.044,.035,DEEP,.009)
			gem(Vector3(0,.006,-.027),.022,.019,CORE,.008)
		frame=Transform3D.IDENTITY
	else:
		gem(Vector3(0,1.307,-.414),.138,.155,GOLD)
		gem(Vector3(0,1.305,-.433),.043,.075,GLOW)

func claws() -> void:
	joint = HEAD
	for s in [-1.0,1.0]:
		frame = Transform3D(Basis(Vector3.UP,-s*.39),Vector3(.411*s,1.524,-.174))
		course(Vector3(-.078*s,-.15,.0),Vector3(.199,.117,.155),GOLD,.037,SUN)
		if near_detail:
			stamp(Vector3.ZERO,.035,.145,[
				"11111.....",".21111....","..221111..","....22111.",".1...2211.",
				".11...2211",".21...2211",".211.22222",".321122222","..3222223.",
				"...33333..","....333..."
			],[BRIGHT,PAINT,SHADE],s<0.)
			stamp(Vector3(.079*s,.089,-.079),.035,.02,["11.",".11"],[TINT],s<0.)
			stamp(Vector3(.089*s,-.074,-.079),.022,.024,["..111..",".12211.","1123211",".11221.","..111.."],[COPPER,GOLD,SUN],s<0.)
		else:
			stamp(Vector3.ZERO,.068,.138,["111..",".211.","1.21.","12.12","22222",".333."],[BRIGHT,PAINT,SHADE],s<0.)
		frame = Transform3D.IDENTITY

func tide_shield() -> void:
	joint = SHIELD
	frame = Transform3D(Basis(Vector3.UP,-.32)*Basis(Vector3.BACK,-.089),Vector3(.43,.646,-.432))
	rod(Vector3(0,0,.096),Vector3.ZERO,.414,INK,12,.428)
	rod(Vector3.ZERO,Vector3(0,0,-.049),.436,GOLD,12,.42)
	rod(Vector3(0,0,-.048),Vector3(0,0,-.112),.395,DEEP,12,.32)
	for j in 12:
		var alpha := TAU*j/12.0
		var d := Vector3(sin(alpha),cos(alpha),0)
		var side := Vector3(d.y,-d.x,0)
		var a := .124*d+Vector3.FORWARD*.162
		var b := .348*d + Vector3.FORWARD*.092
		var c := .415*d + Vector3.FORWARD*.067
		var l := b-side*.086
		var r := b+side*.086
		var m := .294*d + Vector3.FORWARD*.14
		tri(a,l,m,SHADE,Vector3.FORWARD)
		tri(a,r,m,PAINT,Vector3.FORWARD)
		tri(l,c,m,PAINT,Vector3.FORWARD)
		tri(r,c,m,BRIGHT,Vector3.FORWARD)
		if near_detail and j % 2 == 0:
			gem(.338*d+Vector3.FORWARD*.121,.028,.03,SUN,.023)
			rod(.435*d+Vector3.FORWARD*.021,.422*d+Vector3.FORWARD*.076,.019,COPPER,5,.016)
		elif near_detail:
			# A second tier of shallow enamel fins formerly hidden in the
			# spaces between the twelve outer bosses.
			tri(.224*d+Vector3.FORWARD*.166,.312*d+side*.047+Vector3.FORWARD*.139,.312*d-side*.047+Vector3.FORWARD*.139,TINT,Vector3.FORWARD)
			gem(.402*d+Vector3.FORWARD*.073,.017,.021,GOLD,.012)
	rod(Vector3(0,0,-.092),Vector3(0,0,-.165),.206,GOLD,10,.159)
	rod(Vector3(0,0,-.165),Vector3(0,0,-.189),.144,INK,10,.124)
	if near_detail:
		stamp(Vector3(.0,.0,-.207),.022,.052,[
			".....1.....","....121....","...12221...","..1223221..",".122343221.",
			"12234333221",".122333221.","..1223221..","...12221...","....121....",".....1....."
		],[GOLD,SUN,GEM,WHITE],false,COPPER)
	else:
		gem(Vector3(0,0,-.19),.107,.121,SUN,.048)
		gem(Vector3(0,0,-.231),.041,.06,GEM,.036)
	frame = Transform3D.IDENTITY

func sabre() -> void:
	joint = SWORD
	frame = Transform3D(Basis(Vector3.UP, .42)*Basis(Vector3.BACK,.534)*Basis(Vector3.RIGHT,-.472),Vector3(-.449,.68,-.294))
	edge_arc(Vector3(-.076,1.102,-.027),Vector3(0,.59,-.027),.126)
	rod(Vector3(0,-.224,0),Vector3(0,.164,0),.045,CLOTH)
	rod(Vector3(0,-.175,0),Vector3(0,-.231,0),.057,GOLD)
	rod(Vector3(-.15,.189,0),Vector3(.155,.16,0),.05,GOLD)
	plate(Vector3(0,.17,-.029),[[.054,0],[.105,.55],[-.076,.931],[-.115,.59],[-.061,0]],SILVER,PEARL,.057,.046,Vector2(-.021,.466))
	tri(Vector3(.054,.176,-.03),Vector3(.105,.72,-.03),Vector3(.136,.73,-.03), WHITE,Vector3.FORWARD)
	tri(Vector3(.105,.72,-.03),Vector3(-.076,1.101,-.03),Vector3(.136,.73,-.03), PEARL,Vector3.FORWARD)
	if near_detail:
		stamp(Vector3(.001,.611,-.082),.024,.018,[
			"...1..","..11..","..1...",".1111.","...11.","...1..","..11..","..1..."
		],[IVORY],false,GOLD)
		for j in 3:
			course(Vector3(.0,.055-j*.078,.0),Vector3(.089,.024,.089),PAINT,.02)
		plate(Vector3(-.022,.409,-.09),[[-.016,-.126],[.015,-.139],[.023,-.003],[.0,.034]],GOLD,COPPER,.058,.008)
		gem(Vector3(.0,.301,-.107),.027,.044,RUNE,.012)
	gem(Vector3(0,.19,-.05),.066,.083,GOLD)
	gem(Vector3(0,.19,-.07),.035,.053,GLOW)
	frame = Transform3D.IDENTITY

func heron() -> void:
	joint = HEAD
	course(Vector3(.0,1.201,.0),Vector3(.756,.054,.718),GOLD,.168,SUN)
	course(Vector3(.0,1.251,.0),Vector3(.722,.063,.699),IVORY,.144,SNOW)
	course(Vector3(.0,1.308,.0),Vector3(.619,.075,.591),IVORY,.14,SNOW)
	course(Vector3(.0,1.389,.0),Vector3(.432,.108,.394),INLAY,.098,IVORY)
	sweep([Vector3(0,1.304,.064),Vector3(0,1.474,.108),Vector3(0,1.554,.036),Vector3(0,1.589,-.107),Vector3(0,1.567,-.236)],[.17,.132,.139,.132,.106], [INLAY,IVORY,IVORY,BONE],8)
	sweep([Vector3(0,1.568,-.201),Vector3(0,1.529,-.301),Vector3(0,1.391,-.598)],[.087,.059,.005],[GOLD,SUN],6)
	charm(Vector3(0,1.265,-.359),1.032,GEM)
	for s in [-1.,1.]:
		frame = Transform3D(Basis(Vector3.UP,-s*1.29),Vector3(.112*s,1.605,-.156))
		stamp(Vector3.ZERO,.024,.025,["....111","1111211",".12211."],[BLACK,GLOW])
		frame = Transform3D.IDENTITY
		sweep([Vector3(.03*s,1.636,-.023),Vector3(.062*s,1.677,.155),Vector3(.114*s,1.61,.441),Vector3(.129*s,1.632,.785)],[.038,.067,.072,.004],[DEEP,PAINT,BRIGHT],5,.61,Vector3.RIGHT)
		frame = Transform3D(Basis(Vector3.UP,-s*1.018),Vector3(s*.318,1.216,-.126))
		squash(Vector3.ZERO,Vector3(.069,.067,.039),GOLD,7)
		frame = Transform3D.IDENTITY
		for j in 3:
			var root := Vector3(.226*s,1.189,.066 + j*.055)
			var end := Vector3((.54-.091*j)*s,.785-.092*j,.265 + j*.18)
			sweep([root,root.lerp(end,.542)+Vector3(.026*s,.08,.028),end],[.123,.145,.005],[IVORY,INLAY],5,.403,Vector3.RIGHT)
	joint = CLOAK
	for j in range(-4,5):
		var x := .135*j
		var root := Vector3(.38*x,.939,.166)
		var end := Vector3(1.113*x,.277+absf(x)*.3,.722-x*x*.5)
		bend = .49
		sweep([root,root.lerp(end,.634),end],[.096,.118,.007],[SHADE if j%2 else IVORY, PAINT if j%2 else INLAY],5,.39)
	bend = 1.
	joint = SWORD
	frame = Transform3D(Basis(Vector3.BACK,.136)*Basis(Vector3.RIGHT,-.375),Vector3(-.449,.683,-.294))
	edge_arc(Vector3(0,1.496,-.057),Vector3(0,1.146,-.051),.12)
	rod(Vector3(0,-.63,0),Vector3(0,.923,0),.036,DEEP,7)
	rod(Vector3(0,-.66,0),Vector3(0,-.519,0),.049,GOLD)
	rod(Vector3(0,.79,0),Vector3(0,.846,0),.07,GOLD)
	rod(Vector3(0,.884,0),Vector3(0,.982,0),.096,GOLD,7,.056)
	plate(Vector3(0,.94,-.025), [[0,.558],[.134,.187],[.077,.151],[.041,0],[-.041,0],[-.077,.151],[-.134,.187]], PEARL, SILVER, .048,.081,Vector2(0,.183))
	if near_detail:
		stamp(Vector3(.0,1.134,-.101),.019,.021,["..1..",".111.",".121.","11211","..2..","..1..","..1.."],[PAINT,GOLD])
		for j in 4:
			rod(Vector3(0,.29+j*.061,0),Vector3(0,.309+j*.061,0),.042,GOLD,5)
	else:
		gem(Vector3(0,1.112,-.104),.036,.112,PAINT,.014)
	for s in [-1.,1.]:
		sweep([Vector3(0,.811,0),Vector3(.088*s,.79,.096),Vector3(.149*s,.628,.169),Vector3(.134*s,.52,.347)],[.025,.052,.044,.012],[GOLD,PAINT,BRIGHT],5,.5)
	frame = Transform3D.IDENTITY

func fox() -> void:
	joint = HEAD
	course(Vector3(0,1.206,.0),Vector3(.741,.059,.714),PAINT,.144,BRIGHT)
	course(Vector3(0,1.272,.0),Vector3(.728,.102,.689),IVORY,.15,SNOW)
	course(Vector3(0,1.361,.0),Vector3(.652,.092,.543),IVORY,.143,SNOW)
	course(Vector3(0,1.438,.0),Vector3(.414,.082,.342),INLAY,.081,IVORY)
	sweep([Vector3(0,1.31,-.179),Vector3(0,1.254,-.355),Vector3(0,1.232,-.479),Vector3(0,1.25,-.506)],[.172,.142,.055,.023],[IVORY,IVORY,DEEP],8,.593,Vector3.UP)
	for s in [-1.,1.]:
		frame = Transform3D(Basis(Vector3.UP,-s*.543) * Basis(Vector3.BACK,-s*.23),Vector3(.211*s,1.318,-.292))
		stamp(Vector3(.0,.0,-.046),.023,.052,["......111","..111111.",".1122211.","11111...."],[PAINT,DEEP],s<.0)
		frame = Transform3D(Basis(Vector3.UP,-s*.364) * Basis(Vector3.BACK,-s*.39),Vector3(.248*s,1.446,-.052))
		stamp(Vector3(.0,.086,.024),.032,.112,[
			"...11...","...11...","..1111..","..1221..","..1221..",".112211.",
			".122221.",".122321.","11233211","12233221","11111111","11111111"
		],[IVORY,PAINT,DEEP],s<.0,BONE)
		frame = Transform3D.IDENTITY
		sweep([Vector3(.238*s,1.24,-.108),Vector3(.304*s,1.119,-.067),Vector3(.332*s,.926,.0),Vector3(.405*s,.86,-.054)],[.1,.096,.081,.038],[IVORY,INLAY,BONE],6,.633,Vector3.RIGHT)
		sweep([Vector3(.245*s,1.233,.071),Vector3(.287*s,1.061,.155),Vector3(.341*s,.706,.356),Vector3(.412*s,.637,.443)],[.157,.166,.133,.011],[PAINT,SHADE,DEEP],6,.67,Vector3.RIGHT)
	stamp(Vector3(.0,1.383,-.286),.024,.047,["..1..",".111.","11211",".111.","..1.."],[PAINT,GOLD])
	course(Vector3(0,1.252,-.482),Vector3(.071,.049,.063),DEEP,.016,INK)
	joint = BODY
	sweep([Vector3(.15,.534,.238),Vector3(-.236,1.083,.331),Vector3(-.267,1.122,.344)], [.096,.129,.153],[LEATHER,GOLD])
	for i in 3:
		var root := Vector3(-.19,.99,.314)
		var end := Vector3(-.494+i*.086,1.329+i*.04,.391)
		rod(root,end,.019,WOOD,5)
		sweep([end.lerp(root,.27),end,end+Vector3(.0,.034,.0)],[.026,.048,.041],[PAINT,BRIGHT],4,.49)
	for j in [-1.,0.,1.]:
		joint = RIBBON
		bend = .55 + absf(j)*.24
		var root := Vector3(.144*j,.495,.211)
		var p := Vector3(.438*j,.448,.513-absf(j)*.052)
		var arc := Vector3(.567*j,.623,.734)
		var tip := Vector3(.574*j,.79,.859)
		sweep([root,p,arc,tip,Vector3(.474*j,.965+.244*(1.-absf(j)),.928)],[.068,.171,.184,.121,.006],[DEEP,PAINT,IVORY,INLAY],7)
	bend = 1.
	joint = SHIELD
	frame = Transform3D(Basis(Vector3.UP,-1.017)*Basis(Vector3.BACK,-.233),Vector3(.443,.699,-.372))
	for s in [-1.,1.]:
		sweep([Vector3.ZERO,Vector3(0,.124*s,0),Vector3(.002,.172*s,.01),Vector3(.019,.372*s,.181),Vector3(.041,.521*s,.268),Vector3(.036,.659*s,.202)], [.034,.042,.052,.039,.036,.022], [INK,GOLD,PAINT,SHADE,GOLD],6,.864,Vector3.RIGHT)
		joint = DRAW
		rod(Vector3(.036,.617*s,.217),Vector3(.016,0,.265),.008,IVORY,4)
		joint = SHIELD
	frame = Transform3D.IDENTITY
	joint = SHAFT
	rod(Vector3(0,.856,-.335),Vector3(0,.856,-1.093),.014,WOOD,5)
	sweep([Vector3(0,.856,-1.032),Vector3(0,.856,-1.079),Vector3(0,.856,-1.176)], [.015,.052,.004],[GOLD,PEARL],5,.41)


func rider() -> void:
	kabuto()
	joint = HEAD
	for s in [-1.,1.]:
		sweep([Vector3(.241*s,1.243,-.201),Vector3(.322*s,1.308,-.211),Vector3(.33*s,1.441,-.204),Vector3(.29*s,1.572,-.183)],[.078,.063,.047,.008],[COPPER,GOLD,SUN],6)
	for i in 3:
		var x := (i-1)*.118
		sweep([Vector3(.45*x,1.43,.034),Vector3(.74*x,1.551,.186),Vector3(x,1.503,.421),Vector3(x*1.43,1.372,.653),Vector3(1.79*x,1.339,.768)], [.068,.095,.088,.044,.012],[DEEP,PAINT,SHADE,BRIGHT],6,.51,Vector3.UP)
	offset = Vector3.ZERO
	joint = MOUNT
	sweep([Vector3(0,.549,.756),Vector3(0,.563,.542),Vector3(0,.579,.148),Vector3(0,.63,-.321),Vector3(0,.636,-.582)],[.128,.334,.342,.372,.255], [LEATHER,HIDE,LEATHER,HIDE],9,.999,Vector3.UP)
	sweep([Vector3(0,.56,.652),Vector3(0,.692,.79),Vector3(.0,.669,.918),Vector3(.0,.565,.949),Vector3(.0,.534,.849),Vector3(.0,.611,.844)],[.038,.037,.032,.029,.028,.02],[FUR],6)
	sweep([Vector3(0,.577,.385),Vector3(0,.565,.293),Vector3(0,.594,-.222)],[.357,.359,.366],[GOLD,SHADE],8)
	for s in [-1.,1.]:
		for j in 2:
			joint = (TROT_A if s < 0 else TROT_B) + j*2
			var hoof := Vector3(.214*s,0.,.427 if j==0 else -.316)
			lathe(hoof, [
				[.012,.118,.161,-.036],[.132,.098,.112,.0],[.167,.112,.121,.023],
				[.302,.104,.118,.026 if j == 0 else -.034],[.454,.146,.189],[.58,.132,.158]
			], [INK,GOLD,LEATHER,HIDE,LEATHER],7)
			if near_detail:
				gem(hoof+Vector3(.0,.064,-.166),.018,.051,BLACK,.015)
		joint = MOUNT
		sweep([Vector3(.24*s,.864,.48),Vector3(.352*s,.683,.298),Vector3(.376*s,.586,.1),Vector3(.373*s,.637,-.195),Vector3(.342*s,.816,-.336)], [.028,.034,.039,.039,.029],[IVORY],6)
		sweep([Vector3(.375*s,.619,.267),Vector3(.388*s,.529,.376),Vector3(.417*s,.45,.422),Vector3(.435*s,.303,.483)], [.026,.027,.044,.072],[IVORY,GOLD,BONE],6)
		if near_detail:
			frame=Transform3D(Basis(Vector3.UP,-1.571*s),Vector3(.343*s,.614,.193))
			course(Vector3.ZERO,Vector3(.337,.266,.077),SHADE,.027,GOLD)
			stamp(Vector3(.0,.0,-.045),.032,.023,["...1...","..121..",".12221.","1223221","1122211",".11111."],[GOLD,BRIGHT,IVORY])
			frame=Transform3D.IDENTITY
		joint = BROW
		sweep([Vector3(.315*s,.879,-.395),Vector3(.439*s,1.164,-.277),Vector3(.393*s,1.181,-.193)], [.098,.034,.019],[SHADE,BRIGHT],6,.61)
		sweep([Vector3(.325*s,.766,-.412),Vector3(.38*s,.891,-.296),Vector3(.42*s,.794,-.25)], [.114,.091,.004],[PAINT,SHADE],6,.614)
		frame = Transform3D(Basis(Vector3.UP,-s*.76)*Basis(Vector3.BACK,.368*s),Vector3(.236*s,.777,-.819))
		stamp(Vector3(.0,.0,-.023),.031,.045,["....1111","..111221","11222321",".112211.","..111..."],[INK,EYE,CORE],s<.0)
		frame = Transform3D.IDENTITY
		sweep([Vector3(.182*s,.523,-.825),Vector3(.308*s,.506,-.908),Vector3(.405*s,.581,-.893),Vector3(.448*s,.717,-.844),Vector3(.46*s,.85,-.811)], [.083,.094,.081,.047,.005],[BONE,IVORY,IVORY,WHITE],7)
		sweep([Vector3(.395*s,1.137,-.277),Vector3(.348*s,.932,-.402),Vector3(.34*s,.764,-.568),Vector3(.252*s,.647,-.763)],[.018],[WOOD],5)
		squash(Vector3(.361*s,.76,-.591),Vector3(.042,.045,.051),GOLD,5)
		sweep([Vector3(.057*s,1.059,-.432),Vector3(.115*s,1.15,-.316),Vector3(.15*s,1.217,-.21)],[.119,.078,.006],[PAINT,BRIGHT],6)
	joint = BROW
	sweep([Vector3(.0,.686,-.282),Vector3(.0,.69,-.49),Vector3(.0,.664,-.741),Vector3(.0,.601,-.931)], [.238,.384,.31,.179],[DEEP,HIDE,LEATHER],9)
	course(Vector3(.0,.823,-.573),Vector3(.638,.076,.552),DEEP,.13,GOLD)
	course(Vector3(.0,.909,-.569),Vector3(.57,.116,.484),PAINT,.142,BRIGHT)
	course(Vector3(.0,.996,-.511),Vector3(.372,.073,.35),SHADE,.092,BRIGHT)
	sweep([Vector3(.0,.618,-.892),Vector3(.0,.619,-1.007),Vector3(.0,.616,-1.044)], [.191,.195,.169],[BONE,SNOUT],8,.585,Vector3.UP)
	for s in [-1.,1.]:
		rod(Vector3(.071*s,.619,-1.034),Vector3(.071*s,.617,-1.052),.041,INK,6)
		sweep([Vector3(.112*s,.466,-.947),Vector3(.113*s,.53,-.968)],[.036,.009],[IVORY],5)
	sweep([Vector3(0,.479,-.771),Vector3(0,.447,-.883),Vector3(0,.478,-.957)],[.154,.145,.141],[INK,FUR],8,.473,Vector3.UP)
	charm(Vector3(.0,.906,-.855),1.3,GLOW)

func bell_keeper() -> void:
	joint = HEAD
	lathe(Vector3.ZERO, [[1.179,.362,.37],[1.226,.353,.345],[1.34,.26,.274]], [IVORY,INK],n)
	for i in 2:
		var h := 1.248 + i*.155
		var radius := .487 - i*.179
		var rim := PackedVector3Array()
		var roof := PackedVector3Array()
		var fringe := PackedVector3Array()
		for j in 8:
			var angle := TAU*j/8.
			var lift := .065 if j%2==1 else -.011
			var spoke := Vector3(sin(angle),0,-cos(angle))
			rim.append(Vector3(0,h+lift,0) + spoke*radius)
			fringe.append(Vector3(0,h+lift-.046,0) + spoke*(radius-.006))
			roof.append(Vector3(0,h+.156+lift*.42,0) + spoke*radius*.501)
		for j in 8:
			var k := (j+1)%8
			quad(fringe[j],fringe[k],rim[k],rim[j],GOLD)
			quad(rim[j],rim[k],roof[k],roof[j],PAINT)
			tri(Vector3(0,h-.021,0),fringe[k],fringe[j],DEEP)
			tri(Vector3(0,h+.216,0),roof[j],roof[k],BRIGHT)
			if j%2==1:
				rod(rim[j],roof[j],.023,BRIGHT,5)
				if i==0:
					var p := fringe[j]
					rod(p,p+Vector3.DOWN*.069,.023,GOLD,5)
					lathe(p,[[-.232,.048,.046],[-.182,.033,.032],[-.162,.047,.046],[-.119,.038,.039],[-.103,.059,.061],[-.064,.038,.036]], [IVORY,BONE,IVORY,BONE,IVORY],4)
	course(Vector3(0,1.543,.0),Vector3(.239,.069,.241),DEEP,.04,GOLD)
	course(Vector3(0,1.604,.0),Vector3(.161,.056,.167),PAINT,.03,BRIGHT)
	charm(Vector3(0,1.459,-.286),1.073,RUNE)
	if near_detail:
		for j in 4:
			frame=Transform3D(Basis(Vector3.UP,j*PI*.5),Vector3.ZERO)
			stamp(Vector3(.0,1.257,-.468),.023,.058,["..1..",".121.","12221",".121.","..1..","..2..","..1.."],[GOLD,IVORY])
		frame=Transform3D.IDENTITY
	squash(Vector3(.0,1.65,.0), Vector3(.065,.086,.065), GOLD,6)
	for s in [-1.,1.]:
		sweep([Vector3(.211*s,1.31,.04),Vector3(.254*s,1.137,.026),Vector3(.308*s,.79,.256),Vector3(.417*s,.502,.396)],[.162,.154,.141,.084],[DEEP,SHADE,PAINT],6,.68,Vector3.RIGHT)
	joint = SWORD
	frame = Transform3D(Basis(Vector3.BACK,.168)*Basis(Vector3.RIGHT,-.131),Vector3(-.458,.659,-.301))
	rod(Vector3(0,-.644,0),Vector3(0,.683,0),.03,WOOD,6)
	rod(Vector3(0,-.648,0),Vector3(0,-.557,0),.045,GOLD,6)
	rod(Vector3(0,.593,0),Vector3(0,.692,0),.056,GOLD,6)
	ring(Vector3(.0,.952,.0),.264,.029,GOLD,16)
	for s in [-1.,1.]:
		var p := Vector3(s*.251,1.046,.0)
		squash(p,Vector3(.049,.043,.045),SUN,5)
		sweep([p,p+Vector3(s*.046,-.122,.0),p+Vector3(s*.113,-.195,.064),p+Vector3(s*.117,-.336,.129),p+Vector3(s*.067,-.428,.185)], [.019,.022,.037,.047,.015],[WOOD,IVORY,BRIGHT,PAINT],5,.43)
	squash(Vector3(.0,1.24,.0),Vector3(.058,.084,.066),GOLD,5)
	joint = CHIME
	lathe(Vector3(.0,.929,.0),[[.0,.138,.138],[.039,.134,.134],[.066,.114,.114],[.146,.099,.099],[.201,.057,.057],[.228,.027,.027],[.28,.026,.026]], [SUN,COPPER,GOLD,SUN,COPPER,GOLD],9)
	rod(Vector3(.0,.92,.0),Vector3(.0,.85,.0),.027,WOOD,5)
	squash(Vector3(.0,.868,.0),Vector3(.044,.047,.044),SUN,6)
	frame = Transform3D.IDENTITY

func gunner() -> void:
	joint = HEAD
	hood(PAINT,GOLD,SHADE)
	course(Vector3(.0,1.433,.0),Vector3(.314,.079,.286),DEEP,.094,GOLD)
	course(Vector3(.0,1.486,.0),Vector3(.166,.053,.165),GOLD,.039,SUN)
	for s in [-1.,1.]:
		sweep([Vector3(.218*s,1.205,.098),Vector3(.264*s,1.073,.125),Vector3(.309*s,.939,.166)],[.113,.119,.125],[SHADE,DEEP],6)
	charm(Vector3(.0,1.281,-.355),1.155,INK)
	for s in [-1.,1.]:
		sweep([Vector3(.0,1.397,.089),Vector3(.071*s,1.456,.217),Vector3(.184*s,1.416,.391),Vector3(.219*s,1.387,.603)], [.054,.071,.068,.021],[GOLD,BRIGHT,PAINT],5,.55)
		joint = BODY
		var bomb := Vector3(.37*s,.439,.133)
		squash(bomb,Vector3(.145,.138,.144),INK,7)
		rod(bomb + Vector3.UP*.109,bomb+Vector3.UP*.163,.048,GOLD,6)
		sweep([bomb + Vector3.UP*.16,bomb+Vector3(.029*s,.204,0),bomb+Vector3(.078*s,.221,.024)],[.014],[BONE],5)
		gem(bomb+Vector3(.045*s,0,-.136),.034,.048,GLOW)
	joint = SWORD
	frame = Transform3D(Basis(Vector3.RIGHT,.246),Vector3(-.466,1.054,-.071))
	var path := []
	for z in [.706,.666,.634,.514,.492,.328,.28,-.318,-.369,-.63,-.676,-.807,-.846]:
		path.append(Vector3(0,0,z))
	sweep(path,[.109,.17,.196,.2,.172,.184,.203,.211,.196,.22,.257,.257,.227],[GOLD,WOOD,COPPER,GOLD,DEEP,GOLD,SHADE,GOLD,DEEP,GOLD,COPPER,SUN],11,1.,Vector3.UP,false)
	rod(Vector3(0,0,-.824),Vector3(0,0,-.849),.175,BLACK,11)
	ring(Vector3(0,0,-.849),.194,.027,GOLD,11)
	rod(Vector3(0,-.086,-.294),Vector3(0,-.469,-.138),.047,WOOD,6)
	for j in [-.493,.093]:
		rod(Vector3(.0,.0,j-.027),Vector3(.0,.0,j+.026),.214,GOLD,11)
		squash(Vector3(-.199,.033,j),Vector3(.041,.041,.038),SUN,5)
	rod(Vector3(-.198,0,-.103),Vector3(-.237,0,-.103),.124,GOLD,9)
	rod(Vector3(-.234,0,-.103),Vector3(-.247,0,-.103),.084,DEEP,8)
	if near_detail:
		var barrel := frame
		frame = barrel * Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-.264,0,-.103))
		stamp(Vector3.ZERO,.019,.036,["...111.","..1112.",".11222.","1212211","1222211",".11111."],[GLOW,SUN])
		frame=barrel
	sweep([Vector3(0,.0,.368),Vector3(.0,.217,.421),Vector3(.0,.27,.481)], [.043,.039,.024],[COPPER,GOLD])
	sweep([Vector3(.0,.27,.481),Vector3(.0,.321,.512),Vector3(.0,.301,.579)],[.019],[WOOD],5)
	squash(Vector3(.0,.302,.572), Vector3(.05,.053,.047), RUNE,5)
	frame = Transform3D.IDENTITY


func stormcaller() -> void:
	joint = HEAD
	hood(PAINT,GOLD,SHADE)
	stamp(Vector3(0,1.291,-.365),.026,.058,["..11.","..11.",".11..",".1121","...1.","..1.."],[RUNE,SUN])
	for s in [-1.,1.]:
		sweep([Vector3(.284*s,1.186,.034),Vector3(.292*s,1.089,.091),Vector3(.361*s,.93,.135)],[.128,.151,.044],[SHADE,PAINT],6)
		sweep([Vector3(.269*s,1.276,-.151),Vector3(.329*s,1.34,-.16),Vector3(.296*s,1.429,-.162),Vector3(.354*s,1.468,-.162)],[.058,.039,.033,.007],[GOLD,SUN,RUNE],5)
		joint = SWORD if s<0. else SHIELD
		squash(Vector3(.476*s,.77,-.323), Vector3(.088,.098,.084),GLOW,5)
		gem(Vector3(.476*s,.777,-.393),.053,.113,RUNE,.051)
		joint = HEAD
	joint = RING
	var spine := [Vector3(.0,1.574,.433),Vector3(.0,1.72,.18),Vector3(.0,1.713,-.031),Vector3(.0,1.676,-.263)]
	sweep(spine,[.047,.237,.238,.106],[SHADE,PAINT,BRIGHT],7,.531,Vector3.UP)
	sweep([Vector3(0,1.669,.259),Vector3(.065,1.58,.555),Vector3(.288,1.437,.841),Vector3(.237,1.257,1.096),Vector3(.124,1.207,1.22)], [.067,.058,.031,.021,.004],[DEEP,SHADE,PAINT,BRIGHT],6)
	for s in [-1.,1.]:
		joint = RING
		sweep([Vector3(.127*s,1.699,-.132),Vector3(.191*s,1.807,-.143),Vector3(.304*s,1.874,-.156),Vector3(.392*s,1.888,-.159)],[.047,.038,.025,.003],[SHADE,PAINT,BRIGHT],5)
		frame = Transform3D(Basis(Vector3.UP,-.649*s)*Basis(Vector3.BACK,-.28*s),Vector3(.139*s,1.686,-.216))
		gem(Vector3.ZERO,.081,.038,INK,.024)
		gem(Vector3(.0,.0,-.021),.067,.026,RUNE,.011)
		frame = Transform3D.IDENTITY
		joint = WING_L if s < 0. else WING_R
		var a := Vector3(.119*s,1.735,-.162)
		var b := Vector3(.458*s,1.715,-.066)
		var c := Vector3(.914*s,1.461,.016)
		var d := Vector3(.493*s,1.557,.239)
		var e := Vector3(.143*s,1.62,.318)
		var middle := Vector3(.374*s,1.731,.108)
		var low := Vector3(.341*s,1.563,.069)
		tri(a,b,middle,BRIGHT,Vector3.UP)
		tri(b,c,middle,PAINT,Vector3.UP)
		tri(c,d,middle,SHADE,Vector3.UP)
		tri(d,e,middle,PAINT,Vector3.UP)
		tri(e,a,middle,PAINT,Vector3.UP)
		tri(a,b,low,IVORY,Vector3.DOWN)
		tri(b,c,low,IVORY,Vector3.DOWN)
		tri(c,d,low,INLAY,Vector3.DOWN)
		tri(d,e,low,BONE,Vector3.DOWN)
		tri(e,a,low,INLAY,Vector3.DOWN)
		sweep([a,b,c],[.045,.049,.004],[PAINT,BRIGHT],6)
		for j in 2:
			var p := Vector3((.445+j*.184)*s,1.603-j*.103,-.087)
			stamp(p,.028,.031,["...11","..11.","..11.",".11..","11111","..11.","..11.",".11..",".1..."],[RUNE],s<0.)

func whale() -> void:
	joint = HEAD
	sweep([Vector3(0,1.339,.42),Vector3(0,1.356,.244),Vector3(0,1.393,-.134),Vector3(0,1.403,-.356),Vector3(0,1.388,-.422)], [.144,.28,.394,.339,.255],[SHADE,PAINT,SHADE,PAINT],9,.535,Vector3.UP)
	sweep([Vector3(.0,1.348,-.409),Vector3(0,1.327,-.448),Vector3(0,1.277,-.451)], [.263,.245,.18],[INLAY,IVORY],8,.354,Vector3.UP)
	course(Vector3(.0,1.542,-.072),Vector3(.45,.109,.464),SHADE,.081,PAINT)
	course(Vector3(.0,1.619,-.128),Vector3(.275,.064,.247),PAINT,.065,BRIGHT)
	if near_detail:
		# A pair of breaking wave crests gives the whale a distinct profile
		# above its blunt forehead. Separate the gold keel from the glaze.
		lathe(Vector3(.0,1.634,-.071),[[.0,.139,.127],[.028,.127,.117],[.069,.092,.091]],[GOLD,DEEP],8)
		for s in [-1.,1.]:
			var curl:=[Vector3(.029*s,1.666,-.075),Vector3(.059*s,1.742,-.057),Vector3(.132*s,1.789,-.022),Vector3(.214*s,1.763,.012),Vector3(.244*s,1.715,.051)]
			sweep(curl,[.044,.041,.033,.022,.004],[SHADE,BRIGHT,TINT,IVORY],5,.78)
			frame=Transform3D(Basis(Vector3.UP,-s*1.384),Vector3(.357*s,1.389,-.133))
			stamp(Vector3.ZERO,.024,.036,[".11....11.",".21.11.21.","..111111..","...2222..."],[GOLD,IVORY],s<0.,COPPER)
			frame=Transform3D.IDENTITY
			sweep([Vector3(.125*s,1.267,-.444),Vector3(.244*s,1.292,-.407),Vector3(.344*s,1.298,-.231),Vector3(.348*s,1.318,-.079)],[.017,.028,.024,.011],[COPPER,GOLD,IVORY],5)
	frame=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(.0,1.65,-.128))
	stamp(Vector3.ZERO,.024,.026,["..11111..",".1111111.","11.111.11","...111...","..11.11..",".11...11."],[IVORY])
	frame=Transform3D.IDENTITY
	for i in range(-2,3):
		var x := .075*i
		rod(Vector3(x,1.369,-.443),Vector3(.826*x,1.227,-.453),.009,BONE,4)
	for s in [-1.,1.]:
		frame = Transform3D(Basis(Vector3.UP,-1.123*s)*Basis(Vector3.BACK,.319*s),Vector3(.321*s,1.425,-.294))
		stamp(Vector3(.0,.0,-.012),.022,.042,["..11111.","11222111","1112211.",".11111.."],[DEEP,RUNE],s<.0)
		frame = Transform3D.IDENTITY
		sweep([Vector3(.071*s,1.329,.308),Vector3(.146*s,1.405,.481),Vector3(.297*s,1.468,.529),Vector3(.389*s,1.518,.468)],[.094,.126,.073,.004],[SHADE,PAINT,BRIGHT],5,.513,Vector3.UP)
		sweep([Vector3(.281*s,1.288,-.179),Vector3(.386*s,1.25,-.115),Vector3(.463*s,1.219,.052),Vector3(.53*s,1.237,.23)], [.114,.109,.076,.005],[INLAY,IVORY,BONE],6,.524,Vector3.RIGHT)
		sweep([Vector3(.291*s,1.315,-.123),Vector3(.386*s,1.287,-.069),Vector3(.463*s,1.26,.052),Vector3(.541*s,1.286,.242)], [.114,.109,.076,.005],[SHADE,PAINT,BRIGHT],6,.524,Vector3.RIGHT)
		joint = SWORD if s<0. else SHIELD
		bend = 0.
		frame = Transform3D(Basis(Vector3.BACK,-s*.341), Vector3(s*.412,.815,.0))
		lathe(Vector3.ZERO,[[-.123,.224,.231],[-.082,.224,.234],[.016,.203,.209],[.112,.142,.162]], [BONE,PAINT,SHADE],n)
		gem(Vector3(.0,-.024,-.222),.086,.067,IVORY,.027)
		frame = Transform3D.IDENTITY
		joint = CLOAK
		for i in 3:
			bend = .39
			sweep([Vector3(.22*s,.811,.125),Vector3((.192+i*.089)*s,.529,.31),Vector3((.154+i*.145)*s,.294+i*.036,.416),Vector3((.162+i*.168)*s,.162+i*.041,.446)], [.144,.115,.093,.032],[DEEP,SHADE if i%2 else PAINT,IVORY],5,.406)
		bend = 1.
		joint = HEAD
	joint = SWORD
	frame = Transform3D(Basis(Vector3.UP,.34)*Basis(Vector3.BACK,.719)*Basis(Vector3.RIGHT,-.117),Vector3(-.431,.677,-.344))
	edge_arc(Vector3(.082,.829,-.041),Vector3(.082,.397,-.044),.177)
	rod(Vector3(0,-.295,0),Vector3(0,.562,0),.049,DEEP,7)
	for h in [-.288,.149,.433]:
		rod(Vector3(.0,h,.0),Vector3(.0,h+.074,.0),.064,GOLD,7)
	sweep([Vector3(-.32,.584,0),Vector3(-.269,.584,0),Vector3(-.212,.584,0),Vector3(.204,.584,0),Vector3(.267,.584,0),Vector3(.32,.584,0)],[.205,.244,.252,.252,.244,.205],[BONE,IVORY,PAINT,IVORY,BONE],8)
	if near_detail:
		var head := frame
		for k in [-1.,1.]:
			rod(Vector3(.173*k,.584,.0),Vector3(.193*k,.584,.0),.26,GOLD,9)
		rod(Vector3(0,-.309,.0),Vector3(0,-.363,.0),.083,COPPER,7,.061)
		rod(Vector3(0,-.361,.0),Vector3(0,-.389,.0),.051,CORE,7,.025)
		for s in [-1.,1.]:
			frame = head*Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(.319*s,.584,.0))
			rod(Vector3.ZERO,Vector3.FORWARD*.037,.178,COPPER,8,.151)
			rod(Vector3.FORWARD*.037,Vector3.FORWARD*.049,.15,GOLD,8,.14)
			stamp(Vector3(.0,.0,-.052),.021,.026,["...11111...","..1222221..",".122111221.","12211.11221","1211.3.1121","121.333.121","1211.3.1121","12211.11221",".122111221.","..1222221..","...11111..."],[DEEP,SHADE,GLOW],false,INK)
		frame = head
	for face in [0.,PI]:
		var handle := frame
		frame = handle * Transform3D(Basis(Vector3.UP,face),Vector3(.0,.586,.0))
		stamp(Vector3(.0,.0,-.233),.032,.055,[
			"....11111...","...1111111..","..111...111.","..11..11.11.",
			".111..11111.","111....111..","11...11.....","..1111...111"
		],[IVORY])
		frame=handle
	frame = Transform3D.IDENTITY







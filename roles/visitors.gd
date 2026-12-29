# Additional guardian families. The sculpture builder and every joint are
# shared with the original eight. Depth stamps are actual solid mesh panels.
extends "res://roles/sculpt.gd"

func visitors(kind: int) -> void:
	match kind:
		8: mantis()
		9: tortoise()
		10: frog()
		11: deer()
		12: crane()
		13: mouse()
		14: bear()
		15: kite()

func hood(paint := PAINT, seam := GOLD, edge := SHADE) -> void:
	joint=HEAD
	course(Vector3(0,1.211,0),Vector3(.762,.069,.729),seam,.156,edge)
	course(Vector3(0,1.289,0),Vector3(.711,.105,.677),paint,.152,edge)
	course(Vector3(0,1.382,0),Vector3(.585,.099,.527),paint,.131,edge)
	for s in [-1.,1.]:
		frame=Transform3D(Basis(Vector3.BACK,s*.17),Vector3(.315*s,1.112,.089))
		course(Vector3.ZERO,Vector3(.123,.243,.412),edge,.042,paint)
		if near_detail:
			stamp(Vector3(.0,.0,-.212),.024,.025,["11211","22222","11211","..2.."],[GOLD,seam])
		frame=Transform3D.IDENTITY

func charm(p: Vector3, s: float, inset := GLOW) -> void:
	if near_detail:
		stamp(p,.022*s,.038*s,[
			"..111..",".12221.","1243321","1233321","1233321",".12221.","..111.."
		],[GOLD, SUN, inset, WHITE], false, COPPER)
	else:
		gem(p,.086*s,.086*s,GOLD,.038*s)
		gem(p+Vector3.FORWARD*.03*s,.051*s,.046*s,inset,.022*s)

func streamers(s: float, p: Vector3, cloth: int, length: float) -> void:
	joint=CLOAK
	bend=.7
	var end := p+Vector3(.257*s,-length,.443)
	sweep([p,p+Vector3(.096*s,-.182,.101),end.lerp(p,.198),end],
		[.112,.177,.141,.054],[cloth,cloth,GOLD],6,.46)
	bend=1.

func mantis() -> void:
	hood(MOSS,GOLD,PINE)
	joint=HEAD
	course(Vector3(0,1.439,.016),Vector3(.363,.103,.314),BAMBOO,.057,LIME)
	stamp(Vector3(.0,1.323,-.356),.031,.13,[
		"...1...","..111..",".11211.","1122211","1122211",".11311.","..131..","...3..."
	],[MOSS,BAMBOO,GOLD],false,PINE)
	for s in [-1.,1.]:
		joint=HEAD
		frame=Transform3D(Basis(Vector3.UP,-.45*s)*Basis(Vector3.BACK,-.489*s),Vector3(.216*s,1.349,-.279))
		course(Vector3.ZERO,Vector3(.292,.184,.139),PINE,.052)
		stamp(Vector3(0,0,-.081),.032,.059,[
			".111111.","12422221","12221111",".111111."
		],[HONEY,SUN,GOLD,WHITE],s<0.,GOLD)
		frame=Transform3D.IDENTITY
		streamers(s,Vector3(.165*s,.891,.144),SHADE,.579)
		joint=HEAD
		for i in 3:
			var p := Vector3(.219*s,1.294,.073)
			sweep([p,p+Vector3(.168*s,.031-i*.079,.161),p+Vector3((.33-.061*i)*s,.027-i*.151,.352)],
				[.081,.11,.001],[PINE,MOSS if i!=1 else BAMBOO],5,.572)
		joint=FEELER
		sweep([Vector3(.075*s,1.439,-.238),Vector3(.113*s,1.636,-.157),Vector3(.257*s,1.819,-.062),Vector3(.503*s,1.87,.008),Vector3(.657*s,1.788,.093),Vector3(.736*s,1.638,.129),Vector3(.719*s,1.497,.133)],
			[.047,.034,.026,.022,.019,.013,.002],[GOLD,BAMBOO,LIME,LIME,BAMBOO,PINE],5)
		joint=SWORD if s<0. else SHIELD
		frame=Transform3D(Basis(Vector3.UP,-.51*s)*Basis(Vector3.BACK,-.41*s)*Basis(Vector3.RIGHT,-.28),Vector3(.447*s,.688,-.321))
		edge_arc(Vector3(.296*s,.197,.0),Vector3(.17*s,.537,.0),.133)
		rod(Vector3(.0,-.168,.0),Vector3(.0,.291,.0),.041,WOOD)
		rod(Vector3(.0,-.122,.0),Vector3(.0,-.18,.0),.06,GOLD)
		course(Vector3(.0,.196,.0),Vector3(.237,.052,.111),GOLD,.028)
		# Radially layered blade with a luminous, serrated inner edge.
		stamp(Vector3(.088*s,.446,.0),.041,.057,[
			".....33.....","....2321....","...222321...","..12222321..",
			".1122212321.",".11221..221.","11221...2321","11221....221",
			"1121.....321","111......231",".1........23","..........23",
			"...........3"
		],[MOSS,BAMBOO,LIME],s<0.,PINE)
		charm(Vector3(.0,.199,-.067),.86,LIME)
		frame=Transform3D.IDENTITY

func tortoise() -> void:
	joint=HEAD
	# The shell starts behind the ears, projects over the brow and
	# displays its honeycomb both under an overhead camera and from behind.
	course(Vector3(0,1.227,.11),Vector3(.99,.075,1.007),GOLD,.18,SUN,COPPER)
	course(Vector3(0,1.324,.131),Vector3(.946,.149,.935),DEEP,.155,SHADE)
	course(Vector3(0,1.439,.153),Vector3(.742,.12,.749),SHADE,.169,GOLD)
	course(Vector3(0,1.522,.172),Vector3(.502,.085,.511),PAINT,.121,GOLD)
	frame=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(.0,1.569,.172))
	stamp(Vector3.ZERO,.034,.045,[
		"....11111....","..112222211..",".12222222221.","1222333332221","1223333333221",
		"1223334333221","1223344433221","1223334333221","1223333333221","1222333332221",".12222222221.","..112222211..","....11111...."
	],[GOLD,TEAL,JADE,SUN],false,COPPER)
	frame=Transform3D.IDENTITY
	course(Vector3(.0,1.292,-.293),Vector3(.441,.122,.326),BONE,.069,IVORY)
	course(Vector3(0,1.241,-.443),Vector3(.189,.097,.095),COPPER,.018,GOLD)
	for s in [-1.,1.]:
		stamp(Vector3(.117*s,1.313,-.449),.025,.032,[".1111","11121","1111."],[BLACK,WHITE],s<0.)
		frame=Transform3D(Basis(Vector3.UP,-s*1.571),Vector3(.48*s,1.324,.138))
		if near_detail:
			for j in [-1.,0.,1.]:
				stamp(Vector3(j*.188,.0,-.007),.023,.034,["..111..",".12221.","1223221","1233321","1223221",".12221.","..111.."],[GOLD,SHADE,PAINT])
		frame=Transform3D.IDENTITY
	joint=BODY
	course(Vector3(.0,.703,.291),Vector3(.851,.657,.327),GOLD,.116)
	course(Vector3(.0,.726,.366),Vector3(.796,.622,.308),PAINT,.133,SHADE)
	if near_detail:
		frame=Transform3D(Basis(Vector3.UP,PI),Vector3(.0,.725,.524))
		for j in 6:
			var a:=TAU*j/6.
			var p:=Vector3(.228*sin(a),.193*cos(a),.0)
			plate(p,[[-.116,.0],[-.071,.097],[.071,.097],[.116,.0],[.071,-.097],[-.071,-.097]],SHADE if j%2 else BRIGHT,GOLD,.064,.048)
			gem(p+Vector3.FORWARD*.046,.028,.035,SUN,.013)
		charm(Vector3(.0,.0,-.034),1.33,GEM)
		frame=Transform3D.IDENTITY
	for s in [-1.,1.]:
		joint=SWORD if s<.0 else SHIELD
		bend=.15
		course(Vector3(.437*s,.801,-.035),Vector3(.334,.264,.399),SHADE,.061,GOLD)
		charm(Vector3(.437*s,.804,-.246),1.15,PAINT)
		bend=1.
	joint=SWORD
	rod(Vector3(-.46,.438,-.3),Vector3(-.46,1.13,-.3),.049,WOOD)
	course(Vector3(-.46,1.141,-.3),Vector3(.204,.198,.227),GOLD,.062,SUN)
	course(Vector3(-.46,1.146,-.3),Vector3(.232,.1,.252),SHADE,.067)
	joint=SHIELD
	frame=Transform3D(Basis(Vector3.UP,-.241),Vector3(.428,.565,-.483))
	frame.basis=frame.basis.scaled_local(Vector3(1.,.837,1.))
	course(Vector3.ZERO,Vector3(.812,1.153,.141),INK,.044,DEEP)
	course(Vector3(.0,.0,-.057),Vector3(.773,1.116,.124),GOLD,.021,SUN)
	for j in range(-3,4):
		course(Vector3(j*.096,0,-.113),Vector3(.089,.994,.059),PAINT if j%2==0 else SHADE)
	for j in [-1.,0.,1.]:
		course(Vector3(.0,j*.412,-.158),Vector3(.743,.077,.055),GOLD,.0,SUN)
		if near_detail:
			for s in [-1.,1.]:
				course(Vector3(.291*s,j*.412,-.205),Vector3(.046,.048,.064),COPPER)
	course(Vector3(.0,.0,-.154),Vector3(.088,1.011,.064),GOLD)
	stamp(Vector3(.0,.0,-.219),.035,.081,[
		".....11111.....","...112222211...","..12222222221..",".1222223222221.",
		".1222233322221.","122222232222221","122232222232221","122333222333221",
		"122232222232221","122222232222221",".1222233322221.",".1222223222221.",
		"..12222222221..","...112222211...",".....11111....."
	],[GOLD,DEEP,SUN],false,COPPER)
	frame=Transform3D.IDENTITY

func frog() -> void:
	hood(PAINT,IVORY,BRIGHT)
	joint=HEAD
	course(Vector3(.0,1.293,-.275),Vector3(.641,.132,.337),PAINT,.104,BRIGHT)
	course(Vector3(.0,1.23,-.28),Vector3(.686,.047,.353),IVORY,.127)
	for s in [-1.,1.]:
		joint=HEAD
		frame=Transform3D(Basis(Vector3.UP,s*-.332),Vector3(.241*s,1.437,-.175))
		course(Vector3.ZERO,Vector3(.303,.311,.276),PAINT,.083,BRIGHT)
		stamp(Vector3(.0,.0,-.151),.028,.057,[
			"..111111..",".12222221.","1222222221","1233334421","1233333421",
			"1233333321","1222222221",".12222221.","..111111.."
		],[DEEP,GOLD,BLACK,WHITE],s<0.,COPPER)
		frame=Transform3D.IDENTITY
		course(Vector3(.069*s,1.303,-.445),Vector3(.038,.027,.019),DEEP)
		charm(Vector3(.359*s,1.111,-.171),1.053,GOLD)
		streamers(s,Vector3(.211*s,.913,.194),PAINT,.614)
		joint=SWORD if s<0. else SHIELD
		course(Vector3(.459*s,.699,-.117),Vector3(.245,.239,.212),PAINT,.04,BRIGHT)
		if near_detail:
			frame=Transform3D(Basis(Vector3.UP,-s*1.57),Vector3(.578*s,.697,-.11))
			stamp(Vector3.ZERO,.027,.038,["..111..",".11.11.","11...11","11.11.1","11..1..",".1111.."],[IVORY])
			frame=Transform3D.IDENTITY
	joint=SHIELD
	for i in 3:
		ring(Vector3(.461,.646-i*.046,-.435),.189,.024,CORAL if i==0 else CERISE,12)
	joint=SWORD
	rod(Vector3(-.44,.593,-.306),Vector3(-.447,.895,-.327),.044,WOOD)
	ring(Vector3(-.446,.946,-.353),.092,.033,GOLD,10)
	sweep([Vector3(-.45,.937,-.396),Vector3(-.519,.997,-.471),Vector3(-.58,1.034,-.595)],
		[.042,.044,.047],[CERISE,CORAL])
	frame=Transform3D(Basis(Vector3.UP,.844)*Basis(Vector3.BACK,-.572),Vector3(-.58,1.034,-.601))
	edge_arc(Vector3(.252,-.431,.0),Vector3(.147,-.226,.0),.106)
	sweep([Vector3.ZERO,Vector3(.0,-.153,.0),Vector3(.016,-.312,.0),Vector3(.108,-.417,.0),
		Vector3(.256,-.437,.0),Vector3(.362,-.329,.0),Vector3(.337,-.147,.0)],
		[.048,.046,.059,.066,.068,.057,.003],[IRON,SILVER,PEARL,SILVER,PEARL,WHITE],6)
	rod(Vector3(.0,-.031,.0),Vector3(.0,.059,.0),.071,GOLD)
	frame=Transform3D.IDENTITY

func deer() -> void:
	hood(SHADE,IVORY,PAINT)
	joint=HEAD
	course(Vector3(.0,1.315,-.213),Vector3(.396,.17,.392),IVORY,.078)
	course(Vector3(0,1.283,-.402),Vector3(.218,.122,.16),BONE,.045)
	course(Vector3(0,1.324,-.478),Vector3(.157,.064,.055),BLACK,.016)
	for s in [-1.,1.]:
		joint=HEAD
		stamp(Vector3(.148*s,1.354,-.394),.026,.04,["..111","11121",".111."],[BLACK,WHITE],s<.0)
		frame=Transform3D(Basis(Vector3.BACK,.389*s),Vector3(.451*s,1.305,.076))
		course(Vector3.ZERO,Vector3(.359,.137,.106),IVORY,.034)
		course(Vector3(.036*s,0,-.053),Vector3(.204,.068,.026),CORAL)
		frame=Transform3D.IDENTITY
		for i in 3:
			var p := Vector3(s*.248,1.244,.123)
			sweep([p,p+Vector3(s*(.092+i*.017),-.194,.097+i*.061),p+Vector3(s*(.167+i*.06),-.491+i*.071,.206+i*.064)],
				[.119,.129,.008],[SHADE,PAINT if i!=1 else DEEP],5,.52)
		joint=HEAD
		course(Vector3(s*.189,1.454,.017),Vector3(.174,.135,.17),GOLD,.032,SUN)
		course(Vector3(s*.179,1.415,.132),Vector3(.085,.154,.136),BONE,.024,IVORY)
		frame=Transform3D(Basis(Vector3.UP,s*.27),Vector3(s*.483,1.582,.018))
		stamp(Vector3.ZERO,.041,.095,[
			"..............1...","........1....11...","...1....11..11....","...11....11.11....",
			"1...11...111111...","11..111..22222211.","111112222222..2221",".2222222.......222",
			".122...........22.","122...............","22................"
		],[IVORY,BONE],s<0.,GOLD)
		joint=HEAD
		frame=Transform3D.IDENTITY
		ring(Vector3(.344*s,1.189,-.174),.093,.024,GOLD,11)
		streamers(s,Vector3(.179*s,.914,.223),BRIGHT,.631)
		joint=SWORD if s<.0 else SHIELD
		rod(Vector3(.451*s,.582,-.224),Vector3(.333*s,1.035,-.521),.028,WOOD)
		course(Vector3(.329*s,1.034,-.504),Vector3(.098,.13,.105),GOLD,.023,IVORY)
	joint=BODY
	# The suspended drum is independent of both mallets.
	frame=Transform3D(Basis(Vector3.RIGHT,.71),Vector3(.0,.616,-.596))
	rod(Vector3(0,0,.162),Vector3(0,0,-.162),.337,WOOD,12)
	for i in [-1.,1.]:
		rod(Vector3(.0,.0,.132*i),Vector3(.0,.0,.196*i),.369,GOLD,12)
		rod(Vector3(.0,.0,.196*i),Vector3(.0,.0,.207*i),.303,CERISE,12)
	for i in 12:
		course(Vector3(.335*cos(TAU*i/12.),.335*sin(TAU*i/12.),-.203),Vector3(.043,.044,.034),COPPER)
	stamp(Vector3(.0,.0,-.218),.033,.032,[
		"......111....",".....11111...","....1111111..",".11.11..1111.",".11.....1111.","111..11..11..",
		"111.111......","1111.11..1111",".111....11111","..1111..1111.","...11...111..",".......11...."
	],[IVORY])
	frame=Transform3D.IDENTITY

func crane() -> void:
	hood(IVORY,CERISE,SNOW)
	joint=HEAD
	course(Vector3(.0,1.426,-.103),Vector3(.371,.148,.287),CERISE,.061,FIRE)
	sweep([Vector3(0,1.34,-.25),Vector3(0,1.352,-.436),Vector3(0,1.279,-.59),Vector3(0,1.212,-.763)],
		[.154,.123,.062,.002],[COPPER,GOLD,SUN],6,.512,Vector3.UP)
	for s in [-1.,1.]:
		joint=HEAD
		stamp(Vector3(.149*s,1.349,-.339),.032,.042,["...11","11211","111.."],[INK,WHITE],s<0.)
		for j in 4:
			var p:=Vector3(s*.273,1.289,.137)
			var tip := Vector3((.369+.041*j)*s,.752+j*.103,.48+.135*j)
			sweep([p,p.lerp(tip,.536)+Vector3(.025*s,.018,.032),tip],[.131,.149,.007],
				[IVORY,SNOW if j%2==1 else ICICLE],5,.4,Vector3.RIGHT)
		joint=FEELER
		for j in 3:
			frame=Transform3D(Basis(Vector3.BACK,s*(-.14-j*.171))*Basis(Vector3.RIGHT,.281+j*.302),Vector3(.057*s,1.442,.035))
			course(Vector3(.0,.17,.0),Vector3(.098,.342,.082),FIRE if j==0 else CERISE,.013,GOLD)
			frame=Transform3D.IDENTITY
		streamers(s,Vector3(.184*s,.912,.173),ICICLE,.678)
	joint=SWORD
	frame=Transform3D(Basis(Vector3.UP,.535)*Basis(Vector3.BACK,.457)*Basis(Vector3.RIGHT,-.167),Vector3(-.461,.604,-.358))
	edge_arc(Vector3(.0,.762,.0),Vector3(.0,.435,.0),.123)
	rod(Vector3(0,-.033,.0),Vector3(0,.245,.0),.042,GOLD)
	for j in 9:
		var a:= Vector3(sin(-1.047+j*.2327),cos(-1.047+j*.2327),0.)
		var b:= Vector3(sin(-1.047+(j+1)*.2327),cos(-1.047+(j+1)*.2327),0.)
		var p:=Vector3(.0,.111,.0)
		var t:=Vector3(.0,.0,-.025 if j%2==0 else .025)
		var q:=p+a*.326+t
		var r:=p+b*.326-t
		var left:=p+a*.618+t
		var right:=p+b*.618-t
		for view in [Vector3.FORWARD,Vector3.BACK]:
			quad(q,r,right,left,ICICLE if j%2==0 else FROST,view)
			quad(left,right,right+.033*b,left+.033*a,SNOW,view)
		rod(p,q,.011,GOLD,4)
		rod(q,left,.009,SNOW,4)
		if near_detail and j%2==1:
			stamp((q+r+left+right)*.25+Vector3.FORWARD*.026,.018,.022,[".1.1.","..1..","11111","..1..",".1.1."],[SNOW])
		if j==8:
			rod(p,right,.016,GOLD,4)
	charm(Vector3(.0,.126,-.059),.89,ICICLE)
	frame=Transform3D.IDENTITY

func mouse() -> void:
	hood(PAINT,COPPER,SHADE)
	joint=HEAD
	charm(Vector3(.0,1.436,-.192),1.21,INK)
	course(Vector3(.0,1.278,-.362),Vector3(.379,.143,.244),ROSE,.067,IVORY)
	course(Vector3(.0,1.319,-.477),Vector3(.147,.089,.078),BLACK,.03)
	for s in [-1.,1.]:
		joint=HEAD
		stamp(Vector3(.157*s,1.377,-.292),.025,.026,["1111","1121","111."],[BLACK,WHITE],s<.0)
		for j in 3:
			rod(Vector3(.121*s,1.286,-.459),Vector3(.498*s,1.302+j*.077,-.479+j*.053),.011,GOLD,4,.002)
		joint=FEELER
		frame=Transform3D(Basis(Vector3.UP,-.336*s)*Basis(Vector3.BACK,-.233*s),Vector3(.377*s,1.543,.057))
		stamp(Vector3.ZERO,.052,.144,[
			"...11111...","..1222221..",".123333321.","12344433321","12444443321",
			"12444443321","12444443321","12344443221",".123332221.","..1222211..","...11111..."
		],[IVORY,ROSE,CORAL,CERISE],s<0.,BONE)
		frame=Transform3D.IDENTITY
		streamers(s,Vector3(.177*s,.912,.113),PAINT,.649)
	joint=RIBBON
	sweep([Vector3(0,.432,.18),Vector3(.229,.411,.5),Vector3(.38,.605,.646),Vector3(.494,.853,.692),
		Vector3(.648,.929,.656),Vector3(.718,.881,.578),Vector3(.676,.791,.531)],
		[.043,.041,.038,.034,.028,.022,.012],[CORAL,ROSE],6)
	joint=BARREL
	frame=Transform3D(Basis(Vector3.BACK,.235)*Basis(Vector3.RIGHT,-.238),Vector3(-.464,.716,-.418))
	lathe(Vector3.ZERO,[[-.382,.231,.231],[-.246,.283,.283],[.243,.283,.283],[.38,.231,.231]],[BARK,WOOD,BARK],12)
	for j in 10:
		var a:=TAU*j/10.
		rod(Vector3(.237*sin(a),-.367,.237*cos(a)),Vector3(.291*sin(a),-.214,.291*cos(a)),.018,COAL,4)
		rod(Vector3(.291*sin(a),-.214,.291*cos(a)),Vector3(.291*sin(a),.213,.291*cos(a)),.019,COAL,4)
	for h in [-.265,.258]:
		lathe(Vector3(.0,h,.0),[[-.056,.298,.298],[.02,.298,.298],[.041,.291,.291]],[GOLD,SUN],10)
		if near_detail:
			for j in 8:
				var a:=TAU*j/8.
				course(Vector3(.288*sin(a),h,.288*cos(a)),Vector3(.044,.046,.049),COPPER)
	stamp(Vector3(.0,.0,-.314),.034,.036,[
		"....1....","...121...","..12221..",".1223221.","122333221",".1223221.","..12221..","...121...","....1...."
	],[GOLD,CERISE,SUN],false,COAL)
	rod(Vector3(.0,.362,.0),Vector3(.0,.416,.0),.092,GOLD)
	sweep([Vector3(.0,.413,.0),Vector3(-.047,.541,.0),Vector3(-.194,.581,.0),Vector3(-.268,.555,.0)],
		[.023],[LEATHER,COPPER],5)
	joint=FUSE
	stamp(Vector3(-.278,.554,.0),.029,.052,[
		"....1..1.","..1.1.1..","...121...","11123211.","...121...","..1..1.1.","..1...1.."
	],[HONEY,FIRE,WHITE],false,FIRE)
	frame=Transform3D.IDENTITY
	joint=SHIELD
	rod(Vector3(.44,.452,-.296),Vector3(.441,.998,-.333),.028,WOOD,5)
	course(Vector3(.44,.941,-.341),Vector3(.087,.132,.095),CERISE,.021)
	stamp(Vector3(.44,1.081,-.358),.028,.047,["...1.","..11.",".112.","12221","12221",".121."],[FIRE,SUN])

func bear() -> void:
	hood(BARK,LEATHER,COAL)
	joint=HEAD
	course(Vector3(.0,1.372,.0),Vector3(.723,.202,.694),LEATHER,.126,BARK)
	course(Vector3(.0,1.258,-.333),Vector3(.461,.153,.27),BONE,.072,IVORY)
	course(Vector3(.0,1.32,-.461),Vector3(.171,.093,.084),COAL,.028,BLACK)
	charm(Vector3(.0,1.49,-.189),1.248,GOLD)
	if near_detail:
		# Solar brow seal. The two sweeping jaws echo the palm guard emblem.
		rod(Vector3(.0,1.536,-.18),Vector3(.0,1.536,-.351),.1,COPPER,9,.138)
		rod(Vector3(.0,1.536,-.347),Vector3(.0,1.536,-.382),.126,GOLD,9,.101)
		rod(Vector3(.0,1.536,-.381),Vector3(.0,1.536,-.407),.09,SHADE,9,.071)
		stamp(Vector3(.0,1.536,-.41),.015,.023,["...11...",".11..11.",".11..11.","...22...","..2222..",".122221.","..1111.."],[GOLD,SUN],false,COPPER)
		for side in [-1.,1.]:
			sweep([Vector3(.072*side,1.432,-.35),Vector3(.165*side,1.476,-.312),Vector3(.252*side,1.483,-.199)],[.026,.032,.009],[GOLD,COPPER],5)
	for s in [-1.,1.]:
		joint=HEAD
		if near_detail:
			# Gilt ear rings, brow tufts and a cheek guard break the dark
			# silhouette of the hood at the three-quarter camera angle.
			frame=Transform3D(Basis(Vector3.UP,-s*1.23),Vector3(s*.367,1.295,-.121))
			plate(Vector3.ZERO,[[-.131,.076],[.094,.092],[.162,.014],[.12,-.084],[.021,-.161],[-.069,-.074]],BARK,COAL,.074,.043)
			stamp(Vector3(.0,-.023,-.044),.025,.033,["11..11.","211112.","..22...","...2..."],[HONEY,GOLD],s<0.)
			frame=Transform3D.IDENTITY
			ring(Vector3(s*.394,1.447,-.021),.064,.015,GOLD,9)
			sweep([Vector3(.09*s,1.411,-.301),Vector3(.223*s,1.447,-.254),Vector3(.366*s,1.46,-.176)],
				[.035,.076,.004],[BARK,LEATHER],5)
		stamp(Vector3(.177*s,1.39,-.346),.029,.045,["...11","21111","1111."],[BLACK,IVORY],s<0.)
		sweep([Vector3(s*.172,1.264,-.401),Vector3(.186*s,1.197,-.404),Vector3(s*.183,1.104,-.418)],
			[.051,.034,.003],[IVORY,WHITE],5)
		frame=Transform3D(Basis(Vector3.UP,-.237*s),Vector3(.337*s,1.487,.058))
		stamp(Vector3.ZERO,.041,.126,[
			"..111..",".12221.","1233321","1233321","1223321",".12221.","..111.."
		],[BARK,LEATHER,COAL],s<0.)
		frame=Transform3D.IDENTITY
		for j in 3:
			var x:=.284+.04*j
			sweep([Vector3(.242*s,1.381,.057),Vector3(x*s,1.121,.104+j*.12),Vector3((x+.141)*s,.945,.09+j*.137)],
				[.127,.171,.007],[BARK,LEATHER if j!=1 else COAL],5,.81)
		joint=BODY
		for j in 6:
			var a:=j*.275
			squash(Vector3(s*(.08+sin(a)*.38),.65+sin(a)*.269,-.297+sin(a*a*.64)*.268),
				Vector3(.082,.089,.086),IVORY if j%2 else BONE,6)
		# Local -Z is the sleeve's length axis. Ring rows are bound to
		# the same elbow curve in both mesh levels.
		joint=BEAR_L if s<.0 else BEAR_R
		sweep([Vector3.ZERO,Vector3.FORWARD*.168,Vector3.FORWARD*.295,Vector3.FORWARD*.412,Vector3.FORWARD*.55],
			[.151,.152,.126,.149,.138],[PAINT,SHADE,LEATHER,GOLD],8,1.,Vector3.UP)
		joint=SWORD if s<.0 else SHIELD
		course(Vector3(s*.509,.655,-.294),Vector3(.349,.355,.354),BARK,.078,LEATHER)
		course(Vector3(s*.509,.655,-.438),Vector3(.359,.256,.151),LEATHER,.042)
		if near_detail:
			frame=Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(s*.683,.657,-.293))
			plate(Vector3.ZERO,[[-.129,.101],[.121,.101],[.146,-.013],[.074,-.128],[-.074,-.128],[-.146,-.013]],COPPER,LEATHER,.014,.014)
			plate(Vector3(.0,.0,-.018),[[-.11,.082],[.104,.082],[.119,-.011],[.061,-.103],[-.061,-.103],[-.119,-.011]],SHADE,GOLD,.017,.019)
			stamp(Vector3(0,0,-.042),.022,.023,["....11....",".11.22.11.",".22....22.","....11....","..112211..","..122221..","..122221.."],[GOLD,SUN],s<0.,COPPER)
			frame=Transform3D.IDENTITY
			course(Vector3(s*.351,.652,-.401),Vector3(.126,.137,.198),BARK,.036,LEATHER)
			sweep([Vector3(s*.35,.638,-.451),Vector3(s*.305,.605,-.523),Vector3(s*.317,.583,-.546)],[.044,.038,.006],[BONE,IVORY],5)
		for j in 3:
			var start:=Vector3(s*(.411+j*.097),.724,-.481)
			if near_detail:
				course(start+Vector3(.0,.001,-.014),Vector3(.088,.145,.087),BARK,.021,LEATHER)
			sweep([start,start+Vector3(.0,-.028,-.079),start+Vector3(.0,-.129,-.119)],
				[.042,.045,.005],[BONE,IVORY],5)
	joint=BODY
	course(Vector3(.0,.711,.0),Vector3(.799,.351,.483),PAINT,.112,BRIGHT,SHADE)
	course(Vector3(.0,.499,.0),Vector3(.805,.166,.603),SHADE,.127,GOLD)
	charm(Vector3(.0,.542,-.324),1.47,SUN)

func kite() -> void:
	hood(PAINT,IVORY,GOLD)
	joint=HEAD
	course(Vector3(.0,1.451,.0),Vector3(.377,.088,.301),BRIGHT,.061,GOLD)
	stamp(Vector3(.0,1.311,-.348),.036,.062,[
		"...1...",".12121.","1233321","...1..."
	],[GOLD,SUN,IVORY])
	for s in [-1.,1.]:
		joint=HEAD
		sweep([Vector3(s*.257,1.294,.132),Vector3(.286*s,1.097,.106),Vector3(.463*s,.84,.134)],
			[.151,.166,.009],[IVORY,BONE],5,.531,Vector3.RIGHT)
		joint=SAIL_L if s<.0 else SAIL_R
		var a:=Vector3(.079*s,1.419,.194)
		var b:=Vector3(1.064*s,1.69,.375)
		var c:=Vector3(.687*s,.964,.49)
		var d:=Vector3(.164*s,.796,.42)
		var m:=(a+b+c+d)*.25+Vector3.FORWARD*.116
		for view in [Vector3.FORWARD,Vector3.BACK]:
			tri(a,b,m,BRIGHT,view)
			tri(m,b,c,PAINT,view)
			tri(m,c,d,IVORY,view)
			tri(m,d,a,SHADE,view)
		rod(a,b,.027,GOLD,5)
		rod(b,c,.026,GOLD,5)
		rod(c,d,.029,GOLD,5)
		rod(m,b,.016,SUN,4)
		course(b,Vector3(.077,.077,.077),SUN,.016)
		if near_detail:
			frame=Transform3D(Basis(Vector3.UP,-.268*s)*Basis(Vector3.RIGHT,-.266),Vector3(s*.699,1.383,.231))
			stamp(Vector3.ZERO,.032,.031,[
				"......11111..",".....11...11.","....11.....1.","....11.11..1.","....11..1111.",
				"....111......",".....11111111","11......11111",".11111......."
			],[IVORY],s<.0)
			frame=Transform3D.IDENTITY
		streamers(s,Vector3(.14*s,.899,.204),PAINT,.586)
	joint=SWORD
	frame=Transform3D(Basis(Vector3.UP,-.258)*Basis(Vector3.RIGHT,.138),Vector3(-.432,.788,-.313))
	course(Vector3(.0,.0,-.285),Vector3(.273,.149,1.113),WOOD,.026,COPPER)
	course(Vector3(.0,-.081,.184),Vector3(.218,.179,.358),DEEP,.049,GOLD)
	course(Vector3(.0,-.121,.015),Vector3(.067,.229,.084),INK)
	for j in [-1.,.0,1.]:
		var x: float = .1*j
		course(Vector3(x,.025,-.303),Vector3(.09,.142,.78),INK)
		rod(Vector3(x,.035,-.217),Vector3(x,.035,-.838),.021,GOLD,4)
		rod(Vector3(x,.035,-.834),Vector3(x,.035,-.997),.052,PEARL,4,.001)
	for z in [-.736,-.159]:
		course(Vector3(.0,.009,z),Vector3(.341,.239,.056),GOLD,.019,SUN)
	for s in [-1.,1.]:
		var p:=Vector3(.068*s,.018,-.689)
		var end:=Vector3(.538*s,.016,-.418)
		sweep([p,Vector3(.292*s,.018,-.639),end],[.06,.051,.018],[GOLD,WOOD],5)
		rod(end,Vector3(0,.0,-.194),.007,BONE,4)
	frame=Transform3D.IDENTITY






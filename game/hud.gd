extends Control
var waves:=preload("res://game/wave_ui.gd").new()
var council:=preload("res://game/council.gd").new()
const CONDITIONS = ["长潮","重击","双倍生命","潮钟静默"]
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const Catalog=preload("res://game/catalog.gd")
const ISLES=[preload("res://assets/isle0.png"),preload("res://assets/isle1.png"),preload("res://assets/isle2.png"),preload("res://assets/isle3.png"),preload("res://assets/isle4.png"),preload("res://assets/isle5.png")]
const CREST=preload("res://assets/crest.svg")
const INK=Color("0c1e2b")
const DARK=Color("0a1a27f5")
const PANE=Color("142e3ef5")
const LIGHT=Color("fff2d4")
const PALE=Color("b8d0d3")
const MUTED=Color("7c9da8")
const LINE=Color("395565")
const GOLD=Color("ffcd73")
const HOT=Color("f59148")
const TEAM=[Color("ff7558"),Color("48d5ee")]
const TEAM_DEEP=[Color("ae422e"),Color("007991")]
var g
var regular:=SystemFont.new()
var bold:=SystemFont.new()
var heavy:=SystemFont.new()
var hitboxes:Array=[]
var last_hover:=""
var hover:=""
var w:=1600.
var h:=900.
var cx:=800.
var cy:=450.
var tip:=""
var timer:=.0
var fade:=.0
var popup_t:=.0
var old_panel:=""
var hot_unit:=-1

func _ready()->void:
	for font in [regular,bold,heavy]:
		font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","DengXian","SimHei","Noto Sans CJK SC"])
	bold.font_weight=700
	heavy.font_weight=900
	mouse_filter=MOUSE_FILTER_IGNORE

func invalidate()->void:
	hitboxes.clear()
	queue_redraw()
func at(p:Vector2)->String:
	for i in range(hitboxes.size()-1,-1,-1):
		if hitboxes[i][1].has_point(p):return hitboxes[i][0]
	return ""
func blocked(p:Vector2)->bool:return at(p)!=""
func register(cmd:String,x:float,y:float,a:float,b:float)->void:
	hitboxes.append([cmd,Rect2(x,y,a,b)])
func box(x:float,y:float,a:float,b:float,c:Color)->void:
	draw_rect(Rect2(x,y,a,b),c)
func rule(x:float,y:float,a:float,c:Color=LINE)->void:
	box(x,y,a,1.5,c)
func diamond(x:float,y:float,r:float,c:Color)->void:
	draw_colored_polygon(PackedVector2Array([Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r),Vector2(x-r,y)]),c)
func plate(x:float,y:float,a:float,b:float,c:Color,cut:=6.)->void:
	var r:=x+a
	var e:=y+b
	draw_colored_polygon(PackedVector2Array([Vector2(x+cut,y),Vector2(r-cut,y),Vector2(r,y+cut),Vector2(r,e-cut),Vector2(r-cut,e),Vector2(x+cut,e),Vector2(x,e-cut),Vector2(x,y+cut)]),c)
func frame(x:float,y:float,a:float,b:float,c:=DARK,border:=LINE)->void:
	plate(x,y+5,a,b,Color(INK,.43),10)
	plate(x,y,a,b,border,10)
	plate(x+1.6,y+1.6,a-3.2,b-3.2,c,9)
	if b>183:
		for j in [x+12,x+a-16]:
			for i in [y+12,y+b-16]:box(j,i,4.,4.,GOLD)
func gradient(x:float,y:float,a:float,b:float,c:Color,d:Color,vertical:=false)->void:
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+a,y),Vector2(x+a,y+b),Vector2(x,y+b)]),PackedColorArray([c,c if vertical else d,d,d if vertical else c]))
func txt(s:String,x:float,y:float,sz:=20,c:=LIGHT,strong:=false,align:=0,span:float=-1.)->void:
	var face:=bold if strong else regular
	var p:=Vector2(x,y+(face.get_ascent(sz)-face.get_descent(sz))*.5).round()
	var length:=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if align==1:p.x-=roundf(length*.5)
	if align==2:p.x-=length
	draw_string(face,p,s,HORIZONTAL_ALIGNMENT_LEFT,span,sz,c)

func paragraph(s:String,x:float,y:float,sz:int,a:float,c:=PALE)->void:
	draw_multiline_string(regular,Vector2(x,y+sz),s,HORIZONTAL_ALIGNMENT_LEFT,a,sz,4,c,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)

func btn(id:String,label:String,x:float,y:float,a:float,b:float,chosen:=false,sz:=19,highlight:=GOLD,desc:="")->void:
	var locked:bool=g.budget>0 and g.mode=="edit" and g.panel=="" and id in ["rules","seed","map","side:1","mirror","grounds","surprise"]
	var over:bool=hover==id and id!="_"
	if locked:
		if over:tip="试炼期间锁定"
		plate(x,y,a,b,Color("102737e4"))
		txt(label,x+a*.5,y+b*.5-1,sz,MUTED,false,1)
		register(id,x,y,a,b)
		return
	var bg:=highlight if chosen else (Color("325264") if over else PANE)
	var fg:=INK if chosen else (GOLD if over else LIGHT)
	if over:
		if desc!="":tip=desc
		y-=2.*fade
		if chosen:bg=bg.lightened(.14*fade)
	plate(x,y+3,a,b,Color("061620b8"))
	plate(x,y,a,b,highlight if over or chosen else LINE)
	plate(x+1.25,y+1.25,a-2.5,b-2.5,bg,5)
	if chosen:
		box(x+7,y+1,a-14,2,Color(LIGHT,.61))
		box(x+6,y+b-4,a-12,3,Color(INK,.21))
	txt(label,x+a*.5,y+b*.5-1,sz,fg,chosen or over,1)
	register(id,x,y,a,b+3)

func portrait(k:int,x:float,y:float,s:float)->void:
	var atlas:Texture2D=Catalog.SHEETS[Catalog.page(k)]
	k=Catalog.row(k)
	var cell:=Vector2(atlas.get_width()/4.,atlas.get_height()/2.)
	var start:=Vector2(k%4,floori(k/4.))*cell+Vector2(5,5)
	draw_texture_rect_region(atlas,Rect2(x,y,s,s),Rect2(start,cell-Vector2(10,10)))

func unit_strip(x:float,y:float,wide:bool)->void:
	var step:=123. if wide else 113.
	var a:=step-8.
	var b:=142. if wide else 125.
	var page:=Catalog.page(g.pick_kind)
	for i in Catalog.count(page):
		var unit:int=Catalog.unit(page,i)
		var data:Dictionary=B.TYPES[unit]
		var left:=x+i*step
		var id:="kind:"+str(unit)
		var over:=hover==id
		var selected:bool=g.pick_kind==unit
		var top:=y-(6. if selected else (fade*6. if over else .0))
		if over:hot_unit=unit
		var edge:Color=GOLD if selected else (LIGHT if over else LINE)
		plate(left,top+4,a,b,Color(INK,.55))
		plate(left,top,a,b,edge)
		plate(left+2,top+2,a-4,b-4,PANE if not selected else Color("203e4e"),4)
		var sz:=a-8.
		portrait(unit,left+4,top+4,sz)
		gradient(left+4,top+b-67,sz,20,Color(INK,0.),Color(INK,1.),true)
		box(left+4,top+b-47,sz,39,INK)
		plate(left+4,top+4,25,24,Color(INK,.87),2)
		txt(str(i+1),left+16,top+15,15,LIGHT,true,1)
		txt(data.name,left+a*.5,top+b-36,17,edge if selected else LIGHT,true,1)
		diamond(left+a*.5-22,top+b-14,5,GOLD)
		txt(str(data.cost),left+a*.5+6,top+b-14,17,GOLD,true,1)
		register(id,left,top,a,b+6)
func stamp(x:float,y:float)->void:
	draw_texture_rect(CREST,Rect2(x,y,54,54),false)
	txt("像素战争模拟器",x+68,y+18,23,LIGHT,true)
	txt("P I X E L    W A R    S I M U L A T O R",x+69,y+44,11,GOLD,true)

func title_word(s:String,x:float,y:float,sz:int,col:Color)->void:
	var p:=Vector2(x,y).round()
	draw_string_outline(heavy,p+Vector2(3,7),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,10,Color("071723"))
	draw_string(heavy,p+Vector2(1,5),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color("b85d36"))
	draw_string_outline(heavy,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,4,INK)
	draw_string(heavy,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func home()->void:
	gradient(0,0,w*.59,h,Color("061624fc"),Color(INK,0))
	gradient(0,h-185,w,185,Color(INK,0),Color(INK,.72),true)
	var x:=w*.065-50.*pow(1.-minf(1.,g.anim*2.),3.)
	var y:=cy-328.
	diamond(x+10,y,10,TEAM[0])
	diamond(x+28,y,10,TEAM[1])
	txt("P I X E L    W A R    S I M U L A T O R",x+58,y,17,LIGHT,true)
	title_word("像素战争",x-4,y+108,96,LIGHT)
	title_word("模拟器",x-4,y+208,100,GOLD)
	txt("3D Physics-Based Battle Simulator",x+2,y+243,17,LIGHT,true)
	var has:bool=g.has_board or not g.restore.is_empty()
	var top:=y+276.
	var a:=341.
	plate(x+328,y+164,99,41,Color("a83922"))
	txt("借潮篇",x+378,y+184,20,LIGHT,true,1)
	btn("continue" if has else "sandbox","继续布阵" if has else "进入沙盒",x,top,a,66,true,26)
	top+=82.
	if has:
		btn("sandbox","新沙盒",x,top,163,51,false,21)
		btn("gallery","战例与试炼",x+174,top,167,51,false,21)
	else:btn("gallery","战例与试炼",x,top,a,51,false,22)
	btn("book","兵种图鉴",x,top+62,163,51,false,20)
	btn("voyage","海路远征",x+174,top+62,167,51,true,20,TEAM[1])
	btn("guide","玩法指南",x,top+124,163,48)
	btn("settings","设置",x+174,top+124,167,48)
	if not g.last_battle.is_empty():btn("last","重看上一战",x,top+189,a,44,false,18)
	btn("quit","退出游戏",x,h-74,130,41,false,17)
	btn("drill","练兵场   ›",x+143,h-74,198,41,false,18,GOLD,"换将、调整盾墙距离，看背摔能不能弹回来")
	var left:=w-442.
	var sy:=h-151.-(4.*fade if hover=="challenges" else 0.)
	frame(left,sy,389,104,Color("102c38"),GOLD if hover=="challenges" else Color("a28855"))
	diamond(left+57,sy+51,34,GOLD)
	diamond(left+57,sy+51,30,Color("963822"))
	txt("策",left+57,sy+49,31,LIGHT,true,1)
	txt("同阵破局",left+111,sy+34,25,GOLD,true)
	for j in g.plans.PROBLEMS.size():
		diamond(left+253+j*23,sy+34,8,GOLD if g.plans.seals&(1<<j) else LINE)
	txt("不换一兵，改令翻盘",left+111,sy+72,18,PALE)
	txt("›",left+352,sy+49,42,GOLD,true,1)
	register("challenges",left,sy,389,104)
	waves.home(self)
	txt("V 4.2.2",w-54,h-22,16,LIGHT,true,2)

func book()->void:
	gradient(w*.42,0,w*.58,h,Color(INK,0),Color(INK,.96))
	gradient(0,h-265,w,265,Color(INK,0),Color(INK,.88),true)
	btn("back","‹   返回",36,32,118,48)
	var x:=cx+125.
	var y:=cy-326.
	var d:Dictionary=B.TYPES[g.pick_kind]
	frame(x,y,574,538)
	txt("兵 种 图 鉴     /     %02d    —    %02d"%[g.pick_kind+1,B.TYPES.size()],x+38,y+42,18,GOLD,true)
	for i in 2:btn("side:"+str(i),g.SIDES[i],x+367+i*83,y+24,76,39,i==g.side,17,TEAM[i])
	txt(d.name,x+37,y+110,49,LIGHT,true)
	txt(Catalog.BIOS[g.pick_kind],x+534,y+121,22,GOLD,true,2)
	txt(Catalog.TALES[g.pick_kind],x+40,y+173,18,PALE)
	rule(x+39,y+211,496)
	for i in 6:
		var k:=i%3
		var z:=y+248+floori(i/3.)*67
		var key:String=["cost","hp","damage","speed","reach","interval"][i]
		txt(["军费","生命","单击","移速","射程","间隔"][i],x+42+k*169,z,17,MUTED)
		txt(str(d[key])+(" 秒" if i==5 else ""),x+173+k*169,z,23,LIGHT,true,2)
	rule(x+39,y+356,496)
	diamond(x+52,y+403,8,GOLD)
	txt(d.skill,x+76,y+402,25,GOLD,true)
	paragraph(d.desc,x+42,y+437,20,485)
	unit_strip(cx-487,h-176,true)
	for i in Catalog.LABELS.size():btn("bank:"+str(i),Catalog.LABELS[i],cx-626,h-176+i*76,118,64,Catalog.page(g.pick_kind)==i,19)
	btn("bank:"+str(Catalog.next(g.pick_kind)),"换页   V",cx+512,h-151,121,83,false,19)
	plate(cx-573,cy+195,383,42,Color(INK,.76))
	txt("拖动旋转    /    1 – 8 换兵    /    Tab 换色",cx-382,cy+216,17,LIGHT,false,1)

func editor()->void:
	gradient(0,0,w,149,Color(INK,.77),Color(INK,0.),true)
	gradient(0,h-235,w,235,Color(INK,0.),Color(INK,.93),true)
	btn("menu","菜单",25,23,83,46)
	btn("gallery","战例",118,23,83,46)
	btn("files","存档",211,23,83,46)
	btn("book","图鉴",304,23,83,46)
	btn("rules","规则",397,23,88,46,g.rules!=0,18,GOLD,"沙盒实验与指定种子" if not g.budget else "试炼使用固定规则")
	frame(cx-277,16,554,64)
	register("_",cx-277,16,554,64)
	for i in 2:
		var pos:=cx-259+i*300
		diamond(pos+8,47,8,TEAM[i])
		txt(g.SIDES[i]+"  "+str(g.tally[i]),pos+23,46,19,TEAM[i],true)
		txt("军费 "+str(g.cost[i]),pos+226,47,16,LIGHT,true,2)
	diamond(cx,48,18,LINE)
	txt("战",cx,48,18,LIGHT,true,1)
	if g.budget:
		plate(cx-206,86,412,43,DARK)
		txt(S.NAMES[g.active_case]+"    /    余款  %d  ·  %d"%[g.budget-g.cost[0],g.budget],cx,107,18,GOLD,true,1)
	btn("grounds",S.MAPS[g.map_id]+("   ›" if not g.budget else ""),w-380,23,125,46,false,18,GOLD,"选择战场，岩石占位可撤销恢复")
	btn("seed","种子  %06d"%g.rng_seed,w-245,23,149,46,false,17,GOLD,"更换随机种子")
	btn("guide","?",w-85,23,58,46,false,22)
	var y:=h-165.
	var x:=cx-775.
	frame(x-10,y-12,1550,164,Color("091c29f7"))
	register("_",x-10,y-12,1550,164)
	var color:Color=TEAM[g.side]
	for i in 2:btn("side:"+str(i),g.SIDES[i],x+3+i*128,y+1,120,43,g.side==i,21,TEAM[i])
	for i in 4:btn("form:"+str(i),S.FORMS[i],x+2+i*64,y+54,59,38,g.form==i,16)
	for i in 5:btn("stance:"+str(i),S.STANCES[i],x+2+i*51,y+102,48,37,g.stance==i,16,color,S.ORDERS[i])
	unit_strip(x+276,y+9,false)
	for i in Catalog.LABELS.size():btn("bank:"+str(i),Catalog.LABELS[i],x+1+128*i,y-65,119,40,Catalog.page(g.pick_kind)==i,17,GOLD,"按 V 切换兵种页")
	btn("surprise","随机混编",x+1194,y-65,117,39,false,17,GOLD,"替换两军，每侧军费上限 5600，可撤销")
	btn("council","军令  G",x+1320,y-65,111,39,true,18,GOLD,"比较同一阵容的不同打法")
	x+=1194
	for i in 4:
		btn(["undo","redo","mirror","clear"][i],["撤销","重做","镜像","清队"][i],x+i*85,y+2,78,43,false,17,GOLD,["撤销上次布阵","恢复上次撤销","复制所选一方，替换另一军","移除所选一方的全部战士"][i])
	btn("go","开  战     ›",x,y+58,333,80,true,29)
	if hot_unit>=0:
		var d:Dictionary=B.TYPES[hot_unit]
		frame(cx-329,y-128,658,109)
		txt(d.name+"    /    "+d.skill,cx-304,y-98,21,GOLD,true)
		txt("生命  %s     攻击  %s     射程  %s"%[d.hp,d.damage,d.reach],cx+298,y-98,17,LIGHT,true,2)
		paragraph(d.desc,cx-304,y-74,17,609)
	else:
		plate(cx-432,y-65,864,40,Color(INK,.87))
		txt("左键布兵   ·   右键移除   ·   V 换页   ·   Tab 换军   ·   F 阵型   ·   T 战术   ·   中键转向   ·   空格开战",cx,y-45,17,LIGHT,false,1)
	btn("reset","全景  R",w-134,y-65,104,38,false,16)

func health()->void:
	if not g.options.bars:return
	var cam:Camera3D=g.lens
	var occupied:Array[Rect2]=[]
	var focused:bool=g.focus>=0 and g.focus<g.sim.units.size()
	if not focused and (g.lens.zoom>24 or g.sim.alive[0]+g.sim.alive[1]>125):return
	for n in range(-1 if focused else 0,g.sim.units.size()):
		if n==g.focus:continue
		var u=g.sim.units[g.focus if n==-1 else n]
		if u.hp<=0 or (u.hp>=u.max_hp and u.uid!=g.focus and u.stun<=0.):continue
		if u.uid!=g.focus and (g.lens.zoom>24 or g.sim.alive[0]+g.sim.alive[1]>125):continue
		var pt:Vector3=g.fx.ground(u.pos,(3. if u.kind in [7,14] else 2.16)+u.lift)
		if cam.is_position_behind(pt) or cam.position.distance_squared_to(pt)>750.:continue
		var p:=cam.unproject_position(pt)
		if p.y<130 or p.y>h-(189 if g.reel.outcome else 120):continue
		var length:=clampf(540./maxf(1.,cam.position.distance_to(pt)),22.,68.)
		var area:=Rect2(p.x-length*.5-4,p.y-15,length+8,24)
		var crowded:=false
		for prev in occupied:
			if area.intersects(prev):
				crowded=true
				break
		if crowded:continue
		occupied.append(area)
		box(p.x-length*.5-1,p.y-1,length+2,6,INK)
		box(p.x-length*.5,p.y,length*u.hp/u.max_hp,4,TEAM[u.team])
		if u.stun>0:diamond(p.x,p.y-10,5,GOLD)

func clock_text(t:float)->String:return "%02d:%02d"%[int(t/60.),int(t)%60]
func war()->void:
	if g.cinema and g.panel=="":return
	if g.wave.aiming:
		waves.field(self)
		return
	health()
	var b=g.sim
	gradient(0,0,w,135,Color(INK,.62),Color(INK,0.),true)
	frame(cx-393,15,786,84)
	register("_",cx-393,15,786,84)
	txt(clock_text(b.time),cx,45,28,LIGHT,true,1)
	txt("涨 潮" if b.high_tide else "退 潮",cx,77,16,TEAM[1] if b.high_tide else GOLD,true,1)
	for i in 2:
		var x:=cx-368+i*446
		txt(g.SIDES[i],x,45,21,TEAM[i],true)
		txt(str(b.alive[i]),x+67,43,29,LIGHT,true)
		txt("潮钟静默" if g.rules&8 else "钟鸣  %d     占圈  %d"%[b.rings[i],b.presence[i]],x+289,47,17,PALE,false,2)
		box(x,73,288,7,LINE)
		box(x,73,b.charge[i]*288,7,TEAM[i])
		if b.orders[i]!=0:
			plate(x-8,96,303,33,DARK)
			txt(B.ORDER_NAMES[b.orders[i]],x+4,112,16,TEAM[i],true)
			txt(B.ORDER_PHASES[b.orders[i]][b.phases[i]],x+280,112,16,LIGHT,true,2)
	btn("menu","菜单",28,25,93,44)
	if g.reel.outcome:btn("report","返回战报",w-162,25,130,44,true)
	elif g.drill.active:btn("drill","返回练兵场",w-162,25,130,44)
	elif g.wave.forked:btn("origin","返回原局",w-162,25,130,44)
	elif g.wave.lesson>=0:btn("home","主菜单",w-162,25,130,44)
	elif g.plans.problem>=0:btn("challenges","返回破局",w-162,25,130,44)
	elif g.voyage.active:btn("voyage","返回航线",w-162,25,130,44)
	else:btn("edit","返回布阵" if g.watching_last else "重新布阵",w-162,25,130,44)
	if g.reel.outcome:
		var pos:int=g.reel.target if g.reel.target>=0 else b.tick
		var length:int=maxi(1,g.reel.outcome.tick)
		frame(cx-447,h-177,894,74)
		register("_",cx-447,h-177,894,74)
		txt("回看   /   "+g.reel.tag,cx-419,h-156,17,GOLD,true)
		txt("正在定位…" if g.reel.target>=0 else "拖动时间轴   ·   左右键跳转 2 秒   ·   Esc 返回战报",cx,h-156,16,LIGHT,false,1)
		txt("%.1f   /   %.1f 秒"%[pos/30.,length/30.],cx+418,h-156,16,PALE,false,2)
		box(cx-418,h-132,836,7,LINE)
		box(cx-418,h-132,836.*pos/length,7,GOLD)
		for m in g.reel.picks:diamond(cx-418+836.*m.tick/length,h-128,7,TEAM[m.team])
		diamond(cx-418+836.*pos/length,h-128,10,LIGHT)
		register("scrub",cx-424,h-144,848,31)
	elif g.drill.active:
		frame(29,90,225,50,DARK,GOLD)
		txt("背摔  %d     反顶  %d"%[g.drill.throws,g.drill.blocks],141,115,19,GOLD,true,1)
	elif b.time>3. and not g.cinema:
		var total:int=b.collisions[0]+b.collisions[1]
		if total>0:
			plate(28,84,159,33,DARK)
			txt("连撞     %d   :   %d"%[b.collisions[0],b.collisions[1]],107,100,16,GOLD,true,1)
	var y:=h-86.
	gradient(0,h-145,w,145,Color(INK,0.),Color(INK,.7),true)
	frame(cx-447,y-10,894,73)
	register("_",cx-447,y-10,894,73)
	btn("pause","继续" if g.paused else "暂停",cx-431,y,98,51,g.paused)
	for i in 5:
		btn("speed:"+str(i),["¼×","½×","1×","2×","4×"][i],cx-321+i*71,y,64,51,i==g.speed,19)
	btn("director","运镜  C",cx+47,y,125,51,g.director)
	btn("reset","全景  R",cx+183,y,115,51)
	btn("clean","净屏  H",cx+309,y,123,51)
	if g.focus>=0 and g.focus<g.sim.units.size():
		var u=g.sim.units[g.focus]
		frame(25,h-207,321,110)
		portrait(u.kind,39,h-193,82)
		txt(B.TYPES[u.kind].name+(" · 英灵" if u.summoned else ""),135,h-175,20,TEAM[u.team],true)
		txt("生命 %d   击败 %d"%[maxi(0,ceili(u.hp)),u.kills],135,h-146,17,LIGHT)
		txt("伤害 %d   治疗 %d"%[u.damage,u.healing],135,h-119,16,PALE)
	elif g.anim<6. and not g.reel.outcome and not g.wave.special() and not g.drill.active and b.orders==[0,0]:
		plate(cx-326,h-148,652,45,Color(INK,.76))
		txt("点选战士跟随    /    WASD 移动    /    右键旋转    /    空格暂停",cx,h-125,19,LIGHT,true,1)

func results()->void:
	var b=g.sim
	var x:=cx-485.
	var y:=cy-394.+28.*pow(1.-minf(g.anim*3.,1.),3.)
	box(0,0,w,h,Color(INK,.57))
	frame(x,y,970,789,DARK,Color("987848"))
	txt("战  报     /     "+S.MAPS[g.map_id]+"     /     "+clock_text(b.time),x+46,y+48,19,GOLD,true)
	txt("种子   %06d"%g.rng_seed,x+921,y+48,18,PALE,false,2)
	btn("detail","兵种战功  ›",cx-85,y+25,170,43,false,18)
	var title:String=["朱军获胜","青军获胜","双方战平"][b.winner]
	if g.voyage.active:title="海路远征   ·   第 %d 战   ·   %s"%[g.voyage.leg,"胜利" if b.winner==0 else "再试一次"]
	if g.plans.problem>=0:
		title=g.SIDES[g.plans.leader()]+("破局成功" if b.winner==g.plans.leader() else "待破局")
	if g.drill.active:title="练兵场   ·   "+title
	if g.wave.forked:title="借潮翻盘成功" if b.winner==g.wave.side else "潮向未改胜负"
	elif g.wave.lesson>=0:title="原局   ·   "+title
	if g.budget:title=S.NAMES[g.active_case]+("   ·   试炼通过" if b.winner==0 else "   ·   试炼失败")
	txt(title,cx,y+111,43,TEAM[b.winner] if b.winner<2 else GOLD,true,1)
	if g.drill.active:
		txt("背摔  %d 次    /    反顶  %d 次"%[g.drill.throws,g.drill.blocks],cx,y+146,17,GOLD,true,1)
	elif g.wave.forked:
		var w=g.wave
		var old=w.original.sim
		txt(g.SIDES[w.side]+"  /  第 %d 次"%w.tries,x+46,y+106,19,TEAM[w.side],true)
		txt("%.2f 秒  ·  "%(w.instant/30.)+("外推" if w.sign_==1 else "内聚"),x+921,y+106,18,GOLD,true,2)
		txt("原局  朱余 %d    青余 %d     /     此次  朱余 %d    青余 %d"%[old.alive[0],old.alive[1],b.alive[0],b.alive[1]],cx,y+146,17,GOLD,true,1)
	elif not g.voyage.active and not g.watching_last and g.wave.lesson<0:
		if g.plans.problem>=0:txt("按 G 改令再战",x+916,y+111,18,GOLD,true,2)
		else:btn("council","改令再战   G",x+739,y+89,182,45,true,18)
		for i in 2:txt(g.SIDES[i]+"   "+B.ORDER_NAMES[b.orders[i]],x+49,y+99+i*26,16,TEAM[i],true)
	var best=[null,null]
	for u in b.units:
		var top=best[u.team]
		if top==null or u.damage+u.healing>top.damage+top.healing:best[u.team]=u
	rule(x+41,y+161,888)
	for i in 2:
		var tx:=x+53+i*551
		var u=best[i]
		txt(g.SIDES[i],tx,y+197,25,TEAM[i],true)
		txt("军费   %d"%g.cost[i],tx+301,y+197,18,GOLD,false,2)
		if u:
			portrait(u.kind,tx,y+226,74)
			txt("主力   "+B.TYPES[u.kind].name,tx+93,y+243,21,LIGHT,true)
			txt("击败 %d   伤害 %d   治疗 %d"%[u.kills,u.damage,u.healing],tx+93,y+279,16,PALE)
	for j in 5:
		var top:=y+337+j*39
		var values:Array=[b.alive,b.kills,b.damage,b.healing,b.rings][j]
		var label:String=["存活","击败","伤害","治疗","钟鸣"][j]
		txt(label,cx,top,18,PALE,true,1)
		for i in 2:
			var val:int=roundi(values[i])
			var len_px:=245.*val/maxf(1.,maxf(values[0],values[1]))
			box(cx+54 if i else cx-299,top-5,245,10,LINE)
			if len_px>0:box(cx+54 if i else cx-54-len_px,top-5,len_px,10,TEAM[i])
			txt(str(val),cx-334+i*668,top,20,LIGHT,true,0 if i else 2)
	txt("兵力变化",x+54,y+552,17,MUTED)
	var length:int=g.journal.size()
	var maxn:float=maxf(g.tally[0],g.tally[1])*1.15
	for pair in g.journal:maxn=maxf(maxn,maxf(pair[0],pair[1]))
	for i in 2:
		var pts:=PackedVector2Array()
		var denom:=float(maxi(1,length-1))
		for j in length:pts.append(Vector2(x+166+j*741./denom,y+577.-g.journal[j][i]*52./maxn))
		draw_polyline(pts,TEAM[i],2.6,true)
	for e in g.spells:diamond(x+166.+741.*e[0]/maxf(.1,b.time),y+583.,4,TEAM[e[1]])
	if not g.plans.round_events.is_empty():txt("点标记回看",x+54,y+577,15,GOLD)
	for idx in g.plans.round_events.size():
		var item:Array=g.plans.round_events[idx]
		var px:float=x+166.+741.*item[0]/maxi(1,b.tick)
		var py:float=y+526.+item[1]*55.
		var id:="maneuver:"+str(idx)
		var col:Color=GOLD if hover==id else TEAM[item[1]]
		box(px-1.,y+525.+item[1]*29.,2.,24.,Color(col,.62))
		diamond(px,py,10,INK)
		diamond(px,py,7,col)
		register(id,px-17,py-16,34,32)
		if hover==id:tip=g.SIDES[item[1]]+"  ·  %.1f 秒  "%(item[0]/30.)+B.ORDER_PHASES[b.orders[item[1]]][item[2]]+"  ·  点击回看"
	rule(x+41,y+601,888)
	txt("战局回看",x+47,y+633,19,GOLD,true)
	for i in g.reel.picks.size():
		var m:Dictionary=g.reel.picks[i]
		btn("reel:"+str(i),"%.1fs   %s"%[m.tick/30.,m.name],x+151+i*201,y+613,193,42,false,17,TEAM[m.team],"以半速回看，可拖动时间轴")
		diamond(x+165+i*201,y+634,4,TEAM[m.team])
	btn("reel:-1","全场时间轴",x+759,y+613,162,42,false,17,GOLD)
	txt("朱军",x+48,y+681,16,TEAM[0],true)
	txt(" / ",x+82,y+681,16,MUTED)
	txt("青军",x+102,y+681,16,TEAM[1],true)
	for j in 4:
		var left:=x+167.+191.*j
		var scores:Array=[b.launches,b.collisions,b.guards,b.rescues][j]
		txt(["击飞","连撞","格挡","援护"][j],left,y+681,17,PALE)
		txt(str(scores[0]),left+95,y+681,17,TEAM[0],true,2)
		txt("/",left+102,y+681,16,MUTED)
		txt(str(scores[1]),left+117,y+681,17,TEAM[1],true)
	if not g.wave.special() and not g.prior.is_empty() and not g.watching_last and not g.voyage.active:
		var prev:Dictionary=g.prior
		txt("上局   %s   ·   %s   ·   朱余 %d   青余 %d   ·   %.1f 秒"%[S.MAPS[prev.map],["朱胜","青胜","平局"][prev.winner],prev.alive[0],prev.alive[1],prev.tick/30.],cx,y+146,16,GOLD,false,1)
	if g.drill.active:
		btn("home","主菜单",x+48,y+716,175,51)
		btn("replay","再战一次",x+236,y+716,209,51)
		btn("drill","换将试阵   ›",x+459,y+716,461,51,true,21)
		return
	if g.wave.special():
		waves.footer(self,x,y)
		return
	btn("home","主菜单",x+48,y+716,175,51)
	if g.plans.problem>=0:
		btn("replay","同阵回放",x+236,y+716,209,51)
		btn("challenges","另选一局",x+459,y+716,209,51)
		btn("council","再试一道令" if b.winner==g.plans.leader() else "下令翻盘  ›",x+682,y+716,238,51,true,21)
		return
	if g.voyage.active:
		btn("replay","同阵回放",x+236,y+716,209,51)
		btn("voyage","远征结算" if g.voyage.done() else ("招募下一队   ›" if b.winner==0 else "重选援军   ›"),x+459,y+716,461,51,true,21)
		return
	if g.wave.allowed(g):btn("aim","借潮翻盘",x+236,y+716,209,51,true,20,TEAM[1],"倒回这一仗，用一次潮浪帮败方逆转")
	else:btn("gallery","战例与试炼",x+236,y+716,209,51)
	btn("replay","同阵回放",x+459,y+716,209,51)
	btn("edit","返回布阵" if g.watching_last else "调整阵容",x+682,y+716,238,51,true,21)

func manifest(ids:Array)->String:
	var names:=PackedStringArray()
	for id in ids:names.append(g.voyage.TEAMS[id][0])
	return "   ·   ".join(names)

func voyage_chart(x:float,y:float)->void:
	var fleet=g.voyage
	var leg:int=fleet.picks.size()
	var done:bool=fleet.done()
	txt("航线   %06d     /     战败 %d 次"%[fleet.seed_id,fleet.losses],x+269,y+47,18,PALE)
	btn("newroute","确认放弃本航线" if fleet.confirm else "更换航线",x+860,y+23,193,45,false,18)
	for i in 5:
		var sx:=x+151.+214*i
		var col:Color=TEAM[1] if i<leg else (GOLD if i==leg else MUTED)
		if i<4:box(sx+21,y+127,172,3,TEAM[1] if i<leg else LINE)
		diamond(sx,y+128,17,col)
		txt(str(i+1),sx,y+127,16,INK,true,1)
		txt(S.MAPS[fleet.route[i]],sx,y+165,19,col,true,1)
	rule(x+40,y+199,1089)
	txt("朱军编制",x+53,y+231,19,TEAM[0],true)
	txt(manifest(fleet.picks) if leg else "尚未招募。每战加入一支队伍，全员在下一战恢复。",x+190,y+231,19,LIGHT)
	if done:
		txt("五岛平定",cx,y+342,60,GOLD,true,1)
		txt("你带着五支队伍走完了整条海路。",cx,y+427,24,LIGHT,true,1)
		txt("换一条航线，重新选择同行的伙伴。",cx,y+485,20,PALE,false,1)
		btn("close","返回主菜单",cx-178,y+565,356,63,true,22)
		return
	txt("青军布防",x+53,y+274,19,TEAM[1],true)
	txt(manifest(fleet.foes),x+190,y+274,19,LIGHT)
	btn("portorder:1","军令   ·   "+B.ORDER_NAMES[g.plans.naval]+"     ›",x+860,y+222,257,57,true,18)
	var defense:Dictionary={}
	for id in fleet.foes:
		var troop:Array=fleet.TEAMS[id]
		for i in [1,3]:
			var k:int=troop[i]
			defense[k]=defense.get(k,0)+troop[i+1]
	var n:=0
	for k in defense:
		var px:=x+53+n*104
		portrait(k,px,y+303,48)
		txt("×%d"%defense[k],px+53,y+327,17,LIGHT,true)
		n+=1
	y+=78
	txt(S.GROUND[fleet.map_index()],x+53,y+318,18,GOLD)
	txt("败后增援    蟹盾武士 × %d"%mini(fleet.streak*2,8) if fleet.streak else "三选一    ·    招募后直接开战",x+1118,y+318,18,GOLD,true,2)
	for i in 3:
		var left:=x+42+i*366
		var squad:Array=fleet.TEAMS[fleet.offers[i]]
		var id:="sail:"+str(i)
		var active:bool=hover==id
		var top:=y+353-(4.*fade if active else 0.)
		frame(left,top,351,309,PANE,GOLD if active else LINE)
		txt(squad[0],left+24,top+35,25,LIGHT,true)
		txt(S.STANCES[squad[5]],left+326,top+37,17,GOLD,true,2)
		for j in 2:
			var k:int=squad[1+j*2]
			portrait(k,left+24+j*154,top+62,58)
			txt(B.TYPES[k].name,left+89+j*154,top+76,17,PALE,true)
			txt("× %d"%squad[2+j*2],left+89+j*154,top+105,18,GOLD,true)
		rule(left+23,top+139,305)
		paragraph(squad[6],left+23,top+157,18,306,LIGHT)
		btn(id,"招募出战    ›",left+21,top+233,309,54,active,20)
	txt("胜利后保留招募的队伍。战败可重选，并得到增援。每战结束自动保存航线。",cx,y+692,17,PALE,false,1)

func modal()->void:
	hitboxes.clear()
	register("_",0,0,w,h)
	box(0,0,w,h,Color(INK,.65))
	var r:Vector2={"challenges":Vector2(1212,680),"council":Vector2(1220,766),"voyage":Vector2(1170,810),"menu":Vector2(485,502),"gallery":Vector2(1170,703),"grounds":Vector2(1220,740),"settings":Vector2(640,655),"guide":Vector2(925,690),"files":Vector2(1030,550),"rules":Vector2(744,627),"detail":Vector2(1000,712)}[g.panel]
	var x:=cx-r.x*.5
	var y:=cy-r.y*.5+15.*pow(1.-minf(1.,popup_t*7.),3.)
	frame(x,y,r.x,r.y,DARK,Color("886f49"))
	diamond(x+42,y+49,10,GOLD)
	txt({"challenges":"同阵破局","council":"军令推演","voyage":"海路远征","menu":"游戏菜单","gallery":"战例与试炼","grounds":"选择战场","settings":"游戏设置","guide":"玩法指南","files":"阵容存档","rules":"沙盒规则","detail":"兵种战功"}[g.panel],x+69,y+47,28,LIGHT,true)
	btn("close","×",x+r.x-75,y+23,49,45,false,29)
	rule(x+36,y+88,r.x-72)
	match g.panel:
		"challenges":council.challenges(self,x,y)
		"council":council.show(self,x,y)
		"voyage":voyage_chart(x,y)
		"menu":
			var list:=[["close","返回游戏"],["edit","重新布阵"] if g.mode=="war" else ["files","阵容存档"],["settings","游戏设置"],["guide","玩法指南"],["home","返回主菜单"],["quit","退出游戏"]]
			if g.drill.active:list[1]=["drill","返回练兵场"]
			if g.plans.problem>=0:list[1]=["challenges","返回破局"]
			if g.voyage.active:list[1]=["voyage","返回航线"]
			if g.wave.forked or g.wave.aiming:list[1]=["origin","返回原局"]
			elif g.wave.lesson>=0:list[1]=["replay","重看原局"]
			for i in list.size():btn(list[i][0],list[i][1],x+42,y+112+i*61,r.x-84,47,i==0)
		"gallery":
			for p in 3:btn("chapter:"+str(p),S.BOOKS[p],x+288+187*p,y+23,177,45,g.chapter==p,19)
			btn("new","空白沙盒",x+878,y+23,183,45,true,19)
			for j in 2:
				var left:=x+40+j*555
				txt(["自 由 战 例     /     双方皆可编辑","限 额 试 炼     /     率领朱军取胜"][j],left,y+127,19,GOLD,true)
				for i in 4:
					var n:int=S.PAGES[g.chapter][i+j*4]
					var top:=y+156+i*127
					var id:="case:"+str(n)
					var over:=hover==id
					frame(left,top,534,111,Color("234558") if over else PANE,GOLD if over else LINE)
					portrait(S.PICT[n],left+13,top+13,85)
					txt(S.NAMES[n],left+118,top+30,23,LIGHT,true)
					var gold:String=(("已胜   " if g.options.stars&(1<<S.TRIALS.find(n)) else "")+"军费  %d"%S.BUDGETS[n]) if j else S.MAPS[S.MAP_IDS[n]]
					txt(gold,left+510,top+31,17,GOLD,false,2)
					paragraph(S.NOTES[n],left+118,top+53,17,395)
					register(id,left,top,534,111)
		"grounds":
			for i in S.MAPS.size():
				var left:=x+38+i%3*386
				var top:=y+110+(i/3)*273
				var id:="island:"+str(i)
				var chosen:bool=g.map_id==i
				var raised:=hover==id
				if raised:top-=3.*fade
				frame(left,top,371,255,PANE if not raised else Color("2d4c5a"),GOLD if chosen or raised else LINE)
				draw_texture_rect_region(ISLES[i],Rect2(left+8,top+8,355,158),Rect2(0,32,512,228))
				gradient(left+8,top+105,355,63,Color(INK,.0),Color(INK,.92),true)
				var tint:=Color(["ffb667","d5f1ff","ff9166","7cf2c8","ffcf69","bbcbff"][i])
				diamond(left+32,top+141,9,tint)
				txt(S.MAPS[i],left+55,top+140,24,tint,true)
				if chosen:txt("当前战场",left+337,top+141,16,GOLD,true,2)
				paragraph(S.GROUND[i],left+24,top+179,18,323,LIGHT)
				register(id,left,top,371,255)
			txt("与岩石重叠的战士会自动移除   ·   可用 Ctrl + Z 撤销",cx,y+687,18,PALE,false,1)
		"detail":
			for page in Catalog.LABELS.size():btn("ledger:"+str(page),Catalog.LABELS[page],x+327+page*167,y+24,155,43,g.detail_bank==page,18)
			# Show identical columns on both sides to make comparison easier.
			var values:=[]
			for team in 2:
				var rows:=[]
				for k in B.TYPES.size():rows.append([0,0,0,0.,0.])
				values.append(rows)
			for u in g.sim.units:
				var row:Array=values[u.team][u.kind]
				row[0]+=1
				row[1]+=int(u.hp>0.)
				row[2]+=u.kills
				row[3]+=u.damage
				row[4]+=u.healing
			for t in 2:
				var left:=x+181.+402*t
				txt(g.SIDES[t],left+178,y+126,24,TEAM[t],true,1)
				for j in 5:
					txt(["参战","存活","击败","伤害","治疗"][j],left+[45,106,168,259,348][j],y+166,17,PALE,true,2)
			for i in Catalog.count(g.detail_bank):
				var unit:int=Catalog.unit(g.detail_bank,i)
				var top:=y+212+i*55
				if i%2==0:plate(x+27,top-24,946,49,PANE)
				portrait(unit,x+42,top-19,38)
				txt(B.TYPES[unit].name,x+92,top,17,LIGHT,true)
				for t in 2:
					var left:=x+181.+402*t
					for j in 5:
						var val:=roundi(values[t][unit][j])
						var fought:bool=values[t][unit][0]>0
						txt(str(val) if fought else "–",left+[45,106,168,259,348][j],top,18,TEAM[t] if val else (PALE if fought else LINE),false,2)
			txt("蟹盾计入召唤的英灵   ·   潮钟造成的伤害与击败只计入阵营",cx,y+661,18,PALE,false,1)
		"rules":
			var titles:=CONDITIONS
			var text:=["始终涨潮，涉水减速，雷击传得更远。","增强冲锋、炮击和重锤的击退与击飞。","双方初始与召唤战士的生命上限翻倍。","关闭中央潮钟，双方只靠兵种和站位对决。"]
			for i in 4:
				var top:=y+117+i*77
				var on:bool=(g.rules&(1<<i))>0
				btn("rule:"+str(i),titles[i]+("  ·  开" if on else "  ·  关"),x+41,top,185,56,on,18)
				txt(text[i],x+254,top+27,18,PALE)
			rule(x+38,y+435,664)
			txt("战斗种子",x+42,y+477,20,LIGHT,true)
			plate(x+155,y+454,149,46,PANE)
			txt(g.seed_text if g.seed_text!="" else "%06d"%g.rng_seed,x+230,y+476,23,GOLD,true,1)
			txt("键入 1–999999，回车确认。退格删除。",x+326,y+476,17,PALE)
			btn("default","重置规则",x+41,y+536,221,55)
			btn("apply","完成",x+282,y+536,418,55,true)
		"settings":
			var keys:=["music","sound","quality","full","shake","bars","fps"]
			for i in keys.size():
				var key:String=keys[i]
				var top:=y+127+i*72
				var val=g.options[key]
				txt(["音乐","音效与海浪","渲染质量","全屏","镜头震动","近景生命条","显示帧率"][i],x+51,top+13,21,LIGHT,true)
				if i<2:
					btn(key+":-1","−",x+278,top-10,46,46)
					btn(key+":1","+",x+544,top-10,46,46)
					for j in 10:box(x+344+19*j,top+4,15,16,GOLD if j<val else LINE)
				else:
					var label:String=["流畅","均衡","精致"][int(val)] if i==2 else ("开启" if val else "关闭")
					if g.gentle and i in [2,3]:btn("_","临时流畅模式",x+278,top-10,312,46,false,18)
					else:btn(key,label,x+278,top-10,312,46,val!=0 if i==2 else val,18)
			txt("设置自动保存    ·    F11 切换全屏",cx,y+618,16,PALE,false,1)
		"files":
			for i in 4:
				var d:Dictionary=g.slots[i]
				var top:=y+115+i*96
				plate(x+34,top,962,80,PANE)
				txt("0"+str(i+1),x+59,top+40,27,GOLD,true)
				var status:bool=g.store.issues.get("slot"+str(i),false)
				txt(("文件损坏" if status else "空位") if d.is_empty() else "%s   ·   %d 名"%[S.MAPS[d.map],d.units.size()],x+130,top+26,19,LIGHT,true)
				txt(("可写入新阵容" if d.is_empty() else d.stamp+"    %06d"%d.seed)+("  ·  已回退" if status and not d.is_empty() else ""),x+130,top+56,16,PALE)
				if not d.is_empty():
					var tags:=PackedStringArray()
					for flag in 4:
						if int(d.get("rules",0))&(1<<flag):tags.append(CONDITIONS[flag])
					var pair:Array=d.get("plans",[0,0])
					for t in 2:txt(g.SIDES[t]+"  "+B.ORDER_NAMES[pair[t]],x+435+t*144,top+25,17,TEAM[t],true)
					txt("常规战斗" if tags.is_empty() else " · ".join(tags),x+435,top+55,16,PALE)
				btn("save:"+str(i),"确认覆盖" if g.confirm_index==i else "保存",x+709,top+16,135,46,g.confirm_index==i,18)
				if not d.is_empty():btn("load:"+str(i),"读取",x+859,top+16,113,46,false,18)
			txt("保存初始阵容、军令、战场、种子及规则",cx,y+513,17,PALE,false,1)
		"guide":
			var pairs:=[
				["01  布阵","1–8 选兵，V 翻页，Tab 换军。左键点击或拖动放置，右键移除。\nF 换阵型，T 换战术。Ctrl + Z 撤销，Ctrl + Y 重做。"],
				["02  出战","G 选全军军令，空格开战。战报按 G 可保持布阵、改令再战。\n试炼只能编辑朱军。消灭对方全部战士即可获胜。"],
				["03  潮钟","中央金圈内人数占优即可蓄能。钟响震退敌人、鼓舞己方。\n每 10 秒涨落潮，涨潮减慢涉水单位并增强雷击传导。"],
				["04  观战","WASD 平移，Q / E 旋转，滚轮缩放。拖动中键转向，加 Shift 平移。\n点选战士跟随，R 回全景。C 自动运镜，H 净屏，再按一次恢复。"],
				["05  借潮","自由战报点借潮翻盘，拖动时间轴，点击战场。Tab 换潮向，空格放潮。\n箭头键移动半秒，加 Shift 逐帧微调。潮浪推拉双方，不直接扣血。"]
			]
			for i in pairs.size():
				var top:=y+122+i*104
				txt(pairs[i][0],x+42,top+20,21,GOLD,true)
				paragraph(pairs[i][1],x+206,top,18,685,LIGHT)
				if i<4:rule(x+43,top+81,r.x-86)
			txt("战报可点选时刻回看    ·    两分钟后双方持续损血    ·    F11 全屏",cx,y+650,17,PALE,false,1)

func _process(delta:float)->void:
	timer+=delta
	popup_t+=delta
	if g.panel!=old_panel:
		popup_t=0.
		old_panel=g.panel
	var next:=at(get_local_mouse_position())
	if next!=hover:
		hover=next
		fade=0.
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover not in ["","_"] else Input.CURSOR_ARROW)
	fade=minf(1.,fade+delta*10.)

func _draw()->void:
	w=size.x
	h=size.y
	cx=w*.5
	cy=h*.5
	hitboxes.clear()
	tip=""
	hot_unit=-1
	match g.mode:
		"home":home()
		"drill":g.drill.paint(self)
		"book":book()
		"edit":editor()
		"war":war()
		"result":results()
	if g.panel!="":modal()
	if (g.toast_left>0. or tip!="") and not g.cinema and (g.panel=="" or g.panel in ["files","voyage"]):
		var s:String=tip if tip!="" else g.toast
		var width:=regular.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+66
		var y:=148. if g.mode!="home" else h-117.
		if g.mode=="result":y=cy+57.
		if g.wave.aiming:y=h-238.
		if g.panel in ["files","voyage"]:y=h-63.
		elif g.mode=="war" and not g.wave.aiming:y=h-(235. if g.reel.outcome else 202.)
		plate(cx-width*.5,y,width,43,DARK)
		diamond(cx-width*.5+20,y+22,5,GOLD)
		txt(s,cx+5,y+21,19,LIGHT,false,1)
	if g.options.fps and not g.cinema:
		plate(w-130,1,125,22,INK,2)
		txt("%d FPS"%Engine.get_frames_per_second(),w-66,12,15,GOLD,true,1)

extends RefCounted
## The chart is an illustration of the intent, not an oracle for the actual battle.
const B=preload("res://sim/battle.gd")
const F=preload("res://lands/field.gd")
const S=preload("res://game/scenarios.gd")
const NAMES=["自由","合围","诱敌","应变"]
var water:Array[Vector2]=[]
var last_map:=-1

func course(h,origin:Vector2,mirror:float,points:Array,color:Color,scale:float=1.)->void:
	var path:=PackedVector2Array()
	for v in points:
		path.append(origin+Vector2(v.x*mirror,v.y)*scale)
	var offset:=fmod(h.timer*27.,18.)
	var weight:=clampf(scale*2.8,1.6,3.)
	h.draw_polyline(path,Color(h.INK,.72),weight*2.5,true)
	h.draw_polyline(path,Color(color,.62),weight,true)
	var delta:=Vector2.ZERO
	for j in range(1,path.size()):
		var a:=path[j-1]
		var b:=path[j]
		delta=(b-a).normalized()
		var ab:=a.distance_to(b)
		while offset<ab:
			h.draw_line(a+delta*offset,a+delta*minf(ab,offset+6.),color,weight*1.44,true)
			offset+=18.
		offset-=ab
	var tip:=path[-1]
	var side:=delta.orthogonal()*weight*2.45
	var tail:=tip-delta*weight*5.1
	h.draw_colored_polygon(PackedVector2Array([tip+delta*weight*1.25,tail+side,tail-side]),color)

func arrows(h,mid:Vector2,t:int,plan:int,scale:float=1.)->void:
	var color:Color=h.TEAM[t]
	var sign_x:=1.-t*2.
	var p:=mid+Vector2(0,(t*2-1)*12)*scale
	match plan:
		0:
			for j in [-1,0,1]:
				course(h,p,sign_x,[Vector2(-157,j*57),Vector2(-21-abs(j)*21,j*54)],color,scale)
		1:
			for j in [-1,1]:
				course(h,p,sign_x,[Vector2(-154,j*55),Vector2(-91,j*119),Vector2(43,j*119),Vector2(98,j*57)],color,scale)
			course(h,p,sign_x,[Vector2(-164,0),Vector2(-40,0)],color,scale)
		2:
			course(h,p,sign_x,[Vector2(-120,0),Vector2(-36,0),Vector2(-49,32),Vector2(-156,32)],color,scale)
			for j in [-1,1]:
				course(h,p,sign_x,[Vector2(-212,90*j),Vector2(-63,90*j),Vector2(-29,66*j)],h.GOLD,scale)
		3:
			course(h,p,sign_x,[Vector2(-158,23),Vector2(-32,23)],color,scale)
			course(h,p,sign_x,[Vector2(-227,-2),Vector2(-134,-90),Vector2(-59,-90)],h.GOLD,scale)

func chart(h,x:float,y:float)->void:
	var g=h.g
	var mid:=Vector2(x+310,y+181)
	h.frame(x,y,620,362,Color("163843"),Color("476673"))
	if last_map!=g.map_id:
		last_map=g.map_id
		water.clear()
		for z in range(-14,14):
			for a in range(-24,24):
				var tile:=Vector2(a+.5,z+.5)
				if F.wet(last_map,tile):water.append(tile*12.6)
	for v in water:h.box(mid.x+v.x-6.32,mid.y+v.y-6.32,12.7,12.7,Color("1e5366"))
	for j in 2:h.gradient(x+6+j*304,y+5,304,352,Color(h.TEAM[j],.105 if j==0 else 0.),Color(h.TEAM[j],.105 if j==1 else 0.))
	for i in range(-5,6):h.box(mid.x+i*50.4,y+5,1.2,352,Color(h.PALE,.31 if i==0 else .1))
	for j in range(-3,4):h.rule(x+6,mid.y+j*50.4,608,Color(h.PALE,.1))
	for stone in F.rocks(g.map_id):
		var p:Vector2=mid+stone*12.6
		h.draw_circle(p,18,h.INK)
		h.diamond(p.x,p.y,14,h.MUTED)
		h.diamond(p.x,p.y+4,10,h.LINE)
	if not g.rules&8:
		h.draw_circle(mid,44,Color(h.GOLD,.08))
		h.draw_arc(mid,44,0.,TAU,60,Color(h.GOLD,.55),1.7,true)
		h.diamond(mid.x,mid.y,10,h.GOLD)
		h.diamond(mid.x,mid.y,5,h.INK)
	var size:=4.1 if g.roster.size()<300 else 3.
	for u in g.roster:
		var p:=mid+Vector2(u.x,u.z)*12.6
		var r:=size*(1.36 if u.kind in [3,7,14] else 1.)
		h.draw_circle(p,r+1.3,h.INK)
		h.draw_circle(p,r,h.TEAM[u.team])
	for t in [1-g.plans.squad,g.plans.squad]:
		if g.tally[t]>0:arrows(h,mid,t,g.plans.draft[t])
	for t in 2:
		var corner:=x+17+t*448
		h.plate(corner,y+14,137,32,h.INK)
		h.txt(g.SIDES[t]+"   "+B.ORDER_NAMES[g.plans.draft[t]],corner+68,y+29,16,h.TEAM[t],true,1)

func ledger(h,x:float,y:float)->void:
	var plans=h.g.plans
	var logbook:Dictionary=plans.history()
	var k:int=plans.key(plans.draft)
	h.txt("同阵战绩",x,y+15,21,h.GOLD,true)
	h.txt("行  朱军     列  青军",x+133,y+16,16,h.PALE)
	for a in 4:
		h.txt(NAMES[a],x+95.+a*60,y+52,16,h.TEAM[1] if a==plans.draft[1] else h.MUTED,true,1)
		h.txt(NAMES[a],x+24,y+85.+a*32,16,h.TEAM[0] if a==plans.draft[0] else h.MUTED,true,1)
		for b in 4:
			var slot:=a*4+b
			var px:=x+68+b*60
			var py:=y+71+a*32
			var mark:int=logbook[slot].winner if logbook.has(slot) else -1
			var id:="pair:"+str(slot)
			var open:bool=not (h.g.budget or plans.problem>=0) or [a,b][1-plans.leader()]==0
			if open:h.register(id,px-3,py-2,60,32)
			h.plate(px,py,54,28,h.GOLD if k==slot else h.PALE if h.hover==id else h.LINE,4.)
			h.plate(px+2,py+2,50,24,h.PANE if mark<0 else h.TEAM_DEEP[mark] if mark<2 else h.LINE,3.)
			h.txt(["朱","青","平"][mark] if mark>=0 else ("·" if open else ""),px+27,py+14,15,h.LIGHT if mark>=0 else h.MUTED,true,1)
	h.box(x+333,y+17,1,173,h.LINE)
	var left:=x+364
	h.txt("这组军令",left,y+30,17,h.PALE,true)
	if logbook.has(k):
		var past:Dictionary=logbook[k]
		h.txt(["朱军胜","青军胜","平局"][past.winner],left,y+76,31,h.TEAM[past.winner] if past.winner<2 else h.GOLD,true)
		h.txt("%.1f 秒    余兵  %d  /  %d"%[past.time,past.alive[0],past.alive[1]],left,y+122,18,h.LIGHT)
	else:
		h.txt("尚未交锋",left,y+76,27,h.LIGHT,true)
		h.txt("保持布阵与种子，试试不同军令。",left,y+122,16,h.PALE)
	h.txt("点格子选令   ·   本次 %d 组"%logbook.size(),left,y+167,16,h.MUTED)

func show(h,x:float,y:float)->void:
	var g=h.g
	var plans=g.plans
	var t:int=plans.squad
	var color:Color=h.TEAM[t]
	h.txt(S.MAPS[g.map_id]+"    /    种子  %06d"%g.rng_seed,x+254,y+47,18,h.PALE,true)
	h.txt(("Tab  换军     " if not g.budget and plans.problem<0 else "")+"1–4  选令     Enter  确认",x+1103,y+47,17,h.PALE,false,2)
	chart(h,x+40,y+114)
	h.txt("箭头示意进军方向，金色代表后续行动。",x+42,y+497,16,h.PALE)
	h.txt("朱 %d    青 %d"%g.tally,x+659,y+497,17,h.LIGHT,true,2)
	ledger(h,x+43,y+528)
	var left:=x+697
	for side in 2:
		var corner:=left+side*249
		if (g.budget or plans.problem>=0) and side!=plans.leader():
			h.txt(g.SIDES[side]+"锁定",corner+117,y+138,19,h.MUTED,true,1)
		else:h.btn("squad:"+str(side),g.SIDES[side],corner,y+114,235,48,t==side,21,h.TEAM[side])
	for j in B.ORDER_NAMES.size():
		var id:="directive:"+str(j)
		var selected:bool=plans.draft[t]==j
		var top:float=y+179+j*103-(2.*h.fade if h.hover==id else 0.)
		h.frame(left,top,484,93,h.PANE.lerp(color,.12) if selected else h.PANE,color if selected else (h.GOLD if h.hover==id else h.LINE))
		if selected:h.box(left+1,top+9,5,75,color)
		h.diamond(left+31,top+27,13,color if selected else h.LINE)
		h.txt(str(j+1),left+31,top+27,15,h.INK if selected else h.LIGHT,true,1)
		h.txt(B.ORDER_NAMES[j],left+58,top+27,22,color if selected else h.LIGHT,true)
		h.txt("已选" if selected else "",left+453,top+27,16,color,true,2)
		h.txt(B.ORDER_HINTS[j],left+26,top+64,17,h.PALE)
		h.register(id,left,top,484,93)
	var note:="军令生效时优先于各队战术。"
	if plans.draft[t]==0:note="自由交锋保留每支小队的战术。"
	if plans.draft[t]==3 and g.tally[t]<2:note="至少需要两名战士才能分出后备队。"
	h.txt(note,left,y+616,17,h.GOLD)
	h.btn("decree","改令再战    ›" if g.mode=="result" else "采用军令    ›",left,y+658,484,65,true,24)

func challenges(h,x:float,y:float)->void:
	var p=h.g.plans
	h.txt("先看原局，再改一道军令。可反复尝试，布阵保持不变。",x+274,y+48,18,h.PALE)
	for j in p.PROBLEMS.size():
		var q:Array=p.PROBLEMS[j]
		var col:Color=h.TEAM[q[1]]
		var won:bool=(p.seals&(1<<j))>0
		var id:="puzzle:"+str(j)
		var dx:float=x+39+384*j
		var dy:float=y+121-(5.*h.fade if h.hover==id else 0.)
		var island:int=S.MAP_IDS[q[0]]
		h.frame(dx,dy,366,473,h.PANE,h.GOLD if won or h.hover==id else h.LINE)
		h.draw_texture_rect(h.ISLES[island],Rect2(dx+14,dy+14,338,184),false)
		h.gradient(dx+14,dy+96,338,102,Color(h.INK,0.),h.INK,true)
		h.plate(dx+25,dy+28,103,36,h.INK)
		h.txt("执"+h.g.SIDES[q[1]],dx+76,dy+45,18,col,true,1)
		h.txt(S.MAPS[island],dx+38,dy+170,19,h.LIGHT,true)
		h.portrait(q[4],dx+246,dy+107,88)
		h.txt("%02d"%(j+1),dx+28,dy+242,20,h.GOLD,true)
		h.txt(q[2],dx+75,dy+242,27,h.LIGHT,true)
		if won:
			h.diamond(dx+302,dy+241,31,h.GOLD)
			h.txt("破局",dx+302,dy+240,18,h.INK,true,1)
		h.rule(dx+26,dy+282,313)
		h.paragraph(q[3],dx+29,dy+303,20,303,h.PALE)
		h.btn(id,"再看原局    ›" if won else "观看原局    ›",dx+26,dy+387,314,59,h.hover==id or (j==0 and not won and not h.hover.begins_with("puzzle:")),21)
		h.register(id,dx,dy,366,473)
	h.txt("战报按 G 推演  ·  仅执掌一方  ·  获胜自动点亮印记  ·  保留原沙盒进度",x+606,y+636,17,h.PALE,false,1)

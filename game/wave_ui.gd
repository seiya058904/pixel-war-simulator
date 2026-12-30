extends RefCounted
const B=preload("res://sim/battle.gd")
func home(h)->void:
	var w=h.g.wave
	var left:float=h.w-442.
	var top:float=h.h-271.-(4.*h.fade if h.hover=="wave:0" else 0.)
	h.frame(left,top,389,104,Color("103548"),h.LIGHT if h.hover=="wave:0" else h.TEAM[1])
	var p:=Vector2(left+56,top+54)
	for i in 3:
		h.draw_arc(p+Vector2(0.,i*7.),24.,3.3,6.12,18,h.TEAM[1].lightened(.14*i),4.,true)
	h.diamond(p.x,p.y-2,8,h.GOLD)
	h.txt("借潮翻盘",left+111,top+34,25,h.LIGHT,true)
	for j in w.CASES.size():h.diamond(left+253+j*23,top+34,8,h.TEAM[1] if w.badges&(1<<j) else h.LINE)
	h.txt("倒回战场，只借一次潮浪",left+111,top+72,18,h.PALE)
	h.txt("›",left+352,top+49,42,h.TEAM[1],true,1)
	h.register("wave:0",left,top,389,104)

func at(g,p:Vector2)->Vector2:
	return g.lens.unproject_position(g.fx.ground(p,.24))

func field(h)->void:
	var g=h.g
	var w=g.wave
	var center:Vector2=w.point
	var c:Color=h.GOLD if w.sign_==1 else h.TEAM[1]
	var phase:=fmod(h.timer*1.1,1.)
	if w.sign_==-1:phase=1.-phase
	if g.lens.zoom>10. and not g.lens.is_position_behind(g.fx.ground(center,.2)):
		var rim:=PackedVector2Array()
		var inner:=PackedVector2Array()
		for i in 65:
			var arm:=Vector2.from_angle(i*TAU/64.)*B.SURGE_RADIUS
			rim.append(at(g,center+arm))
			inner.append(at(g,center+arm*(.4+.5*phase)))
		h.draw_polyline(rim,Color(h.INK,.74),7.,true)
		h.draw_polyline(rim,c,3.,true)
		h.draw_polyline(inner,Color(c,.58*sin(PI*phase)),2.,true)
		for i in 8:
			var a:=Vector2.from_angle(i*PI*.25)
			var p:=center+a*(4.+phase)
			var t:Vector2=p-a*w.sign_*.53
			var d:=a.orthogonal()*.38
			var tri:=PackedVector2Array([at(g,t+d),at(g,p),at(g,t-d)])
			h.draw_polyline(tri,h.INK,7.,true)
			h.draw_polyline(tri,c,3.,true)
		var mid:=at(g,center)
		h.diamond(mid.x,mid.y,12,h.INK)
		h.diamond(mid.x,mid.y,8,c)
	var x:float=h.cx-447
	var y:float=h.h-174
	h.gradient(0,0,h.w,135,Color(h.INK,.86),Color(h.INK,.0),true)
	h.btn("origin","返回原局",32,26,143,49)
	h.btn("refocus","定位  R",h.w-165,26,132,49)
	h.frame(x,16,894,82,h.DARK,c)
	h.register("_",x,16,894,82)
	h.txt("借潮翻盘",x+27,56,27,h.GOLD,true)
	h.txt(g.SIDES[w.side]+" • "+(w.TITLES[w.lesson] if w.lesson>=0 else "自由推演"),x+199,41,19,h.TEAM[w.side],true)
	h.txt(w.CLUES[w.lesson] if w.lesson>=0 else "潮浪影响双方。轻兵容易被掀飞，重甲更能站稳。",x+199,72,17,h.PALE)
	h.txt("圈内",x+672,56,17,h.PALE)
	h.txt("朱 %d"%w.affected[0],x+731,56,20,h.TEAM[0],true)
	h.txt("青 %d"%w.affected[1],x+809,56,20,h.TEAM[1],true)
	h.frame(x,y,894,153,h.DARK)
	h.register("_",x,y,894,153)
	h.txt("拖动选时机    /    点战场定落点    /    Tab 换潮向",x+29,y+26,17,h.LIGHT,true)
	h.txt("正在定位…" if g.reel.target>=0 else "%.2f 秒   /   %.1f 秒"%[w.instant/30.,g.reel.outcome.time],x+864,y+26,17,h.GOLD,true,2)
	h.box(x+29,y+51,836,6,h.LINE)
	var total_tick:int=maxi(1,g.reel.outcome.tick)
	var progress:float=836.*w.instant/total_tick
	h.box(x+29,y+51,progress,6,c)
	for mark in g.reel.picks:h.diamond(x+29+836.*mark.tick/total_tick,y+54,6,h.TEAM[mark.team])
	h.diamond(x+29+progress,y+54,10,h.LIGHT)
	h.register("scrub",x+23,y+39,848,30)
	h.btn("nudge:-15","− 0.5 秒",x+26,y+81,109,51)
	h.btn("nudge:15","+ 0.5 秒",x+144,y+81,109,51)
	h.btn("repulse:1","向外推开",x+271,y+81,153,51,w.sign_==1,19,h.GOLD)
	h.btn("repulse:-1","向内聚拢",x+433,y+81,153,51,w.sign_==-1,19,h.TEAM[1])
	h.btn("cast","放潮    空格",x+604,y+81,261,51,true,21,c)

func footer(h,x:float,y:float)->void:
	var g=h.g
	var w=g.wave
	h.btn("home","主菜单",x+48,y+716,146,51)
	if w.lesson>=0:
		h.btn("wave:"+str((w.lesson+1)%w.CASES.size()),"下一场试试",x+205,y+716,185,51)
	else:h.btn("edit","调整阵容",x+205,y+716,185,51)
	if w.forked:
		h.btn("origin","看原战报",x+401,y+716,141,51)
		h.btn("replay","重看",x+552,y+716,109,51)
	else:h.btn("replay","重看原局",x+401,y+716,260,51)
	h.btn("aim","换个落点再试" if w.tries else "借潮翻盘   ›",x+672,y+716,248,51,true,21,h.TEAM[1])

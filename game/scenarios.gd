extends RefCounted

const Chapters=preload("res://game/chapters.gd")
const MAPS := ["枫潮庭", "雪灯渡", "烬月湾","雾篁峡","金沙汀","星帆港"]
const GROUND := ["两翼浅滩涨潮，中央金圈通行无阻。","中央双岩挡箭，长枪适合扼守两侧。","岩石错落，注意两侧远程火力。","四块巨岩夹着水路，两翼可走干地。","两道浅滩夹金色快道，中央进军加速。","斜河切开冰场，受击后滑得更远。"]
const PICT := [0,3,7,6,2,1,5,4,13,10,14,8,13,11,6,15,10,9,13,12,11,5,3,7]
const BOOKS := ["潮钟初响","群灵入阵","海国争锋"]
const PAGES := [[0,1,2,3,4,5,6,7],[8,9,10,11,16,17,18,19],[12,13,14,15,20,21,22,23]]
const FREE := [0,1,2,3,8,9,10,11,12,13,14,15]
const TRIALS := [4,5,6,7,16,17,18,19,20,21,22,23]
const ORDERS := ["就近迎战","守住初始位置，30 秒后出击","沿两翼前进，优先切入后排","放慢前排，结伴向前推进","向中路集中，争夺潮钟"]
const REGIMENTS := ["潮钟军","海客军"]
const STANCES := ["进军", "坚守", "侧袭","护阵","突破"]
const FORMS := ["单兵", "横列", "方阵", "锋矢"]
const NAMES := ["潮钟初响", "野猪过河", "百狐围鲸", "千面祭典", "雪线守军", "逆风踏浪", "焰雨之夜", "一锤定音"]+Chapters.NAMES
const NOTES := [
	"两支混编军争夺潮钟。试试把弓手调到侧翼。",
	"獠骑撞上鹭枪。移开长枪，看看谁能守住渡口。",
	"一百名狐弓手能挡住巨鲸与铃巫吗？",
	"两军各五百名将士，正面决战。适合高性能电脑。",
	"弓手据守雪渡。组建朱军，击溃守军。",
	"青军两翼的野猪即将冲锋。用有限军费截住它们。",
	"避开炮火，拉开两翼，留一队突击中路。",
	"巨鲸与铃巫一同压境。争取先敲响潮钟！"
]+Chapters.NOTES
const MAP_IDS := [0,1,2,0,1,0,2,1,4,3,5,2,0,4,3,5,3,4,2,5,3,0,4,5]
const BUDGETS := [0,0,0,0,1700,2250,3000,3200,0,0,0,0,0,0,0,0,1430,2100,2050,2370,3250,3650,3750,4900]
const CENTER_GAP := 2.5
const LIMIT := 1000

static func entry(t:int,k:int,p:Vector2,s:int=0) -> Dictionary:
	return {"team":t,"kind":k,"x":snappedf(p.x,.01),"z":snappedf(p.y,.01),"stance":s}

static func line(out:Array,t:int,k:int,x:float,count:int,space:=1.55,z:=0.0,s:=0) -> void:
	for i in count:
		out.append(entry(t,k,Vector2(x*(t*2-1),z+space*(i-(count-1)*.5)),s))

static func make(id:int) -> Array:
	var out: Array = []
	if id>=8 and id<NAMES.size():
		for data in Chapters.FIELDS[id-8]:
			line(out,data[0],data[1],data[2],data[3],data[4],data[5] if data.size()>5 else 0.,data[6] if data.size()>6 else 0)
		return out
	match id:
		0:
			for t in 2:
				line(out,t,0,7.7,9,1.49)
				line(out,t,1,9.25,8,1.49)
				line(out,t,2,12.65,8,1.76)
				line(out,t,4,14.4,2,6.)
				line(out,t,6 if t==0 else 5,16.5,3,4.)
				line(out,t,3,11.,2,18.,0.,2)
				line(out,t,7,11.,1)
		1:
			for i in 3:
				line(out,0,3,8.+i*2.4,9,2.1)
				line(out,1,1,9.+i*1.3,7,1.55,0.,1)
			line(out,1,2,13.8,9,1.75,0.,1)
		2:
			for i in 5:
				line(out,0,2,7.5+i*1.6,20,1.35)
			for i in 4:
				line(out,1,7,9.+i*2.6,10,2.75)
			line(out,1,4,19.8,8,3.)
		3:
			for t in 2:
				for i in 20:
					var k := int([0,0,1,1,0,1,3,3,0,1,2,2,2,2,4,5,2,4,6,5][i])
					line(out,t,k,3.2+i*1.07,25,1.105,(i%2)*.23)
		4:
			line(out,1,0,8.,6,1.55,0.,1)
			line(out,1,2,11.4,9,1.44,0.,1)
			line(out,1,4,13.5,1)
		5:
			for z in [-8.,8.]:
				line(out,1,3,9.,4,1.85,z,2)
			line(out,1,0,9.6,6,1.3)
			line(out,1,2,14.,4,1.6)
		6:
			line(out,1,1,8.8,8)
			line(out,1,5,14.1,6,2.7)
			line(out,1,6,11.6,4,3.5)
		7:
			line(out,1,7,9.,6,3.7)
			line(out,1,4,11.6,4,4.)
			line(out,1,2,14.,6,2.)
	return out

static func brush(form:int, team:int, base:Vector2, kind:int) -> Array[Vector2]:
	var space := 2.05 if kind in [7,14] else (1.78 if kind in [3,9] else 1.4)
	var points:Array[Vector2] = []
	match form:
		0: points.append(base)
		1:
			for i in 5:
				points.append(base+Vector2(0,(i-2)*space))
		2:
			for i in 9:
				points.append(base+Vector2((i%3-1)*space,(floori(i/3.)-1)*space))
		3:
			points.append(base)
			for i in range(1,4):
				for side in [-1,1]:
					points.append(base+Vector2(team*2-1,side)*space*i*.8)
	return points

extends RefCounted
## Stable numeric identifiers index the battle table, portrait sheet and saves.
const B=preload("res://sim/battle.gd")
const WIDTH=8
const SHEETS=[preload("res://assets/icons.png"),preload("res://assets/visitors.png")]
const LABELS=["潮钟八将","海客八将"]
const BIOS=["前排护卫","反骑长兵","游击弓手","突进骑兵","续航辅助","远程炮击","连锁控制","重装破阵","绕后斩杀","重盾援护","钩索控制","战鼓增援","扇形减速","近身引爆","抓取摔投","连弩齐射"]
const TALES=[
	"潮水退去，岸边的甲壳仍在并肩列阵。",
	"鹭群掠过芦苇时，长枪早已指向马蹄。",
	"月下的狐火留下三道残影，最后一道最亮。",
	"它从不听缰绳，只认前方最响的那面鼓。",
	"系在铃上的红绳，另一端牵着迷途的魂。",
	"烟火原用于送别渔船，后来才有了铁弹。",
	"雨云低垂时，鳐会把浅滩织成一张雷网。",
	"敲碎潮礁的锤声，曾为归港的船只引路。",
	"竹叶风过，两把镰已越过了敌阵。",
	"他背着一座家，守住身后每一个人。",
	"他钓上过一头鲸。更准确地说，是鲸钓上了他。",
	"跟着鼓点走，哪怕脚下是涨潮的海。",
	"鹤翎拂过海面，白霜在浪尖绽开。",
	"引线要留多长？他还在试。",
	"双掌一合，仰头看月亮的便换了个人。",
	"风筝牵着弩机，三支短箭快过一声哨响。"
]

static func page(id:int)->int:return id/WIDTH
static func next(id:int)->int:return (page(id)+1)%LABELS.size()
static func count(p:int)->int:return clampi(B.TYPES.size()-p*WIDTH,0,WIDTH)
static func unit(p:int,slot:int)->int:return p*WIDTH+mini(slot,count(p)-1)
static func row(id:int)->int:return id%WIDTH

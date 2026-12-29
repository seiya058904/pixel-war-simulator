extends SceneTree
## Serial timing of fixed simulation steps only. Timings exclude collection,
## IO and rendering. Reconstruct the same starting parties as game.preset.
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
var failures:=0

func trace(b:B)->int:
	var data:=[b.tick,b.winner,b.alive,b.kills,b.rings,b.launches,b.collisions,b.guards,b.damage,b._random.state]
	for u:B.Unit in b.units:
		data.append([u.hp,u.pos,u.vel,u.lift,u.action,u.stun,u.damage,u.dir,u.squad,u.shove,u.recover,u.target,u.attacks])
	return hash(data)

func bench(id:int,team_orders:Array,reps:int)->void:
	var b:=B.new()
	var results:=[]
	var samples:Array[int]=[]
	var early:Array[int]=[]
	var hottest:=0
	var worst:=0
	var min_first:=1000000
	var odd:=false
	var effects:={}
	for j in reps:
		var events:=0
		var points:=[]
		effects.clear()
		b.setup(S.make(id),S.MAP_IDS[id],7412+317*id,0,team_orders)
		while b.winner<0 and b.tick<4500:
			var start:=Time.get_ticks_usec()
			b.step()
			var elapsed:=Time.get_ticks_usec()-start
			if b.tick==1:min_first=mini(min_first,elapsed)
			samples.append(elapsed)
			if b.tick<=360:early.append(elapsed)
			if elapsed>worst:
				worst=elapsed
				hottest=b.tick
			for e in b.events:effects[e.type]=int(effects.get(e.type,0))+1
			events=hash([events,b.events])
			if b.tick%30==0 or b.winner>=0:points.append(trace(b))
		var fingerprint:=hash([events,points])
		if j==0:results=[b.tick,b.winner,b.alive.duplicate(),fingerprint]
		if results!=[b.tick,b.winner,b.alive,fingerprint] or b.winner<0:odd=true
	if odd:failures+=1
	print(id,",",team_orders[0],team_orders[1],",",reps,",",results[0],",",results[1],",",results[2][0],",",results[2][1],",",results[3],",",effects.get("repel",0),",",effects.get("crash",0),",",min_first,",",summary(early),",",summary(samples),",",hottest,",",int(odd))

func summary(times:Array[int])->String:
	var total:=0
	for d in times:total+=d
	times.sort()
	var n:=times.size()
	return "%.1f,%d,%d,%d,%d"%[float(total)/n,times[ceili(n*.50)-1],times[ceili(n*.95)-1],times[ceili(n*.99)-1],times[n-1]]

func _initialize():
	print("case,orders,reps,ticks,winner,red,blue,fingerprint,repel,crash,min_first_us,early_mean_us,early_p50,early_p95,early_p99,early_max,mean_us,p50,p95,p99,max,hottest_tick,diverged")
	var quick:="fast" in OS.get_cmdline_user_args()
	if not quick:
		for id in S.FREE:
			if id==3:continue
			bench(id,[0,0],2)
		for q in [[0,1,0],[8,0,3],[12,1,0]]:bench(q[0],[q[1],q[2]],2)
	bench(3,[0,0],1 if quick else 3)
	bench(3,[1,3],1 if quick else 3)
	if not quick:bench(3,[2,1],3)
	print("Diverged ",failures)
	quit(1 if failures else 0)

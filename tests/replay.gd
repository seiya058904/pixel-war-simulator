extends SceneTree
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const C=preload("res://game/chronicle.gd")
var failures:=0
var checks:=0
func fingerprint(b)->Array:
	var values:Array=[b.tick,b.winner,b.alive.duplicate(),b.kills.duplicate(),b.damage.duplicate(),b.healing.duplicate(),b.collisions.duplicate(),b.rings.duplicate(),b._random.state,b.phases.duplicate()]
	for u in b.units:values.append([u.pos,u.hp,u.action,u.lift,u.squad,u.dir,u.grip,u.shove,u.cooldown,u.damage,u.healing])
	for s in b.shots:values.append([s.pos,s.source.uid,s.vy,s.elapsed])
	return values
func _initialize():
	for id in [10,0,9,8,14,2,12,15,3]:
		var a:=B.new()
		var b:=B.new()
		var r=S.make(id)
		var c=C.new()
		var plans:Array=[id%4,(id+1)%4] if id!=3 else [0,0]
		for obj in [a,b]:obj.setup(r,S.MAP_IDS[id],7412+317*id,0,plans)
		var goals:Dictionary={}
		var begin:=Time.get_ticks_usec()
		while a.winner<0 and a.tick<4400:
			a.step()
			c.capture(a)
			if a.tick%73==12 or a.winner>=0:
				goals[a.tick]=fingerprint(a)
		var recorded:=Time.get_ticks_usec()-begin
		var seeks:Array=[]
		var keys=goals.keys()
		keys.reverse()
		for t in keys:
			var start=Time.get_ticks_usec()
			if not c.restore(b,t) and b.tick>t:b.setup(r,S.MAP_IDS[id],7412+317*id,0,plans)
			while b.tick<t and b.winner<0:b.step()
			seeks.append(Time.get_ticks_usec()-start)
			if fingerprint(b)!=goals[t]:
				print("FAIL seek ",id," ",t," actual tick ",b.tick)
				failures+=1
			checks+=1
		while b.winner<0 and b.tick<4400:b.step()
		if fingerprint(a)!=fingerprint(b) or a.winner<0:
			print("FAIL end ",id)
			failures+=1
		checks+=1
		seeks.sort()
		print("case=",id," units=",r.size()," total_steps=",a.tick," replay_checks=",keys.size()+1," anchors=",c.frames.size()," rows=",c.rows," max_write_us=",c.worst," median_seek_us=",seeks[seeks.size()/2]," worst_seek_us=",seeks[-1]," capture_us=",recorded)
	print("CHECKPOINTS ",checks," FAILURES ",failures)
	quit(failures)

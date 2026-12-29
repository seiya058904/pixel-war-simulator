extends SceneTree
## Unit probes and live, unassisted encounters. No rendering or audio needed.
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const Rows=preload("res://game/frame_rows.gd")
const C=preload("res://game/chronicle.gd")
var checks:=0
var faults:=0

func ok(test:bool,note:String):
	checks+=1
	if not test:
		print("FAIL ", note)
		faults+=1

func trio(count:int,depth:float,k:int)->Array:
	var r:=[]
	S.line(r,0,14,4.2,count,2.5)
	S.line(r,0,9,depth,count,2.5,0.,1)
	S.line(r,1,k,4.2,count,2.5)
	return r

func check_shields(count:int,depth:float,k:int)->void:
	var a:=B.new()
	var restored:=B.new()
	var c:=C.new()
	var r:=trio(count,depth,k)
	for s in [a,restored]:s.setup(r,0,73)
	var hits:=[]
	var throws:=[]
	var snapshots:={}
	for i in 180:
		a.step()
		c.capture(a)
		for e in a.events:
			match e.type:
				"repel":
					var guard:=a.units[e.actor]
					var target:=a.units[e.victim]
					ok(e.team==guard.team and guard.team!=target.team and guard.guard>0.0,"repel owner")
					ok(target.shove.dot(guard.dir)>0.0 and target.rise>0.0,"repel trajectory")
					hits.append(a.tick)
				"throw":throws.append(a.tick)
		if a.tick>=77:
			var snapshot:=[a.tick,a.events.duplicate(true),a._random.state]
			for u in a.units:snapshot.append(Rows.take_unit(u))
			snapshots[a.tick]=hash(snapshot)
	ok(c.restore(restored,77),"seek before contact")
	while restored.tick<180 and restored.winner<0:
		restored.step()
		if restored.tick>=77:
			var snapshot:=[restored.tick,restored.events.duplicate(true),restored._random.state]
			for u in restored.units:snapshot.append(Rows.take_unit(u))
			ok(snapshots[restored.tick]==hash(snapshot),"rollback %d"%restored.tick)
	print("count ",count," shield_depth ",depth," kind ",k," throws ",throws," repels ",hits)
	if count==3:
		ok(hits.size()>=3,"group")
	else:
		ok(hits==([90] if depth==8.0 else []),"single alignment")

func check_surge()->void:
	var b:=B.new()
	b.setup([S.entry(0,2,Vector2(-1,0)),S.entry(1,7,Vector2(1,0)),S.entry(1,0,Vector2(8,0))],0,33)
	for sign_ in [-1,1]:
		b.events.clear()
		for u in b.units:
			u.shove=Vector2.ZERO
			u.rise=0.0
		b.surge(Vector2.ZERO,sign_,1)
		ok(b.events.size()==1 and b.events[0].type=="surge" and b.events[0].value==sign_,"one wave")
		ok(b.units[0].shove.x*sign_<0 and b.units[1].shove.x*sign_>0,"two-sided")
		ok(absf(b.units[0].shove.x)>absf(b.units[1].shove.x),"mass")
		ok(b.units[2].shove==Vector2.ZERO and b.units[2].stun==0.0,"outside")
		for u in b.units:ok(u.hp==u.max_hp,"no damage")
	b.setup(trio(1,8.,0),0,73)
	while b.tick<59:b.step()
	ok(b.units[0].grip==2,"mid-lift")
	b.surge(Vector2.ZERO,1,0)
	ok(b.units[0].grip<0 and b.units[2].held_by<0 and b.units[2].action==0.,"grip interrupted")
	var copied:=B.Unit.new()
	Rows.copy_unit(b.units[0],copied)
	ok(Rows.take_unit(copied)==Rows.take_unit(b.units[0]),"all unit fields")
	b.setup(S.make(0),0,7412)
	while b.shots.is_empty() and b.tick<160:b.step()
	ok(not b.shots.is_empty(),"flight exists")
	var shot:=B.Shot.new()
	var actors:Array[B.Unit]=[]
	for u in b.units:
		var dup:=B.Unit.new()
		Rows.copy_unit(u,dup)
		actors.append(dup)
	Rows.copy_shot(b.shots[0],shot,actors)
	ok(shot.source!=b.shots[0].source and Rows.take_shot(shot)==Rows.take_shot(b.shots[0]),"projectile rebound reference")

func _initialize()->void:
	for d in B.TYPES:ok(B.Skill.values().has(d.ability),"known combat ability")
	check_shields(1,8.,0)
	check_shields(1,6.,0)
	check_shields(3,8.,1)
	check_surge()
	print("checks ",checks," failures ",faults)
	quit(faults)

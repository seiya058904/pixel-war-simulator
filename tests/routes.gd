extends SceneTree
const B=preload("res://sim/battle.gd")
const Voyage=preload("res://game/voyage.gd")
const V=preload("res://game/vault.gd")
var errors:=0
var total_turns:=0
var retry:=0
var paths:=[]
var store=V.new()
func _initialize():
	store.root="user://test_route_%s_"%OS.get_process_id()
	var first:=7412
	for j in 16:
		var v=Voyage.new()
		v.create(first+781*j)
		var path:=[]
		var attempts:=0
		while not v.done() and attempts<20:
			attempts+=1
			var results:=[]
			var best:=-1
			var selection:=-1
			for i in 3:
				var r=v.roster(i)
				var b=B.new()
				b.setup(r,v.map_index(),v.battle_seed())
				for a in b.units:
					for rock in b.rocks(b.map_id):
						if a.pos.distance_to(rock)<1.65+a.radius-.005:errors+=1
					for other in b.units:
						if a.uid!=other.uid and a.pos.distance_to(other.pos)<a.radius+other.radius-.005:errors+=1
				while b.winner<0 and b.tick<4500:b.step()
				var value:int=b.alive[0] if b.winner==0 else 0
				if value>best:
					best=value
					selection=i
				if b.winner<0:errors+=1
				results.append(value)
				total_turns+=1
			path.append([v.map_index(),v.offers.duplicate(),results,selection])
			v.signed=v.offers[selection]
			v.resolve(best>0)
			if best==0:retry+=1
			var record=v.state()
			if not store.store("voyage",record):errors+=1
			var next=Voyage.new()
			next.load_log(store.read("voyage"))
			if next.offers!=v.offers or next.foes!=v.foes or next.route!=v.route or next.picks!=v.picks or next.streak!=v.streak:errors+=1
			v=next
		if not v.done():errors+=1
		print(v.seed_id," losses=",v.losses," ",path)
	print("BATTLES ",total_turns," RETRIES ",retry," ERRORS ",errors)
	quit(errors)

extends SceneTree
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
const T=preload("res://game/chronicle.gd")
func _initialize()->void:
	for id in [8,10,9,12,0]:
		var b:=B.new()
		var tape:=T.new()
		var seed_id:int=7412+317*id
		b.setup(S.make(id),S.MAP_IDS[id],seed_id)
		while b.winner<0:
			b.step()
			tape.capture(b)
		print("original #",id," winner=",b.winner," alive=",b.alive," tick=",b.tick)
		var total:=0
		var won:=0
		for tick in [50,72,90,108,132,155]:
			for x in [-4,-2,0,2,4]:
				for direction in [1,-1]:
					if b.tick<=tick:continue
					var s:=B.new()
					s.setup(S.make(id),S.MAP_IDS[id],seed_id)
					s.tick=9999
					if not tape.restore(s,tick):quit(1);return
					while s.tick<tick:s.step()
					s.surge(Vector2(x,0),direction,1-b.winner)
					while s.winner<0:s.step()
					total+=1
					if s.winner!=b.winner:
						print("flip #",id," tick=",tick," x=",x," sign=",direction," alive=",s.alive," end=",s.tick)
						won+=1
		print("total #",id," reversed=",won,"/",total)
	quit()

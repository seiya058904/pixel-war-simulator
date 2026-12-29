extends Resource
## A practice formation can be authored in the Godot inspector or in the game.
const B=preload("res://sim/battle.gd")
const S=preload("res://game/scenarios.gd")
@export_range(0,15) var attacker:=14
@export_range(0,15) var support:=9
@export_range(0,15) var opponent:=1
@export_range(1,5) var ranks:=3
@export_range(6.,10.,.5) var depth:=8.
@export_range(1,999999) var pattern:=73

func roster()->Array:
	var r:=[]
	S.line(r,0,attacker,4.2,ranks,2.5)
	S.line(r,0,support,depth,ranks,2.5,0.,1)
	S.line(r,1,opponent,4.2,ranks,2.5)
	return r

func values()->Array:
	return [attacker,support,opponent]

func choose(slot:int,id:int)->void:
	if id<0 or id>=B.TYPES.size():return
	match slot:
		0:attacker=id
		1:support=id
		2:opponent=id

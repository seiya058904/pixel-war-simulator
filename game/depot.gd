extends Node
## Build inert island and figurine resources away from input/render work.
## Only publish on the main thread, and never dispose a builder before its worker has joined.
const Island=preload("res://lands/island.gd")
const Army=preload("res://roles/army.gd")
const Figure=preload("res://roles/figurine.gd")
const Shade=preload("res://roles/shade.gd")
const S=preload("res://game/scenarios.gd")
var job:=Thread.new()
var builder:=Island.new()
var next:=1
var baked:=0
var peak:=0
var ready_in:=0
var born:=Time.get_ticks_msec()
var _phase:=0
var _shape_cursor:=0
var _pending_shapes:Dictionary={}
var shapes_baked:=0

func _bake_shapes(keys:Array)->void:
	var tc:int=Army.type_count
	var built:Dictionary={}
	for key:int in keys:
		if key<tc:
			built[key]=Figure.new().make(key,true)
		elif key<tc*2:
			built[key]=Figure.new().make(key-tc,false)
		else:
			built[key]=Shade.new().make(key-tc*2)
	_pending_shapes=built

func _process(_dt:float)->void:
	if job.is_alive():return
	if job.is_started():
		job.wait_to_finish()
		var start:=Time.get_ticks_usec()
		if _phase==0:
			builder.publish()
			peak=maxi(peak,Time.get_ticks_usec()-start)
			baked+=1
		else:
			for key in _pending_shapes:
				if not Army.shapes.has(key):
					Army.shapes[key]=_pending_shapes[key]
					shapes_baked+=1
			_pending_shapes.clear()
			peak=maxi(peak,Time.get_ticks_usec()-start)
	if _phase==0:
		while next<S.MAPS.size() and Island.cached(next):next+=1
		if next<S.MAPS.size():
			if job.start(builder.bake.bind(next),Thread.PRIORITY_LOW)!=OK:
				set_process(false)
			next+=1
			return
		ready_in=Time.get_ticks_msec()-born
		if is_instance_valid(builder):
			builder.free()
			builder=null
		_phase=1
	var total:int=Army.type_count*3
	var batch:Array=[]
	while _shape_cursor<total and batch.size()<6:
		if not Army.shapes.has(_shape_cursor):
			batch.append(_shape_cursor)
		_shape_cursor+=1
	if batch.is_empty():
		set_process(false)
		return
	if job.start(_bake_shapes.bind(batch),Thread.PRIORITY_LOW)!=OK:
		set_process(false)

func _exit_tree()->void:
	if job.is_started():job.wait_to_finish()
	if is_instance_valid(builder):builder.free()
	_pending_shapes.clear()

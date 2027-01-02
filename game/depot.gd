extends Node
## Build inert island and figurine resources away from input/render work.
## Parallelizes independent island/figurine bakes across WorkerThreadPool,
## publishing strictly on the main thread after worker join.
const Island=preload("res://lands/island.gd")
const Army=preload("res://roles/army.gd")
const Figure=preload("res://roles/figurine.gd")
const Shade=preload("res://roles/shade.gd")
const S=preload("res://game/scenarios.gd")
var job:=Thread.new()
var baked:=0
var peak:=0
var ready_in:=0
var born:=Time.get_ticks_msec()
var _phase:=0
var _pending_islands:Array=[]
var _pending_shapes:Array=[]
var _shape_keys:PackedInt32Array=PackedInt32Array()
var shapes_baked:=0

func _bake_island_task(idx:int)->void:
	var item:Array=_pending_islands[idx]
	var builder:Island=item[1]
	builder.bake(int(item[0]))

func _bake_islands_job()->void:
	var count:=_pending_islands.size()
	if count<=1:
		for i in count:_bake_island_task(i)
		return
	var grp:=WorkerThreadPool.add_group_task(_bake_island_task,count,-1,false)
	WorkerThreadPool.wait_for_group_task_completion(grp)

func _bake_shape_task(idx:int)->void:
	var key:=_shape_keys[idx]
	var tc:int=Army.type_count
	if key<tc:
		_pending_shapes[idx]=Figure.new().make(key,true)
	elif key<tc*2:
		_pending_shapes[idx]=Figure.new().make(key-tc,false)
	else:
		_pending_shapes[idx]=Shade.new().make(key-tc*2)

func _bake_shapes_job()->void:
	var count:=_shape_keys.size()
	if count<=1:
		for i in count:_bake_shape_task(i)
		return
	var grp:=WorkerThreadPool.add_group_task(_bake_shape_task,count,-1,false)
	WorkerThreadPool.wait_for_group_task_completion(grp)

func _process(_dt:float)->void:
	if job.is_alive():return
	if job.is_started():
		job.wait_to_finish()
		var start:=Time.get_ticks_usec()
		if _phase==1:
			for item:Array in _pending_islands:
				var builder:Island=item[1]
				builder.publish()
				builder.free()
				baked+=1
			_pending_islands.clear()
			peak=maxi(peak,Time.get_ticks_usec()-start)
			ready_in=Time.get_ticks_msec()-born
		elif _phase==2:
			for i in _shape_keys.size():
				var key:=_shape_keys[i]
				if not Army.shapes.has(key) and _pending_shapes[i]!=null:
					Army.shapes[key]=_pending_shapes[i]
					shapes_baked+=1
			_pending_shapes.clear()
			_shape_keys.clear()
			peak=maxi(peak,Time.get_ticks_usec()-start)
			set_process(false)
			return
	if _phase==0:
		_pending_islands.clear()
		for map_id in range(1,S.MAPS.size()):
			if not Island.cached(map_id):
				_pending_islands.append([map_id,Island.new()])
		_phase=1
		if not _pending_islands.is_empty():
			if job.start(_bake_islands_job,Thread.PRIORITY_LOW)!=OK:
				for item:Array in _pending_islands:item[1].free()
				_pending_islands.clear()
				set_process(false)
			return
		ready_in=Time.get_ticks_msec()-born
	if _phase==1:
		_phase=2
		var total:int=Army.type_count*3
		var keys:Array[int]=[]
		for key in total:
			if not Army.shapes.has(key):
				keys.append(key)
		if keys.is_empty():
			set_process(false)
			return
		_shape_keys=PackedInt32Array(keys)
		_pending_shapes.resize(keys.size())
		if job.start(_bake_shapes_job,Thread.PRIORITY_LOW)!=OK:
			_pending_shapes.clear()
			_shape_keys.clear()
			set_process(false)

func _exit_tree()->void:
	if job.is_started():job.wait_to_finish()
	for item:Array in _pending_islands:
		if is_instance_valid(item[1]):item[1].free()
	_pending_islands.clear()
	_pending_shapes.clear()
	_shape_keys.clear()

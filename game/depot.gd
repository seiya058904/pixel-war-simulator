extends Node
## Build inert island resources away from input/render work. Only publish on the
## main thread, and never dispose a builder before its worker has joined.
const Island=preload("res://lands/island.gd")
const S=preload("res://game/scenarios.gd")
var job:=Thread.new()
var builder:=Island.new()
var next:=1
var baked:=0
var peak:=0
var ready_in:=0
var born:=Time.get_ticks_msec()

func _process(_dt:float)->void:
	if job.is_alive():return
	if job.is_started():
		job.wait_to_finish()
		var start:=Time.get_ticks_usec()
		builder.publish()
		peak=maxi(peak,Time.get_ticks_usec()-start)
		baked+=1
	while next<S.MAPS.size() and Island.cached(next):next+=1
	if next>=S.MAPS.size():
		ready_in=Time.get_ticks_msec()-born
		builder.free()
		set_process(false)
		return
	if job.start(builder.bake.bind(next),Thread.PRIORITY_LOW)!=OK:
		set_process(false)
	next+=1

func _exit_tree()->void:
	if job.is_started():job.wait_to_finish()
	if is_instance_valid(builder):builder.free()

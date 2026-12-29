extends SceneTree
## Render the actual level geometry for the map picker, at 512x288.
func _initialize()->void:shoot.call_deferred()
func shoot()->void:
	var camera:=Camera3D.new()
	camera.fov=45.
	camera.far=320.
	root.add_child(camera)
	camera.current=true
	root.msaa_3d=Viewport.MSAA_4X
	for i in 6:
		var isle:=preload("res://lands/island.gd").new()
		root.add_child(isle)
		isle.build(i)
		camera.global_position=Vector3(0,25,34)
		camera.look_at(Vector3(0,0,-1))
		isle.set_tide(.74)
		for j in 9:await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		var error:=image.save_png("res://assets/isle%d.png"%i)
		print(i," ",image.get_size()," ",error)
		if error:quit(1)
		root.remove_child(isle)
		isle.free()
	quit()

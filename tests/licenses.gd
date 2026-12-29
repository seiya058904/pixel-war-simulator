extends SceneTree
func _initialize()->void:
	var out:=FileAccess.open("res://docs/Godot-LICENSE.txt",FileAccess.WRITE)
	out.store_string(Engine.get_license_text())
	out.close()
	out=FileAccess.open("res://docs/Godot-THIRDPARTY.txt",FileAccess.WRITE)
	out.store_line("Third-party notices from the Godot engine build "+Engine.get_version_info().string)
	for component in Engine.get_copyright_info():
		out.store_line("\n"+str(component.name))
		for part in component.parts:
			out.store_line("Files: "+", ".join(part.files))
			for holder in part.copyright:out.store_line("Copyright "+str(holder))
			out.store_line("License: "+str(part.license))
	var texts:=Engine.get_license_info()
	for key in texts:
		out.store_string("\n\n"+key+"\n"+texts[key])
	out.close()
	print("Notices ",Engine.get_copyright_info().size(),", license texts ",texts.size())
	quit()
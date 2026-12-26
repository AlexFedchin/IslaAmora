extends Node3D
## Pictures of the models: -- --out=<folder> [--only=a,b]. Front (from +Z) left, from above right; the bar is 1 m.
func _ready() -> void:
	var out := ""
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(720, 400)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.55, 0.62, 0.7)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.5
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.6
	add_child(sun)
	var bar := MeshInstance3D.new()
	bar.mesh = BoxMesh.new()
	(bar.mesh as BoxMesh).size = Vector3(1, 0.02, 0.02)
	add_child(bar)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	var names := Array(Props.sizes().keys()) if only.is_empty() else Array(only)
	for n in names:
		if not ResourceLoader.exists("res://assets/m/%s.glb" % n):
			print("no ", n)
			continue
		var m := Props.make(n)
		add_child(m)
		var s: Vector3 = m.get_meta("size")
		var r := maxf(0.1, s.length() * 0.5)
		bar.position = Vector3(0, 0, s.z * 0.5 + 0.05 * r)
		var im := Image.create(720, 400, false, Image.FORMAT_RGB8)
		for k in 2:
			var dir := Vector3(0.25, 0.25, 1).normalized() if k == 0 else Vector3(0.6, 0.9, 0.7).normalized()
			cam.position = Vector3(0, s.y * 0.5, 0) + dir * r * 3.0
			cam.near = r * 0.05
			cam.far = r * 20
			cam.look_at(Vector3(0, s.y * 0.5, 0))
			for i in 4:
				await RenderingServer.frame_post_draw
			var g := get_viewport().get_texture().get_image()
			g.convert(Image.FORMAT_RGB8)
			g.resize(720, 400)
			im.blit_rect(g, Rect2i(180, 0, 360, 400), Vector2i(k * 360, 0))
		im.save_jpg(out.path_join(n + ".jpg"), 0.85)
		var parts := m.find_children("*", "MeshInstance3D", true, false).size()
		print("%s size %s parts %d anims %s" % [n, s.snapped(Vector3.ONE * 0.01), parts, m.find_children("*", "AnimationPlayer", true, false).map(func(p: AnimationPlayer) -> Array: return Array(p.get_animation_list()))])
		m.free()
	get_tree().quit()

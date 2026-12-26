extends Node3D
## Pictures of the women: python dev/hidden.py engine:res://dev/cast.tscn --out=<folder> [--who=a,b] [--clips=x,y] [--dress=day] [--faces=a,b] [--turns=0,150] [--near=1.0] [--aim=0.88] [--from=x,y,z]
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var out: String = a["out"]
	DirAccess.make_dir_recursive_absolute(out)
	var w := World.new()
	add_child(w)
	w.data = JSON.parse_string(FileAccess.get_file_as_string("res://data/island.json"))
	w.heights = FileAccess.get_file_as_bytes("res://data/island_h.bin").to_float32_array()
	w._sky()
	w._ground()
	w._sea()
	w.set_hour(float(a.get("hour", "17.4")))
	var cam := Camera3D.new()
	cam.fov = 30
	cam.near = 0.05
	cam.far = 3000
	add_child(cam)
	cam.make_current()
	var who := Array((a.get("who", "marisol,freya,scarlett,naomi,isadora,bianca") as String).split(","))
	var clips := Array((a.get("clips", "idle-subtle") as String).split(","))
	var faces := Array((a.get("faces", "") as String).split(",", false))
	var at := Vector3(6, w.height(6, 72), 72)
	for n in who:
		for d in (a.get("dress", "day,eve") as String).split(","):
			var p := Woman.make(n, d)
			add_child(p)
			p.close = true
			p.global_position = at
			p.rotation.y = PI + 0.25
			p._target_yaw = p.rotation.y
			for c in clips:
				for turn in (a.get("turns", "0") as String).split(","):
					p.rotation.y = PI + 0.25 + deg_to_rad(float(turn))
					p._target_yaw = p.rotation.y
					p.stand(c)
					p.face = "smile"
					cam.fov = 34 * float(a.get("near", "1"))
					cam.global_position = at + (Vector3(-0.8, 1.2, 3.6) if not a.has("from") else str_to_var("Vector3(%s)" % a["from"]) as Vector3)
					cam.look_at(at + Vector3(0, float(a.get("aim", "0.88")), 0))
					p.look_at_me = cam.global_position if turn == "0" else null
					await _snap(out + "/%s_%s_%s%s.jpg" % [n, d, c, "" if turn == "0" else "_" + turn], 75)
			if a.has("sea"):                  # portraits for the phone, the sea behind her
				p.rotation.y = 0.2
				p._target_yaw = 0.2
				var soft := CameraAttributesPractical.new()
				soft.dof_blur_far_enabled = true
				soft.dof_blur_far_distance = 2.0
				soft.dof_blur_far_transition = 3.0
				soft.dof_blur_amount = 0.09
				cam.attributes = soft
			for f in faces:
				p.face = f
				cam.fov = 24
				var e := p.eye_point()
				cam.global_position = e + (Vector3(-0.3, 0.0, -1.15) if a.has("sea") else Vector3(-0.25, 0.02, 1.15))
				cam.look_at(e - Vector3(0, 0.05, 0))
				p.look_at_me = cam.global_position
				p.talking = f == "talk"
				if f == "talk":
					Voice.fake = 9.0
				await _snap(out + "/%s_%s_f_%s.jpg" % [n, d, f], 60)
			p.queue_free()
	get_tree().quit()

func _snap(f: String, wait: int) -> void:
	for i in wait:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(f, 0.92)

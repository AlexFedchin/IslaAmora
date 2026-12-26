extends Node3D
## A face in close-up while it says a line, or reacting: python dev/hidden.py engine:res://dev/talk.tscn --out=<folder> [--who=a,b] [--every=0.1] [--count=12] [--mood=smile] [--react=glad,hurt] [--moods=a,b] [--sea=1: the sea behind her]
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
	w.set_hour(float(a.get("hour", "10")))
	var cam := Camera3D.new()
	cam.fov = 17
	cam.near = 0.05
	cam.far = 3000
	add_child(cam)
	cam.make_current()
	var at := Vector3(6, w.height(6, 72), 72)
	var side := -1.0 if a.has("sea") else 1.0
	for n in (a.get("who", "marisol,freya,scarlett,naomi,isadora,bianca") as String).split(","):
		var p := Woman.make(n, a.get("dress", "day"))
		add_child(p)
		p.close = true
		p.global_position = at
		p.rotation.y = PI + 0.25 if side > 0.0 else 0.25
		p._target_yaw = p.rotation.y
		p.face = a.get("mood", "smile")
		for i in 60:
			await get_tree().process_frame
		var e := p.eye_point()
		cam.global_position = e + Vector3(-0.3, 0.0, 1.35) * side
		cam.look_at(e + Vector3(0, -0.035, 0))
		p.look_at_me = cam.global_position
		p.set_process(false)
		p.features._next = 999.0
		if a.has("moods"):
			for m in (a["moods"] as String).split(","):
				p.face = m
				p.features._next_blink = 99.0
				for i in 60:
					p.animate(0.033)
				e = p.eye_point()
				cam.global_position = e + Vector3(-0.3, 0.0, 1.35) * side
				cam.look_at(e + Vector3(0, -0.035, 0))
				await _snap("%s/%s_%s.jpg" % [out, n, m])
		elif a.has("react"):
			for r in (a["react"] as String).split(","):
				p.react(r)
				p.features._next_blink = 99.0
				for i in 16:
					p.animate(0.033)
				await _snap("%s/%s_%s.jpg" % [out, n, r])
				for i in 90:
					p.animate(0.033)
		else:
			for k in Voice._lines:
				if (k as String).begins_with(n) and int(Voice._lines[k][1]) > 75:
					Voice._line = Voice._lines[k]
					break
			print(n, " ", Voice._lines.find_key(Voice._line))
			p.talking = true
			var step := float(a.get("every", "0.1"))
			Voice._since = 0.0
			for i in int(a.get("count", "12")):
				for j in 4:
					Voice.fake = 1.0
					p.features._next_blink = 9.0
					p.animate(step / 4.0)
					Voice._since = step * (i + (j + 1) / 4.0)
				Voice.set_process(false)
				await _snap("%s/%s_%02d.jpg" % [out, n, i])
		p.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func _snap(f: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(f, 0.92)

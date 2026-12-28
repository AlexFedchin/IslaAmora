extends Node3D
## Pictures of anything, from a list: python dev/hidden.py engine:res://dev/look.tscn --list=<file.json> --out=<folder> [--only=a,b]
## The list: {"name": {"cam": "x,y,z", "to": "x,y,z", "hour": 12, "fov": 60, "storm": 0, "people": [["freya", "pool_rim"], …]}}
##   y is above the ground, or absolute with "="; people stand where a mark of build.gd says.
##   "mark": "pool_rim" instead of cam and to: that mark from the side ("side": degrees from her front, "far": metres, "up": metres).
var w: World

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a["list"]))
	DirAccess.make_dir_recursive_absolute(a["out"])
	w = World.new()
	add_child(w)
	var cam := Camera3D.new()
	cam.far = 4000
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	await w.build()
	for n: String in list:
		if a.has("only") and n not in (a["only"] as String).split(","):
			continue
		var v: Dictionary = list[n]
		w.set_storm(v.get("storm", 0.0), true)
		if v.has("flags"):                       # what the story has done by then: "flags": ["red_found", …]
			for f in Game.s["flags"].keys().filter(func(k: String) -> bool: return k.begins_with("red_")):
				Game.s["flags"].erase(f)
			for f: String in v["flags"]:
				Game.s["flags"][f] = true
			w.nooks.refresh()
		w.set_hour(v.get("hour", 12.0))
		cam.fov = v.get("fov", 60.0)
		var all := []
		var people: Array = v.get("people", [])
		if v.has("mark"):
			var k: Dictionary = Build.marks[v["mark"]]
			if people.is_empty():
				people = [[v.get("who", "freya"), v["mark"]]]
			var t: Vector3 = k["at"] + Vector3(0, v.get("mid", 0.5), 0)
			cam.position = t + Basis(Vector3.UP, k["yaw"] + deg_to_rad(v.get("side", 70.0))) * Vector3(0, v.get("up", 0.35), -v.get("far", 2.4))
			cam.look_at(t)
		else:
			cam.position = at(v["cam"])
			cam.look_at(at(v["to"]))
		for q: Array in people:
			var k: Dictionary = Build.marks[q[1]]
			var p = Woman.make(q[0], q[2] if q.size() > 2 else k.get("wear", "day"))
			add_child(p)
			p.close = true
			p.jump_to(k["at"], k["yaw"], k["clip"])
			p.down = k.get("down", 0.0)
			p.face = "smile"
			all.append(p)
		for i in v.get("wait", 110):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a["out"], n], 0.92)
		print("[shot] ", n, "  %.1f ms" % (1000.0 / Engine.get_frames_per_second()))
		for p in all:
			p.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func at(s: String) -> Vector3:
	var p := s.split(",")
	var x := float(p[0])
	var z := float(p[2])
	return Vector3(x, float(p[1].substr(1)), z) if p[1].begins_with("=") else Vector3(x, maxf(0.0, w.height(x, z)) + float(p[1]), z)

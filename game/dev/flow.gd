extends Node3D
## Clips made by dev/motion next to those in the game, on her real body, as pictures at 30 a second:
## python dev/hidden.py engine:res://dev/flow.tscn --out=<folder> [--who=freya] [--dress=day] [--new=<clip>] [--from=front|side|back] [--secs=5]
## --set=<file.bin>: another file of clips. --speed=0 --alone=1: a clip on the spot, she by herself. --list=a,b: these clips, a folder each.
## --list=all --shots=4: only that many pictures of each clip, as <clip>_<n>.jpg; --eye=x,y,z: where the camera is (she faces +z), --mid=0.9: how high it looks.
## Left her own walk in the game, right the new one. Changes nothing in the game: assets/anim/flow.bin is only read here.
var a := {}

class Walker:
	var w: Woman
	var m: Motion
	var clip: String
	var bones := {}
	func _init(parent: Node, who: String, dress: String, at: Vector3, c: String, flow: bool) -> void:
		w = Woman.make(who, dress)
		parent.add_child(w)
		w.set_process(false)
		w.close = true
		w.global_position = at
		w.rotation.y = PI
		w._target_yaw = PI
		w.face = "soft"
		clip = c
		if flow and c != "":
			w.stand_clip = c             # lying and sitting: her feet aren't let down to the ground
		if not flow:
			return
		m = Motion.new()
		var rest: Dictionary = w._rest.duplicate()
		bones = w._bone
		m.setup("flow", rest, Woman.AIMS, w.motion.height)
		if clip == "":
			clip = m.kit["clips"].keys()[0]
		w.motion = m
	func step(dt: float, speed: float) -> void:
		w.global_position.z += speed * dt
		w.global_position.y = lerpf(w.global_position.y, w._floor(w.global_position), 0.35)
		w.speed = speed
		if m == null:
			w.animate(dt)
			return
		if speed > 0.0:
			m.go([clip], speed)
		else:
			m.idle(clip)
		w._gaze(dt)
		w._hands(dt)
		m.step(dt)
		w._plant(dt)
		for j: String in m.kit["joints"]:
			w.skel.set_bone_global_pose(bones[j], (m.x[j] as Transform3D) * w.skel.get_bone_global_rest(bones[j]))
		w.bust.step(dt, w.skel.global_transform * (m.x["chest"] as Transform3D), w.outfit)
		w._face(dt)

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var out: String = a["out"]
	DirAccess.make_dir_recursive_absolute(out)
	if a.has("set"):
		_other_set(a["set"])
	var w := World.new()
	add_child(w)
	w.data = JSON.parse_string(FileAccess.get_file_as_string("res://data/island.json"))
	w.heights = FileAccess.get_file_as_bytes("res://data/island_h.bin").to_float32_array()
	w._sky()
	w._ground()
	w._sea()
	w.set_hour(float(a.get("hour", "16.6")))
	var cam := Camera3D.new()
	cam.fov = 30
	cam.near = 0.05
	cam.far = 3000
	add_child(cam)
	cam.make_current()
	var who: String = a.get("who", "freya")
	var z := float(a.get("z", "66"))
	var two: Array[Walker] = []
	await get_tree().physics_frame
	for i in 2:
		var x := 6.0 + (0.62 if i == 0 else -0.62)
		if a.get("from", "front") == "side":
			x = 6.0
		elif a.get("from", "front") == "front":
			x = 6.0 + (-0.62 if i == 0 else 0.62)
		var at := Vector3(x, w.height(x, z), z + ((-0.95 if i == 0 else 0.95) if a.get("from", "front") == "side" else 0.0))
		two.append(Walker.new(self, who, a.get("dress", "day"), at, "" if i == 0 else a.get("new", ""), i == 1))
	var speed := float(a.get("speed", "0.95"))
	if a.has("list"):
		two[0].w.queue_free()
		two[1].w.queue_free()
		var shots := int(a.get("shots", "0"))
		var eye := Vector3(1.2, 1.3, 4.3)
		if a.has("eye"):
			var e: PackedStringArray = (a["eye"] as String).split(",")
			eye = Vector3(float(e[0]), float(e[1]), float(e[2]))
		var names: Array = Array((a["list"] as String).split(","))
		if names[0] == "all":
			names = Motion.load_set("flow")["clips"].keys()
		for c: String in names:
			var at := Vector3(6, w.height(6, z), z)
			var one := Walker.new(self, who, a.get("dress", "day"), at, c, true)
			if shots == 0:
				DirAccess.make_dir_recursive_absolute(out + "/" + c)
			one.m.idle(c)
			one.m.t = 0.0
			cam.global_position = at + eye
			cam.look_at(at + Vector3(0, float(a.get("mid", "0.92")), 0))
			var last := 0
			for f in int(one.m.length(c) * 30):
				one.step(1.0 / 30.0, 0.0)
				if shots > 0:
					if f < int((last + 0.5) * one.m.length(c) * 30 / shots):
						continue
					last += 1
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(out + ("/%s_%d.jpg" % [c, last] if shots > 0 else "/%s/%04d.jpg" % [c, f]), 0.9)
			one.w.queue_free()
		get_tree().quit()
		return
	var n := int(float(a.get("secs", "5")) * 30)
	for f in n + 40:
		for t in two:
			t.step(1.0 / 30.0, speed)
		var mid := (two[0].w.global_position + two[1].w.global_position) * 0.5
		var eye: Vector3 = {"front": Vector3(0.0, 1.25, 5.4), "side": Vector3(-5.6, 1.15, 0.0), "back": Vector3(0.0, 1.35, -5.4)}[a.get("from", "front")]
		cam.global_position = mid + eye
		cam.look_at(mid + Vector3(0, 0.90, 0))
		await get_tree().process_frame
		if f >= 40:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(out + "/%04d.jpg" % (f - 40), 0.93)
	get_tree().quit()

## Clips from outside the project, read the way Motion.load_set() reads its own.
func _other_set(file: String) -> void:
	DirAccess.copy_absolute(file, ProjectSettings.globalize_path("res://assets/anim/try%d.bin" % OS.get_process_id()))
	Motion._sets["flow"] = Motion.load_set("try%d" % OS.get_process_id())
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://assets/anim/try%d.bin" % OS.get_process_id()))

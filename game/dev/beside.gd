extends Node3D
## The same view in two versions, for the before/after page (python dev/beside.py <old commit> <folder> [view,view]).
## This file is copied into the old version, so it may only use what both have; the rest is asked for first.
## View: camera from, looking at (x,y,z; "=": y is absolute, otherwise above the ground), hour, field of view,
##   people: [who, dress, clip, face, at, yaw] or [who, "swim", mark of build.gd]
##   "say": [who, words, seconds in] / "react": [who, name]
const F := 9.0
const VIEWS := {
	"pool": {"cam": "2.3,=10.7,8.5", "to": "-6,=9.7,9.6", "hour": 14.0, "fov": 60, "marks": "party", "six": true},
	"beach": {"cam": "30.6,1.5,75.5", "to": "30.5,0.7,67", "hour": 13.5, "fov": 62, "marks": "towel", "six": true},
	"lagoon": {"cam": "-52,1.8,-66", "to": "-63,2,-84", "hour": 12.5, "fov": 60, "people": [["scarlett", "swim", "lagoon_sun"]]},
	"terrace": {"cam": "-16,=11.2,4.5", "to": "6,=8.6,16", "hour": 11.0, "fov": 72},
	"shore": {"cam": "20,1.7,74", "to": "-30,2,72", "hour": 12.0, "fov": 72},
	"villa": {"cam": "-18,2,46", "to": "0,=10,0", "hour": 10.0, "fov": 60},
	"stand": {"cam": "3.4,=10.35,13.2", "to": "3.4,=9.85,6", "hour": 17.0, "fov": 40, "row": true, "deck": true},
	"speak": {"people": [["bianca", "day", "idle-foldarms", "grin"]], "hour": 10.0, "fov": 17, "close": "bianca", "say": 1.0},
	"speak2": {"people": [["isadora", "eve", "idle-foldarms", "smile"]], "hour": 18.0, "fov": 17, "close": "isadora", "say": 1.6},
	"flutter": {"people": [["freya", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 17, "close": "freya", "react": "flutter"},
	"amused": {"people": [["marisol", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 17, "close": "marisol", "react": "amused"},
}
const IDS := ["marisol", "freya", "scarlett", "naomi", "isadora", "bianca"]
var w: World

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var out: String = a["out"]
	DirAccess.make_dir_recursive_absolute(out)
	w = World.new()
	add_child(w)
	var cam := Camera3D.new()
	cam.far = 4000
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	await w.build()
	for n in VIEWS:
		if a.has("only") and n not in (a["only"] as String).split(","):
			continue
		await _shoot(n, VIEWS[n], cam, out)
	get_tree().quit()

func _shoot(n: String, v: Dictionary, cam: Camera3D, out: String) -> void:
	seed(7)
	w.set_storm(0, true)
	w.set_hour(v["hour"])
	cam.fov = v["fov"]
	if v.has("cam"):
		cam.position = _at(v["cam"])
		cam.look_at(_at(v["to"]))
	var who := []
	var list: Array = v.get("people", [])
	if v.get("six", false):
		list = []
		for i in 6:
			list.append([IDS[i], "swim", v["marks"] + str(i)])
	if v.get("row", false):
		list = []
		for i in 6:
			list.append([IDS[i], "day", "idle-subtle", "smile", Vector3(1.0 + i * 0.95, F, 7.9), 180.0 + (2.5 - i) * -7.0])
	for q: Array in list:
		var pos := Vector3(6, w.height(6, 72), 72)
		var yaw := PI + 0.25
		var clip: String = q[2]
		if q[1] == "swim":
			if not Build.marks.has(q[2]) or q[2] in ["party0", "towel0"] and Build.marks[q[2]].get("wear", "") != "swim":      # that place didn't exist yet: nobody is there
				continue
			var k: Dictionary = Build.marks[q[2]]
			pos = k["at"]
			yaw = k["yaw"]
			clip = k["clip"]
		elif q.size() > 4:
			pos = q[4]
			yaw = deg_to_rad(q[5])
		var p = Woman.make(q[0], q[1])
		add_child(p)
		p.close = true
		p.jump_to(pos, yaw, clip)
		p.face = q[3] if q.size() > 3 else "smile"
		who.append(p)
	for i in 90:
		await get_tree().process_frame
	if v.has("close"):
		var p = who[0]
		var e: Vector3 = p.eye_point()
		cam.global_position = e + Vector3(-0.3, 0.0, 1.35)
		cam.look_at(e + Vector3(0, -0.035, 0))
	for p in who:
		p.look_at_me = cam.global_position
	for i in 100:
		await get_tree().process_frame
	if v.has("react") and who[0].has_method("react"):
		who[0].react(v["react"])
		await get_tree().create_timer(0.9).timeout
	if v.has("say"):
		var line := ""
		for l in FileAccess.get_file_as_string("res://data/story/%s.txt" % v["close"]).split("\n"):      # her first long recorded line
			var t := l.strip_edges()
			if t.begins_with(v["close"] + " (") and t.length() > 90 and ResourceLoader.exists(Voice.file(v["close"], t.substr(t.find("): ") + 3))):
				line = t.substr(t.find("): ") + 3)
				break
		print(n, ": ", line)
		who[0].talking = true
		Voice.say(v["close"], line)
		for i in 4:                       # some moments of it; the page takes one
			await get_tree().create_timer(float(v["say"]) if i == 0 else 0.35).timeout
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, n, i], 0.93)
		Voice.stop()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.93)
	print("[shot] ", n)
	for p in who:
		p.queue_free()
	await get_tree().process_frame

func _at(s: String) -> Vector3:
	var p := s.split(",")
	var x := float(p[0])
	var z := float(p[2])
	return Vector3(x, float(p[1].substr(1)), z) if p[1].begins_with("=") else Vector3(x, maxf(0.0, w.height(x, z)) + float(p[1]), z)

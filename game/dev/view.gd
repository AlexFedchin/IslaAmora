extends Node3D
## Pictures of places. python dev/hidden.py engine:res://dev/view.tscn --out=<folder> [--only=a,b] [--hours=7,12,21]: the same place at these hours
## View: from x,y,z looking at x,y,z, hour, storm. y is above the ground unless it starts with =.

const VIEWS := {
	"terrace": ["-16,=11.2,4.5", "6,=8.6,16", 9.5, 0],
	"pool_sunset": ["5,=10.7,7.4", "-12,=9.6,24", 18.6, 0],
	"villa_front": ["-18,2,46", "0,=10,0", 10.0, 0],
	"villa_night": ["-12,=11.5,19.5", "3,=11,0", 21.5, 0],
	"living": ["5.6,=10.7,0.9", "-4,=9.8,-7", 10.0, 0],
	"living_night": ["-5.5,=10.7,1.2", "4,=10,-7", 21.0, 0],
	"kitchen": ["7.8,=10.7,0.6", "13,=9.8,-8", 11.0, 0],
	"music": ["-7.8,=10.7,1.2", "-14,=9.8,-3", 17.5, 0],
	"library": ["-7.8,=10.7,-11", "-13,=9.9,-7", 14.0, 0],
	"bedroom": ["12.6,=14.5,-1.9", "4,=13.4,-8", 9.0, 0],
	"studio": ["2.4,=14.5,-1.6", "-5,=13.4,-7", 11.0, 0],
	"roof": ["-9,=14.5,-11", "-15,=13.6,2", 19.2, 0],
	"porch": ["-9,1.7,-24", "-1,=11,-12", 11.0, 0],
	"beach": ["20,1.7,74", "-30,2,72", 9.5, 0],
	"beach_sunset": ["6,1.7,72", "-40,1,120", 19.0, 0],
	"bar": ["-30,1.7,72", "-39,2.4,61", 13.0, 0],
	"bar_night": ["-33,1.9,69", "-39,2.4,61", 21.5, 0],
	"surf": ["53,1.7,72", "63,2.4,62", 12.0, 0],
	"dock": ["-77,=2.9,92", "-79,=2,125", 18.8, 0],
	"lab": ["-104,1.8,42", "-115,2.0,33", 10.0, 0],
	"lab_in": ["-111.5,2.1,34.6", "-117,1.4,31", 15.0, 0],
	"lagoon": ["-49,1.7,-64", "-63,4,-90", 12.5, 0],
	"lagoon_night": ["-49,1.7,-64", "-63,3,-90", 21.5, 0],
	"jungle": ["-30,1.7,-54", "-44,2.0,-66", 11.0, 0],
	"gazebo": ["48,1.7,-24", "58,2.4,-31", 17.5, 0],
	"lighthouse": ["104,1.7,-78", "121,8,-93", 16.5, 0],
	"light_night": ["100,1.7,-74", "121,12,-93", 22.0, 0],
	"beam": ["190,=6,-150", "120,=34,-92", 22.0, 0],
	"cliff": ["122,1.8,9", "150,0.5,24", 18.9, 0],
	"cove": ["-110,1.8,-108", "-120,0.5,-128", 15.0, 0],
	"storm": ["0,1.7,74", "-20,1,120", 16.0, 1],
	"bonfire": ["21,1.7,77", "13,0.8,70", 21.0, 0],
	"air": ["60,75,190", "0,2,0", 10.0, 0],
	"sunrise": ["0,1.7,76", "60,3,60", 6.7, 0],
}

func _ready() -> void:
	var out := ""
	var only := []
	var hours := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		if a.begins_with("--hours="):
			hours = Array(a.substr(8).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	add_child(w)
	var cam := Camera3D.new()
	cam.fov = 72
	cam.far = 4000
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	await w.build()
	print("built in ", Time.get_ticks_msec() - t0, " ms")
	var list := []
	for n in VIEWS:
		if only.size() and not only.has(n):
			continue
		if hours.is_empty():
			list.append([n, VIEWS[n]])
		for h: String in hours:
			list.append(["%s_%s" % [n, h], [VIEWS[n][0], VIEWS[n][1], float(h), VIEWS[n][3]]])
	for l: Array in list:
		var n: String = l[0]
		var v: Array = l[1]
		cam.position = _at(w, v[0])
		cam.look_at(_at(w, v[1]))
		w.set_storm(v[3], true)
		w.set_hour(v[2])
		for i in (70 if not "--settle" in OS.get_cmdline_user_args() else 400):
			await get_tree().process_frame
		for a in OS.get_cmdline_user_args():      # what costs what
			if a == "--off=lamps":
				w.propagate_call("set", ["shadow_enabled", false])
			if a == "--off=moon":
				w.moon.shadow_enabled = false
			if a == "--off=fog":
				w.env.volumetric_fog_enabled = false
			if a == "--off=probes":
				for q in w.villa.rooms:
					q[0].visible = false
		for i in 30:
			await get_tree().process_frame
		var f0 := Time.get_ticks_usec()
		for i in 20:
			await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - f0) / 20000.0
		print("%-14s %5.1f ms  draws %d  tris %dk" % [n, ms, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		get_viewport().get_texture().get_image().save_jpg(out + "/" + n + ".jpg", 0.9)
	get_tree().quit()

func _at(w: World, s: String) -> Vector3:
	var p := s.split(",")
	var x := float(p[0])
	var z := float(p[2])
	return Vector3(x, float(p[1].substr(1)), z) if p[1].begins_with("=") else Vector3(x, maxf(0.0, w.height(x, z)) + float(p[1]), z)

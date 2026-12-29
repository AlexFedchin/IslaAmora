extends Node
## Options, kept in user://settings.json.

signal changed

var v := {
	"quality": 2,            # 0 low, 1 medium, 2 high, 3 ultra
	"fullscreen": true,
	"scale": 1.0,            # 3D resolution
	"vsync": true,
	"master": 1.0, "music": 0.62, "sfx": 0.85, "voice": 1.0, "ambience": 0.8,
	"mouse": 1.0, "invert": false, "fov": 78.0,
	"text_speed": 1.0, "auto": false, "subtitle_size": 1.0, "bob": true, "dev": false, "timed": true, "rumble": true, "hints": true, "log": true,
}
const PATH := "user://settings.json"
var testing := false         # tests never change the window or the options file

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots") or a.begins_with("--selftest") or a.begins_with("--out") or a.begins_with("--play"):
			testing = true
	if FileAccess.file_exists(PATH) and not testing:
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			for k in d:
				if v.has(k):
					v[k] = d[k]
	apply.call_deferred()

func put(k: String, value: Variant) -> void:
	v[k] = value
	apply()
	save()

func save() -> void:
	if testing:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(v, "\t"))

func apply() -> void:
	for b in {"Master": "master", "Music": "music", "Sfx": "sfx", "Voice": "voice", "Ambience": "ambience", "Ui": "sfx"}:
		var i := AudioServer.get_bus_index(b)
		var k: String = {"Master": "master", "Music": "music", "Sfx": "sfx", "Voice": "voice", "Ambience": "ambience", "Ui": "sfx"}[b]
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, float(v[k]))))
			AudioServer.set_bus_mute(i, float(v[k]) < 0.01)
	if not testing:
		var full: bool = v["fullscreen"]
		var now := DisplayServer.window_get_mode()
		if full != (now == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_MAXIMIZED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v["vsync"] else DisplayServer.VSYNC_DISABLED)
	var q := int(v["quality"])
	var vp := get_viewport()
	vp.scaling_3d_scale = float(v["scale"])
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if float(v["scale"]) < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.use_taa = q >= 1 and float(v["scale"]) >= 0.99
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096, 8192][q], true)
	vp.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][q]
	vp.mesh_lod_threshold = [3.0, 2.0, 1.2, 0.8][q]
	var w: World = World.me
	if w and is_instance_valid(w) and w.env:
		w.env.volumetric_fog_enabled = q >= 1
		w.env.ssao_enabled = q >= 1
		w.env.ssil_enabled = q >= 3
		w.env.sdfgi_enabled = q >= 3
		w.env.sdfgi_use_occlusion = true
		w.env.sdfgi_max_distance = 120.0
		w.env.ssr_enabled = q >= 3
	changed.emit()

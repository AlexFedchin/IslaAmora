extends Node
## A diary of every play (autoload "PlayLog"): what happened, what was chosen and how long it took, where you went, where you got stuck,
## which keys did nothing, errors, and a small picture now and then. It stays on this computer: logs/plays/<start>/log.jsonl and pics/.
## Read it with dev/plays.py. Reports.note() is the way in; Settings > Testing > Play log turns it off. Tests don't write one
## unless they ask for it with --diary=<folder>.

const KEEP := 25                 # plays that stay; older ones are deleted
const EVERY := 12.0              # seconds between pictures
const WIDE := 640

var dir := ""                    # this play's folder, "" as long as there is nothing to write
var _file: FileAccess
var _root := ""
var _t := 0.0
var _pic := EVERY
var _pics := 0
var _busy := false               # a picture is on its way
var _walk := 0.0                 # where you are, every few seconds
var _from := Vector3.ZERO        # stuck?
var _push := 0.0
var _quiet := 0.0                # no "stuck" twice in a row
var _was := {}
var _calm := 0.0                 # since the last change of mode: loading isn't a stutter
var _mutex := Mutex.new()
var _errors: Array[Dictionary] = []
var _seen := {}
var _spy: Spy

class Spy extends Logger:        # errors and warnings of the engine, from any thread
	var to: Node
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _bt: Array[ScriptBacktrace]) -> void:
		to._mutex.lock()
		if to._errors.size() < 50:
			to._errors.append({"text": rationale if rationale != "" else code, "at": "%s:%d %s" % [file, line, function], "type": ["error", "warning", "script", "shader"][clampi(type, 0, 3)]})
		to._mutex.unlock()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--diary="):
			_root = a.substr(8)
	if _root == "":
		var tool := false
		for a in OS.get_cmdline_args():      # a scene of dev/ instead of the game
			tool = tool or a.ends_with(".tscn") or a == "--script"
		if Settings.testing or tool or DisplayServer.get_name() == "headless":
			set_process(false)
			set_process_input(false)
			return
		_root = Reports.dir.path_join("plays")
	_spy = Spy.new()
	_spy.to = self
	OS.add_logger(_spy)

func _exit_tree() -> void:
	if _spy:
		OS.remove_logger(_spy)

func on() -> bool:
	return is_processing() and bool(Settings.v["log"])

func _begin() -> bool:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	if DirAccess.make_dir_recursive_absolute(_root.path_join(stamp).path_join("pics")) != OK:      # the game stands where nothing may be written
		_root = OS.get_user_data_dir().path_join("logs/plays")
		if DirAccess.make_dir_recursive_absolute(_root.path_join(stamp).path_join("pics")) != OK:
			set_process(false)
			return false
	dir = _root.path_join(stamp)
	_file = FileAccess.open(dir.path_join("log.jsonl"), FileAccess.WRITE)
	if _file == null:
		dir = ""
		set_process(false)
		return false
	_tidy()
	write("start", {"date": Time.get_datetime_string_from_system(false, true), "version": ProjectSettings.get_setting("application/config/version"), "commit": _commit(), "gpu": RenderingServer.get_video_adapter_name(),
		"window": str(get_window().size), "settings": Settings.v, "pad": Input.get_connected_joypads().size()})
	return true

func _commit() -> String:
	var git := ProjectSettings.globalize_path("res://").path_join("../.git").simplify_path()
	var head := FileAccess.get_file_as_string(git.path_join("HEAD")).strip_edges() if FileAccess.file_exists(git.path_join("HEAD")) else ""
	if head.begins_with("ref: "):
		var f := git.path_join(head.substr(5))
		head = FileAccess.get_file_as_string(f).strip_edges() if FileAccess.file_exists(f) else ""
	return head.left(7)

func _tidy() -> void:
	var all := Array(DirAccess.get_directories_at(_root)).filter(func(n: String) -> bool: return n.length() == 19 and n[4] == "-" and n[10] == "_")
	all.sort()
	for n: String in all.slice(0, maxi(0, all.size() - KEEP)):
		var d := _root.path_join(n)
		for f in DirAccess.get_files_at(d.path_join("pics")):
			DirAccess.remove_absolute(d.path_join("pics").path_join(f))
		for f in ["log.jsonl"]:
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d.path_join("pics"))
		DirAccess.remove_absolute(d)

## One line. Called by Reports.note().
func write(what: String, data := {}) -> void:
	if not on() or (dir == "" and not _begin()):
		return
	var d := {"t": snappedf(Time.get_ticks_msec() * 0.001, 0.01), "day": Game.s.get("day", 0), "hour": snappedf(float(Game.s.get("hour", 0.0)), 0.01), "what": what}
	d.merge(data)
	_file.store_line(JSON.stringify(d))
	_file.flush()                             # the game is ended with a kill: nothing may wait in memory
	if what in ["scene", "stuck", "report", "heart", "hint"]:
		_pic = minf(_pic, 1.2)

func _place(p: Vector3) -> String:
	var best := ""
	var far := 26.0
	for n: String in MenuPhone.PLACES:
		var q := Game.world.spot(n)
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < far:
			far = d
			best = n
	return best

func _at(p: Vector3) -> Array:
	return [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)]

func _process(dt: float) -> void:
	if not on():
		return
	_mutex.lock()
	var errors := _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	for e: Dictionary in errors:
		var k := str(e["at"]) + str(e["text"])
		_seen[k] = int(_seen.get(k, 0)) + 1
		if _seen[k] <= 3:
			write("error", e)
	if Game.mode == "load" or Game.world == null or Game.player == null:
		return
	if _changed("mode", Game.mode):
		_calm = 0.0
	_calm += dt
	if dt > 0.12 and _calm > 3.0:
		write("stutter", {"ms": int(dt * 1000.0), "at": _at(Game.player.global_position), "mode": Game.mode})
	_pic -= dt
	if _pic <= 0.0 and Game.mode != "title":
		_pic = EVERY
		picture()
	if Game.mode == "title":
		return
	for q in [["goal", Game.goal()], ["invited", Game.invited()], ["charm", Game.s["charm"].duplicate()], ["bag", Game.s["bag"].duplicate()], ["quests", Game.s["quests"].duplicate()], ["letters", Game.s["letters"].size()]]:
		var first := not _was.has(q[0])
		if _changed(q[0], q[1]) and not (first and not q[1]):
			write(q[0], {"now": q[1]})
	if _changed("day", Game.s["day"]):
		write("day begins", {"aff": Game.s["aff"].duplicate(), "hearts": Game.s["hearts"].duplicate(), "charm": Game.s["charm"].duplicate()})
	if Game.mode != "play":
		_push = 0.0
		return
	var p := Game.player.global_position
	_walk -= dt
	if _walk <= 0.0:
		_walk = 4.0
		write("at", {"at": _at(p), "yaw": int(rad_to_deg(Game.player.yaw)), "place": _place(p), "fps": Engine.get_frames_per_second(), "aims": str(Game.player.target.get("text", ""))})
	# pushing forward and getting nowhere
	_quiet -= dt
	var going := Input.get_vector("left", "right", "forward", "back").length() > 0.5 and Game.player.free and not Game.player.riding
	if not going or p.distance_to(_from) > 0.5:
		_push = 0.0
		_from = p
	else:
		_push += dt
		if _push > 1.6 and _quiet <= 0.0:
			_quiet = 8.0
			_push = 0.0
			var by := ""
			for i in Game.player.get_slide_collision_count():
				var c := Game.player.get_slide_collision(i)
				if c.get_normal().y < 0.6 and c.get_collider() is Node:
					by = str((c.get_collider() as Node).get_path())
			write("stuck", {"at": _at(p), "yaw": int(rad_to_deg(Game.player.yaw)), "place": _place(p), "by": by})

func _changed(k: String, to: Variant) -> bool:
	if _was.has(k) and _was[k] == to:
		return false
	_was[k] = to
	return true

## Keys that did nothing tell what somebody expected.
const USED := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SHIFT, KEY_SPACE, KEY_TAB, KEY_ESCAPE, KEY_P, KEY_F8, KEY_F3, KEY_ALT, KEY_CTRL, KEY_META, KEY_PRINT]
func _input(e: InputEvent) -> void:
	if not on() or Game.mode != "play" or Reports.open or not (e is InputEventKey and e.pressed) or e.echo:
		return
	var k := (e as InputEventKey).physical_keycode
	if k == KEY_E:
		if Game.player.target.is_empty() and not Game.player.riding:
			write("E for nothing", {"at": _at(Game.player.global_position), "near": _near()})
	elif k not in USED:
		write("key", {"key": OS.get_keycode_string(k)})

## What E may have been meant for: the nearest thing and how far off it was.
func _near() -> String:
	var eye := Game.player.eye()
	var fwd := -Game.player.cam.global_basis.z
	var best := ""
	var far := 6.0
	for id: String in Game.women:
		var w: Woman = Game.women[id]
		var d := w.head_point().distance_to(eye)
		if w.visible and d < far:
			far = d
			best = "%s, %.1f m, %d degrees aside" % [id, d, int(rad_to_deg(fwd.angle_to(w.head_point() - eye)))]
	for u: Dictionary in Build.uses:
		var d := (u["at"] as Vector3).distance_to(eye)
		if d < far:
			far = d
			best = "%s, %.1f m, %d degrees aside" % [u["text"], d, int(rad_to_deg(fwd.angle_to((u["at"] as Vector3) - eye)))]
	return best

## The last frame, small. It is fetched and written without holding up the game.
func picture() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or _busy or dir == "":
		return
	var rid := RenderingServer.texture_get_rd_texture(get_viewport().get_texture().get_rid())
	if not rid.is_valid():
		return
	var f := rd.texture_get_format(rid)
	var kind: int = {RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM: Image.FORMAT_RGBA8, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT: Image.FORMAT_RGBAH}.get(f.format, -1)
	if kind < 0:
		return
	_busy = true
	var name_ := "%04d.jpg" % _pics
	_pics += 1
	var to := dir.path_join("pics").path_join(name_)
	var w := f.width
	var h := f.height
	var ok := rd.texture_get_data_async(rid, 0, func(data: PackedByteArray) -> void:
		WorkerThreadPool.add_task(func() -> void:
			var im := Image.create_from_data(w, h, false, kind, data)
			if kind == Image.FORMAT_RGBAH:
				im.convert(Image.FORMAT_RGBA8)
				im.linear_to_srgb()
			im.convert(Image.FORMAT_RGB8)
			im.resize(WIDE, maxi(1, WIDE * h / w), Image.INTERPOLATE_BILINEAR)
			im.save_jpg(to, 0.72)
			set.call_deferred("_busy", false)))
	if ok != OK:
		_busy = false
		return
	write("picture", {"file": name_})

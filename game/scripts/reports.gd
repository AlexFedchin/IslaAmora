extends Node
## F8 anywhere: "What is wrong?" Saves what you write with a picture and the state of the game, to logs/reports/<time>/
## (autoload "Reports"; python dev/logs.py lists them). It also remembers the last things that happened: scenes, lines, who does what.

const KEEP := 160                # things it remembers
const TAIL := 60                 # lines of Godot's own log that go along
var open := false                # the form is on the screen: nothing else listens to keys
var dir := ""
var _recent: Array[Dictionary] = []
var _known := {}                 # what was last noted of each thing
var _worst := 0.0                # the longest frame of the last seconds, ms
var _left := 0.0
var _ui: CanvasLayer
var _text: TextEdit
var _shot: Image
var _state := {}
var _was_mode := ""
var _was_paused := false
var _was_mouse := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dir = ProjectSettings.globalize_path("res://").path_join("../logs").simplify_path() if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("logs")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--logs="):
			dir = a.substr(7)

## Remember that something happened.
func note(what: String, data := {}) -> void:
	var d := {"t": snappedf(Time.get_ticks_msec() * 0.001, 0.01), "hour": clock(), "what": what}
	d.merge(data)
	PlayLog.write(what, data)
	_recent.append(d)
	if _recent.size() > KEEP:
		_recent.pop_front()

func clock() -> String:
	var h := fposmod(float(Game.s.get("hour", 0.0)), 24.0)
	return "day %d %02d:%02d" % [int(Game.s.get("day", 0)), int(h), int(fposmod(h, 1.0) * 60.0)]

func _changed(key: String, to: Variant) -> bool:
	if _known.get(key) == to:
		return false
	_known[key] = to
	return true

func _process(dt: float) -> void:
	_worst = maxf(_worst * exp(-dt * 0.3), dt * 1000.0)
	_left -= dt
	if _left > 0.0 or open:
		return
	_left = 0.2
	if _changed("mode", Game.mode):
		note("mode", {"to": Game.mode})
	if Game.story and _changed("scene", Game.story.trace.size()) and Game.story.trace.size():
		note("scene", {"id": Game.story.trace[-1]})
	if Game.ui and Game.ui.talk and Game.ui.talk.visible and Game.ui.text_l.text != "" and _changed("line", Game.ui.text_l.text):
		note("line", {"who": Game.ui.name_l.text, "text": Game.ui.text_l.text})
	for id: String in Game.women:
		var w: Woman = Game.women[id]
		if w.visible and w.motion and _changed(id, [w.motion.clip, w.motion.acting(), w.outfit, w.swimming]):
			note(id, {"clip": w.motion.clip, "act": w.motion.acting(), "wears": w.outfit, "swims": w.swimming, "at": _at(w.global_position)})

func _at(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]

func _text_at(p: Vector3) -> String:
	return "%.2f,=%.2f,%.2f" % [p.x, p.y, p.z]

func state() -> Dictionary:
	var d := {"mode": Game.mode, "clock": clock(), "fps": Engine.get_frames_per_second(), "worst_ms": int(_worst), "paused": get_tree().paused}
	if Game.story and Game.story.playing and Game.story.trace.size():
		d["scene"] = Game.story.trace[-1]
	if Game.world:
		d["storm"] = snappedf(Game.world.storm, 0.01)
	if is_instance_valid(Game.player):
		d["you"] = {"at": _at(Game.player.global_position), "yaw": int(rad_to_deg(Game.player.yaw)), "riding": Game.player.riding}
	var cam := get_viewport().get_camera_3d()
	if cam == null or Game.mode in ["title", "load"]:
		return d
	d["view"] = {"cam": _text_at(cam.global_position), "to": _text_at(cam.global_position - cam.global_basis.z * 3.0), "fov": snappedf(cam.fov, 0.1), "hour": snappedf(fposmod(float(Game.s["hour"]), 24.0), 0.01)}      # as dev/look.gd wants it
	d["looking_at"] = _ahead(cam)
	var all := {}
	for id: String in Game.women:
		var w: Woman = Game.women[id]
		if not w.visible:
			continue
		all[id] = {"mark": Game._mark.get(id, ""), "at": _at(w.global_position), "yaw": int(rad_to_deg(w.rotation.y)), "away": snappedf(w.global_position.distance_to(cam.global_position), 0.1), "seen": cam.is_position_in_frustum(w.global_position + Vector3(0, 0.9, 0)),
			"stand": w.stand_clip, "clip": w.motion.clip, "second": snappedf(fposmod(w.motion.t, maxf(0.01, w.motion.length(w.motion.clip))), 0.01), "act": w.motion.acting(), "speed": snappedf(w.speed, 0.01), "wears": w.outfit, "wet": snappedf(w.wet, 0.01), "face": w.face, "talking": w.talking, "swims": w.swimming}
	d["women"] = all
	return d

## What is in the middle of the picture: a woman, or the thing a ray hits.
func _ahead(cam: Camera3D) -> Dictionary:
	var from := cam.global_position
	var way := -cam.global_basis.z
	var d := {}
	for id: String in Game.women:
		var w: Woman = Game.women[id]
		if w.visible:
			for up: float in [0.3, 0.9, 1.5]:
				var to := w.global_position + Vector3(0, up, 0) - from
				if to.length() < 40.0 and way.angle_to(to) < atan2(0.35, to.length()):
					d["who"] = id
	var q := PhysicsRayQueryParameters3D.create(from + way * 0.3, from + way * 80.0)
	if Game.player is CollisionObject3D:
		q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var names: Array[String] = []
		var n: Node = hit["collider"]
		while n and n != Game.world and names.size() < 4:
			names.append(str(n.name))
			n = n.get_parent()
		d.merge({"thing": " < ".join(names), "at": _at(hit["position"])})
	return d

# ------------------------------------------------------------ the form
func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	var k := (e as InputEventKey).physical_keycode
	if k == KEY_F8 and not open and not e.echo:
		get_viewport().set_input_as_handled()
		show_form()
	elif open and k == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
	elif open and k in [KEY_ENTER, KEY_KP_ENTER] and not (e as InputEventKey).shift_pressed:
		get_viewport().set_input_as_handled()
		save()

func show_form() -> void:
	open = true
	_state = state()                                    # as it is now, before the pause
	_was_mode = Game.mode
	if _was_mode not in ["title", "load"]:              # story, clock and minigames stand still in a menu
		Game.mode = "menu"
	_was_paused = get_tree().paused
	_was_mouse = Input.mouse_mode
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_shot = get_viewport().get_texture().get_image()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui = CanvasLayer.new()
	_ui.layer = 120
	add_child(_ui)
	var dim: ColorRect = Kit.full(ColorRect.new())
	dim.color = Color(0.03, 0.01, 0.03, 0.62)
	_ui.add_child(dim)
	var mid: CenterContainer = Kit.full(CenterContainer.new())
	dim.add_child(mid)
	var card := Kit.panel(Color(0.10, 0.055, 0.11, 0.96), 22, 34)
	mid.add_child(card)
	var v := Kit.vbox(16)
	card.add_child(v)
	v.add_child(Kit.label("What is wrong?", 44, Kit.GOLD, "title"))
	_text = TextEdit.new()
	_text.custom_minimum_size = Vector2(820, 200)
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.placeholder_text = "Describe it in your own words. A picture of this moment and the state of the game are saved with it."
	_text.add_theme_font_override("font", Kit.font())
	_text.add_theme_font_size_override("font_size", 25)
	_text.add_theme_color_override("font_color", Kit.CREAM)
	_text.add_theme_color_override("font_placeholder_color", Color(Kit.CREAM, 0.42))
	_text.add_theme_color_override("caret_color", Kit.GOLD)
	for s in ["normal", "focus"]:
		_text.add_theme_stylebox_override(s, Kit.box(Color(0.04, 0.02, 0.05, 0.85), 14, Color(Kit.GOLD, 0.35), 16))
	v.add_child(_text)
	var h := Kit.hbox(14)
	v.add_child(h)
	h.add_child(Kit.button("Save  (Enter)", 25, save))
	h.add_child(Kit.button("Cancel  (Esc)", 25, close))
	var hint := Kit.label("Shift + Enter: a new line", 20, Kit.DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hint)
	_text.grab_focus.call_deferred()

func close() -> void:
	if _ui == null:
		return
	_ui.queue_free()
	_ui = null
	_shot = null
	get_tree().paused = _was_paused
	Input.mouse_mode = _was_mouse
	Game.mode = _was_mode
	await get_tree().process_frame               # the key that closed it isn't meant for the game
	open = false

func save() -> void:
	if _ui == null:
		return
	var said := _text.text.strip_edges()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var to := dir.path_join("reports").path_join(stamp)
	if DirAccess.make_dir_recursive_absolute(to) != OK:           # the game stands where nothing may be written
		dir = OS.get_user_data_dir().path_join("logs")
		to = dir.path_join("reports").path_join(stamp)
		DirAccess.make_dir_recursive_absolute(to)
	if _shot:
		_shot.save_jpg(to.path_join("screenshot.jpg"), 0.92)
	var d := {"text": said, "state": _state, "recent": _recent, "save": Game.s, "settings": Settings.v, "window": str(get_viewport().get_visible_rect().size), "gpu": RenderingServer.get_video_adapter_name(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "vram_mb": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), "godot_log": _godot_log()}
	var f := FileAccess.open(to.path_join("report.json"), FileAccess.WRITE)
	var ok := f != null
	if ok:
		f.store_string(JSON.stringify(d, "  "))
		f.close()
	note("report", {"text": said, "folder": to})
	close()
	if Game.ui:
		Game.ui.toast("Report saved. Thank you." if ok else "The report couldn't be written to " + to)

func _godot_log() -> Array:
	var f := FileAccess.open("user://logs/godot.log", FileAccess.READ)
	if f == null:
		return []
	f.seek(maxi(0, f.get_length() - 16000))
	return Array(f.get_as_text().split("\n", false)).slice(-TAIL)

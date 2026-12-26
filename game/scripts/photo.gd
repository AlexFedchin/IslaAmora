class_name PhotoMode
extends CanvasLayer
## P: time stops. Walk a few steps round the picture, choose the light, ask her to pose, press the button.

const LIGHTS := [["As it is", -1.0], ["Early morning", 7.4], ["Midday", 12.5], ["Golden hour", 18.0], ["Blue hour", 19.5], ["Moonlight", 22.5]]
const POSES := ["", "idle-foldarms", "idle-a", "idle-listening", "dance-reach-hip", "cheer-one-arms", "singing"]
const FACES := ["", "smile", "flirt", "laugh", "dreamy", "smirk", "soft", "shy"]
const NAMES := {"": "as she is", "idle-foldarms": "arms folded", "idle-a": "easy", "idle-listening": "listening", "dance-reach-hip": "mid-dance", "cheer-one-arms": "cheering", "singing": "singing"}

static var on: PhotoMode
var cam := Camera3D.new()
var yaw := 0.0
var pitch := 0.0
var home := Vector3.ZERO
var light := 0
var her: Woman
var pose := {}                   # woman -> [clip before, face before, look before, pose, face]
var _settle := 0.0
var _was_hour := 12.0
var _busy := false
var _info: Label
var _bars: Control
var _dof := CameraAttributesPractical.new()

static func open() -> void:
	if on == null and Game.world:
		on = PhotoMode.new()
		Game.add_child(on)

func _init() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	var from: Camera3D = Game.player.cam
	add_child(cam)
	cam.top_level = true
	cam.near = 0.05
	cam.far = 4000.0
	cam.attributes = _dof
	home = from.global_position
	cam.global_position = home
	cam.fov = 50.0
	yaw = Game.player.yaw
	pitch = Game.player.pitch
	_was_hour = Game.s["hour"]
	Game.set_mode("photo")
	Game.ui.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = true
	cam.make_current()
	_bars = Kit.full(Control.new())
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_frame)
	add_child(_bars)
	_info = Kit.shadow(Kit.label("", 22, Kit.CREAM, "body", 500))
	_info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_info.offset_top = -92
	_info.offset_bottom = -26
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bars.add_child(_info)
	Sfx.play("camera_focus", -10.0)

func _frame() -> void:
	var s := _bars.size
	var c := Color(1, 1, 1, 0.16)
	for i in [1, 2]:
		_bars.draw_line(Vector2(s.x * i / 3.0, 0), Vector2(s.x * i / 3.0, s.y), c, 1.0)
		_bars.draw_line(Vector2(0, s.y * i / 3.0), Vector2(s.x, s.y * i / 3.0), c, 1.0)
	for q in [[Vector2(40, 40), 1, 1], [Vector2(s.x - 40, 40), -1, 1], [Vector2(40, s.y - 40), 1, -1], [Vector2(s.x - 40, s.y - 40), -1, -1]]:
		_bars.draw_line(q[0], q[0] + Vector2(46 * q[1], 0), Color(Kit.CREAM, 0.8), 2.0)
		_bars.draw_line(q[0], q[0] + Vector2(0, 46 * q[2]), Color(Kit.CREAM, 0.8), 2.0)

func close() -> void:
	for w: Woman in pose:
		var o: Array = pose[w]
		w.stand_clip = o[0]
		w.face = o[1]
		w.look_at_me = o[2]
	Game.world.set_hour(_was_hour)
	get_tree().paused = false
	Game.ui.visible = true
	Game.player.cam.make_current()
	Game.set_mode("play")
	on = null
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if _busy:
		return
	if e is InputEventMouseMotion:
		var m := (e as InputEventMouseMotion).relative * 0.0021 * float(Settings.v["mouse"]) * cam.fov / 78.0
		yaw -= m.x
		pitch = clampf(pitch - (-m.y if Settings.v["invert"] else m.y), -1.4, 1.4)
	elif e is InputEventMouseButton and e.pressed:
		match (e as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				shoot()
			MOUSE_BUTTON_WHEEL_UP:
				cam.fov = maxf(16.0, cam.fov * 0.92)
			MOUSE_BUTTON_WHEEL_DOWN:
				cam.fov = minf(80.0, cam.fov * 1.08)
	elif e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).physical_keycode:
			KEY_SPACE, KEY_ENTER:
				shoot()
			KEY_L:
				_light(1)
			KEY_Q:
				_pose(3, POSES)
			KEY_F:
				_pose(4, FACES)
			KEY_ESCAPE, KEY_P:
				close()
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed:
		match (e as InputEventJoypadButton).button_index:
			JOY_BUTTON_X:
				_pose(3, POSES)
			JOY_BUTTON_Y:
				_pose(4, FACES)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP:
				_light(1)
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN:
				_light(LIGHTS.size() - 1)
			JOY_BUTTON_B, JOY_BUTTON_START:
				close()
		get_viewport().set_input_as_handled()

func _light(n: int) -> void:
	light = (light + n) % LIGHTS.size()
	Game.world.set_hour(LIGHTS[light][1] if light > 0 else _was_hour)
	Sfx.play("ui_click", -8.0)

func knows() -> bool:
	return her != null and int(Game.s["hearts"][her.id]) >= 1

func _pose(i: int, l: Array) -> void:
	if not knows():
		return
	if i == 3 and (her.fixed() or her.swimming or her.laid()):
		return
	if not pose.has(her):
		pose[her] = [her.stand_clip, her.face, her.look_at_me, 0, 0]
		her.look_at_me = cam
	var o: Array = pose[her]
	o[i] = (int(o[i]) + 1) % l.size()
	var n: String = l[o[i]]
	if i == 3:
		her.stand_clip = n if n != "" else o[0]
	else:
		her.face = n if n != "" else o[1]
	_settle = 1.6
	Sfx.play("ui_click", -8.0)

func _process(dt: float) -> void:
	if _busy:
		return
	cam.rotation = Vector3(pitch, yaw, 0)
	var v := Input.get_vector("left", "right", "forward", "back")
	var up := Input.get_action_strength("use") - (1.0 if Input.is_physical_key_pressed(KEY_C) else 0.0) if not Pad.used else 0.0
	var step := (Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y) + Vector3(0, up, 0)) * dt * 1.8
	if step != Vector3.ZERO:
		var to := cam.global_position + step
		if to.distance_to(home) < 6.0 and to.y > Game.world.height(to.x, to.z) + 0.25:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, to + step.normalized() * 0.18, 1)
			if Game.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				cam.global_position = to
	her = _subject()
	_settle -= dt
	if _settle > 0.0:
		for w: Woman in pose:
			w.animate(dt)
	_dof.dof_blur_far_enabled = her != null
	if her:
		var d := cam.global_position.distance_to(her.eye_point())
		_dof.dof_blur_far_distance = d + 0.8
		_dof.dof_blur_far_transition = maxf(2.0, d * 0.8)
		_dof.dof_blur_amount = clampf(0.16 - d * 0.02, 0.0, 0.09)
	var pad := Pad.used
	var t := "%s  light: %s" % ["D-pad" if pad else "L", LIGHTS[light][0]]
	if her and knows():
		var o: Array = pose.get(her, [0, 0, 0, 0, 0])
		var still := her.fixed() or her.swimming or her.laid()
		t += "      " + ("" if still else "%s  %s: %s      " % ["X" if pad else "Q", Game.WOMEN[her.id]["name"], NAMES[POSES[o[3]]]]) + "%s  face: %s" % ["Y" if pad else "F", FACES[o[4]] if o[4] > 0 else "her own"]
	elif her:
		t += "      %s doesn't know you well enough to pose for you yet" % Game.WOMEN[her.id]["name"]
	_info.text = t + ("\nA  take the picture      LB RB  zoom      B  back" if pad else "\nClick  take the picture      Wheel  zoom      W A S D  E C  move      P  back")

## The woman nearest to the middle of the picture.
func _subject() -> Woman:
	var best: Woman = null
	var k := 0.55
	for id in Game.women:
		var w: Woman = Game.women[id]
		var p := w.eye_point()
		var d := p - cam.global_position
		if not w.visible or d.length() > 22.0 or cam.is_position_behind(p):
			continue
		var s := cam.unproject_position(p) / Vector2(get_viewport().get_visible_rect().size)
		var off := (s - Vector2(0.5, 0.45)).length()
		if off < k:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)
			if Game.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				k = off
				best = w
	return best

## 0: nobody in it; otherwise 0.3..1 for nearness, a third line, eyes to the camera, warm light.
func score() -> float:
	if her == null:
		return 0.0
	var p := her.eye_point()
	var vp := Vector2(get_viewport().get_visible_rect().size)
	var s := cam.unproject_position(p) / vp
	var tall := absf(cam.unproject_position(p + Vector3(0, 0.12, 0)).y - cam.unproject_position(p - Vector3(0, 0.12, 0)).y) / vp.y
	var near := smoothstep(0.03, 0.15, tall) * (1.0 - smoothstep(0.65, 1.1, tall))
	var third := 1.0 - clampf(minf(absf(s.x - 0.333), absf(s.x - 0.667)) / 0.17, 0.0, 1.0)
	var high := 1.0 - clampf(absf(s.y - 0.36) / 0.4, 0.0, 1.0)
	var faces := smoothstep(-0.2, 0.7, (-her.global_basis.z).dot((cam.global_position - her.global_position).normalized()))
	var h := fposmod(Game.world.hour, 24.0)
	var warm := 1.0 if (h > 16.8 and h < 19.8) or (h > 6.0 and h < 8.5) else 0.45
	return 0.22 + 0.32 * near + 0.16 * third + 0.10 * high + 0.12 * faces + 0.08 * warm

func shoot() -> void:
	_busy = true
	var q := score()
	Game.s["photo"] = q
	_bars.visible = false
	var who: String = Game.WOMEN[her.id]["name"] if her else ""
	await Game.memory("snap%d" % Time.get_ticks_msec(), (who + ", day %d" if who != "" else "Day %d") % Game.s["day"], true)
	var white := ColorRect.new()
	white.color = Color(1, 1, 1, 0.75)
	add_child(Kit.full(white))
	Game.ui.visible = false
	var tw := white.create_tween()
	tw.tween_property(white, "color:a", 0.0, 0.35)
	tw.tween_callback(white.queue_free)
	_bars.visible = true
	_busy = false
	Pad.rumble(0.2, 0.3, 0.08)

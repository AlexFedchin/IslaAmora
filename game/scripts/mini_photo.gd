extends "res://scripts/minigame.gd"
## A photo walk for Naomi without the walking: six vantage points, a viewfinder, aim, zoom,
## settle the focus and shoot. The last one is of her, and she mustn't notice.

const ROUNDS := ["The lighthouse", "Something with wings", "Water that falls", "The sun or the moon", "Somewhere to whisper", "Naomi, but she must not notice"]
const HINTS := ["Put it where the eye wants to go: on a third.", "Follow it. Breathe out. Now.", "Silky or loud, your choice.",
	"Don't stare at it. Compose it.", "The gazebo, when nobody is in it. Yet.", "Shoot while she is looking away."]
const TIME := 12.0

var round_ := -1
var shots: Array = []            # scores
var rt := 0.0                    # seconds in this round
var yaw := 0.0
var pitch := 0.0
var fov := 58.0
var fov_to := 58.0
var focus := 0.0
var holding := false
var _from := Vector3.ZERO
var _flash := 0.0
var _black := 0.0
var _busy := false               # the picture is being taken or shown
var _shown := 0.0
var _word := ""
var _bird: Array = []
var _sharp := false
var _looking := false
var _look_t := 2.0
var _noticed_age := 0.0
var _hour := -1.0                # golden hour, when the night is too dark to shoot
var _stack: Array = []
var _moved := false
var _demo_uv := Vector2(0.667, 0.5)

func _title() -> String:
	return "Golden Frames"

func _how() -> String:
	return "\"Don't take what you see. Take what you feel.\""

func _keys() -> String:
	return "Mouse to aim  ·  wheel to zoom  ·  hold right button to focus  ·  left button to shoot"

func _setup() -> void:
	mouse_play = Input.MOUSE_MODE_CAPTURED
	react("soft")

func _begin() -> void:
	var h: float = Game.world.hour
	if h < 7.0 or h > 19.0:
		_hour = 18.9
		Game.world.set_hour(_hour)
	_next_round()

func _ground(x: float, z: float, up := 1.75) -> Vector3:
	var y := Game.world.height(x, z)
	var w := Game.world.water(Vector3(x, y + 0.2, z))
	return Vector3(x, maxf(y, w) + up, z)

func _next_round() -> void:
	round_ += 1
	if round_ >= ROUNDS.size():
		_end()
		return
	rt = 0.0
	focus = 0.0
	holding = false
	_sharp = false
	_busy = false
	_black = 1.0
	var w := Game.world
	match round_:
		0:
			var b := w.spot("lighthouse")
			_from = _ground(b.x + 18.0, b.z + 20.0, 3.0)
			_from.y = maxf(_from.y, b.y + 13.0)      # over the palm crowns
		1:
			var gulls: Array = w.life.flock.filter(func(f: Array) -> bool: return f[5] == "air")
			_bird = gulls[0]
			for f: Array in gulls.slice(0, 7):       # the gull with the tightest circle
				if f[2] < _bird[2]:
					_bird = f
			var c: Vector3 = _bird[1]
			_from = _ground(c.x, c.z, 3.0)            # from the middle of it, so it stays near
			_from.y = maxf(_from.y, c.y - 6.0)
		2:
			var b := w.spot("lagoon")
			_from = _ground(b.x + 5.0, b.z + 5.0, 2.4)
			_from.y = maxf(_from.y, 11.6)
		3:
			var b := w.spot("dock")
			_from = Vector3(b.x - 1.0, b.y + 2.6, b.z + 43.0)
		4:
			var b := w.spot("gazebo")
			_from = _ground(b.x - 14.0, b.z + 9.0, 2.0)
		5:
			_pose_naomi()
	cam = make_cam(_from, _target(), 58.0)
	fov = 58.0
	fov_to = 58.0
	var a := _angles()
	yaw = a.x + (0.30 + randf() * 0.15) * (1.0 if randf() < 0.5 else -1.0)
	pitch = a.y + randf_range(-0.10, 0.10)
	_demo_uv = Vector2([0.333, 0.667][randi() % 2], [0.5, 0.36, 0.64][randi() % 3] if round_ == 1 else (0.333 if round_ == 3 else 0.5))
	_aim()
	Sfx.play("whoosh_soft", -12.0)

func _pose_naomi() -> void:
	if woman == null or woman.id != "naomi":
		use_woman("naomi")
	var b := Game.world.spot("beach")
	var at := _ground(b.x + 1.0, b.z + 6.0, 0.0)
	_from = _ground(b.x - 2.0, b.z + 2.0, 1.75)
	woman.jump_to(at, atan2(-(_from.x - at.x), -(_from.z - at.z)) + 0.35, "idle-subtle")
	_moved = true
	_looking = false
	_look_t = 2.4
	woman.face = "dreamy"
	woman.look_at_me = at + Vector3(2.0, 1.4, -4.0)

## Where the thing is, how big it is, and how much of the frame it likes to fill.
func _target() -> Vector3:
	var w := Game.world
	match round_:
		0:
			return w.spot("lighthouse") + Vector3(0, 9.5, 0)
		1:
			return (_bird[0] as Node3D).global_position
		2:
			var b := w.spot("lagoon")
			return Vector3(b.x + 0.5, 12.0, b.z - 15.0)
		3:
			var body: DirectionalLight3D = w.moon if w.night > 0.6 else w.sun
			return _from + body.global_basis.z.normalized() * 900.0
		4:
			return w.spot("gazebo") + Vector3(0, 1.9, 0)
		_:
			return woman.global_position + Vector3(0, 1.32, 0)

func _size() -> Array:           # radius, least, most
	return [[9.5, 0.42, 0.90], [0.55, 0.12, 0.45], [3.6, 0.28, 0.80], [28.0, 0.04, 0.19], [3.2, 0.28, 0.75], [0.55, 0.42, 1.0]][round_]

func _angles() -> Vector2:
	var d := _target() - _from
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))

func _aim() -> void:
	cam.global_position = _from
	cam.rotation = Vector3(pitch, yaw, 0)
	cam.fov = fov

## Where the subject sits in the picture (0..1) and how much of its height it takes.
func _frame() -> Dictionary:
	var p := cam.global_transform.affine_inverse() * _target()
	if p.z >= -0.1:
		return {"in": false, "uv": Vector2(-1, -1), "size": 0.0}
	var k := tan(deg_to_rad(cam.fov) * 0.5)
	var asp := size.x / size.y
	var uv := Vector2(0.5 + p.x / (-p.z) / (k * asp) * 0.5, 0.5 - p.y / (-p.z) / k * 0.5)
	return {"in": Rect2(0.02, 0.02, 0.96, 0.96).has_point(uv), "uv": uv, "size": float(_size()[0]) / (-p.z * k)}

func _tick(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 3.0)
	_black = maxf(0.0, _black - dt * 2.4)
	if _hour >= 0.0 and absf(Game.world.hour - _hour) > 0.01:
		Game.world.set_hour(_hour)
	if round_ >= ROUNDS.size():
		return
	if round_ == 5 and not _busy:
		_naomi(dt)
	if _busy:
		_shown += dt
		if _shown > 2.2:
			_next_round()
		return
	rt += dt
	if demo:
		_play_itself(dt)
	fov = lerpf(fov, fov_to, 1.0 - exp(-dt * 7.0))
	var was := focus
	focus = clampf(focus + (dt * 1.5 if holding else -dt * 0.45), 0.0, 1.0)
	_sharp = focus >= 1.0
	if was < 1.0 and focus >= 1.0:
		Sfx.play("camera_focus", -6.0)
	var t_ := _angles()          # never lose it entirely
	yaw = t_.x + clampf(wrapf(yaw - t_.x, -PI, PI), -0.85, 0.85)
	pitch = clampf(pitch, t_.y - 0.55, t_.y + 0.55)
	_aim()
	if rt > TIME:
		shoot()

func _naomi(dt: float) -> void:
	_look_t -= dt
	if _looking:
		_noticed_age += dt
	if _look_t <= 0.0:
		_looking = not _looking
		_noticed_age = 0.0
		_look_t = randf_range(1.1, 1.8) if _looking else randf_range(1.9, 3.0)
		var at := woman.global_position
		woman.look_at_me = cam if _looking else at + Vector3(2.0, 1.4, -4.0)
		woman.face = "smirk" if _looking else ["dreamy", "soft"][randi() % 2]

func _play_itself(dt: float) -> void:
	var a := _angles()
	var z := _size()
	var d := _from.distance_to(_target())
	var mid := (float(z[1]) + float(z[2])) * 0.5
	fov_to = clampf(rad_to_deg(2.0 * atan(float(z[0]) / (d * mid))), 9.0, 66.0)
	if rt < 0.8:
		return
	var k := tan(deg_to_rad(fov) * 0.5)
	var asp := size.x / size.y
	var wy := a.x + atan((_demo_uv.x - 0.5) * 2.0 * k * asp)
	var wp := a.y - atan((0.5 - _demo_uv.y) * 2.0 * k)
	var s := 1.0 - exp(-dt * (7.0 if rt > 2.6 else 2.6))
	yaw = lerp_angle(yaw, wy, s)
	pitch = lerpf(pitch, wp, s)
	holding = rt > 2.4
	if rt > 3.9 and _sharp and (round_ != 5 or not _looking):
		shoot()

func shoot() -> void:
	if _busy or round_ < 0 or round_ >= ROUNDS.size():
		return
	_busy = true
	_shown = -10.0
	var f := _frame()
	var q := 0.0
	if f["in"]:
		var uv: Vector2 = f["uv"]
		var near := 9.0
		for p in [Vector2(0.5, 0.5), Vector2(0.333, 0.333), Vector2(0.667, 0.333), Vector2(0.333, 0.667), Vector2(0.667, 0.667), Vector2(0.333, 0.5), Vector2(0.667, 0.5)]:
			near = minf(near, ((uv - p) * Vector2(size.x / size.y, 1.0)).length())
		var pos := clampf(1.0 - (near - 0.07) / 0.30, 0.0, 1.0)
		var z := _size()
		var s: float = f["size"]
		var big := clampf(1.0 - absf(log(s / clampf(s, z[1], z[2]))) / log(2.5), 0.0, 1.0)
		q = pos * 0.45 + big * 0.30 + focus * 0.25
	if rt > TIME:                    # the clock took it, not you
		q *= 0.5
	var caught := round_ == 5 and _looking and _noticed_age > 0.2
	if caught:
		q *= 0.35
	shots.append(q)
	_word = "Caught. She saw you." if caught else ("Where did it go?" if not f["in"] else (
		"Magazine cover" if q > 0.85 else ("That's a keeper" if q > 0.65 else ("Nearly" if q > 0.4 else "Art, apparently"))))
	if round_ == 5:
		bubble("\"Cheeky. That one stays between us.\"" if caught else "\"...Did you just? Show me. No, don't.\"", 2.4, Vector2(0.75, 0.24))
		woman.face = "smirk" if caught else "shy"
		woman.look_at_me = cam
	_take()

## The picture, without anything drawn over it, becomes a print.
func _take() -> void:
	Game.ui.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	Game.ui.visible = true
	if phase != "play":
		return
	Sfx.play("camera_shutter", -3.0)
	_flash = 1.0
	_shown = 0.0
	holding = false
	var tex: Texture2D = null
	if img:                          # no picture to be had when headless
		img.resize(640, int(640.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
		tex = ImageTexture.create_from_image(img)
	_print(tex)

func _print(tex: Texture2D) -> void:
	var card := PanelContainer.new()
	var st := Kit.box(Color(0.97, 0.94, 0.89), 6, Color(0, 0, 0, 0), 18)
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 18
	card.add_theme_stylebox_override("panel", st)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := Kit.vbox(10)
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(520, 340)
	v.add_child(pic)
	var l := Kit.label(_word, 38, Color(0.24, 0.12, 0.20), "hand")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	card.add_child(v)
	add_child(card)
	card.size = Vector2(556, 430)
	card.pivot_offset = card.size * 0.5
	card.position = size * 0.5 - card.size * 0.5
	card.scale = Vector2(1.25, 1.25)
	card.modulate.a = 0.0
	var n := _stack.size()
	_stack.append(card)
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.25)
	var to := Vector2(70.0 + n * 46.0, size.y - 270.0) - card.size * 0.5 + Vector2(90, 0)
	tw.tween_property(card, "position", to, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(card, "scale", Vector2(0.34, 0.34), 0.55)
	tw.parallel().tween_property(card, "rotation", randf_range(-0.14, 0.14), 0.55)

func _end() -> void:
	var total := 0.0
	for q: float in shots:
		total += q / ROUNDS.size()
	var line := "\"You see the way I do. That is... inconvenient. Stay.\"" if total > 0.8 else (
		"\"Two of these I would hang. Don't ask which two.\"" if total > 0.5 else "\"Mostly thumbs and sky. We go again, slowly.\"")
	cam.make_current()
	finish(total * 1.05, line)

func _play_input(e: InputEvent) -> void:
	if _busy or demo:
		return
	if e is InputEventMouseMotion:
		var k := 0.0021 * float(Settings.v["mouse"]) * (fov / 78.0)
		var m := (e as InputEventMouseMotion).relative * k
		yaw -= m.x
		pitch = clampf(pitch - m.y * (-1.0 if Settings.v["invert"] else 1.0), -1.4, 1.4)
	elif e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_RIGHT:
			holding = b.pressed
		elif b.pressed and b.button_index == MOUSE_BUTTON_LEFT and rt > 0.4:
			shoot()
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			fov_to = maxf(9.0, fov_to * 0.88)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fov_to = minf(66.0, fov_to / 0.88)

func _cleanup() -> void:
	Game.ui.visible = true
	if _hour >= 0.0:
		Game.world.set_hour(float(Game.s["hour"]))
	if _moved and woman:
		woman.jump_to(_was["at"], _was["yaw"], _was["clip"])

# ----------------------------------------------------------------- drawing
func _paint(c: Control) -> void:
	var s := c.size
	if phase != "play" or round_ < 0 or round_ >= ROUNDS.size():
		return
	var cream := Color(Kit.CREAM, 0.75)
	# the body of the camera
	shade(c, 170.0, 0.0, 0.66)
	shade(c, s.y - 170.0, s.y, 0.72)
	for i in [1, 2]:
		c.draw_line(Vector2(s.x * i / 3.0, 60), Vector2(s.x * i / 3.0, s.y - 60), Color(1, 1, 1, 0.17), 1.0)
		c.draw_line(Vector2(60, s.y * i / 3.0), Vector2(s.x - 60, s.y * i / 3.0), Color(1, 1, 1, 0.17), 1.0)
	for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := Vector2(lerpf(40, s.x - 40, q.x), lerpf(40, s.y - 40, q.y))
		var d := Vector2(1 - q.x * 2, 1 - q.y * 2)
		c.draw_polyline(PackedVector2Array([at + Vector2(70 * d.x, 0), at, at + Vector2(0, 70 * d.y)]), cream, 3.0, true)
	# focus ring
	var m := s * 0.5
	var col := Kit.GOLD if _sharp else cream
	var r := lerpf(96.0, 52.0, focus)
	c.draw_circle(m, r, Color(col, 0.35 + focus * 0.6), false, 2.0, true)
	for i in 4:
		var d := Vector2.from_angle(PI * 0.5 * i + (1.0 - focus) * 0.8)
		c.draw_line(m + d * (r - 10.0), m + d * (r + 12.0), col, 3.0, true)
	c.draw_circle(m, 2.5, col, true, -1.0, true)
	# the brief
	var font := Kit.font("title")
	var w := maxf(560.0, font.get_string_size(ROUNDS[round_], HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 100.0)
	plate(c, Rect2(s.x * 0.5 - w * 0.5, 36, w, 122), Color(0.10, 0.055, 0.11, 0.78), 24)
	text(c, ROUNDS[round_], Vector2(s.x * 0.5, 78), 46, Kit.CREAM, "title")
	text(c, HINTS[round_], Vector2(s.x * 0.5, 130), 24, Kit.GOLD, "serif_i", 500)
	for i in ROUNDS.size():
		c.draw_circle(Vector2(s.x * 0.5 + (i - 2.5) * 30.0, 188), 7.0, Kit.GOLD if i < shots.size() else (cream if i == round_ else Color(1, 1, 1, 0.22)), true, -1.0, true)
	# readout
	var mm := int(round(18.0 / tan(deg_to_rad(fov) * 0.5)))
	var y := s.y - 66.0
	for q in [["1/250", -300.0], ["f 2.8", -150.0], ["ISO 400", 0.0], ["%d mm" % mm, 160.0]]:
		text(c, q[0], Vector2(s.x * 0.5 + q[1], y), 27, cream)
	text(c, "● FOCUS" if _sharp else "○ focus", Vector2(s.x * 0.5 + 320.0, y), 25, col)
	var left := clampf(1.0 - rt / TIME, 0.0, 1.0)
	c.draw_line(Vector2(s.x * 0.5 - 340, y + 34), Vector2(s.x * 0.5 - 340 + 700.0 * left, y + 34), Color(Kit.CORAL if left < 0.25 else Kit.GOLD, 0.8), 3.0, true)
	# an arrow when it has slipped out of the picture
	if not _busy:
		var f := _frame()
		if not f["in"]:
			var p: Vector3 = cam.global_transform.affine_inverse() * _target()
			var d := Vector2(p.x, -p.y).normalized()
			var at := m + d * s.y * 0.34
			c.draw_colored_polygon(PackedVector2Array([at + d * 22, at - d * 12 + d.orthogonal() * 18, at - d * 12 - d.orthogonal() * 18]), Color(Kit.GOLD, 0.85))
	if _black > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.01, 0.03, clampf(_black, 0.0, 1.0)))
	if _flash > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0.98, 0.94, _flash * 0.8))

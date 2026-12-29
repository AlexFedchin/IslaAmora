extends Control
## What the minigames share: the intro card, the clock, the result with three hearts,
## leaving early, captions and drawing helpers. Each mini_*.gd builds on this.

signal done(score: float)

var args := {}
var who := ""
var level := 1
var demo := false
var woman: Woman = null
var phase := "intro"             # intro, play, result, over
var t := 0.0                     # seconds of play
var art: Control                 # what the game draws on (_paint)
var cam: Camera3D                # our own eye, if the game asked for one
var mouse_play := Input.MOUSE_MODE_VISIBLE

var _card: Control
var _age := 0.0                  # seconds in the current phase
var _bubble: Control
var _was := {}                   # how she was before we began
var _glow: GradientTexture2D

# ------------------------------------------------------------- to override
func _setup() -> void:
	pass

func _title() -> String:
	return ""

func _how() -> String:           # one line about the game
	return ""

func _keys() -> String:          # the controls
	return ""

func _begin() -> void:
	pass

func _tick(_dt: float) -> void:
	pass

func _play_input(_e: InputEvent) -> void:
	pass

func _paint(_c: Control) -> void:
	pass

func _cleanup() -> void:
	pass

# -------------------------------------------------------------------- life
func start(a: Dictionary) -> void:
	args = a
	who = a.get("who", "")
	level = clampi(int(a.get("level", 1)), 1, 3)
	demo = a.get("demo", false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if who != "" and Game.women.has(who):
		use_woman(who)
	art = Kit.full(Control.new())
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func() -> void: _paint(art))
	add_child(art)
	_setup()
	_intro()

func use_woman(id: String) -> void:
	woman = Game.women[id]
	_was = {"face": woman.face, "clip": woman.stand_clip, "look": woman.look_at_me, "close": woman.close,
		"at": woman.global_position, "yaw": woman.rotation.y, "visible": woman.visible}
	woman.visible = true
	woman.close = true

func react(face: String, gesture := "") -> void:
	if woman == null:
		return
	woman.face = face
	if gesture != "" and not woman.stand_clip.begins_with("sit"):
		woman.gesture(gesture)

## A camera of our own, so the picture can be composed for the game.
func make_cam(from: Vector3, to: Vector3, fov: float) -> Camera3D:
	if cam == null:
		cam = Camera3D.new()
		cam.near = 0.05
		cam.far = 4000.0
		Game.world.add_child(cam)
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam.fov = fov
	cam.make_current()
	return cam

## In front of her, pulled closer if a wall is in the way.
func frame_woman(dist: float, eye: float, look: float, fov: float, side := 0.0) -> void:
	if woman == null:
		return
	var v := Game.player.global_position - woman.global_position
	v.y = 0.0
	v = v.normalized() if v.length() > 0.1 else -woman.global_basis.z
	var right := v.cross(Vector3.UP).normalized() * -1.0
	var base := woman.global_position
	var from := base + Vector3(0, eye, 0)
	var want := base + v * dist + Vector3(0, eye, 0) + right * side
	var q := PhysicsRayQueryParameters3D.create(from, want, 1)
	var hit := woman.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and from.distance_to(hit["position"]) > 1.4:
		want = (hit["position"] as Vector3).move_toward(from, 0.2)
	make_cam(want, base + Vector3(0, look, 0) + right * side, fov)
	woman.face_to(want)
	woman.look_at_me = cam

# ------------------------------------------------------------------- intro
func _intro() -> void:
	var p := Kit.panel(Color(0.10, 0.055, 0.11, 0.90), 26, 36)
	var v := Kit.vbox(10)
	for q in [[_title(), 74, Kit.CREAM, "title", 400], [_how(), 28, Kit.GOLD, "serif_i", 500], [_keys(), 23, Kit.CREAM, "body", 400],
			["Your best: %d%%" % roundi(Game.heat.best(args.get("kind", "")) * 100.0) if Game.heat.best(args.get("kind", "")) > 0.0 else "", 21, Kit.HEART, "body", 400], ["Space to begin  ·  Esc to leave", 19, Kit.DIM, "body", 400]]:
		if q[0] == "":
			continue
		var l := Kit.label(q[0], q[1], q[2], q[3], q[4])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	p.add_child(v)
	_card = center(p, 0.5)
	Sfx.play("ui_open", -8.0)

## Something in the middle of the screen, `at` of the way down, fading in.
func center(c: Control, at: float) -> Control:
	var box := CenterContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_right = 1.0
	box.anchor_top = at
	box.anchor_bottom = at
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_child(c)
	add_child(box)
	box.modulate.a = 0.0
	box.create_tween().tween_property(box, "modulate:a", 1.0, 0.35)
	return box

func dismiss(c: Control, time := 0.3) -> void:
	if c == null or not is_instance_valid(c):
		return
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 0.0, time)
	tw.tween_callback(c.queue_free)

func _go() -> void:
	dismiss(_card)
	_card = null
	phase = "play"
	_age = 0.0
	Input.mouse_mode = mouse_play
	_begin()

func _process(dt: float) -> void:
	_age += dt
	if phase == "intro" and demo and _age > 4.0:
		_go()
	elif phase == "play":
		t += dt
		_tick(dt)
	elif phase == "result" and ((demo and _age > 3.5) or _age > 12.0):
		_leave()
	if art:
		art.queue_redraw()

func _input(e: InputEvent) -> void:
	if phase == "over" or Reports.open:
		return
	if e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if phase != "result":           # on the result card Esc only closes it
			_score = 0.0
			quit = true
		_leave()
		return
	var next: bool = e.is_action_pressed("next") or (e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if phase == "intro":
		if next and _age > 0.4:
			get_viewport().set_input_as_handled()
			_go()
	elif phase == "result":
		if next and _age > 1.0:
			get_viewport().set_input_as_handled()
			_leave()
	elif phase == "play":
		_play_input(e)
		if e is InputEventKey or e is InputEventMouseButton or e is InputEventMouseMotion:
			get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ result
var _score := 0.0
var quit := false                # left before it was over

func finish(score: float, line: String) -> void:
	if phase != "play":
		return
	_score = clampf(score, 0.0, 1.0)
	phase = "result"
	_age = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	bubble("")
	var p := Kit.panel(Color(0.10, 0.055, 0.11, 0.93), 30, 40)
	var v := Kit.vbox(18)
	var head := Kit.label(_title(), 46, Kit.GOLD, "title")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var h := Kit.hbox(26)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		var fill := clampf(_score * 3.0 - i, 0.0, 1.0)
		var icon := Kit.icon("heart", 104, Kit.HEART, 0.0)
		h.add_child(icon)
		var tw := icon.create_tween()
		tw.tween_interval(0.4 + i * 0.35)
		tw.tween_property(icon, "fill", fill, 0.4)
		if fill > 0.5:
			tw.tween_callback(Sfx.play.bind("sparkle", -14.0, 1.0 + i * 0.12))
	v.add_child(h)
	var l := Kit.label(line, 30, Kit.CREAM, "serif_i", 500)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 640
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	p.add_child(v)
	_card = center(p, 0.46)
	Sfx.play("success" if _score > 0.45 else "fail", -9.0)

func _leave() -> void:
	if phase == "over":
		return
	phase = "over"
	_cleanup()
	if woman:
		woman.face = _was["face"]
		woman.stand(_was["clip"])
		woman.look_at_me = _was["look"]
		woman.close = _was["close"]
		woman.visible = _was["visible"]
		woman.set_yaw(_was["yaw"])
	if cam:
		cam.queue_free()
		cam = null
		Game.player.cam.make_current()
	for i in 2:                      # the press that closed us must not also be a "use" or a jump
		await get_tree().process_frame
	done.emit(_score)

# ----------------------------------------------------------------- captions
## A line of hers, written, not spoken. "" takes it away.
func bubble(text: String, secs := 3.0, at := Vector2(0.70, 0.20)) -> void:
	if _bubble and is_instance_valid(_bubble):
		dismiss(_bubble, 0.15)
	_bubble = null
	if text == "":
		return
	var p := Kit.panel(Color(0.10, 0.055, 0.11, 0.84), 24, 18)
	var l := Kit.label(text, 27, Kit.CREAM, "serif_i", 500)
	l.custom_minimum_size.x = 420
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	_bubble = p
	p.anchor_left = at.x
	p.anchor_right = at.x
	p.anchor_top = at.y
	p.anchor_bottom = at.y
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(p)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(secs)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

# ------------------------------------------------------------------ drawing
## Soft round light.
func glow(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.width = 128
		_glow.height = 128
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.4, Color(1, 1, 1, 0.42))
		_glow.gradient = g
	c.draw_texture_rect(_glow, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

## Text centred on a point.
func text(c: CanvasItem, s: String, at: Vector2, px: int, col := Kit.CREAM, f := "body", weight := 400) -> void:
	var font := Kit.font(f, weight)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at + Vector2(-w * 0.5, (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	c.draw_string(font, p + Vector2(0, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.55 * col.a))
	c.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

## A rounded box in the house style.
func plate(c: CanvasItem, r: Rect2, col := Color(0.10, 0.055, 0.11, 0.80), radius := 18, border := Color(0.95, 0.77, 0.47, 0.25)) -> void:
	c.draw_style_box(Kit.box(col, radius, border, 0), r)

## Darkening that grows towards the bottom (or the top).
func shade(c: CanvasItem, from_y: float, to_y: float, a: float, col := Color(0.05, 0.02, 0.06)) -> void:
	var w: float = (c as Control).size.x
	c.draw_polygon(PackedVector2Array([Vector2(0, from_y), Vector2(w, from_y), Vector2(w, to_y), Vector2(0, to_y)]),
		PackedColorArray([Color(col, 0.0), Color(col, 0.0), Color(col, a), Color(col, a)]))

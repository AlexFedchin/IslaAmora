class_name MenuKit
extends RefCounted
## Pieces shared by every menu screen: dark plum glass, gold hairlines, airy headings, quiet controls.

static var _dot: ImageTexture
static var _blur: Shader

static func glass(pad := 36, a := 0.90, radius := 28) -> PanelContainer:
	var p := PanelContainer.new()
	var s := Kit.box(Color(Kit.NIGHT.lerp(Kit.PLUM, 0.45), a), radius, Color(Kit.GOLD, 0.30), pad)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 40
	p.add_theme_stylebox_override("panel", s)
	return p

## A card inside a glass sheet.
static func card(pad := 20, lit := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.PLUM.lightened(0.04), 0.66), 18, Color(Kit.GOLD, 0.42 if lit else 0.14), pad))
	return p

## A thin gold line that dies away at the ends.
static func hairline(w := 360.0, from_left := false) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(Kit.GOLD, 0.9 if from_left else 0.0))
	g.set_color(1, Color(Kit.GOLD, 0.0))
	if not from_left:
		g.add_point(0.5, Color(Kit.GOLD, 0.8))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 2
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(w, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if from_left else Control.SIZE_SHRINK_CENTER
	return r

## Sideways shade behind left-aligned text.
static func shade(width: float, a := 0.88) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(Kit.NIGHT, a))
	g.set_color(1, Color(Kit.NIGHT, 0.0))
	g.add_point(0.55, Color(Kit.NIGHT, a * 0.66))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 4
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	r.offset_right = width
	return r

## The world behind, blurred and dimmed.
static func backdrop(dim := 0.55, lod := 3.2) -> ColorRect:
	if _blur == null:
		_blur = Shader.new()
		_blur.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float lod = 3.2; uniform float dim = 0.55; uniform vec3 tint : source_color;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * exp2(lod) * 0.6;
	vec3 c = vec3(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++)
		c += textureLod(screen, SCREEN_UV + vec2(float(i), float(j)) * px, lod).rgb;
	c /= 9.0;
	float v = smoothstep(0.25, 0.9, length(UV - 0.5));
	COLOR = vec4(mix(c, tint, clamp(dim + v * 0.25, 0.0, 1.0)), 1.0);
}"""
	var r := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = _blur
	m.set_shader_parameter("lod", lod)
	m.set_shader_parameter("dim", dim)
	m.set_shader_parameter("tint", Kit.NIGHT)
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	Kit.full(r)
	return r

## A paper lantern with its flame: Kit's small one is only a shape at this size.
static func lantern(size := 56.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size * 1.35)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var u := c.size.x
		var m := Vector2(u * 0.5, c.size.y * 0.55)
		for i in 6:
			c.draw_circle(m, u * (0.75 - i * 0.08), Color(Kit.GOLD, 0.028), true, -1.0, true)
		var body := PackedVector2Array()
		for q in [[-0.16, -0.42], [0.16, -0.42], [0.31, -0.26], [0.36, 0.0], [0.29, 0.26], [0.17, 0.40], [-0.17, 0.40], [-0.29, 0.26], [-0.36, 0.0], [-0.31, -0.26]]:
			body.append(m + Vector2(q[0], q[1]) * u)
		c.draw_colored_polygon(body, Color(Kit.CORAL.lerp(Kit.GOLD, 0.55), 0.92))
		c.draw_circle(m + Vector2(0, 0.14) * u, u * 0.14, Color(1.0, 0.93, 0.70, 0.9), true, -1.0, true)
		for x in [-0.17, 0.0, 0.17]:
			c.draw_polyline([m + Vector2(x * 0.8, -0.42) * u, m + Vector2(x * 1.6, 0.0) * u, m + Vector2(x * 0.8, 0.40) * u], Color(Kit.PLUM, 0.35), 1.2, true)
		for y in [-0.45, 0.43]:
			c.draw_line(m + Vector2(-0.19, y) * u, m + Vector2(0.19, y) * u, Kit.GOLD, u * 0.07, true)
		c.draw_arc(m + Vector2(0, -0.46) * u, u * 0.13, PI, TAU, 16, Kit.GOLD, 1.6, true))
	return c

static func text(t: String, width: float, size := 22, c := Kit.CREAM, f := "body", weight := 400) -> Label:
	var l := Kit.label(t, size, c, f, weight)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

static func centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func gap(h: float, w := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func spring() -> Control:
	var c := gap(0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

## A sheet's heading: title font, a small line under it, a hairline.
static func heading(t: String, sub := "", size := 64) -> VBoxContainer:
	var v := Kit.vbox(4)
	v.add_child(centred(Kit.label(t, size, Kit.CREAM, "title")))
	if sub != "":
		v.add_child(centred(Kit.label(sub, 24, Kit.DIM, "serif_i", 500)))
	v.add_child(gap(4))
	v.add_child(hairline(420))
	return v

## A left-aligned menu line: a gold dash slides in beside it on hover.
static func item(t: String, size: int, call: Callable, width := 420.0) -> Button:
	var b := Kit.button(t, size, call, {"plain": true, "align": HORIZONTAL_ALIGNMENT_LEFT, "font": "serif", "weight": 500})
	for n in ["normal", "hover", "pressed", "focus", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 46.0
		e.content_margin_top = 4.0
		e.content_margin_bottom = 4.0
		b.add_theme_stylebox_override(n, e)
	b.custom_minimum_size.x = width
	var line := ColorRect.new()
	line.color = Kit.GOLD
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	line.offset_top = -1
	line.offset_bottom = 1
	line.offset_right = 0
	b.add_child(line)
	var on := func(v: bool) -> void:
		var tw := line.create_tween()
		tw.tween_property(line, "offset_right", 30.0 if v else 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	b.mouse_entered.connect(on.bind(true))
	b.focus_entered.connect(on.bind(true))
	b.mouse_exited.connect(on.bind(false))
	b.focus_exited.connect(on.bind(false))
	return b

## A row of words, the chosen one gold and underlined.
static func tabs(names: Array, current: int, call: Callable, size := 25) -> HBoxContainer:
	var h := Kit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in names.size():
		var b := Kit.button(names[i], size, call.bind(i), {"plain": true, "color": Kit.GOLD if i == current else Kit.DIM})
		for n in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(Kit.GOLD, 0.08 if i == current else (0.05 if n == "hover" else 0.0))
			s.set_corner_radius_all(10)
			s.border_color = Kit.GOLD
			s.border_width_bottom = 2 if i == current else 0
			s.content_margin_left = 22
			s.content_margin_right = 22
			s.content_margin_top = 8
			s.content_margin_bottom = 10
			b.add_theme_stylebox_override(n, s)
		h.add_child(b)
	return h

static func button(t: String, call: Callable, width := 220.0, size := 24) -> Button:
	var b := Kit.button(t, size, call)
	b.custom_minimum_size.x = width
	return b

static func _knob() -> ImageTexture:
	if _dot == null:
		var im := Image.create(28, 28, false, Image.FORMAT_RGBA8)
		for y in 28:
			for x in 28:
				var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(14, 14))
				var c := Kit.CREAM if d < 8.0 else Kit.GOLD
				c.a = clampf(13.0 - d, 0.0, 1.0)
				im.set_pixel(x, y, c)
		_dot = ImageTexture.create_from_image(im)
	return _dot

## A gold slider with its value beside it. `fmt` turns the number into words.
static func slider(lo: float, hi: float, step: float, value: float, fmt: Callable, call: Callable) -> HBoxContainer:
	var h := Kit.hbox(22)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(420, 32)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for k in ["slider", "grabber_area", "grabber_area_highlight"]:
		var b := Kit.box(Color(1, 1, 1, 0.12) if k == "slider" else Color(Kit.GOLD, 0.85), 3, Color(0, 0, 0, 0), 0)
		b.content_margin_top = 3
		b.content_margin_bottom = 3
		s.add_theme_stylebox_override(k, b)
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(k, _knob())
	var l := Kit.label(fmt.call(value), 23, Kit.GOLD)
	l.custom_minimum_size.x = 90
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v: float) -> void:
		l.text = fmt.call(v)
		call.call(v))
	h.add_child(s)
	h.add_child(l)
	return h

## Side by side choices, one lit.
static func choice(names: Array, current: int, call: Callable, width := 130.0) -> HBoxContainer:
	var h := Kit.hbox(8)
	var all: Array[Button] = []
	var light := func(k: int) -> void:
		for i in all.size():
			var on := i == k
			all[i].add_theme_color_override("font_color", Kit.GOLD if on else Kit.DIM)
			all[i].add_theme_stylebox_override("normal", Kit.box(Color(0.38, 0.17, 0.27, 0.92) if on else Color(0.20, 0.10, 0.19, 0.6), 12, Color(Kit.GOLD, 0.8) if on else Color(1, 1, 1, 0.08), 8))
	for i in names.size():
		var b := button(names[i], Callable(), width, 22)
		b.pressed.connect(func() -> void:
			light.call(i)
			call.call(i))
		all.append(b)
		h.add_child(b)
	light.call(current)
	return h

static func scroll(child: Control, size: Vector2) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = size
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	var bar := s.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", Kit.box(Color(1, 1, 1, 0.05), 3, Color(0, 0, 0, 0), 3))
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(k, Kit.box(Color(Kit.GOLD, 0.5), 3, Color(0, 0, 0, 0), 3))
	s.add_child(child)
	return s

## A picture cut to rounded corners.
static func rounded(tex: Texture2D, size: Vector2, radius := 16) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", Kit.box(Kit.PLUM, radius, Color(0, 0, 0, 0), 0))
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	p.custom_minimum_size = size
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.full(t)
	p.add_child(t)
	return p

## Her picture, or her initial on her colour when there is none yet.
static func portrait(id: String, size: Vector2, radius := 16) -> Control:
	var path := "res://assets/ui/face_%s.jpg" % id
	if ResourceLoader.exists(path):
		return rounded(load(path), size, radius)
	var w: Dictionary = Game.WOMEN.get(id, {})
	var c: Color = w.get("color", Kit.GOLD)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(c.darkened(0.55), radius, Color(c, 0.75), 0))
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := centred(Kit.label(str(w.get("name", id)).left(1).to_upper(), int(size.y * 0.52), c.lightened(0.35), "title"))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

## Five hearts; the current one fills with her affection.
static func hearts(id: String, size := 30.0) -> HBoxContainer:
	var h := Kit.hbox(6)
	var n: int = Game.s["hearts"][id]
	var aff: int = Game.s["aff"][id]
	for i in 5:
		var fill := 1.0 if i < n else (clampf((aff - i * 20) / 20.0, 0.0, 0.85) if i == n else 0.0)
		h.add_child(Kit.icon("heart", size, Kit.HEART, fill))
	return h

static func image(file: String) -> Texture2D:
	if file == "" or not FileAccess.file_exists(file):
		return null
	var im := Image.load_from_file(file)
	return ImageTexture.create_from_image(im) if im else null

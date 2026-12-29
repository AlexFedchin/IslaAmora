class_name Kit
extends RefCounted
## The look of every screen: colours, fonts, panels, buttons, small drawn icons.

const NIGHT := Color(0.075, 0.045, 0.085)
const PLUM := Color(0.17, 0.085, 0.16)
const GOLD := Color(0.95, 0.77, 0.47)
const CORAL := Color(1.0, 0.46, 0.42)
const CREAM := Color(0.98, 0.94, 0.88)
const DIM := Color(0.98, 0.94, 0.88, 0.58)
const FIRE := Color(1.0, 0.42, 0.30)
const HEART := Color(1.0, 0.52, 0.68)
const WIT := Color(0.42, 0.82, 0.86)
const TAG := {"fire": FIRE, "heart": HEART, "wit": WIT}
const TAGNAME := {"fire": "Bold", "heart": "Sincere", "wit": "Teasing"}

static var _f := {}

static func font(n := "body", weight := 400) -> Font:      # title, body, serif, serif_i, hand
	var k := n + str(weight)
	if not _f.has(k):
		var f: Font = load("res://assets/ui/%s.ttf" % n)
		if n != "title":
			var v := FontVariation.new()
			v.base_font = f
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
			f = v
		_f[k] = f
	return _f[k]

static func label(t: String, size := 24, c := CREAM, f := "body", weight := 400) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font(f, weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func shadow(l: Label, a := 0.7) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, a))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 8)
	return l

static func box(c := Color(0.10, 0.055, 0.11, 0.90), radius := 18, border := Color(0.95, 0.77, 0.47, 0.22), pad := 20) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0.0 else 0)
	s.set_content_margin_all(pad)
	s.anti_aliasing_size = 1.2
	return s

static func panel(c := Color(0.10, 0.055, 0.11, 0.90), radius := 18, pad := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(c, radius, Color(0.95, 0.77, 0.47, 0.22), pad))
	return p

static func button(t: String, size := 26, call := Callable(), o := {}) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", font(o.get("font", "body"), o.get("weight", 400)))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", o.get("color", CREAM))
	b.add_theme_color_override("font_hover_color", o.get("hover", GOLD))
	b.add_theme_color_override("font_focus_color", o.get("hover", GOLD))
	b.add_theme_color_override("font_pressed_color", CORAL)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.28))
	b.alignment = o.get("align", HORIZONTAL_ALIGNMENT_CENTER)
	if o.get("plain", false):
		for s in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	else:
		var pad: int = o.get("pad", 14)
		b.add_theme_stylebox_override("normal", box(Color(0.20, 0.10, 0.19, 0.78), 14, Color(1, 1, 1, 0.08), pad))
		b.add_theme_stylebox_override("hover", box(Color(0.34, 0.15, 0.25, 0.92), 14, Color(0.95, 0.77, 0.47, 0.75), pad))
		b.add_theme_stylebox_override("focus", box(Color(0.34, 0.15, 0.25, 0.92), 14, Color(0.95, 0.77, 0.47, 0.75), pad))
		b.add_theme_stylebox_override("pressed", box(Color(0.45, 0.18, 0.26, 0.95), 14, GOLD, pad))
		b.add_theme_stylebox_override("disabled", box(Color(0.12, 0.08, 0.13, 0.6), 14, Color(1, 1, 1, 0.04), pad))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			Sfx.play("ui_hover", -14.0))
	b.pressed.connect(func() -> void: Sfx.play("ui_click", -8.0))
	if call.is_valid():
		b.pressed.connect(call)
	return b

static func vbox(gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

static func hbox(gap := 10) -> HBoxContainer:
	var v := HBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Small drawn pictures: heart, fire, wit, coin, lock, letter, moon, sun, phone, pin, star, lantern.
static func icon(kind: String, size := 28.0, c := CREAM, fill := 1.0) -> Control:
	var i := Icon.new()
	i.kind = kind
	i.c = c
	i.fill = fill
	i.custom_minimum_size = Vector2(size, size)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

class Icon extends Control:
	var kind := "heart"
	var c := Color.WHITE
	var fill := 1.0:
		set(v):
			fill = v
			queue_redraw()

	static func heart(center: Vector2, r: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in 40:
			var t := TAU * i / 40.0
			p.append(center + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) * r / 17.0)
		return p

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var m := size * 0.5
		var r := s * 0.44
		match kind:
			"heart":
				var h := Icon.heart(m, r)
				draw_polyline(h + PackedVector2Array([h[0]]), Color(c, 0.75), maxf(1.0, s * 0.05), true)
				if fill >= 0.99:
					draw_colored_polygon(h, c)
				elif fill > 0.01:
					var y := lerpf(m.y + r, m.y - r, fill)
					var cut := PackedVector2Array([Vector2(-99, y), Vector2(size.x + 99, y), Vector2(size.x + 99, size.y + 99), Vector2(-99, size.y + 99)])
					for poly in Geometry2D.intersect_polygons(h, cut):
						draw_colored_polygon(poly, c)
			"fire":
				var p := PackedVector2Array()
				for q in [[0, -1], [0.18, -0.55], [0.55, -0.2], [0.62, 0.3], [0.38, 0.8], [0, 1], [-0.38, 0.8], [-0.62, 0.3], [-0.42, -0.12], [-0.2, 0.05], [-0.18, -0.5]]:
					p.append(m + Vector2(q[0], q[1]) * r)
				draw_colored_polygon(p, c)
			"wit", "star":
				var p := PackedVector2Array()
				var n := 4 if kind == "wit" else 5
				for i in n * 2:
					p.append(m + Vector2.from_angle(-PI / 2 + PI * i / n) * r * (1.0 if i % 2 == 0 else (0.30 if n == 4 else 0.45)))
				draw_colored_polygon(p, c)
			"tip":                          # something to know: an i in a ring
				draw_circle(m, r, c, false, s * 0.08, true)
				draw_circle(m + Vector2(0, -0.45) * r, s * 0.06, c, true, -1.0, true)
				draw_line(m + Vector2(0, -0.12) * r, m + Vector2(0, 0.55) * r, c, s * 0.1, true)
			"gift":                         # a box with a bow
				draw_rect(Rect2(m + Vector2(-0.75, -0.05) * r, Vector2(0.66, 0.95) * r), c)
				draw_rect(Rect2(m + Vector2(0.09, -0.05) * r, Vector2(0.66, 0.95) * r), c)
				draw_rect(Rect2(m + Vector2(-0.9, -0.42) * r, Vector2(1.8, 0.28) * r), c)
				draw_arc(m + Vector2(-0.32, -0.66) * r, r * 0.26, 0, TAU, 16, c, s * 0.07, true)
				draw_arc(m + Vector2(0.32, -0.66) * r, r * 0.26, 0, TAU, 16, c, s * 0.07, true)
			"lock":
				draw_rect(Rect2(m + Vector2(-0.6, -0.1) * r, Vector2(1.2, 1.0) * r), c)
				draw_arc(m + Vector2(0, -0.1) * r, r * 0.4, PI, TAU, 16, c, s * 0.09, true)
			"letter":
				draw_rect(Rect2(m + Vector2(-0.95, -0.62) * r, Vector2(1.9, 1.24) * r), c, false, s * 0.06)
				draw_polyline([m + Vector2(-0.95, -0.62) * r, m + Vector2(0, 0.15) * r, m + Vector2(0.95, -0.62) * r], c, s * 0.06, true)
			"sun":
				draw_circle(m, r * 0.5, c)
				for i in 8:
					var a := Vector2.from_angle(TAU * i / 8.0)
					draw_line(m + a * r * 0.68, m + a * r, c, s * 0.07, true)
			"moon":
				var p := PackedVector2Array()
				for i in 21:
					p.append(m + Vector2.from_angle(-PI * 0.62 + PI * 1.5 * i / 20.0 + PI * 0.75) * r)
				for i in 21:
					p.append(m + Vector2(0.38, -0.3) * r + Vector2.from_angle(PI * 1.28 - PI * 1.06 * i / 20.0 + PI * 0.22) * r * 0.78)
				draw_circle(m, r, c)
				draw_circle(m + Vector2(0.42, -0.25) * r, r * 0.82, Color(0.09, 0.05, 0.10))
			"phone":
				draw_rect(Rect2(m + Vector2(-0.5, -0.95) * r, Vector2(1.0, 1.9) * r), c, false, s * 0.08)
				draw_circle(m + Vector2(0, 0.72) * r, s * 0.045, c)
			"pin":
				draw_circle(m + Vector2(0, -0.25) * r, r * 0.62, c)
				draw_colored_polygon([m + Vector2(-0.5, 0.05) * r, m + Vector2(0.5, 0.05) * r, m + Vector2(0, 1.0) * r], c)
				draw_circle(m + Vector2(0, -0.25) * r, r * 0.24, Color(0.1, 0.05, 0.1))
			"lantern":
				draw_colored_polygon([m + Vector2(-0.55, -0.7) * r, m + Vector2(0.55, -0.7) * r, m + Vector2(0.4, 0.8) * r, m + Vector2(-0.4, 0.8) * r], c)
			_:
				draw_circle(m, r, c, false, s * 0.08, true)

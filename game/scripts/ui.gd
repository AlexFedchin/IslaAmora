class_name Ui
extends CanvasLayer
## What lies over the picture while playing: clock, hints, messages, talk, choices, fades.

signal picked(i: int)
signal advanced

var root: Control
var hud: Control
var black: ColorRect
var vignette: ColorRect
var clock_l: Label
var day_l: Label
var goal_l: Label
var money_l: Label
var prompt: PanelContainer
var prompt_l: Label
var dot: Control
var toasts: VBoxContainer
var talk: Control
var name_l: Label
var text_l: RichTextLabel
var more: Control
var choices: VBoxContainer
var story_l: Label
var card_box: Control
var hearts_box: HBoxContainer
var phone_dot: Control
var hidden_ui := false
var _type := 0.0
var _typing := false
var _hold := 0.0
var _heart: Control
var _time := 0.0                 # what is left of a timed choice
var _time_all := 0.0
var _cue_l: Label
var _hint_l: Label

func _init() -> void:
	layer = 10
	name = "Ui"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	root = Kit.full(Control.new())
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	vignette = Kit.full(ColorRect.new())
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float amount=0.28; uniform vec4 tint:source_color=vec4(0.06,0.01,0.05,1.0); uniform float pulse=0.0; void fragment(){ vec2 d=(UV-0.5)*vec2(1.15,1.0); float v=smoothstep(0.32,0.85,length(d)*1.18); COLOR=vec4(mix(tint.rgb,vec3(0.7,0.08,0.18),pulse), v*(amount+pulse*0.5)); }"
	vm.shader = sh
	vignette.material = vm
	root.add_child(vignette)
	_hud()
	_talk()
	black = Kit.full(ColorRect.new())
	black.color = Color(0.02, 0.01, 0.02, 0.0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)
	card_box = Kit.full(Control.new())
	card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card_box)

# --------------------------------------------------------------------- hud
func _hud() -> void:
	hud = Kit.full(Control.new())
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	var top := Kit.vbox(0)
	top.position = Vector2(44, 32)
	hud.add_child(top)
	clock_l = Kit.shadow(Kit.label("09:00", 46, Kit.CREAM, "serif", 500))
	top.add_child(clock_l)
	day_l = Kit.shadow(Kit.label("Day 1", 22, Kit.GOLD, "body", 400))
	top.add_child(day_l)
	var sp := Control.new()
	sp.custom_minimum_size.y = 14
	top.add_child(sp)
	goal_l = Kit.shadow(Kit.label("", 21, Kit.CREAM, "body", 400))
	goal_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_l.custom_minimum_size.x = 430
	top.add_child(goal_l)
	var right := Kit.hbox(8)
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -330
	right.offset_right = -44
	right.offset_top = 40
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(Kit.icon("coin", 24, Kit.GOLD))
	money_l = Kit.shadow(Kit.label("0", 24, Kit.CREAM, "body", 500))
	right.add_child(money_l)
	hud.add_child(right)
	phone_dot = Kit.hbox(8)
	phone_dot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	phone_dot.offset_left = -300
	phone_dot.offset_right = -44
	phone_dot.offset_top = -74
	phone_dot.offset_bottom = -38
	(phone_dot as HBoxContainer).alignment = BoxContainer.ALIGNMENT_END
	phone_dot.add_child(Kit.icon("letter", 26, Kit.CORAL))
	phone_dot.add_child(Kit.shadow(Kit.label("New message   Tab", 21, Kit.CREAM)))
	phone_dot.visible = false
	hud.add_child(phone_dot)
	dot = Control.new()
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.draw.connect(func() -> void:
		dot.draw_circle(Vector2.ZERO, 3.2, Color(0, 0, 0, 0.35), true, -1.0, true)
		dot.draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 1, 0.8), true, -1.0, true))
	hud.add_child(dot)
	prompt = Kit.panel(Color(0.10, 0.055, 0.11, 0.72), 26, 0)
	(prompt.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 22
	(prompt.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 26
	(prompt.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = 8
	(prompt.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_bottom = 10
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.offset_top = 92
	prompt_l = Kit.label("", 24)
	prompt.add_child(prompt_l)
	prompt.visible = false
	hud.add_child(prompt)
	toasts = Kit.vbox(10)
	toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	toasts.offset_left = -520
	toasts.offset_right = -40
	toasts.offset_top = -260
	toasts.offset_bottom = 200
	root.add_child(toasts)

func toast(t: String, icon := "star", c := Kit.GOLD, sound := "") -> void:
	var p := Kit.panel(Color(0.10, 0.055, 0.11, 0.84), 16, 14)
	var h := Kit.hbox(12)
	h.add_child(Kit.icon(icon, 28, c))
	var l := Kit.label(t, 21)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 380
	h.add_child(l)
	p.add_child(h)
	p.modulate.a = 0.0
	toasts.add_child(p)
	while toasts.get_child_count() > 5:
		toasts.get_child(0).free()
	if sound != "":
		Sfx.play(sound, -6.0)
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.3)
	tw.tween_interval(4.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.7)
	tw.tween_callback(p.queue_free)

## Hearts rise when somebody likes you more.
func hearts(who: String, n: int) -> void:
	if n == 0:
		return
	for i in clampi(absi(n), 1, 7):
		var h := Kit.icon("heart", randf_range(26, 48), Kit.HEART if n > 0 else Color(0.45, 0.45, 0.55))
		var s := root.size
		h.position = Vector2(s.x * 0.5 + randf_range(-200, 200), s.y * 0.60 + randf_range(-20, 60))
		h.modulate.a = 0.0
		root.add_child(h)
		var tw := h.create_tween()
		tw.tween_interval(i * 0.09)
		tw.tween_property(h, "modulate:a", 0.95, 0.15)
		tw.parallel().tween_property(h, "position:y", h.position.y - (randf_range(170, 320) if n > 0 else -120.0), 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_property(h, "modulate:a", 0.0, 0.4)
		tw.tween_callback(h.queue_free)
	Sfx.play("heart_up" if n > 0 else "heart_down", -9.0)

func _process(dt: float) -> void:
	if _cap:
		_cap_t -= dt
		_cap.modulate.a = move_toward(_cap.modulate.a, 1.0 if _cap_t > 0.0 and Game.mode == "play" else 0.0, dt * 4.0)
	hud.visible = Game.mode == "play" and not hidden_ui
	if hud.visible:
		var h: float = Game.s.get("hour", 9.0)
		clock_l.text = "%02d:%02d" % [int(h) % 24, int(fposmod(h, 1.0) * 60.0) / 10 * 10]
		day_l.text = "Day %d  ·  %s" % [Game.s.get("day", 1), Game.part_of_day()]
		money_l.text = str(Game.s.get("money", 0))
		goal_l.text = Game.goal()
		var t: Dictionary = Game.player.target if Game.player else {}
		prompt.visible = not t.is_empty()
		if prompt.visible:
			prompt_l.text = Pad.key("E") + "   " + str(t["text"])
		phone_dot.visible = Game.unread() > 0
	if _time > 0.0 and Game.mode != "menu" and not get_tree().paused:
		_time -= dt
		for c in choices.get_children():         # she's waiting: they fade as it runs out
			if _time < _time_all * 0.5:
				(c as Control).modulate.a = clampf(0.35 + 1.3 * _time / _time_all, 0.0, 1.0)
		for c in root.get_children():
			if _time_all > 0.0 and c is Control and c.get_child_count() == 0:
				(c as Control).queue_redraw()
		if _time <= 0.0:
			picked.emit(-1)
	if _typing:
		_type += dt * 46.0 * float(Settings.v["text_speed"])
		text_l.visible_characters = int(_type)
		if text_l.visible_characters >= text_l.get_total_character_count():
			_typing = false
			text_l.visible_characters = -1
	more.visible = talk.visible and not _typing and choices.get_child_count() == 0
	more.modulate.a = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	if _hold > 0.0 and talk.visible and Game.mode != "menu":
		_hold -= dt
		if _hold <= 0.0 and Settings.v["auto"]:
			advanced.emit()

func _unhandled_input(e: InputEvent) -> void:
	if Game.mode == "menu" or not (talk.visible or story_l.visible or choices.get_child_count() > 0):
		return
	if choices.get_child_count() > 0:
		if e is InputEventKey and e.pressed and not e.echo:
			var n: int = (e as InputEventKey).keycode - KEY_1
			if n >= 0 and n < choices.get_child_count() and not (choices.get_child(n) as Button).disabled:
				(choices.get_child(n) as Button).pressed.emit()
				get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("next"):
		get_viewport().set_input_as_handled()
		if _typing:
			_typing = false
			text_l.visible_characters = -1
		else:
			advanced.emit()

# -------------------------------------------------------------------- talk
func _talk() -> void:
	talk = Kit.full(Control.new())
	talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk.visible = false
	root.add_child(talk)
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.05, 0.02, 0.06, 0.0))
	gr.set_color(1, Color(0.05, 0.02, 0.06, 0.93))
	gr.add_point(0.45, Color(0.05, 0.02, 0.06, 0.52))
	g.gradient = gr
	shade.texture = g
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -400
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk.add_child(shade)
	var v := Kit.vbox(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	v.offset_left = 0
	v.offset_right = 0
	v.offset_top = -232
	v.offset_bottom = -44
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk.add_child(v)
	name_l = Kit.shadow(Kit.label("", 40, Kit.GOLD, "title"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(c)
	text_l = RichTextLabel.new()
	text_l.bbcode_enabled = false
	text_l.fit_content = true
	text_l.scroll_active = false
	text_l.custom_minimum_size = Vector2(1080, 90)
	text_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_l.add_theme_color_override("default_color", Kit.CREAM)
	text_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	text_l.add_theme_constant_override("shadow_offset_y", 2)
	text_l.add_theme_constant_override("line_separation", 2)
	c.add_child(text_l)
	more = Kit.icon("lantern", 16, Kit.GOLD)
	more.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	more.offset_top = -40
	more.offset_left = -8
	talk.add_child(more)
	choices = Kit.vbox(12)
	choices.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	choices.grow_vertical = Control.GROW_DIRECTION_BOTH
	choices.offset_left = -720
	choices.offset_right = -70
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(choices)
	story_l = Kit.shadow(Kit.label("", 34, Kit.CREAM, "serif_i", 500))
	story_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	story_l.offset_top = -190
	story_l.offset_bottom = -70
	story_l.offset_left = 380
	story_l.offset_right = -380
	story_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_l.visible = false
	root.add_child(story_l)

func say(who: String, c: Color, text: String, len: float) -> void:
	story_l.visible = false
	talk.visible = true
	name_l.text = who
	name_l.add_theme_color_override("font_color", c)
	text_l.add_theme_font_override("normal_font", Kit.font("serif", 500))
	text_l.add_theme_font_size_override("normal_font_size", int(34 * float(Settings.v["subtitle_size"])))
	text_l.text = text
	_type = 0.0
	_typing = true
	text_l.visible_characters = 0
	if len > 0.5:                      # letters keep pace with the voice
		_type = 0.0
	_hold = maxf(len + 0.6, 1.2 + text.length() * 0.05)
	if Game.story.fast:
		await get_tree().process_frame
		talk.visible = false
		return
	await advanced
	talk.visible = false

## What somebody says in passing: small, at the bottom, gone by itself.
var _cap: RichTextLabel
var _cap_t := 0.0
func caption(who: String, c: Color, text: String, time: float) -> void:
	if _cap == null:
		_cap = RichTextLabel.new()
		_cap.bbcode_enabled = true
		_cap.fit_content = true
		_cap.scroll_active = false
		_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_cap.offset_left = 420
		_cap.offset_right = -420
		_cap.offset_top = -150
		_cap.offset_bottom = -60
		_cap.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_cap.add_theme_font_override("normal_font", Kit.font("serif", 500))
		_cap.add_theme_constant_override("shadow_offset_x", 1)
		_cap.add_theme_constant_override("shadow_offset_y", 2)
		_cap.add_theme_constant_override("shadow_outline_size", 6)
		_cap.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		root.add_child(_cap)
	_cap.add_theme_font_size_override("normal_font_size", int(27 * float(Settings.v["subtitle_size"])))
	_cap.text = "[center][color=#%s]%s[/color]  %s[/center]" % [c.to_html(false), who, text] if text != "" else ""
	_cap_t = time

func narrate(text: String) -> void:
	talk.visible = false
	story_l.text = text
	story_l.visible = true
	story_l.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(story_l, "modulate:a", 1.0, 0.5)
	if Game.story.fast:
		await get_tree().process_frame
	else:
		await advanced
	story_l.visible = false

## What to do right now, at the bottom: "" takes it away.
func hint(t: String) -> void:
	if _hint_l == null:
		_hint_l = Kit.shadow(Kit.label("", 27, Kit.CREAM, "serif_i", 500))
		_hint_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_hint_l.offset_top = -236
		_hint_l.offset_bottom = -186
		_hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(_hint_l)
	if Pad.used:
		t = t.replace("  E  ", "  A  ").replace("  S  ", "  left stick back  ")
	_hint_l.text = t
	_hint_l.visible = t != ""

## `secs`: how long she waits; then it returns -1. `cue`: something you notice about her, over the choices.
func choose(options: Array, secs := 0.0, cue := "") -> int:
	if Game.story.fast:
		await get_tree().process_frame
		if secs > 0.0 and randf() < 0.2:
			return -1
		var ok := []
		for i in options.size():
			if not options[i].get("locked", false):
				ok.append(i)
		return ok[randi() % ok.size()]
	if cue != "":
		_cue_l = Kit.shadow(Kit.label(cue, 25, Kit.GOLD, "serif_i", 500))
		_cue_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cue_l.custom_minimum_size.x = 650
	for i in options.size():
		choices.add_child(_choice(i, options[i]))
	if cue != "":
		_place_cue()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Pad.used:
		for b: Button in choices.get_children():
			if not b.disabled:
				b.grab_focus.call_deferred()
				break
	_time = secs
	_time_all = secs
	var bar: Control = null
	if secs > 0.0:
		bar = _clock_bar()
	var i: int = await picked
	_time = 0.0
	if bar:
		bar.queue_free()
	if _cue_l:
		_cue_l.queue_free()
		_cue_l = null
	for c in choices.get_children():         # one of them is still being pressed: it can't be freed yet
		choices.remove_child(c)
		c.queue_free()
	if Game.mode != "menu":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return i

func _choice(i: int, o: Dictionary) -> Button:
	var tag: String = o.get("tag", "")
	var c: Color = Kit.TAG.get(tag, Kit.CREAM)
	var gold: bool = o.get("need", 0) > 0
	var b := Kit.button("", 24, func() -> void: picked.emit(i))
	b.disabled = o.get("locked", false)
	b.custom_minimum_size = Vector2(650, 0)
	var h := Kit.hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.full(h)
	h.offset_left = 20
	h.offset_right = -20
	h.add_child(Kit.icon("lock" if b.disabled else (tag if tag != "" else "dot"), 26, Kit.GOLD if gold else c) if tag != "" or b.disabled else _pad())
	var l := Kit.label(o["text"], 24, Color(Kit.CREAM, 0.4) if b.disabled else (Kit.GOLD if gold else Kit.CREAM), "body", 400)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	if tag != "":
		var t: String = Kit.TAGNAME[tag] + ((" %d" % o["need"]) if gold else "")
		var q := Kit.label(t, 17, Color(c, 0.85))
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(q)
	b.add_child(h)
	b.custom_minimum_size.y = 66 if (o["text"] as String).length() < 52 else 94
	b.modulate.a = 0.0
	var tw := b.create_tween()
	tw.tween_interval(0.06 * i)
	tw.tween_property(b, "modulate:a", 1.0, 0.22)
	return b

## A line that burns down under the choices.
func _clock_bar() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	c.offset_left = -720
	c.offset_right = -70
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var y := choices.size.y * 0.5 + 20.0
		var k := clampf(_time / _time_all, 0.0, 1.0)
		c.draw_line(Vector2(0, y), Vector2(650, y), Color(1, 1, 1, 0.16), 4.0, true)
		c.draw_line(Vector2(0, y), Vector2(650 * k, y), Kit.CORAL.lerp(Kit.GOLD, k), 5.0, true)
		c.draw_circle(Vector2(650 * k, y), 6.0 + 1.5 * sin(_time * 9.0), Kit.GOLD, true, -1.0, true))
	root.add_child(c)
	return c

func _place_cue() -> void:
	root.add_child(_cue_l)
	_cue_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_cue_l.offset_left = -720
	_cue_l.offset_right = -70
	_cue_l.modulate.a = 0.0
	await get_tree().process_frame
	if _cue_l:
		var y := -choices.size.y * 0.5 - 24.0
		_cue_l.offset_bottom = y
		_cue_l.offset_top = y - _cue_l.get_combined_minimum_size().y
		_cue_l.create_tween().tween_property(_cue_l, "modulate:a", 1.0, 0.4)

func _pad() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(26, 26)
	return c

# -------------------------------------------------------------- over it all
func fade(out: bool, time := 0.8) -> void:
	var tw := create_tween()
	tw.tween_property(black, "color:a", 1.0 if out else 0.0, 0.02 if Game.story.fast else time)
	await tw.finished

func pulse(v: float) -> void:
	(vignette.material as ShaderMaterial).set_shader_parameter("pulse", v)

## A big title in the middle: a new day, an ending.
func card(big: String, small: String, time := 3.4) -> void:
	for c in card_box.get_children():
		c.queue_free()
	var v := Kit.vbox(6)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	var a := Kit.shadow(Kit.label(big, 92, Kit.CREAM, "title"))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	if small != "":
		var b := Kit.shadow(Kit.label(small, 34, Kit.GOLD, "serif_i", 500))
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
	v.modulate.a = 0.0
	card_box.add_child(v)
	if Game.story.fast:
		time = 0.05
	var tw := v.create_tween()
	tw.tween_property(v, "modulate:a", 1.0, minf(0.9, time))
	tw.tween_interval(time)
	tw.tween_property(v, "modulate:a", 0.0, minf(0.9, time))
	await tw.finished
	v.queue_free()

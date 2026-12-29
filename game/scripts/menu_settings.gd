class_name MenuSettings
extends RefCounted
## The options sheet: Graphics, Sound, Game, Testing.

const TABS := ["Graphics", "Sound", "Game", "Testing"]

static func build(menu: Menu, tab := 0) -> Control:
	var panel := MenuKit.glass(40)
	var v := Kit.vbox(18)
	panel.add_child(v)
	v.add_child(MenuKit.heading("Settings"))
	var body := Kit.vbox(16)
	body.custom_minimum_size = Vector2(940, 560)
	var bar := CenterContainer.new()
	v.add_child(bar)
	v.add_child(MenuKit.gap(4))
	v.add_child(body)
	var pages := {}
	pages["show"] = func(i: int) -> void:
		for c in bar.get_children() + body.get_children():
			c.get_parent().remove_child(c)
			c.queue_free()
		bar.add_child(MenuKit.tabs(TABS, i, pages["show"]))
		_page(body, i)
	pages["show"].call(tab)
	var back := CenterContainer.new()
	back.add_child(MenuKit.button("Back", menu.back))
	v.add_child(back)
	return panel

static func _row(body: VBoxContainer, name: String, c: Control) -> void:
	var h := Kit.hbox(24)
	var l := Kit.label(name, 25)
	l.custom_minimum_size = Vector2(300, 46)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(MenuKit.gap(0, 30))
	h.add_child(l)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	body.add_child(h)

static func _slide(body: VBoxContainer, name: String, key: String, lo: float, hi: float, step: float, fmt: Callable) -> void:
	_row(body, name, MenuKit.slider(lo, hi, step, float(Settings.v[key]), fmt, func(x: float) -> void: Settings.put(key, x)))

static func _switch(body: VBoxContainer, name: String, key: String) -> void:
	_row(body, name, MenuKit.choice(["Off", "On"], int(bool(Settings.v[key])), func(i: int) -> void: Settings.put(key, i == 1)))

static func _page(body: VBoxContainer, i: int) -> void:
	var pct := func(x: float) -> String: return "%d%%" % roundi(x * 100.0)
	var times := func(x: float) -> String: return "×%.1f" % x
	match i:
		0:
			_row(body, "Quality", MenuKit.choice(["Low", "Medium", "High", "Ultra"], int(Settings.v["quality"]), func(q: int) -> void: Settings.put("quality", q)))
			_slide(body, "Resolution scale", "scale", 0.5, 1.0, 0.05, pct)
			_switch(body, "Fullscreen", "fullscreen")
			_switch(body, "Vertical sync", "vsync")
			_slide(body, "Field of view", "fov", 60.0, 100.0, 1.0, func(x: float) -> String: return "%d°" % int(x))
		1:
			for k in [["Master", "master"], ["Music", "music"], ["Voices", "voice"], ["Effects", "sfx"], ["Ambience", "ambience"]]:
				_slide(body, k[0], k[1], 0.0, 1.0, 0.01, pct)
		2:
			_slide(body, "Mouse speed", "mouse", 0.2, 3.0, 0.1, times)
			_switch(body, "Invert look", "invert")
			_switch(body, "Hints", "hints")
			_switch(body, "Head bob", "bob")
			_switch(body, "Clock on some answers", "timed")
			_switch(body, "Controller vibration", "rumble")
			_slide(body, "Text speed", "text_speed", 0.5, 3.0, 0.1, times)
			_switch(body, "Auto-advance dialogue", "auto")
			_slide(body, "Subtitle size", "subtitle_size", 0.8, 1.4, 0.05, pct)
		3:
			_switch(body, "Play log", "log")
			body.add_child(MenuKit.text("Writes down what happens while you play, with small pictures, into the folder “logs/plays” of the game on this computer. Nothing is sent anywhere.", 860, 20, Kit.DIM))
			body.add_child(MenuKit.gap(6))
			_switch(body, "Developer mode (F3 to fly)", "dev")

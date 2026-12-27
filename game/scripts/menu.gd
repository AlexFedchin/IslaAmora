class_name Menu
extends CanvasLayer
## Loading, title, pause, saves, settings, the phone, the kiosk, credits.
## Screens are stacked: the newest one is on top and Esc takes it away. The sheets are in menu_*.gd.

const TIPS := [
	"A gift she loves is worth three that she merely likes.",
	"Hearts fill only after her heart scene. The phone tells you where and when.",
	"One flirt a day counts in full. Make it a good one.",
	"Bold, sincere, teasing: the way you answer shapes your charm.",
	"Some things only happen after dark.",
	"Shells on the morning beach can be sold at the kiosk.",
	"A no is an answer. Pushing only costs you.",
	"Old letters are hiding around the island. Somebody should read them.",
]
## Title flights: hour, seconds, camera from, to, looking at (from, to).
const FLIGHTS := [
	[18.6, 15.0, Vector3(9.0, 12.4, 3.0), Vector3(3.0, 11.6, 6.5), Vector3(-10, 8.6, 30), Vector3(-14, 8.6, 30)],
	[9.0, 14.0, Vector3(44, 3.6, 78), Vector3(30, 3.2, 76), Vector3(6, 2.4, 62), Vector3(-6, 2.4, 62)],
	[12.0, 14.0, Vector3(-54, 13.0, -66), Vector3(-60, 12.2, -70), Vector3(-63, 10.8, -91), Vector3(-63, 11.2, -91)],
	[19.0, 15.0, Vector3(-68, 4.6, 86), Vector3(-71, 3.8, 98), Vector3(-80, 2.0, 118), Vector3(-84, 2.2, 126)],
	[21.0, 15.0, Vector3(17, 12.8, 25), Vector3(8, 12.2, 27), Vector3(-6, 10.2, 4), Vector3(-6, 10.2, 4)],
]

var root: Control
var cam: Camera3D                    # the title's own eye
var test_saves := {}                 # pictures only: saves that are not on disk
var test_endings: Array = []
var _stack: Array[Control] = []
var _load: Control
var _load_bar: ColorRect
var _load_text: Label
var _cut: ColorRect                  # black between two title flights
var _flight := -1
var _t := 0.0
var _busy := false                   # something is fading away: no more clicks
var _roll: Control                   # the credits column while it runs
var _roll_y := 0.0
var _roll_after := false

func _init() -> void:
	layer = 20
	name = "Menu"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	root = Kit.full(Control.new())
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_cut = ColorRect.new()
	_cut.color = Color(0.02, 0.01, 0.02)
	_cut.modulate.a = 0.0
	_cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(Kit.full(_cut))
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 4000.0
	add_child(cam)

# --------------------------------------------------------------- the stack
## A full-screen layer of its own. `back`: what Esc does there.
func _screen(back_call := Callable(), over := false) -> Control:
	var c := Kit.full(Control.new())
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.set_meta("back", back_call if back_call.is_valid() else back)
	if not over and not _stack.is_empty():
		_stack.back().visible = false
	root.add_child(c)
	_stack.append(c)
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.28)
	Sfx.play("ui_open", -12.0)
	return c

## A sheet in the middle of its screen, rising a little as it appears.
func _sheet(panel: Control, dim := 0.55, back_call := Callable(), over := false) -> Control:
	var c := _screen(back_call, over)
	c.add_child(MenuKit.backdrop(dim))
	var mid := CenterContainer.new()
	mid.add_child(panel)
	c.add_child(Kit.full(mid))
	mid.offset_top = 24.0
	mid.offset_bottom = 24.0
	var tw := mid.create_tween().set_parallel()
	tw.tween_property(mid, "offset_top", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mid, "offset_bottom", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return c

func _drop(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.16)
	tw.tween_callback(c.queue_free)

## Take the top screen away. The last one of a pause, phone or kiosk hands the game back.
var _from := "play"                  # what the pause interrupted

func back() -> void:
	if _stack.is_empty():
		return
	Sfx.play("ui_close", -12.0)
	_drop(_stack.pop_back())
	if not _stack.is_empty():
		_stack.back().visible = true
	elif Game.mode == "menu":
		_resume()

func _clear() -> void:
	for c in _stack:
		c.queue_free()
	_stack.clear()
	_roll = null

func _resume() -> void:
	get_tree().paused = false
	await get_tree().process_frame      # the press that closed us must not also be a "use" in the game
	await get_tree().process_frame
	if _stack.is_empty() and Game.mode == "menu":
		Game.set_mode(_from)
		if _from == "talk" and Game.ui.choices.get_child_count() > 0:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_from = "play"

func hide_all() -> void:
	_clear()
	_stop_loading()
	_stop_title()
	_cut.modulate.a = 0.0
	_busy = false
	get_tree().paused = false

# --------------------------------------------------------------- loading
func loading(p: float, text: String) -> void:
	if _load == null:
		_load = Kit.full(Control.new())
		var bg := ColorRect.new()
		bg.color = Color(0.05, 0.03, 0.065)
		_load.add_child(Kit.full(bg))
		var mid := CenterContainer.new()
		_load.add_child(Kit.full(mid))
		var v := Kit.vbox(22)
		mid.add_child(v)
		var moon := CenterContainer.new()
		moon.add_child(MenuKit.lantern(72.0))
		v.add_child(moon)
		v.add_child(MenuKit.centred(Kit.label("ISLA AMORA", 130, Kit.CREAM, "title")))
		v.add_child(MenuKit.gap(14))
		var track := ColorRect.new()
		track.color = Color(1, 1, 1, 0.12)
		track.custom_minimum_size = Vector2(620, 2)
		track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_load_bar = ColorRect.new()
		_load_bar.color = Kit.GOLD
		_load_bar.size = Vector2(0, 2)
		track.add_child(_load_bar)
		v.add_child(track)
		_load_text = MenuKit.centred(Kit.label("", 24, Kit.DIM, "serif_i", 500))
		v.add_child(_load_text)
		var tip := MenuKit.centred(Kit.label(TIPS.pick_random(), 22, Color(Kit.GOLD, 0.8)))
		_load.add_child(tip)
		tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		tip.offset_top = -110
		tip.offset_bottom = -70
		root.add_child(_load)
	_load_text.text = text
	_load_bar.create_tween().tween_property(_load_bar, "size:x", 620.0 * clampf(p, 0.0, 1.0), 0.25)

func _stop_loading() -> void:
	if _load:
		_load.queue_free()
		_load = null

# --------------------------------------------------------------- title
func title() -> void:
	_clear()
	get_tree().paused = false
	_busy = false
	Game.set_mode("title")
	if Game.ui:
		Game.ui.talk.visible = false
		Game.ui.story_l.visible = false
	for w: Node3D in Game.women.values():
		w.visible = false
	if Game.world:
		Game.world.set_storm(0.0, true)
		Game.world.power = true
		Game.world.shower = 0.0
	Sfx.hold = "title"
	Sfx.music("title")
	_next_flight(0)
	cam.make_current()
	var c := _screen(func() -> void: pass)
	c.add_child(MenuKit.shade(1050.0, 0.90))
	var v := Kit.vbox(8)
	c.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 120
	v.offset_right = 900
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(Kit.shadow(Kit.label("Isla Amora", 150, Kit.CREAM, "title")))
	v.add_child(MenuKit.hairline(640, true))
	v.add_child(MenuKit.gap(10))
	v.add_child(Kit.shadow(Kit.label("Seven days, six women, one Lantern Night.", 36, Kit.GOLD, "serif_i", 500)))
	v.add_child(MenuKit.gap(44))
	var items := []
	var newest := _newest()
	if newest >= 0:
		items.append(["Continue", func() -> void: _start(Game.load_game.bind(newest))])
	items.append_array([["New Game", _ask_new], ["Load", _load_screen], ["Memories & Endings", _endings], ["Settings", _settings], ["Credits", credits.bind(false)],
		["Quit", func() -> void: Game.leave()]])
	var first: Button
	for i in items.size():
		var b := MenuKit.item(items[i][0], 36, items[i][1])
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
		first = first if first else b
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(0.25 + 0.07 * i)
		tw.tween_property(b, "modulate:a", 1.0, 0.4)
	_pad_focus(first)

## With a pad there is no pointer: somebody has to hold the focus.
func _pad_focus(b: Button) -> void:
	if b and not Input.get_connected_joypads().is_empty():
		b.grab_focus.call_deferred()

func _next_flight(i: int) -> void:
	_flight = i % FLIGHTS.size()
	_t = 0.0
	if Game.world:
		Game.set_hour(FLIGHTS[_flight][0])
	_fly()

func _fly() -> void:
	var f: Array = FLIGHTS[_flight]
	var k := clampf(_t / float(f[1]), 0.0, 1.0)
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.5)
	cam.look_at_from_position((f[2] as Vector3).lerp(f[3], k), (f[4] as Vector3).lerp(f[5], k))

func _stop_title() -> void:
	_flight = -1
	if cam.current and Game.player:
		Game.player.cam.make_current()

func _peek(n: int) -> Dictionary:
	return test_saves.get(n, {}) if Game.test else Game.peek(n)

func _newest() -> int:
	var best := -1
	var at := ""
	for n in 4:
		var d := _peek(n)
		if not d.is_empty() and str(d.get("saved", "")) >= at:
			at = str(d.get("saved", ""))
			best = n
	return best

## Through black into the game: from the title or out of a pause.
func _start(go: Callable) -> void:
	if _busy:
		return
	_busy = true
	var cover := ColorRect.new()
	cover.color = Color(0.02, 0.01, 0.02)
	cover.modulate.a = 0.0
	root.add_child(Kit.full(cover))
	var tw := cover.create_tween()
	tw.tween_property(cover, "modulate:a", 1.0, 0.6)
	await tw.finished
	_clear()
	_stop_title()
	get_tree().paused = false
	Game.player.cam.make_current()
	Game.ui.black.color.a = 1.0        # the game's own black takes over, so nothing flashes
	cover.queue_free()
	Sfx.hold = ""
	_busy = false
	await go.call()

func _ask_new() -> void:
	_dialog("Before we begin", "Everyone in this story is an adult, and so should you be. Flirting, romance and a lot of moonlight; nothing explicit.",
		"Begin", func() -> void: _start(Game.new_game))

## A small question over whatever is there.
func _dialog(head: String, text: String, yes: String, call: Callable) -> void:
	var p := MenuKit.glass(44, 0.96)
	var v := Kit.vbox(24)
	p.add_child(v)
	v.add_child(MenuKit.heading(head, "", 50))
	v.add_child(MenuKit.centred(MenuKit.text(text, 640, 28, Kit.CREAM, "serif", 500)))
	var h := Kit.hbox(20)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var ok := MenuKit.button(yes, func() -> void:
		if _busy:
			return
		back()
		call.call())
	h.add_child(ok)
	h.add_child(MenuKit.button("Back", back))
	v.add_child(h)
	_sheet(p, 0.6, Callable(), true)
	_pad_focus(ok)

# --------------------------------------------------------------- pause
func pause() -> void:
	if not Game.mode in ["play", "talk"] or not _stack.is_empty():
		return
	_from = Game.mode
	var scene: bool = _from == "talk" or Game.player.riding or not Game.heat.searching.is_empty()          # in the middle of a scene there is nothing to save or load
	Game.set_mode("menu")
	get_tree().paused = true
	var c := _screen()
	c.add_child(MenuKit.backdrop(0.42))
	c.add_child(MenuKit.shade(900.0, 0.80))
	var v := Kit.vbox(4)
	c.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 120
	v.offset_right = 800
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(Kit.label("Paused", 110, Kit.CREAM, "title"))
	v.add_child(MenuKit.hairline(460, true))
	v.add_child(MenuKit.gap(8))
	v.add_child(Kit.label("Day %d  ·  %s. The island will wait." % [Game.s["day"], Game.part_of_day()], 27, Kit.GOLD, "serif_i", 500))
	v.add_child(MenuKit.gap(36))
	var first: Button
	for q in [["Resume", back], ["Save", _save_screen], ["Load", _load_screen], ["Settings", _settings], ["Controls", _controls],
			["Quit to title", _ask_title], ["Quit game", func() -> void:
				_dialog("Leave the island?", "You'll be back just before this scene." if scene else "The game is saved to the autosave slot first.", "Quit", func() -> void:
					if not scene:
						Game.save_game(0)
					Game.leave())]]:
		if scene and q[0] in ["Save", "Load", "Quit to title"]:
			continue
		var b := MenuKit.item(q[0], 36, q[1])
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
		first = first if first else b
	_pad_focus(first)

func _ask_title() -> void:
	_dialog("Back to the title?", "The game is saved to the autosave slot first.", "To title", func() -> void:
		Game.save_game(0)
		title())

func _controls() -> void:
	var p := MenuKit.glass(44)
	var v := Kit.vbox(20)
	p.add_child(v)
	v.add_child(MenuKit.heading("Controls"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 60)
	g.add_theme_constant_override("v_separation", 14)
	for q in [["W A S D  /  arrows", "Walk"], ["Mouse", "Look around"], ["Shift", "Run"], ["Space", "Jump, swim up"], ["E", "Talk, use, pick up"],
			["Space  /  Enter  /  click", "Next line"], ["1 to 9", "Pick an answer"], ["Tab", "Your phone"], ["P", "Keep a photo"], ["Esc", "Pause, back"], ["F8", "Report a problem"]]:
		var k := Kit.label(q[0], 25, Kit.GOLD, "body", 600)
		k.custom_minimum_size.x = 340
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(k)
		var l := Kit.label(q[1], 25)
		l.custom_minimum_size.x = 340
		g.add_child(l)
	v.add_child(g)
	var h := CenterContainer.new()
	h.add_child(MenuKit.button("Back", back))
	v.add_child(h)
	_sheet(p)

# --------------------------------------------------------------- saves
func _load_screen() -> void:
	_slots(false)

func _save_screen() -> void:
	_slots(true)

func _slots(saving: bool, note := "") -> void:
	var p := MenuKit.glass(40)
	var v := Kit.vbox(16)
	p.add_child(v)
	v.add_child(MenuKit.heading("Save" if saving else "Load", note if note != "" else ("Keep this moment" if saving else "Pick up where you left off")))
	for n in range(1 if saving else 0, 4):
		var d := _peek(n)
		var b := Kit.button("", 24, func() -> void: _slot(saving, n, d), {"pad": 0})
		b.custom_minimum_size = Vector2(860, 112)
		b.disabled = d.is_empty() and not saving
		var h := Kit.hbox(24)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(Kit.full(h))
		h.offset_left = 30
		h.offset_right = -30
		var name_ := Kit.label("Autosave" if n == 0 else "Slot %d" % n, 34, Kit.DIM if d.is_empty() else Kit.GOLD, "title")
		name_.custom_minimum_size.x = 200
		name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(name_)
		if d.is_empty():
			var e := Kit.label("Empty", 26, Kit.DIM, "serif_i", 500)
			e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(e)
		else:
			var t := Kit.vbox(2)
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var hour := float(d.get("hour", 9.0))
			t.add_child(Kit.label("Day %d  ·  %02d:%02d" % [int(d.get("day", 1)), int(hour) % 24, int(fposmod(hour, 1.0) * 6.0) * 10], 30, Kit.CREAM, "serif", 600))
			t.add_child(Kit.label("Saved %s" % d.get("saved", ""), 18, Kit.DIM))
			h.add_child(t)
			h.add_child(MenuKit.spring())
			var total := 0
			for x in (d.get("hearts", {}) as Dictionary).values():
				total += int(x)
			var heart := Kit.icon("heart", 34, Kit.HEART)
			heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(heart)
			var num := Kit.label(str(total), 34, Kit.CREAM, "serif", 600)
			num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(num)
		v.add_child(b)
	var bk := CenterContainer.new()
	bk.add_child(MenuKit.button("Back", back))
	v.add_child(bk)
	_sheet(p)

func _slot(saving: bool, n: int, d: Dictionary) -> void:
	if not saving:
		_start(Game.load_game.bind(n))
		return
	var write := func() -> void:
		Game.save_game(n)
		_drop(_stack.pop_back())
		_slots(true, "Saved to slot %d" % n)
	if d.is_empty():
		write.call()
	else:
		_dialog("Overwrite slot %d?" % n, "What is in it now will be gone.", "Overwrite", write)

# --------------------------------------------------------------- sheets
func _settings(tab := 0) -> void:
	_sheet(MenuSettings.build(self, tab))

func _endings() -> void:
	_sheet(MenuPages.endings(self, test_endings if Game.test else Game.endings_seen()), 0.6)

func shop() -> void:
	if Game.mode != "play":
		return
	Game.set_mode("menu")
	_sheet(MenuPages.shop(self), 0.45)

func phone(tab := 0) -> void:
	if Game.mode != "play" or not _stack.is_empty():
		return
	Game.set_mode("menu")
	var c := _screen()
	c.add_child(MenuKit.backdrop(0.30, 2.0))
	var p := MenuPhone.new(self, tab)
	c.add_child(p)
	c.set_meta("phone", p)
	# held a little to the right, and it slides up like something lifted
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sz := p.get_combined_minimum_size()
	var x := -sz.x * 0.5 + minf(160.0, maxf(0.0, (root.size.x - sz.x) * 0.5 - 40.0))
	p.offset_left = x
	p.offset_right = x + sz.x
	p.offset_top = -sz.y * 0.5 + 60.0
	p.offset_bottom = sz.y * 0.5 + 60.0
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "offset_top", -sz.y * 0.5, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "offset_bottom", sz.y * 0.5, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## One picture, large.
func photo(tex: Texture2D, caption: String) -> void:
	var p := MenuKit.glass(24, 0.97)
	var v := Kit.vbox(14)
	p.add_child(v)
	v.add_child(MenuKit.rounded(tex, Vector2(1440, 810), 16))
	v.add_child(MenuKit.centred(Kit.label(caption, 30, Kit.CREAM, "serif_i", 500)))
	var h := CenterContainer.new()
	h.add_child(MenuKit.button("Back", back))
	v.add_child(h)
	_sheet(p, 0.8, Callable(), true)

# --------------------------------------------------------------- credits
func credits(after_ending := false) -> void:
	if after_ending:
		_clear()
		Game.set_mode("menu")
		Game.ui.talk.visible = false
		Game.ui.story_l.visible = false
	_roll_after = after_ending
	var c := _screen(_end_credits)
	c.add_child(MenuKit.backdrop(0.82 if not after_ending else 0.9, 3.5))
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_end_credits())
	if after_ending:
		Sfx.hold = "credits"
		Sfx.music("ending")
		var key: String = Game.s.get("ending", "alone")
		var e: Array = MenuPages.ENDINGS.get(key, ["The end", ""])
		var v := Kit.vbox(16)
		var mid := CenterContainer.new()
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.add_child(v)
		c.add_child(Kit.full(mid))
		v.add_child(MenuKit.centred(Kit.label("Your ending", 28, Kit.DIM, "serif_i", 500)))
		v.add_child(MenuKit.centred(Kit.shadow(Kit.label(e[0], 110, Kit.CREAM, "title"))))
		v.add_child(MenuKit.hairline(640))
		v.add_child(MenuKit.centred(Kit.label(e[1], 34, Kit.GOLD, "serif_i", 500)))
		v.modulate.a = 0.0
		var tw := v.create_tween()
		tw.tween_property(v, "modulate:a", 1.0, 1.2)
		tw.tween_interval(3.2)
		tw.tween_property(v, "modulate:a", 0.0, 0.9)
		await tw.finished
		if not is_instance_valid(c) or c not in _stack:      # skipped meanwhile
			return
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(Kit.full(clip))
	_roll = MenuPages.credits_column()
	clip.add_child(_roll)
	_roll_y = 0.62 if not Game.test else 0.12
	_place_roll()
	var skip := MenuKit.button("Skip", _end_credits, 160.0, 21)
	c.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -210
	skip.offset_right = -50
	skip.offset_top = -104
	skip.offset_bottom = -50
	_pad_focus(skip)

## _roll_y is in screen heights from the top.
func _place_roll() -> void:
	_roll.position = Vector2((root.size.x - 1100.0) * 0.5, root.size.y * _roll_y)

func _end_credits() -> void:
	_roll = null
	if _roll_after:
		_roll_after = false
		Game.ui.black.color.a = 0.0
		title()
	else:
		back()

# --------------------------------------------------------------- input, time
## Before the GUI, or Tab would only walk the focus.
func _input(e: InputEvent) -> void:
	if _load or _busy or Game.mode == "load" or Reports.open:
		return
	var pad_b: bool = e is InputEventJoypadButton and e.pressed and (e as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if _roll != null and (e.is_action_pressed("next") and not e is InputEventMouseButton or e.is_action_pressed("pause") or pad_b):
		get_viewport().set_input_as_handled()
		_end_credits()
		return
	var top: Control = _stack.back() if not _stack.is_empty() else null
	if e.is_action_pressed("pause") or (pad_b and top):
		if top:
			get_viewport().set_input_as_handled()
			(top.get_meta("back") as Callable).call()
		elif Game.mode in ["play", "talk"]:
			get_viewport().set_input_as_handled()
			pause()
	elif e.is_action_pressed("phone"):
		if top and top.has_meta("phone"):
			get_viewport().set_input_as_handled()
			back()
		elif not top and Game.mode == "play":
			get_viewport().set_input_as_handled()
			phone()
		elif top:
			get_viewport().set_input_as_handled()
	elif top and top.has_meta("phone"):
		var d := 0
		if e is InputEventKey and e.pressed and not e.echo:
			var k := (e as InputEventKey).physical_keycode
			d = -1 if k == KEY_Q else (1 if k == KEY_E else 0)
		elif e is InputEventJoypadButton and e.pressed:
			var j := (e as InputEventJoypadButton).button_index
			d = -1 if j == JOY_BUTTON_LEFT_SHOULDER else (1 if j == JOY_BUTTON_RIGHT_SHOULDER else 0)
		if d != 0:
			get_viewport().set_input_as_handled()
			(top.get_meta("phone") as MenuPhone).step(d)
			return
	_arrows(e, top)

## Keys without a mouse: the first arrow picks the top button, the GUI moves on from there.
func _arrows(e: InputEvent, top: Control) -> void:
	if not top or not (e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down") or e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right")):
		return
	var held := get_viewport().gui_get_focus_owner()
	if held and top.is_ancestor_of(held):
		return
	for b: Button in top.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled:
			b.grab_focus()
			get_viewport().set_input_as_handled()
			return

func _process(dt: float) -> void:
	if _load and Game.mode != "load":
		_stop_loading()
	if _flight >= 0:
		_t += dt
		var len: float = FLIGHTS[_flight][1]
		if _t >= len:
			_next_flight(_flight + 1)
		var t: float = _t
		len = FLIGHTS[_flight][1]
		_cut.modulate.a = clampf(maxf(1.0 - t / 1.1, 1.0 - (len - t) / 1.1), 0.0, 1.0)
		_fly()
	else:
		_cut.modulate.a = 0.0
	if _roll:
		_roll_y -= dt * 62.0 / maxf(1.0, root.size.y)
		_place_roll()
		if _roll.position.y + _roll.size.y < root.size.y * 0.3:
			_end_credits()

# --------------------------------------------------------------- pictures for tests
func shots(test: Node, folder: String) -> void:
	await MenuShots.new(self).run(test, folder)

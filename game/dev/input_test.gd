extends Node
## Plays the minigames and menus with simulated keys and mouse, headless.
##   APPDATA=<empty folder> godot --headless --path game res://dev/input_test.tscn -- --t=menus|reports|talks|fly|heat|dance|cocktails|photo|stars|song
## Needs a throwaway APPDATA: it writes saves and settings.

const WHO := {"dance": "marisol", "cocktails": "bianca", "photo": "naomi", "stars": "freya", "song": "scarlett"}
const SPOT := {"dance": "dance", "cocktails": "bar", "photo": "cliff", "stars": "dock_side", "song": "piano"}

var main: Node
var fails: Array[String] = []
var mini: Control
var result := -1.0
var ran := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not "ia_input" in OS.get_user_data_dir():
		print("refusing: APPDATA must point to a throwaway folder with ia_input in its name, not ", OS.get_user_data_dir())
		get_tree().quit(2)
		return
	Engine.max_fps = 120
	var what := "menus"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--t="):
			what = a.substr(4)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	while Game.mode != "title":
		await get_tree().process_frame
	await secs(1.0)
	if what == "menus":
		await menus()
	elif what == "reports":
		await reports()
	elif what == "talks":
		await talks()
	elif what == "fly":
		await fly()
	elif what == "heat":
		await heat()
	else:
		await minis(what)
	print("[input] %s: %s" % [what, "FAILED %d %s" % [fails.size(), fails] if fails.size() else "all good"])
	get_tree().quit(1 if fails.size() else 0)

func _process(_dt: float) -> void:
	RenderingServer.frame_post_draw.emit()      # headless never draws, the photo walk waits for it

func check(ok: bool, t: String) -> void:
	print("[input] ", "ok  " if ok else "BAD ", t)
	if not ok:
		fails.append(t)

func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame

func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

# ------------------------------------------------------------------ input
func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	send(e)

func tap(k: Key) -> void:
	await frames(1)                          # keys arrive before the frame's logic, as from a real keyboard
	key(k, true)
	await frames(1)
	key(k, false)
	await frames(2)

func win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p

func move(p: Vector2, rel := Vector2.ZERO, mask := 0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = win(p)
	e.global_position = e.position
	e.relative = get_tree().root.get_final_transform().basis_xform(rel)
	e.button_mask = mask
	send(e)

func button(p: Vector2, down: bool, b := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = win(p)
	e.global_position = e.position
	e.button_index = b
	e.pressed = down
	send(e)

func click(p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	move(p)
	button(p, true, b)
	await frames(1)
	button(p, false, b)
	await frames(2)

func middle() -> Vector2:
	return main.ui.root.size * 0.5

# ------------------------------------------------------------------ F8 (run with --logs=<empty folder>)
func write(t: String) -> void:
	for c in t:
		var e := InputEventKey.new()
		e.keycode = OS.find_keycode_from_string(c.to_upper()) if c != " " else KEY_SPACE
		e.physical_keycode = e.keycode
		e.unicode = c.unicode_at(0)
		e.pressed = true
		send(e)
		await frames(1)
		e = e.duplicate()
		e.pressed = false
		send(e)

func made() -> PackedStringArray:
	return DirAccess.get_directories_at(Reports.dir.path_join("reports"))

func reports() -> void:
	await tap(KEY_F8)
	check(Reports.open and Game.mode == "title", "F8 opens on the title screen")
	await tap(KEY_ESCAPE)
	await frames(3)
	check(not Reports.open and Game.mode == "title" and made().is_empty(), "Esc closes it, nothing saved")
	main.menu.hide_all()
	await Game.enter(false)
	await secs(1.0)
	var was := Input.mouse_mode
	await tap(KEY_F8)
	var hour: float = Game.s["hour"]
	var at: Vector3 = Game.player.global_position
	check(Reports.open and get_tree().paused, "F8 opens in play, the game stands still")
	await write("Freya walks backwards e p")
	check(Reports._text.text == "Freya walks backwards e p", "what is typed lands in the box: " + Reports._text.text)
	if DisplayServer.get_name() != "headless":        # python dev/hidden.py: a picture of the form too
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Reports.dir.path_join("form.jpg"), 0.92)
	await tap(KEY_TAB)
	await secs(1.0)
	check(Game.s["hour"] == hour and Game.player.global_position == at and main.menu._stack.is_empty() and Reports.open, "no key gets through to the game, no time goes by")
	await tap(KEY_ENTER)
	await frames(3)
	check(not Reports.open and Game.mode == "play" and not get_tree().paused and Input.mouse_mode == was, "Enter saves and gives the game back")
	check(made().size() == 1, "one report")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Reports.dir.path_join("reports").path_join(made()[0]).path_join("report.json")))
	check(str(d["text"]).begins_with("Freya walks") and d["state"]["women"].size() > 0 and d["state"].has("view") and d["recent"].size() > 0, "it holds words, women, the view and what happened")
	Game.story.run("sleep" if Game.story.scenes.has("sleep") else Game.story.scenes.keys()[0])
	for i in 400:
		await frames(1)
		if main.ui.talk.visible:
			break
	await secs(0.5)
	var line: String = main.ui.text_l.text
	await tap(KEY_F8)
	await write("a e")
	await tap(KEY_1)
	await secs(3.0)
	check(main.ui.text_l.text == line, "a line of talk waits while you write")
	await tap(KEY_ESCAPE)
	await frames(3)
	check(not Reports.open, "and goes on after Esc")

# ------------------------------------------------------------------ talks
## Walk up to each woman, press E, click any answer, leave minigames with Esc: you must always end up free again.
func talks() -> void:
	main.menu.hide_all()
	await Game.enter(false)
	Engine.time_scale = 4.0
	seed(7)
	await secs(4.0)
	for round_ in 4:
		for id: String in Game.IDS:
			Game.s["day"] = 2 + round_
			Game.s["event"] = true
			Game.s["aff"][id] = 30 + round_ * 20
			Game.set_hour(11.0 + round_)
			await secs(2.0)
			var w: Woman = Game.women[id]
			for go in 12:                    # she may be walking somewhere
				Game.player.place(w.global_position - w.global_basis.z * 1.5 + Vector3(0, 0.1, 0))
				Game.player.face(w.global_position + Vector3(0, 1.3, 0))
				await secs(0.4)
				if Game.player.target.get("id", "") == id:
					break
			var saw: Dictionary = Game.player.target
			check(saw.get("id", "") == id, "%s: E talks to her (%s)" % [id, saw.get("text", "nothing")])
			if saw.get("id", "") != id:
				print("[input]     she: visible %s at %s, you: at %s free %s riding %s, mode %s, searching %s, beside %s" % [w.visible, w.global_position, Game.player.global_position, Game.player.free, Game.player.riding, Game.mode, Game.heat.searching, Game.heat.beside])
			await tap(KEY_E)
			await secs(1.0)
			var said := 0
			var picks := []
			var t := 0
			var games := 0
			while (Game.mode != "play" or Game.story.playing) and t < 900:
				t += 1
				var c := Game.ui.choices
				if Game.mode == "mini":
					games += 1
					await secs(3.0)
					await tap(KEY_ESCAPE)
					await secs(1.0)
				elif c.get_child_count():
					await secs(0.4)
					var open := c.get_children().filter(func(b: Button) -> bool: return not b.disabled)
					if open.is_empty():
						await secs(0.2)
						continue
					var b: Button = open[randi() % open.size()] if picks.size() < 7 else open[-1]      # the last one is goodbye
					var r := b.get_global_rect()
					if not Rect2(Vector2.ZERO, main.ui.root.size).encloses(r):
						check(false, "%s: an answer is off the screen: %s" % [id, r])
					picks.append(b.get_index() + 1)
					await click(r.get_center())
				else:
					said += 1
					await tap(KEY_SPACE)
				await secs(0.15)
			if Game.player.riding:               # she said yes to the jet ski: E brings you back
				await secs(3.0)                  # (E does nothing in the first moment)
				await tap(KEY_E)
				for k in 40:
					if not Game.player.riding and Game.mode == "play" and not Game.story.playing:
						break
					await secs(1.0)
					await tap(KEY_SPACE)
				check(not Game.player.riding, id + ": E ends the jet ski ride")
			check(Game.mode == "play" and not Game.story.playing, "%s round %d: free again after %d lines, answers %s, %d games" % [id, round_, said, picks, games])
			if Game.mode != "play":
				print("[input] mode ", Game.mode, " choices ", Game.ui.choices.get_child_count())
				return
	Engine.time_scale = 1.0

# ------------------------------------------------------------------ minis
func minis(kind: String) -> void:
	main.menu.hide_all()
	await Game.enter(false)
	await secs(2.0)
	check(Game.mode == "play", "in the game")
	for level in [1, 2, 3]:
		for good in [true, false]:
			var r := await play(kind, level, good)
			print("[score] %s level %d %s: %.2f" % [kind, level, "good" if good else "no input", r])
			if good:
				check(r >= 0.6, "%s L%d winnable (%.2f)" % [kind, level, r])
			else:
				check(r >= 0.0 and r < 0.45, "%s L%d no input is low (%.2f)" % [kind, level, r])
	if kind == "dance":
		var m := await play(kind, 1, false, true)
		print("[score] dance level 1 hammering all four keys: %.2f" % m)
		check(m < 0.45, "hammering the keys does not win")
	await leaving(kind)
	if kind == "stars":
		await free_roam()

## Starts it the way the game does.
func begin(kind: String, level: int) -> void:
	var who: String = WHO[kind]
	Game.set_hour(21.0 if kind != "photo" else 16.0)
	Game.put_at(who, SPOT[kind])
	var w: Woman = Game.women[who]
	w.visible = true
	Game.player.place(w.global_position + Vector3(0, 0.05, 1.6))
	await frames(10)
	result = -1.0
	ran = false
	var run := func() -> void:
		result = await Game.play_mini(kind, {"who": who, "level": level})
		ran = true
	run.call()
	await frames(2)
	mini = null
	for c in Game.ui.root.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("mini_%s.gd" % kind):
			mini = c
	check(mini != null and Game.mode == "mini", kind + " starts")

func play(kind: String, level: int, good: bool, mash := false) -> float:
	await begin(kind, level)
	await secs(0.6)
	if level == 2:
		await click(middle())
	else:
		await tap(KEY_SPACE)
	check(mini.phase == "play", kind + " begins on input")
	var bot := {}
	var t := 0.0
	while not ran and t < 240.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if not is_instance_valid(mini):
			continue
		if mini.phase == "result":
			if good and mini._age > 1.2:
				await tap(KEY_E if level == 1 else KEY_ENTER)
		elif mini.phase == "play" and good:
			call("bot_" + kind, bot)
		elif mini.phase == "play" and mash and due(bot, "mash", 0.07):
			bot.erase("mash")
			for k in [KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT]:
				key(k, true)
				key(k, false)
	check(ran, kind + " ends")
	await frames(5)
	after(kind)
	return result

func after(kind: String) -> void:
	var w: Woman = Game.women[WHO[kind]]
	check(Game.mode == "play" and Game.player.cam.current and Game.ui.visible and Sfx.hold == "" and not is_instance_valid(mini) and w.visible,
		"%s gives the game back (mode %s, cam %s, ui %s, hold '%s')" % [kind, Game.mode, Game.player.cam.current, Game.ui.visible, Sfx.hold])

func leaving(kind: String) -> void:
	for when in ["intro", "play", "late", "result"]:
		await begin(kind, 2)
		await secs(0.6)
		if when != "intro":
			await tap(KEY_SPACE)
			await secs(1.0 if when == "play" else 6.0)
			await tap(KEY_TAB)
			check(main.menu._stack.is_empty() and Game.mode == "mini", kind + " Tab opens no phone over it")
			if kind == "cocktails":
				key(KEY_SPACE, true)
			if kind == "photo":
				button(middle(), true, MOUSE_BUTTON_RIGHT)
				button(middle(), true)        # Esc while the print is being taken
		var earned := 0.0
		if when == "result":
			mini.finish(0.8, "x")
			earned = 0.8
			await secs(0.3)
		await tap(KEY_ESCAPE)
		await frames(10)
		key(KEY_SPACE, false)
		button(middle(), false, MOUSE_BUTTON_RIGHT)
		button(middle(), false)
		check(ran and is_equal_approx(result, earned), "%s Esc in %s leaves with %.1f (got %.2f)" % [kind, when, earned, result])
		after(kind)
		check(main.menu._stack.is_empty(), "no pause menu left behind")

## Stargazing from free roam: the key that closes the result must not be a "use" in the game.
func free_roam() -> void:
	var uses := [0]
	var spot := Game.player.cam.global_position - Game.player.cam.global_basis.z * 1.0
	Build.uses.append({"at": spot, "reach": 3.0, "text": "test", "when": Callable(), "call": func() -> void: uses[0] += 1})
	for w: Woman in Game.women.values():
		w.visible = false
	await frames(5)
	check(not Game.player.target.is_empty(), "something to use in front of us")
	for k in [KEY_E, KEY_SPACE]:
		var run := func() -> void: await Game.stars()
		run.call()
		await frames(3)
		var m: Control = Game.ui.root.get_children().back()
		await secs(0.6)
		await tap(KEY_SPACE)
		m.finish(0.9, "x")
		await secs(1.3)
		var before: int = uses[0]
		var y := Game.player.global_position.y
		await tap(k)
		await secs(0.3)
		check(Game.mode == "play", "stars closes with %s" % OS.get_keycode_string(k))
		check(uses[0] == before, "closing with %s uses nothing" % OS.get_keycode_string(k))
		check(Game.player.global_position.y < y + 0.1, "closing with %s does not jump" % OS.get_keycode_string(k))

## Developer mode, with real keys.
func fly() -> void:
	Game.main.menu.hide_all()
	Game.fresh()
	await Game.enter(false)
	await secs(0.5)
	var d: DevMode = Game.main.find_child("DevMode", false, false)
	Settings.v["dev"] = false
	await tap(KEY_F3)
	check(not d.on, "F3 does nothing while the option is off")
	Settings.v["dev"] = true
	var home := Game.player.global_position
	var hour: float = Game.s["hour"]
	await tap(KEY_F3)
	check(d.on and Game.mode == "dev" and get_viewport().get_camera_3d() == d.cam, "F3 flies")
	var a := d.cam.global_position
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	key(KEY_E, true)
	await secs(1.5)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	key(KEY_E, false)
	check(d.cam.global_position.distance_to(a) > 15.0 and d.cam.global_position.y > a.y + 5.0, "W, Shift and E fly on, up and through the roof")
	check(Game.player.global_position.distance_to(home) < 0.2, "your body stays")
	await tap(KEY_BRACKETRIGHT)
	await tap(KEY_R)
	await tap(KEY_5)
	var l := Game.world.spot("lagoon")
	check(Vector2(d.cam.global_position.x - l.x, d.cam.global_position.z - l.z).length() < 30.0, "5 goes to the lagoon")
	await tap(KEY_TAB)
	check(Game.mode == "dev", "no phone in the air")
	await tap(KEY_ESCAPE)
	check(not d.on and Game.mode == "play" and Game.main.menu._stack.is_empty(), "Esc comes back, without the pause menu")
	check(absf(float(Game.s["hour"]) - hour) < 0.1 and Game.player.global_position.distance_to(home) < 0.5, "same hour, same place")
	check(get_viewport().get_camera_3d() == Game.player.cam, "through your own eyes")
	await tap(KEY_F3)
	await tap(KEY_2)
	await tap(KEY_ENTER)
	await secs(1.5)
	check(Game.mode == "play" and Game.player.global_position.distance_to(home) > 30.0 and (Game.player.is_on_floor() or Game.player.swim), "Enter stands you where you flew")

func stick(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	send(e)

func pad(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	send(e)

## Leaning in, the clock, photo mode, the jet ski, somebody who comes along: with real keys, and a controller's events.
func heat() -> void:
	main.menu.hide_all()
	Game.fresh()
	await Game.enter(false)
	await secs(1.0)
	Game.s["day"] = 4
	Game.s["event"] = true
	for i in Game.IDS:
		Game.s["hearts"][i] = 3
		Game.s["aff"][i] = 60
		Game.s["flags"]["met_" + i] = true
	Game.set_hour(11.0)
	# the kiss: lean in, and stay away
	var w: Woman = Game.women["marisol"]
	for way in ["lean", "back"]:
		Game.set_mode("talk")
		await Game.stage("surf_sea", "marisol", 11.0)
		Game.player.attend(w, 40.0)
		await secs(1.0)
		var got := []
		var run := func() -> void: got.append(await Game.heat.lean("marisol"))
		run.call()
		await secs(1.0)
		if way == "lean":
			key(KEY_E, true)
			await secs(3.0)
			key(KEY_E, false)
		else:
			await tap(KEY_S)
			await secs(1.0)
			for i in 12:
				await tap(KEY_SPACE)
				await secs(0.5)
		check(got == [way == "lean"], "leaning in: %s gives %s" % [way, got])
	# a choice with a clock
	for way in ["wait", "click"]:
		var got := []
		var run := func() -> void: got.append(await Game.ui.choose([{"text": "One"}, {"text": "Two"}], 1.5))
		run.call()
		await secs(0.6)
		if way == "click":
			await click((Game.ui.choices.get_child(1) as Control).get_global_rect().get_center())
		await secs(1.6)
		check(got == [-1 if way == "wait" else 1], "clock: %s gives %s" % [way, got])
	Game.player.attend(null)
	Game.set_mode("play")
	# photo mode
	Game.player.place(w.global_position - w.global_basis.z * 2.2 + Vector3(0, 0.1, 0))
	Game.player.face(w.head_point())
	await secs(0.5)
	var hour: float = Game.s["hour"]
	await tap(KEY_P)
	check(Game.mode == "photo" and get_tree().paused, "P stops time")
	var before := w.stand_clip
	await tap(KEY_Q)
	check(w.stand_clip != before, "Q: she poses (%s)" % w.stand_clip)
	await tap(KEY_L)
	check(absf(Game.world.hour - 7.4) < 0.1, "L: another light")
	key(KEY_D, true)
	await secs(0.7)
	key(KEY_D, false)
	check(PhotoMode.on.cam.global_position.distance_to(PhotoMode.on.home) > 0.4, "D: a step aside")
	await tap(KEY_SPACE)
	await secs(0.5)
	check(Game.s.has("photo") and Game.s["memories"].size() > 0, "Space takes it (%.2f)" % float(Game.s.get("photo", -1.0)))
	await tap(KEY_ESCAPE)
	await secs(0.3)
	check(Game.mode == "play" and not get_tree().paused and w.stand_clip == before and main.menu._stack.is_empty() and absf(Game.world.hour - hour) < 0.3, "Esc: everything as it was")
	# the jet ski, there and back
	Game.player.place(Ski.body.global_position + Vector3(0, 0.3, -1.9))
	Game.player.face(Ski.body.global_position + Vector3(0, 0.8, 0))
	await secs(0.5)
	check(str(Game.player.target.get("text", "")) == "Take the jet ski", "the jet ski can be used")
	await tap(KEY_E)
	await secs(2.5)
	check(Ski.on != null and Game.player.riding, "on the jet ski")
	if Ski.on:
		var from := Ski.on.pos
		key(KEY_W, true)
		await secs(4.0)
		check(Ski.on.pos.distance_to(from) > 20.0, "W: %.0f m" % Ski.on.pos.distance_to(from))
		var i := 0
		while Ski.on.next < 13 and i < 9000 and not Game.heat.book.has("lap"):             # all the way round
			i += 1
			var to: Vector3 = Ski.on.ring[Ski.on.next % Ski.N] - Ski.on.pos
			var a := wrapf(atan2(-to.x, -to.z) - Ski.on.yaw, -PI, PI)
			key(KEY_A, a > 0.12)
			key(KEY_D, a < -0.12)
			await get_tree().physics_frame
		for k in [KEY_W, KEY_A, KEY_D]:
			key(k, false)
		check(Game.heat.book.get("lap", 0.0) > 0.0, "round the island in %.0f s (now at %s, next %d %s, %.1f m/s)" % [Ski.on.t, Ski.on.pos.snappedf(1), Ski.on.next, Ski.on.ring, Ski.on.speed])
		await tap(KEY_E)
		await secs(2.5)
		check(Ski.on == null and not Game.player.riding and Game.mode == "play" and Game.player.seated == 0.0, "E: back on the beach")
		await secs(1.0)
		check(Game.player.is_on_floor(), "standing on the sand")
	# she comes to you
	Game.put_at("naomi", "surf_sea")
	var n: Woman = Game.women["naomi"]
	Game.player.place(n.global_position + Vector3(-14, 0.3, 0))
	Game.heat.come("naomi")
	await secs(12.0)
	check(Game.heat._met and n.global_position.distance_to(Game.player.global_position) < 2.8, "Naomi came (%.1f m)" % n.global_position.distance_to(Game.player.global_position))
	Game.player.yaw = PI * 0.5
	key(KEY_W, true)
	await secs(4.0)
	key(KEY_W, false)
	await secs(2.0)
	check(n.global_position.distance_to(Game.player.global_position) < 4.0, "and walks along (%.1f m)" % n.global_position.distance_to(Game.player.global_position))
	Game.heat.leave()
	# a controller: the left stick walks, A leans in
	var at := Game.player.global_position
	stick(JOY_AXIS_LEFT_Y, -1.0)
	await secs(1.0)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	check(Game.player.global_position.distance_to(at) > 1.0 and Pad.used and Pad.key("E") == "A", "the left stick walks, and the hints say A")
	# a text, answered
	Game.message("bianca", Game.heat._first("mail_t_bianca_1"))
	Game.s["messages"][-1]["scene"] = "mail_t_bianca_1"
	await tap(KEY_TAB)
	await secs(0.6)
	for i in 3:
		await tap(KEY_E)
		await secs(0.3)
	var o: Array = Game.heat.answers(Game.s["messages"][-1])
	var hit := false
	for b: Button in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == o[1]["text"]:
			await click(b.get_global_rect().get_center())
			hit = true
			break
	check(hit and Game.s["messages"][-1].has("back"), "a text is answered from the phone")
	await secs(0.5)
	await tap(KEY_TAB)
	await secs(0.5)
	check(Game.mode == "play", "and the phone is away")

# ------------------------------------------------------------------- bots
## A person: 250 ms to react to news, some spread on anything timed.
func bot_dance(b: Dictionary) -> void:
	for i in mini.notes.size():
		var n: Dictionary = mini.notes[i]
		if not b.has(i):
			b[i] = float(n["at"]) + randfn(0.0, 0.05) if randf() > 0.04 else INF
		if n["state"] == 0 and mini.clock >= b[i]:
			b[i] = INF
			var k: Key = [[KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT], [KEY_A, KEY_S, KEY_W, KEY_D]][i % 2][n["lane"]]
			key(k, true)
			key(k, false)

## True once, `after` seconds after `id` was first asked about.
func due(b: Dictionary, id: String, after: float) -> bool:
	var now := Time.get_ticks_msec() * 0.001
	if not b.has(id):
		b[id] = now + after
	if now < b[id]:
		return false
	b[id] = INF
	return true

func bot_cocktails(b: Dictionary) -> void:
	var m := mini
	var o := "%d " % m.order
	match m.step:
		"pick":
			if m.picked.size() < m.recipe.size() and due(b, o + "pick %d %d" % [m.picked.size(), m.wrong], 0.7):
				var i: int = m.recipe[m.picked.size()]
				if randf() < 0.03 * m.level:
					i = (i + 1) % 8
				if m.order % 2 == 0:
					click(m._slot(i).get_center())
				else:
					tap(KEY_1 + i)
		"pour":
			var rate: float = 0.22 + minf(m.fill, 0.5) * 0.22
			if m._pour <= 0.0 and not m.pouring and due(b, o + "press", 0.6):
				key(KEY_SPACE, true) if m.order != 1 else button(middle(), true)
			if not b.has(o + "off"):
				b[o + "off"] = randfn(0.02, 0.08)
			if m.pouring and m.fill >= m.target + rate * b[o + "off"]:
				key(KEY_SPACE, false) if m.order != 1 else button(middle(), false)
		"shake":
			for k in m.SHAKES:
				var id := o + "beat %d" % k
				if not b.has(id):
					b[id] = 1.2 + k * m.BEAT + randfn(0.0, 0.06)
				if m._s >= b[id]:
					b[id] = INF
					if m.order == 2:
						move(middle(), Vector2(70.0 if k % 2 else -70.0, 0))
					else:
						tap(KEY_D if k % 2 else KEY_A)

func bot_stars(b: Dictionary) -> void:
	var m := mini
	if m.step != "draw" or m.st < 0.8:
		return
	var id := "%d %d %d" % [m.fig, m.done_lines.size(), m.mistakes]
	if not due(b, id, 0.8):
		return
	for l in m.SKIES[m.figs[m.fig]][3]:
		if m._has_line(l[0], l[1]):
			continue
		var from: Vector2 = m._star(l[0])
		var to: Vector2 = m._star(l[1])
		if randf() < 0.04 * m.level:
			to = m._star((m.SKIES[m.figs[m.fig]][2] as Array).size())
		if m.fig == 1:            # drag
			move(from)
			button(from, true)
			move(to, to - from, MOUSE_BUTTON_MASK_LEFT)
			button(to, false)
		else:                     # click, click
			if m.from_star != l[0]:
				if m.from_star >= 0:
					click_now(Vector2(30, 300))
				click_now(from)
			click_now(to)
		return

func click_now(p: Vector2) -> void:
	move(p)
	button(p, true)
	button(p, false)

func bot_song(b: Dictionary) -> void:
	var m := mini
	if m.step != "yours":
		return
	if not due(b, "%d %d %d" % [m.round_, m.tries, m.at], 0.6 if m.at == 0 else 0.45):
		return
	var i: int = m.phrase[m.at]
	if randf() < 0.01 + 0.01 * m.level:
		i = (i + 1) % 6
	if m.round_ % 2:
		click_now(Vector2(m._x(i), m.art.size.y - 100.0))
	else:
		tap(m.KEYS[i])

func bot_photo(b: Dictionary) -> void:
	var m := mini
	if m._busy or m.round_ < 0 or m.round_ >= 6 or m.rt < 0.4:
		return
	var r := "%d " % m.round_
	if not b.has(r):
		var z: Array = m._size()
		b[r] = {"uv": Vector2([0.333, 0.667].pick_random(), 0.5) + Vector2(randfn(0.0, 0.025), randfn(0.0, 0.025)),
			"mid": lerpf(z[1], z[2], randf_range(0.3, 0.7)), "seen": [], "wheel": 0.0}
	var p: Dictionary = b[r]
	var now := Time.get_ticks_msec() * 0.001
	p["seen"].append([now, m._target()])
	while p["seen"].size() > 1 and now - p["seen"][0][0] > 0.15:     # eye to hand, following
		p["seen"].pop_front()
	var d: Vector3 = p["seen"][0][1] - m._from
	var k := tan(deg_to_rad(m.fov) * 0.5)
	var asp: float = m.size.x / m.size.y
	var uv: Vector2 = p["uv"]
	var wy := atan2(-d.x, -d.z) + atan((uv.x - 0.5) * 2.0 * k * asp)
	var wp := atan2(d.y, Vector2(d.x, d.z).length()) - atan((0.5 - uv.y) * 2.0 * k)
	var dt := get_process_delta_time()
	var s := 1.0 - exp(-dt * 5.0)
	var step := Vector2(wrapf(wy - m.yaw, -PI, PI), wp - m.pitch) * s
	var mk: float = 0.0021 * float(Settings.v["mouse"]) * (m.fov / 78.0)
	move(middle(), -step / mk)
	var want: float = clampf(rad_to_deg(2.0 * atan(float(m._size()[0]) / (d.length() * p["mid"]))), 9.0, 66.0)
	if now > p["wheel"] and absf(log(m.fov_to / want)) > 0.1:
		p["wheel"] = now + 0.1
		click_now_b(MOUSE_BUTTON_WHEEL_UP if m.fov_to > want else MOUSE_BUTTON_WHEEL_DOWN)
	if m.rt > 2.2 and not m.holding:
		button(middle(), true, MOUSE_BUTTON_RIGHT)
	var clear: bool = m.round_ != 5 or not m._looking
	if not clear:
		b.erase(r + "go")
	elif m.rt > 3.2 and m._sharp and due(b, r + "go", 0.25):
		button(middle(), true)
		button(middle(), false)
		button(middle(), false, MOUSE_BUTTON_RIGHT)

func click_now_b(bt: MouseButton) -> void:
	button(middle(), true, bt)
	button(middle(), false, bt)

# ------------------------------------------------------------------ menus
func buttons(n: Node, out: Array) -> Array:
	if n is Button and (n as Button).is_visible_in_tree() and not n.is_queued_for_deletion():
		out.append(n)
	for c in n.get_children():
		buttons(c, out)
	return out

## The button on the top screen with this text, on itself or on a label in it.
func find(t: String) -> Button:
	if main.menu._stack.is_empty():
		return null
	for b: Button in buttons(main.menu._stack.back(), []):
		if b.text.begins_with(t) or b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == t):
			return b
	return null

## A real click on it, once the screen has settled.
func hit(t: String) -> void:
	await secs(0.5)
	var b := find(t)
	check(b != null, "button '%s' is there" % t)
	if b:
		await click(b.get_global_rect().get_center())
		await secs(0.2)

func depth() -> int:
	return main.menu._stack.size()

func esc() -> void:
	await secs(0.4)
	await tap(KEY_ESCAPE)
	await secs(0.3)

## Talk scenes: Space for the next line, 1 for a choice (or a click), until we can walk.
func through_story() -> void:
	var t := 0
	var keys_work := -1
	await secs(3.0)
	while (Game.mode != "play" or Game.story.playing) and t < 1500:
		var c := Game.ui.choices
		if c.get_child_count():
			await secs(0.5)
			if keys_work < 0:                # Esc in the middle of a scene, and back to it
				await esc()
				check(Game.mode == "menu" and find("Save") == null and find("Resume") != null, "Esc pauses a scene")
				await secs(0.4)
				await esc()
				await secs(0.3)
				check(Game.mode == "talk" and c.get_child_count() > 0 and not get_tree().paused, "and Esc goes back to it")
			await tap(KEY_1)
			await secs(0.2)
			if keys_work < 0:
				keys_work = int(c.get_child_count() == 0)
				print("[input] %s 1 picks an answer (ui.gd)" % ("ok " if keys_work else "BUG"))
			if c.get_child_count():
				await click((c.get_child(0) as Button).get_global_rect().get_center())
				await secs(0.3)
				if c.get_child_count():      # the answer must leave the screen
					if not "answer stays" in fails:
						print("[input] BUG the chosen answer stays on screen, the talk is stuck (ui.gd)")
						fails.append("answer stays")
					for x in c.get_children():
						x.queue_free()
		else:
			await tap(KEY_SPACE)
		await secs(0.05)
		t += 1
	await secs(2.0)

func menus() -> void:
	# title
	check(depth() == 1 and find("New Game") != null and find("Continue") == null, "title, nothing to continue")
	await esc()
	check(depth() == 1 and Game.mode == "title", "Esc on the title does nothing")
	await hit("Load")
	check(depth() == 2 and find("Slot 1").disabled, "load screen, empty slots disabled")
	await esc()
	await hit("Memories")
	await hit("Back")
	await hit("Settings")
	await esc()
	await hit("Credits")
	await secs(1.0)
	await esc()
	check(depth() == 1, "every title screen closes again")
	# keyboard only
	await secs(0.4)
	await tap(KEY_DOWN)
	var f := get_viewport().gui_get_focus_owner()
	check(f is Button, "an arrow key picks a button")
	await tap(KEY_ENTER)
	await secs(0.5)
	check(depth() == 2, "Enter opens what is picked (%s)" % [f.text if f else "-"])
	await esc()
	check(depth() == 1, "and Esc closes it")
	# new game
	await hit("New Game")
	await hit("Back")
	check(depth() == 1, "new game can be called off")
	await hit("New Game")
	await hit("Begin")
	await through_story()
	check(Game.mode == "play" and Game.player.free and depth() == 0, "new game reaches free roam (mode %s)" % Game.mode)
	# pause
	await esc()
	check(depth() == 1 and get_tree().paused and Game.mode == "menu", "Esc pauses")
	var at := Game.player.global_position
	key(KEY_W, true)
	await secs(0.5)
	key(KEY_W, false)
	check(Game.player.global_position.is_equal_approx(at), "nobody walks while paused")
	await esc()
	check(depth() == 0 and not get_tree().paused and Game.mode == "play", "Esc resumes")
	await esc()
	await hit("Resume")
	check(depth() == 0 and not get_tree().paused and Game.mode == "play", "Resume button")
	await tap(KEY_SPACE)
	await secs(1.0)
	# phone while walking
	at = Game.player.global_position
	key(KEY_W, true)
	await secs(0.8)
	check(at.distance_to(Game.player.global_position) > 0.5, "W walks")
	await tap(KEY_TAB)
	await secs(0.8)
	check(depth() == 1 and Game.mode == "menu" and not Game.player.free, "Tab opens the phone while walking")
	at = Game.player.global_position
	await secs(0.5)
	check(at.distance_to(Game.player.global_position) < 0.05, "and stops the walking")
	key(KEY_W, false)
	var ph: MenuPhone = main.menu._stack.back().get_meta("phone")
	for i in [1, 2, 3, 0]:
		await click(ph._bar.get_child(0).get_child(i).get_global_rect().get_center())
		await secs(0.2)
		check(ph.tab == i, "phone tab %s by mouse" % ph.TABS[i])
	await tap(KEY_E)
	check(ph.tab == 1, "E next tab")
	await tap(KEY_Q)
	await tap(KEY_Q)
	check(ph.tab == 3, "Q previous tab, wrapping")
	await esc()
	check(depth() == 0 and Game.mode == "play" and Game.player.free, "Esc closes the phone")
	await tap(KEY_TAB)
	await secs(0.4)
	await tap(KEY_TAB)
	await secs(0.4)
	check(depth() == 0 and Game.mode == "play", "Tab closes the phone")
	Game.s["memories"].append({"id": "x", "title": "Test", "file": "user://t.png", "day": 1})
	Image.create(64, 36, false, Image.FORMAT_RGB8).save_png("user://t.png")
	Game.s["letters"] = [1, 3]
	Game.message("marisol", "hi")
	await tap(KEY_TAB)
	ph = main.menu._stack.back().get_meta("phone")
	ph.show_tab(3)
	await secs(0.4)
	var photo_b: Button
	for b: Button in buttons(ph, []):
		if b.custom_minimum_size.y > 200:
			photo_b = b
	await click(photo_b.get_global_rect().get_center())
	await secs(0.4)
	check(depth() == 2, "a photo opens large")
	await esc()
	check(depth() == 1, "Esc takes the photo away, the phone stays")
	ph.show_tab(2)
	await secs(0.3)
	ph._read(1)
	await secs(0.4)
	check(depth() == 2, "a letter opens over the phone")
	await esc()
	check(depth() == 1, "and Esc goes back to the phone")
	await esc()
	# settings, from pause
	await esc()
	await hit("Settings")
	await hit("Sound")
	var sliders: Array = main.menu._stack.back().find_children("*", "HSlider", true, false)
	var sl: HSlider = sliders[0]
	var r := sl.get_global_rect()
	await click(Vector2(r.position.x + r.size.x * 0.5, r.get_center().y))
	check(absf(float(Settings.v["master"]) - 0.5) < 0.05, "a click sets the master volume (%.2f)" % Settings.v["master"])
	var v0 := float(Settings.v["master"])
	await tap(KEY_RIGHT)
	check(float(Settings.v["master"]) > v0, "arrow keys move the slider")
	await hit("Game")
	await hit("On")          # the first switch: invert look
	await hit("Graphics")
	await hit("Low")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
	check(absf(float(saved["master"]) - float(Settings.v["master"])) < 0.001 and saved["invert"] == true and int(saved["quality"]) == 0, "settings written")
	var want: float = Settings.v["master"]
	Settings.v["master"] = 1.0
	Settings.v["invert"] = false
	Settings._ready()
	check(is_equal_approx(float(Settings.v["master"]), want) and Settings.v["invert"], "settings read back at start")
	await esc()
	check(depth() == 1 and get_tree().paused, "back to pause from settings")
	await hit("How to play")
	await hit("Controls")
	await hit("Back")
	# save
	Game.s["charm"]["wit"] = 123
	await hit("Save")
	await hit("Slot 1")
	check(int(Game.peek(1)["charm"]["wit"]) == 123, "saved to slot 1")
	Game.s["charm"]["wit"] = 124
	await hit("Slot 1")
	await hit("Back")
	check(int(Game.peek(1)["charm"]["wit"]) == 123, "overwrite can be called off")
	await hit("Slot 1")
	await hit("Overwrite")
	check(int(Game.peek(1)["charm"]["wit"]) == 124 and depth() == 2, "overwritten")
	await esc()
	check(depth() == 1, "back to pause")
	# quit game: look, don't touch
	await hit("Quit game")
	var q := find("Quit")
	check(q != null and q.pressed.get_connections().size() >= 2, "quit asks first and its button is wired")
	await esc()
	check(depth() == 1 and get_tree().paused, "quit can be called off")
	await esc()
	# load
	Game.s["charm"]["wit"] = 5
	await esc()
	await hit("Load")
	await hit("Slot 1")
	await secs(5.0)
	check(Game.mode == "play" and Game.s["charm"]["wit"] == 124 and depth() == 0 and not get_tree().paused, "loading slot 1 (mode %s, wit %d)" % [Game.mode, Game.s["charm"]["wit"]])
	# to title and back
	await esc()
	await hit("Quit to title")
	await hit("To title")
	await secs(1.0)
	check(Game.mode == "title" and depth() == 1 and not get_tree().paused and not Game.peek(0).is_empty(), "quit to title, autosaved")
	check(find("Quit") != null and find("Quit").pressed.get_connections().size() >= 2, "title Quit is wired")
	await hit("Continue")
	await secs(5.0)
	check(Game.mode == "play" and depth() == 0, "Continue")
	# the kiosk
	main.shop()
	await hit("Take it")
	await secs(0.4)
	check(Game.s["bag"].values().any(func(n: int) -> bool: return n > 0) and depth() == 0 and Game.mode == "play", "one gift from the kiosk, and it closes")
	main.shop()
	await secs(0.3)
	check(find("Take it") == null or find("Take it").disabled, "only one a day")
	await hit("Close")
	main.shop()
	await esc()
	check(depth() == 0 and Game.mode == "play", "Esc closes the kiosk")

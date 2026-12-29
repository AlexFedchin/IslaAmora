class_name MenuShots
extends RefCounted
## Test pictures of every screen with sample state, and the keys pressed for real.

var m: Menu

func _init(menu: Menu) -> void:
	m = menu

func run(test: Node, folder: String) -> void:
	m.hide_all()
	m.loading(0.55, "Planting palms")
	await test.frames(40)
	await test.snap(folder, "loading")
	m._stop_loading()
	Game.fresh()
	var now := "2026-06-03 21:10"
	m.test_saves = {0: {"day": 3, "hour": 20.6, "saved": now, "hearts": {"marisol": 2, "freya": 1, "naomi": 1}}, 2: {"day": 5, "hour": 11.2, "saved": "2026-06-01 18:02", "hearts": {"isadora": 3, "bianca": 2}}}
	m.test_endings = ["marisol", "friends", "alone"]
	m.title()
	for i in m.FLIGHTS.size():
		m._next_flight(i)
		m._t = float(m.FLIGHTS[i][1]) * 0.5
		await test.frames(40)
		m._t = float(m.FLIGHTS[i][1]) * 0.5
		await test.snap(folder, "title_%d" % i)
	m._next_flight(0)
	m._t = 6.0
	await test.frames(30)
	m._ask_new()
	await test.frames(40)
	await test.snap(folder, "title_new")
	m.back()
	await test.frames(20)
	m._load_screen()
	await test.frames(40)
	await test.snap(folder, "load")
	m.back()
	m._endings()
	await test.frames(40)
	await test.snap(folder, "endings")
	m.back()
	for i in 4:
		m._settings(i)
		await test.frames(40)
		await test.snap(folder, "settings_%d" % i)
		m.back()
		await test.frames(20)
	m.credits(false)
	await test.frames(60)
	await test.snap(folder, "credits")
	m._end_credits()
	await test.frames(20)
	# in the game
	m.hide_all()
	_sample()
	Game.set_hour(17.5)
	Game.player.place(Vector3(2, 9.2, 5.8), PI)
	Game.player.cam.make_current()
	for q in [["marisol", "pool_edge"], ["freya", "lab"], ["scarlett", "piano"], ["naomi", "lighthouse"], ["isadora", "gazebo"]]:
		Game.put_at(q[0], q[1])
	Game.set_mode("play")
	await test.frames(60)
	var pic := folder + "/_sample_photo.jpg"
	m.get_viewport().get_texture().get_image().save_jpg(pic)
	Game.s["memories"] = [{"id": "a", "title": "The first evening", "file": pic, "day": 1}, {"id": "b", "title": "Golden hour by the pool", "file": pic, "day": 2},
		{"id": "c", "title": "Lost picture", "file": "", "day": 2}, {"id": "d", "title": "The first kiss: Marisol", "file": pic, "day": 3}]
	for i in MenuPhone.TABS.size():
		Game.set_mode("play")
		m.phone(i)
		await test.frames(40)
		await test.snap(folder, "phone_%d" % i)
		if i == 3:
			m.photo(MenuKit.image(pic), "Golden hour by the pool  ·  Day 2")
			await test.frames(40)
			await test.snap(folder, "photo")
		m._clear()
	await _keys(test)
	Game.set_mode("play")
	m.shop()
	await test.frames(40)
	await test.snap(folder, "shop")
	m._clear()
	Game.set_mode("play")
	m.pause()
	await test.frames(40)
	await test.snap(folder, "pause")
	m._save_screen()
	await test.frames(40)
	await test.snap(folder, "save")
	m.back()
	m._controls()
	await test.frames(40)
	await test.snap(folder, "controls")
	m.back()
	m._ask_title()
	await test.frames(40)
	await test.snap(folder, "confirm")
	m._clear()
	m.get_tree().paused = false
	Game.s["ending"] = "keeper"
	m.credits(true)
	await test.frames(110)
	await test.snap(folder, "ending_card")
	_press(KEY_ESCAPE)                 # skipping the credits after an ending lands on the title
	await test.frames(20)
	_want(test, Game.mode == "title" and m._stack.size() == 1 and m.cam.current, "skip after the ending returns to the title")
	var went := [false]
	m._start(func() -> void: went[0] = true)
	await test.frames(80)
	_want(test, went[0] and m._stack.is_empty() and Game.player.cam.current, "leaving the title hands over the camera")
	m.hide_all()

## Tab, Q/E and Esc as a player would press them.
func _keys(test: Node) -> void:
	m._clear()
	Game.set_mode("play")
	await test.frames(5)
	_press(KEY_TAB)
	await test.frames(20)
	_want(test, Game.mode == "menu" and m._stack.size() == 1, "Tab opens the phone")
	_press(KEY_E)
	await test.frames(5)
	_want(test, (m._stack.back().get_meta("phone") as MenuPhone).tab == 1, "E turns to the next tab")
	_press(KEY_Q)
	await test.frames(5)
	_want(test, (m._stack.back().get_meta("phone") as MenuPhone).tab == 0, "Q turns back")
	_press(KEY_TAB)
	await test.frames(20)
	_want(test, Game.mode == "play" and m._stack.is_empty(), "Tab closes the phone")
	_press(KEY_TAB)
	await test.frames(20)
	_press(KEY_ESCAPE)
	await test.frames(20)
	_want(test, Game.mode == "play" and m._stack.is_empty() and not m.get_tree().paused, "Esc closes the phone")
	_press(KEY_ESCAPE)
	await test.frames(20)
	_want(test, Game.mode == "menu" and m.get_tree().paused, "Esc pauses")
	m._settings()
	await test.frames(20)
	_press(KEY_ESCAPE)
	await test.frames(20)
	_want(test, m._stack.size() == 1 and m.get_tree().paused, "Esc leaves settings for the pause menu")
	_press(KEY_ESCAPE)
	await test.frames(20)
	_want(test, Game.mode == "play" and not m.get_tree().paused and m._stack.is_empty(), "Esc resumes")
	m.shop()
	await test.frames(20)
	Game.s["flags"].erase("kiosk")
	var had := int(Game.s["bag"]["rose"])
	var buy: Button
	for b: Button in m._stack.back().find_children("*", "Button", true, false):
		if b.text == "Take it" and not buy:
			buy = b
	buy.pressed.emit()
	await test.frames(10)
	_want(test, int(Game.s["bag"]["rose"]) == had + 1 and Game.mode == "play" and m._stack.is_empty(), "the kiosk gives one thing and closes")
	m.shop()
	await test.frames(20)
	_press(KEY_ESCAPE)
	await test.frames(20)
	_want(test, Game.mode == "play" and m._stack.is_empty(), "Esc closes the kiosk")
	Game.s["flags"].erase("kiosk")
	for c in Game.ui.toasts.get_children():
		c.free()

func _press(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)

func _want(test: Node, ok: bool, what: String) -> void:
	if ok:
		print("[menu] ok: ", what)
	else:
		test.bad("menu: " + what)

func _sample() -> void:
	var s: Dictionary = Game.s
	s["day"] = 3
	for q in [["marisol", 47, 2], ["freya", 22, 1], ["scarlett", 9, 0], ["naomi", 63, 3], ["isadora", 100, 5]]:
		s["aff"][q[0]] = q[1]
		s["hearts"][q[0]] = q[2]
		s["flags"]["met_" + q[0]] = true
	s["flags"]["loves_marisol"] = true
	s["flags"]["loves_naomi"] = true
	s["charm"] = {"fire": 9, "heart": 6, "wit": 2}
	s["bag"] = {"rose": 1, "shell": 5, "coconut": 1, "film": 2, "champagne": 1}
	s["quests"] = {"meet": "done", "letters": "on", "notebook": "on", "shells": "on", "turtles": "done"}
	s["letters"] = [1, 2, 4]
	s["messages"] = [{"who": "marisol", "text": "Waves at eight. Bring your courage, leave your shoes.", "day": 2, "read": true},
		{"who": "freya", "text": "The turtles say hello. Technically they say nothing. I am saying hello.", "day": 3, "read": false},
		{"who": "naomi", "text": "The light on the cliff at five is indecent. Come and be in it, or don't, and regret it quietly for the rest of your life.", "day": 3, "read": false}]

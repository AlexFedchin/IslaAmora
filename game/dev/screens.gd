extends Node
## What the player sees while playing (HUD, answers, hints), for the before/after page: in both versions, like beside.gd.
##   python dev/hidden.py engine:res://dev/screens.tscn --out=<folder> [--only=hud,talk]
## Copy screens.gd and screens.tscn into the old version's game/dev first. Uses only what both have; the rest is asked for first.
var main: Node
var out := ""

func _ready() -> void:
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	while Game.mode != "title":
		await get_tree().process_frame
	main.menu.hide_all()
	for v in ["steps", "hud", "talk", "together", "gold", "look", "hub_hint"]:
		if only.is_empty() or v in only:
			seed(3)
			await call(v)
			Game.ui.choices.get_children().map(func(c: Node) -> void: c.queue_free())
	print("[screens] done")
	get_tree().quit()

func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func snap(n: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out.path_join(n + ".jpg"), 0.92)
	print("[screens] ", n)

func hints(on: bool) -> void:
	if "hints" in Settings.v:
		Settings.v["hints"] = on

func begin(day: int, hour: float, on := false) -> void:
	hints(on)
	Game.fresh()
	Game.s["day"] = day
	Game.s["hour"] = hour
	Game.s["seen"].append("intro")
	for id: String in Game.IDS:
		Game.s["flags"]["met_" + id] = true
	for id: String in ["marisol", "naomi", "freya"]:
		Game.s["hearts"][id] = 2
		Game.s["aff"][id] = 46
	await Game.enter(false)
	await secs(2.0)

func with(id: String, mark: String, hour: float) -> void:
	Game.set_mode("talk")
	await Game.stage(mark, id, hour)
	for i: String in Game.IDS:
		Game.women[i].visible = i == id
	Game.women[id].look_at_me = Game.player.cam
	await secs(1.0)
	Game.set_mode("play")

func steps() -> void:                  # the first moments you can walk
	hints(true)
	Game.fresh()
	Game.s["seen"].append("intro")
	await Game.enter(false)
	await secs(6.0)
	await snap("steps")

func hud() -> void:                    # a morning with plans
	await begin(3, 9.5)
	for m in ["morning", "invite"]:       # the old one, the new one
		if Game.heat.has_method(m):
			Game.heat.call(m)
	await secs(5.0)
	await snap("hud")

func talk() -> void:                   # what you can do with her
	await begin(3, 11.0)
	await with("marisol", "terrace_rail", 11.0)
	Game.talk("marisol")
	for i in 40:
		await secs(0.5)
		if Game.ui.choices.get_child_count():
			break
		Game.ui.advanced.emit()
	await secs(1.2)
	await snap("talk")

func hub_hint() -> void:
	await begin(3, 11.0, true)
	await with("marisol", "terrace_rail", 11.0)
	Game.talk("marisol")
	for i in 40:
		await secs(0.5)
		if Game.ui.choices.get_child_count():
			break
		Game.ui.advanced.emit()
	await secs(1.6)
	await snap("hub_hint")

func together() -> void:
	if not Game.has_method("_together"):
		return
	await begin(4, 11.0)
	await with("marisol", "terrace_rail", 11.0)
	Game.set_mode("talk")
	Game.player.attend(Game.women["marisol"])
	Game.call("_do_together", "marisol", Game.call("_together", "marisol"))
	await secs(1.5)
	await snap("together")

func gold() -> void:
	await begin(3, 11.0, true)
	await with("naomi", "terrace_rail", 11.0)
	Game.set_mode("talk")
	Game.player.attend(Game.women["naomi"])
	Game.s["charm"] = {"fire": 6, "heart": 14, "wit": 4}
	if Game.get("guide"):
		Game.get("guide").show("gold")
	Game.ui.choose([{"text": "Then take one where I'm not ready.", "tag": "fire"}, {"text": "I'd rather look at you than at the camera.", "tag": "heart", "need": 10, "gold": true}, {"text": "Only if I get to keep the negatives. All of them.", "tag": "wit", "need": 10, "gold": true, "locked": true}])
	await secs(2.0)
	await snap("gold")

func look() -> void:
	await begin(4, 18.4, true)
	await with("naomi", "terrace_rail", 18.4)
	Game.set_mode("talk")
	Game.the_look("naomi", 11.0)
	await secs(2.0)
	await snap("look")
	if Game.get("guide"):
		Game.get("guide").closed.emit()
		await secs(2.0)
		await snap("look2")
	await secs(12.0)

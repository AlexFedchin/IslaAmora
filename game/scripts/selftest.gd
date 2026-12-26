extends Node
## Tests. Headless:  --selftest           plays the whole story many times with random choices, checks the paths.
## With pictures:  --shots=<folder> [--what=menus,minis,talk,…]

var main: Node
var fails: Array[String] = []

func run(m: Node, args: Dictionary) -> void:
	main = m
	Game.test = true
	if args.has("shots"):
		await shots(args["shots"], str(args.get("what", "")).split(",", false))
	elif args.has("walk"):
		await walk()
	else:
		await logic()
	print("[test] ", "FAILED %d" % fails.size() if fails.size() else "all good")
	if args.has("report"):                   # the exported game has no console
		var f := FileAccess.open(args["report"], FileAccess.WRITE)
		f.store_string("FAILED\n" + "\n".join(fails) if fails.size() else "all good")
		f.close()
	get_tree().quit(1 if fails.size() else 0)

func bad(t: String) -> void:
	fails.append(t)
	print("[test] BAD ", t)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func snap(folder: String, n: String) -> void:
	var bare := "--bare" in OS.get_cmdline_user_args()          # without captions and buttons
	if bare:
		Game.ui.root.modulate.a = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(folder + "/" + n + ".jpg", 0.9)
	Game.ui.root.modulate.a = 1.0
	print("[shot] ", n)

## Walk every path both ways with the real controls, then up to everything that can be used (--fixed-fps 60 makes it quick).
func walk() -> void:
	Game.fresh()
	Game.set_mode("play")
	Game.s["event"] = true
	await frames(30)
	for id in Game.IDS:                      # they'd be in the way
		Game.women[id].set_process(false)
		Game.women[id].set_physics_process(false)
		Game.women[id].global_position.y -= 60.0
	var n := 0
	for l in Build.links:
		var a := l.get_slice(" ", 0)
		var b := l.get_slice(" ", 1)
		for way in [[a, b], [b, a]]:
			n += 1
			var e: float = await _go(Build.nodes[way[0]], Build.nodes[way[1]], 0.7)
			if e > 0.7:
				bad("path %s > %s: stuck %.1f m short at %s" % [way[0], way[1], e, Game.player.global_position.snappedf(0.1)])
	Game.s["quests"] = {"notebook": "on", "turtles": "on"}
	var things := []
	for day in range(1, 8):
		Game.s["day"] = day
		Game._things()
		things.append_array(Build.uses.filter(func(u: Dictionary) -> bool: return day == 1 or str(u["id"]).begins_with("t_%d" % day)))
	for u in things:
		var at: Vector3 = u["at"]
		var from: Vector3 = Game._astar.get_point_position(Game._near_node(at))
		var e: float = await _go(from, at, float(u["reach"]) * 0.8)
		var eye := Game.player.eye().distance_to(at)
		if eye > float(u["reach"]) + 0.5:
			bad("use %s: %.1f m away at %s, coming from %s" % [u["id"], eye, Game.player.global_position.snappedf(0.1), from.snappedf(0.1)])
	var lagoon := World.me.spot("lagoon")
	for wet in [["pool", Vector3(-4.0, 8.2, 14.0), Vector3(4.8, 9.0, 7.4)], ["lagoon", lagoon + Vector3(0, 0.2, 0), Build.nodes["lagoon_in"]], ["sea", Vector3(0, -0.5, 125.0), Build.nodes["beach"]],
			["dock", Vector3(-68.0, -0.5, 112.0), Build.nodes["dock"]]]:
		var e: float = await _go(wet[1], wet[2], 1.0)
		if e > 1.0:
			bad("can't get out of the water: %s, %.1f m short at %s" % [wet[0], e, Game.player.global_position.snappedf(0.1)])
	Input.action_release("forward")
	print("[test] walked %d paths, %d things to use" % [n, things.size()])

func _go(a: Vector3, b: Vector3, near: float) -> float:
	var p: Player = Game.player
	p.place(a + Vector3(0, 0.1, 0))
	Input.action_press("forward")
	var left := int((a.distance_to(b) / 1.4 + 9.0) * 60.0)
	var best := INF
	var still := 0
	var aside := 0
	var tries := 0
	var d := 0.0
	while left > 0:
		left -= 1
		var v := b - p.global_position
		d = Vector2(v.x, v.z).length()
		if d < near and absf(v.y) < 2.4:
			break
		if d > best - 0.006 and aside == 0:
			still += 1
		best = minf(best, d)
		if still > 15:                       # round it, like anybody would
			if tries == 0 and p.get_slide_collision_count():
				var c := p.get_slide_collision(p.get_slide_collision_count() - 1)
				var o := c.get_collider() as CollisionObject3D
				var cs: Node = o.shape_owner_get_owner(o.shape_find_owner(c.get_collider_shape_index())) if o else null
				print("[walk] in the way at %s: %s %s" % [p.global_position.snappedf(0.1), o.get_path() if o else "?", (str(cs.shape.get_class()) + " " + str(cs.global_position.snappedf(0.1))) if cs is CollisionShape3D else ""])
			tries += 1
			still = 0
			aside = 25 + tries * 12
			best = d
		if aside > 0:
			aside -= 1
		p.yaw = atan2(-v.x, -v.z) + ((1.5 if tries % 2 else -1.5) if aside > 0 else 0.0)
		await get_tree().physics_frame
		Game.set_hour(12.0)
	return d

func logic() -> void:
	Game._marks()
	var near := 0
	for n in Build.marks:                    # everybody can get everywhere
		if Build.marks[n]["clip"] == "" or n.begins_with("sea_") or n in ["cove_wade", "reef", "reef_float"]:      # only something to look at, or out in the sea: only in scenes
			continue
		var p: Vector3 = Build.marks[n]["at"]
		var i := Game._near_node(p)
		var q := Game._astar.get_point_position(i)
		if q.distance_to(p) > 17.0:
			bad("mark %s is %.1f m from the paths" % [n, q.distance_to(p)])
		if Game._astar.get_point_path(Game._near_node(Vector3(0, 9, 5)), i).is_empty():
			bad("no way to " + n)
		near += 1
	print("[test] marks ", near, ", scenes ", Game.story.scenes.size())
	for id in Game.IDS:
		for n in range(1, 6):
			var sc := "%s_%d" % [id, n]
			if not Game.story.scenes.has(sc):
				bad("missing scene " + sc)
			elif n > 1 and not Build.marks.has(Game.story.meta(sc).get("at", "")):
				bad("scene %s: no mark %s" % [sc, Game.story.meta(sc).get("at", "")])
		for t in ["wait", "hello_1", "hello_2", "hello_3", "chat_1", "flirt_1", "gift_love", "gift_like", "gift_meh", "won", "lost", "bye_1", "bye_2", "bark_1"]:
			if not Game.story.scenes.has(id + "_" + t):
				bad("missing %s_%s" % [id, t])
	Game.story.fast = true
	Engine.time_scale = 4.0
	for round_ in 3:
		await play_week(round_)
	print("[test] now every scene once")
	for sc in Game.story.scenes:
		if Game.story.scenes[sc]["body"].is_empty():
			bad("empty scene " + sc)
		if not sc.begins_with("mail_"):
			for i in 2:
				await Game.story.run(sc)
	for id in Game.IDS + ["keeper", "friends", "alone"]:
		Game.fresh()
		for w in Game.IDS:
			Game.s["hearts"][w] = {"keeper": 3, "friends": 2}.get(id, 0)
		Game.s["letters"] = [1, 2, 3, 4, 5, 6, 7] if id == "keeper" else []
		Game.s["with"] = id if id in Game.IDS else ""
		await Game.finale()
		if Game.s["ending"] != id:
			bad("wanted ending %s, got %s" % [id, Game.s["ending"]])
	var never := []
	for sc in Game.story.scenes:
		if sc not in Game.story.trace and not sc.begins_with("mail_"):      # (messages are read, not played)
			never.append(sc)
	print("[test] scenes never reached: ", never)

func play_week(round_: int) -> void:
	Game.fresh()
	await Game.enter(true)
	var fav: String = Game.IDS[randi() % 6]
	print("[test] week %d, after %s" % [round_, fav])
	while Game.s["ending"] == "":
		var d: int = Game.s["day"]
		for h in 40:
			if Game.s["ending"] != "" or Game.s["day"] != d:
				break
			await _calm()
			var e := Game.event()
			if not e.is_empty() and Game.s["hour"] >= float(e["hour"]):
				Game.player.place(Build.marks[e["at"]]["at"] + Vector3(0, 0.1, 0))
				await frames(4)
				await _calm()
				continue
			var id: String = fav if randf() < 0.55 else Game.IDS[randi() % 6]
			Game.s["bag"]["rose"] = 1
			if Game.women[id].visible and Game._mark[id] != "":
				Game.talk.call(id)
				await _calm()
			Game.set_hour(Game.s["hour"] + 0.6)
			Game._half_hour()
			if Game.s["hour"] > 25.0:
				break
			if randf() < 0.25 and Game.s["letters"].size() < 7:
				Game.find_letter(Game.s["letters"].size() + 1)
				await _calm()
		if Game.s["ending"] == "":
			if Game.s["day"] >= 7 and "ev7" in Game.s["seen"]:
				await frames(30)
				if Game.s["ending"] == "":
					bad("the week never ends")
					return
				break
			Game.sleep()
			await frames(3)
			await _calm()
	await _calm()
	print("[test] ending: ", Game.s["ending"], "  hearts ", Game.s["hearts"], "  charm ", Game.s["charm"], " aff ", Game.s["aff"])

## Until no scene is running.
func _calm() -> void:
	await get_tree().process_frame
	var n := 0
	while Game.mode != "play" or Game.story.playing:
		await get_tree().process_frame
		n += 1
		if Game.s["ending"] != "" and not Game.story.playing:
			return
		if n > 20000:
			bad("stuck in mode %s, scene %s" % [Game.mode, Game.story.trace.back()])
			Game.set_mode("play")
			return

func shots(folder: String, what: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	if "none" in what:
		return
	if what.size() and what[0].begins_with("scene:"):
		for w in what:
			await tour(folder, w.trim_prefix("scene:"))
		return
	if "fly" in what:                                         # developer mode
		Game.fresh()
		await Game.enter(false)
		Settings.v["dev"] = true
		var d: DevMode = main.find_child("DevMode", false, false)
		await frames(60)
		d.start()
		for i in [4, 0]:
			d.jump(i)
			await frames(90)
			await snap(folder, "fly%d" % i)
		d.stop()
		return
	if what.size() and what[0].begins_with("mark:"):          # mark:<name>:<who>[:hour] - as you see her there, and from the side
		Game.fresh()
		Game.s["event"] = true
		for w in what:
			var p := w.split(":")
			var hour := float(p[3]) if p.size() > 3 else 11.0
			Game.set_mode("talk")
			await Game.stage(p[1], p[2], hour)
			for id in Game.IDS:
				Game.women[id].visible = p[2] == "all" or id in p[2].split(",")
			await frames(70)
			if p[2] != "all":
				Game.player.attend(Game.women[p[2].get_slice(",", 0)], 50.0)
				await frames(110)
			await snap(folder, "%s_you" % p[1])
			var cam := Camera3D.new()
			Game.world.add_child(cam)
			var t: Vector3 = Game.women[p[2].get_slice(",", 0) if p[2] != "all" else "freya"].body_point()
			cam.fov = 45
			var side := Basis(Vector3.UP, 0.9) * (Game.player.global_position - t)
			side.y = 0.0
			cam.global_position = t + side.normalized() * (3.6 if p[2] != "all" else 6.0) + Vector3(0, 1.5, 0)
			cam.look_at(t)
			cam.make_current()
			await frames(10)
			await snap(folder, "%s_side" % p[1])
			cam.queue_free()
			Game.player.cam.make_current()
			Game.player.attend(null)
		return
	if what.is_empty() or "minis" in what or what[0].begins_with("mini:"):
		var kinds := ["dance", "cocktails", "photo", "stars", "song"] if not what[0].begins_with("mini:") else [what[0].substr(5)]
		Game.fresh()
		Game.set_hour(21.0)
		for k in kinds:
			var path := "res://scripts/mini_%s.gd" % k
			if not ResourceLoader.exists(path):
				bad("no " + path)
				continue
			var who: String = {"dance": "marisol", "cocktails": "bianca", "photo": "naomi", "stars": "freya", "song": "scarlett"}[k]
			Game.put_at(who, {"dance": "dance", "cocktails": "bar", "photo": "cliff", "stars": "dock_side", "song": "piano"}[k])
			var w: Woman = Game.women[who]
			Game.player.place(w.global_position + Vector3(0, 0.05, 1.6))
			Game.player.attend(w)
			await frames(60)
			Game.set_mode("mini")
			var m: Control = (load(path) as GDScript).new()
			Game.ui.root.add_child(Kit.full(m))
			var got := [-1.0]
			m.done.connect(func(x: float) -> void: got[0] = x)
			m.start({"who": who, "level": 2, "demo": true})      # demo: plays itself
			for i in 6:
				await get_tree().create_timer(2.6).timeout
				if not is_instance_valid(m):
					break
				await snap(folder, "mini_%s_%d" % [k, i])
			var t := 0.0
			while got[0] < 0.0 and t < 90.0:
				await get_tree().create_timer(0.5).timeout
				t += 0.5
			print("[test] mini %s scored %.2f" % [k, got[0]])
			if got[0] < 0.0:
				bad("mini %s never ends" % k)
			m.queue_free()
			Game.set_mode("play")
	if what.is_empty() or "menus" in what:
		if main.menu.has_method("shots"):
			await main.menu.shots(self, folder)

## Play a scene as a player sees it, with a picture every few lines and at every choice.
##   --what=scene:marisol_2,scene:ev1
func tour(folder: String, id: String) -> void:
	Game.fresh()
	Game.skip_minis = true
	Game.s["day"] = 1
	var meta: Dictionary = Game.story.meta(id)
	var over := [false]
	var who: String = meta.get("who", "")
	Game.set_mode("play")
	if who in Game.IDS and id.begins_with(who + "_") and id.right(1).is_valid_int() and id.get_slice_count("_") == 2:
		var n := int(id.right(1))
		Game.s["day"] = 2 if n > 1 else 1
		Game.s["hearts"][who] = n - 1
		Game.s["aff"][who] = 90
		Game.s["day"] = 6 if n > 3 else 5
		Game.s["event"] = true
		Game.set_hour(maxf(float(str(meta.get("hours", "10-20")).get_slice("-", 0)) + 0.5, 9.0))
		Game.put_at(who, meta.get("at", {"marisol": "surf_sea", "freya": "pools", "scarlett": "piano", "naomi": "lighthouse", "isadora": "terrace_rail", "bianca": "bar"}[who]))
		var k: Dictionary = Build.marks[meta.get("at", {"marisol": "surf_sea", "freya": "pools", "scarlett": "piano", "naomi": "lighthouse", "isadora": "terrace_rail", "bianca": "bar"}[who])]
		Game.player.place(k["at"] + (Basis(Vector3.UP, k["yaw"]) * Vector3(0, 0.05, -1.8) if k["you"] == Vector3.INF else k["you"] * 1.4))
		await frames(50)
		var run := func() -> void:
			await Game.talk(who)
			over[0] = true
		run.call()
	elif id.begins_with("ev"):
		var e: Dictionary = {}
		for d in Game.EVENTS:
			for q in Game.EVENTS[d]:
				if q["id"] == id:
					Game.s["day"] = d
					e = q
		Game.s["event"] = true
		Game.set_hour(e["hour"])
		for i in Game.IDS:
			Game.s["hearts"][i] = 4
			Game.s["aff"][i] = 60
		var run := func() -> void:
			await Game.story.run(id)
			over[0] = true
		Game.set_mode("talk")
		run.call()
	else:
		if id == "end_keeper":
			Game.s["flags"]["saved"] = true
		Game.set_mode("talk")
		Game.set_hour(21.0 if id.begins_with("end") else 16.0)
		for i in Game.IDS:
			Game.women[i].visible = false
			Game.s["hearts"][i] = 4
			Game.s["aff"][i] = 60
		var run := func() -> void:
			await Game.story.run(id)
			over[0] = true
		run.call()
	var n_ := 0
	var lines := 0
	var quiet := 0.0
	while not over[0] and n_ < 60:
		await get_tree().create_timer(0.25).timeout
		quiet += 0.25
		if Game.ui.choices.get_child_count() > 0:
			await get_tree().create_timer(0.8).timeout
			await snap(folder, "%s_%02d" % [id, n_])
			n_ += 1
			Game.ui.picked.emit(randi() % Game.ui.choices.get_child_count())
			quiet = 0.0
		elif Game.ui.talk.visible or Game.ui.story_l.visible:
			await get_tree().create_timer(1.1).timeout
			Game.ui.text_l.visible_characters = -1
			if lines % 3 == 0:
				await snap(folder, "%s_%02d" % [id, n_])
				n_ += 1
			lines += 1
			Game.ui.advanced.emit()
			quiet = 0.0
		elif quiet > 3.0:                       # the look, a kiss, the sky
			await snap(folder, "%s_%02d" % [id, n_])
			n_ += 1
			quiet = 0.0
	if not over[0]:
		bad("scene never ends: " + id)
	Game._after()
	await Game.ui.fade(false, 0.1)

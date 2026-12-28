class_name Moments
extends Node
## Small things to do on the island that need nobody: sitting down where it is beautiful, skipping stones, wild flowers,
## the stakes somebody has put in the ground, and the old house with the red door.

const STAKES := [Vector2(-49.0, -61.5), Vector2(-79.5, -63.0), Vector2(-110.3, -32.6), Vector2(-24.0, -46.5), Vector2(3.4, -64.2), Vector2(48.6, -23.6), Vector2(81.6, -54.6), Vector2(99.6, -14.6), Vector2(122.4, 5.6), Vector2(-70.0, 23.0)]
const FLOWERS := [Vector2(-31.0, -54.8), Vector2(13.4, -69.0), Vector2(-90.2, -54.2), Vector2(-105.2, -17.2), Vector2(44.2, -26.2), Vector2(28.0, -84.0), Vector2(-52.0, -61.0), Vector2(71.6, -44.8), Vector2(-3.4, -47.6), Vector2(96.2, -28.0), Vector2(-60.0, 18.0), Vector2(18.0, 41.6)]
const WHO := ["marisol", "freya", "scarlett", "naomi", "isadora", "bianca"]
signal over

var on := ""                      # the place you are sitting at
var _back := Transform3D()
var _yaw := 0.0
var _said := 0.0
var _sat := 0.0
var _look_round := 1.0
var _aim: Meter

# ------------------------------------------------------------------ sitting down
func quiet() -> Array:
	if not Game.s["flags"].has("quiet"):
		Game.s["flags"]["quiet"] = []
	return Game.s["flags"]["quiet"]

## The places by name (some have more than one seat).
static func names() -> Array:
	var out := []
	for q in Nooks.sits:
		if q["name"] not in out:
			out.append(q["name"])
	return out

func sit(id: String) -> void:
	if Game.mode != "play":
		return
	var k: Dictionary = Nooks.sits.filter(func(q: Dictionary) -> bool: return q["id"] == id)[0]
	var p := Game.player
	_back = p.global_transform
	on = id
	Game.set_mode("sit")
	p.velocity = Vector3.ZERO
	p.sitting = true
	Sfx.play("towel", -16.0, 0.8)
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_parallel()
	t.tween_property(p, "global_position", (k["at"] as Vector3) - Vector3(0, 0.02, 0), 0.9)
	_yaw = p.yaw
	t.tween_method(func(v: float) -> void: p.yaw = lerp_angle(_yaw, k["yaw"], v), 0.0, 1.0, 0.9)
	t.tween_property(p, "pitch", -0.03, 0.9)
	p.seated = 0.90
	_said = 1.6
	_sat = 0.0
	var had := quiet()
	if k["name"] not in had:
		had.append(k["name"])
		Game.quest("quiet")
		var all := names().size()
		Game.ui.toast("%s: %d of %d" % [k["name"], had.size(), all], "star", Kit.GOLD, "sparkle")
		if had.size() == all:
			Game.quest("quiet", "done")
			Game.add_charm("heart", 2)
			Game.memory("quiet", "Every quiet place on the island", true)
	Game.changed.emit()

func stand() -> void:
	if on == "":
		return
	on = ""
	Game.ui.hint("")
	var p := Game.player
	p.seated = 0.0
	p.sitting = false
	p.global_position = _back.origin
	p.reset_physics_interpolation()
	Game.ui.caption("", Color.WHITE, "", 0.0)
	Game.set_mode("play")

## What goes through your head there: by the place first, then by the hour.
func _thought() -> String:
	var h := fposmod(Game.s["hour"], 24.0)
	var part := "night" if h >= 20.5 or h < 5.0 else ("morning" if h < 11.0 else ("day" if h < 16.5 else "sunset"))
	var seen: Array = Game.s["flags"].get("thoughts", [])
	for id in ["sit_" + on, "sit_" + part]:
		if not Game.story.scenes.has(id):
			continue
		var body: Array = Game.story.scenes[id]["body"]
		for i in body.size():
			var key := "%s%d" % [id, i]
			if key not in seen:
				seen.append(key)
				Game.s["flags"]["thoughts"] = seen
				return body[i]["text"]
	return ""

func _process(dt: float) -> void:
	_look_round -= dt
	if _look_round <= 0.0 and Game.mode == "play" and Game.world and Game.player:
		_look_round = 1.0
		_arrive()
	if on == "":
		return
	if Game.mode != "sit":
		on = ""
		Game.player.sitting = false
		return
	var before: float = Game.s["hour"]
	var e := Game.event()
	var due: bool = not e.is_empty() and before >= float(e["hour"]) - 0.03 and before < float(e["hour"]) + 1.0
	if not due:
		Game.set_hour(before + dt * 6.0 / Game.HOUR)      # an hour in eight seconds or so: the light moves while you watch
		if int(before * 2.0) != int(Game.s["hour"] * 2.0):
			Game._half_hour()
	_said -= dt
	_sat += dt
	if _said <= 0.0:
		var t := _thought()
		_said = 11.0
		if t != "":
			Game.ui.caption("", Color.WHITE, t, 7.5)
	Game.ui.hint("[E]  Stand up")
	if _sat > 1.0 and (Input.is_action_just_pressed("use") or Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("jump")) or due or Game.s["hour"] >= 25.9:
		stand()

## New places introduce themselves once.
const FIND := {"spring": ["The hot spring", 11.0], "redhouse": ["The house with the red door", 13.0], "wreck": ["The old boat", 11.0], "orchard": ["The kitchen garden", 10.0]}
func _arrive() -> void:
	var p := Game.player.global_position
	for n: String in FIND:
		var f := n + "_found"
		if Game.s["flags"].has(f):
			continue
		var q := Game.world.spot(n)
		if Vector2(p.x - q.x, p.z - q.z).length() < float(FIND[n][1]) and absf(p.y - q.y) < 6.0:
			Game.s["flags"][f] = true
			Game.ui.toast(FIND[n][0], "star", Kit.GOLD, "sparkle")
			if n == "spring":
				Game.ui.caption("", Color.WHITE, Game.story.scenes["spring_first"]["body"][0]["text"], 9.0)
			Game.changed.emit()

# ------------------------------------------------------------------ skipping stones
class Meter extends Control:
	var v := 0.0                  # where the hand is, 0..1
	var held := false
	func _init() -> void:
		set_anchors_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.80)
		var r := size.y * 0.11
		draw_arc(c, r, PI * 1.15, PI * 1.85, 48, Color(0, 0, 0, 0.45), 14.0, true)
		draw_arc(c, r, PI * 1.15, PI * 1.85, 48, Color(1, 1, 1, 0.55), 4.0, true)
		draw_arc(c, r, PI * (1.15 + 0.7 * 0.62), PI * (1.15 + 0.7 * 0.78), 16, Kit.GOLD, 10.0, true)
		var a := PI * (1.15 + 0.7 * v)
		draw_circle(c + Vector2(cos(a), sin(a)) * r, 9.0 if held else 7.0, Color.WHITE)

## Hold, and let go when the hand is low and level. Five stones.
func skip(y: float) -> void:
	if Game.mode != "play":
		return
	Game.set_mode("sit")
	var p := Game.player
	p.sitting = true
	p.velocity = Vector3.ZERO
	_aim = Meter.new()
	Game.ui.add_child(_aim)
	var best := 0
	await get_tree().process_frame
	for i in 5:
		_aim.v = 0.0
		_aim.held = false
		while Input.is_action_pressed("use"):          # let go of the last one first
			await get_tree().process_frame
		while not Input.is_action_pressed("use"):
			Game.ui.hint("[E]  Hold, and let go low and level      [Esc]  Enough      Stone %d of 5" % (i + 1))
			await get_tree().process_frame
			if Game.mode != "sit" or Input.is_action_just_pressed("pause"):
				i = 9
				break
			_aim.queue_redraw()
		if i == 9:
			break
		_aim.held = true
		var t := 0.0
		while Input.is_action_pressed("use"):
			t += get_process_delta_time()
			_aim.v = 0.5 - 0.5 * cos(t * 3.3)
			_aim.queue_redraw()
			Game.ui.hint("")
			await get_tree().process_frame
		var off := absf(_aim.v - 0.70)
		best = maxi(best, await throw(y, clampf(1.0 - off * 2.6, 0.0, 1.0)))
	_aim.queue_free()
	p.sitting = false
	if Game.mode == "sit":
		Game.set_mode("play")
	Game.ui.hint("")
	var was := int(Game.s["flags"].get("skips", 0))
	if best > was:
		Game.s["flags"]["skips"] = best
		Game.ui.toast("%d skips. Your best yet" % best, "star", Kit.GOLD, "sparkle")
	_seen_by(best)
	over.emit()

## Somebody near you has been counting.
func _seen_by(n: int) -> void:
	if n < 6 or Game.s["flags"].get("skip_seen", 0) == Game.s["day"]:
		return
	for id in Game.IDS:
		var w: Woman = Game.women[id]
		if w.visible and Game.s["flags"].has("met_" + id) and w.global_position.distance_to(Game.player.global_position) < 16.0:
			Game.s["flags"]["skip_seen"] = Game.s["day"]
			w.react("amused")
			Game.add_aff(id, 2)
			return

## One stone. How well it was let go: 0..1. Returns how often it touched the water.
func throw(y: float, how: float) -> int:
	var p := Game.player
	var dir := Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -1)
	var at := p.cam.global_position + dir * 0.6 + Vector3(0, -0.55, 0)
	var n := Props.make("beachstones", {"only": ["rock_005"], "size": 0.075})
	Game.world.add_child(n)
	Sfx.play("whoosh_soft", -10.0, 1.4)
	var hops := 1 + roundi(pow(how, 1.7) * 11.0)
	var speed := 9.0 + how * 7.0
	var first := maxf(3.0, (at.y - y) * 4.0 + 2.0)
	var from := at
	var done := 0
	for i in hops:
		var long := first if i == 0 else maxf(0.35, (1.2 + 2.6 * how) * pow(0.80, i))
		var to := from + dir * long
		to.y = y
		var high := 0.05 if i == 0 else 0.10 + long * 0.13
		var secs := long / speed
		var t := 0.0
		while t < 1.0:
			t = minf(1.0, t + get_process_delta_time() / maxf(0.02, secs))
			n.position = from.lerp(to, t) + Vector3(0, high * 4.0 * t * (1.0 - t), 0)
			n.rotation.y += 0.7
			await get_tree().process_frame
		if Game.world.height(to.x, to.z) > y + 0.02:       # it has come ashore
			break
		done += 1
		_ring(to)
		Sfx.play("splash_small", -14.0 - i * 0.8, 1.35 + i * 0.05)
		from = to
		speed *= 0.93
	n.queue_free()
	if done > 1:
		Game.ui.caption("", Color.WHITE, "%d" % done if done < 9 else "%d. Somewhere a gull applauds." % done, 1.6)
	return done

func _ring(at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.90
	t.outer_radius = 1.0
	t.rings = 32
	t.ring_segments = 6
	var k := StandardMaterial3D.new()
	k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	k.albedo_color = Color(0.9, 0.97, 1.0, 0.5)
	k.roughness = 0.2
	t.material = k
	m.mesh = t
	m.scale = Vector3(0.05, 0.02, 0.05)
	m.position = at + Vector3(0, 0.012, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.world.add_child(m)
	var w := create_tween().set_parallel()
	w.tween_property(m, "scale", Vector3(0.85, 0.02, 0.85), 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	w.tween_property(k, "albedo_color:a", 0.0, 1.5)
	w.chain().tween_callback(m.queue_free)

# ------------------------------------------------------------------ what lies along the paths today
func things(_r: RandomNumberGenerator) -> void:
	var s := Game.s
	var w := Game.world
	for i in 5:
		var q: Vector2 = FLOWERS[(int(s["day"]) * 5 + i) % FLOWERS.size()]
		Game._thing("t_f%d_%d" % [s["day"], i], "flowers", Vector3(q.x, w.height(q.x, q.y) - 0.01, q.y), "Pick some wild flowers")
	if s["day"] < 4 or s["quests"].get("stakes", "") == "done":
		return
	for i in STAKES.size():
		if "stake%d" % i in s["seen"]:
			continue
		var q: Vector2 = STAKES[i]
		var at := Vector3(q.x, w.height(q.x, q.y), q.y)
		var n := _stake(i)
		n.position = at
		w.add_child(n)
		Game._placed.append(n)
		Build.use("t_stake%d" % i, at + Vector3(0, 0.75, 0), "Pull out the stake", func() -> void: _pull(i, n), 2.4)

func _stake(i: int) -> Node3D:
	var root := Node3D.new()
	var wood := Mats.pbr("Planks012", 0.8, Color(0.95, 0.86, 0.66), {"uv": 1})
	var orange := Mats.flat(Color(1.0, 0.36, 0.04), 0.7)
	var part := func(size: Vector3, at: Vector3, m: Material, turn := Vector3.ZERO) -> void:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = size
		b.material = m
		mi.mesh = b
		mi.position = at
		mi.rotation = turn
		root.add_child(mi)
	part.call(Vector3(0.035, 1.15, 0.035), Vector3(0, 0.42, 0), wood)
	part.call(Vector3(0.045, 0.10, 0.045), Vector3(0, 0.90, 0), orange)
	part.call(Vector3(0.004, 0.045, 0.34), Vector3(0.05, 0.80, 0.14), orange, Vector3(0.5, 0.5, 0.2))
	part.call(Vector3(0.004, 0.045, 0.28), Vector3(-0.03, 0.78, 0.13), orange, Vector3(0.8, -0.2, -0.1))
	root.rotation = Vector3(0.05 * sin(i * 3.0), i * 1.3, 0.05 * cos(i * 2.0))
	return root

func _pull(i: int, n: Node3D) -> void:
	var s := Game.s
	if "stake%d" % i in s["seen"]:
		return
	s["seen"].append("stake%d" % i)
	Build.unuse("t_stake%d" % i)
	Game._placed.erase(n)
	Sfx.play("pickup", -4.0, 0.7)
	var t := create_tween().set_parallel()
	t.tween_property(n, "position:y", n.position.y + 0.9, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(n, "rotation:z", 1.4, 0.5)
	t.chain().tween_callback(n.queue_free)
	var had := stakes()
	Game.quest("stakes")
	if had == 1:
		Game.ui.caption("", Color.WHITE, Game.story.scenes["stake_first"]["body"][0]["text"], 7.0)
	elif had == STAKES.size():
		s["flags"]["stakes_out"] = true
		Game.quest("stakes", "done")
		Game.add_charm("wit", 2)
		for m in Game.story.scenes["stake_all"]["body"]:
			if m["k"] == "say":
				Game.message(m["who"], m["text"])
	else:
		Game.ui.toast("Stakes: %d of %d" % [had, STAKES.size()], "star", Kit.GOLD)
	Game.changed.emit()

func stakes() -> int:
	return range(STAKES.size()).filter(func(i: int) -> bool: return "stake%d" % i in Game.s["seen"]).size()

# ------------------------------------------------------------------ the house with the red door
func _scene(id: String, once := true) -> void:
	if Game.mode != "play" or once and id in Game.s["seen"]:
		return
	Game.set_mode("talk")
	await Game.story.run(id)
	if once and id not in Game.s["seen"]:
		Game.s["seen"].append(id)
	Game._after()

func red_door() -> void:
	if Game.mode != "play":
		return
	Game.set_mode("talk")
	Sfx.hold = "mystery"
	Sfx.music("mystery")
	Game.world.nooks.open_door()
	await Game.wait(1.5)
	Game.s["flags"]["red_found"] = true
	await Game.story.run("red_found")
	Game.quest("red")
	Game._after()

## The list on the table: what is done is crossed out. When all of it is, there is something behind the last page.
func red_list() -> void:
	if not Game.s["flags"].has("red_found"):
		return
	if done() == 6 and "red_all" not in Game.s["seen"]:
		await _scene("red_all")
		Game.quest("red", "done")
		return
	await _scene("red_list", false)

func done() -> int:
	return WHO.filter(func(id: String) -> bool: return Game.s["flags"].has("red_" + id)).size()

func gramophone() -> void:
	if Game.mode != "play":
		return
	Sfx.track = ""
	Sfx.music("date")
	Game.ui.caption("", Color.WHITE, Game.story.scenes["red_record"]["body"][randi() % Game.story.scenes["red_record"]["body"].size()]["text"], 6.0)

func boat() -> void:
	await _scene("old_boat", false)

func bell() -> void:
	Sfx.play("bell", -4.0, 0.72)
	if not Game.s["flags"].has("rang"):
		Game.s["flags"]["rang"] = true
		Game.ui.caption("", Color.WHITE, Game.story.scenes["light_bell"]["body"][0]["text"], 6.5)

## After every talk: what has changed on the hill.
func check() -> void:
	var f: Dictionary = Game.s["flags"]
	if done() >= 3:
		f["red_three"] = true
	if done() == 6:
		f["red_all"] = true
	if Game.world and Game.world.nooks:
		Game.world.nooks.refresh()

# ------------------------------------------------------------------ Lawyer
## He repeats everything and charges for it.
const SAID := [
	["", "ONE COIN! ONE COIN!"],
	["", "Objection! ...Mango!"],
	["", "The tide table is WRONG. The tide table is WRONG. I will write to somebody."],
	["", "Is it five o'clock? It's five o'clock! IT'S NINE IN THE MORNING, BIANCA."],
	["", "No further questions! Peanut!"],
	["", "Where's my earring? Where's my earring? WHERE'S MY EARRING?"],
	["marisol", "Corazón! Corazón! ...No, too much. Corazón. ...Ay, just say hello, Marisol."],
	["freya", "I'll have a water. I'll have a water and I am completely calm."],
	["scarlett", "One more song. One more. Is somebody in tonight? I'm not looking. I'M NOT LOOKING."],
	["naomi", "Did you see how the light sat on them? Chéri. Chéri. Did you SEE?"],
	["isadora", "A glass of the white. No, I'm not waiting for anyone. ...Is that clock right?"],
	["bianca", "Lawyer, do I look all right? Lawyer? Be honest. NOT THAT HONEST."],
	["red_found", "Trespass! Trespass! TRESPASS!"],
	["red_all", "Red door! Red door! Whose door? OUR DOOR!"],
	["saved", "White teeth, bad hat! Bye-bye! BYE-BYE!"]]

func lawyer() -> void:
	if Game.mode != "play":
		return
	if int(Game.s["money"]) < 1:
		Sfx.play("parrot_2", -6.0)
		Game.ui.caption("", Color.WHITE, "Lawyer turns his back. He doesn't work for nothing.", 4.0)
		return
	Game.add_money(-1)
	var can := SAID.filter(func(q: Array) -> bool:
		return q[0] == "" or Game.s["flags"].has(q[0]) or (q[0] in WHO and int(Game.s["hearts"][q[0]]) >= 2))
	var n := int(Game.s["flags"].get("lawyer", 0))
	Game.s["flags"]["lawyer"] = n + 1
	var line: Array = can[can.size() - 1 - (n % can.size())]        # the news first
	Sfx.play(["parrot_1", "parrot_2", "parrot_3"].pick_random(), -5.0)
	Game.ui.caption("Lawyer", Color(1.0, 0.62, 0.35), line[1], 6.0)

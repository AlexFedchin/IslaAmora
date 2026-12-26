class_name Heat
extends Node
## Risk and closeness: her mood of the day and lines that miss, who knows about whom, evenings with two invitations, texts with an answer,
## bets and records, The Look, leaning in for a kiss, women who walk up to you, the search in the storm. `Game.heat`; words in heat.txt.

var close_ := 0.0                # 0..1: how near her face is; the sound follows it
var pulse := 0.0                 # a scene can ask for more heartbeat
var _beat := 0.0
var _breath := 2.0

func _init() -> void:
	name = "Heat"

# --------------------------------------------------------------- what stays between weeks
const BOOK := "user://book.json"
var book := {"best": {}, "streak": 0, "scenes": [], "last": ""}

func _ready() -> void:
	if FileAccess.file_exists(BOOK) and not Settings.testing:
		var d = JSON.parse_string(FileAccess.get_file_as_string(BOOK))
		if d is Dictionary:
			for k in d:
				book[k] = d[k]

func _keep() -> void:
	if Game.test or Settings.testing:
		return
	var f := FileAccess.open(BOOK, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(book))

## The scenes the gallery shows: id pattern -> its name there.
const MOMENTS := [["%s_1", "First words"], ["%s_2", "A spark"], ["%s_3", "The date"], ["%s_4", "The secret"], ["%s_5", "The first kiss"], ["%s_swim", "The swim"],
	["night_%s", "After the salsa"], ["knock_%s", "A knock at the door"], ["found_%s", "Out in the storm"], ["candle_%s", "One candle"], ["know_%s", "The hard question"], ["end_%s", "The lantern"]]

func saw(scene: String) -> void:
	if scene in book["scenes"]:
		return
	for id in Game.IDS:
		for m in MOMENTS:
			if (m[0] as String) % id == scene:
				book["scenes"].append(scene)
				_keep()
				return

func ended(name_: String) -> void:
	if name_ in Game.IDS:
		book["last"] = name_
		_keep()

func best(kind: String) -> float:
	return float(book["best"].get(kind, 0.0))

## Returns true if it is a new record.
func record(kind: String, r: float) -> bool:
	if r <= best(kind) + 0.004:
		return false
	var first: bool = not book["best"].has(kind)
	book["best"][kind] = snappedf(r, 0.001)
	_keep()
	return not first

# --------------------------------------------------------------- her mood, and lines that miss
const MISSES := {"guarded": "fire", "tender": "wit", "restless": "heart"}
const CUES := {"guarded": "She keeps half a step more distance than usual today.", "tender": "She isn't laughing as easily as usual today.", "restless": "She can't stand still today. Nothing heavy, say her eyes.", "open": ""}
const FACES := {"guarded": "serious", "tender": "soft", "restless": "smirk", "open": "smile"}

func mood(id: String) -> String:
	if int(Game.s["day"]) < 2:
		return "open"
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %d %d" % [id, int(Game.s["day"]), int(Game.s.get("seed", 7))])
	var k := r.randf()
	return "open" if k < 0.34 else ("guarded" if k < 0.56 else ("tender" if k < 0.78 else "restless"))

func cue(id: String) -> String:
	return CUES[mood(id)]

## How a line lands: 0 it misses; otherwise what its affection is multiplied with.
func landing(id: String, tag: String, gold: bool, scene: String, simple: bool) -> float:
	if tag not in ["fire", "heart", "wit"] or not Game.WOMEN.has(id):
		return 1.0
	if gold:
		return 1.25
	var k := 1.2 if tag in Game.WOMEN[id]["likes"] else 0.8
	var small := "_chat_" in scene or "_flirt_" in scene          # only there: the big scenes are written to go on
	if small and simple:
		if MISSES.get(mood(id), "") == tag:
			return 0.0
		if tag == "fire" and int(Game.s["hearts"][id]) < 2 and tag not in Game.WOMEN[id]["likes"]:      # too early
			return 0.0
	if tag == "fire" and int(Game.s["hearts"][id]) >= 3:
		k *= 1.25                                 # the same line, later, lands harder
	return k

# --------------------------------------------------------------- who knows about whom
func involved() -> Array:
	return Game.IDS.filter(func(i: String) -> bool:
		return Game.s["flags"].has("kissed_" + i) or Game.s["flags"].has("almost_" + i) or int(Game.s["hearts"][i]) >= 4)

func rumour(id: String) -> bool:
	var l := involved()
	return l.size() >= 2 if id == "any" else Game.s["flags"].has("rumour") and l.size() >= 2 and id in l

## You said it was her. The others you were close to hear of it.
func chosen(id: String) -> void:
	Game.s["flags"]["chosen_" + id] = true
	for i in involved():
		if i != id:
			Game.s["flags"]["cool_" + i] = true
			Game.s["aff"][i] = maxi(0, int(Game.s["aff"][i]) - 8)

func ready_for(id: String) -> bool:
	return int(Game.s["hearts"][id]) >= 4 and not Game.s["flags"].has("lied_" + id)

## What she says before anything else when something stands between you. "" if nothing does.
func before(id: String) -> String:
	var f: Dictionary = Game.s["flags"]
	if f.has("lied_" + id):
		return id + "_cool"
	for k in ["cool_", "unread_"]:
		if f.has(k + id):
			f.erase(k + id)
			return id + ("_cool" if k == "cool_" else "_unread")
	return ""

# --------------------------------------------------------------- two invitations, one evening
func invitations() -> void:
	Game.s["tonight"] = []
	var d := int(Game.s["day"])
	if d not in [3, 4, 5]:
		return
	var l: Array = Game.IDS.filter(func(i: String) -> bool: return int(Game.s["hearts"][i]) in [1, 2, 3] and Game.scene_ready(i))
	if l.size() < 2:
		return
	l.sort_custom(func(a: String, b: String) -> bool: return Game.s["aff"][a] > Game.s["aff"][b])
	Game.s["tonight"] = [l[0], l[1]]
	Game.ui.toast("%s and %s have both asked for you today. There's only time for one of them." % [Game.WOMEN[l[0]]["name"], Game.WOMEN[l[1]]["name"]], "heart", Kit.CORAL)

## You went to one of them: the other one waits for nothing.
func kept(id: String) -> void:
	var l: Array = Game.s.get("tonight", [])
	if id in l:
		for o in l:
			if o != id:
				Game.s["flags"]["scene_" + o] = Game.s["day"]
				Game.s["flags"]["missed_" + o] = true
		Game.s["tonight"] = []

func morning() -> void:
	for id in Game.s.get("tonight", []):                # you went to neither
		Game.s["flags"]["missed_" + id] = true
	for id in Game.IDS:
		if Game.s["flags"].has("missed_" + id):
			Game.s["flags"].erase("missed_" + id)
			Game.s["aff"][id] = maxi(0, int(Game.s["aff"][id]) - 3)
			Game.message(id, _first("mail_missed_" + id))
	for m in Game.s["messages"]:                 # left without an answer
		if m.has("scene") and not m.has("you") and not m.has("old"):
			m["old"] = true
			Game.s["flags"]["unread_" + str(m["who"])] = true
			Game.s["aff"][m["who"]] = maxi(0, int(Game.s["aff"][m["who"]]) - 1)
	invitations()

func _first(scene: String) -> String:
	return Game.story.scenes[scene]["body"][0]["text"]

# --------------------------------------------------------------- texts late in the evening
func half_hour() -> void:
	var h: float = Game.s["hour"]
	if h >= 21.5 and int(Game.s["flags"].get("texted", 0)) != int(Game.s["day"]) and int(Game.s["day"]) != 6:
		var l := []
		for id in Game.IDS:
			for n in [1, 2]:
				var sc := "mail_t_%s_%d" % [id, n]
				if int(Game.s["hearts"][id]) >= 1 and sc not in Game.s["seen"] and not Game.s["flags"].has("lied_" + id):
					for i in 1 + int(Game.s["hearts"][id]):
						l.append([id, sc])
					break
		if l.size() and randf() < 0.55:
			var q: Array = l.pick_random()
			Game.s["flags"]["texted"] = Game.s["day"]
			Game.s["seen"].append(q[1])
			Game.message(q[0], _first(q[1]))
			Game.s["messages"][-1]["scene"] = q[1]
	_maybe_come()

func answers(m: Dictionary) -> Array:
	return Game.story.scenes[m["scene"]]["body"][1]["options"]

func answer(m: Dictionary, i: int) -> void:
	var o: Dictionary = answers(m)[i]
	m["you"] = o["text"]
	Game.add_charm(o["tag"], 1)
	for n in o["body"]:
		if n["k"] == "say":
			m["back"] = n["text"]
		elif n["k"] == "do" and n["a"][0] == "aff":
			Game.add_aff(n["a"][1], int(n["a"][2]))

# --------------------------------------------------------------- she comes to you
var beside := ""                 # who walks with you
var _left := 0.0
var _met := false
var _next := 0.0

func _maybe_come() -> void:
	if beside != "" or Game.mode != "play" or int(Game.s["day"]) < 2 or Game.world.storm > 0.4 or int(Game.s["flags"].get("came", 0)) == int(Game.s["day"]) or not searching.is_empty():
		return
	var e: Dictionary = Game.event()
	if (not e.is_empty() and float(Game.s["hour"]) > float(e["hour"]) - 1.6) or Game.player.swim or Game.player.riding or randf() < 0.35:
		return
	var l: Array = Game.IDS.filter(func(i: String) -> bool:
		var w: Woman = Game.women[i]
		var d := w.global_position.distance_to(Game.player.global_position)
		return int(Game.s["hearts"][i]) >= 2 and not Game.s["flags"].has("lied_" + i) and w.visible and not w.swimming and not w.afloat() and not w.laid() and w.outfit != "swim" and d > 7.0 and d < 75.0 \
			and not (Game.scene_ready(i) and Game.in_time(Game.next_scene(i))))
	if l.is_empty():
		return
	l.sort_custom(func(a: String, b: String) -> bool: return Game.s["aff"][a] > Game.s["aff"][b])
	come(l[0])

func come(id: String) -> void:
	Game.s["flags"]["came"] = Game.s["day"]
	beside = id
	_left = 110.0
	_met = false
	_next = 0.0
	var w: Woman = Game.women[id]
	w.stand("idle-subtle")
	w.laps = []
	w.down = 0.0

func leave() -> void:
	if beside == "":
		return
	var id := beside
	beside = ""
	Game._mark[id] = "?"
	if Game.mode == "play":
		Game._send(id)

func _walk(dt: float) -> void:
	var w: Woman = Game.women[beside]
	var p: Player = Game.player
	var d := w.global_position.distance_to(p.global_position)
	_left -= dt
	_next -= dt
	if _left <= 0.0 or p.swim or p.riding or d > 95.0:
		leave()
		return
	if not _met and d < 2.6 and not Voice.busy():
		_met = true
		_left = 75.0
		w.look_at_me = p.cam
		w.walk_path.clear()
		w.face_to(p.global_position)
		w.react("glad")
		Game._met_at[beside] = Time.get_ticks_msec() * 0.001
		Game.speak(beside, Game.story.scenes["%s_come_%d" % [beside, 1 + randi() % 2]]["body"][0])
		Game.s["aff"][beside] = mini(100, int(Game.s["aff"][beside]) + 2)
		_next = 1.6
	if _next > 0.0:
		return
	_next = 0.25
	var side := Basis(Vector3.UP, p.yaw) * Vector3(0.95, 0, -0.25)
	if _met and d < 1.7 and Vector2(p.velocity.x, p.velocity.z).length() < 0.4:      # you stand, so she stands, and looks at you
		w.walk_path.clear()
		w.face_to(p.global_position)
		w.look_at_me = p.cam
		return
	var goal := p.global_position + (side + Vector3(p.velocity.x, 0, p.velocity.z) * 1.1 if _met else Vector3.ZERO)      # where you will be, or she is always late
	var path: Array[Vector3] = [goal]
	if d > 5.0 and not _clear(w.global_position, goal):          # round the houses; for a while, or she'd turn back to the first corner each time
		path = Game.route(w.global_position, goal)
		_next = 3.0
	w.go(path, Callable(), clampf(Vector2(p.velocity.x, p.velocity.z).length() + (w.global_position.distance_to(goal) - 0.4) * 0.7, 1.0, 4.4) if _met else clampf(0.9 + d * 0.22, 1.2, 3.0))
	if d < 5.0:
		w.look_at_me = p.cam

func _clear(a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > 1.2 or a.distance_to(b) > 25.0:
		return false
	for i in 6:                                      # not through the sea, or down a bank
		var p := a.lerp(b, i / 5.0)
		if Game.world.height(p.x, p.z) < 0.15:
			return false
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.6, 0), b + Vector3(0, 0.6, 0), 1)
	return Game.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# --------------------------------------------------------------- a knock at night
func knock() -> void:
	var d := int(Game.s["day"])
	if d not in [2, 3, 4] or Game.world.storm > 0.3:
		return
	var l: Array = Game.IDS.filter(func(i: String) -> bool: return int(Game.s["hearts"][i]) >= (2 if d < 4 else 3) and "knock_" + i not in Game.s["seen"] and not Game.s["flags"].has("lied_" + i))
	if l.is_empty() or (not Game.test and randf() > 0.75):
		return
	l.sort_custom(func(a: String, b: String) -> bool: return Game.s["aff"][a] > Game.s["aff"][b])
	var id: String = l[0]
	Game.s["seen"].append("knock_" + id)
	Game.set_mode("talk")
	Sfx.play("knock", -2.0)
	await Game.ui.narrate("You're almost asleep when somebody knocks. Very quietly. As if they hoped you wouldn't hear.")
	Sfx.hold = "date"
	await Game.story.run("knock_" + id)
	Game.player.attend(null)
	Sfx.hold = ""

# --------------------------------------------------------------- bets
func bet() -> bool:
	var i: int = await Game.ui.choose([{"text": "Just for fun"}, {"text": "Bet you a dare I'm good at this", "tag": "fire"}])
	return i == 1

func settle(id: String, kind: String, r: float, before_: float) -> void:
	var need := maxf(0.6, minf(before_, 0.92))
	var won := r >= need
	await Game.story.run("%s_bet_%s" % [id, "won" if won else "lost"])
	if won:
		Game.add_aff(id, 5)
		Game.add_money(15)
		Game.s["flags"]["dare_" + id] = true
	else:
		Game.add_aff(id, 3)
		Game.add_charm("wit", 1)

# --------------------------------------------------------------- The Look
## Three beats: you find her eyes; she looks at your mouth and says something to make you break; and then it is a question of who looks away first.
func look(id: String, secs: float) -> float:
	var w: Woman = Game.women[id]
	var p: Player = Game.player
	var ring := Game.LookRing.new()
	Game.ui.root.add_child(Kit.full(ring))
	Game.ui.talk.visible = false
	var was := w.face
	p.attend(w, 25.0)
	Game.come_near(id, 0.95)
	var hard: float = 0.30 + 0.035 * int(Game.s["hearts"][id])
	p.wobble = hard
	var mouth := Marker3D.new()
	mouth.position = Vector3(0, -0.075, 0)
	p.cam.add_child(mouth)
	await Game.wait(1.0)
	secs = maxf(secs, 10.0)
	var t := 0.0
	var held := 0.0
	var step := 0
	var broke := false
	while t < secs:
		var dt := Game.get_process_delta_time()
		await get_tree().process_frame
		t += dt
		var off := p._lead.length()
		var good := off < 0.105
		held = clampf(held + (dt if good else -dt * 0.35), 0.0, secs)
		ring.value = held / (secs * 0.8)
		ring.off = p._lead
		ring.good = good
		pulse = ring.value
		Game.ui.pulse(maxf(0.0, sin(_beat * PI)) * ring.value * 0.5)
		p._look_fov = lerpf(27.0, 19.0, ring.value)
		match step:
			0:
				if t > secs * 0.28:
					step = 1
					w.look_at_me = mouth
					w.react("slow")
					ring.line = "She's looking at your mouth"
			1:
				if t > secs * 0.42:
					step = 2
					w.look_at_me = p.cam
					w.face = "flirt"
					var n: Dictionary = Game.story.scenes["%s_look_%d" % [id, 1 + randi() % 2]]["body"][0]
					w.talking = true
					Voice.say(id, n["text"])
					ring.line = "“%s”" % n["text"]
					p.wobble = hard * 1.75
			2:
				if t > secs * 0.74:
					step = 3
					w.talking = false
					p.wobble = hard * 1.25
					ring.line = "Don't look away now"
			3:
				if t > secs * 0.90 and ring.value > 0.72 and not broke:      # she breaks first
					broke = true
					w.react("flutter")
					w.shy_eyes = 1.0
					ring.line = "She looked away first"
					p.wobble = 0.0
					Sfx.play("sparkle", -14.0)
		if step != 2:
			w.face = "dreamy" if ring.value > 0.75 else ("flirt" if ring.value > 0.35 else was)
	ring.queue_free()
	mouth.queue_free()
	Game.ui.pulse(0.0)
	pulse = 0.0
	w.talking = false
	w.shy_eyes = 0.0
	w.look_at_me = p.cam
	p.wobble = 0.0
	p.attend(w, 38.0)
	var r := clampf(held / (secs * 0.8), 0.0, 1.0)
	Game.add_charm("fire", 1 if r > 0.6 else 0)
	return r

# --------------------------------------------------------------- the last few centimetres are yours
## Hold to lean in; she comes the rest of the way. Leave it, and you both stay a breath apart: false. `sure`: an ending, where she won't wait for ever.
func lean(id: String, sure := false) -> bool:
	if Game.story.fast:
		await get_tree().process_frame
		return sure or randf() < 0.85
	var w: Woman = Game.women[id]
	var p: Player = Game.player
	var d := 1.02
	var t := 0.0
	var idle := 0.0
	Game.come_near(id, d)
	Game.ui.hint("Hold  E  to lean in" + ("" if sure else "      S  to stay where you are"))
	var mouth := Marker3D.new()
	mouth.position = Vector3(0, -0.075, 0)
	p.cam.add_child(mouth)
	await Game.wait(0.5)
	var out := true
	while true:
		await get_tree().process_frame
		if Game.mode == "menu":
			continue
		var dt := Game.get_process_delta_time()
		t += dt
		var on := Input.is_action_pressed("use") or Input.is_action_pressed("next") or Input.is_action_pressed("forward")
		idle = 0.0 if on else idle + dt
		d = clampf(d - dt * 0.13, 0.0, 1.02) if on else minf(1.02, d + dt * 0.07)
		var k := smoothstep(1.02, 0.78, d)
		p.slide_to = null
		Game.come_near(id, d)
		p._look_fov = lerpf(31.0, 25.0, k)
		pulse = 0.35 + 0.65 * k
		Game.ui.pulse(0.30 * k)
		w.face = "dreamy" if k > 0.35 else "flirt"
		w.look_at_me = mouth if k > 0.3 and fmod(t, 2.6) < 1.0 else p.cam
		if d <= 0.79:                      # and now she does
			break
		if not sure and (Input.is_action_pressed("back") or idle > 9.0):
			out = false
			break
		if sure and idle > 7.0:
			break
	Game.ui.hint("")
	w.look_at_me = p.cam
	mouth.queue_free()
	if not out:
		pulse = 0.0
		Game.ui.pulse(0.0)
		w.react("flutter")
		Game.come_near(id, 1.05)
		await Game.story._play(Game.story.scenes[id + "_notyet"]["body"])
		Game.add_aff(id, 6)
		p.attend(w, minf(40.0, Story.near(w) + 6.0))
	return out

# --------------------------------------------------------------- out in the storm
## where she is, what to look for
const STORM := {"marisol": ["surf", "The surf shack"], "freya": ["lab_talk", "The marine lab"], "scarlett": ["lagoon", "The lagoon"], "naomi": ["lighthouse", "The lighthouse"], "isadora": ["gazebo", "The gazebo"], "bianca": ["bar_front", "The Tipsy Parrot"]}
var searching := {}              # who, at, since
var _torch: SpotLight3D
var _gust := 0.0
var _drop := 4.0
signal _found

func search() -> void:
	var id: String = Game.closest()
	await Game.story._play(Game.story.scenes["storm_missing"]["body"])
	await Game.ui.narrate("%s isn't here. Through the glass, a long way down in the dark, there's one small light: %s." % [Game.WOMEN[id]["name"], (STORM[id][1] as String).to_lower()])
	var m: Dictionary = Build.marks[STORM[id][0]]
	if not Game.story.fast:
		await Game.ui.fade(true, 0.8)
		for i in Game.IDS:
			Game.women[i].visible = i == id
		Game.put_at(id, STORM[id][0])
		Game.women[id].wet = 1.0
		Game.women[id].stand("idle-foldarms")
		Game.set_hour(20.4)
		Game.world.set_storm(1.0, true)
		Game.player.attend(null)
		Game.player.seated = 0.0
		Game.player.place(Vector3(-1.0, Villa.F + 0.1, 4.0), PI)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.72, 0.42)
		glow.light_energy = 2.6
		glow.omni_range = 9.0
		Game.world.add_child(glow)
		glow.global_position = (m["at"] as Vector3) + Vector3(0.7, 1.3, 0.4)
		Game.world.halo(glow.global_position, 3.0, Color(1.0, 0.72, 0.42), 0.8)
		torch(true)
		searching = {"who": id, "at": m["at"], "t": 0.0}
		_drop = 4.0
		Game.set_mode("play")
		Game.ui.fade(false, 1.0)
		await _found
		searching = {}
		Game.player.push = Vector3.ZERO
		Game.set_mode("talk")
		Game.women[id].look_at_me = Game.player.cam
		Game.women[id].face_to(Game.player.global_position)
		Game.player.attend(Game.women[id], 40.0)
		glow.queue_free()
	await Game.story._play(Game.story.scenes["found_" + id]["body"])
	saw("found_" + id)
	Game.story.trace.append("found_" + id)
	torch(false)
	for i in Game.IDS:
		Game.women[i].visible = true

func torch(on: bool) -> void:
	if on and _torch == null:
		_torch = SpotLight3D.new()
		_torch.spot_range = 34.0
		_torch.spot_angle = 27.0
		_torch.spot_angle_attenuation = 1.4
		_torch.light_energy = 7.0
		_torch.light_color = Color(1.0, 0.95, 0.84)
		_torch.shadow_enabled = true
		_torch.position = Vector3(0.22, -0.2, 0.0)
		Game.player.cam.add_child(_torch)
	elif not on and _torch:
		_torch.queue_free()
		_torch = null

func goal() -> String:
	if searching.is_empty():
		return ""
	return "Find %s\n%s, %d m" % [Game.WOMEN[searching["who"]]["name"], STORM[searching["who"]][1], int(Game.player.global_position.distance_to(searching["at"]))]

func _storm(dt: float) -> void:
	searching["t"] += dt
	var p: Player = Game.player
	_gust += dt
	var g := pow(maxf(0.0, sin(_gust * 0.55)), 3.0)           # the wind comes in blows
	p.push = Vector3(1.0, 0, -0.45).normalized() * g * 1.7
	p.shake = maxf(p.shake, g * 0.5)
	_drop -= dt
	if _drop <= 0.0:
		_drop = randf_range(3.5, 8.0)
		_coconut()
	if p.global_position.distance_to(Game.women[searching["who"]].global_position) < 3.6:
		_found.emit()

## The palms throw what they have.
func _coconut() -> void:
	var p: Player = Game.player
	var at := p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(randf_range(-3.0, 3.0), 0, randf_range(-7.0, -3.0))
	var y := Game.world.height(at.x, at.z)
	if y < 0.4 or absf(y - p.global_position.y) > 2.0:
		return
	var n := Props.make("coconut")
	Game.world.add_child(n)
	n.global_position = Vector3(at.x, y + 11.0, at.z)
	var tw := n.create_tween()
	tw.tween_property(n, "global_position:y", y + 0.05, 1.05).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(n, "rotation", Vector3(4, 2, 5), 1.05)
	tw.tween_callback(func() -> void:
		Sfx.at("coconut", n.global_position, 2.0, 0.8)
		if n.global_position.distance_to(p.global_position) < 4.0:
			p.shake = 1.0)
	tw.tween_interval(20.0)
	tw.tween_callback(n.queue_free)

# --------------------------------------------------------------- each frame
func _process(dt: float) -> void:
	if Game.player == null or Game.world == null:
		return
	var p: Player = Game.player
	var to := 0.0
	if p._look is Woman and Game.mode in ["talk", "mini"]:
		to = smoothstep(1.35, 0.70, p.cam.global_position.distance_to((p._look as Woman).eye_point()))
	to = maxf(to, pulse)
	close_ = lerpf(close_, to, 1.0 - exp(-dt * 1.8))
	Sfx.near = close_
	# two beats of a heart, felt in the hands as well
	var was := _beat
	_beat += dt * lerpf(1.0, 1.75, close_)
	if close_ > 0.25 and floorf(_beat) != floorf(was):
		Pad.rumble(0.25 * close_, 0.55 * close_, 0.11)
	_breath -= dt
	if _breath <= 0.0:
		_breath = randf_range(2.8, 4.6)
		if close_ > 0.55 and not Voice.busy() and p._look is Woman:
			Sfx.play("breath", lerpf(-26.0, -15.0, close_), {"scarlett": 0.92, "naomi": 0.94, "isadora": 0.95, "marisol": 1.05, "bianca": 1.08}.get((p._look as Woman).id, 1.0) * randf_range(0.97, 1.03))
	if Game.mode == "play":
		if beside != "":
			_walk(dt)
		if not searching.is_empty():
			_storm(dt)

extends Node
## The state of the game and the rules: days, clock, who is where, closeness, gifts, phone, events.

signal changed

const WOMEN := {
	"marisol": {"name": "Marisol", "full": "Marisol Reyes", "age": 27, "from": "Cartagena, Colombia", "job": "surf teacher, salsa addict", "color": Color(1.0, 0.62, 0.42),
		"likes": ["fire", "wit"], "loves": ["sunglasses", "coconut"], "meh": ["book"], "about": "Barefoot since birth. Teaches surfing by day and salsa by night, and flirts the way other people breathe."},
	"freya": {"name": "Freya", "full": "Dr Freya Lindqvist", "age": 31, "from": "Gothenburg, Sweden", "job": "marine biologist", "color": Color(0.58, 0.82, 1.0),
		"likes": ["heart", "wit"], "loves": ["shell", "book"], "meh": ["champagne"], "about": "Speaks fluent octopus, awkward human. Dry as sand and softer than she admits."},
	"scarlett": {"name": "Scarlett", "full": "Scarlett Voss", "age": 29, "from": "London, England", "job": "rock singer in hiding", "color": Color(1.0, 0.42, 0.50),
		"likes": ["fire", "heart"], "loves": ["vinyl", "champagne"], "meh": ["shell"], "about": "Walked off a stage in front of forty thousand people and never said why. Bites. Mostly on request."},
	"naomi": {"name": "Naomi", "full": "Naomi Baptiste", "age": 30, "from": "Fort-de-France, Martinique", "job": "photographer", "color": Color(1.0, 0.80, 0.42),
		"likes": ["heart", "fire"], "loves": ["film", "hat"], "meh": ["sunglasses"], "about": "Sees everything, says half of it, slowly. Has never let anyone take a picture of her."},
	"isadora": {"name": "Isadora", "full": "Isadora Valente", "age": 34, "from": "Positano, Italy", "job": "owner of the villa", "color": Color(0.86, 0.72, 1.0),
		"likes": ["wit", "heart"], "loves": ["perfume", "rose"], "meh": ["coconut"], "about": "Owns the villa, the silence in a room, and one secret too many. Never raises her voice. Never needs to."},
	"bianca": {"name": "Bianca", "full": "Bianca Valente", "age": 26, "from": "Positano, Italy, born in Seoul", "job": "bartender, professional little sister", "color": Color(1.0, 0.58, 0.78),
		"likes": ["wit", "fire"], "loves": ["chocolates", "necklace"], "meh": ["perfume"], "about": "Runs the Tipsy Parrot, wins every bet, loses every earring. Isadora's little sister, adopted from Seoul as a baby, and tired of the word little."},
}
const IDS := ["marisol", "freya", "scarlett", "naomi", "isadora", "bianca"]
const ITEMS := {                              # name, whether it lies on the kiosk, what it says about itself
	"rose": ["A bunch of roses", true, "Red, obvious, effective."], "chocolates": ["Heart-shaped chocolates", true, "Melting fast. Hurry."],
	"perfume": ["Perfume, Notte Blu", true, "Fig, salt and bad decisions."], "necklace": ["Silver necklace", true, "A tiny lantern on a chain."],
	"sunglasses": ["Vintage sunglasses", true, "Everyone looks better in these."], "book": ["A book of sea poems", true, "Somebody has underlined the good parts."],
	"hat": ["Straw hat", true, "Shade for a beautiful face."], "champagne": ["A bottle of champagne", true, "Cold. For now."],
	"film": ["A roll of film", true, "36 chances."], "vinyl": ["Rare vinyl", true, "Side B is the good side."],
	"flowers": ["Wild flowers", false, "Picked this morning, still wet. She will know you walked for them."],
	"shell": ["A sea shell", false, "Found on the beach. Somebody on this island knows its name in Latin."], "coconut": ["A coconut", false, "Heavier than it looks. Like feelings."],
}
const SCHED := {
	"marisol": [[8, "surf_sea"], [11, "surf"], [14, "pool_edge"], [17, "surf_sea"], [19.5, "dance"], [23, "terrace_fire"]],
	"freya": [[8, "pools"], [11, "lab"], [15, "dock_end"], [18, "lab_talk"], [21, "dock_side"], [24, "library"]],
	"scarlett": [[8, ""], [10, "piano"], [13, "lagoon"], [16, "sofa"], [19, "guitar_room"], [21.5, "roof_side"]],
	"naomi": [[8, "lighthouse"], [11, "studio"], [14, "garden"], [17, "cliff"], [20, "bar_side"], [23, "balcony"]],
	"isadora": [[8, "terrace_yoga"], [10, "desk"], [13, "dining"], [16, "gazebo"], [19, "terrace_rail"], [22, "library"]],
	"bianca": [[8, "kitchen"], [11, "bar"], [15, "bar_front"], [17, "bar"], [24.5, "bar_side"]],
}
const NEED := [0, 0, 14, 34, 54, 74]             # affection a heart scene asks for
const DAYFOR := [0, 1, 1, 2, 3, 4]               # and the first day it can happen
## What happens, day by day. `soft`: it can be missed; the others wait for you.
const EVENTS := {
	1: [{"hour": 19.5, "id": "ev1", "at": "terrace_toast", "goal": "Welcome toast on the terrace, 19:30", "card": "The invitation"}],
	2: [{"hour": 14.0, "id": "ev2", "at": "party_you", "goal": "Pool party on the terrace, 14:00", "card": "Seven towels"}],
	3: [{"hour": 13.5, "id": "ev3a", "at": "towel_you", "goal": "Beach day by the volleyball net, 13:30", "card": "The net", "soft": true},
		{"hour": 20.5, "id": "ev3", "at": "fire0", "goal": "Bonfire on the beach, 20:30", "card": "Never have I ever"}],
	4: [{"hour": 21.5, "id": "ev4", "at": "dock_end", "goal": "Falling stars, end of the dock, 21:30", "card": "Falling stars"}],
	5: [{"hour": 20.5, "id": "ev5", "at": "dance", "goal": "Salsa night at the Tipsy Parrot, 20:30", "card": "Salsa night"}],
	6: [{"hour": 18.0, "id": "ev6", "at": "sofa", "goal": "The storm is coming. Be in the living room by 18:00", "card": "The storm"}],
	7: [{"hour": 10.0, "id": "ev7a", "at": "pool_rim", "goal": "One last swim at the villa pool, 10:00", "card": "The last swim", "soft": true},
		{"hour": 20.0, "id": "ev7", "at": "beach_l", "goal": "Lantern Night on the beach, 20:00", "card": "Lantern Night"}],
}
## Where they go when a day has its own plans: who -> [days, from, to, mark, only with this flag]. Before SCHED, after events and heart scenes.
const PLANS := {
	"marisol": [[[2], 16.0, 18.0, "pool_lap"], [[4, 5], 14.0, 16.5, "pool_arms"], [[7], 14.0, 17.0, "towel0"], [[3, 5], 23.0, 26.0, "bar_side"]],
	"freya": [[[2], 15.8, 17.5, "pool_rim2"], [[4], 14.0, 16.0, "towel1"], [[5], 12.0, 14.0, "pool_rim"], [[7], 14.0, 17.0, "towel1"]],
	"scarlett": [[[2, 4, 5], 13.0, 17.5, "pool_sun1"], [[3], 15.0, 17.5, "towel2"], [[7], 13.0, 17.0, "pool_sun1"]],
	"naomi": [[[2], 15.8, 18.0, "pool_sun2"], [[4], 14.0, 16.8, "cove_sun"], [[5], 14.0, 16.0, "pool_sun2"], [[7], 14.0, 17.0, "towel3"]],
	"isadora": [[[4, 5, 6, 7], 8.0, 9.5, "pool_lap", "isa_swims"], [[2], 15.8, 17.0, "pool_sun0"], [[4], 14.0, 15.5, "pool_sun0"]],
	"bianca": [[[2], 15.8, 17.0, "pool_float"], [[4], 12.5, 14.8, "pool_float"], [[5], 13.5, 15.0, "pool_towel"], [[7], 14.0, 16.8, "towel5"], [[4], 23.0, 24.5, "roof"]],
}
const DAYCARD := {2: "This afternoon: the pool", 3: "Sand first. Fire later", 4: "Tonight: falling stars", 5: "Tonight: salsa", 6: "The air is too still", 7: "Lantern Night"}
const GOLD := [10, 13, 20]                      # what golden answers ask for
const HOUR := 45.0                               # seconds per game hour
const LETTERS := {1: "library", 2: "lighthouse", 3: "cove", 4: "gazebo", 5: "lagoon", 6: "dock", 7: "cliff"}

var s := {}
var mode := "title"                              # title, play, talk, mini, menu, load
var world: World
var player: Player
var ui: Ui
var story: Story
var heat: Heat
var hands: Hands
var moments: Moments
var guide: Guide
var women := {}
var main: Node
var slot := 0
var _mark := {}                                  # who -> the mark she is at or walking to
var skip_minis := false             # tests
var _astar: AStar3D
var _names: Array[String] = []
var _bark := 12.0
var _amb := 0.0
var test := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fresh()
	for a in {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "run": [KEY_SHIFT], "jump": [KEY_SPACE],
			"use": [KEY_E], "phone": [KEY_TAB], "pause": [KEY_ESCAPE], "next": [KEY_SPACE, KEY_ENTER, KEY_E], "photo": [KEY_P]}.keys():
		var keys: Array = {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "run": [KEY_SHIFT], "jump": [KEY_SPACE],
			"use": [KEY_E], "phone": [KEY_TAB], "pause": [KEY_ESCAPE], "next": [KEY_SPACE, KEY_ENTER, KEY_E], "photo": [KEY_P]}[a]
		InputMap.add_action(a)
		for k in keys:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("next", m)
	var pads := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0]}
	for a in pads:
		var j := InputEventJoypadMotion.new()
		j.axis = pads[a][0]
		j.axis_value = pads[a][1]
		InputMap.action_add_event(a, j)
	for a in {"use": JOY_BUTTON_A, "next": JOY_BUTTON_A, "phone": JOY_BUTTON_Y, "pause": JOY_BUTTON_START, "run": JOY_BUTTON_LEFT_STICK, "jump": JOY_BUTTON_X}:
		var b := InputEventJoypadButton.new()
		b.button_index = {"use": JOY_BUTTON_A, "next": JOY_BUTTON_A, "phone": JOY_BUTTON_Y, "pause": JOY_BUTTON_START, "run": JOY_BUTTON_LEFT_STICK, "jump": JOY_BUTTON_X}[a]
		InputMap.action_add_event(a, b)
	story = Story.new()
	add_child(story)
	heat = Heat.new()
	add_child(heat)
	guide = Guide.new()
	add_child(guide)
	hands = Hands.new()
	add_child(hands)
	moments = Moments.new()
	add_child(moments)
	story.read_all()

func fresh() -> void:
	s = {"day": 1, "hour": 16.0, "charm": {"fire": 0, "heart": 0, "wit": 0}, "aff": {}, "hearts": {}, "talked": {}, "flirted": {}, "gifted": {}, "chat": {}, "flirt": {},
		"bag": {}, "letters": [], "flags": {}, "quests": {}, "messages": [], "memories": [], "seen": [], "event": false, "shells": [], "ending": "", "with": "", "played": 0.0, "invited": "", "hints": [], "seed": randi() % 100000}
	for id in IDS:
		s["aff"][id] = 0
		s["hearts"][id] = 0

# --------------------------------------------------------------- saves
func save_path(n: int) -> String:
	return "user://save_%d.json" % n

func save_game(n := 0) -> void:
	if test:
		return
	var d := s.duplicate(true)
	d["saved"] = Time.get_datetime_string_from_system(false, true).substr(0, 16)
	var f := FileAccess.open(save_path(n), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

func peek(n: int) -> Dictionary:
	if not FileAccess.file_exists(save_path(n)):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path(n)))
	return d if d is Dictionary else {}

func load_game(n: int) -> void:
	var d := peek(n)
	if d.is_empty():
		return
	fresh()
	for k in d:
		s[k] = d[k]
	s["day"] = int(s["day"])
	s.erase("money")                             # saves from when there were coins
	for g in ["aff", "hearts", "charm", "bag", "chat", "flirt", "talked", "flirted", "gifted"]:
		for k in s[g]:
			s[g][k] = int(s[g][k])
	s["letters"] = (s["letters"] as Array).map(func(x: Variant) -> int: return int(x))
	s["shells"] = (s["shells"] as Array).map(func(x: Variant) -> int: return int(x))
	for m in s["messages"]:
		m["day"] = int(m["day"])
	await enter(false)

func endings_seen() -> Array:
	if FileAccess.file_exists("user://endings.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://endings.json"))
		if d is Array:
			return d
	return []

# --------------------------------------------------------------- starting
## Out of the game. Godot itself can crash while it tidies up after a long evening, so it isn't asked to.
func leave() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	OS.kill(OS.get_process_id())

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if mode in ["play", "dev"] and not test and heat.searching.is_empty() and not player.riding:
			save_game(0)
		leave()

func new_game() -> void:
	fresh()
	await enter(true)

func enter(first: bool) -> void:
	await ui.fade(true, 1.2)
	guide.clear()
	Reports.note("game", {"new": first, "day": s["day"]})
	_marks()
	heat.beside = ""
	set_hour(s["hour"])
	world.set_storm(0.0, true)
	world.power = true
	world.shower = 0.0
	Sfx.hold = ""
	set_mode("play")
	for id in IDS:
		var w: Woman = women[id]
		w.visible = true
		_mark[id] = ""
		_send(id, true)
	_things()
	world.nooks.refresh()
	if first:
		mode = "talk"
		await story.run("intro")
		s["seen"].append("intro")
		_after()
		quest("meet")
	else:
		player.place(Vector3(6.4, Villa.U + 0.1, -4.0), PI)
	set_mode("play")
	ui.fade(false, 1.5)

func set_mode(m: String) -> void:
	mode = m
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if m in ["play", "talk", "sit"] else Input.MOUSE_MODE_VISIBLE
	if player:
		player.free = m == "play"

# --------------------------------------------------------------- time
func set_hour(h: float) -> void:
	s["hour"] = h
	if world:
		world.set_hour(h)

func part_of_day() -> String:
	var h := fposmod(s["hour"], 24.0)
	return "Night" if h < 5.0 or h >= 21.0 else ("Morning" if h < 12.0 else ("Afternoon" if h < 17.5 else "Evening"))

func event() -> Dictionary:
	if not s["event"]:
		for e: Dictionary in EVENTS.get(s["day"], []):
			if e["id"] not in s["seen"] and not (e.has("soft") and s["hour"] > float(e["hour"]) + 2.0):
				return e
	return {}

func goal() -> String:
	if heat.goal() != "":
		return heat.goal()
	var e := event()
	if not e.is_empty():
		if s["hour"] >= float(e["hour"]) - 0.02:
			return "Everyone is waiting:\n" + e["goal"].get_slice(",", 0)
		if s["day"] == 1 or s["hour"] > float(e["hour"]) - 4.0:
			return e["goal"]
	for id in IDS:
		if scene_ready(id) and in_time(next_scene(id)):
			return "%s has a moment for you" % WOMEN[id]["name"]
	if s["hour"] >= 24.0:
		return "Late. Your bed is waiting"
	return e["goal"] if not e.is_empty() else ("The evening is yours. Your bed ends the day" if s["hour"] >= 18.0 else "The day is yours")

## Who has asked for you today, and where: a second line under the goal. "" if nobody has.
func invited() -> String:
	var id: String = s.get("invited", "")
	if id == "" or not scene_ready(id) or not heat.searching.is_empty():
		return ""
	var m := story.meta(next_scene(id))
	return "%s would like to see you\n%s, %s" % [WOMEN[id]["name"], m.get("where", ""), m.get("when", "any time")]

func _process(dt: float) -> void:
	if mode == "play" and world:
		s["played"] = float(s["played"]) + dt
		var e := event()
		var stop: bool = not heat.searching.is_empty() or not e.is_empty() and s["hour"] >= float(e["hour"]) + 0.9 and not e.has("soft")
		if not stop:
			var before: float = s["hour"]
			s["hour"] = before + dt / HOUR
			world.set_hour(s["hour"])
			if int(before * 2.0) != int(s["hour"] * 2.0):
				_half_hour()
			if s["hour"] >= 26.0:
				sleep()
		if not e.is_empty() and s["hour"] >= float(e["hour"]) - 0.02 and not player.riding:
			heat.leave()
			var p: Vector3 = Build.marks[e["at"]]["at"]
			if player.global_position.distance_to(p) < 9.0:
				_begin_event(e)
		_bark -= dt
		if _bark <= 0.0 and heat.searching.is_empty() and heat.beside == "" and not player.riding:
			_bark = randf_range(16.0, 34.0)
			_say_hello()
		if Input.is_action_just_pressed("use") and not player.target.is_empty():
			_use(player.target)
		elif Input.is_action_just_pressed("photo"):
			PhotoMode.open()
	_amb -= dt
	if _amb <= 0.0 and world and player:
		_amb = 0.5
		_ambience()
		if mode == "play":
			_notice()

func _half_hour() -> void:
	heat.half_hour()
	for id in IDS:
		_send(id)
	changed.emit()

func _ambience() -> void:
	var p := player.eye() if mode not in ["title", "dev"] else get_viewport().get_camera_3d().global_position
	if world.under:
		Sfx.ambience({"underwater": 0.9})
		return
	var d := 200.0                               # to the sea
	for i in 12:
		var a := Vector2.from_angle(TAU * i / 12.0)
		for r in [5.0, 12.0, 22.0, 36.0, 55.0]:
			if world.height(p.x + a.x * r, p.z + a.y * r) < 0.2:
				d = minf(d, r)
				break
	var inside := absf(p.x) < 16.0 and p.z > -12.0 and p.z < 2.0 and p.y > 9.0 and p.y < 16.0 or p.x > 0.2 and p.x < 7.4 and p.z > -78.2 and p.z < -72.6
	var hot := world.spot("spring")
	var k := 0.35 if inside else 1.0
	var n := world.night
	var calm := 1.0 - world.storm
	var l := world.spot("lagoon")
	var fall := clampf(1.0 - Vector2(p.x - l.x, p.z - l.z + 12.0).length() / 42.0, 0.0, 1.0)
	var bar := world.spot("bar")
	var barn := clampf(1.0 - Vector2(p.x - bar.x, p.z - bar.z).length() / 30.0, 0.0, 1.0)
	var fire := world.spot("bonfire")
	Sfx.ambience({"waves_beach": clampf(1.1 - d / 60.0, 0.06, 0.9) * k * lerpf(0.6, 1.0, calm), "waves_big": world.storm * 0.8 * k,
		"jungle_day": (1.0 - n) * clampf(d / 60.0, 0.12, 0.65) * k * calm, "jungle_night": n * clampf(d / 40.0, 0.25, 0.7) * k * calm,
		"wind_palms": (0.14 + world.storm * 0.7) * k, "waterfall": fall * fall * 0.95, "hotspring": clampf(1.0 - Vector2(p.x - hot.x, p.z - hot.z).length() / 16.0, 0.0, 1.0) * 0.7, "rain": clampf(world.storm - 0.35, 0.0, 0.6) * 1.4 * (0.55 if inside else 1.0),
		"pool": 0.3 if p.z > 2.0 and p.z < 21.0 and absf(p.x) < 21.0 and p.y > 8.0 else 0.0, "room": 0.18 if inside else 0.0, "heartbeat": smoothstep(0.2, 1.0, heat.close_) * 0.9,
		"party": barn * barn * 0.35 * smoothstep(18.5, 20.0, s["hour"]) * calm, "fire": clampf(1.0 - Vector2(p.x - fire.x, p.z - fire.z).length() / 14.0, 0.0, 1.0) * 0.8 if world.night > 0.3 else 0.0})
	if Sfx.hold == "" and mode != "title":
		var h := fposmod(s["hour"], 24.0)
		var m := "night" if h >= 21.0 or h < 5.0 else ("morning" if h < 11.0 else ("day" if h < 17.0 else "sunset"))
		if barn > 0.45 and h > 19.0:
			m = "party"
		if Sfx.mood != m:
			Sfx.music(m)

# --------------------------------------------------------------- where they are
func _marks() -> void:
	if _astar:
		return
	_astar = AStar3D.new()
	for n in Build.nodes:
		_astar.add_point(_names.size(), Build.nodes[n])
		_names.append(n)
	for l in Build.links:
		var a := _names.find(l.get_slice(" ", 0))
		var b := _names.find(l.get_slice(" ", 1))
		if a < 0 or b < 0:
			push_error("path to nowhere: " + l)
			continue
		_astar.connect_points(a, b)

func _near_node(p: Vector3) -> int:
	var best := -1
	var bd := INF
	for i in _names.size():
		var q := _astar.get_point_position(i)
		var d := Vector2(q.x - p.x, q.z - p.z).length() + absf(q.y - p.y) * 4.0
		if d < bd:
			bd = d
			best = i
	return best

func route(a: Vector3, b: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var i := _near_node(a)
	var j := _near_node(b)
	if i != j or a.distance_to(b) > 8.0:
		for p in _astar.get_point_path(i, j):
			out.append(p)
		if out.size() > 1:                       # no walking back to the first corner
			if out[0].distance_to(out[1]) > a.distance_to(out[1]):
				out.pop_front()
	out.append(b)
	return out

func want_mark(id: String) -> String:
	if s["day"] == 6 and s["hour"] >= 16.0 and "ev6" not in s["seen"]:
		return {"marisol": "sofa2", "freya": "library", "scarlett": "piano", "naomi": "living_window", "isadora": "sofa", "bianca": "kitchen"}[id]
	var e := event()
	if not e.is_empty() and s["hour"] >= float(e["hour"]) - 0.6:
		if e["id"] == "ev7a":
			return ["pool_lap", "pool_rim", "pool_sun1", "pool_rim2", "pool_sun0", "pool_float"][IDS.find(id)]
		var g := {"ev1": "toast", "ev2": "party", "ev3a": "towel", "ev3": "fire", "ev4": "dock_", "ev5": "salsa", "ev6": "living", "ev7": "beach_l"}
		return "%s%d" % [g[e["id"]], IDS.find(id) + (1 if e["id"] == "ev3" else 0)]
	if s["day"] == 1 and s["hour"] >= 18.4 and "ev1" not in s["seen"]:
		return "toast%d" % IDS.find(id)
	if scene_ready(id):
		var m := story.meta(next_scene(id))
		if in_time(next_scene(id)) and Build.marks.has(m.get("at", "")):
			return m["at"]
	for q in PLANS[id]:
		if s["day"] in q[0] and s["hour"] >= float(q[1]) and s["hour"] < float(q[2]):
			if q.size() < 5 or s["flags"].has(q[4]):
				return q[3]
	var out: String = SCHED[id][0][1]
	for q in SCHED[id]:
		if s["hour"] >= float(q[0]):
			out = q[1]
	return out

func _group(prefix: String) -> Array:
	var g := []
	if not Build.marks.has(prefix + "0"):
		return g
	for i in 10:
		if Build.marks.has(prefix + str(i)):
			g.append(prefix + str(i))
	return g

func _send(id: String, now := false) -> void:
	if heat.beside == id and not now or not heat.searching.is_empty():
		return
	var m := want_mark(id)
	if m == _mark.get(id, "?"):
		return
	_mark[id] = m
	var w: Woman = women[id]
	if m == "":                                  # asleep
		w.visible = false
		return
	var k: Dictionary = Build.marks[m]
	var on: String = k.get("wear", evening())
	w.reach = k.get("far", 0.0)
	var seen := player.global_position.distance_to(w.global_position) < 60.0 or player.global_position.distance_to(k["at"]) < 40.0
	if now or not w.visible or not seen or w.global_position.distance_to(k["at"]) > 140.0:
		w.change(on, now or not w.visible)
		w.visible = true
		w.jump_to(k["at"], k["yaw"], k["clip"])
		w.down = k.get("down", 0.0)
		w.laps = k.get("laps", [])
	else:
		w.change(on)
		w.stand("idle-subtle")
		w.laps = []
		w.go(route(w.global_position, k["at"]), func() -> void:
			w.global_position = k["at"]
			w.set_yaw(k["yaw"])
			w.laps = k.get("laps", [])
			w.down = k.get("down", 0.0)
			w.stand(k["clip"]))

func evening() -> String:
	return "eve" if s["hour"] >= 18.0 or s["hour"] < 5.0 else "day"

func put_at(id: String, m: String) -> void:
	if not Build.marks.has(m):
		push_error("no mark " + m)
		return
	var k: Dictionary = Build.marks[m]
	women[id].visible = true
	if k.has("wear"):
		women[id].wear(k["wear"])
	elif evening() == "eve" or women[id].outfit == "swim":
		women[id].wear(evening())
	women[id].reach = k.get("far", 0.0)
	women[id].jump_to(k["at"], k["yaw"], k["clip"])
	women[id].down = k.get("down", 0.0)
	women[id].look_at_me = player.cam
	_mark[id] = "?"

## Everyone in `who` (commas; "all") to a mark or a group of marks, you in front of them, through black.
func stage(m: String, who := "", hour := -1.0) -> void:
	await ui.fade(true, 0.7)
	if hour >= 0.0:
		set_hour(maxf(hour, 0.0))
	var list: Array = IDS.duplicate() if who == "all" else Array(who.split(",", false)).filter(func(i: String) -> bool: return i in IDS)
	var g := _group(m) if list.size() > 1 or not Build.marks.has(m) else []
	var first: Dictionary = Build.marks[g[0]] if g.size() else Build.marks[m]
	var pos: Vector3 = first["at"] + (Basis(Vector3.UP, first["yaw"]) * Vector3(0, 0, -1.35) if first["you"] == Vector3.INF else first["you"])
	var look: Vector3 = first["at"] + Vector3(0, 1.5, 0)
	player.seated = 0.0
	if g.size() and list.size() > 1:
		var mid := Vector3.ZERO
		for i in g.size():
			mid += Build.marks[g[i]]["at"] / g.size()
		if Build.marks.has(m + "_you"):          # a place kept for you
			var me: Dictionary = Build.marks[m + "_you"]
			for i in list.size():
				put_at(list[i], g[(IDS.find(list[i]) if m in ["party", "towel"] else i) % g.size()])
			pos = me["at"]
			player.seated = me.get("seat", 0.0)
			mid = pos + Basis(Vector3.UP, me["yaw"]) * Vector3(0, 0, -3)
			if m == "dockseat":
				player.seated = 0.8
		elif m == "fire":
			pos = Build.marks["fire0"]["at"]
			player.seated = 0.42
			for i in list.size():
				put_at(list[i], "fire%d" % (i + 1))
		else:
			for i in list.size():
				put_at(list[i], g[i % g.size()])
			pos = mid + (mid - (first["at"] as Vector3)).normalized() * 0.6
			mid = pos + ((first["at"] as Vector3) - pos).normalized() * 3.0
		look = Vector3(mid.x, pos.y + 1.45 - player.seated, mid.z)
	else:
		for i in list.size():
			put_at(list[i], m)
			if i > 0:
				women[list[i]].global_position += Basis(Vector3.UP, first["yaw"]) * Vector3(0.95 * i, 0, 0.2)
		if first.has("seat"):
			player.seated = first["seat"]
		elif str(first["clip"]).begins_with("sitting"):
			player.seated = 0.8 if m == "dock_sit" else 0.42
	var y := world.height(pos.x, pos.z)
	if m == "light_look":
		pos.y = y + 0.05
	elif first.has("wear") and first["you"] != Vector3.INF and world.water(first["at"] + Vector3(0, 0.6, 0)) > -100.0 and list.size() == 1 and m not in ["pool_rim", "pool_rim2", "pool_arms"]:
		pos.y = maxf(pos.y, y + 0.05) if absf(y - pos.y) < 2.0 else pos.y      # in the water, as deep as said
	else:
		pos.y = maxf(maxf(pos.y, first["at"].y), y if absf(y - first["at"].y) < 1.0 else first["at"].y) + 0.05
	player.attend(null)
	player.place(pos)
	player.face(look)
	if list.size() == 1 and first["you"] != Vector3.INF and not women[list[0]].fixed():
		women[list[0]].face_to(pos)
		women[list[0]].rotation.y = women[list[0]]._target_yaw
	if list.size() == 1 and women[list[0]].laid():      # lying, floating, swimming: your eyes are on her face from the start
		player.attend(women[list[0]], Story.near(women[list[0]]))
		await wait(0.6)
	await wait(0.35)
	ui.fade(false, 0.9)

func come_near(id: String, d: float) -> void:
	var w: Woman = women[id]
	var v := player.global_position - w.global_position
	v.y = 0.0
	if v.length() < 0.1:
		v = -w.global_basis.z
	player.slide_to = w.global_position + v.normalized() * d
	w.set_yaw(atan2(-v.x, -v.z))

func wait(t: float) -> void:
	if story.fast:
		await get_tree().process_frame
	else:
		await get_tree().create_timer(t, false).timeout

# --------------------------------------------------------------- closeness
func add_aff(id: String, n: int) -> void:
	s["aff"][id] = clampi(s["aff"][id] + n, 0, 100)
	Reports.note("affection", {"who": id, "by": n, "now": s["aff"][id]})
	ui.hearts(id, n)
	changed.emit()

func add_charm(k: String, n: int) -> void:
	var a: int = s["charm"][k]
	s["charm"][k] = a + n
	for q in GOLD:
		if a < q and a + n >= q:
			ui.toast("%s charm %d: golden answers for %d are open to you now" % [Kit.TAGNAME[k], a + n, q], k, Kit.GOLD, "sparkle")
			break

func give(item: String, n := 1) -> void:
	s["bag"][item] = maxi(0, int(s["bag"].get(item, 0)) + n)
	if n > 0:
		ui.toast(ITEMS[item][0], "star", Kit.GOLD, "pickup")

func closest() -> String:
	var best := "marisol"
	for id in IDS:
		if s["aff"][id] + s["hearts"][id] * 3 > s["aff"][best] + s["hearts"][best] * 3:
			best = id
	return best

func next_scene(id: String) -> String:
	return "%s_%d" % [id, s["hearts"][id] + 1]

## Close enough and late enough in the week for her next heart scene?
func scene_ready(id: String) -> bool:
	var n: int = s["hearts"][id] + 1
	return n <= 5 and s["aff"][id] >= NEED[n] and s["day"] >= DAYFOR[n] and s["flags"].get("scene_" + id, 0) != s["day"] and story.scenes.has(next_scene(id))

func in_time(scene: String) -> bool:
	var h: String = story.meta(scene).get("hours", "0-26")
	return s["hour"] >= float(h.get_slice("-", 0)) and s["hour"] < float(h.get_slice("-", 1))

## What the phone says about her next step.
func hint(id: String) -> String:
	var n: int = s["hearts"][id] + 1
	if s["flags"].has("lied_" + id):
		return "She knows you lied to her. Put it right before Lantern Night."
	if n > 5:
		return "She is yours, if you ask her on Lantern Night."
	var m := story.meta(next_scene(id))
	if s["aff"][id] < NEED[n]:
		return "Spend time with her: talk, flirt, bring her something."
	if s["day"] < DAYFOR[n] or s["flags"].get("scene_" + id, 0) == s["day"]:
		return "Give it a night. Tomorrow."
	return "%s, %s" % [m.get("where", "Find her"), m.get("when", "any time")]

# --------------------------------------------------------------- talking
func _use(t: Dictionary) -> void:
	Reports.note("use", {"what_": t["text"]})
	if t["kind"] == "woman":
		talk(t["id"])
	else:
		t["use"]["call"].call()

func _greet(id: String) -> void:
	var w: Woman = women[id]
	w.walk_path = []
	w.speed = 0.0
	w.look_at_me = player.cam
	w.close = true
	_over = false
	ui.caption("", Color.WHITE, "", 0.0)
	var sit := w.fixed()
	if sit:
		var low := w.head_point().y - player.global_position.y
		player.seated = 0.42 if w.stand_clip.begins_with("sitting") else clampf(Player.EYE - low - 0.25, 0.0, 1.12)
	if not sit:
		w.face_to(player.global_position)
	var d := player.global_position - w.global_position
	d.y = 0.0
	if absf(d.length() - 1.3) > 0.2 and id != "bianca" and not w.laid() and not w.swimming:
		player.slide_to = w.global_position + d.normalized() * 1.3
	story.speaking = id
	player.attend(w, 42.0)

func talk(id: String) -> void:
	if mode != "play":
		return
	set_mode("talk")
	_greet(id)
	if not s["flags"].has("met_" + id):
		s["flags"]["met_" + id] = true
		_met()
	if heat.beside == id:
		heat.leave()
	if scene_ready(id) and in_time(next_scene(id)) and not s["flags"].has("lied_" + id):
		var h: float = s["hour"]
		await heart_scene(id)
		if s["hour"] < h:
			set_hour(h)
	elif s["hearts"][id] == 0:
		await story.run(id + "_wait")
	else:
		await _hub(id)
	_after()

func heart_scene(id: String) -> void:
	var n: int = s["hearts"][id] + 1
	var scene := next_scene(id)
	Sfx.hold = "flirt" if n > 1 else Sfx.hold
	if n > 1:
		Sfx.music("date" if n >= 3 else "flirt")
	if n == 1 and heat.book["last"] == id and not story.fast:      # a new week, and she half remembers
		await story.run(id + "_dejavu")
	await story.run(scene)
	s["hearts"][id] = n
	if s.get("invited", "") == id:
		s["invited"] = ""
	s["seen"].append(scene)
	s["flags"]["scene_" + id] = s["day"]
	add_aff(id, 8)
	ui.toast("%s: heart %d of 5" % [WOMEN[id]["name"], n], "heart", Kit.HEART, "sparkle")
	Reports.note("heart", {"who": id, "n": n})
	guide.show("heart")
	Sfx.hold = ""

func _met() -> void:
	var n := 0
	for id in IDS:
		n += 1 if s["flags"].has("met_" + id) else 0
	if n == 6 and s["quests"].get("meet", "") != "done":
		quest("meet", "done")

## Ordinary talk. The same four things every time: talk, a gift, something together, goodbye. What isn't possible now is grey and says why;
## a story of hers that needs you comes first, with a star.
func _hub(id: String) -> void:
	var w: Woman = women[id]
	w.face = "smile"
	var first := heat.before(id)
	await story.run(first if first != "" else "%s_hello_%d" % [id, 1 + (s["day"] + int(s["hour"])) % 3])
	guide.show("hub")
	while true:
		var o := []
		var act := []
		var q := _errand(id)
		if q != "":
			o.append({"text": story.meta(q)["ask"], "icon": "star"})
			act.append("story")
		var talked: bool = s["talked"].get(id, 0) == s["day"]
		var flirted: bool = s["flirted"].get(id, 0) == s["day"]
		o.append({"text": "Flirt with her" if talked and not flirted else "Talk", "icon": "heart", "why": "more tomorrow" if talked and flirted else ""})
		act.append("flirt" if talked else "chat")
		var bag := _gifts()
		o.append({"text": "Give her something", "icon": "gift", "why": "one a day" if s["gifted"].get(id, 0) == s["day"] else ("your bag is empty" if bag.is_empty() else "")})
		act.append("gift")
		var can := _together(id)
		var new_ := can.any(func(c: Dictionary) -> bool: return c.get("icon", "") == "star")
		o.append({"text": "Do something together", "icon": "star" if new_ else "sun", "why": "" if can.size() else ("after dark" if id == "freya" else "later")})
		act.append("together")
		o.append({"text": "See you around"})
		act.append("bye")
		ui.talk.visible = false
		var a: String = act[await ui.choose(o)]
		if story.fast and randf() < 0.3:
			a = "bye"
		match a:
			"chat":
				s["talked"][id] = s["day"]
				s["chat"][id] = int(s["chat"].get(id, 0)) + 1
				await story.run("%s_chat_%d" % [id, 1 + (s["chat"][id] - 1) % _count(id + "_chat_")])
				add_aff(id, 4)
				_pass(0.4)
				if not flirted:
					guide.show("flirt")
					ui.talk.visible = false
					if await ui.choose([{"text": "Stay close, and flirt a little", "icon": "heart"}, {"text": "Leave it at that"}]) == 0:
						await _flirt(id)
			"flirt":
				await _flirt(id)
			"gift":
				await _gift(id, bag)
			"together":
				if await _do_together(id, can):
					return
			"story":
				await _tell(q)
			"bye":
				await story.run("%s_bye_%d" % [id, 1 + randi() % 2])
				return
		player.attend(w, 42.0)
		w.face = "smile"

func _flirt(id: String) -> void:
	s["flirted"][id] = s["day"]
	s["flirt"][id] = int(s["flirt"].get(id, 0)) + 1
	await story.run("%s_flirt_%d" % [id, 1 + (s["flirt"][id] - 1) % _count(id + "_flirt_")])
	_pass(0.3)

## A story of hers that waits for a word from you: an apology first. Those that take you somewhere are in _together().
func _errand(id: String) -> String:
	var out := ""
	for q: String in story.scenes:
		var m: Dictionary = story.scenes[q]["meta"]
		if m.get("who", "") == id and m.has("ask") and not m.has("takes") and _quest_open(q, m):
			if q.begins_with("sorry_"):
				return q
			if out == "":
				out = q
	return out

func _tell(q: String) -> void:
	await story.run(q)
	if story.meta(q).has("daily"):
		s["flags"]["did_" + q] = s["day"]
	elif not s["flags"].has("lied_" + str(story.meta(q)["who"])):      # said sorry, but not well enough: she can be asked again
		s["seen"].append(q)

## Everything the two of you could do now. A star: you have never done it.
func _together(id: String) -> Array:
	var out := []
	if id != "freya" or world.night > 0.6:
		out.append({"text": {"marisol": "Dance", "freya": "Look at the stars", "scarlett": "Play a song", "naomi": "Go on a photo walk", "bianca": "Mix drinks behind the bar", "isadora": "See who looks away first"}[id], "do": "mini"})
	if id != "isadora" and s["hearts"][id] >= 2 and s["flags"].get("look_" + id, 0) != s["day"]:
		out.append({"text": "See who looks away first", "do": "look"})
	if id == "naomi" and s.has("photo") and s["flags"].get("showed", 0) != s["day"]:
		out.append({"text": "Show her a picture you took", "do": "show"})
	if can_swim(id):
		out.append({"text": "Go for a swim", "do": "swim", "icon": "" if id + "_swim" in s["seen"] else "star"})
	if s["hearts"][id] >= 2 and s["flags"].get("ride_" + id, 0) != s["day"] and Ski.can():
		out.append({"text": "Ride the jet ski", "do": "ride"})
	for q: String in story.scenes:
		var m: Dictionary = story.scenes[q]["meta"]
		if m.get("who", "") == id and m.has("ask") and m.has("takes") and _quest_open(q, m):
			out.append({"text": m["ask"], "do": q, "icon": "" if m.has("daily") else "star"})
	return out

## True: it took you somewhere else, and the talk is over.
func _do_together(id: String, can: Array) -> bool:
	guide.show("together")
	var i: int = await ui.choose(can + [{"text": "Something else"}])
	if i >= can.size():
		return false
	var a: String = can[i]["do"]
	match a:
		"mini":
			await _play_with(id)
			_pass(0.7)
		"look":
			s["flags"]["look_" + id] = s["day"]
			var r := await the_look(id, 11.0)
			await story.run("%s_look_%s" % [id, "won" if r >= 0.6 else "lost"])
			add_aff(id, int(round(r * 7.0)))
			_pass(0.2)
		"show":
			s["flags"]["showed"] = s["day"]
			var q := float(s["photo"])
			await story.run("naomi_photo_" + ("good" if q > 0.7 else ("fair" if q > 0.0 else "empty")))
			add_aff(id, 6 if q > 0.7 else (3 if q > 0.0 else 1))
		"ride":
			s["flags"]["ride_" + id] = s["day"]
			player.attend(null)
			await Ski.ride(id)
			return true
		"swim":
			await swim_with(id)
			return true
		_:
			await _tell(a)
			_pass(float(story.meta(a)["takes"]))      # you were somewhere else for this, and it took a while
			player.attend(null)
			return true
	return false

## In the water with her: her own afternoon the first time, a short one after that.
func can_swim(id: String) -> bool:
	var h: float = s["hour"]
	if h < 8.5 or h > 18.0 or s["day"] < 3 or (s["day"] == 6 and h > 14.0) or s["flags"].get("swam_" + id, 0) == s["day"]:
		return false
	return s["hearts"][id] >= (3 if id == "isadora" else 1) and s["aff"][id] >= 12 and story.scenes.has(id + "_swim")

func swim_with(id: String) -> void:
	var first: bool = id + "_swim" not in s["seen"]
	s["flags"]["swam_" + id] = s["day"]
	var h: float = s["hour"]
	Sfx.hold = "flirt"
	Sfx.music("flirt")
	await story.run(id + ("_swim" if first else "_again"))
	if first:
		s["seen"].append(id + "_swim")
	add_aff(id, 7 if first else 4)
	set_hour(maxf(h, s["hour"]) + (0.6 if first else 0.4))
	_mark[id] = "?"
	player.attend(null)

func _quest_open(q: String, m: Dictionary) -> bool:
	if s["seen"].has(q):
		return false
	if m.has("after") and not s["seen"].has(m["after"]):
		return false
	if m.has("hearts") and s["hearts"][m["who"]] < int(m["hearts"]) or m.has("day") and (s["day"] < int(m["day"]) or s["day"] == 6 and s["hour"] > 14.0):
		return false
	if m.has("daily") and s["flags"].get("did_" + q, 0) == s["day"]:
		return false
	if m.has("alone"):                           # it takes a while: not when something is about to begin
		var e := event()
		if not in_time(q) or not e.is_empty() and s["hour"] > float(e["hour"]) - 1.2:
			return false
	if m.has("needs"):
		var p: PackedStringArray = (m["needs"] as String).split(" ")
		return story._test(p) if p[0] != "count" else int(s["bag"].get(p[1], 0)) >= int(p[2])
	return true

func _count(prefix: String) -> int:
	var n := 0
	while story.scenes.has(prefix + str(n + 1)):
		n += 1
	return maxi(1, n)

func _pass(h: float) -> void:
	set_hour(s["hour"] + h)

func _gifts() -> Array:
	return ITEMS.keys().filter(func(i: String) -> bool: return s["bag"].get(i, 0) > 0)

func _gift(id: String, bag: Array) -> void:
	var o := []
	for i in bag:
		o.append({"text": "%s  ×%d" % [ITEMS[i][0], s["bag"][i]]})
	o.append({"text": "Never mind"})
	var i: int = await ui.choose(o)
	if i >= bag.size():
		return
	var it: String = bag[i]
	s["bag"][it] -= 1
	s["gifted"][id] = s["day"]
	Sfx.play("gift", -4.0)
	var k := "love" if it in WOMEN[id]["loves"] else ("meh" if it in WOMEN[id]["meh"] else "like")
	if k == "love":
		s["flags"]["loves_" + id] = true
	Reports.note("gift", {"who": id, "item": it, "liked": k})
	await story.run("%s_gift_%s" % [id, k])
	add_aff(id, {"love": 9, "like": 5, "meh": 1}[k])

func _play_with(id: String) -> void:
	var kind: String = {"marisol": "dance", "freya": "stars", "scarlett": "song", "naomi": "photo", "bianca": "cocktails", "isadora": "look"}[id]
	var r := 0.0
	if kind == "look":
		r = await the_look(id, 11.0)
	else:
		r = await play_mini(kind, {"who": id, "level": clampi(s["hearts"][id], 1, 3)})
	if r >= 0.6:
		s["flags"][kind + "_won"] = true
	if heat.record(kind, r):
		ui.toast("Your best yet: %d%%" % roundi(r * 100.0), "star", Kit.GOLD, "sparkle")
	if kind == "look":
		await story.run("isadora_look_" + ("won" if r >= 0.6 else "lost"))
	else:
		await story.run("%s_%s" % [id, "won" if r >= 0.6 else "lost"])
	var once: bool = s["flags"].get("mini_" + id, 0) != s["day"]
	s["flags"]["mini_" + id] = s["day"]
	add_aff(id, (int(round(r * 6.0)) if once else 1))

## Things to tidy up when a talk is over.
func _after() -> void:
	ui.talk.visible = false
	ui.story_l.visible = false
	player.attend(null)
	player.seated = 0.0
	player.wobble = 0.0
	Sfx.hold = ""
	Voice.stop()
	story.speaking = ""
	for id in IDS:
		var w: Woman = women[id]
		w.talking = false
		w.close = false
		w.face = "calm"
		w.shy_eyes = 0.0
		w.look_at_me = null
		if _mark.get(id, "") != "":
			_mark[id] = "?"
		_send(id)
	set_mode("play")
	moments.check()
	changed.emit()

## They notice you: a look, a wave, a word.
const WAVES := {"marisol": ["greeting", "glad"], "freya": ["head-nod", "lips"], "scarlett": ["", "amused"], "naomi": ["", "slow"], "isadora": ["head-nod", "doubt"], "bianca": ["greeting", "wrinkle"]}
var _met_at := {}                                # who -> when she last greeted you
var _over := false                               # two of them are talking

func _notice() -> void:
	var now := Time.get_ticks_msec() * 0.001
	for id in IDS:
		var w: Woman = women[id]
		if not w.visible or _over:
			continue
		var d := w.global_position.distance_to(player.global_position)
		if d > 9.0 and w.look_at_me != null:
			w.look_at_me = null
			w.face = Build.marks.get(_mark.get(id, ""), {}).get("face", "calm")
		if d < 6.5 and w.look_at_me == null and s["flags"].has("met_" + id) and now - float(_met_at.get(id, -999.0)) > 75.0:
			var to := player.global_position - w.global_position
			if (-w.global_basis.z).angle_to(to) < 1.9 or d < 3.5:
				_met_at[id] = now
				w.look_at_me = player.cam
				w.face = "smile" if s["aff"][id] < 30 else ("flirt" if randf() < 0.5 else "grin")
				w.react(WAVES[id][1])
				if WAVES[id][0] != "" and not w.fixed() and not w.swimming and w.speed < 0.1:
					w.gesture(WAVES[id][0])
				if not Voice.busy() and randf() < 0.75:
					_bark_of(id)

func _bark_of(id: String) -> void:
	var w: Woman = women[id]
	var kind := "%s_wet_" % id if w.outfit == "swim" and story.scenes.has(id + "_wet_1") else "%s_bark_" % id
	var b := "%s%d" % [kind, 1 + randi() % _count(kind)]
	if story.scenes.has(b):
		_bark = randf_range(16.0, 34.0)
		speak(id, story.scenes[b]["body"][0])

## A line in passing: her voice, her lips, a caption. Returns how long it takes.
func speak(id: String, n: Dictionary) -> float:
	var w: Woman = women[id]
	w.talking = true
	w.face = Story.mood_of(n["how"], "smile")
	var len := maxf(1.4 + str(n["text"]).length() * 0.02, Voice.say(id, n["text"]))
	ui.caption(WOMEN[id]["name"], WOMEN[id]["color"], n["text"], len + 0.5)
	get_tree().create_timer(len).timeout.connect(func() -> void:
		if mode == "play":
			w.talking = false)
	return len

func _say_hello() -> void:
	if await _overhear():
		return
	for id in IDS:
		var w: Woman = women[id]
		if w.visible and w.global_position.distance_to(player.global_position) < 7.0 and s["flags"].has("met_" + id) and not Voice.busy():
			w.look_at_me = player.cam
			_bark_of(id)
			return

## Two of them near each other, and you near enough: scenes "over_*" with who=a,b.
func _overhear() -> bool:
	if _over or Voice.busy():
		return false
	for q in story.scenes:
		if not (q as String).begins_with("over_") or q in s["seen"]:
			continue
		var m: Dictionary = story.scenes[q]["meta"]
		if s["day"] < int(m.get("day", 1)):
			continue
		var a: Woman = women[(m["who"] as String).get_slice(",", 0)]
		var b: Woman = women[(m["who"] as String).get_slice(",", 1)]
		if not a.visible or not b.visible or a.speed > 0.1 and not a.swimming or b.speed > 0.1 and not b.swimming or a.global_position.distance_to(b.global_position) > 7.5:
			continue
		var d := player.global_position.distance_to((a.global_position + b.global_position) * 0.5)
		if d > 11.0 or not s["flags"].has("met_" + a.id) or not s["flags"].has("met_" + b.id):
			continue
		_over = true
		s["seen"].append(q)
		a.look_at_me = b
		b.look_at_me = a
		for n in story.scenes[q]["body"]:
			if n["k"] != "say" or n["who"] == "":
				continue
			await get_tree().create_timer(speak(n["who"], n) + 0.35, false).timeout
			(b if n["who"] == a.id else a).react(["amused", "glad", "brows", "think"].pick_random())
			if mode != "play" or player.global_position.distance_to(a.global_position) > 20.0:
				break
		_over = false
		if mode == "play":
			for w: Woman in [a, b]:
				w.look_at_me = null
				w.talking = false
		return true
	return false

# --------------------------------------------------------------- set pieces
func _begin_event(e: Dictionary) -> void:
	Reports.note("event begins", {"which": e["id"], "goal": e["goal"]})
	s["seen"].append(e["id"])
	set_mode("talk")
	for id in IDS:
		if not s["flags"].has("met_" + id) and s["day"] == 1:
			s["flags"]["met_" + id] = true
			if s["hearts"][id] == 0:
				s["flags"]["toast_" + id] = true
	_met()
	await story.run(e["id"])
	if e["id"] == "ev5" and s["aff"][closest()] >= 26 and story.scenes.has("night_" + closest()):
		await story.run("night_" + closest())
		s["seen"].append("night_" + closest())
	if e["id"] == "ev7":
		await finale()
		return
	_after()
	save_game(0)

func finale() -> void:
	var id: String = s["with"]
	var name_ := "alone"
	if id != "":
		name_ = id
	elif s["letters"].size() == 7 and IDS.all(func(i: String) -> bool: return s["hearts"][i] >= 3):
		name_ = "keeper"
	elif IDS.filter(func(i: String) -> bool: return s["hearts"][i] >= 2).size() >= 3:
		name_ = "friends"
	s["ending"] = name_
	Reports.note("ending", {"which": name_})
	await story.run("end_" + name_)
	heat.ended(name_)
	if not test:
		var seen := endings_seen()
		if name_ not in seen:
			seen.append(name_)
		var f := FileAccess.open("user://endings.json", FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(seen))
	player.attend(null)
	if main and main.has_method("credits"):
		main.credits(true)

func the_look(id: String, secs: float) -> float:
	if story.fast:
		await get_tree().process_frame
		return randf()
	await guide.explain("look")
	return await heat.look(id, secs)

class LookRing extends Control:
	var value := 0.0
	var off := Vector2.ZERO
	var good := false
	var line := "Hold her gaze"
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var m := size * 0.5 + Vector2(0, -size.y * 0.02)
		var c := Kit.HEART if good else Color(1, 1, 1, 0.5)
		draw_arc(m, 150.0, 0, TAU, 96, Color(1, 1, 1, 0.13), 2.0, true)
		draw_arc(m, 150.0, -PI / 2, -PI / 2 + TAU * clampf(value, 0.0, 1.0), 96, Kit.HEART, 5.0, true)
		draw_circle(m + Vector2(off.x, off.y) * 900.0, 7.0, c)
		draw_arc(m, 94.0, 0, TAU, 72, Color(c, 0.28), 2.0, true)      # inside this you hold it
		var f := Kit.font("serif_i", 500)
		draw_multiline_string(f, m + Vector2(-378, 216), line, HORIZONTAL_ALIGNMENT_CENTER, 760, 30, 3, Color(0.05, 0.02, 0.04, 0.8))
		draw_multiline_string(f, m + Vector2(-380, 214), line, HORIZONTAL_ALIGNMENT_CENTER, 760, 30, 3, Color(Kit.CREAM, 0.86))

## False: you stayed a breath away.
func kiss(id: String, mem := "") -> bool:
	var w: Woman = women[id]
	hands.let_go()                               # or you'd still be looking down at them
	if int(s["hearts"][id]) < 5 and mem != "kiss_" + id and not s["flags"].has("kissed_" + id):      # the first kiss belongs to her fifth heart: until then it stays a breath away
		return await _almost(id, mem)
	ui.talk.visible = false
	Sfx.hold = "date"
	player.attend(w, 30.0)
	if not await heat.lean(id, mem.begins_with("end_")):
		return false
	come_near(id, 0.62)
	w.face = "dreamy"
	await wait(0.9)
	if mem != "":
		await memory(mem, ("The first kiss: " if not s["flags"].has("kissed_" + id) else "A kiss: ") + WOMEN[id]["name"], true)
	w.face = "kiss"
	player._look_fov = 22.0
	ui.pulse(0.35)
	await wait(1.0)
	Sfx.play("kiss", 2.0)
	await ui.fade(true, 1.3)
	ui.pulse(0.0)
	heat.pulse = 0.0
	await wait(1.4)
	w.face = "dreamy"
	come_near(id, 1.1)
	player.attend(w, minf(40.0, Story.near(w) + 6.0))
	s["flags"]["kissed_" + id] = true
	ui.fade(false, 1.6)
	return true

func _almost(id: String, mem: String) -> bool:
	var w: Woman = women[id]
	ui.talk.visible = false
	Sfx.hold = "date"
	player.attend(w, 30.0)
	if not await heat.lean(id):
		return false
	come_near(id, 0.7)
	w.face = "dreamy"
	await wait(0.5)
	if mem != "":
		await memory(mem, "Almost: " + WOMEN[id]["name"], true)
	player._look_fov = 23.0
	ui.pulse(0.25)
	await wait(1.4)
	ui.pulse(0.0)
	heat.pulse = 0.0
	var q := "almost_%s_%d" % [id, 1 if not s["flags"].has("almost_" + id) else 2]
	story.trace.append(q)
	await story._play(story.scenes[q]["body"])
	s["flags"]["almost_" + id] = true
	add_aff(id, 6)
	come_near(id, 1.1)
	player.attend(w, minf(40.0, Story.near(w) + 6.0))
	await wait(0.6)
	return true

## Keep a picture of this moment in the phone.
func memory(id: String, title: String, quiet := false) -> void:
	if story.fast or DisplayServer.get_name() == "headless":
		s["memories"].append({"id": id, "title": title, "file": "", "day": s["day"]})
		return
	ui.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	var im := get_viewport().get_texture().get_image()
	ui.visible = true
	im.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute("user://memories")
	var f := "user://memories/%s_%d.jpg" % [id, Time.get_unix_time_from_system()]
	im.save_jpg(f, 0.88)
	s["memories"].append({"id": id, "title": title, "file": f, "day": s["day"]})
	Sfx.play("camera_shutter", -10.0)
	if not quiet:
		ui.toast("A moment to keep: " + title, "star")

func play_mini(kind: String, args: Dictionary) -> float:
	var path := "res://scripts/mini_%s.gd" % kind
	if story.fast or skip_minis or not ResourceLoader.exists(path):
		await get_tree().process_frame
		return randf_range(0.3, 1.0)
	var was := mode
	ui.talk.visible = false
	set_mode("mini")
	var m: Control = (load(path) as GDScript).new()
	ui.root.add_child(Kit.full(m))
	args["kind"] = kind
	m.start(args)
	var since := Time.get_ticks_msec()
	var r: float = await m.done
	Reports.note("minigame", {"kind": kind, "score": snappedf(r, 0.01), "secs": int((Time.get_ticks_msec() - since) * 0.001), "played": snappedf(m.t, 0.1), "left": m.quit})
	m.queue_free()
	set_mode(was)
	return clampf(r, 0.0, 1.0)

func fireworks(n: int) -> void:
	for i in n:
		Firework.launch(world, Vector3(randf_range(-55, 40), 0, randf_range(120, 170)))
		await wait(randf_range(0.35, 1.1))

# --------------------------------------------------------------- nights
func ask_sleep() -> void:
	if mode != "play":
		return
	var e := event()
	if not e.is_empty() and s["hour"] >= float(e["hour"]) - 1.0:
		ui.toast("Not yet. " + e["goal"], "moon")
		return
	set_mode("talk")
	var o := []
	if not e.is_empty():
		o.append({"text": "Nap until the evening"})
	elif s["hour"] < 20.0:
		o.append({"text": "Rest for three hours"})
	if e.is_empty():
		o.append({"text": "Sleep until morning"})
	o.append({"text": "Not now"})
	var i: int = await ui.choose(o)
	var a: String = o[i]["text"]
	set_mode("play")
	if a.begins_with("Nap") or a.begins_with("Rest"):
		await ui.fade(true, 0.9)
		set_hour(float(e["hour"]) - 1.2 if a.begins_with("Nap") else s["hour"] + 3.0)
		for id in IDS:
			_mark[id] = "?"
			_send(id, true)
		await wait(0.8)
		ui.fade(false, 1.2)
	elif a.begins_with("Sleep"):
		await heat.knock()
		sleep()

func sleep() -> void:
	Reports.note("sleep")
	set_mode("talk")
	Sfx.play("bed", -6.0)
	await ui.fade(true, 1.4)
	s["day"] += 1
	s["event"] = false
	s["hour"] = 8.0
	world.shower = 0.0
	world.power = true
	world.set_storm(0.55 if s["day"] == 6 else 0.0, true)
	set_hour(8.0)
	player.attend(null)
	player.seated = 0.0
	player.place(Vector3(6.4, Villa.U + 0.1, -4.0), PI)
	for id in IDS:
		_mark[id] = "?"
		_send(id, true)
	_things()
	_mail()
	save_game(0)
	Sfx.hold = ""
	Sfx.music("morning")
	await wait(0.4)
	ui.card("Day %d" % s["day"], DAYCARD.get(s["day"], ""), 2.6)
	await wait(2.4)
	set_mode("play")
	ui.fade(false, 2.0)

# --------------------------------------------------------------- phone
func message(who: String, text: String) -> void:
	s["messages"].append({"who": who, "text": text, "day": s["day"], "read": false})
	Reports.note("message", {"from": who, "text": text})
	Sfx.play("notify", -8.0)
	changed.emit()

func unread() -> int:
	return (s["messages"] as Array).filter(func(m: Dictionary) -> bool: return not m["read"]).size()

## Morning messages: what is in the story files as mail_<day>, and from who likes you.
func _mail() -> void:
	if story.scenes.has("mail_%d" % s["day"]):
		for n in story.scenes["mail_%d" % s["day"]]["body"]:
			if n["k"] == "say":
				message(n["who"], n["text"])
	heat.invite()

const QUESTS := {
	"meet": ["Six strangers", "Meet everybody on the island: at the surf shack, the lab, the music room, the lighthouse, the terrace and the bar."],
	"letters": ["Lucia's letters", "Seven letters from 1961 are hidden on the island. They lead to something."],
	"notebook": ["The lost notebook", "Scarlett has lost her songs. She was last writing by the waterfall."],
	"turtles": ["Night watch", "Freya's turtle nest is by the rowboat in the secret cove. Look in on it after dark."],
	"shells": ["Eight shells", "Marisol wants eight shells for a necklace. The beach is generous in the morning."],
	"menu": ["A drink with your name", "Bianca wants you to invent the house cocktail. Do well behind the bar."],
	"red": ["The house with the red door", "Lucia built it with her own hands in 1961, and left a list of what was still to do. Everybody on this island is good at something."],
	"stakes": ["Orange ribbons", "Somebody has been measuring the island: ten stakes with orange ribbons, from the lagoon to the cliff. They come out quite easily."],
	"quiet": ["Quiet places", "The island has benches, swings and edges to sit on. Try them all. Nobody is timing you."],
	"portrait": ["The one who hides", "Get a picture of Naomi. She never lets anyone. Win her photo walk first."],
}
func quest(id: String, state := "on") -> void:
	if s["quests"].get(id, "") == state:
		return
	s["quests"][id] = state
	ui.toast(("Done: " if state == "done" else "New: ") + QUESTS[id][0], "star", Kit.GOLD, "quest_done" if state == "done" else "quest_new")
	changed.emit()

# --------------------------------------------------------------- things lying about
var _placed: Array[Node3D] = []
func _things() -> void:
	for n in _placed:
		n.queue_free()
	_placed.clear()
	Build.uses = Build.uses.filter(func(u: Dictionary) -> bool: return not str(u["id"]).begins_with("t_"))
	var r := RandomNumberGenerator.new()
	r.seed = 100 + int(s["day"])
	for i in 9:                                  # shells and coconuts, new every morning
		var x := r.randf_range(-88.0, 88.0)
		var z := 58.0
		while world.height(x, z) > 0.9 and z < 100.0:
			z += 0.25
		_thing("t_%d_%d" % [s["day"], i], "shell" if i < 7 else "coconut", Vector3(x, world.height(x, z), z), "Pick up a " + ("shell" if i < 7 else "coconut"))
	var L := {1: Vector3(-11.6, 9.80, -9.35), 2: world.spot("lighthouse") + Vector3(6.7, 0.52, 5.1), 3: world.spot("cove") + Vector3(-6.0, 0.55, -1.0), 4: world.spot("gazebo") + Vector3(5.0, 1.0, 5.6),
		5: world.spot("lagoon") + Vector3(4.2, 2.9, -10.6), 6: Vector3(-74.8, 1.65, 117.0), 7: world.spot("cliff") + Vector3(1.0, 0.55, 0.5)}
	for n in L:
		if n in s["letters"]:
			continue
		var p: Vector3 = L[n]
		var e := Envelope.new()
		e.position = p
		world.add_child(e)
		_placed.append(e)
		Build.use("t_letter%d" % n, p, "An old envelope", func() -> void: find_letter(n), 2.4)
	var bar := world.spot("bar")
	Build.use("t_shop", bar + Vector3(-4.6, 1.3, -1.0), "Pick a gift at the kiosk", func() -> void: main.shop(), 2.4)
	if s["quests"].get("notebook", "") == "on" and not s["flags"].has("notebook"):
		var p := world.spot("lagoon") + Vector3(12.0, 0, 9.0)
		p.y = world.height(p.x, p.z)
		var b := Props.make("books", {"size": 0.3})
		b.position = p
		world.add_child(b)
		_placed.append(b)
		Build.use("t_note", p + Vector3(0, 0.2, 0), "A notebook, damp at the edges", func() -> void: _pick_story("q_found_notebook"), 2.4)
	moments.things(r)
	if s["quests"].get("turtles", "") == "on" and not s["flags"].has("turtles"):
		var p := world.spot("cove") + Vector3(-4.0, 0.3, 1.5)
		Build.use("t_nest", p, "Look at the turtle nest", func() -> void: _pick_story("q_nest"), 3.0, func() -> bool: return world.night > 0.5)

func _pick_story(id: String) -> void:
	if mode != "play":
		return
	set_mode("talk")
	await story.run(id)
	s["seen"].append(id)
	_after()
	_things()

func refresh_things() -> void:
	_things()

func _thing(id: String, item: String, p: Vector3, text: String) -> void:
	if id in s["seen"]:
		return
	var n := Props.make({"shell": "shell1", "flowers": "goldflower"}.get(item, "coconut"))
	n.position = p
	n.rotation.y = randf() * TAU
	world.add_child(n)
	_placed.append(n)
	Build.use(id, p + Vector3(0, 0.1, 0), text, func() -> void:
		s["seen"].append(id)
		give(item)
		Build.unuse(id)
		n.queue_free()
		_placed.erase(n), 2.6)

func find_letter(n: int) -> void:
	if n in s["letters"]:
		return
	var was := mode
	set_mode("talk")
	s["letters"].append(n)
	Build.unuse("t_letter%d" % n)
	quest("letters")
	Sfx.play("paper", -2.0)
	Sfx.hold = "mystery"
	Sfx.music("mystery")
	await story.run("letter_%d" % n)
	if s["letters"].size() == 7:
		quest("letters", "done")
		await story.run("letters_all")
		await stage("light_door")
	Sfx.hold = ""
	if was == "play":
		_after()
		_things()

# --------------------------------------------------------------- small pleasures in the villa
func records() -> void:
	if mode != "play":
		return
	set_mode("talk")
	var names := {"Something for the pool": "day", "Something slow": "flirt", "Something for two": "date", "Something to dance to": "party", "Silence": ""}
	var o := []
	for n in names:
		o.append({"text": n})
	var i: int = await ui.choose(o)
	Sfx.track = ""
	Sfx.music(names.values()[i])
	set_mode("play")

func mirror() -> void:
	if mode != "play":
		return
	set_mode("talk")
	if s["flags"].get("mirror", 0) == s["day"]:
		await ui.narrate("Still gorgeous. Move along.")
	else:
		s["flags"]["mirror"] = s["day"]
		await story.run("mirror")
	_after()

func invitation() -> void:
	if mode != "play":
		return
	set_mode("talk")
	await story.run("invitation")
	_after()

func pet_cat() -> void:
	Sfx.play("cat_purr", -4.0)
	if s["flags"].get("cat", 0) != s["day"]:
		s["flags"]["cat"] = s["day"]
		ui.toast("Limón approves of you. Sincere charm +1", "heart", Kit.HEART)
		add_charm("heart", 1)
	else:
		ui.toast("Limón has had enough. For now.", "heart", Kit.HEART)

func stars() -> void:
	if mode != "play":
		return
	var r := await play_mini("stars", {"who": "", "level": 2})
	set_mode("play")
	if r > 0.6 and s["flags"].get("stars", 0) != s["day"]:
		s["flags"]["stars"] = s["day"]
		add_charm("wit", 2)

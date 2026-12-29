class_name Guide
extends Node
## Hints: what something is and how it works, said once, at the moment you first need it (`Game.guide`).
## A small card on the left; one at a time, and it goes when you have done what it says or have had time to read it.
## Once per game (`Game.s["hints"]`); Settings > Game > Hints turns them off; Pause > How to play has them all.

## id -> [title, words]. {X} is a key (a button of the controller if that is what you use).
const WORDS := {
	"choice": ["How you answer", "Answers can be Bold, Sincere or Teasing. Every woman likes two of the three, and those bring you closer. Your phone shows which."],
	"walk": ["Getting around", "Walk with {W A S D}, look with the {mouse}, run with {Shift}."],
	"goal": ["What to do next", "Your next appointment is at the top left. {Tab} opens your phone: its map shows that place, and where everybody is."],
	"meet": ["Somebody new", "Walk up to her and press {E} to talk. The clock stands still while you do."],
	"heart": ["Hearts", "Each of them has five hearts. The next one takes some affection, and a moment with her at the right place and hour. {Tab} > Hearts tells you where and when."],
	"hub": ["Time with her", "Every day you can talk with her, give her one thing and do something together. All of it brings you closer. Grey ones come back tomorrow."],
	"together": ["Together", "A star marks a story the two of you haven't had yet. The rest you can do every day. The more hearts she has, the more there is."],
	"flirt": ["Flirting", "Once a day with each of them. You can always leave it at a talk: it costs nothing."],
	"gold": ["Golden answers", "Every bold, sincere or teasing answer adds to that charm. A golden one needs as much as the number says. {Tab} > Journal shows yours."],
	"soon": ["Too soon", "She doesn't care for bold lines, and you hardly know each other. From two hearts on she takes them better."],
	"timed": ["She's waiting", "Answer before the line runs out. Saying nothing is an answer too. (Settings > Game turns the clock off.)"],
	"late": ["No hurry", "When something is about to begin, the clock waits for you. Take your time getting there."],
	"bed": ["The end of the day", "Nothing else is planned today. Go on exploring, visit somebody, or sleep in your bed upstairs in the villa to start the next morning."],
	"time": ["Time to spare", "The day is yours until then: visit somebody, or look around. Sitting down on a bench makes the hours go faster, and so does a nap in your bed."],
	"bag": ["Something to give", "It's in your bag now. Talk to somebody and choose “Give her something”. Each of them has two things she loves."],
	"kiosk": ["The kiosk", "Pick one gift a day here. It's on the house."],
	"journal": ["Your journal", "{Tab} > Journal keeps what you are looking for, Lucia's letters and your bag."],
	"message": ["A message", "{Tab} opens your phone. Some messages wait for an answer. You can take as long as you like."],
	"invite": ["An invitation", "Somebody would like to see you today. Where and when is at the top left, and a heart marks it on the map. If you can't come, she will ask again."],
	"swim_ask": ["Swimming together", "From today you can ask somebody for a swim: talk to her by day, then “Do something together”."],
	"beside": ["Company", "She walks with you for a while. Go wherever you like, or talk to her with {E}."],
	"water": ["In the water", "Swim with {W A S D}. Look down to dive, and hold {Space} to come up."],
	"ski": ["The jet ski", "{W} is the gas, {S} the brake, {A} and {D} steer, {Shift} goes faster. {E} takes you back to the beach."],
	"sit": ["A quiet place", "Time runs faster while you sit. {E} to stand up."],
	"photo": ["Beautiful light", "{P} stops time for a photo: walk round, choose the light, ask her to pose. Your pictures are in the phone, under Messages."],
	"search": ["Out in the storm", "Follow the light in the dark. The top left says how far away she is."],
	"spring": ["The hot spring", "After dark, with two hearts, you can bring somebody here: “Do something together”."],
	"red": ["The house with the red door", "Each of the six is good at one thing on the list. Ask them, one after the other: “Do something together”."],
	"several": ["More than one", "You are close to more than one of them now, and people talk. If one of them asks, the truth costs least. Choosing one cools the others a little."],
	"lied": ["She knows", "What you said wasn't true, and she knows it. Talk to her and put it right before Lantern Night."],
	"last": ["Lantern Night", "It's on day 7. A woman with four hearts will light her lantern with you, if you ask her. You can also let yours fly alone."],
	"look": ["Who looks away first", "Your eyes drift. Bring them back with the {mouse} and keep the dot inside the small ring until the big one is full. She'll do what she can to make you look away."],
}
const PAD := {"W A S D": "left stick", "mouse": "right stick", "Shift": "left stick, pressed", "Space": "X", "E": "A", "Tab": "Y", "W": "stick up", "S": "stick down", "A": "stick left", "D": "stick right"}

const ANSWERS := ["choice", "gold", "timed", "hub", "flirt", "together"]      # these stand beside the answers they are about

signal closed

var now := ""                    # the one that is on the screen
var _queue: Array[String] = []
var _card: Control
var _left := 0.0                 # seconds it still stays
var _age := 0.0
var _gap := 0.0
var _stale := 0.0                # since one about answers began to wait
var _look := 0.0
var _far := 0.0                  # how far you have walked
var _at := Vector3.INF
var _waited := 0.0
var _modal: Control

func _init() -> void:
	name = "Guide"
	process_mode = Node.PROCESS_MODE_PAUSABLE

func had(id: String) -> bool:
	return id in (Game.s.get("hints", []) as Array)

func _off() -> bool:
	return not bool(Settings.v["hints"]) or Game.story.fast or Game.ui == null

func show(id: String) -> void:
	if _off() or had(id) or id in _queue or not WORDS.has(id):
		return
	Game.s["hints"].append(id)
	if id in ANSWERS and Game.mode == "talk":      # about what is on the screen now
		_queue.push_front(id)
		_stale = 0.0
		if now != "":
			_close("next")
		_gap = 0.0
	else:
		_queue.append(id)

## Forget what is waiting: another game begins.
func clear() -> void:
	_queue.clear()
	_close("")
	_far = 0.0
	_at = Vector3.INF
	_waited = 0.0

static func words(t: String, size: int) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("normal_font", Kit.font("body", 400))
	l.add_theme_font_override("bold_font", Kit.font("body", 700))
	for k in ["normal_font_size", "bold_font_size"]:
		l.add_theme_font_size_override(k, size)
	l.add_theme_color_override("default_color", Kit.CREAM)
	l.add_theme_constant_override("line_separation", 4)
	var rx := RegEx.create_from_string("\\{([^}]+)\\}")
	for m in rx.search_all(t):
		var k := m.get_string(1)
		t = t.replace(m.get_string(), "[b][color=#%s]%s[/color][/b]" % [Kit.GOLD.to_html(false), PAD.get(k, k) if Pad.used else k])
	l.text = t
	return l

func _open(id: String) -> void:
	now = id
	_age = 0.0
	_left = 4.0 + str(WORDS[id][1]).length() * 0.062
	Reports.note("hint", {"id": id})
	var p := Kit.panel(Color(0.10, 0.055, 0.11, 0.88), 18, 18)
	var v := Kit.vbox(6)
	var h := Kit.hbox(10)
	h.add_child(Kit.icon("tip", 24, Kit.GOLD))
	h.add_child(Kit.label(WORDS[id][0], 25, Kit.GOLD, "serif", 600))
	v.add_child(h)
	var w := words(WORDS[id][1], 21)
	w.custom_minimum_size.x = 410
	v.add_child(w)
	p.add_child(v)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 44
	p.offset_right = 490
	p.offset_top = -270
	p.offset_bottom = -270
	p.modulate.a = 0.0
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.ui.root.add_child(p)
	Game.ui.root.move_child(p, Game.ui.black.get_index())      # under the black, over the rest
	_card = p
	Sfx.play("ui_open", -16.0)

func _close(why: String) -> void:
	if now != "" and why != "":
		Reports.note("hint gone", {"id": now, "why": why, "after": snappedf(_age, 0.1)})
		if why in ["answered", "next"] and _age < 2.5:      # nobody reads that fast: it comes again another time
			Game.s["hints"].erase(now)
	now = ""
	_gap = 2.5
	if _card and is_instance_valid(_card):
		var c := _card
		var tw := c.create_tween()
		tw.tween_property(c, "modulate:a", 0.0, 0.3)
		tw.tween_callback(c.queue_free)
	_card = null

## You did it: no need to read on.
func _done() -> bool:
	match now:
		"walk":
			return _far > 9.0
		"meet", "beside", "lied":
			return Game.mode == "talk"
		"sit":
			return Game.moments.on == ""
		"water":
			return not Game.player.swim
		"kiosk":
			return Game.s["flags"].get("kiosk", 0) == Game.s["day"]
	return false

func _process(dt: float) -> void:
	if Game.ui == null or Game.player == null or Game.world == null or Game.mode in ["title", "load"]:
		return
	var choosing := Game.ui.choices.get_child_count() > 0 and Game.mode == "talk"
	var free: bool = (Game.mode in ["play", "sit"] or choosing) and Game.ui.black.color.a < 0.2 and not Game.ui.hidden_ui and _modal == null
	if now != "":
		_card.modulate.a = move_toward(_card.modulate.a, 1.0 if free else 0.0, dt * 4.0)
		if free:
			_age += dt
			_left -= dt
			if _age > 2.5 and _done():
				_close("done")
			elif _left <= 0.0:
				_close("time")
			elif now in ANSWERS and not choosing:
				_close("answered")
		elif now in ANSWERS and _age > 0.1:
			_close("answered")
	else:
		_gap -= dt
		_stale = 0.0 if choosing else _stale + dt
		if _stale > 1.5:                                     # answered before it could come up
			for id: String in _queue.filter(func(q: String) -> bool: return q in ANSWERS):
				_queue.erase(id)
				Game.s["hints"].erase(id)
		if free and _gap <= 0.0 and _queue.size() and (choosing or not Game.ui.talk.visible):
			_open(_queue.pop_front())
	if Game.mode == "sit":
		show("sit")
	if Game.mode == "play":
		var p := Game.player.global_position
		if _at != Vector3.INF and p.distance_to(_at) < 3.0:
			_far += p.distance_to(_at)
		_at = p
		_look -= dt
		if _look <= 0.0:
			_look = 0.4
			_watch()

## What is happening for the first time?
func _watch() -> void:
	if _off():
		return
	var s: Dictionary = Game.s
	var f: Dictionary = s["flags"]
	var p := Game.player.global_position
	var h: float = s["hour"]
	var day: int = s["day"]
	var e := Game.event()
	show("walk")
	if _far > 6.0 or had("heart"):
		show("goal")
	if had("goal") and not had("meet"):
		for id: String in Game.IDS:
			if not f.has("met_" + id) and Game.women[id].visible and p.distance_to(Game.women[id].global_position) < 13.0:
				show("meet")
	if not e.is_empty() and h >= float(e["hour"]) - 0.02 and p.distance_to(Build.marks[e["at"]]["at"]) > 25.0:
		show("late")
	if e.is_empty() and h >= 18.0 and h < 24.0:
		show("bed")
	if day >= 2 and not e.is_empty() and h < float(e["hour"]) - 3.0:
		_waited += 0.4
		if _waited > 50.0:
			show("time")
	if Game._gifts().size():
		show("bag")
	if Game.main and p.distance_to(Game.world.spot("bar") + Vector3(-4.6, 1.3, -1.0)) < 6.0:
		show("kiosk")
	if (s["letters"] as Array).size() or (s["quests"] as Dictionary).size() > 2:
		show("journal")
	if Game.invited() != "":
		show("invite")
	elif Game.unread() > 0:
		show("message")
	if day >= 3 and h < 17.0 and Game.IDS.any(func(i: String) -> bool: return Game.can_swim(i)):
		show("swim_ask")
	if h >= 17.4 and h < 19.0 and had("goal") and now == "" and not Pad.used:
		show("photo")
	if Game.player.swim:
		show("water")
	if Game.player.riding:
		show("ski")
	if not Game.heat.searching.is_empty():
		show("search")
	if f.has("spring_found"):
		show("spring")
	if f.has("red_found"):
		show("red")
	if day < 7 and Game.heat.involved().size() >= 2:
		show("several")
	for id: String in Game.IDS:
		if f.has("lied_" + id):
			show("lied")
	if day >= 5:
		show("last")

# ------------------------------------------------------------------ one that waits
## Before something that needs your hands at once: in the middle, until you say so.
func explain(id: String) -> void:
	if _off() or had(id):
		return
	Game.s["hints"].append(id)
	Reports.note("hint", {"id": id})
	Game.ui.talk.visible = false
	_modal = CenterContainer.new()
	_modal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.ui.root.add_child(Kit.full(_modal))
	var p := Kit.panel(Color(0.10, 0.055, 0.11, 0.92), 26, 36)
	var v := Kit.vbox(12)
	v.add_child(MenuKit.centred(Kit.label(WORDS[id][0], 52, Kit.CREAM, "title")))
	var w := words(WORDS[id][1], 24)
	w.custom_minimum_size.x = 640
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(w)
	v.add_child(MenuKit.centred(Kit.label(("A" if Pad.used else "Space") + " to begin", 19, Kit.DIM)))
	p.add_child(v)
	_modal.add_child(p)
	_modal.modulate.a = 0.0
	_modal.create_tween().tween_property(_modal, "modulate:a", 1.0, 0.3)
	Sfx.play("ui_open", -10.0)
	_age = 0.0
	await closed
	_modal.queue_free()
	_modal = null

func _input(e: InputEvent) -> void:
	if _modal and Game.mode != "menu" and not Reports.open and e.is_action_pressed("next"):
		get_viewport().set_input_as_handled()
		closed.emit()

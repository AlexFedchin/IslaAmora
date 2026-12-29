class_name MenuPages
extends RefCounted
## The kiosk, how to play, the endings gallery and the text of the credits.

const ENDINGS := {
	"marisol": ["Marisol", "A lantern for two, and salsa after"], "freya": ["Freya", "Quiet light over deep water"], "scarlett": ["Scarlett", "A song nobody else gets to hear"],
	"naomi": ["Naomi", "The one picture she is in"], "isadora": ["Isadora", "The lady of the house says yes"], "bianca": ["Bianca", "All bets won at once"],
	"friends": ["Friends of the island", "Seven lanterns, one table"], "alone": ["The one that flew alone", "Sometimes the sky is the date"], "keeper": ["Keeper of the light", "What Lucia left behind"],
}

static func endings(menu: Menu, seen: Array) -> Control:
	var panel := MenuKit.glass(40)
	var v := Kit.vbox(20)
	panel.add_child(v)
	v.add_child(MenuKit.heading("Memories & Endings", "%d of %d endings found" % [ENDINGS.keys().filter(func(k: String) -> bool: return k in seen).size(), ENDINGS.size()]))
	var bar := CenterContainer.new()
	v.add_child(bar)
	var g := GridContainer.new()
	var all := _moments()
	var show := {}
	show["do"] = func(i: int) -> void:
		for c in bar.get_children():
			bar.remove_child(c)
			c.queue_free()
		bar.add_child(MenuKit.tabs(["Endings", "Moments"], i, show["do"], 24))
		g.visible = i == 0
		all.visible = i == 1
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 18)
	v.add_child(g)
	v.add_child(all)
	show["do"].call(0)
	for k in ENDINGS:
		var got: bool = k in seen
		var p := MenuKit.card(18, got)
		p.custom_minimum_size = Vector2(440, 150)
		var row := Kit.hbox(18)
		p.add_child(row)
		var pic: Control
		if got and Game.WOMEN.has(k):
			pic = MenuKit.portrait(k, Vector2(90, 110), 14)
		else:
			pic = CenterContainer.new()
			pic.custom_minimum_size = Vector2(90, 110)
			pic.add_child(MenuKit.lantern(56.0) if got else Kit.label("?", 76, Color(Kit.GOLD, 0.45), "title"))
		row.add_child(pic)
		var t := Kit.vbox(6)
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		t.add_child(MenuKit.text(ENDINGS[k][0] if got else "?", 290, 30, Kit.CREAM if got else Kit.DIM, "serif", 600))
		t.add_child(MenuKit.text(ENDINGS[k][1] if got else "Still waiting for you.", 290, 20, Kit.GOLD if got else Kit.DIM, "serif_i", 500))
		row.add_child(t)
		g.add_child(p)
	var back := CenterContainer.new()
	back.add_child(MenuKit.button("Back", menu.back))
	v.add_child(back)
	return panel

## Every scene she has, in any week so far; the ones you have never seen stay dark.
static func _moments() -> Control:
	var v := Kit.vbox(10)
	var had: Array = Game.heat.book["scenes"]
	for id in Game.IDS:
		var row := Kit.hbox(8)
		v.add_child(row)
		row.add_child(MenuKit.portrait(id, Vector2(62, 70), 12))
		var list: Array = Heat.MOMENTS.filter(func(m: Array) -> bool: return Game.story.scenes.has((m[0] as String) % id))
		for m in list:
			var got: bool = (m[0] as String) % id in had
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", Kit.box(Color(Game.WOMEN[id]["color"], 0.30) if got else Color(0.03, 0.02, 0.05, 0.72), 12, Color(Kit.GOLD, 0.45 if got else 0.10), 8))
			p.custom_minimum_size = Vector2(100, 70)
			var l := MenuKit.centred(MenuKit.text(m[1] if got else "?", 84, 16 if got else 26, Kit.CREAM if got else Color(Kit.GOLD, 0.30), "serif", 600))
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			p.add_child(l)
			row.add_child(p)
	return v

# --------------------------------------------------------------- the kiosk
## One thing a day, on the house. A name under what you know somebody loves.
static func shop(menu: Menu) -> Control:
	var panel := MenuKit.glass(36)
	var v := Kit.vbox(18)
	panel.add_child(v)
	var had: bool = Game.s["flags"].get("kiosk", 0) == Game.s["day"]
	v.add_child(MenuKit.heading("The Kiosk", "You have picked something today. Come back tomorrow." if had else "Pick one thing a day, for somebody in particular. It's on the house."))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	for i: String in Game.ITEMS:
		if not Game.ITEMS[i][1]:
			continue
		var p := MenuKit.card(16)
		p.custom_minimum_size = Vector2(312, 206)
		var t := Kit.vbox(8)
		p.add_child(t)
		var name_ := MenuKit.text(Game.ITEMS[i][0], 280, 25, Kit.CREAM, "serif", 600)
		name_.custom_minimum_size.y = 36
		t.add_child(name_)
		t.add_child(MenuKit.text(Game.ITEMS[i][2], 280, 18, Kit.DIM))
		t.add_child(MenuKit.spring())
		var who: Array = Game.IDS.filter(func(id: String) -> bool: return i in Game.WOMEN[id]["loves"] and Game.s["flags"].has("loves_" + id))
		var own := int(Game.s["bag"].get(i, 0))
		t.add_child(Kit.label("%s loves this" % Game.WOMEN[who[0]]["name"] if who.size() else ("In your bag: %d" % own if own else " "), 17, Kit.GOLD))
		var b := MenuKit.button("Take it", func() -> void:
			if Game.s["flags"].get("kiosk", 0) != Game.s["day"]:
				Game.s["flags"]["kiosk"] = Game.s["day"]
				Game.give(i)
				menu.back(), 280.0, 21)
		b.disabled = had
		t.add_child(b)
		g.add_child(p)
	var close := CenterContainer.new()
	close.add_child(MenuKit.button("Close", menu.back))
	v.add_child(close)
	return panel

# ---------------------------------------------------------------- how to play
const KEYS := [["W A S D  /  arrows", "Walk"], ["Mouse", "Look around"], ["Shift", "Run"], ["Space", "Jump, swim up"], ["E", "Talk, use, pick up"],
	["Space  /  Enter  /  click", "Next line"], ["1 to 9", "Pick an answer"], ["Tab", "Your phone"], ["P", "Take a photo"], ["Esc", "Pause, back"], ["F8", "Report a problem"]]
## What the hints say, in an order to read: the ones that explain the game, not those about a single moment.
const TOPICS := ["choice", "heart", "hub", "together", "gold", "soon", "invite", "late", "time", "bed", "kiosk", "bag", "journal", "look", "last", "several"]

static func how(menu: Menu) -> Control:
	var panel := MenuKit.glass(40)
	var v := Kit.vbox(18)
	panel.add_child(v)
	v.add_child(MenuKit.heading("How to play"))
	var bar := CenterContainer.new()
	v.add_child(bar)
	var topics := Kit.vbox(12)
	for id: String in TOPICS:
		var p := MenuKit.card(16)
		var c := Kit.vbox(4)
		c.add_child(Kit.label(Guide.WORDS[id][0], 26, Kit.GOLD, "serif", 600))
		var w := Guide.words(Guide.WORDS[id][1], 21)
		w.custom_minimum_size.x = 980
		c.add_child(w)
		p.add_child(c)
		topics.add_child(p)
	topics.custom_minimum_size.x = 1020
	var game := MenuKit.scroll(topics, Vector2(1050, 560))
	v.add_child(game)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 60)
	g.add_theme_constant_override("v_separation", 14)
	for q in KEYS:
		var k := Kit.label(q[0], 25, Kit.GOLD, "body", 600)
		k.custom_minimum_size.x = 440
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(k)
		var l := Kit.label(q[1], 25)
		l.custom_minimum_size.x = 440
		g.add_child(l)
	g.custom_minimum_size.y = 560
	v.add_child(g)
	var show := {}
	show["do"] = func(i: int) -> void:
		for c in bar.get_children():
			bar.remove_child(c)
			c.queue_free()
		bar.add_child(MenuKit.tabs(["The game", "Controls"], i, show["do"], 24))
		game.visible = i == 0
		g.visible = i == 1
	show["do"].call(0)
	var back := CenterContainer.new()
	back.add_child(MenuKit.button("Back", menu.back))
	v.add_child(back)
	return panel

# --------------------------------------------------------------- credits
static func credit_lines() -> Array:
	if FileAccess.file_exists("res://data/credits.txt"):
		return Array(FileAccess.get_file_as_string("res://data/credits.txt").split("\n")).map(func(l: String) -> String: return l.strip_edges())
	return ["# Music", "Windswept and Dream Culture", "and other pieces by Kevin MacLeod (incompetech.com)", "CC BY 4.0", "",
		"# Made with", "Godot Engine", "", "# Thank you", "for spending seven days on the island."]

static func credits_column() -> VBoxContainer:
	var v := Kit.vbox(10)
	var add := func(c: Label) -> void: v.add_child(MenuKit.centred(c))
	add.call(Kit.shadow(Kit.label("Isla Amora", 110, Kit.CREAM, "title")))
	v.add_child(MenuKit.hairline(520))
	v.add_child(MenuKit.gap(60))
	for l in credit_lines():
		if l.begins_with("# "):
			v.add_child(MenuKit.gap(34))
			add.call(Kit.shadow(Kit.label(l.substr(2), 40, Kit.GOLD, "title")))
		elif l == "":
			v.add_child(MenuKit.gap(14))
		else:
			add.call(Kit.shadow(MenuKit.text(l, 1100, 26, Kit.CREAM, "serif", 500)))
	v.custom_minimum_size.x = 1100
	return v

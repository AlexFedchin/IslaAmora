class_name MenuPages
extends RefCounted
## The kiosk, the endings gallery and the text of the credits.

const ENDINGS := {
	"marisol": ["Marisol", "A lantern for two, and salsa after"], "freya": ["Freya", "Quiet light over deep water"], "scarlett": ["Scarlett", "A song nobody else gets to hear"],
	"naomi": ["Naomi", "The one picture she is in"], "isadora": ["Isadora", "The lady of the house says yes"], "bianca": ["Bianca", "All bets won at once"],
	"friends": ["Friends of the island", "Seven lanterns, one table"], "alone": ["The one that flew alone", "Sometimes the sky is the date"], "keeper": ["Keeper of the light", "What Lucia left behind"],
}
const SHELL_PRICE := 8

static func endings(menu: Menu, seen: Array) -> Control:
	var panel := MenuKit.glass(40)
	var v := Kit.vbox(20)
	panel.add_child(v)
	v.add_child(MenuKit.heading("Memories & Endings", "%d of %d endings found" % [ENDINGS.keys().filter(func(k: String) -> bool: return k in seen).size(), ENDINGS.size()]))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 18)
	v.add_child(g)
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

# --------------------------------------------------------------- the kiosk
static func shop(menu: Menu) -> Control:
	var panel := MenuKit.glass(36)
	var v := Kit.vbox(18)
	panel.add_child(v)
	var fill := {}
	fill["do"] = func(note: String) -> void:
		for c in v.get_children():
			v.remove_child(c)
			c.queue_free()
		v.add_child(MenuKit.heading("The Kiosk", "Little things, for somebody in particular"))
		var money := Kit.hbox(12)
		money.alignment = BoxContainer.ALIGNMENT_CENTER
		money.add_child(Kit.icon("coin", 30, Kit.GOLD))
		money.add_child(Kit.label("%d coins" % Game.s["money"], 32, Kit.CREAM, "serif", 600))
		v.add_child(money)
		var g := GridContainer.new()
		g.columns = 5
		g.add_theme_constant_override("h_separation", 14)
		g.add_theme_constant_override("v_separation", 14)
		v.add_child(g)
		for i in Game.ITEMS:
			var price: int = Game.ITEMS[i][1]
			if price <= 0:
				continue
			var p := MenuKit.card(16)
			p.custom_minimum_size = Vector2(312, 196)
			var t := Kit.vbox(8)
			p.add_child(t)
			var name_ := MenuKit.text(Game.ITEMS[i][0], 280, 25, Kit.CREAM, "serif", 600)
			name_.custom_minimum_size.y = 36
			t.add_child(name_)
			t.add_child(MenuKit.text(Game.ITEMS[i][2], 280, 18, Kit.DIM))
			t.add_child(MenuKit.spring())
			var own := int(Game.s["bag"].get(i, 0))
			t.add_child(Kit.label("In your bag: %d" % own if own else " ", 17, Kit.GOLD))
			var b := MenuKit.button("Buy  ·  %d" % price, func() -> void:
				if Game.s["money"] >= price:
					Game.add_money(-price)
					Game.give(i)
					fill["do"].call.call_deferred("%s, wrapped and in your bag." % Game.ITEMS[i][0]), 280.0, 21)
			b.disabled = Game.s["money"] < price
			t.add_child(b)
			g.add_child(p)
		var sell := MenuKit.card(16)
		var row := Kit.hbox(18)
		sell.add_child(row)
		var shells := int(Game.s["bag"].get("shell", 0))
		var l := Kit.label("Sell shells, %d coins each  ·  you have %d" % [SHELL_PRICE, shells], 24)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		var trade := func(n: int) -> void:
			n = mini(n, int(Game.s["bag"].get("shell", 0)))
			if n <= 0:
				return
			Game.give("shell", -n)
			Game.add_money(n * SHELL_PRICE)
			fill["do"].call.call_deferred("Sold. +%d coins." % (n * SHELL_PRICE))
		for q in [["Sell one", 1], ["Sell all", 999]]:
			var b := MenuKit.button(q[0], trade.bind(q[1]), 180.0, 21)
			b.disabled = shells == 0
			row.add_child(b)
		v.add_child(sell)
		v.add_child(MenuKit.centred(Kit.label(note if note != "" else " ", 22, Kit.GOLD, "serif_i", 500)))
		var close := CenterContainer.new()
		close.add_child(MenuKit.button("Close", menu.back))
		v.add_child(close)
	fill["do"].call("")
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

class_name MenuPhone
extends PanelContainer
## Your phone: hearts, map, journal (what you look for, the letters, your bag and charm), messages (with your photos).

const TABS := ["Hearts", "Map", "Journal", "Messages"]
const W := 1244.0
const H := 750.0
## name, label offset in map pixels
const PLACES := {"villa": ["The villa", Vector2(0, -46)], "bar": ["Tipsy Parrot", Vector2(-22, 8)], "beach": ["Beach", Vector2(-8, -16)], "bonfire": ["Bonfire", Vector2(30, 12)],
	"surf": ["Surf shack", Vector2(14, 8)], "dock": ["Dock", Vector2(0, 8)], "lab": ["Marine lab", Vector2(8, -28)], "pools": ["Tide pools", Vector2(2, 9)],
	"lagoon": ["Lagoon", Vector2(0, -26)], "gazebo": ["Gazebo", Vector2(8, 8)], "lighthouse": ["Lighthouse", Vector2(-18, -28)], "cliff": ["The cliff", Vector2(-20, 8)], "cove": ["Secret cove", Vector2(26, -26)],
	"redhouse": ["The red door", Vector2(0, -28)], "spring": ["Hot spring", Vector2(0, 8)], "wreck": ["The old boat", Vector2(8, 8)], "orchard": ["Garden", Vector2(8, 8)]}
const HIDDEN := ["redhouse", "spring", "wreck", "orchard"]          # a question mark until you have been there
const LETTER_AT := {1: "the library", 2: "the lighthouse", 3: "the cove", 4: "the gazebo", 5: "the lagoon", 6: "the dock", 7: "the cliff"}

var menu: Menu
var tab := 0
var _bar: CenterContainer
var _body: VBoxContainer

func _init(m: Menu, start := 0) -> void:
	menu = m
	tab = start
	var s := Kit.box(Color(Kit.NIGHT.lerp(Kit.PLUM, 0.35), 0.96), 52, Color(Kit.GOLD, 0.55), 38)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 50
	add_theme_stylebox_override("panel", s)
	var v := Kit.vbox(12)
	add_child(v)
	var top := Kit.hbox(12)
	var h: float = Game.s["hour"]
	var when := Kit.label("Day %d  ·  %02d:%02d" % [Game.s["day"], int(h) % 24, int(fposmod(h, 1.0) * 6.0) * 10], 21, Kit.GOLD)
	when.custom_minimum_size.x = 260
	top.add_child(when)
	var name_ := MenuKit.centred(Kit.label("Isla Amora", 34, Kit.CREAM, "title"))
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_)
	var keys := Kit.label("Q / E  tabs    Tab  close", 19, Kit.DIM)
	keys.custom_minimum_size.x = 260
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(keys)
	v.add_child(top)
	_bar = CenterContainer.new()
	v.add_child(_bar)
	v.add_child(MenuKit.hairline(W))
	v.add_child(MenuKit.gap(2))
	_body = Kit.vbox(12)
	_body.custom_minimum_size = Vector2(W, H)
	v.add_child(_body)
	show_tab(tab)

func step(d: int) -> void:
	Sfx.play("ui_click", -10.0)
	show_tab(posmod(tab + d, TABS.size()))

func show_tab(i: int) -> void:
	tab = i
	Reports.note("phone", {"tab": TABS[i]})
	for c in _bar.get_children() + _body.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var names: Array = TABS.duplicate()
	if Game.unread() > 0 and i != 3:
		names[3] = "Messages (%d)" % Game.unread()
	_bar.add_child(MenuKit.tabs(names, i, show_tab, 24))
	[_hearts, _map, _journal, _messages][i].call()
	_body.modulate.a = 0.0
	_body.create_tween().tween_property(_body, "modulate:a", 1.0, 0.18)

# --------------------------------------------------------------- hearts
func _hearts() -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 16)
	_body.add_child(g)
	for id in Game.IDS:
		g.add_child(_woman(id) if Game.s["flags"].has("met_" + id) else _stranger())

func _stranger() -> Control:
	var p := MenuKit.card(18)
	p.custom_minimum_size = Vector2((W - 32) / 3.0, (H - 16) / 2.0)
	var v := Kit.vbox(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	v.add_child(MenuKit.centred(Kit.label("?", 110, Color(Kit.GOLD, 0.5), "title")))
	v.add_child(MenuKit.centred(Kit.label("Somebody you have not met yet.\nThe map shows a question mark.", 20, Kit.DIM, "serif_i", 500)))
	return p

func _woman(id: String) -> Control:
	var w: Dictionary = Game.WOMEN[id]
	var cw := (W - 32) / 3.0
	var p := MenuKit.card(18)
	p.custom_minimum_size = Vector2(cw, (H - 16) / 2.0)
	var v := Kit.vbox(9)
	p.add_child(v)
	var top := Kit.hbox(16)
	v.add_child(top)
	top.add_child(MenuKit.portrait(id, Vector2(112, 132)))
	var who := Kit.vbox(2)
	who.add_child(Kit.label(w["name"], 38, w["color"], "title"))
	who.add_child(Kit.label("%d  ·  %s" % [w["age"], str(w["from"]).get_slice(",", 0)], 19, Kit.CREAM))
	who.add_child(MenuKit.text(w["job"], cw - 170, 18, Kit.DIM))
	top.add_child(who)
	v.add_child(MenuKit.hearts(id))
	var hint := MenuKit.text(Game.hint(id), cw - 40, 19, Kit.CREAM, "serif_i", 500)
	hint.custom_minimum_size.y = 58
	hint.max_lines_visible = 3
	v.add_child(hint)
	v.add_child(MenuKit.spring())
	var likes := Kit.hbox(8)
	likes.add_child(Kit.label("Likes", 18, Kit.DIM))
	for k in w["likes"]:
		likes.add_child(MenuKit.gap(0, 4))
		likes.add_child(Kit.icon(k, 22, Kit.TAG[k]))
		likes.add_child(Kit.label(Kit.TAGNAME[k], 18, Kit.TAG[k]))
	v.add_child(likes)
	# her favourite things only show once you have found one out
	var loves := "Favourite gift: still a mystery"
	if Game.s["flags"].has("loves_" + id):
		loves = "Loves: " + ", ".join((w["loves"] as Array).map(func(i: String) -> String: return str(Game.ITEMS[i][0]).to_lower()))
	var l := MenuKit.text(loves, cw - 40, 17, Kit.GOLD if Game.s["flags"].has("loves_" + id) else Kit.DIM)
	l.max_lines_visible = 2
	v.add_child(l)
	return p

# --------------------------------------------------------------- map
func _map() -> void:
	var h := Kit.hbox(28)
	_body.add_child(h)
	var side := H
	var k := side / 360.0
	var at := func(p: Vector3) -> Vector2: return Vector2(p.x, p.z) * k + Vector2(side, side) * 0.5
	var m := MenuKit.rounded(load("res://assets/ui/map.png"), Vector2(side, side), 22)
	m.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(side, side)
	holder.add_child(m)
	h.add_child(holder)
	var spots: Dictionary = Game.world.data["spots"] if Game.world else {}
	var names: Array[Rect2] = []
	for n in PLACES:
		if not spots.has(n):
			continue
		var q: Vector2 = at.call(Game.world.spot(n))
		var dot := Kit.icon("dot", 11, Kit.GOLD)
		dot.position = q - Vector2(5.5, 5.5)
		holder.add_child(dot)
		var known: bool = n not in HIDDEN or Game.s["flags"].has(n + "_found")
		if not known:
			dot.modulate.a = 0.55
		var l := Kit.shadow(Kit.label(PLACES[n][0] if known else "?", 18, Kit.CREAM, "body", 600), 0.95)
		holder.add_child(l)
		var off: Vector2 = PLACES[n][1]
		var sz := l.get_minimum_size()
		l.position = q + off - Vector2(sz.x * 0.5, 0.0)
		names.append(Rect2(l.position, sz))
	var taken: Array[Vector2] = []
	var here: Array[String] = []
	var strangers := 0
	_goals(holder, at, taken, names)
	for id in Game.IDS:
		var w: Node3D = Game.women.get(id)
		if w == null or not w.visible:
			continue
		var met: bool = Game.s["flags"].has("met_" + id)
		if met:
			here.append(id)
		else:
			strangers += 1
		var q: Vector2 = at.call(w.global_position) + Vector2(0, -14)
		q = _free_spot(q, taken, names)
		taken.append(q)
		var pin := _pin(id if met else "", 34.0)
		pin.position = q - Vector2(17, 17)
		holder.add_child(pin)
	if Game.player:
		var me := Control.new()
		me.position = at.call(Game.player.global_position)
		var yaw: float = Game.player.yaw
		me.draw.connect(func() -> void:
			var f := Vector2(-sin(yaw), -cos(yaw))
			var r := f.orthogonal()
			var pts := PackedVector2Array([f * 19.0, -f * 11.0 + r * 12.0, -f * 4.0, -f * 11.0 - r * 12.0])
			me.draw_circle(Vector2.ZERO, 24.0, Color(Kit.CORAL, 0.22), true, -1.0, true)
			me.draw_colored_polygon(pts, Kit.CORAL)
			me.draw_polyline(pts + PackedVector2Array([pts[0]]), Kit.CREAM, 2.0, true))
		holder.add_child(me)
	var legend := Kit.vbox(16)
	legend.custom_minimum_size.x = W - side - 28
	h.add_child(legend)
	legend.add_child(Kit.label("The island", 44, Kit.CREAM, "title"))
	legend.add_child(MenuKit.hairline(300, true))
	var you := Kit.hbox(12)
	you.add_child(Kit.icon("pin", 24, Kit.CORAL))
	you.add_child(Kit.label("You are here", 22))
	legend.add_child(you)
	for q: Array in _next():
		var line := Kit.hbox(12)
		var ic := Kit.icon(q[1], 24, q[2])
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(ic)
		line.add_child(MenuKit.text(q[3], W - side - 70, 21))
		legend.add_child(line)
	legend.add_child(MenuKit.gap(8))
	legend.add_child(Kit.label("Out and about", 22, Kit.GOLD))
	if strangers:
		var row := Kit.hbox(14)
		row.add_child(_pin("", 34.0))
		var n := Kit.label("Somebody you haven't met", 22)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(n)
		legend.add_child(row)
	if here.is_empty() and strangers == 0:
		legend.add_child(MenuKit.text("Nobody you know is around just now.", 380, 21, Kit.DIM, "serif_i", 500))
	for id in here:
		var row := Kit.hbox(14)
		row.add_child(_pin(id, 34.0))
		var n := Kit.label(Game.WOMEN[id]["name"], 22)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(n)
		legend.add_child(row)

## Where you are expected: the next appointment (a star) and whoever has asked for you (a heart). [mark, icon, colour, words]
func _next() -> Array:
	var out := []
	var e := Game.event()
	if not e.is_empty():
		out.append([e["at"], "star", Kit.GOLD, e["goal"]])
	if Game.invited() != "":
		var m := Game.story.meta(Game.next_scene(Game.s["invited"]))
		out.append([m.get("at", ""), "heart", Kit.HEART, Game.invited().replace("\n", ": ")])
	return out

func _goals(holder: Control, at: Callable, taken: Array[Vector2], names: Array[Rect2]) -> void:
	for q: Array in _next():
		if not Build.marks.has(q[0]):
			continue
		var c: Vector2 = _free_spot(at.call(Build.marks[q[0]]["at"]), taken, names)
		taken.append(c)
		var ring := Control.new()
		ring.position = c
		var col: Color = q[2]
		ring.draw.connect(func() -> void:
			ring.draw_circle(Vector2.ZERO, 21.0, Color(Kit.NIGHT, 0.85), true, -1.0, true)
			ring.draw_arc(Vector2.ZERO, 21.0, 0, TAU, 48, col, 2.5, true))
		holder.add_child(ring)
		var i := Kit.icon(q[1], 28, col)
		i.position = c - Vector2(14, 14)
		i.size = Vector2(28, 28)
		holder.add_child(i)

## Nearest place for a pin that covers neither another pin nor a name.
func _free_spot(q: Vector2, taken: Array[Vector2], names: Array[Rect2]) -> Vector2:
	for r in [0.0, 18.0, 32.0, 46.0, 62.0, 80.0]:
		for i in 12:
			var p: Vector2 = q + Vector2.from_angle(-PI / 2.0 + TAU * i / 12.0) * r
			var box := Rect2(p - Vector2(16, 16), Vector2(32, 32))
			if not names.any(func(n: Rect2) -> bool: return n.intersects(box)) and not taken.any(func(t: Vector2) -> bool: return t.distance_to(p) < 30.0):
				return p
	return q

func _pin(id: String, size: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var i := Kit.icon("heart", size, Game.WOMEN[id]["color"] if id != "" else Color(0.80, 0.78, 0.82))
	i.size = Vector2(size, size)
	c.add_child(i)
	var l := MenuKit.centred(Kit.label(str(Game.WOMEN[id]["name"]).left(1) if id != "" else "?", int(size * 0.46), Kit.NIGHT, "body", 800))
	l.size = Vector2(size, size * 0.86)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c

# --------------------------------------------------------------- journal
func _journal() -> void:
	var h := Kit.hbox(28)
	_body.add_child(h)
	var list := Kit.vbox(12)
	for q in Game.QUESTS:
		var state: String = Game.s["quests"].get(q, "")
		if state == "":
			continue
		var done := state == "done"
		var p := MenuKit.card(16, not done)
		var row := Kit.hbox(14)
		p.add_child(row)
		var mark := _tick() if done else Kit.icon("wit", 24, Kit.GOLD)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)
		var v := Kit.vbox(4)
		v.add_child(Kit.label(Game.QUESTS[q][0], 28, Kit.DIM if done else Kit.CREAM, "serif", 600))
		v.add_child(MenuKit.text(Game.QUESTS[q][1], 500, 19, Kit.DIM))
		row.add_child(v)
		list.add_child(p)
	var small := []
	var quiet: Array = Game.s["flags"].get("quiet", [])
	if quiet.size():
		small.append("Quiet places sat in: %d of %d. %s" % [quiet.size(), Moments.names().size(), ", ".join(quiet)])
	if Game.s["flags"].has("skips"):
		small.append("Best stone: %d skips" % int(Game.s["flags"]["skips"]))
	if Game.s["flags"].has("lawyer"):
		small.append("Consultations with Lawyer: %d. Legal value: none" % int(Game.s["flags"]["lawyer"]))
	if small.size():
		var p := MenuKit.card(16, false)
		var v := Kit.vbox(6)
		p.add_child(v)
		v.add_child(Kit.label("Small things", 28, Kit.CREAM, "serif", 600))
		for t: String in small:
			v.add_child(MenuKit.text(t, 540, 19, Kit.DIM))
		list.add_child(p)
	if list.get_child_count() == 0:
		list.add_child(MenuKit.text("Nothing written here yet. Go and meet somebody.", 560, 24, Kit.DIM, "serif_i", 500))
	list.custom_minimum_size.x = 590
	h.add_child(MenuKit.scroll(list, Vector2(610, H)))
	var right := Kit.vbox(14)
	right.custom_minimum_size.x = W - 610 - 28
	h.add_child(right)
	var rw := W - 610 - 28
	var found: Array = Game.s["letters"]
	right.add_child(Kit.label("Lucia's letters  ·  %d of 7" % found.size(), 30, Kit.GOLD, "serif", 600))
	var row := Kit.hbox(10)
	right.add_child(row)
	for n in range(1, 8):
		var b := MenuKit.button("", func() -> void: _read(n), 74.0)
		b.custom_minimum_size.y = 62
		b.disabled = n not in found
		var ic := Kit.icon("lock" if b.disabled else "letter", 30, Color(Kit.CREAM, 0.25) if b.disabled else Kit.GOLD)
		ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ic.offset_left = -15
		ic.offset_top = -15
		ic.offset_right = 15
		ic.offset_bottom = 15
		b.add_child(ic)
		row.add_child(b)
	right.add_child(MenuKit.text("Old envelopes are hiding around the island." if found.is_empty() else "Click on one to read it again.", rw, 19, Kit.DIM, "serif_i", 500))
	right.add_child(MenuKit.hairline(400, true))
	right.add_child(Kit.label("Your bag", 30, Kit.GOLD, "serif", 600))
	var items := Kit.vbox(8)
	for i in Game.ITEMS:
		var n := int(Game.s["bag"].get(i, 0))
		if n > 0:
			var line := Kit.hbox(12)
			line.add_child(Kit.label(Game.ITEMS[i][0], 23, Kit.CREAM, "serif", 600))
			line.add_child(Kit.label("×%d" % n, 23, Kit.GOLD, "serif", 600))
			items.add_child(line)
	if items.get_child_count() == 0:
		items.add_child(MenuKit.text("Empty. The kiosk by the bar has one gift a day for you, and the beach has shells.", rw - 20, 21, Kit.DIM, "serif_i", 500))
	items.custom_minimum_size.x = rw - 20
	var sc := MenuKit.scroll(items, Vector2(rw, 170))
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sc)
	right.add_child(MenuKit.hairline(400, true))
	right.add_child(Kit.label("Your charm", 30, Kit.GOLD, "serif", 600))
	var three := Kit.hbox(12)
	right.add_child(three)
	for k in ["fire", "heart", "wit"]:
		var q := MenuKit.card(14)
		q.custom_minimum_size.x = (rw - 24) / 3.0
		var v := Kit.vbox(8)
		q.add_child(v)
		var head := Kit.hbox(8)
		head.add_child(Kit.icon(k, 24, Kit.TAG[k]))
		head.add_child(Kit.label(Kit.TAGNAME[k], 22, Kit.TAG[k], "serif", 600))
		head.add_child(MenuKit.spring())
		head.add_child(Kit.label(str(int(Game.s["charm"][k])), 24, Kit.CREAM, "serif", 600))
		v.add_child(head)
		var bar := Control.new()             # up to 20; the small marks are where golden answers open
		bar.custom_minimum_size.y = 14
		var have := int(Game.s["charm"][k])
		var col: Color = Kit.TAG[k]
		bar.draw.connect(func() -> void:
			var top := float(Game.GOLD[-1])
			bar.draw_line(Vector2(0, 7), Vector2(bar.size.x, 7), Color(1, 1, 1, 0.12), 6.0)
			bar.draw_line(Vector2(0, 7), Vector2(bar.size.x * minf(1.0, have / top), 7), col, 6.0)
			for g: int in Game.GOLD:
				bar.draw_line(Vector2(bar.size.x * g / top - 1.0, 0), Vector2(bar.size.x * g / top - 1.0, 14), Kit.GOLD if have >= g else Color(Kit.GOLD, 0.45), 2.0))
		v.add_child(bar)
		three.add_child(q)
	right.add_child(MenuKit.text("Every bold, sincere or teasing answer raises its own. At the small marks golden answers open.", rw, 18, Kit.DIM, "serif_i", 500))

## A letter, over the phone.
func _read(n: int) -> void:
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", Kit.box(Color(0.93, 0.87, 0.76), 14, Color(Kit.GOLD, 0.8), 44))
	var ink := Color(0.24, 0.13, 0.14)
	var v := Kit.vbox(16)
	paper.add_child(v)
	v.add_child(Kit.label("Letter %d, found at %s" % [n, LETTER_AT[n]], 22, Color(ink, 0.65), "serif_i", 500))
	for l in Game.story.scenes.get("letter_%d" % n, {}).get("body", []):
		if l["k"] == "say":
			v.add_child(MenuKit.text(l["text"], 820, 32, ink, "hand"))
	var h := CenterContainer.new()
	h.add_child(MenuKit.button("Back", menu.back))
	v.add_child(h)
	menu.over(paper)

## A drawn tick: the fonts have no check mark to count on.
func _tick() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(24, 28)
	c.draw.connect(func() -> void: c.draw_polyline([Vector2(3, 15), Vector2(9, 22), Vector2(21, 7)], Kit.GOLD, 3.0, true))
	return c

# --------------------------------------------------------------- messages, and your photos beside them
const MW := 760.0
func _messages() -> void:
	var both := Kit.hbox(28)
	_body.add_child(both)
	var list := Kit.vbox(12)
	var all: Array = Game.s["messages"]
	for i in range(all.size() - 1, -1, -1):
		var m: Dictionary = all[i]
		var who: String = m["who"]
		var known: bool = Game.WOMEN.has(who)
		var p := MenuKit.card(16, not m["read"])
		var row := Kit.hbox(18)
		p.add_child(row)
		var face := MenuKit.portrait(who, Vector2(72, 72), 36)
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(face)
		var v := Kit.vbox(4)
		var head := Kit.hbox(14)
		head.add_child(Kit.label(Game.WOMEN[who]["name"] if known else who.capitalize(), 27, Game.WOMEN[who]["color"] if known else Kit.GOLD, "serif", 600))
		var d := Kit.label("Day %d%s" % [m["day"], "" if m["read"] else "  ·  new"], 18, Kit.DIM if m["read"] else Kit.CORAL)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(d)
		v.add_child(head)
		v.add_child(MenuKit.text(m["text"], MW - 160, 22))
		if m.has("scene"):
			_reply(v, m)
		row.add_child(v)
		list.add_child(p)
		m["read"] = true
	if all.is_empty():
		list.add_child(MenuKit.text("No messages yet. Give it time.", MW - 30, 24, Kit.DIM, "serif_i", 500))
	list.custom_minimum_size.x = MW - 20
	both.add_child(MenuKit.scroll(list, Vector2(MW, H)))
	_photos(both, W - MW - 28)

## Under a message that asks something: three answers; then yours, and after a moment hers.
func _reply(v: VBoxContainer, m: Dictionary) -> void:
	if m.has("you"):
		var mine := Kit.label("You:  " + str(m["you"]), 21, Kit.GOLD, "serif_i", 500)
		v.add_child(mine)
		if m.has("back"):
			var hers := MenuKit.text(m["back"], MW - 160, 22)
			v.add_child(hers)
			if not m.has("shown"):                    # she's typing
				m["shown"] = true
				hers.text = "…"
				await get_tree().create_timer(1.6, true).timeout
				if is_instance_valid(hers):
					hers.text = m["back"]
					Sfx.play("notify", -12.0)
		return
	var o := Game.heat.answers(m)
	for i in o.size():
		var b := MenuKit.button(o[i]["text"], func() -> void:
			Game.heat.answer(m, i)
			show_tab(3), MW - 170)
		b.custom_minimum_size.y = 46
		b.add_theme_font_size_override("font_size", 21)
		v.add_child(b)

# --------------------------------------------------------------- photos
func _photos(into: Control, w: float) -> void:
	var col := Kit.vbox(12)
	into.add_child(col)
	var all: Array = Game.s["memories"]
	col.add_child(Kit.label("Your photos", 30, Kit.GOLD, "serif", 600))
	if all.is_empty():
		col.add_child(MenuKit.text("No pictures yet. P stops time and lets you take one.", w, 22, Kit.DIM, "serif_i", 500))
		return
	var g := Kit.vbox(14)
	var ts := Vector2(w - 20, (w - 20) * 0.5625)
	for i in range(all.size() - 1, -1, -1):
		var m: Dictionary = all[i]
		var tex := MenuKit.image(m.get("file", ""))
		var b := Kit.button("", 20, func() -> void:
			if tex:
				menu.photo(tex, "%s  ·  Day %d" % [m["title"], m["day"]]), {"pad": 0})
		b.custom_minimum_size = Vector2(ts.x, ts.y + 38)
		var pic: Control
		if tex:
			pic = MenuKit.rounded(tex, ts - Vector2(16, 8), 12)
		else:
			var none := MenuKit.centred(Kit.label("No picture", 22, Kit.DIM, "serif_i", 500))
			none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			none.size = ts - Vector2(16, 8)
			pic = none
		pic.position = Vector2(8, 8)
		b.add_child(pic)
		var l := MenuKit.centred(Kit.label("%s  ·  Day %d" % [m["title"], m["day"]], 19))
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.position = Vector2(8, ts.y + 4)
		l.size = Vector2(ts.x - 16, 28)
		b.add_child(l)
		g.add_child(b)
	col.add_child(MenuKit.scroll(g, Vector2(w, H - 50)))

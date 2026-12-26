extends "res://scripts/minigame.gd"
## Behind the Tipsy Parrot: read the order, remember it, pick in order, pour to the line, shake on the beat.

const INGR := [       # id, name on the shelf, colour in the glass
	["rum", "White rum", Color(0.97, 0.90, 0.72)], ["curacao", "Blue curaçao", Color(0.16, 0.62, 0.90)],
	["hibiscus", "Hibiscus", Color(0.86, 0.14, 0.34)], ["lime", "Lime", Color(0.60, 0.84, 0.28)],
	["mango", "Mango", Color(1.0, 0.66, 0.16)], ["passion", "Passion fruit", Color(0.95, 0.42, 0.20)],
	["coconut", "Coconut", Color(0.97, 0.95, 0.90)], ["mint", "Mint", Color(0.22, 0.66, 0.42)]]
const DRINKS := [     # name, recipe (the first n are used)
	["The Second Glance", [2, 0, 3, 7, 4]], ["Slow Sunset", [4, 5, 0, 2, 3]], ["The Blushing Mermaid", [6, 1, 0, 2, 7]],
	["Barefoot Confession", [6, 4, 3, 0, 5]], ["The Almost Kiss", [5, 2, 7, 0, 4]], ["Midnight Excuse", [1, 3, 0, 6, 7]]]
const GUESTS := ["for the poet at table two, who is pretending to write", "for the lady in linen, who keeps looking over",
	"for the captain, who says he only came for the view", "for the newlyweds (one straw, their idea)",
	"for the violinist, off duty and dangerous", "for the man who tips in seashells"]
const BEAT := 0.52
const SHAKES := 10

var step := ""                   # card, pick, pour, shake, serve
var order := 0
var orders: Array = []           # [drink index, guest index]
var recipe: Array = []
var picked: Array = []
var wrong := 0
var slot_wrong := 0
var fill := 0.0
var target := 0.72
var pouring := false
var scores: Array = []
var _memory := 0.0
var _pour := 0.0
var _shake := 0.0
var _s := 0.0                    # seconds in this step
var _hover := -1
var _bump := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _bad := 0.0
var _dir := 0
var _travel := 0.0
var _tilt := 0.0
var _tilt_to := 0.0
var _done_beats := {}
var _word := ""
var _word_age := 9.0
var _beat_n := -1
var _next_demo := 1.0

func _title() -> String:
	return "Behind the Bar"

func _how() -> String:
	return "Three orders. Bianca will only say each recipe once."

func _keys() -> String:
	return "Click or 1–8 to pick  ·  hold Space or mouse to pour  ·  move the mouse or tap A, D to shake"

func _setup() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var ds := [0, 1, 2, 3, 4, 5]
	var gs := [0, 1, 2, 3, 4, 5]
	for i in 3:
		var d: int = ds.pop_at(r.randi() % ds.size())
		var g: int = gs.pop_at(r.randi() % gs.size())
		orders.append([d, g])
	if woman:
		woman.stand("idle-rail")
		react("smile")
		frame_woman(2.4, 1.52, 1.18, 42.0)

func _begin() -> void:
	_next_order()
	bubble("Listen carefully, gorgeous. I don't repeat myself.", 3.0)

func _next_order() -> void:
	var d: Array = DRINKS[orders[order][0]]
	var n := mini(5, 2 + level + (1 if order == 2 else 0))
	recipe = (d[1] as Array).slice(0, n)
	picked = []
	wrong = 0
	slot_wrong = 0
	fill = 0.0
	pouring = false
	target = randf_range(0.58, 0.84)
	_to("card")
	Sfx.play("paper", -10.0)

func _to(s: String) -> void:
	step = s
	_s = 0.0
	_next_demo = 0.6

func _show_time() -> float:
	return 1.8 + recipe.size() * (1.1 - level * 0.15)

func _tick(dt: float) -> void:
	_s += dt
	_word_age += dt
	_bad = maxf(0.0, _bad - dt * 3.0)
	for i in 8:
		_bump[i] = maxf(0.0, _bump[i] - dt * 3.5)
	match step:
		"card":
			if _s > _show_time():
				_to("pick")
				react("smirk")
		"pick":
			if demo and _s > _next_demo and picked.size() < recipe.size():
				_next_demo = _s + 0.75
				pick(recipe[picked.size()])
			elif _s > 25.0:              # nobody waits all night: what is in the glass goes out
				_memory = float(picked.size()) / float(recipe.size() + wrong * 1.5)
				_pour = 0.0
				_shake = 0.0
				_serve()
		"pour":
			if demo and _s > 0.6 and _pour <= 0.0 and fill < target - 0.006:
				pouring = true
			if pouring:
				fill += dt * (0.22 + minf(fill, 0.5) * 0.22)
				if demo and fill >= target - 0.006:
					_release()
				elif fill >= 1.0:
					fill = 1.0
					_release()
			elif _pour > 0.0 and _s > 0.9:
				_start_shake()
			elif _s > 9.0:
				_release()
		"shake":
			_tilt = lerpf(_tilt, _tilt_to, 1.0 - exp(-dt * 14.0))
			var b := int(floor((_s - 1.2) / BEAT + 0.5))
			if b != _beat_n and b >= 0 and b < SHAKES:
				_beat_n = b
				if b % 2 == 0:
					Sfx.play("shaker", -13.0, 1.0 + b * 0.01)
			if demo and _s - 1.2 >= _next_demo - 0.6 and _done_beats.size() < SHAKES:
				var k := int(round((_next_demo - 0.6) / BEAT))
				_next_demo = (k + 1) * BEAT + 0.6 + randf_range(-0.03, 0.03)
				_reverse(-1 if _dir > 0 else 1)
			if _s > 1.2 + SHAKES * BEAT + 0.2:
				_shake = 0.0
				for v: float in _done_beats.values():
					_shake += v / SHAKES
				_shake = clampf(_shake * 1.08, 0.0, 1.0)
				_serve()
		"serve":
			if _s > 3.0:
				order += 1
				if order >= 3:
					_end()
				else:
					_next_order()

func pick(i: int) -> void:
	if step != "pick" or picked.size() >= recipe.size():
		return
	_bump[i] = 1.0
	if i == recipe[picked.size()]:
		picked.append(i)
		slot_wrong = 0
		Sfx.play("ice" if picked.size() == 1 else "glass_clink", -10.0, 0.95 + picked.size() * 0.05)
		if picked.size() == recipe.size():
			_memory = float(recipe.size()) / float(recipe.size() + wrong * 1.5)
			_pour = 0.0
			_to("pour")
			react("smile")
			if wrong == 0:
				bubble("Look at that. A memory as well as a face.", 2.4)
	else:
		wrong += 1
		slot_wrong += 1
		_bad = 1.0
		Sfx.play("fail", -18.0)
		react("smirk")
		bubble(["Nope. Eyes up here when I'm ordering.", "Not that one, sweetheart.", "Interesting choice. Wrong, but interesting."][wrong % 3], 2.0)

func _release() -> void:
	pouring = false
	if fill < 0.08 and _s < 9.0:
		return
	_pour = clampf(1.0 - maxf(0.0, absf(fill - target) - 0.015) / 0.14, 0.0, 1.0)
	_s = 0.0
	_word = "Right on the line" if _pour > 0.9 else ("Close" if _pour > 0.4 else ("Too generous" if fill > target else "A little shy"))
	_word_age = 0.0
	_pour = maxf(_pour, 0.001)

func _start_shake() -> void:
	_to("shake")
	_done_beats = {}
	_beat_n = -1
	_dir = 0
	_travel = 0.0
	_next_demo = 0.6
	Sfx.play("ice", -8.0)
	react("grin")

## The shaker changes direction: how close to the beat?
func _reverse(d: int) -> void:
	_dir = d
	_tilt_to = d * 0.38
	var at := _s - 1.2
	var b := int(round(at / BEAT))
	if b < 0 or b >= SHAKES or _done_beats.has(b):
		return
	var off := absf(at - b * BEAT)
	_done_beats[b] = 1.0 if off < 0.11 else (0.65 if off < 0.19 else 0.2)
	_word = "Lovely" if off < 0.11 else ("Good" if off < 0.19 else "Off beat")
	_word_age = 0.0

func _serve() -> void:
	var q := _memory * 0.45 + _pour * 0.3 + _shake * 0.25
	scores.append(q)
	_to("serve")
	_tilt = 0.0
	_tilt_to = 0.0
	Sfx.play("glass_clink", -6.0)
	if q > 0.8:
		react("flirt", "clapping")
		bubble("Perfect. Careful, I might keep you.", 2.8)
	elif q > 0.5:
		react("smile", "head-nod")
		bubble("Drinkable! From me, that's practically a love letter.", 2.8)
	else:
		react("laugh")
		bubble("We'll call it a house experiment. Don't move, I'm laughing.", 2.8)

func _end() -> void:
	var total := 0.0
	for q: float in scores:
		total += q / 3.0
	var line := "\"Shift's yours whenever you want it. So am I, for one drink.\"" if total > 0.8 else (
		"\"Not bad. You're allowed back behind my bar.\"" if total > 0.5 else "\"You're very pretty. Stay on the other side of the counter.\"")
	finish(total, line)

# ------------------------------------------------------------------- input
func _play_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	var left := mb != null and mb.button_index == MOUSE_BUTTON_LEFT
	var hold: bool = (e is InputEventKey and (e as InputEventKey).keycode == KEY_SPACE) or left
	if e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		_hover = _slot_at(m.position)
		if step == "shake" and absf(m.relative.x) > 1.0:
			var d := int(signf(m.relative.x))
			_travel = _travel + absf(m.relative.x) if d != _dir else 0.0
			if d != _dir and _travel > 24.0:
				_travel = 0.0
				_reverse(d)
		return
	match step:
		"card":
			if e.is_action_pressed("next") and _s > 0.8:
				_s = 99.0
		"pick":
			if left and mb.pressed:
				var i := _slot_at(mb.position)
				if i >= 0:
					pick(i)
			elif e is InputEventKey and e.pressed and not (e as InputEventKey).echo:
				var n: int = (e as InputEventKey).keycode - KEY_1
				if n >= 0 and n < 8:
					pick(n)
		"pour":
			if hold and _pour <= 0.0 and not (e is InputEventKey and (e as InputEventKey).echo):
				if e.is_pressed() and _s > 0.25:
					pouring = true
					Sfx.play("pour", -6.0)
				elif not e.is_pressed() and pouring:
					_release()
		"shake":
			if e is InputEventKey and e.pressed and not (e as InputEventKey).echo:
				if e.is_action_pressed("left") or e.is_action_pressed("ui_left"):
					if _dir >= 0:
						_reverse(-1)
				elif e.is_action_pressed("right") or e.is_action_pressed("ui_right"):
					if _dir <= 0:
						_reverse(1)

# ----------------------------------------------------------------- drawing
func _slot(i: int) -> Rect2:
	var s := art.size
	var w := minf(166.0, (s.x - 120.0) / 8.0)
	var x := s.x * 0.5 - w * 4.0 + i * w
	return Rect2(x + 6.0, s.y - 232.0, w - 12.0, 196.0)

func _slot_at(p: Vector2) -> int:
	for i in 8:
		if _slot(i).has_point(p):
			return i
	return -1

func _paint(c: Control) -> void:
	var s := c.size
	shade(c, s.y * 0.60, s.y, 0.85)
	if phase != "play":
		return
	text(c, "Order %d of 3" % mini(3, order + 1), Vector2(s.x * 0.5, 46), 27, Kit.GOLD, "serif_i", 500)
	for i in 3:
		var at := Vector2(s.x * 0.5 + (i - 1) * 30.0, 82)
		c.draw_circle(at, 7.0, Kit.GOLD if i < scores.size() else Color(1, 1, 1, 0.18), true, -1.0, true)
	if step == "card":
		_card_paint(c, s)
	elif step == "pick":
		_slip(c, s)
	if step in ["pick", "card"]:
		var a := 1.0 if step == "pick" else 0.35
		for i in 8:
			_shelf(c, i, a)
		if step == "pick":
			text(c, "In her order, please", Vector2(s.x * 0.5, s.y - 262.0), 26, Kit.CREAM, "serif_i", 500)
	var at := Vector2(s.x - 280.0, s.y - 300.0 if step == "pick" else s.y - 210.0)
	if step == "pick":
		_glass(c, Vector2(s.x - 190.0, s.y - 290.0), 0.62, 0.0, false)
	elif step == "pour":
		at = Vector2(s.x * 0.76, s.y - 120.0)
		_glass(c, at, 1.25, fill, true)
		if pouring:
			var col := _mix()
			var top := at.y - 470.0
			var surface := at.y - 1.25 * (78.0 + 300.0 * fill)
			c.draw_line(Vector2(at.x + 12, top), Vector2(at.x + 4, surface), Color(col, 0.9), 9.0, true)
			c.draw_line(Vector2(at.x + 9, top), Vector2(at.x + 1, surface), Color(1, 1, 1, 0.35), 2.0, true)
		text(c, "Hold to pour to the gold line", Vector2(at.x, s.y - 62.0), 27, Kit.CREAM, "serif_i", 500)
	elif step == "shake":
		_shaker(c, Vector2(s.x * 0.5, s.y - 250.0))
	elif step == "serve":
		at = Vector2(s.x * 0.76, s.y - 140.0)
		glow(c, at + Vector2(0, -260), 340.0, Color(1.0, 0.7, 0.4, 0.22))
		_glass(c, at, 1.25, target, false, true)
		text(c, DRINKS[orders[order][0]][0], Vector2(at.x, s.y - 78.0), 40, Kit.GOLD, "title")
		var v := scores[-1] as float
		for i in 3:
			var h: PackedVector2Array = Kit.Icon.heart(Vector2(at.x + (i - 1) * 52.0, s.y - 32.0), 20.0)
			c.draw_colored_polygon(h, Kit.HEART if v * 3.0 > i + 0.4 else Color(1, 1, 1, 0.16))
	if _word_age < 0.7 and step in ["pour", "shake"]:
		var where := Vector2(s.x * 0.76, s.y - 640.0) if step == "pour" else Vector2(s.x * 0.5, s.y - 520.0)
		text(c, _word, where - Vector2(0, minf(_word_age, 0.2) * 50.0), 42, Color(Kit.GOLD, clampf((0.7 - _word_age) * 4.0, 0.0, 1.0)), "title")

func _card_paint(c: Control, s: Vector2) -> void:
	var a := clampf(_s * 4.0, 0.0, 1.0)
	var d: Array = DRINKS[orders[order][0]]
	var h := 190.0 + recipe.size() * 62.0
	var r := Rect2(70.0, 150.0 + (1.0 - a) * 30.0, 520.0, h)
	plate(c, r, Color(0.10, 0.055, 0.11, 0.93 * a), 26, Color(0.95, 0.77, 0.47, 0.5 * a))
	text(c, d[0], Vector2(r.get_center().x, r.position.y + 52.0), 40, Color(Kit.GOLD, a), "title")
	text(c, GUESTS[orders[order][1]], Vector2(r.get_center().x, r.position.y + 104.0), 20, Color(Kit.DIM, a), "serif_i", 500)
	for i in recipe.size():
		var y := r.position.y + 168.0 + i * 62.0
		var it: Array = INGR[recipe[i]]
		text(c, str(i + 1), Vector2(r.position.x + 58.0, y), 30, Color(Kit.GOLD, a), "serif", 500)
		_icon(c, recipe[i], Vector2(r.position.x + 140.0, y), 0.36, a)
		c.draw_string(Kit.font("body"), Vector2(r.position.x + 200.0, y + 10.0), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(Kit.CREAM, a))
	var left := clampf(1.0 - _s / _show_time(), 0.0, 1.0)
	c.draw_line(r.position + Vector2(40, h - 24.0), r.position + Vector2(40 + 440.0 * left, h - 24.0), Color(Kit.CORAL, a), 4.0, true)

## The order slip while picking: only the empty places.
func _slip(c: Control, _sz: Vector2) -> void:
	var r := Rect2(70.0, 150.0, 420.0, 190.0)
	plate(c, r, Color(0.10, 0.055, 0.11, 0.88), 26)
	text(c, DRINKS[orders[order][0]][0], Vector2(r.get_center().x, r.position.y + 48.0), 34, Kit.GOLD, "title")
	for i in recipe.size():
		var at := Vector2(r.get_center().x + (i - (recipe.size() - 1) * 0.5) * 72.0, r.position.y + 128.0)
		var next := i == picked.size()
		var col := Kit.CORAL if next and _bad > 0.0 else (Kit.GOLD if next else Color(1, 1, 1, 0.2))
		if next:
			at.x += sin(_bad * 30.0) * _bad * 6.0
		c.draw_circle(at, 30.0, col, false, 2.5, true)
		if i < picked.size():
			_icon(c, picked[i], at, 0.34, 1.0)
		elif next and slot_wrong >= 2:        # a whisper of help
			_icon(c, recipe[i], at, 0.34, 0.3)
		else:
			text(c, str(i + 1), at, 24, Kit.DIM, "serif", 500)

func _shelf(c: Control, i: int, a: float) -> void:
	var r := _slot(i)
	r.position.y -= _bump[i] * 14.0 + (6.0 if _hover == i else 0.0)
	var on := _hover == i and step == "pick"
	plate(c, r, Color(0.26 if on else 0.13, 0.08, 0.16, 0.90 * a), 18, Color(0.95, 0.77, 0.47, (0.8 if on else 0.2) * a))
	glow(c, r.get_center() + Vector2(0, -20), 80.0, Color(INGR[i][2], (0.20 + _bump[i] * 0.4) * a))
	_icon(c, i, r.get_center() + Vector2(0, -20), 1.0, a)
	text(c, INGR[i][1], Vector2(r.get_center().x, r.end.y - 30.0), 21, Color(Kit.CREAM, a))
	text(c, str(i + 1), r.position + Vector2(18, 20), 17, Color(Kit.DIM, a * 0.8))

func _ellipse(c: Control, at: Vector2, rx: float, ry: float, col: Color, turn := 0.0) -> void:
	var p := PackedVector2Array()
	for k in 28:
		var a := TAU * k / 28.0
		p.append(at + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn))
	c.draw_colored_polygon(p, col)

func _bottle(c: Control, at: Vector2, k: float, body: Color, label: Color, a: float) -> void:
	var pts := PackedVector2Array()
	for q in [[-9, -62], [9, -62], [9, -34], [26, -16], [26, 52], [20, 58], [-20, 58], [-26, 52], [-26, -16], [-9, -34]]:
		pts.append(at + Vector2(q[0], q[1]) * k)
	c.draw_colored_polygon(pts, Color(body, 0.92 * a))
	c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.45 * a), 1.5, true)
	c.draw_rect(Rect2(at + Vector2(-11, -72) * k, Vector2(22, 11) * k), Color(Kit.GOLD, a))
	c.draw_rect(Rect2(at + Vector2(-26, 2) * k, Vector2(52, 30) * k), Color(label, a))
	_ellipse(c, at + Vector2(0, 17) * k, 8 * k, 8 * k, Color(body.darkened(0.25), a))
	c.draw_line(at + Vector2(-18, -10) * k, at + Vector2(-18, 48) * k, Color(1, 1, 1, 0.35 * a), 4.0 * k, true)

func _icon(c: Control, i: int, at: Vector2, k: float, a: float) -> void:
	match INGR[i][0]:
		"rum":
			_bottle(c, at, k, Color(0.80, 0.72, 0.56), Kit.CREAM, a)
		"curacao":
			_bottle(c, at, k, Color(0.10, 0.50, 0.85), Color(0.95, 0.77, 0.47), a)
		"hibiscus":
			_bottle(c, at, k, Color(0.66, 0.08, 0.26), Color(1.0, 0.78, 0.82), a)
		"lime":
			_ellipse(c, at, 46 * k, 46 * k, Color(0.28, 0.55, 0.14, a))
			_ellipse(c, at, 38 * k, 38 * k, Color(0.88, 0.95, 0.66, a))
			for w in 8:
				var d := TAU * w / 8.0
				c.draw_colored_polygon(PackedVector2Array([at + Vector2.from_angle(d + 0.4) * 5 * k, at + Vector2.from_angle(d + 0.12) * 33 * k, at + Vector2.from_angle(d + 0.68) * 33 * k]), Color(0.60, 0.82, 0.24, a))
		"mango":
			_ellipse(c, at, 36 * k, 50 * k, Color(0.96, 0.46, 0.16, a), 0.5)
			_ellipse(c, at + Vector2(5, 7) * k, 28 * k, 39 * k, Color(1.0, 0.72, 0.18, a), 0.5)
			_ellipse(c, at + Vector2(28, -46) * k, 8 * k, 18 * k, Color(0.30, 0.62, 0.30, a), 1.0)
		"passion":
			_ellipse(c, at, 46 * k, 46 * k, Color(0.40, 0.12, 0.34, a))
			_ellipse(c, at, 38 * k, 38 * k, Color(0.96, 0.82, 0.70, a))
			_ellipse(c, at, 31 * k, 31 * k, Color(0.98, 0.62, 0.10, a))
			for w in 9:
				_ellipse(c, at + Vector2.from_angle(w * 2.4) * (6 + w * 2.3) * k, 4.5 * k, 3.5 * k, Color(0.22, 0.10, 0.10, a), w)
		"coconut":
			_ellipse(c, at, 48 * k, 46 * k, Color(0.40, 0.24, 0.14, a))
			_ellipse(c, at, 39 * k, 37 * k, Color(0.97, 0.95, 0.90, a))
			_ellipse(c, at, 24 * k, 23 * k, Color(0.82, 0.86, 0.88, a))
		"mint":
			c.draw_line(at + Vector2(0, 54) * k, at + Vector2(0, -20) * k, Color(0.20, 0.46, 0.24, a), 4.0 * k, true)
			for q in [[0, -34, 0.0], [-24, -8, -1.0], [24, -8, 1.0], [-22, 26, -1.25], [22, 26, 1.25]]:
				var p := at + Vector2(q[0], q[1]) * k
				_ellipse(c, p, 14 * k, 26 * k, Color(0.24, 0.70, 0.42, a), q[2])
				c.draw_line(p + Vector2(0, -20).rotated(q[2]) * k, p + Vector2(0, 20).rotated(q[2]) * k, Color(0.75, 0.95, 0.75, 0.6 * a), 1.5, true)

func _mix() -> Color:
	var col := Color(0, 0, 0)
	for i in recipe:
		col += (INGR[i][2] as Color) / recipe.size()
	col.a = 1.0
	return col

## Half width of the bowl at height h (0 bottom, 1 rim).
func _wide(h: float) -> float:
	var x := [0.0, 0.12, 0.30, 0.52, 0.75, 1.0]
	var w := [34.0, 66.0, 74.0, 56.0, 68.0, 96.0]
	for i in 5:
		if h <= x[i + 1]:
			var f: float = (h - x[i]) / (x[i + 1] - x[i])
			return lerpf(w[i], w[i + 1], smoothstep(0.0, 1.0, f) * 0.6 + f * 0.4)
	return 96.0

func _band(at: Vector2, k: float, h0: float, h1: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var n := 14
	for j in n + 1:
		var h := lerpf(h0, h1, float(j) / n)
		p.append(at + Vector2(-_wide(h), -(78.0 + 300.0 * h)) * k)
	for j in n + 1:
		var h := lerpf(h1, h0, float(j) / n)
		p.append(at + Vector2(_wide(h), -(78.0 + 300.0 * h)) * k)
	return p

## The glass stands on `at`; layers follow the order of the recipe.
func _glass(c: Control, at: Vector2, k: float, level_: float, line: bool, garnish := false) -> void:
	_ellipse(c, at, 72 * k, 13 * k, Color(1, 1, 1, 0.20))
	c.draw_line(at + Vector2(0, -6) * k, at + Vector2(0, -78) * k, Color(1, 1, 1, 0.45), 9.0 * k, true)
	c.draw_colored_polygon(_band(at, k, 0.0, 1.0), Color(0.85, 0.92, 1.0, 0.09))
	var n := recipe.size()
	if level_ > 0.01:
		for i in n:
			var h0 := level_ * i / n
			var h1 := level_ * (i + 1) / n
			var col: Color = INGR[recipe[i]][2]
			if i > 0:
				var below: Color = INGR[recipe[i - 1]][2]
				c.draw_colored_polygon(_band(at, k, h0, h0 + (h1 - h0) * 0.35), Color(below.lerp(col, 0.5), 0.92))
				h0 += (h1 - h0) * 0.35
			c.draw_colored_polygon(_band(at, k, h0, h1 + 0.002), Color(col, 0.92))
		var top := at.y - (78.0 + 300.0 * level_) * k
		_ellipse(c, Vector2(at.x, top), _wide(level_) * k, 8 * k, Color((INGR[recipe[n - 1]][2] as Color).lightened(0.3), 0.95))
		for j in 4:                                    # ice
			var p := at + Vector2([-24, 18, -6, 30][j], -(96.0 + 300.0 * level_ * [0.55, 0.72, 0.86, 0.34][j])) * k
			var q := PackedVector2Array()
			for v in [Vector2(-16, -14), Vector2(15, -16), Vector2(17, 14), Vector2(-14, 17)]:
				q.append(p + v.rotated(j * 0.7) * k)
			c.draw_colored_polygon(q, Color(1, 1, 1, 0.22))
			c.draw_polyline(q + PackedVector2Array([q[0]]), Color(1, 1, 1, 0.35), 1.5, true)
	var out := _band(at, k, 0.0, 1.0)
	c.draw_polyline(out + PackedVector2Array([out[0]]), Color(1, 1, 1, 0.55), 2.5, true)
	_ellipse(c, at + Vector2(0, -378) * k, 96 * k, 11 * k, Color(1, 1, 1, 0.10))
	var shine := PackedVector2Array()
	for j in 12:
		var h := 0.15 + j * 0.068
		shine.append(at + Vector2(-_wide(h) + 14.0, -(78.0 + 300.0 * h)) * k)
	c.draw_polyline(shine, Color(1, 1, 1, 0.30), 6.0 * k, true)
	if line:
		var y := at.y - (78.0 + 300.0 * target) * k
		var w := _wide(target) * k
		var x := at.x - w - 30.0
		while x < at.x + w + 30.0:
			c.draw_line(Vector2(x, y), Vector2(x + 10, y), Kit.GOLD, 2.5, true)
			x += 17.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(at.x + w + 36, y), Vector2(at.x + w + 52, y - 9), Vector2(at.x + w + 52, y + 9)]), Kit.GOLD)
	if garnish:
		var rim := at + Vector2(78, -384) * k
		c.draw_line(at + Vector2(10, -200) * k, at + Vector2(-46, -470) * k, Kit.CORAL, 8.0 * k, true)
		_icon(c, 3, rim, 0.8 * k, 1.0)
		_icon(c, 7, at + Vector2(30, -408) * k, 0.55 * k, 1.0)

func _shaker(c: Control, at: Vector2) -> void:
	var beat := (_s - 1.2) / BEAT
	var frac := fposmod(beat, 1.0)
	var near := pow(absf(frac - 0.5) * 2.0, 3.0)        # 1 on the beat
	glow(c, at, 320.0, Color(Kit.CORAL, 0.12 + near * 0.18))
	c.draw_circle(at, 190.0, Color(Kit.GOLD, 0.45 + near * 0.5), false, 4.0 + near * 3.0, true)
	if beat > -1.0 and beat < SHAKES - 1:
		var k := 1.0 - frac
		c.draw_circle(at, 190.0 + k * 170.0, Color(Kit.HEART, (1.0 - k) * 0.85), false, 3.0, true)
	c.draw_set_transform(at + Vector2(_tilt * 130.0, 0), _tilt, Vector2.ONE)
	var steel := [[-70, -60, 70, -60, 52, 140, -52, 140, Color(0.62, 0.64, 0.70)], [-76, -96, 76, -96, 70, -60, -70, -60, Color(0.80, 0.82, 0.88)],
		[-34, -138, 34, -138, 50, -96, -50, -96, Color(0.70, 0.72, 0.78)], [-22, -160, 22, -160, 22, -138, -22, -138, Color(0.95, 0.77, 0.47)]]
	for q in steel:
		c.draw_colored_polygon(PackedVector2Array([Vector2(q[0], q[1]), Vector2(q[2], q[3]), Vector2(q[4], q[5]), Vector2(q[6], q[7])]), q[8])
	c.draw_line(Vector2(-42, -52), Vector2(-32, 128), Color(1, 1, 1, 0.65), 12.0, true)
	c.draw_line(Vector2(38, -52), Vector2(30, 128), Color(0.2, 0.15, 0.25, 0.35), 18.0, true)
	c.draw_line(Vector2(-70, -60), Vector2(70, -60), Color(0.3, 0.25, 0.3, 0.6), 3.0, true)
	c.draw_set_transform(Vector2.ZERO)
	text(c, "Shake on the ring", at + Vector2(0, 222), 28, Kit.CREAM, "serif_i", 500)
	for i in SHAKES:
		var p := at + Vector2((i - (SHAKES - 1) * 0.5) * 30.0, -225.0)
		var v: float = _done_beats.get(i, -1.0)
		c.draw_circle(p, 8.0, Color(1, 1, 1, 0.18) if v < 0.0 else (Kit.HEART if v > 0.9 else (Kit.GOLD if v > 0.5 else Color(0.6, 0.5, 0.65))), true, -1.0, true)

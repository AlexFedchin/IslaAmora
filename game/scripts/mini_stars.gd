extends "res://scripts/minigame.gd"
## Island constellations: a figure shows for a moment, then you join its stars from memory.

const SKIES := [    # name, myth, stars (in a square of -1..1), lines
	["The Octopus Who Waited", "She waited so long for the tide that she learned eight ways to say \"stay\".",
		[[0.0, -0.75], [-0.35, -0.30], [0.35, -0.30], [0.0, -0.05], [-0.80, 0.30], [-0.30, 0.72], [0.32, 0.55], [0.82, 0.22]],
		[[0, 1], [0, 2], [1, 3], [2, 3], [3, 4], [3, 5], [3, 6], [3, 7]]],
	["The Lighthouse", "Its keeper never slept, in case somebody was rowing home to apologise.",
		[[-0.45, 0.80], [0.45, 0.80], [-0.22, -0.30], [0.22, -0.30], [0.0, -0.68], [-0.80, -0.85], [0.80, -0.55]],
		[[0, 1], [0, 2], [1, 3], [2, 3], [2, 4], [3, 4], [4, 5], [4, 6]]],
	["The Two Swimmers", "They swam out to argue and came back holding hands.",
		[[-0.85, -0.20], [-0.55, -0.55], [-0.30, 0.05], [-0.62, 0.55], [0.0, -0.08], [0.32, 0.08], [0.58, -0.45], [0.82, 0.45]],
		[[0, 1], [0, 2], [2, 3], [2, 4], [4, 5], [5, 6], [5, 7]]],
	["The Mermaid's Comb", "She left it on a rock. Whoever returns it is owed one honest answer.",
		[[-0.80, -0.35], [-0.30, -0.62], [0.35, -0.62], [0.82, -0.30], [-0.55, 0.45], [0.0, 0.62], [0.55, 0.45]],
		[[0, 1], [1, 2], [2, 3], [0, 4], [1, 5], [3, 6]]],
	["The Sleeping Cat", "Limón's great-grandmother. She has not moved since the first summer.",
		[[-0.78, -0.42], [-0.55, -0.02], [-0.30, -0.45], [-0.10, 0.20], [0.45, -0.10], [0.80, 0.35], [0.30, 0.58], [-0.55, 0.50]],
		[[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 7], [7, 1]]],
]
const LIMIT := 26.0

var figs: Array = []             # indices into SKIES
var fig := 0
var step := ""                   # show, draw, reveal
var st := 0.0
var done_lines: Array = []       # [a, b, age]
var from_star := -1
var mistakes := 0
var scores: Array = []
var scope := Vector2.ZERO
var mouse := Vector2.ZERO
var _decoys: Array = []          # stars that belong to nothing
var _field: Array = []           # [uv, radius, phase, speed]
var _haze: Array = []
var _flashes: Array = []         # [from, to, age]
var _shoot_t := 3.0
var _shoot := Vector3(0, 0, 9)
var _clock := 0.0
var _demo_i := 0
var _demo_t := 0.0
var _dragged := false

func _title() -> String:
	return "Island Stars"

func _how() -> String:
	return "Every summer they make up new ones. These three stuck."

func _keys() -> String:
	return "Remember the figure, then click or drag from star to star"

func _setup() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var all := [0, 1, 2, 3, 4]
	for i in 3:
		figs.append(all.pop_at(r.randi() % all.size()))
	for i in 520:
		var uv := Vector2(r.randf(), pow(r.randf(), 1.25))
		_field.append([uv, pow(r.randf(), 4.0) * 2.4 + 0.5, r.randf() * TAU, r.randf_range(0.5, 2.4)])
	for i in 110:          # the milky way, a slanting river
		var x := r.randf()
		var uv := Vector2(x, 0.72 - x * 0.55 + r.randfn(0.0, 0.07))
		_haze.append([uv, r.randf_range(60, 190), r.randf_range(0.015, 0.05), r.randf() < 0.35])
		for k in 4:
			_field.append([uv + Vector2(r.randfn(0.0, 0.03), r.randfn(0.0, 0.035)), r.randf_range(0.4, 1.1), r.randf() * TAU, r.randf_range(0.5, 2.0)])
	react("dreamy")
	# tip the head back: sea along the bottom, nobody cut in half behind the sky
	var eye := Game.player.cam.global_position
	var away := -Game.player.cam.global_basis.z
	if woman:
		away = woman.global_position - Game.player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	make_cam(eye + Vector3(0, 0.4, 0), eye + Vector3(0, 0.4, 0) + away + Vector3(0, 0.34, 0), 62.0)
	if woman:
		woman.visible = false

func _begin() -> void:
	scope = size * 0.5
	mouse = scope
	_next_figure()

func _next_figure() -> void:
	done_lines = []
	from_star = -1
	mistakes = 0
	step = "show"
	st = 0.0
	_demo_i = 0
	_demo_t = 0.5
	_decoys = []
	var tries := 0
	while _decoys.size() < level + 1 and tries < 200:
		tries += 1
		var p := Vector2(randf_range(-1.05, 1.05), randf_range(-0.9, 0.9))
		var clear := true
		for q in SKIES[figs[fig]][2]:
			if p.distance_to(Vector2(q[0], q[1])) < 0.32:
				clear = false
		if clear:
			_decoys.append(p)
	Sfx.play("page", -8.0)

func _at(p: Vector2) -> Vector2:
	var k := minf(size.y * 0.32, size.x * 0.24)
	return Vector2(size.x * 0.5, size.y * 0.49) + p * k

func _star(i: int) -> Vector2:
	var pts: Array = SKIES[figs[fig]][2]
	if i < pts.size():
		return _at(Vector2(pts[i][0], pts[i][1]))
	return _at(_decoys[i - pts.size()])

func _hit(p: Vector2) -> int:
	var best := -1
	var near := 46.0
	for i in (SKIES[figs[fig]][2] as Array).size() + _decoys.size():
		var d := p.distance_to(_star(i))
		if d < near:
			near = d
			best = i
	return best

func _has_line(a: int, b: int) -> bool:
	return done_lines.any(func(l: Array) -> bool: return (l[0] == a and l[1] == b) or (l[0] == b and l[1] == a))

func link(a: int, b: int) -> bool:
	var lines: Array = SKIES[figs[fig]][3]
	for l in lines:
		if (l[0] == a and l[1] == b) or (l[0] == b and l[1] == a):
			if not _has_line(a, b):
				done_lines.append([a, b, 0.0])
				Sfx.play("sparkle", -13.0, 0.9 + done_lines.size() * 0.06)
				if done_lines.size() == lines.size():
					_reveal()
			return true
	mistakes += 1
	_flashes.append([_star(a), _star(b), 0.0])
	Sfx.play("fail", -20.0)
	return false

func _click(p: Vector2, released := false) -> void:
	if step != "draw":
		return
	var i := _hit(p)
	if released:
		if _dragged and i >= 0 and from_star >= 0 and i != from_star:
			from_star = i if link(from_star, i) else -1
		_dragged = false
		return
	_dragged = true
	if i < 0:
		from_star = -1
	elif from_star < 0 or from_star == i:
		from_star = i
		Sfx.play("ui_hover", -10.0)
	else:
		from_star = i if link(from_star, i) else i

func _reveal() -> void:
	var lines: Array = SKIES[figs[fig]][3]
	var part := float(done_lines.size()) / lines.size()
	var slow := maxf(0.0, st - lines.size() * 2.0)
	scores.append(clampf(1.0 - mistakes * 0.11 - slow * 0.025, 0.25, 1.0) * part)
	step = "reveal"
	st = 0.0
	from_star = -1
	Sfx.play("chime_wind", -6.0)
	react(["soft", "smile", "flirt"][fig], "head-nod")
	if woman:
		var good := mistakes == 0 and part >= 1.0
		bubble(["Good eyes. Keep going.", "Oh. You were actually listening.", "...Stay a little. There is a lot of sky left."][fig] if good else
			["Close. The octopus forgives you.", "Creative. Scientifically wrong, but creative.", "I will draw it for you. Come closer."][fig], 3.4, Vector2(0.80, 0.24))

func _tick(dt: float) -> void:
	st += dt
	for l in done_lines:
		l[2] += dt
	for f in _flashes:
		f[2] += dt
	_flashes = _flashes.filter(func(f: Array) -> bool: return f[2] < 0.6)
	var drift := Vector2(sin(t * 0.53) * 46.0 + sin(t * 1.31) * 14.0, cos(t * 0.41) * 34.0)
	scope = scope.lerp(mouse + drift * 0.6, 1.0 - exp(-dt * 2.4))
	match step:
		"show":
			if st > 4.0 - level * 0.5:
				step = "draw"
				st = 0.0
		"draw":
			if demo:
				_play_itself(dt)
			if step == "draw" and st > LIMIT:
				_reveal()
		"reveal":
			if st > 4.6:
				fig += 1
				if fig >= 3:
					_end()
				else:
					_next_figure()

func _play_itself(dt: float) -> void:
	var lines: Array = SKIES[figs[fig]][3]
	_demo_t -= dt
	var want: Array = lines[mini(_demo_i, lines.size() - 1)]
	mouse = _star(want[1])
	if _demo_t > 0.0:
		return
	_demo_t = 0.75
	if fig == 0 and _demo_i == 2 and mistakes == 0:      # one slip, to look human
		link(want[0], (SKIES[figs[fig]][2] as Array).size())
		return
	link(want[0], want[1])
	from_star = want[1]
	_demo_i += 1

func _end() -> void:
	var total := 0.0
	for q: float in scores:
		total += q / 3.0
	var line := "\"You found all of them. I have known people for years who could not find the cat.\"" if total > 0.8 else (
		"\"Some creative astronomy. I liked it more than I will admit.\"" if total > 0.5 else "\"That was a squid. It was never meant to be a squid.\"")
	if who == "":
		line = "The sky keeps its stories. You kept most of them." if total > 0.6 else "Tonight the stars kept their secrets."
	react("flirt" if total > 0.6 else "smirk")
	finish(total, line)

func _play_input(e: InputEvent) -> void:
	if demo:
		return
	if e is InputEventMouseMotion:
		mouse = (e as InputEventMouseMotion).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := e as InputEventMouseButton
		_click(b.position, not b.pressed)

# ----------------------------------------------------------------- drawing
func _process(dt: float) -> void:
	_clock += dt
	_shoot.z += dt
	_shoot_t -= dt
	if _shoot_t <= 0.0:
		_shoot_t = randf_range(4.0, 9.0)
		_shoot = Vector3(randf_range(0.1, 0.8), randf_range(0.05, 0.3), 0.0)
	super(dt)

func _paint(c: Control) -> void:
	var s := c.size
	# night above, the island still there along the bottom
	var a := clampf(_clock * 1.6, 0.0, 1.0)
	var y1 := s.y * 0.72
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, y1), Vector2(0, y1)]),
		PackedColorArray([Color(0.008, 0.014, 0.06, 0.99 * a), Color(0.008, 0.014, 0.06, 0.99 * a), Color(0.05, 0.055, 0.17, 0.95 * a), Color(0.05, 0.055, 0.17, 0.95 * a)]))
	c.draw_polygon(PackedVector2Array([Vector2(0, y1), Vector2(s.x, y1), Vector2(s.x, s.y), Vector2(0, s.y)]),
		PackedColorArray([Color(0.05, 0.055, 0.17, 0.95 * a), Color(0.05, 0.055, 0.17, 0.95 * a), Color(0.10, 0.04, 0.12, 0.45 * a), Color(0.10, 0.04, 0.12, 0.45 * a)]))
	for h in _haze:
		glow(c, (h[0] as Vector2) * s, h[1], Color(Color(0.66, 0.48, 0.86) if h[3] else Color(0.50, 0.66, 0.95), float(h[2]) * a))
	for q in _field:
		var p: Vector2 = (q[0] as Vector2) * s
		var tw := 0.55 + 0.45 * sin(_clock * q[3] + q[2])
		var inside := p.distance_to(scope) < 190.0
		var al := a * tw * (1.0 - smoothstep(s.y * 0.78, s.y, p.y)) * (1.0 if inside else 0.72)
		c.draw_circle(p, float(q[1]) * (1.35 if inside else 1.0), Color(0.90, 0.92, 1.0, al), true, -1.0, true)
	if _shoot.z < 0.7:
		var head := Vector2(_shoot.x, _shoot.y) * s + Vector2(520, 210) * _shoot.z
		var fade := sin(_shoot.z / 0.7 * PI)
		c.draw_polyline_colors(PackedVector2Array([head - Vector2(150, 60), head]), PackedColorArray([Color(1, 1, 1, 0), Color(1, 0.95, 0.85, fade)]), 2.0, true)
	if phase != "play":
		return
	# the telescope
	glow(c, scope, 230.0, Color(0.45, 0.55, 0.95, 0.10))
	c.draw_circle(scope, 190.0, Color(Kit.GOLD, 0.55), false, 2.0, true)
	c.draw_circle(scope, 198.0, Color(Kit.GOLD, 0.22), false, 1.0, true)
	for i in 36:
		var d := Vector2.from_angle(TAU * i / 36.0 + _clock * 0.04)
		c.draw_line(scope + d * 190.0, scope + d * (180.0 if i % 9 == 0 else 185.0), Color(Kit.GOLD, 0.45), 1.5, true)
	var sky: Array = SKIES[figs[fig]]
	var n: int = (sky[2] as Array).size()
	if step == "show":
		var al := clampf(st * 2.0, 0.0, 1.0) * clampf((4.0 - level * 0.5 - st) * 2.5, 0.0, 1.0)
		for l in sky[3]:
			c.draw_line(_star(l[0]), _star(l[1]), Color(0.66, 0.80, 1.0, 0.55 * al), 2.5, true)
	var shine := clampf(st * 1.2, 0.0, 1.0) if step == "reveal" else 0.0
	for l in done_lines:
		var p := _star(l[0])
		var q := p.lerp(_star(l[1]), clampf(float(l[2]) * 4.0, 0.0, 1.0))
		c.draw_line(p, q, Color(Kit.GOLD, 0.16 + shine * 0.14), 12.0 + shine * 8.0, true)
		c.draw_line(p, q, Kit.GOLD.lerp(Kit.CREAM, shine), 2.5 + shine, true)
	if from_star >= 0 and step == "draw":
		c.draw_line(_star(from_star), mouse, Color(Kit.CREAM, 0.45), 2.0, true)
	for f in _flashes:
		c.draw_line(f[0], f[1], Color(Kit.CORAL, 1.0 - float(f[2]) / 0.6), 4.0, true)
	for i in n + _decoys.size():
		var p := _star(i)
		var tw := 0.8 + 0.2 * sin(_clock * 2.3 + i * 1.9)
		var on := i == from_star or (step == "draw" and p.distance_to(mouse) < 46.0)
		var bright := 1.0 if i < n or step != "reveal" else 1.0 - shine * 0.75
		glow(c, p, (34.0 + (18.0 if on else 0.0) + (shine * 22.0 if i < n else 0.0)) * tw, Color(1.0, 0.90, 0.70, 0.55 * bright))
		var r := (13.0 + (4.0 if on else 0.0)) * tw
		var pts := PackedVector2Array()
		for k in 8:
			pts.append(p + Vector2.from_angle(TAU * k / 8.0 - PI / 2) * r * (1.0 if k % 2 == 0 else 0.26))
		c.draw_colored_polygon(pts, Color(1.0, 0.96, 0.85, bright))
		c.draw_circle(p, 4.0, Color(1, 1, 1, bright), true, -1.0, true)
		if on:
			c.draw_circle(p, 26.0, Color(Kit.GOLD, 0.8), false, 1.5, true)
	# words
	for i in 3:
		c.draw_circle(Vector2(s.x * 0.5 + (i - 1) * 30.0, 50), 7.0, Kit.GOLD if i < scores.size() else Color(1, 1, 1, 0.20), true, -1.0, true)
	if step == "show":
		text(c, "Remember it", Vector2(s.x * 0.5, 112), 44, Kit.CREAM, "title")
	elif step == "draw":
		text(c, "Now draw it", Vector2(s.x * 0.5, 112), 44, Kit.CREAM, "title")
		text(c, "%d of %d lines" % [done_lines.size(), (sky[3] as Array).size()], Vector2(s.x * 0.5, 160), 24, Kit.DIM, "serif_i", 500)
		var left := clampf(1.0 - st / LIMIT, 0.0, 1.0)
		c.draw_line(Vector2(s.x * 0.5 - 150.0 * left, 186), Vector2(s.x * 0.5 + 150.0 * left, 186), Color(Kit.GOLD, 0.6), 3.0, true)
	else:
		var al := clampf(st * 1.6, 0.0, 1.0) * clampf((4.6 - st) * 2.5, 0.0, 1.0)
		text(c, sky[0], Vector2(s.x * 0.5, s.y - 170.0), 58, Color(Kit.GOLD, al), "title")
		text(c, sky[1], Vector2(s.x * 0.5, s.y - 105.0), 29, Color(Kit.CREAM, al), "serif_i", 500)

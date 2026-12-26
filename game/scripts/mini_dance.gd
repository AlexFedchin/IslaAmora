extends "res://scripts/minigame.gd"
## Salsa with Marisol: arrows or WASD in time to the music. She dances in the middle,
## the notes come up to four small rings below her feet.

const BEATS := {"dance_1": [145.0, 5.377], "dance_2": [120.0, 8.502], "dance_3": [115.0, 5.737]}   # bpm, first beat (dev/music/beats.json)
const CLIPS := ["dance-reach-hip", "dance-simple", "dance-body-roll", "dance-arm-pump", "dance-charleston"]
const ARROWS := [["ui_left", "left"], ["ui_down", "back"], ["ui_up", "forward"], ["ui_right", "right"]]
const LANE := [Color(1.0, 0.46, 0.42), Color(0.95, 0.77, 0.47), Color(0.42, 0.82, 0.86), Color(1.0, 0.52, 0.68)]
const DIRS := [Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 0)]
const TRAVEL := 1.9              # seconds a note is on its way
const PERFECT := 0.065
const GOOD := 0.15
const LENGTH := 46.0

var track := "dance_2"
var notes: Array = []            # {at, lane, state: 0 coming, 1 hit, -1 missed, gone: age}
var clock := 0.0                 # where the music is
var end_at := 60.0
var combo := 0
var best := 0
var heat := 0.2
var points := 0.0
var _clip := 0
var _clean := 0                  # beats without a miss
var _beat := -1
var _word := ""
var _word_col := Color.WHITE
var _word_age := 9.0
var _flash := [0.0, 0.0, 0.0, 0.0]
var _sparks: Array = []          # {p, v, age, col}

func _title() -> String:
	return "Salsa"

func _how() -> String:
	return "Follow her hips, not your feet. Stay on the beat."

func _keys() -> String:
	return "Press the arrow (or W A S D) as each note reaches its ring"

func _setup() -> void:
	track = "dance_%d" % level
	Sfx.music("")
	Sfx.hold = track
	Sfx.music(track)
	if woman:
		woman.stand(CLIPS[0])
		react("smile")
		frame_woman(3.45, 1.40, 0.66, 41.0)

func _begin() -> void:
	clock = Sfx.music_time()
	var spb: float = 60.0 / BEATS[track][0]
	var first: float = BEATS[track][1]
	var k := maxi(0, ceili((clock + TRAVEL + 0.6 - first) / spb))
	var from := first + k * spb
	end_at = from + LENGTH
	var r := RandomNumberGenerator.new()
	r.seed = 20 + level
	# salsa counts "one two three, (four)": the fourth beat rests
	var phrases := [[0, 0, 3], [0, 3, 0], [1, 2, 1], [2, 2, 1], [0, 1, 3], [3, 2, 0], [0, 3, 2], [1, 1, 2]]
	var i := 0
	var bar := 0
	while first + (k + i) * spb < end_at:
		var ph: Array = phrases[r.randi() % phrases.size()]
		var warm := bar >= 2
		for n in 3:
			var at := first + (k + i + n) * spb
			if level == 1 and not warm and n == 1:
				continue
			notes.append({"at": at, "lane": ph[n], "state": 0, "gone": 0.0})
			var eighth := (level == 2 and n == 2 and bar % 4 == 3) or (level == 3 and warm and ((n == 2 and bar % 2 == 1) or (n == 0 and bar % 4 == 2)))
			if eighth:
				notes.append({"at": at + spb * 0.5, "lane": (ph[n] + 1 + r.randi() % 3) % 4, "state": 0, "gone": 0.0})
		i += 4
		bar += 1

func _tick(dt: float) -> void:
	clock += dt
	var real := Sfx.music_time() - AudioServer.get_output_latency()
	if real > 0.1:
		var off := real - clock
		clock = real if absf(off) > 0.25 else clock + off * minf(1.0, dt * 3.0)
	_word_age += dt
	for i in 4:
		_flash[i] = maxf(0.0, _flash[i] - dt * 4.0)
	for n in notes:
		if n["state"] != 0:
			n["gone"] += dt
		elif demo and clock >= float(n["at"]) - 0.012:
			if randf() < 0.95:
				press(n["lane"])
			else:
				_miss(n)
		elif clock - float(n["at"]) > GOOD:
			_miss(n)
	for s in _sparks:
		s["age"] += dt
		s["p"] += (s["v"] as Vector2) * dt
		s["v"] += Vector2(0, 420) * dt
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s["age"] < 0.7)
	_count_beats()
	if clock > end_at + 0.8:
		var acc := points / maxf(1.0, notes.size())
		var line := "She stops an inch away. \"Again tomorrow. That is not a question.\"" if acc > 0.8 else (
			"\"Good hips for a tourist. We work on the rest.\"" if acc > 0.45 else "\"You owe me two toes and another dance.\"")
		react("grin" if acc > 0.45 else "smirk", "clapping")
		var book: Dictionary = Game.heat.book
		if best > int(book["streak"]):
			line += "\n\nLongest streak: %d steps, your best ever" % best
			book["streak"] = best
			Game.heat._keep()
		else:
			line += "\n\nLongest streak: %d steps. Your best ever is %d" % [best, int(book["streak"])]
		finish(acc * 1.04, line)

## Eight clean beats: she trusts you with something new.
func _count_beats() -> void:
	var b := int(floor((clock - float(BEATS[track][1])) * float(BEATS[track][0]) / 60.0))
	if b == _beat or b < 0 or notes.is_empty() or clock < float(notes[0]["at"]):
		return
	_beat = b
	_clean += 1
	if _clean >= 8:
		_clean = 0
		_clip = (_clip + 1) % CLIPS.size()
		if woman:
			woman.stand(CLIPS[_clip])
			react(["smile", "grin", "flirt"][mini(2, _clip)] if _clip < 3 else ["grin", "flirt"][_clip % 2])
		Sfx.play("whoosh_soft", -16.0)

func press(lane: int) -> void:
	_flash[lane] = 1.0
	var hit = null
	for n in notes:
		if n["state"] == 0 and n["lane"] == lane and absf(float(n["at"]) - clock) <= GOOD:
			hit = n
			break
	if hit == null:
		points = maxf(0.0, points - 0.25)      # hammering the keys is not dancing
		if combo > 0:
			combo = 0
			heat = maxf(0.0, heat - 0.05)
		return
	var perfect := absf(float(hit["at"]) - clock) <= PERFECT
	hit["state"] = 1
	combo += 1
	best = maxi(best, combo)
	points += 1.0 if perfect else 0.7
	heat = minf(1.0, heat + (0.045 if perfect else 0.025))
	_say("Perfect" if perfect else "Good", Kit.GOLD if perfect else Kit.CREAM)
	Sfx.play("dance_hit", -17.0, 1.08 if perfect else 0.96)
	var at := _ring(lane)
	for i in (14 if perfect else 7):
		_sparks.append({"p": at, "v": Vector2.from_angle(randf() * TAU) * randf_range(90, 300) + Vector2(0, -120), "age": randf() * 0.2, "col": LANE[lane]})

func _miss(n: Dictionary) -> void:
	n["state"] = -1
	combo = 0
	_clean = 0
	heat = maxf(0.0, heat - 0.13)
	_say("Missed", Color(0.72, 0.62, 0.78))
	Sfx.play("dance_miss", -18.0)
	if woman:
		react("shy" if heat < 0.3 else "smile")

func _say(w: String, c: Color) -> void:
	_word = w
	_word_col = c
	_word_age = 0.0

func _play_input(e: InputEvent) -> void:
	if not e is InputEventKey or (e as InputEventKey).echo:
		if not e is InputEventJoypadButton:
			return
	for i in 4:
		if e.is_action_pressed(ARROWS[i][0]) or e.is_action_pressed(ARROWS[i][1]):
			press(i)
			return

func _cleanup() -> void:
	Sfx.hold = ""
	Sfx.music("")

# ----------------------------------------------------------------- drawing
func _ring(lane: int) -> Vector2:
	var s := art.size
	return Vector2(s.x * 0.5 + (lane - 1.5) * s.y * 0.115, s.y * 0.855)

func _paint(c: Control) -> void:
	var s := c.size
	# warm edges, stronger the hotter the dance
	var pulse := 0.0
	if phase == "play":
		var b := (clock - float(BEATS[track][1])) * float(BEATS[track][0]) / 60.0
		pulse = pow(1.0 - fposmod(b, 1.0), 3.0)
	var warm := Color(1.0, 0.36, 0.30).lerp(Color(1.0, 0.45, 0.62), heat)
	for side in [0.0, 1.0]:
		var x: float = s.x * side
		var in_x: float = x + (s.x * 0.20 if side == 0.0 else -s.x * 0.20)
		c.draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(in_x, 0), Vector2(in_x, s.y), Vector2(x, s.y)]),
			PackedColorArray([Color(warm, heat * (0.30 + pulse * 0.14)), Color(warm, 0), Color(warm, 0), Color(warm, heat * (0.30 + pulse * 0.14))]))
	shade(c, s.y * 0.66, s.y, 0.72)
	if phase != "play":
		return
	var rr := s.y * 0.042
	var top := Vector2(s.x * 0.5, s.y * 0.40)
	for i in 4:
		var end := _ring(i)
		var far := top.lerp(end, 0.38)
		var w0 := rr * 0.25
		var w1 := rr * 1.05
		c.draw_polygon(PackedVector2Array([far + Vector2(-w0, 0), far + Vector2(w0, 0), end + Vector2(w1, 0), end + Vector2(-w1, 0)]),
			PackedColorArray([Color(LANE[i], 0), Color(LANE[i], 0), Color(LANE[i], 0.13 + _flash[i] * 0.3), Color(LANE[i], 0.13 + _flash[i] * 0.3)]))
		glow(c, end, rr * (2.0 + _flash[i]), Color(LANE[i], 0.20 + _flash[i] * 0.6 + pulse * 0.12))
		c.draw_circle(end, rr, Color(0.10, 0.05, 0.11, 0.78), true, -1.0, true)
		c.draw_circle(end, rr * (1.0 + _flash[i] * 0.12), LANE[i], false, 3.0, true)
		_arrow(c, end, DIRS[i], rr * 0.55, Color(LANE[i], 0.55 + _flash[i] * 0.45))
	for n in notes:
		var p := 1.0 - (float(n["at"]) - clock) / TRAVEL       # 0 far, 1 at the ring
		if p < 0.0 or (n["state"] == 1 and n["gone"] > 0.25) or n["gone"] > 0.35:
			continue
		var lane: int = n["lane"]
		var end := _ring(lane)
		var k := lerpf(0.38, 1.0, p)
		var at := top.lerp(end, k)
		var a := clampf(p * 4.0, 0.0, 1.0)
		var size_ := rr * lerpf(0.34, 0.9, p)
		if n["state"] == 1:
			size_ = rr * (0.9 + float(n["gone"]) * 3.0)
			a = 1.0 - float(n["gone"]) * 4.0
			c.draw_circle(end, size_, Color(LANE[lane], a), false, 4.0, true)
			continue
		if n["state"] == -1:
			a = 1.0 - float(n["gone"]) * 3.0
		glow(c, at, size_ * 2.2, Color(LANE[lane], a * 0.5))
		c.draw_circle(at, size_, Color(LANE[lane], a) if n["state"] == 0 else Color(0.5, 0.45, 0.55, a), true, -1.0, true)
		c.draw_circle(at, size_, Color(1, 0.96, 0.9, a * 0.8), false, 2.0, true)
		_arrow(c, at, DIRS[lane], size_ * 0.62, Color(0.14, 0.06, 0.12, a))
	for q in _sparks:
		c.draw_circle(q["p"], 3.5 * (1.0 - float(q["age"]) / 0.7), Color(q["col"], 1.0 - float(q["age"]) / 0.7), true, -1.0, true)
	if _word_age < 0.6:
		text(c, _word, Vector2(s.x * 0.5, s.y * 0.765 - minf(_word_age, 0.2) * 60.0), 40, Color(_word_col, clampf((0.6 - _word_age) * 4.0, 0.0, 1.0)), "title")
	if combo > 2:
		var x := s.x * 0.5 + s.y * 0.30
		text(c, str(combo), Vector2(x, s.y * 0.835), 66, Kit.GOLD, "title")
		text(c, "in a row", Vector2(x, s.y * 0.885), 22, Kit.DIM, "serif_i", 500)
	# the heat between you
	var m := Vector2(s.x * 0.5 - s.y * 0.30, s.y * 0.855)
	var h := s.y * 0.13
	plate(c, Rect2(m.x - 9, m.y - h * 0.5, 18, h), Color(0.10, 0.055, 0.11, 0.8), 9)
	if heat > 0.02:
		plate(c, Rect2(m.x - 6, m.y + h * 0.5 - 3 - (h - 6) * heat, 12, (h - 6) * heat), Kit.CORAL.lerp(Kit.HEART, heat), 6, Color(0, 0, 0, 0))
	text(c, "heat", m + Vector2(0, h * 0.5 + 22), 20, Kit.DIM, "serif_i", 500)
	# how much of the song is left
	var left := clampf(1.0 - (end_at - clock) / (LENGTH + TRAVEL), 0.0, 1.0)
	c.draw_line(Vector2(s.x * 0.38, s.y * 0.962), Vector2(s.x * 0.62, s.y * 0.962), Color(1, 1, 1, 0.14), 3.0, true)
	c.draw_line(Vector2(s.x * 0.38, s.y * 0.962), Vector2(s.x * (0.38 + 0.24 * left), s.y * 0.962), Kit.GOLD, 3.0, true)

func _arrow(c: Control, at: Vector2, dir: Vector2, r: float, col: Color) -> void:
	var side := dir.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([at + dir * r, at - dir * r * 0.55 + side * r * 0.85, at - dir * r * 0.15, at - dir * r * 0.55 - side * r * 0.85]), col)

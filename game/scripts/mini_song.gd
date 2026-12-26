extends "res://scripts/minigame.gd"
## Scarlett's song: she plays a phrase on six strings of light, you play it back.

const KEYS := [KEY_S, KEY_D, KEY_F, KEY_J, KEY_K, KEY_L]
const NAMES := ["S", "D", "F", "J", "K", "L"]
const SEMI := [-5, -2, 0, 2, 5, 7]                  # pentatonic minor, low to high
const COL := [Color(1.0, 0.42, 0.40), Color(1.0, 0.56, 0.52), Color(0.95, 0.77, 0.47), Color(0.98, 0.90, 0.72), Color(0.42, 0.82, 0.86), Color(1.0, 0.52, 0.68)]
const LENGTHS := [3, 4, 4, 5, 6, 7]
const VERSES := ["\"Slow one first. Just for you.\"", "\"Better. Do not look so pleased.\"", "\"This bit I wrote at four in the morning.\"",
	"\"Nobody has heard the next part.\"", "\"Stay with me here.\"", "\"Last line. It is the true one.\""]

var round_ := 0
var step := ""                   # listen, yours, good, bad, over
var st := 0.0
var phrase: Array = []
var at := 0                      # next note of hers, or of yours
var tries := 0
var scores: Array = []
var _ring := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]          # how much each string still shakes
var _since := [9.0, 9.0, 9.0, 9.0, 9.0, 9.0]
var _hers := [false, false, false, false, false, false]
var _ripples: Array = []         # {i, age, hers}
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _demo_wait := 0.0
var _hover := -1
var _idle := 0.0

func _title() -> String:
	return "Her Song"

func _how() -> String:
	return "She plays a line. You give it back to her."

func _keys() -> String:
	return "S  D  F  J  K  L, or click the strings"

func _setup() -> void:
	_rng.randomize()
	Sfx.music("")
	Sfx.hold = "song"             # no other music over hers
	react("soft")
	if woman:
		_portrait()

## A three-quarter portrait: her face and hands, the strings below. She stays turned as she was.
func _portrait() -> void:
	var eye := woman.eye_point()
	var front := -woman.global_basis.z
	front.y = 0.0
	var space := woman.get_world_3d().direct_space_state
	var from := eye
	var best := Vector3.ZERO
	var free := -1.0
	for turn: float in [0.62, -0.62, 0.3, -0.3]:       # whichever side has room
		var want := eye + front.normalized().rotated(Vector3.UP, turn) * 2.3 + Vector3(0, 0.04, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, want, 1))
		var d := 9.0 if hit.is_empty() else from.distance_to(hit["position"])
		if d > free:
			free = d
			best = want if hit.is_empty() else (hit["position"] as Vector3).move_toward(from, 0.2)
		if hit.is_empty():
			break
	make_cam(best, eye + Vector3(0, -0.24, 0), 31.0)
	woman.look_at_me = cam

func _begin() -> void:
	_new_phrase()

func _pace() -> float:
	return 0.66 - level * 0.05

## A tune, not dice: mostly steps to a neighbour, a leap now and then.
func _new_phrase() -> void:
	phrase = []
	var n := _rng.randi_range(1, 4)
	for i in LENGTHS[round_]:
		phrase.append(n)
		var jump: int = [-1, 1, -1, 1, -2, 2, 0, 3, -3][_rng.randi() % 9]
		if n + jump < 0 or n + jump > 5:
			jump = -jump
		n = clampi(n + jump, 0, 5)
	tries = 0
	_listen()

func _listen() -> void:
	step = "listen"
	st = 0.0
	at = 0
	bubble(VERSES[round_] if tries == 0 else "\"Again. Listen to me this time.\"", 2.6, Vector2(0.74, 0.20))
	if woman and not woman.stand_clip.begins_with("sit"):
		woman.stand("singing")
	react("dreamy")

func pluck(i: int, hers := false) -> void:
	_ring[i] = 1.0
	_since[i] = 0.0
	_hers[i] = hers
	_ripples.append({"i": i, "age": 0.0, "hers": hers})
	Sfx.play("piano_note", -6.0 if hers else -4.0, pow(2.0, SEMI[i] / 12.0))

func press(i: int) -> void:
	if step != "yours":
		return
	pluck(i)
	_idle = 0.0
	if i != phrase[at]:
		tries += 1
		step = "bad"
		st = 0.0
		Sfx.play("fail", -18.0)
		react("smirk")
		return
	at += 1
	if at >= phrase.size():
		scores.append(1.0 if tries == 0 else 0.65)
		step = "good"
		st = 0.0
		react("grin" if tries == 0 else "smile", "head-nod")

func _tick(dt: float) -> void:
	st += dt
	_clock += dt
	for i in 6:
		_ring[i] = maxf(0.0, _ring[i] - dt * 1.1)
		_since[i] += dt
	for r in _ripples:
		r["age"] += dt
	_ripples = _ripples.filter(func(r: Dictionary) -> bool: return r["age"] < 1.6)
	match step:
		"listen":
			if at < phrase.size():
				if st > 1.0 + at * _pace():
					pluck(phrase[at], true)
					at += 1
			elif st > 1.0 + phrase.size() * _pace() + 0.2:
				step = "yours"
				st = 0.0
				at = 0
				_idle = 0.0
				_demo_wait = 0.5
				if woman and not woman.stand_clip.begins_with("sit"):
					woman.stand("idle-listening")
				react("flirt")
		"yours":
			_idle += dt
			if demo:
				_demo_wait -= dt
				if _demo_wait <= 0.0:
					_demo_wait = 0.48
					var slip := round_ == 2 and tries == 0 and at == 2
					press((phrase[at] + 1) % 6 if slip else phrase[at])
			elif _idle > 7.0:
				tries += 1
				step = "bad"
				st = 0.0
				react("smirk")
		"good":
			if st > 1.3:
				_next_round()
		"bad":
			if st > 1.3:
				if tries < 2:
					_listen()
				else:
					scores.append(0.0)
					_next_round()

func _next_round() -> void:
	round_ += 1
	if round_ >= LENGTHS.size():
		_end()
	else:
		_new_phrase()

func _end() -> void:
	step = "over"
	var total := 0.0
	for q: float in scores:
		total += q / LENGTHS.size()
	var line := "\"...Nobody has ever played it back to me like that. Don't go yet.\"" if total > 0.8 else (
		"\"You missed a few. You stayed for all of them, though.\"" if total > 0.5 else "\"Bloody hell. Lovely hands, no ears.\"")
	react("soft" if total > 0.5 else "laugh")
	finish(total * 1.03, line)

func _play_input(e: InputEvent) -> void:
	if demo:
		return
	if e is InputEventKey and e.pressed and not (e as InputEventKey).echo:
		var i := KEYS.find((e as InputEventKey).physical_keycode)
		if i < 0:
			i = KEYS.find((e as InputEventKey).keycode)
		if i >= 0:
			press(i)
	elif e is InputEventMouse:
		var p := (e as InputEventMouse).position
		_hover = -1
		for i in 6:
			if absf(p.x - _x(i)) < _gap() * 0.45 and p.y > art.size.y * 0.54:
				_hover = i
		if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and _hover >= 0:
			press(_hover)

func _cleanup() -> void:
	Sfx.hold = ""

# ----------------------------------------------------------------- drawing
func _gap() -> float:
	return minf(150.0, art.size.x * 0.085)

func _x(i: int) -> float:
	return art.size.x * 0.5 + (i - 2.5) * _gap()

func _paint(c: Control) -> void:
	var s := c.size
	shade(c, s.y * 0.50, s.y * 0.80, 0.86)
	c.draw_rect(Rect2(0, s.y * 0.80, s.x, s.y * 0.20), Color(0.05, 0.02, 0.06, 0.86))
	if phase != "play":
		return
	var top := s.y * 0.65
	var bottom := s.y - 150.0
	for r in _ripples:
		var i: int = r["i"]
		var a: float = 1.0 - float(r["age"]) / 1.6
		var from := Vector2(_x(i), lerpf(top, bottom, 0.5))
		# light spreading over the picture
		c.draw_arc(from, 30.0 + float(r["age"]) * 420.0, 0.0, TAU, 72, Color(COL[i], a * a * 0.45), 3.0, true)
		glow(c, from + Vector2(0, -float(r["age"]) * 560.0), 70.0 + float(r["age"]) * 130.0, Color(COL[i], a * a * 0.30))
	for i in 6:
		var x := _x(i)
		var k: float = _ring[i]
		var pts := PackedVector2Array()
		for j in 33:
			var f := j / 32.0
			var wave := sin(f * PI) * sin(_since[i] * (34.0 + i * 5.0)) * k * k * 14.0
			pts.append(Vector2(x + wave, lerpf(top, bottom, f)))
		c.draw_polyline(pts, Color(COL[i], 0.10 + k * 0.30), 16.0, true)
		c.draw_polyline(pts, Color(COL[i], 0.55 + k * 0.45), 3.0, true)
		if k > 0.0:
			c.draw_polyline(pts, Color(1, 1, 1, k), 1.5, true)
			glow(c, Vector2(x, lerpf(top, bottom, 0.5)), 120.0, Color(COL[i], k * (0.55 if _hers[i] else 0.45)))
		c.draw_circle(Vector2(x, top), 5.0, Kit.GOLD, true, -1.0, true)
		var pad := Rect2(x - _gap() * 0.38, bottom + 12.0 + (4.0 if _since[i] < 0.12 else 0.0), _gap() * 0.76, 76.0)
		plate(c, pad, Color(0.14 + k * 0.2, 0.07, 0.15 + k * 0.05, 0.90), 18, Color(COL[i], 0.9 if _hover == i or k > 0.3 else 0.4))
		text(c, NAMES[i], pad.get_center(), 36, Kit.CREAM, "serif", 600)
	# where we are
	for i in LENGTHS.size():
		var p := Vector2(s.x * 0.5 + (i - 2.5) * 34.0, 52.0)
		var col := Color(1, 1, 1, 0.20)
		if i < scores.size():
			col = Kit.HEART if scores[i] >= 1.0 else (Kit.GOLD if scores[i] > 0.0 else Color(0.55, 0.45, 0.62))
		c.draw_circle(p, 8.0, col, true, -1.0, true)
		if i == round_:
			c.draw_circle(p, 13.0, Kit.GOLD, false, 1.5, true)
	var word := {"listen": "Listen", "yours": "Your turn", "good": "Yes. Like that.", "bad": "Not quite"}.get(step, "") as String
	text(c, word, Vector2(s.x * 0.5, 108.0), 46, Kit.GOLD if step != "bad" else Kit.CORAL, "title")
	# the notes of the line
	for i in phrase.size():
		var p := Vector2(s.x * 0.5 + (i - (phrase.size() - 1) * 0.5) * 36.0, 158.0)
		var lit := i < at or step == "good"
		c.draw_circle(p, 9.0, Color(Kit.CREAM, 0.28), false, 1.5, true)
		if lit:
			var col: Color = COL[phrase[i]] if step != "listen" else Kit.CREAM
			glow(c, p, 24.0, Color(col, 0.6))
			c.draw_circle(p, 7.0, col, true, -1.0, true)

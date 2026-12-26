class_name Face
extends RefCounted
## What a face does. Four layers: the mood she is in (MOODS), what the recording makes her mouth, cheeks and brows do
## (assets/lips.bin, made from the sound by voice/lips.py), short reactions to what happens (REACT), and her own habits (HER).
## Shapes named a_* are the standard ARKit expressions; dev/people/build.py puts them on every head.

## Shape "jaw" opens the mouth by its bone.
const MOODS := {
	"calm": {"a_mouthSmileLeft": 0.20, "a_mouthSmileRight": 0.20},
	"smile": {"smile": 0.72, "squint": 0.22, "wide": 0.1, "a_cheekSquintLeft": 0.6, "a_cheekSquintRight": 0.6, "a_mouthDimpleLeft": 0.2, "a_mouthDimpleRight": 0.2},
	"grin": {"smile": 0.85, "squint": 0.40, "brow_up_l": 0.2, "brow_up_r": 0.2, "v_wide": 0.25, "jaw": 0.14, "a_cheekSquintLeft": 0.9, "a_cheekSquintRight": 0.9, "a_mouthUpperUpLeft": 0.55, "a_mouthUpperUpRight": 0.55},
	"flirt": {"smile_l": 0.55, "smile": 0.38, "squint": 0.55, "brow_up_r": 0.45, "brow_down": 0.10, "a_cheekSquintLeft": 0.6, "a_mouthDimpleLeft": 0.7, "a_mouthRollLower": 0.15},
	"smirk": {"smile_sharp": 0.22, "smile_l": 0.75, "brow_up_l": 0.65, "squint": 0.28, "a_mouthDimpleLeft": 0.9, "a_mouthPressRight": 0.35, "a_mouthLeft": 0.12},
	"shy": {"smile": 0.45, "brow_in": 0.55, "squint": 0.12, "a_mouthPressLeft": 0.6, "a_mouthPressRight": 0.6, "a_mouthRollLower": 0.35, "a_cheekSquintLeft": 0.3, "a_cheekSquintRight": 0.3},
	"soft": {"smile": 0.42, "brow_in": 0.45, "squint": 0.26, "a_cheekSquintLeft": 0.35, "a_cheekSquintRight": 0.35},
	"sad": {"a_mouthFrownLeft": 1.0, "a_mouthFrownRight": 1.0, "brow_in": 0.95, "squint": 0.2, "a_mouthShrugLower": 0.45, "a_mouthPressLeft": 0.3, "a_mouthPressRight": 0.3},
	"surprised": {"brow_up_l": 0.95, "brow_up_r": 0.95, "brow_in": 0.4, "wide": 0.85, "jaw": 0.30, "a_mouthFunnel": 0.25},
	"cross": {"brow_down": 0.95, "a_mouthFrownLeft": 0.8, "a_mouthFrownRight": 0.8, "squint": 0.35, "a_mouthPressLeft": 0.8, "a_mouthPressRight": 0.8, "a_noseSneerLeft": 0.25, "a_noseSneerRight": 0.25},
	"serious": {"brow_down": 0.30, "brow_in": 0.16, "a_mouthPressLeft": 0.3, "a_mouthPressRight": 0.3},
	"laugh": {"smile": 0.95, "squint": 0.65, "v_wide": 0.30, "jaw": 0.42, "brow_up_l": 0.25, "brow_up_r": 0.25, "a_cheekSquintLeft": 1.0, "a_cheekSquintRight": 1.0, "a_noseSneerLeft": 0.4, "a_noseSneerRight": 0.4, "a_mouthUpperUpLeft": 0.6, "a_mouthUpperUpRight": 0.6},
	"dreamy": {"smile": 0.42, "squint": 0.60, "jaw": 0.07, "brow_in": 0.22, "a_cheekSquintLeft": 0.35, "a_cheekSquintRight": 0.35},
	"kiss": {"v_w": 0.55, "v_closed": 0.2, "blink_l": 1.0, "blink_r": 1.0, "smile": 0.15},
	"bliss": {"blink_l": 1.0, "blink_r": 1.0, "smile": 0.40, "brow_in": 0.22, "a_cheekSquintLeft": 0.4, "a_cheekSquintRight": 0.4},
}
## name: shapes, how long (s), and what the head and the eyes do with it: nod, tilt, look (radians: aside, up), lid (a slow blink)
const REACT := {
	"glad": {"s": {"smile": 0.42, "a_cheekSquintLeft": 0.6, "a_cheekSquintRight": 0.6, "brow_up_l": 0.3, "brow_up_r": 0.3}, "t": 1.7, "nod": 0.05},
	"flutter": {"s": {"a_mouthRollLower": 0.85, "smile_l": 0.35, "a_cheekSquintLeft": 0.4, "a_cheekSquintRight": 0.3, "squint": 0.2}, "t": 1.9, "look": Vector2(0.22, -0.24), "lid": true},
	"touched": {"s": {"brow_in": 0.6, "jaw": 0.12, "a_mouthSmileLeft": 0.25, "a_mouthSmileRight": 0.25, "wide": 0.15}, "t": 2.2, "tilt": 0.09, "lid": true},
	"amused": {"s": {"smile_l": 0.45, "a_mouthDimpleLeft": 0.7, "a_noseSneerLeft": 0.25, "a_noseSneerRight": 0.25, "brow_up_l": 0.35, "squint": 0.25}, "t": 1.6, "nod": -0.05},
	"hurt": {"s": {"brow_in": 0.55, "brow_down": 0.15, "a_mouthPressLeft": 0.8, "a_mouthPressRight": 0.8, "a_mouthFrownLeft": 0.4, "a_mouthFrownRight": 0.4}, "t": 2.4, "look": Vector2(-0.24, -0.2)},
	"think": {"s": {"a_mouthLeft": 0.28, "a_mouthPressLeft": 0.5, "a_mouthPressRight": 0.5, "brow_up_r": 0.25, "a_browDownLeft": 0.2}, "t": 1.8, "look": Vector2(0.28, 0.16)},
	"doubt": {"s": {"brow_up_l": 0.75, "a_browDownRight": 0.35, "a_mouthPressLeft": 0.4, "a_mouthRight": 0.2}, "t": 1.5, "tilt": -0.06},
	"shock": {"s": {"brow_up_l": 0.9, "brow_up_r": 0.9, "wide": 0.8, "jaw": 0.4}, "t": 1.1},
	"brows": {"s": {"brow_up_l": 0.55, "brow_up_r": 0.55, "a_mouthSmileLeft": 0.2, "a_mouthSmileRight": 0.2}, "t": 0.7},
	"lips": {"s": {"a_mouthRollLower": 0.7, "a_mouthRollUpper": 0.6, "a_mouthPressLeft": 0.3, "a_mouthPressRight": 0.3}, "t": 0.9},
	"bite": {"s": {"a_mouthRollLower": 1.0, "a_mouthUpperUpLeft": 0.2, "smile_l": 0.25, "squint": 0.2}, "t": 1.5},
	"wrinkle": {"s": {"a_noseSneerLeft": 0.8, "a_noseSneerRight": 0.8, "smile": 0.35, "squint": 0.35}, "t": 0.9},
	"pout": {"s": {"a_mouthShrugLower": 0.6, "a_mouthPucker": 0.35, "brow_in": 0.25}, "t": 1.1},
	"sigh": {"s": {"jaw": 0.12, "a_mouthFunnel": 0.12, "a_cheekPuff": 0.12}, "t": 1.4, "lid": true},
	"slow": {"s": {"a_mouthSmileLeft": 0.25, "a_mouthSmileRight": 0.25}, "t": 1.4, "lid": true},
}
## rest: always there; big: how much her moods show; lively: how much she moves while she talks; habits: what she does while she waits or listens
const HER := {
	"marisol": {"rest": {"brow_in": 0.12, "brow_up_l": 0.10, "brow_up_r": 0.10, "a_cheekSquintLeft": 0.12, "a_cheekSquintRight": 0.12}, "big": 1.12, "lively": 1.15, "habits": ["brows", "glad", "wrinkle", "lips"], "every": 4.5},
	"freya": {"rest": {"brow_in": 0.30, "brow_up_l": 0.12, "brow_up_r": 0.12}, "big": 0.82, "lively": 0.85, "habits": ["lips", "think", "lips", "brows"], "every": 5.5},
	"scarlett": {"rest": {"brow_in": 0.06, "squint": 0.10, "smile_l": 0.08}, "big": 0.95, "lively": 0.95, "habits": ["bite", "doubt", "slow", "amused"], "every": 7.0},
	"naomi": {"rest": {"brow_in": 0.10, "squint": 0.12}, "big": 0.95, "lively": 0.9, "habits": ["slow", "slow", "think", "lips"], "every": 6.0},
	"isadora": {"rest": {"brow_up_l": 0.08, "a_mouthDimpleRight": 0.12}, "big": 0.72, "lively": 0.8, "habits": ["doubt", "slow", "sigh"], "every": 9.0},
	"bianca": {"rest": {"brow_up_r": 0.12, "a_mouthDimpleLeft": 0.15}, "big": 1.15, "lively": 1.2, "habits": ["amused", "wrinkle", "brows", "pout", "bite"], "every": 3.6},
}
const MOUTHS := ["smile", "smile_l", "smile_sharp", "frown", "v_open", "v_wide", "v_closed", "v_o", "v_w", "a_mouthSmileLeft", "a_mouthSmileRight", "a_mouthFrownLeft", "a_mouthFrownRight", "a_mouthPressLeft", "a_mouthPressRight",
	"a_mouthRollLower", "a_mouthRollUpper", "a_mouthDimpleLeft", "a_mouthDimpleRight", "a_mouthShrugLower", "a_mouthLeft", "a_mouthRight", "a_mouthPucker", "a_mouthFunnel", "a_mouthUpperUpLeft", "a_mouthUpperUpRight", "a_cheekPuff"]

var heads: Array = []            # [mesh, {shape: index}]
var her: Dictionary
var now := {}                    # shape -> how much
var jaw := 0.0
var beat := 0.0                  # stress in what she says: the head goes with it
var look := Vector2.ZERO         # eyes and head turn aside for a moment
var tilt := 0.0
var nod := 0.0
var _doing := {}
var _at := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _slow := 0.0
var _next := 3.0
var _loud := 0.0
var _set := {}

func _init(id: String, h: Array) -> void:
	her = HER.get(id, {"rest": {}, "big": 1.0, "lively": 1.0, "habits": [], "every": 6.0})
	heads = h
	_next = randf_range(1.0, her["every"])

## Something reaches her: a compliment, a joke, a mistake.
func react(what: String) -> void:
	if not REACT.has(what):
		push_error("no reaction " + what)
		return
	_doing = REACT[what]
	_at = 0.0
	if _doing.has("lid"):
		_slow = 1.0
	_next = maxf(_next, float(_doing["t"]) + 1.5)

func step(dt: float, mood: String, talking: bool, listening: bool, lids: float) -> void:
	var want := {}
	var big: float = her["big"] if mood not in ["kiss", "bliss"] else 1.0
	for s in MOODS.get(mood, MOODS["calm"]):
		want[s] = float(MOODS.get(mood, MOODS["calm"])[s]) * big
	if mood not in ["cross", "kiss", "bliss"]:
		for s in her["rest"]:
			want[s] = want.get(s, 0.0) + her["rest"][s]
	# --- a reaction or a habit
	_next -= dt
	if _next <= 0.0:
		_next = float(her["every"]) * randf_range(0.6, 1.6) * (1.0 if listening else 1.4)
		if not talking and _doing.is_empty() and mood not in ["kiss", "bliss", "sad", "cross"] and not her["habits"].is_empty():
			react((her["habits"] as Array).pick_random())
	var to_look := Vector2.ZERO
	var to_tilt := 0.0
	nod = 0.0
	if not _doing.is_empty():
		_at += dt
		var t: float = _doing["t"]
		var k := smoothstep(0.0, 0.18, _at) * (1.0 - smoothstep(t * 0.6, t, _at))
		var part := k * (0.35 if talking else 1.0)
		for s in _doing["s"]:
			want[s] = maxf(want.get(s, 0.0), 0.0) * (1.0 - 0.3 * part) + float(_doing["s"][s]) * part * lerpf(1.0, big, 0.5)
		if _at < t * 0.55:
			to_look = _doing.get("look", Vector2.ZERO)
		to_tilt = float(_doing.get("tilt", 0.0)) * k
		nod = float(_doing.get("nod", 0.0)) * sin(clampf(_at / 0.6, 0.0, 1.0) * PI)
		if _at >= t:
			_doing = {}
	look = look.lerp(to_look, 1.0 - exp(-dt * 7.0))
	tilt = lerpf(tilt, to_tilt, 1.0 - exp(-dt * 5.0))
	# --- speech
	var open := float(want.get("v_open", 0.0)) * 0.06 + float(want.get("jaw", 0.0)) * 0.30
	want.erase("jaw")
	var fast := false
	beat = lerpf(beat, 0.0, 1.0 - exp(-dt * 6.0))
	if talking:
		var tr: Dictionary = Voice.track()
		if not tr.is_empty():
			fast = true
			var shut := clampf(float(tr["a_mouthClose"]) * 1.4 + float(tr["a_mouthPucker"]) + float(tr["a_mouthFunnel"]) * 0.8 + float(tr["a_mouthRollLower"]) * 0.8, 0.0, 1.0)
			for s in MOUTHS:
				if want.has(s):
					want[s] = float(want[s]) * (0.5 - 0.4 * shut)
			for s in tr:
				if s == "a_jawOpen":
					continue
				var l: float = 1.2 if s.begins_with("a_mouth") else float(her["lively"])
				want[s] = want.get(s, 0.0) + tr[s] * l
			var o: float = tr["a_jawOpen"]
			open = o * 0.46
			_loud = lerpf(_loud, o, 1.0 - exp(-dt * 2.0))
			beat = lerpf(beat, clampf(o - _loud, -0.2, 0.5) * float(her["lively"]), 1.0 - exp(-dt * 9.0))
	# --- lids
	_next_blink -= dt
	if _next_blink <= 0.0:
		_next_blink = randf_range(1.8, 5.5) if randf() > 0.15 else 0.22
		_blink = 1.0
	_blink = maxf(0.0, _blink - dt * 7.5)
	_slow = maxf(0.0, _slow - dt * 1.5)
	var lid := maxf(sin(clampf(_blink, 0.0, 1.0) * PI), 0.92 * smoothstep(0.0, 0.45, sin(_slow * PI)))
	for s in ["blink_l", "blink_r"]:
		want[s] = maxf(want.get(s, 0.0), maxf(lid, lids))
	# --- onto the head
	for s in want:
		if not now.has(s):
			now[s] = 0.0
	for s: String in now:
		var to := clampf(want.get(s, 0.0), 0.0, 1.0)
		var r := (34.0 if fast else 12.0) if s.begins_with("a_") or s.begins_with("v_") else (60.0 if s.begins_with("blink") and mood not in ["kiss", "bliss"] else 6.0)
		now[s] = lerpf(now[s], to, 1.0 - exp(-dt * r)) if dt > 0.0 else to
		if absf(float(_set.get(s, -1.0)) - now[s]) > 0.002:
			_set[s] = now[s]
			for h in heads:
				if h[1].has(s):
					(h[0] as MeshInstance3D).set_blend_shape_value(h[1][s], now[s])
	jaw = lerpf(jaw, open, 1.0 - exp(-dt * 34.0))

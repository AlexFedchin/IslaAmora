class_name Soft
extends RefCounted
## The bust follows the chest a little late, like anything soft: on each side a weight on a damped spring, moved by what the chest really does
## (steps, turns, stopping) and by gravity (lying it settles another way than standing). Clearly seen in a walk, at rest again within a second or two: the user wanted more than the first, very small version.
## It moves the models' own bones, so skin and clothes go together.

const RATE := 2.5                # swings a second, left alone
const DAMP := 0.17               # 1: no swinging at all
const LEAN := 0.30               # how much of the shift by gravity is kept when she lies or bends
const MOST := Vector3(0.017, 0.030, 0.012)       # metres to the side, up and down, forward and back
const HOLD := {"swim": 1.0, "day": 0.8, "eve": 0.7}       # what the clothes let through

var _skel: Skeleton3D
var _sides: Array = []           # [bone, its rest place, the point in the model's rest pose, rest space -> its parent's]
var _off := [Vector3.ZERO, Vector3.ZERO]
var _vel := [Vector3.ZERO, Vector3.ZERO]
var _at := [Vector3.ZERO, Vector3.ZERO]
var _going := [Vector3.ZERO, Vector3.ZERO]
var _known := false

func _init(skel: Skeleton3D) -> void:
	_skel = skel
	for s: String in ["L", "R"]:
		var b := skel.find_bone(s + "_RibsTwist")
		if b >= 0:
			_sides.append([b, skel.get_bone_rest(b).origin, skel.get_bone_global_rest(b).origin, skel.get_bone_global_rest(skel.get_bone_parent(b)).basis.orthonormalized().inverse()])

## `chest`: where the chest is now, in the world, as a move from the model's rest pose.
func step(dt: float, chest: Transform3D, outfit: String) -> void:
	var back := chest.basis.orthonormalized().inverse()
	var lean: Vector3 = (back * Vector3.DOWN - Vector3.DOWN) * 9.8 * LEAN
	var k := pow(TAU * RATE, 2.0)
	var c := 2.0 * DAMP * TAU * RATE
	for i in _sides.size():
		var d: Array = _sides[i]
		var p: Vector3 = chest * (d[2] as Vector3)
		var push := Vector3.ZERO
		if dt > 0.0:
			var v: Vector3 = (p - _at[i]) / dt
			if not _known or v.length() > 9.0:               # put somewhere else: nothing swings
				_going[i] = Vector3.ZERO
				_vel[i] = Vector3.ZERO
				_off[i] = lean / k
			else:
				var new: Vector3 = (_going[i] as Vector3).lerp(v, 1.0 - exp(-dt * 40.0))
				push = -(back * ((new - _going[i]) / dt)).limit_length(30.0)
				_going[i] = new
			var n := ceili(dt * 120.0)
			for j in n:
				_vel[i] += ((push + lean) - (_off[i] as Vector3) * k - (_vel[i] as Vector3) * c) * dt / n
				_off[i] += (_vel[i] as Vector3) * dt / n
		else:
			_off[i] = lean / k
		_at[i] = p
		var o: Vector3 = (_off[i] as Vector3) / MOST
		o = o / sqrt(1.0 + o.length_squared()) * MOST * float(HOLD.get(outfit, 0.7))        # never further than MOST, and no hard stop
		_skel.set_bone_pose_position(d[0], (d[1] as Vector3) + (d[3] as Basis) * o)
	_known = _known or dt > 0.0

func forget() -> void:
	_known = false

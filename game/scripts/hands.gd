class_name Hands
extends Node
## Your own hands, and hers in them. `! hold scarlett`: she gives you her hand; `! hair freya`: a strand behind her ear.

## One arm (model fpsarms): the shoulder, where the wrist goes, how the hand lies, how far the fingers are bent. All in the world's space.
class Arm extends Node3D:
	const SIZE := 0.40
	var side := "R"
	var skel: Skeleton3D
	var _b := {}                 # name -> bone
	var _r := {}                 # name -> rest, in the skeleton's space
	func _init(s := "R") -> void:
		side = s
		top_level = true
		var root := Props.raw("fpsarms")
		add_child(root)
		scale = Vector3.ONE * SIZE
		skel = root.find_children("*", "Skeleton3D", true, false)[0]
		for a: AnimationPlayer in root.find_children("*", "AnimationPlayer", true, false):
			a.queue_free()
		for i in skel.get_bone_count():
			var n := skel.get_bone_name(i).replace(".", "_")
			var k := n.find("_" + s + "_")
			if k > 0 and not "end" in n:
				_b[n.substr(0, k)] = i
				_r[n.substr(0, k)] = skel.get_bone_global_rest(i)
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			mi.visible = (mi.mesh.get_aabb().get_center().x > 0.0) == (s == "R")
			mi.layers |= Woman.LAYER
			mi.extra_cull_margin = 8.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	static func about(q: Quaternion, from: Vector3, to: Vector3) -> Transform3D:
		return Transform3D(Basis(q), to - q * from)
	func pose(shoulder: Vector3, wrist: Vector3, fwd: Vector3, palm: Vector3, pole: Vector3, curl := 0.3, thumb := 0.2) -> void:
		var g := skel.global_transform.affine_inverse()
		var gb := g.basis.orthonormalized()
		var ra: Vector3 = _r["Shoulder_2"].origin
		var rb: Vector3 = _r["Forearm"].origin
		var rc: Vector3 = _r["Hand"].origin
		var a := g * shoulder
		var to := g * wrist - a
		var l1 := ra.distance_to(rb)
		var l2 := rb.distance_to(rc)
		var d := clampf(to.length(), absf(l1 - l2) + 0.05, (l1 + l2) * 0.998)
		var u := to.normalized()
		if to.length() > d:                       # too far: the shoulder follows
			a += u * (to.length() - d)
		var p := gb * pole
		p = (p - u * p.dot(u)).normalized()
		var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var elbow := a + u * l1 * ca + p * l1 * sqrt(1.0 - ca * ca)
		var end := a + u * d
		_turn("Shoulder_2", about(Quaternion((rb - ra).normalized(), (elbow - a).normalized()), ra, a))
		var f0 := ((_r["Finger_4_2"].origin + _r["Finger_1_2"].origin) * 0.5 - rc).normalized() as Vector3
		var c0: Vector3 = _r["Finger_4_2"].origin - _r["Finger_1_2"].origin
		c0 = (c0 - f0 * c0.dot(f0)).normalized()
		var p0 := c0.cross(f0) if side == "R" else f0.cross(c0)
		var f := (gb * fwd).normalized()
		var q := gb * palm
		q = (q - f * q.dot(f)).normalized()
		var hand := (Basis(f, q, f.cross(q)) * Basis(f0, p0, f0.cross(p0)).transposed()).get_rotation_quaternion()
		var dir := (end - elbow).normalized()
		var swing := Quaternion((rc - rb).normalized(), dir)
		var rel := hand * swing.inverse()
		if rel.w < 0.0:
			rel = -rel
		swing = Quaternion(dir, 2.0 * atan2(Vector3(rel.x, rel.y, rel.z).dot(dir), rel.w) * 0.8) * swing
		_turn("Forearm", about(swing, rb, elbow))
		var h := about(hand, rc, end)
		_turn("Hand", h)
		var bend := f0.cross(p0)
		for i in range(1, 5):
			var x := h
			for j in range(1, 5):
				var n := "Finger_%d_%d" % [i, j]
				if _r.has(n):
					var o: Vector3 = _r[n].origin
					x = x * about(Quaternion(bend, 0.0 if j == 1 else curl * [0.0, 0.0, 0.85, 1.0, 0.7][j] * (1.0 + 0.10 * (4 - i))), o, o)
					_turn(n, x)
		var y := h
		for j in range(1, 4):
			var n := "Finger_5_%d" % j
			var o: Vector3 = _r[n].origin
			y = y * about(Quaternion(c0.cross(p0).normalized(), thumb * 0.6), o, o)
			_turn(n, y)
	func _turn(n: String, x: Transform3D) -> void:
		skel.set_bone_global_pose(_b[n], x * (_r[n] as Transform3D))

var _arm: Arm
var _who: Woman
var _k := 0.0
var _to := 0.0
var _t := 0.0
var _what := ""
var _was_close := false
var _stood := false

func _init() -> void:
	name = "Hands"

func _begin(id: String, what: String) -> void:
	if _arm:
		_arm.queue_free()
	_arm = Arm.new("R")
	Game.world.add_child(_arm)
	_who = Game.women[id]
	_was_close = _who.close
	_who.close = true
	_what = what
	_k = 0.0
	_to = 1.0
	_t = 0.0

func hold(id: String) -> void:
	if Game.story.fast:
		return
	Game.come_near(id, 0.98)
	await Game.wait(0.7)
	_begin(id, "hold")
	if _who.stand_clip == "idle-subtle":         # her own way of standing may need that arm
		_who.stand_clip = "idle-listening"
		_stood = true
	Game.player.attend(_who, 62.0)
	Game.player.dip = 0.27
	Pad.rumble(0.1, 0.25, 0.25)
	await Game.wait(1.5)
	_who.react("touched")
	Game.heat.pulse = 0.5
	await Game.wait(1.1)
	_later(7.0)

func hair(id: String) -> void:
	if Game.story.fast:
		return
	Game.come_near(id, 0.80)
	Game.player.attend(Game.women[id], 38.0)
	await Game.wait(0.7)
	_begin(id, "hair")
	Game.heat.pulse = 0.6
	_who.face = "soft"
	await Game.wait(1.5)
	_who.react("flutter")
	_who.face = "dreamy"
	await Game.wait(1.3)
	_to = 0.0
	Game.heat.pulse = 0.0
	Game.player.attend(_who, minf(40.0, Story.near(_who) + 6.0))
	await Game.wait(0.6)

## The words go on; after a while the hands let go by themselves.
func _later(t: float) -> void:
	var a := _arm
	await Game.wait(t)
	if a == _arm and is_instance_valid(a):
		let_go()

func let_go() -> void:
	_to = 0.0
	Game.player.dip = 0.0
	Game.heat.pulse = 0.0

func _process(dt: float) -> void:
	if _arm == null or _who == null:
		return
	if get_tree().paused:
		return
	_k = move_toward(_k, _to, dt * (0.9 if _to > 0.5 else 1.5))
	_t += dt
	if _to == 0.0 and _k <= 0.0 or not _who.visible or Game.mode == "title":
		_who.give = {}
		if _stood and _who.stand_clip == "idle-listening":
			_who.stand_clip = "idle-subtle"
		_stood = false
		_who.close = _was_close
		_arm.queue_free()
		_arm = null
		Game.player.dip = 0.0
		return
	var cam := Game.player.cam
	var d := _who.global_position - Game.player.global_position
	d.y = 0.0
	d = d.normalized()
	var r := d.cross(Vector3.UP)
	var up := Vector3.UP
	var eye := cam.global_position
	var sh := eye + r * 0.20 - up * 0.25 - d * 0.04
	var e := smoothstep(0.0, 1.0, _k)
	if _what == "hold":
		var her := _who.eye_point()
		var mid := (eye + her) * 0.5
		mid = Vector3(mid.x, minf(eye.y, her.y) - 0.36 + sin(_t * 1.1) * 0.004, mid.z) + r * 0.04
		var low := eye + r * 0.26 - up * 0.72 + d * 0.16
		_arm.pose(sh, low.lerp(mid - d * 0.105, e), (d + up * 0.10).normalized(), (up - r * 0.25).normalized(), (r * 0.6 - up).normalized(), 0.08 + 0.13 * e, 0.10)
		var e2 := smoothstep(0.35, 1.0, _k)         # she takes a moment
		_who.give = {"L": {"at": mid + d * 0.080 + up * 0.066, "fwd": (-d - up * 0.16).normalized(), "palm": (-up - r * 0.1).normalized(), "k": e2}}
	else:
		var her := _who.eye_point()
		var s := smoothstep(0.7, 2.6, _t)
		var tip := (her + r * 0.150 - d * 0.075 - up * 0.01).lerp(her + r * 0.092 + d * 0.055 - up * 0.030, s)
		var way := (d * lerpf(0.55, 0.80, s) + up * lerpf(0.75, 0.50, s) - r * 0.42).normalized()
		var wr := tip - way * 0.165
		var low := eye + r * 0.34 - up * 0.70 + d * 0.15
		_arm.pose(sh, low.lerp(wr, e), way, (-r - d * 0.25).normalized(), (r * 0.8 - up).normalized(), 0.22 + 0.16 * s, 0.25)

class_name Woman
extends Node3D
## One of the six: body, outfit, face, eyes, voice and where she walks.
## Models face -Z, stand on y = 0, in metres (dev/people/build.py).

const BONES := {"hips": "Hip", "spine": "Waist", "chest": "Spine02", "neck": "NeckTwist01", "head": "Head",
	"armL": "L_Upperarm", "armR": "R_Upperarm", "foreL": "L_Forearm", "foreR": "R_Forearm", "handL": "L_Hand", "handR": "R_Hand",
	"thighL": "L_Thigh", "thighR": "R_Thigh", "shinL": "L_Calf", "shinR": "R_Calf", "footL": "L_Foot", "footR": "R_Foot", "toeL": "L_ToeBase", "toeR": "R_ToeBase"}
const ORDER := ["hips", "spine", "chest", "neck", "head", "armL", "armR", "foreL", "foreR", "handL", "handR", "thighL", "thighR", "shinL", "shinR", "footL", "footR", "toeL", "toeR"]
const AIMS := {"armL": ["armL", "foreL"], "armR": ["armR", "foreR"], "foreL": ["foreL", "handL"], "foreR": ["foreR", "handR"], "handL": ["foreL", "handL"], "handR": ["foreR", "handR"],
	"thighL": ["thighL", "shinL"], "thighR": ["thighR", "shinR"], "shinL": ["shinL", "footL"], "shinR": ["shinR", "footR"],
	"footL": ["footL", "toeL", "flat"], "footR": ["footR", "toeR", "flat"], "toeL": ["footL", "toeL", "flat"], "toeR": ["footR", "toeR", "flat"]}
## Faces: blend shape -> how much.
const FACES := {
	"calm": {"smile": 0.18, "smile_l": 0.05},
	"smile": {"smile": 0.62, "squint": 0.22, "wide": 0.1},
	"grin": {"smile": 0.95, "squint": 0.45, "brow_up_l": 0.15, "brow_up_r": 0.15, "v_wide": 0.16},
	"flirt": {"smile_l": 0.55, "smile": 0.38, "squint": 0.38, "brow_up_r": 0.34},
	"smirk": {"smile_sharp": 0.45, "smile_l": 0.6, "brow_up_l": 0.55, "squint": 0.2},
	"shy": {"smile": 0.5, "brow_in": 0.3, "squint": 0.12, "v_closed": 0.12},
	"soft": {"smile": 0.32, "brow_in": 0.28, "squint": 0.2},
	"sad": {"frown": 0.4, "brow_in": 0.65, "squint": 0.12},
	"surprised": {"brow_up_l": 0.75, "brow_up_r": 0.75, "wide": 0.55, "v_open": 0.14},
	"cross": {"brow_down": 0.6, "frown": 0.34, "squint": 0.24},
	"serious": {"brow_down": 0.18, "brow_in": 0.12},
	"laugh": {"smile": 1.0, "squint": 0.62, "v_wide": 0.34, "v_open": 0.24, "brow_up_l": 0.2, "brow_up_r": 0.2},
	"dreamy": {"smile": 0.36, "squint": 0.5, "v_open": 0.06, "brow_in": 0.12},
	"kiss": {"v_w": 0.55, "v_closed": 0.2, "blink_l": 1.0, "blink_r": 1.0, "smile": 0.15},
}
## What a face needs to look friendly at rest.
const BASE := {"freya": {"brow_in": 0.34, "brow_up_l": 0.16, "brow_up_r": 0.16}, "marisol": {"brow_in": 0.18, "brow_up_l": 0.10, "brow_up_r": 0.10}, "naomi": {"brow_in": 0.12}, "scarlett": {"brow_in": 0.10}, "isadora": {"brow_up_l": 0.05}}
const HEIGHT := {"marisol": 1.68, "freya": 1.76, "scarlett": 1.72, "naomi": 1.74, "isadora": 1.74, "bianca": 1.65}

const LAYER := 1 << 6             # only the women are lit by the player's face light
var id := ""
var skel: Skeleton3D
var motion: Motion
var outfit := "day"
var stand_clip := "idle-subtle"
var idles: Array = []            # talking: listens, talks with her hands
var face := "calm"
var look_at_me = null            # Vector3, Node3D or null
var shy_eyes := 0.0              # 1: glances away
var talking := false
var walk_path: Array[Vector3] = []
var speed := 0.0
var arrive := Callable()
var _pace := 1.15
var _target_yaw := 0.0
var _bone := {}
var _rest := {}
var _eyes: Array[int] = []
var _jaw := -1
var _heads: Array = []           # [mesh, {shape: index}]
var _skirts: Array = []          # [mesh, index of its "sit" shape]
var _sit := 0.0
var _shape := {}                 # shape -> now
var _blink := 0.0
var _next_blink := 2.0
var _hy := 0.0
var _hp := 0.0
var _ey := 0.0
var _ep := 0.0
var _dart := Vector2.ZERO
var _next_dart := 1.0
var _t := randf() * 100.0
var _nod := 0.0
var _parts := {}
var _next_idle := 5.0
var heel := 0.0
var close := false               # a close-up: everything at full detail
var held: Node3D

static func make(who: String, dress := "day") -> Woman:
	var w := Woman.new()
	w.id = who
	w.name = who
	w.outfit = dress
	return w

func _ready() -> void:
	var root: Node3D = (load("res://assets/m/%s.glb" % id) as PackedScene).instantiate()
	add_child(root)
	for a in root.find_children("*", "AnimationPlayer", true, false):
		a.free()
	skel = root.find_children("*", "Skeleton3D", true, false)[0]
	skel.reset_bone_poses()
	for j in BONES:
		_bone[j] = skel.find_bone(BONES[j])
		_rest[j] = skel.get_bone_global_rest(_bone[j]).origin
	_eyes = [skel.find_bone("L_Eye"), skel.find_bone("R_Eye")]
	_jaw = skel.find_bone("JawRoot")
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mi.layers |= LAYER
		_parts[str(mi.name)] = mi
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.extra_cull_margin = 0.6
		mi.lod_bias = 2.0
		for s in mi.mesh.get_surface_count():
			_dress(mi, s)
		if mi.mesh.get_blend_shape_count() > 0:
			var ids := {}
			for i in mi.mesh.get_blend_shape_count():
				ids[str(mi.mesh.get_blend_shape_name(i))] = i
			if ids.has("sit"):
				_skirts.append([mi, ids["sit"]])
			else:
				_heads.append([mi, ids])
	_fingers()
	motion = Motion.new()
	var leg := (_rest["thighL"] as Vector3).distance_to(_rest["shinL"]) + (_rest["shinL"] as Vector3).distance_to(_rest["footL"])
	motion.setup("human", _rest.duplicate(), AIMS, (_rest["footL"] as Vector3).y + leg + (_rest["hips"] as Vector3).y - (_rest["thighL"] as Vector3).y)
	motion.idle(stand_clip)
	wear(outfit)
	_target_yaw = rotation.y
	animate(0.0)

func wear(what: String) -> void:
	outfit = what
	for n: String in _parts:
		if n.begins_with("day_") or n.begins_with("eve_") or n.begins_with("swim_") or n.begins_with("body_"):
			(_parts[n] as Node3D).visible = n.begins_with(what + "_") or n.begins_with("body_" + what)

func _dress(mi: MeshInstance3D, s: int) -> void:
	var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
	if m == null:
		return
	m = m.duplicate()
	var part := str(mi.name)
	var n := (part + " " + m.resource_name).to_lower()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if "skin" in n or (part == "head"):
		m.metallic = 0.0
		m.metallic_texture = null
		m.metallic_specular = 0.36
		m.roughness_texture = null
		m.roughness = 0.50
		m.subsurf_scatter_enabled = true
		m.subsurf_scatter_strength = 0.16
		m.subsurf_scatter_skin_mode = true
		m.rim_enabled = true
		m.rim = 0.12
		m.rim_tint = 0.7
	elif part == "hair":
		m.metallic = 0.0
		m.metallic_texture = null
		m.roughness = 0.62
		m.metallic_specular = 0.35
		m.anisotropy_enabled = true
		m.anisotropy = 0.55
		m.backlight_enabled = true
		m.backlight = Color(0.16, 0.12, 0.09)
		# a solid core that keeps its depth (or the blur behind her would eat it), with the soft ends drawn over it
		var soft := m.duplicate() as BaseMaterial3D
		soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
		m.next_pass = soft
	elif part == "lash":
		m.metallic = 0.0
		m.metallic_texture = null
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic_specular = 0.1
	elif part == "eyes":
		m.metallic = 0.0
		m.roughness = 0.10
		m.metallic_specular = 0.45
	elif part == "teeth":
		m.metallic = 0.0
		m.metallic_texture = null
		m.roughness = 0.35
	else:
		m.metallic_texture = null
		m.metallic = 0.0
		if "satin" in n or "slip" in n or "gown" in n:
			m.roughness_texture = null
			m.roughness = 0.56
			m.anisotropy_enabled = true
			m.anisotropy = 0.5
			m.metallic_specular = 0.45
		m.rim_enabled = true
		m.rim = 0.10
		m.rim_tint = 0.6
	mi.set_surface_override_material(s, m)

## Relaxed fingers: curled a little, less towards the index.
func _fingers() -> void:
	for s in ["L", "R"]:
		var wrist := skel.get_bone_global_rest(skel.find_bone(s + "_Hand")).origin
		var a := skel.get_bone_global_rest(skel.find_bone(s + "_Index1")).origin
		var b := skel.get_bone_global_rest(skel.find_bone(s + "_Pinky1")).origin
		var fwd := ((a + b) * 0.5 - wrist).normalized()
		var across := (a - b)
		across = (across - fwd * across.dot(fwd)).normalized()
		var palm := across.cross(fwd) if s == "R" else fwd.cross(across)
		var axis := fwd.cross(palm).normalized()
		var k := {"Index": 0.16, "Mid": 0.26, "Ring": 0.34, "Pinky": 0.38}
		for f in k:
			for i in [1, 2, 3]:
				var bi := skel.find_bone("%s_%s%d" % [s, f, i])
				if bi >= 0:
					skel.set_bone_pose_rotation(bi, skel.get_bone_rest(bi).basis.get_rotation_quaternion() * Quaternion(axis, k[f] * (0.75 if i == 1 else 1.0)))

# ----------------------------------------------------------------- moving
func stand(clip: String) -> void:
	stand_clip = clip if clip != "" else "idle-subtle"

func act(clip: String, o := {}) -> void:
	motion.act(clip, o)

const UPPER := ["spine", "chest", "neck", "head", "armL", "armR", "foreL", "foreR", "handL", "handR"]
func gesture(clip: String) -> void:
	if motion.has(clip) and motion.acting() == "":
		motion.act(clip, {"only": UPPER, "in": 0.35, "out": 0.5, "weight": 0.85})

func go(path: Array[Vector3], then := Callable(), pace := 1.15) -> void:
	walk_path = path
	arrive = then
	_pace = pace

func face_to(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		_target_yaw = atan2(-d.x, -d.z)

func set_yaw(y: float) -> void:
	_target_yaw = y

func jump_to(p: Vector3, yaw: float, clip := "") -> void:
	walk_path = []
	speed = 0.0
	global_position = p
	rotation.y = yaw
	_target_yaw = yaw
	stand(clip)
	motion.blend_now()

func _steer(dt: float) -> void:
	var want := 0.0
	if not walk_path.is_empty():
		var d := walk_path[0] - global_position
		d.y = 0.0
		if d.length() < 0.35:
			walk_path.pop_front()
			if walk_path.is_empty() and arrive.is_valid():
				var c := arrive
				arrive = Callable()
				c.call()
		else:
			_target_yaw = atan2(-d.x, -d.z)
			want = _pace
			var me := Game.player as Node3D if "player" in Game else null
			if me:                    # don't walk through you
				var q := me.global_position - global_position
				q.y = 0.0
				if q.length() < 0.95 and q.normalized().dot(d.normalized()) > 0.4:
					want = 0.0
			var off := absf(wrapf(_target_yaw - rotation.y, -PI, PI))
			want *= clampf(1.3 - off, 0.15, 1.0)
	speed = move_toward(speed, want, dt * 2.2)
	rotation.y = lerp_angle(rotation.y, _target_yaw, 1.0 - exp(-dt * (4.5 if want > 0.0 else 3.2)))
	if speed > 0.02:
		global_position += -global_basis.z * speed * dt
		global_position.y = lerpf(global_position.y, _floor(global_position), 1.0 - exp(-dt * 12.0))

func _floor(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p - Vector3(0, 1.6, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r["position"].y if not r.is_empty() else p.y

# --------------------------------------------------------------- each frame
var _owed := 0.0
var _skip := randi() % 3
func _process(dt: float) -> void:
	_steer(dt)
	_owed += dt
	var cam := get_viewport().get_camera_3d()
	if cam and not close:
		var d := cam.global_position.distance_to(global_position)
		_skip += 1
		if d > 130.0 or (d > 30.0 and _skip % 3 != 0) or (d > 15.0 and _skip % 2 != 0):
			return
	animate(minf(_owed, 0.1))
	_owed = 0.0

func animate(dt: float) -> void:
	_t += dt
	if speed > 0.12:
		motion.go(["walk-female", "jog"] if id != "marisol" else ["walk-happy", "jog"], speed)
	else:
		motion.idle(stand_clip)
	_gaze(dt)
	var br := sin(_t * 1.35) * 0.012
	motion.twist["chest"] = Quaternion(Vector3.RIGHT, br)
	# the clips were made for a broader body: arms in, legs together
	if not stand_clip.begins_with("sit") and not stand_clip.begins_with("medit"):
		_easy = lerpf(_easy, 0.35 if speed > 0.12 or stand_clip.begins_with("dance") or stand_clip in ["guitar-playing", "idle-rail"] else 1.0, 1.0 - exp(-dt * 4.0))
	else:
		_easy = lerpf(_easy, 0.0, 1.0 - exp(-dt * 4.0))
	for side in [["L", 1.0], ["R", -1.0]]:
		motion.twist["arm" + side[0]] = Quaternion(Vector3.FORWARD, -0.15 * side[1] * _easy)
		motion.twist["fore" + side[0]] = Quaternion(Vector3.FORWARD, 0.10 * side[1] * _easy)
		motion.twist["thigh" + side[0]] = Quaternion(Vector3.FORWARD, -0.12 * side[1] * _easy)
		motion.twist["foot" + side[0]] = Quaternion(Vector3.FORWARD, 0.10 * side[1] * _easy)
	# sitting: knees together, and the skirt falls over the lap (dev/people/drape.py uses the same turns)
	_sit = lerpf(_sit, 1.0 if stand_clip.begins_with("sitting") and speed <= 0.12 else 0.0, 1.0 - exp(-dt * 5.0) if dt > 0.0 else 1.0)
	motion.twist["thighL"] = Quaternion(Vector3.UP, -0.26 * _sit) * (motion.twist["thighL"] as Quaternion)
	motion.twist["thighR"] = Quaternion(Vector3.UP, 0.17 * _sit) * (motion.twist["thighR"] as Quaternion)
	for d in _skirts:
		(d[0] as MeshInstance3D).set_blend_shape_value(d[1], _sit)
	motion.step(dt)
	for j in ORDER:
		var x: Transform3D = motion.x[j]
		skel.set_bone_global_pose(_bone[j], x * skel.get_bone_global_rest(_bone[j]))
	_face(dt)

func eye_point() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_eyes[0]).origin.lerp(skel.get_bone_global_pose(_eyes[1]).origin, 0.5)

func head_point() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_bone["head"]).origin

func _gaze(dt: float) -> void:
	var yaw := 0.0
	var pitch := 0.0
	var goal = null
	if look_at_me is Vector3:
		goal = look_at_me
	elif look_at_me is Node3D and is_instance_valid(look_at_me):
		goal = (look_at_me as Node3D).global_position
	if goal != null:
		var from: Vector3 = global_position + global_basis.y * (HEIGHT.get(id, 1.7) - 0.11 if not stand_clip.begins_with("sit") else 1.1)
		if motion.x.has("head"):
			from = global_transform * ((motion.x["head"] as Transform3D) * ((_rest["head"] as Vector3) + Vector3(0, 0.07, -0.05)))
		var d: Vector3 = global_basis.inverse() * ((goal as Vector3) - from)
		yaw = atan2(-d.x, -d.z)
		pitch = atan2(d.y, Vector2(d.x, d.z).length())
		if absf(yaw) > 2.0:
			yaw = 0.0
			pitch = 0.0
	_next_dart -= dt
	if _next_dart <= 0.0:              # eyes never rest completely
		_next_dart = randf_range(0.5, 2.4)
		_dart = Vector2(randf_range(-0.035, 0.035), randf_range(-0.02, 0.02))
		if randf() < shy_eyes * 0.6:
			_dart = Vector2([-0.4, 0.4][randi() % 2], -0.24)
			_next_dart = randf_range(0.6, 1.4)
	var hy := clampf(yaw, -1.15, 1.15) * 0.86
	var hp := clampf(pitch, -0.5, 0.5) * 0.8
	var k := 1.0 - exp(-dt * 4.2)
	_hy = lerpf(_hy, hy, k)
	_hp = lerpf(_hp, hp, k)
	_nod = lerpf(_nod, 0.0, 1.0 - exp(-dt * 5.0))
	var tilt := sin(_t * 0.43) * 0.03 + (0.09 if face in ["flirt", "dreamy", "soft", "shy"] else 0.0)
	if talking:
		_hp += sin(_t * 3.1) * 0.0022 * 60.0 * dt
		tilt += sin(_t * 1.27) * 0.035
	# the clip already turns the head; take back what it turned, then look
	motion.twist = {}
	var cur := _hy
	motion.twist["neck"] = Quaternion(Vector3.UP, cur * 0.38) * Quaternion(Vector3.RIGHT, (_hp + _nod) * 0.35)
	motion.twist["head"] = Quaternion(Vector3.UP, cur * 0.62) * Quaternion(Vector3.RIGHT, (_hp + _nod) * 0.65) * Quaternion(Vector3.BACK, tilt)
	if goal != null and motion.x.has("head"):
		# what is left for the eyes
		var from2: Vector3 = global_transform * ((motion.x["head"] as Transform3D) * ((_rest["head"] as Vector3) + Vector3(0, 0.07, -0.08)))
		var hb: Basis = global_basis.orthonormalized() * (motion.x["head"] as Transform3D).basis
		var d2: Vector3 = hb.inverse() * ((goal as Vector3) - from2)
		_ey = lerpf(_ey, clampf(atan2(-d2.x, -d2.z), -0.5, 0.5) + _dart.x, 1.0 - exp(-dt * 22.0))
		_ep = lerpf(_ep, clampf(atan2(d2.y, Vector2(d2.x, d2.z).length()), -0.34, 0.30) + _dart.y, 1.0 - exp(-dt * 22.0))
	else:
		_ey = lerpf(_ey, _dart.x * 3.0, 1.0 - exp(-dt * 12.0))
		_ep = lerpf(_ep, _dart.y * 2.0, 1.0 - exp(-dt * 12.0))

func nod(k := 0.16) -> void:
	_nod = -k

func _face(dt: float) -> void:
	var want: Dictionary = (FACES.get(face, FACES["calm"]) as Dictionary).duplicate()
	if face != "cross":
		for s in BASE.get(id, {}):
			want[s] = want.get(s, 0.0) + BASE[id][s]
	var jaw := 0.0
	if talking:
		var m: Vector4 = Voice.mouth()       # open, wide, round, hiss
		var damp := 1.0 - 0.5 * clampf(m.x * 1.4, 0.0, 1.0)
		for s in ["smile", "smile_l", "smile_sharp", "v_open", "v_wide", "v_closed", "frown"]:
			if want.has(s):
				want[s] = float(want[s]) * damp
		want["v_open"] = want.get("v_open", 0.0) + m.x * 0.62
		want["v_wide"] = want.get("v_wide", 0.0) + m.y * 0.5
		want["v_o"] = want.get("v_o", 0.0) + m.z * 0.55
		want["v_w"] = want.get("v_w", 0.0) + m.z * 0.22
		want["v_ch"] = want.get("v_ch", 0.0) + m.w * 0.35
		jaw = m.x * 0.19
		want["brow_up_l"] = want.get("brow_up_l", 0.0) + maxf(0.0, sin(_t * 1.9)) * 0.14
		want["brow_up_r"] = want.get("brow_up_r", 0.0) + maxf(0.0, sin(_t * 1.9)) * 0.14
	jaw += float(want.get("v_open", 0.0)) * 0.06
	_next_blink -= dt
	if _next_blink <= 0.0:
		_next_blink = randf_range(1.8, 5.5) if randf() > 0.15 else 0.22
		_blink = 1.0
	_blink = maxf(0.0, _blink - dt * 7.5)
	var lid := sin(clampf(_blink, 0.0, 1.0) * PI)
	want["blink_l"] = maxf(want.get("blink_l", 0.0), maxf(lid, clampf(-_ep * 1.1, 0.0, 0.4)))
	want["blink_r"] = maxf(want.get("blink_r", 0.0), maxf(lid, clampf(-_ep * 1.1, 0.0, 0.4)))
	for s in want:
		if not _shape.has(s):
			_shape[s] = 0.0
	for s in _shape:
		var to := clampf(want.get(s, 0.0), 0.0, 1.0)
		var r := 26.0 if s.begins_with("v_") else (60.0 if s.begins_with("blink") and face != "kiss" else 5.0)
		_shape[s] = lerpf(_shape[s], to, 1.0 - exp(-dt * r)) if dt > 0.0 else to
	for h in _heads:
		for s in _shape:
			if h[1].has(s):
				(h[0] as MeshInstance3D).set_blend_shape_value(h[1][s], _shape[s])
	_jaw_now = lerpf(_jaw_now, jaw, 1.0 - exp(-dt * 24.0))
	if _jaw >= 0:
		skel.set_bone_pose_rotation(_jaw, skel.get_bone_rest(_jaw).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -_jaw_now))
	for e in _eyes:
		skel.set_bone_pose_rotation(e, skel.get_bone_rest(e).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, _ey) * Quaternion(Vector3.RIGHT, _ep))
var _jaw_now := 0.0
var _easy := 1.0

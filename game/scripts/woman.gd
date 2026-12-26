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
var features: Face               # what her face does
var _skirts: Array = []          # [mesh, index of its "sit" shape]
var _sit := 0.0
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
var laps: Array = []             # [a, b]: swims to and fro between them
var wet := 0.0                   # 1: just out of the water
var swimming := false
var reach := 0.0                 # can be talked to from further off (in the pool, you on the edge)
var _wants := ""                 # what she'll have on as soon as nobody is looking
var _mats: Array = []            # [material, what, roughness, colour, specular]
var _wet_now := -1.0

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
	var heads := []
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
				heads.append([mi, ids])
	features = Face.new(id, heads)
	_fingers()
	motion = Motion.new()
	var leg := (_rest["thighL"] as Vector3).distance_to(_rest["shinL"]) + (_rest["shinL"] as Vector3).distance_to(_rest["footL"])
	motion.setup("human", _rest.duplicate(), AIMS, (_rest["footL"] as Vector3).y + leg + (_rest["hips"] as Vector3).y - (_rest["thighL"] as Vector3).y)
	motion.idle(stand_clip)
	wear(outfit)
	_target_yaw = rotation.y
	animate(0.0)

## She changes where you can't see her. `now`: at once (a cut, or the place was empty).
func change(what: String, now := false) -> void:
	if what == outfit:
		_wants = ""
	elif now or not _seen():
		wear(what)
	else:
		_wants = what

func _seen() -> bool:
	var cam := get_viewport().get_camera_3d()
	return visible and cam != null and cam.global_position.distance_to(global_position) < 45.0 and (cam.is_position_in_frustum(global_position + Vector3(0, 0.9, 0)) or cam.global_position.distance_to(global_position) < 4.0)

func wear(what: String) -> void:
	outfit = what
	_wants = ""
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
		m.rim = 0.03            # more draws a pale line along the jaw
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
	var what := "skin" if ("skin" in n or part == "head") else ("hair" if part == "hair" else ("cloth" if part.begins_with("swim_") else ""))
	if what != "":
		_mats.append([m, what, m.roughness, m.albedo_color, m.metallic_specular])
		if m.next_pass is BaseMaterial3D:
			_mats.append([m.next_pass, what, m.roughness, m.albedo_color, m.metallic_specular])

## Fresh out of the water: skin shines, hair is dark and heavy.
func _soak(dt: float) -> void:
	var w: World = World.me
	var body := body_point()
	var lvl := w.water(body + Vector3(0, 0.2, 0)) if w and w.heights.size() else -INF
	if lvl > -100.0 and body.y < lvl + 0.12:
		wet = minf(1.0, wet + dt * 1.5)
	else:
		wet = maxf(0.0, wet - dt / 150.0)
	if absf(wet - _wet_now) < 0.02:
		return
	_wet_now = wet
	for q in _mats:
		var m: BaseMaterial3D = q[0]
		match q[1]:
			"skin":
				m.roughness = lerpf(q[2], 0.27, wet)
				m.metallic_specular = lerpf(q[4], 0.55, wet)
			"hair":
				m.roughness = lerpf(q[2], 0.34, wet)
				m.albedo_color = (q[3] as Color) * Color(lerpf(1.0, 0.55, wet), lerpf(1.0, 0.55, wet), lerpf(1.0, 0.58, wet), 1.0)
			"cloth":
				m.roughness = lerpf(q[2], 0.42, wet)
				m.albedo_color = (q[3] as Color) * Color(lerpf(1.0, 0.8, wet), lerpf(1.0, 0.8, wet), lerpf(1.0, 0.82, wet), 1.0)

func body_point() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_bone["hips"]).origin

func afloat() -> bool:
	return swimming or stand_clip.begins_with("float") or stand_clip.begins_with("edge") or stand_clip.begins_with("swim") or stand_clip == "water-stand"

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
## Poses that were made for these bodies (dev/anim/poses.py) or that lie in the water: nothing is corrected.
const LAID := ["sun-", "lean-", "hug-", "float-", "edge-", "sit-", "hip-", "swim-", "sleeping", "water-", "sunscreen"]
func laid(clip := stand_clip) -> bool:
	for b in LAID:
		if clip.begins_with(b):
			return true
	return false

func stand(clip: String) -> void:
	stand_clip = clip if clip != "" else "idle-subtle"

func act(clip: String, o := {}) -> void:
	motion.act(clip, o)

## How each of them stands when nothing else is asked of her, walks, and what she does with her hands now and then.
const WAYS := {
	"marisol": {"stand": ["hip-behind", "hip-stand", "idle-subtle", "hip-easy"], "every": 9.0, "walk": "walk-happy", "pace": 1.12, "now": ["hair", "idle-shakeoff"]},
	"freya": {"stand": ["hip-clasp", "hip-elbow", "idle-subtle"], "every": 12.0, "walk": "walk-female", "pace": 1.06, "now": ["idle-talking"]},
	"scarlett": {"stand": ["idle-foldarms", "hip-easy", "hip-stand"], "every": 20.0, "walk": "walk-relaxed", "pace": 0.92, "now": ["hair"]},
	"naomi": {"stand": ["hip-easy", "hip-elbow", "hip-stand"], "every": 18.0, "walk": "walk-female", "pace": 0.86, "now": ["hair"]},
	"isadora": {"stand": ["hip-stand", "hip-clasp", "idle-foldarms"], "every": 16.0, "walk": "walk-female", "pace": 0.98, "now": []},
	"bianca": {"stand": ["hip-behind", "hip-stand", "hip-easy", "idle-a"], "every": 6.5, "walk": "walk-happy", "pace": 1.16, "now": ["hair", "idle-shakeoff"]},
}
var _way := ""
var _way_left := 0.0
var _now_left := randf_range(12.0, 50.0)
func _own_way(dt: float) -> String:
	var ways: Dictionary = WAYS.get(id, {})
	if ways.is_empty():
		return "idle-subtle"
	_way_left -= dt
	if _way == "" or (_way_left <= 0.0 and motion.acting() == ""):
		var list: Array = ways["stand"].filter(func(c: String) -> bool: return c != _way and motion.has(c))
		_way = ways["stand"][0] if _way == "" or randf() < 0.3 and _way != ways["stand"][0] else list.pick_random()      # the first one is what you know her by
		_way_left = float(ways["every"]) * randf_range(0.7, 1.5)
	_now_left -= dt
	if _now_left <= 0.0 and not talking and motion.acting() == "":
		_now_left = randf_range(25.0, 70.0)
		if not ways["now"].is_empty():
			motion.act((ways["now"] as Array).pick_random(), {"only": UPPER, "in": 0.5, "out": 0.6, "weight": 0.95})
	return _way

const UPPER := ["spine", "chest", "neck", "head", "armL", "armR", "foreL", "foreR", "handL", "handR"]
func gesture(clip: String) -> void:
	if motion.has(clip) and motion.acting() == "":
		motion.act(clip, {"only": UPPER, "in": 0.35, "out": 0.5, "weight": 0.85})

func go(path: Array[Vector3], then := Callable(), pace := 1.15) -> void:
	walk_path = path
	arrive = then
	_pace = pace * float(WAYS.get(id, {"pace": 1.0})["pace"])

func face_to(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		_target_yaw = atan2(-d.x, -d.z)

func set_yaw(y: float) -> void:
	_target_yaw = y

func jump_to(p: Vector3, yaw: float, clip := "") -> void:
	walk_path = []
	laps = []
	swimming = false
	speed = 0.0
	global_position = p
	rotation.y = yaw
	_target_yaw = yaw
	stand(clip)
	motion.blend_now()

func _steer(dt: float) -> void:
	var want := 0.0
	if walk_path.is_empty() and laps.size() == 2 and look_at_me == null:
		var a: Vector3 = laps[0]
		var b: Vector3 = laps[1]
		walk_path.append(b if global_position.distance_to(a) < global_position.distance_to(b) else a)
	elif look_at_me != null and laps.size() == 2:
		walk_path.clear()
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
			want = _pace if not swimming else (0.95 if laps.size() == 2 else 0.8)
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
	if speed > 0.02 or swimming:
		global_position += -global_basis.z * speed * dt
		var ground := _floor(global_position)
		var lvl := World.me.water(global_position + Vector3(0, 1.0, 0)) if World.me and World.me.heights.size() else -INF
		if lvl < -100.0:
			lvl = World.me.water(global_position + Vector3(0, 0.1, 0)) if World.me and World.me.heights.size() else -INF
		swimming = lvl > -100.0 and lvl - ground > (1.05 if swimming else 1.2)
		if swimming:                     # hips under the surface; upright, the shoulders
			ground = maxf(ground, lvl - (0.99 if speed > 0.12 else 1.30) * HEIGHT.get(id, 1.7) / 1.69)
		elif lvl - ground > 0.45:
			speed = minf(speed, 0.8)
		global_position.y = lerpf(global_position.y, ground, 1.0 - exp(-dt * (3.0 if swimming else 12.0)))

func _floor(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p - Vector3(0, 1.6 if not swimming else 3.5, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r["position"].y if not r.is_empty() else p.y

# --------------------------------------------------------------- each frame
var _owed := 0.0
var _skip := randi() % 3
func _process(dt: float) -> void:
	_steer(dt)
	_soak(dt)
	if _wants != "" and not _seen():
		wear(_wants)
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
	if swimming and speed > 0.12:
		motion.idle("swim-2" if id in ["marisol", "isadora", "bianca"] else "swim-fwd", clampf(speed / 0.95, 0.6, 1.2))
	elif swimming:
		motion.idle("swim-idle")
	elif speed > 0.12:
		motion.go([WAYS.get(id, {"walk": "walk-female"})["walk"], "jog"], speed)
	elif stand_clip == "idle-subtle":
		motion.idle(_own_way(dt))
	else:
		motion.idle(stand_clip if stand_clip != "sitting-idle" or not talking else "sitting-talking")
	_gaze(dt)
	var br := sin(_t * 1.35) * 0.012
	motion.twist["chest"] = Quaternion(Vector3.RIGHT, br)
	# the clips were made for a broader body: arms in, legs together
	if not ((laid(motion.clip) or swimming) and speed <= 0.12) and not swimming and not stand_clip.begins_with("sit") and not stand_clip.begins_with("medit"):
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

## Lying, sitting or in the water: she turns her head, not her body.
func fixed() -> bool:
	return speed < 0.1 and (stand_clip.begins_with("sit") or stand_clip == "meditate" or (laid() and not stand_clip.begins_with("hip-") and stand_clip not in ["water-stand", "sunscreen", "swim-idle"]))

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
		var fr := global_basis
		if laid() and speed <= 0.12 and motion.x.has("chest"):      # lying or leaning: from where her chest faces
			fr = (global_basis * (motion.x["chest"] as Transform3D).basis).orthonormalized()
		var d: Vector3 = fr.inverse() * ((goal as Vector3) - from)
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
		tilt += sin(_t * 1.27) * 0.035
	# the clip already turns the head; take back what it turned, then look
	motion.twist = {}
	var cur := _hy + features.look.x * 0.45
	var up := _hp + _nod + features.look.y * 0.4 - features.nod - features.beat * 0.16
	tilt += features.tilt
	motion.twist["neck"] = Quaternion(Vector3.UP, cur * 0.38) * Quaternion(Vector3.RIGHT, up * 0.35)
	motion.twist["head"] = Quaternion(Vector3.UP, cur * 0.62) * Quaternion(Vector3.RIGHT, up * 0.65) * Quaternion(Vector3.BACK, tilt)
	if goal != null and motion.x.has("head"):
		# what is left for the eyes
		var from2: Vector3 = global_transform * ((motion.x["head"] as Transform3D) * ((_rest["head"] as Vector3) + Vector3(0, 0.07, -0.08)))
		var hb: Basis = global_basis.orthonormalized() * (motion.x["head"] as Transform3D).basis
		var d2: Vector3 = hb.inverse() * ((goal as Vector3) - from2)
		_ey = lerpf(_ey, clampf(atan2(-d2.x, -d2.z), -0.5, 0.5) * (1.0 - minf(1.0, features.look.length() * 5.0)) + _dart.x + features.look.x, 1.0 - exp(-dt * 22.0))
		_ep = lerpf(_ep, clampf(atan2(d2.y, Vector2(d2.x, d2.z).length()), -0.34, 0.30) * (1.0 - minf(1.0, features.look.length() * 5.0)) + _dart.y + features.look.y, 1.0 - exp(-dt * 22.0))
	else:
		_ey = lerpf(_ey, _dart.x * 3.0, 1.0 - exp(-dt * 12.0))
		_ep = lerpf(_ep, _dart.y * 2.0, 1.0 - exp(-dt * 12.0))

func react(what: String) -> void:
	features.react(what)

func nod(k := 0.16) -> void:
	_nod = -k

func _face(dt: float) -> void:
	features.step(dt, face, talking, look_at_me != null, clampf(-_ep * 1.1, 0.0, 0.4))
	if _jaw >= 0:
		skel.set_bone_pose_rotation(_jaw, skel.get_bone_rest(_jaw).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -features.jaw))
	for e in _eyes:
		skel.set_bone_pose_rotation(e, skel.get_bone_rest(e).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, _ey) * Quaternion(Vector3.RIGHT, _ep))
var _easy := 1.0

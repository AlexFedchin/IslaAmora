class_name Woman
extends Node3D
## One of the six: body, outfit, face, eyes, voice and where she walks.
## Models face -Z, stand on y = 0, in metres (dev/people/build.py).

const BONES := {"hips": "Hip", "spine": "Waist", "mid": "Spine01", "clavL": "L_Clavicle", "clavR": "R_Clavicle", "chest": "Spine02", "neck": "NeckTwist01", "head": "Head",
	"armL": "L_Upperarm", "armR": "R_Upperarm", "foreL": "L_Forearm", "foreR": "R_Forearm", "handL": "L_Hand", "handR": "R_Hand",
	"thighL": "L_Thigh", "thighR": "R_Thigh", "shinL": "L_Calf", "shinR": "R_Calf", "footL": "L_Foot", "footR": "R_Foot", "toeL": "L_ToeBase", "toeR": "R_ToeBase"}
const ORDER := ["hips", "spine", "mid", "chest", "neck", "head", "clavL", "clavR", "armL", "armR", "foreL", "foreR", "handL", "handR", "thighL", "thighR", "shinL", "shinR", "footL", "footR", "toeL", "toeR"]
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
var bust: Soft
var _target_yaw := 0.0
var _bone := {}
var _rest := {}
var _eyes: Array[int] = []
var _jaw := -1
var features: Face               # what her face does
var _skirts: Array = []          # [mesh, index of its "sit" shape]
var _tucks: Array = []           # [mesh, its shapes for both knees up, the left one, the right one] (swimsuit, dev/people/swim.py)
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
		if mi.name == "teeth":
			mi.mesh = _mouth(mi.mesh)
		for s in mi.mesh.get_surface_count():
			_dress(mi, s)
		if mi.mesh.get_blend_shape_count() > 0:
			var ids := {}
			for i in mi.mesh.get_blend_shape_count():
				ids[str(mi.mesh.get_blend_shape_name(i))] = i
			if ids.has("sit"):
				_skirts.append([mi, ids["sit"]])
			elif ids.has("tuck"):
				_tucks.append([mi, ids["tuck"], ids["tuckL"], ids["tuckR"]])
			else:
				heads.append([mi, ids])
	features = Face.new(id, heads)
	_fingers()
	bust = Soft.new(skel)
	motion = Motion.new()
	var leg := (_rest["thighL"] as Vector3).distance_to(_rest["shinL"]) + (_rest["shinL"] as Vector3).distance_to(_rest["footL"])
	motion.setup("human", _rest.duplicate(), AIMS, (_rest["footL"] as Vector3).y + leg + (_rest["hips"] as Vector3).y - (_rest["thighL"] as Vector3).y)
	motion.own = id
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

## Put-up hair that shone blue and came in grey and black strips: drawn by hair.gdshader, in this colour. The others keep what they came with.
const HAIR := {"bianca": {"own": Color(0.022, 0.015, 0.013), "shine": Color(0.80, 0.74, 0.70), "round": 0.25}, "isadora": {"own": Color(0.040, 0.027, 0.022), "even": 0.95}}
var _hairs: Array[ShaderMaterial] = []
func _dress(mi: MeshInstance3D, s: int) -> void:
	var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
	if m == null:
		return
	m = m.duplicate()
	var part := str(mi.name)
	if part == "eyes":
		mi.set_surface_override_material(s, _eye(m))
		return
	if part == "brows":             # hair, on a mesh of its own that goes with the forehead
		part = "hair"
	var n := (part + " " + m.resource_name).to_lower()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if id == "naomi" and m.resource_name == "day_lining":      # deeper under the dress: in many poses it came through and looked like holes
		m.grow = true
		m.grow_amount = -0.014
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
		if part == "body_swim":            # the shade next to hems and strings (dev/people/swim.py)
			m.vertex_color_use_as_albedo = true
	elif part == "hair" and HAIR.has(id) and not "angled" in n:           # (that one is the brows)
		var core := ShaderMaterial.new()
		core.shader = load("res://shaders/hair.gdshader")
		var ends := ShaderMaterial.new()
		ends.shader = load("res://shaders/hair_soft.gdshader")
		var h: Dictionary = HAIR.get(id, {})
		for q: ShaderMaterial in [core, ends]:
			q.set_shader_parameter("albedo", m.albedo_texture)
			q.set_shader_parameter("tint", m.albedo_color)
			q.set_shader_parameter("own", h.get("own", Color(0.05, 0.035, 0.028)))
			q.set_shader_parameter("even", h.get("even", 0.0))
			q.set_shader_parameter("shine", h.get("shine", Color(0.9, 0.75, 0.6)))
			q.set_shader_parameter("flat_", 1.0 if "scalp" in n or "cap" in n else 0.0)
			_hairs.append(q)
		core.next_pass = ends
		mi.set_surface_override_material(s, core)
		return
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
	elif part == "teeth":
		var pink := "tongue" in n or n.ends_with(" mouth")
		var t := ShaderMaterial.new()
		t.shader = load("res://shaders/mouth.gdshader")
		t.set_shader_parameter("albedo", m.albedo_texture)
		t.set_shader_parameter("tint", m.albedo_color * (Color(0.62, 0.40, 0.36) if pink else Color(1.0, 0.96, 0.90)))
		t.set_shader_parameter("sun", 0.02 if pink else 0.12)
		t.set_shader_parameter("wet", 0.15 if pink else 0.35)
		mi.set_surface_override_material(s, t)
		return
	else:
		m.metallic_texture = null
		m.metallic = 0.0 if not "swim_metal" in n else 1.0
		if "satin" in n or "slip" in n or "gown" in n:
			m.roughness_texture = null
			m.roughness = 0.56
			m.anisotropy_enabled = true
			m.anisotropy = 0.5
			m.metallic_specular = 0.45
		m.rim_enabled = true
		m.rim = 0.10
		m.rim_tint = 0.6
		if id == "scarlett" and part.begins_with("day_"):           # black, but cloth and leather, not a hole in the picture
			m.albedo_color = m.albedo_color * Color(1.9, 1.9, 2.0)
			m.rim = 0.35
			m.grow = true                                           # the dress stays under the jacket when she bends
			m.grow_amount = -0.005 if part == "day_slip" else 0.007
	mi.set_surface_override_material(s, m)
	var what := "skin" if ("skin" in n or part == "head") else ("hair" if part == "hair" else ("cloth" if part.begins_with("swim_") else ""))
	if what != "":
		_mats.append([m, what, m.roughness, m.albedo_color, m.metallic_specular])
		if m.next_pass is BaseMaterial3D:
			_mats.append([m.next_pass, what, m.roughness, m.albedo_color, m.metallic_specular])

## The teeth with the shadow of the lips and cheeks painted in: the further back and the lower, the darker. Lit evenly, the side ones look like fangs.
static var _mouths := {}
func _mouth(from: ArrayMesh) -> ArrayMesh:
	if _mouths.has(id):
		return _mouths[id]
	var out := ArrayMesh.new()
	for s in from.get_surface_count():
		var arr := from.surface_get_arrays(s)
		var mat := from.surface_get_material(s)
		var n := mat.resource_name.to_lower()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var box := AABB(v[0], Vector3.ZERO)
		for q in v:
			box = box.expand(q)
		var c := PackedColorArray()
		c.resize(v.size())
		for i in v.size():
			var k := 1.0 - 0.88 * smoothstep(0.007, 0.024, v[i].z - box.position.z)      # she faces -z
			if "lower" in n or n.ends_with("teeth") and not "upper" in n and v[i].y < box.position.y + box.size.y * 0.35:
				k *= 0.45
			c[i] = Color(k, k, k)
		arr[Mesh.ARRAY_COLOR] = c
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, from.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(s, mat)
	_mouths[id] = out
	return out

## Where the iris is in each one's picture: its middle, radius, the pupil's share; "two": both eyes side by side.
const EYES := {
	"bianca": {"shine": 0.16},
	"scarlett": {"two": true, "middle": Vector2(0.249, 0.74), "iris": 0.060, "pupil": 0.40},
	"isadora": {"two": true, "middle": Vector2(0.25, 0.75), "iris": 0.108, "pupil": 0.38, "grow": 1.0, "shine": 0.16},
	"naomi": {"iris": 0.122, "pupil": 0.38, "colour": Color(0.80, 0.52, 0.32)},          # painted in grey: hers are brown
}
func _eye(m: BaseMaterial3D) -> ShaderMaterial:
	var e := ShaderMaterial.new()
	e.shader = load("res://shaders/eye.gdshader")
	e.set_shader_parameter("albedo", m.albedo_texture)
	for k in EYES.get(id, {}):
		e.set_shader_parameter(k, EYES[id][k])
	return e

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
	for q in _hairs:
		q.set_shader_parameter("wet", wet)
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

## Fingers. No clip moves them, so each clip has a way of holding them, and they never keep quite still.
## A grip: how far index, middle, ring and little finger curl (radians in each joint), and the thumb across the palm.
const GRIPS := {
	"easy": [0.16, 0.26, 0.34, 0.38, 0.0],
	"soft": [0.07, 0.20, 0.30, 0.22, 0.10],         # the index a little out: walking, gesturing
	"flat": [0.03, 0.05, 0.07, 0.10, 0.0],          # on sand, a rim, a cushion
	"waist": [0.20, 0.24, 0.28, 0.32, 0.15],        # on her hip, round an arm, on a knee
	"clasp": [0.42, 0.50, 0.55, 0.55, 0.30],        # one hand in the other
	"keys": [0.34, 0.38, 0.38, 0.36, 0.0],
}
## clip (hip-stand2 counts as hip-stand) -> grips of the left and the right hand
const HANDS := {"walk": ["soft", "soft"], "hip-stand": ["soft", "waist"], "hip-easy": ["soft", "soft"], "hip-clasp": ["clasp", "clasp"], "hip-behind": ["clasp", "clasp"], "hip-elbow": ["soft", "waist"],
	"sun-back": ["easy", "easy"], "sun-recline": ["waist", "flat"], "sun-front": ["flat", "flat"], "sun-side": ["flat", "waist"], "lean-hands": ["flat", "flat"], "hug-knees": ["waist", "waist"],
	"edge-arms": ["flat", "flat"], "sit-rim": ["flat", "flat"], "sitting-piano": ["keys", "keys"], "water-stand": ["flat", "flat"], "float-back": ["soft", "soft"], "sunscreen": ["soft", "waist"], "hair": ["", "waist"]}
var _digits: Array = []          # [bone, its rest turn, axis, finger 0..4, side 0..1, joint 1..3]
var _squeeze := [0.0, 0.0]       # more than that: round the neck of a guitar
var _curl := [PackedFloat32Array([0.16, 0.26, 0.34, 0.38, 0.0]), PackedFloat32Array([0.16, 0.26, 0.34, 0.38, 0.0])]
func _fingers(grip := 0.0, right := 0.0) -> void:
	_squeeze = [grip, right]
	if _digits.is_empty():
		for i in 2:
			var s: String = ["L", "R"][i]
			var ax := _palm(s)
			for f in 5:
				for j in [1, 2, 3]:
					var bi := skel.find_bone("%s_%s%d" % [s, ["Index", "Mid", "Ring", "Pinky", "Thumb"][f], j])
					if bi >= 0:
						var to_bone := skel.get_bone_global_rest(bi).basis.get_rotation_quaternion().inverse()
						_digits.append([bi, skel.get_bone_rest(bi).basis.get_rotation_quaternion(), to_bone * (ax[2] if f < 4 else (ax[1] as Vector3).cross(ax[0]).lerp(ax[0], 0.3).normalized()) as Vector3, f, i, j])
	_hands(0.0)

## Where the hand points, where the palm looks, and the axis the fingers curl round, in the rest pose.
func _palm(s: String) -> Array:
	var b := _hand_axes(s)
	return [b.x, b.y, b.x.cross(b.y).normalized()]

func _hands(dt: float) -> void:
	var c := motion.clip if motion else ""
	if motion and motion.acting() != "" and HANDS.has(motion.acting()):
		c = motion.acting()
	var way: Array = HANDS.get(c.rstrip("23456"), HANDS["walk"] if c.begins_with("walk") else ["easy", "easy"])
	var k := 1.0 - exp(-dt * 5.0) if dt > 0.0 else 1.0
	var life := 0.05 if talking else 0.028
	for i in 2:
		var g: Array = GRIPS.get(way[i], GRIPS["easy"])
		for f in 5:
			var to: float = g[f]
			if f < 4:
				to += _squeeze[i] + life * (sin(_t * (0.71 + 0.13 * f) + f * 0.6 + i * 2.1) + 0.6 * sin(_t * (1.57 - 0.11 * f) + f * 0.35 + i))
				if c == "sitting-piano":        # they play
					to += 0.16 * maxf(0.0, sin(_t * (5.3 + 1.1 * f) + f * 1.9 + i * 2.6))
			_curl[i][f] = lerpf(_curl[i][f], to, k)
	for d: Array in _digits:
		var a: float = _curl[d[4]][d[3]] * (0.75 if d[5] == 1 else 1.0)
		skel.set_bone_pose_rotation(d[0], (d[1] as Quaternion) * Quaternion(d[2], a))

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
	"marisol": {"stand": ["hip-behind", "hip-stand", "hip-easy2"], "every": 9.0, "walk": "walk-marisol", "pace": 0.90, "now": ["hair2", "idle-shakeoff"]},
	"freya": {"stand": ["hip-clasp", "hip-elbow", "hip-easy"], "every": 12.0, "walk": "walk-freya", "pace": 0.88, "now": ["idle-talking"]},
	"scarlett": {"stand": ["idle-foldarms", "hip-easy2", "hip-stand2"], "every": 20.0, "walk": "walk-scarlett", "pace": 0.84, "now": ["hair2"]},
	"naomi": {"stand": ["hip-easy", "hip-elbow", "hip-stand"], "every": 18.0, "walk": "walk-naomi", "pace": 0.78, "now": ["hair"]},
	"isadora": {"stand": ["hip-stand", "hip-clasp2", "idle-foldarms"], "every": 16.0, "walk": "walk-isadora", "pace": 0.84, "now": []},
	"bianca": {"stand": ["hip-behind2", "hip-stand2", "hip-easy", "idle-a"], "every": 6.5, "walk": "walk-bianca", "pace": 0.92, "now": ["hair", "idle-shakeoff"]},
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

const UPPER := ["spine", "mid", "chest", "neck", "head", "clavL", "clavR", "armL", "armR", "foreL", "foreR", "handL", "handR"]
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
	down = 0.0
	_planted = false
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
var _near := 0.0                 # how far the camera is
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
		_near = d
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
		motion.go([WAYS.get(id, {"walk": "walk-female"})["walk"], "walk-brisk", "jog"], speed)
	elif stand_clip == "idle-subtle":
		motion.idle(_own_way(dt))
	else:
		motion.idle(stand_clip if stand_clip not in ["sitting-idle", "sitting-writing", "sitting-piano"] or not talking else "sitting-talking")
	_gaze(dt)
	var br := sin(_t * 1.35) * 0.012
	motion.twist["chest"] = Quaternion(Vector3.RIGHT, br)
	# the clips were made for a broader body: arms in, legs together
	if not ((laid(motion.clip) or swimming) and speed <= 0.12) and not swimming and not motion.made() and not stand_clip.begins_with("sit") and not stand_clip.begins_with("medit"):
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
	motion.lift = lerpf(motion.lift, SETTLE.get(stand_clip, 0.0) if speed <= 0.12 and not swimming else 0.0, 1.0 - exp(-dt * 5.0) if dt > 0.0 else 1.0)
	motion.step(dt)
	_plant(dt)
	_play(dt)
	_give()
	if close or dt == 0.0 or _near < 12.0:
		_hands(dt)
	for j in ORDER:
		var x: Transform3D = motion.x[j]
		skel.set_bone_global_pose(_bone[j], x * skel.get_bone_global_rest(_bone[j]))
	if _tucks.size() and outfit == "swim":
		var up := {}
		for side: String in ["L", "R"]:              # how far each thigh is raised, from 60 to 130 degrees
			var d: Vector3 = (motion.x["hips"] as Transform3D).basis.inverse() * ((motion.x["thigh" + side] as Transform3D).basis * ((_rest["shin" + side] as Vector3) - (_rest["thigh" + side] as Vector3)))
			up[side] = smoothstep(60.0, 130.0, rad_to_deg(atan2(-d.z, -d.y)))
		var both := minf(up["L"], up["R"])
		for q in _tucks:
			(q[0] as MeshInstance3D).set_blend_shape_value(q[1], both)
			(q[0] as MeshInstance3D).set_blend_shape_value(q[2], up["L"] - both)
			(q[0] as MeshInstance3D).set_blend_shape_value(q[3], up["R"] - both)
	if close or dt == 0.0 or _near < 12.0:
		bust.step(dt, skel.global_transform * (motion.x["chest"] as Transform3D), outfit)
	else:
		bust.forget()
	_face(dt)
	if _hairs.size() and close and motion.x.has("head"):      # its light goes round the head, not over each strip by itself
		var mid := skel.global_transform * ((motion.x["head"] as Transform3D) * ((_rest["head"] as Vector3) + Vector3(0, 0.09, 0.02)))
		for q in _hairs:
			q.set_shader_parameter("mid", mid)
			q.set_shader_parameter("rounded", HAIR[id].get("round", 0.75))

## Lying and sitting on the ground: the clips' bodies are thicker than theirs (dev/audit.gd measures what is left).
const SETTLE := {"lean-hands": -0.035, "hug-knees": -0.035, "sun-front": -0.035, "sun-back": -0.03, "meditate": -0.03}
var down := 0.0                  # how much lower than in the clip she sits: soft sofas, low benches (Build.mark "down")
var _hip := 0.0
var _shift := {"L": 0.0, "R": 0.0}
var _tilt := {"L": Quaternion.IDENTITY, "R": Quaternion.IDENTITY}
var _planted := false            # the first frame anywhere: at once, no gliding

## Bare feet: how high the heel and the ball are in the model. Two of them were modelled for heels: without shoes the foot is let down flat.
const BARE := {"marisol": [0.023, 0.022, 0.0], "freya": [0.011, 0.013, 0.0], "naomi": [0.0, 0.0, 0.0], "bianca": [0.0, 0.0, 0.0], "scarlett": [0.105, 0.021, 0.56], "isadora": [0.093, 0.0, 0.66]}

## Shoes that came from another woman: how high their soles are in the model.
const SOLES := {"bianca_day": -0.022}

## Her feet stand on what is really there: a slope, a step, a thick rug. The hips follow the lower foot, the knees do the rest.
func _plant(dt: float) -> void:
	var x := motion.x
	var sits := stand_clip.begins_with("sitting") and speed <= 0.12
	var on := not swimming and (not laid() or speed > 0.12 or stand_clip.begins_with("hip-") or stand_clip in ["sunscreen", "water-stand"]) and not stand_clip.begins_with("medit")
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if on and not close and (cam == null or cam.global_position.distance_to(global_position) > 28.0):
		on = false
	var want := {"L": 0.0, "R": 0.0}
	var flat := {"L": Quaternion.IDENTITY, "R": Quaternion.IDENTITY}
	var hip := 0.0
	if on:
		var low := {}
		var bare: Array = BARE.get(id, [0.0, 0.0, 0.0]) if outfit == "swim" else [0.0, 0.0, 0.0]
		if SOLES.has(id + "_" + outfit):
			var sole: float = SOLES[id + "_" + outfit]
			bare = [sole, sole, 0.0]
		if bare[2] > 0.0:
			for s: String in ["L", "R"]:
				var a: Vector3 = _rest["foot" + s]
				var toe: Vector3 = (x["foot" + s] as Transform3D) * (_rest["toe" + s] as Vector3)
				x["foot" + s] = (x["foot" + s] as Transform3D) * _about(Quaternion(Vector3.RIGHT, bare[2]), a, a)
				x["toe" + s] = Transform3D(Basis.IDENTITY, (x["foot" + s] as Transform3D) * (_rest["toe" + s] as Vector3) - toe) * (x["toe" + s] as Transform3D)
		for s: String in ["L", "R"]:
			var a: Vector3 = _rest["foot" + s]
			var t: Vector3 = _rest["toe" + s]
			var f: Transform3D = x["foot" + s]
			low[s] = minf(minf((f * Vector3(a.x, bare[0], a.z + 0.04)).y, (f * Vector3(t.x, bare[1], t.z)).y), ((x["toe" + s] as Transform3D) * Vector3(t.x, bare[1], t.z - 0.05)).y)
		var base := clampf(minf(low["L"], low["R"]), -0.10, 0.14)
		var space := get_world_3d().direct_space_state
		for s: String in ["L", "R"]:
			var p: Vector3 = (x["foot" + s] as Transform3D) * ((_rest["foot" + s] as Vector3).lerp(_rest["toe" + s], 0.5))
			var g := global_transform * Vector3(p.x, 0, p.z)
			var ground := 0.0
			var q := PhysicsRayQueryParameters3D.create(g + Vector3(0, 0.14 if sits else 0.42, 0), g - Vector3(0, 0.42, 0), 1)
			if Game.player is CollisionObject3D:
				q.exclude = [(Game.player as CollisionObject3D).get_rid()]
			var h := space.intersect_ray(q)
			if h.is_empty() and sits:                  # over the edge of the dock: they dangle
				continue
			if not h.is_empty():
				ground = clampf(h["position"].y - global_position.y, -0.32, 0.36)
				if low[s] - base < 0.05 and speed <= 0.12:
					var n: Vector3 = global_basis.inverse() * (h["normal"] as Vector3)
					if n.y > 0.75:
						flat[s] = Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, n.normalized()), 0.85)
			var own: float = low[s] - base
			want[s] = ground - base - (own if own < 0.035 and speed <= 0.12 else 0.0)
		if not sits:
			hip = minf(want["L"], want["R"]) - (down if stand_clip == "idle-rail" else 0.0)
	if sits:
		hip = -down
	var k := 1.0 - exp(-dt * (16.0 if speed > 0.12 else 9.0)) if _planted and dt > 0.0 else 1.0
	_planted = _planted or dt > 0.0
	_hip = lerpf(_hip, hip, k)
	for s: String in ["L", "R"]:
		_shift[s] = lerpf(_shift[s], want[s], k)
		_tilt[s] = (_tilt[s] as Quaternion).slerp(flat[s], k)
	_lie(dt, cam)
	if absf(_hip) < 0.0005 and absf(_shift["L"]) < 0.0005 and absf(_shift["R"]) < 0.0005:
		return
	var feet := {"L": x["footL"], "R": x["footR"]}
	for j in x:
		x[j] = Transform3D(Basis.IDENTITY, Vector3(0, _hip, 0)) * (x[j] as Transform3D)
	for s: String in ["L", "R"]:
		var a: Vector3 = (x["thigh" + s] as Transform3D) * (_rest["thigh" + s] as Vector3)
		var b: Vector3 = (x["shin" + s] as Transform3D) * (_rest["shin" + s] as Vector3)
		var c: Vector3 = (x["foot" + s] as Transform3D) * (_rest["foot" + s] as Vector3)
		var goal: Vector3 = (feet[s] as Transform3D) * (_rest["foot" + s] as Vector3) + Vector3(0, _shift[s], 0)
		var l1 := a.distance_to(b)
		var l2 := b.distance_to(c)
		var to := goal - a
		var d := clampf(to.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.9985)
		var u := to.normalized()
		var pole := (b - a) - u * (b - a).dot(u)
		if pole.length() < 0.012:                       # a straight leg bends forward
			var fwd: Vector3 = (x["thigh" + s] as Transform3D).basis * Vector3.FORWARD
			pole = fwd - u * fwd.dot(u)
		pole = pole.normalized()
		var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var knee := a + u * l1 * ca + pole * l1 * sqrt(1.0 - ca * ca)
		var foot := a + u * d
		var q1 := Quaternion((b - a).normalized(), (knee - a).normalized())
		var q2 := Quaternion((q1 * (c - b)).normalized(), (foot - knee).normalized()) * q1
		x["thigh" + s] = _about(q1, a, a) * (x["thigh" + s] as Transform3D)
		x["shin" + s] = _about(q2, b, knee) * (x["shin" + s] as Transform3D)
		for j: String in ["foot" + s, "toe" + s]:       # the sole keeps its angle, or lies on the slope
			x[j] = _about(_tilt[s], c, foot) * (x[j] as Transform3D)

## On a towel on a slope she lies as the sand lies.
var _slope := Quaternion.IDENTITY
var _slope_at := Vector3.INF
func _lie(_dt: float, cam: Camera3D) -> void:
	if swimming or speed > 0.12 or not (stand_clip.begins_with("sun-") or stand_clip in ["lean-hands", "hug-knees", "meditate"]):
		_slope = Quaternion.IDENTITY
		_slope_at = Vector3.INF
		return
	if not close and (cam == null or cam.global_position.distance_to(global_position) > 60.0):
		return
	if _slope_at != global_position + Vector3(0, rotation.y, 0):
		_slope_at = global_position + Vector3(0, rotation.y, 0)
		_slope = Quaternion.IDENTITY
		var h := []
		for p: Vector3 in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
			var q := PhysicsRayQueryParameters3D.create(global_transform * (p + Vector3(0, 0.25, 0)), global_transform * (p - Vector3(0, 0.25, 0)), 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				return
			h.append((hit["position"] as Vector3).y)
		_slope = Quaternion(Vector3.UP, Vector3(h[1] - h[0], 1.2, h[3] - h[2]).normalized())
	if _slope.get_angle() > 0.004:
		for j in motion.x:
			motion.x[j] = Transform3D(Basis(_slope), Vector3.ZERO) * (motion.x[j] as Transform3D)

static func _about(q: Quaternion, from: Vector3, to: Vector3) -> Transform3D:
	return Transform3D(Basis(q), to - q * from)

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
		if (laid() and speed <= 0.12 or motion.made()) and motion.x.has("chest"):      # lying or leaning: from where her chest faces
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
	var free := 0.28 if stand_clip in ["sun-side", "sun-back"] and speed <= 0.12 and not swimming else 1.0       # her head rests on her hand: the eyes do more
	hy *= free
	hp *= free
	var k := 1.0 - exp(-dt * 4.2)
	_hy = lerpf(_hy, hy, k)
	_hp = lerpf(_hp, hp, k)
	_nod = lerpf(_nod, 0.0, 1.0 - exp(-dt * 5.0))
	var tilt := sin(_t * 0.43) * 0.03 + (0.09 if face in ["flirt", "dreamy", "soft", "shy"] else 0.0)
	if talking:
		tilt += sin(_t * 1.27) * 0.035
	tilt *= free
	# the clip already turns the head; take back what it turned, then look
	motion.twist = {}
	motion.calm = lerpf(motion.calm, 0.85 if goal != null and motion.made() else 0.0, k)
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

## A guitar on a strap while she plays. The clip gives the body; the instrument rests against her (measured once, from her own mesh and
## clothes), goes with her chest, and both arms are led to it: the right hand over the strings, the left round the neck.
const G_SIZE := 0.95
const G_FACE := 0.044                 # the strings, in front of the guitar's middle
const G_UP := Vector3(-0.905, 0.36, -0.12)      # where the neck points: her left, a little up and forward
var _g := Transform3D.IDENTITY       # guitar -> body, in the rest pose
var _g_for := ""
var _strum := 0.0
var _fret := 0.72
var _fret_to := 0.72
var _fret_left := 1.5
func _play(dt: float) -> void:
	var on := motion.clip == "guitar-playing" and speed <= 0.12
	if not on:
		if held:
			held.queue_free()
			held = null
			_fingers()
			get_tree().call_group("her_guitar", "show")
		return
	if held == null:
		held = Props.make("guitar", {"size": G_SIZE})
		add_child(held)
		_g_for = ""
		_fingers(0.80, 0.30)
		get_tree().call_group("her_guitar", "hide")          # the one that leans by the wall is this one
		for mi: MeshInstance3D in held.find_children("*", "MeshInstance3D", true, false):
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			black_guitar(mi)
	if _g_for != outfit:
		_g_for = outfit
		_fit_guitar()
	var x := motion.x
	var chest: Transform3D = x["chest"]
	held.transform = chest * _g
	# --- the hands: easy strokes down and up, a pause now and then; the left one changes chords
	_strum += dt * (1.0 + 0.25 * sin(_t * 0.31))
	var bar := fmod(_strum, 2.4) / 2.4
	var stroke := sin(bar * TAU * 4.0) * (0.35 + 0.65 * smoothstep(0.0, 0.15, bar) * (1.0 - smoothstep(0.80, 0.95, bar)))
	_fret_left -= dt
	if _fret_left <= 0.0:
		_fret_left = [1.2, 2.4, 2.4, 3.6].pick_random()
		_fret_to = [0.68, 0.72, 0.76, 0.79].pick_random()
	_fret = lerpf(_fret, _fret_to, 1.0 - exp(-dt * 7.0))
	var g := held.transform
	_reach("R", g, Vector3(-0.098 + 0.026 * stroke, 0.262, G_FACE + 0.050), Vector3(0.86, 0.46, -0.20 + 0.06 * stroke), Vector3(-0.12, -0.15, -1.0), Vector3(0.80, -0.62, -0.42))
	_reach("L", g, Vector3(0.078, _fret * G_SIZE, 0.004), Vector3(-0.50, 0.10, 0.86), Vector3(-0.86, 0.0, -0.50), Vector3(-0.55, -0.80, 0.05))

static func black_guitar(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i) as BaseMaterial3D
		if m and m.resource_name == "body":              # "Don't touch the black guitar."
			m = m.duplicate()
			m.albedo_color = Color(0.26, 0.40, 0.66)            # dark lacquer; the grain still shows, or it is a hole in her black dress
			m.clearcoat_enabled = true
			m.clearcoat = 0.8
			m.clearcoat_roughness = 0.12
			m.roughness_texture = null
			m.roughness = 0.38
			m.metallic_texture = null
			m.metallic = 0.0
			mi.set_surface_override_material(i, m)

## Her hands in yours, or round you: {"L": {at, fwd, palm, k}}, in the world's space; k 0..1.
var give := {}
func _give() -> void:
	for s: String in give:
		var o: Dictionary = give[s]
		var k: float = o["k"]
		if k <= 0.001:
			continue
		var was := {}
		for j in ["arm", "fore", "hand"]:
			was[j] = motion.x[j + s]
		_reach(s, skel.global_transform.affine_inverse(), o["at"], o["fwd"], o["palm"], Vector3(-0.55 if s == "L" else 0.55, -0.85, 0.15))
		if k < 0.999:                      # the joints stay together: turn by part, then hang each on the one before
			var at := (was["arm"] as Transform3D) * (_rest["arm" + s] as Vector3)
			var chain := ["arm", "fore", "hand"]
			for i in 3:
				var q := (was[chain[i]] as Transform3D).basis.get_rotation_quaternion().slerp((motion.x[chain[i] + s] as Transform3D).basis.get_rotation_quaternion(), k)
				motion.x[chain[i] + s] = _about(q, _rest[chain[i] + s], at)
				if i < 2:
					at = (motion.x[chain[i] + s] as Transform3D) * (_rest[chain[i + 1] + s] as Vector3)

## An arm to a place on the guitar. `at` the wrist, `fwd` the way the hand points, `palm` the way the palm looks (all in the guitar's space);
## `pole`: the elbow's side, in the body's.
func _reach(s: String, g: Transform3D, at: Vector3, fwd: Vector3, palm: Vector3, pole: Vector3) -> void:
	var x := motion.x
	var a: Vector3 = (x["arm" + s] as Transform3D) * (_rest["arm" + s] as Vector3)
	var b: Vector3 = (x["fore" + s] as Transform3D) * (_rest["fore" + s] as Vector3)
	var c: Vector3 = (x["hand" + s] as Transform3D) * (_rest["hand" + s] as Vector3)
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var goal := g * at
	var to := goal - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	var u := to.normalized()
	var side := (pole - u * pole.dot(u)).normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var elbow := a + u * l1 * ca + side * l1 * sqrt(1.0 - ca * ca)
	var wrist := a + u * d
	x["arm" + s] = _about(Quaternion((b - a).normalized(), (elbow - a).normalized()), a, a) * (x["arm" + s] as Transform3D)
	# the hand: from how it lies in the model to how it should lie
	var f0 := _hand_axes(s)
	var f := (g.basis * fwd).normalized()
	var p := g.basis * palm
	p = (p - f * p.dot(f)).normalized()
	var hand := Basis(f, p, f.cross(p)) * f0.transposed()
	# the forearm: along the bone, turned about itself half as far as the hand
	var bone0: Vector3 = ((_rest["hand" + s] as Vector3) - (_rest["fore" + s] as Vector3)).normalized()
	var dir := (wrist - elbow).normalized()
	var swing := Quaternion(((x["fore" + s] as Transform3D).basis * bone0).normalized(), dir) * (x["fore" + s] as Transform3D).basis.get_rotation_quaternion()
	var rel := hand.get_rotation_quaternion() * swing.inverse()
	if rel.w < 0.0:
		rel = -rel
	var turn := 2.0 * atan2(Vector3(rel.x, rel.y, rel.z).dot(dir), rel.w)
	swing = Quaternion(dir, turn * 0.55) * swing
	x["fore" + s] = _about(swing, _rest["fore" + s], elbow)
	x["hand" + s] = _about(hand.get_rotation_quaternion(), _rest["hand" + s], wrist)

## The hand in the rest pose: where it points, where the palm looks, and the third axis.
func _hand_axes(s: String) -> Basis:
	var wrist: Vector3 = _rest["hand" + s]
	var a := skel.get_bone_global_rest(skel.find_bone(s + "_Index1")).origin
	var b := skel.get_bone_global_rest(skel.find_bone(s + "_Pinky1")).origin
	var fwd := ((a + b) * 0.5 - wrist).normalized()
	var across := a - b
	across = (across - fwd * across.dot(fwd)).normalized()
	var palm := across.cross(fwd) if s == "R" else fwd.cross(across)
	return Basis(fwd, palm, fwd.cross(palm))

## Lays the guitar against her and the strap round her, from the points of what she wears (rest pose).
func _fit_guitar() -> void:
	var pts := PackedVector3Array()
	var chest: Vector3 = _rest["chest"]
	for n: String in _parts:
		var mi: MeshInstance3D = _parts[n]
		if not mi.visible or not (n.begins_with("day_") or n.begins_with("eve_") or n.begins_with("swim_") or n.begins_with("body_")):
			continue
		for i in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if absf(v.x) < 0.21 and v.y > chest.y - 0.40 and v.y < chest.y + 0.36:
					pts.append(v)
	var up := G_UP.normalized()
	var front := Vector3(0.0, 0.16, -1.0)            # its face tilts up a little, to her
	front = (front - up * front.dot(up)).normalized()
	var b := Basis(up.cross(front), up, front)
	var hip: Vector3 = _rest["hips"]
	var o := Vector3(0.0, hip.y + 0.13, 0.0) - up * 0.27 * G_SIZE + Vector3(0.035, 0, 0)          # the sound hole in front of her
	var out := -INF
	for v in pts:
		var q := b.transposed() * (v - o)
		if absf(q.x) < 0.17 and q.y > 0.03 and q.y < 0.45:
			out = maxf(out, q.z)
	if out == -INF:
		out = 0.12
	o += front * (out - 0.012 + 0.054 * G_SIZE)
	var rest := Transform3D(b, o)
	_g = rest
	for c in held.get_children():
		if c.name == "strap":
			c.free()
	# the strap: from the end pin round her back, over the left shoulder, to the heel of the neck
	var pin := rest * Vector3(0, 0.0, -0.01)
	var heel_ := rest * Vector3(-0.03, 0.47 * G_SIZE, -0.045)
	var sh: Vector3 = (_rest["neck"] as Vector3).lerp(_rest["armL"], 0.52)
	var dirn := (Vector3(sh.x, sh.y, 0) - Vector3(pin.x, pin.y, 0)).normalized()        # up along the strap, seen from behind
	var nrm := dirn.cross(Vector3.BACK).normalized()                                    # the strap's plane holds dirn and z
	var mid := Vector3(pin.x, pin.y, chest.z)
	# pulled tight round her, a strap is the hull of the slice it goes through
	var slice := PackedVector2Array([Vector2((pin - mid).dot(dirn), pin.z - mid.z), Vector2((heel_ - mid).dot(dirn), heel_.z - mid.z)])
	for v in pts:
		var q := v - mid
		if absf(q.dot(nrm)) < 0.024 and q.dot(dirn) > 0.0:
			slice.append(Vector2(q.dot(dirn), q.z))
	var hull := Geometry2D.convex_hull(slice)
	hull.remove_at(hull.size() - 1)
	var i0 := 0
	var i1 := 0
	for i in hull.size():
		if hull[i].distance_to(slice[0]) < hull[i0].distance_to(slice[0]):
			i0 = i
		if hull[i].distance_to(slice[1]) < hull[i1].distance_to(slice[1]):
			i1 = i
	var go := 1 if hull[(i0 + 1) % hull.size()].y > hull[(i0 + hull.size() - 1) % hull.size()].y else -1        # round the back
	var chain := PackedVector2Array([slice[0]])
	var j := i0
	while true:
		j = posmod(j + go, hull.size())
		if j == i1 or j == i0:
			break
		chain.append(hull[j])
	chain.append(slice[1])
	var line := PackedVector3Array()                  # every 2.5 cm, corners softened
	for i in chain.size() - 1:
		var steps := maxi(1, int(chain[i].distance_to(chain[i + 1]) / 0.025))
		for k in steps:
			var q := chain[i].lerp(chain[i + 1], float(k) / steps)
			line.append(mid + dirn * q.x + Vector3.BACK * q.y)
	line.append(heel_)
	for pass_ in 3:
		for i in range(1, line.size() - 1):
			line[i] = line[i] * 0.5 + (line[i - 1] + line[i + 1]) * 0.25
	mid = mid + dirn * 0.25
	for i in range(2, line.size() - 2):
		line[i] += (line[i] - mid).normalized() * 0.019
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in line.size():
		var t := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var outw := (line[i] - mid).normalized()
		outw = (outw - t * outw.dot(t)).normalized()
		var wide := t.cross(outw) * 0.021 * clampf(minf(i, line.size() - 1 - i) / 2.0, 0.4, 1.0)
		for e in [-1.0, 1.0]:
			st.set_normal(outw)
			st.add_vertex(rest.affine_inverse() * (line[i] + wide * e))
	var strap := MeshInstance3D.new()
	strap.name = "strap"
	strap.mesh = st.commit()
	var m := Mats.flat(Color(0.46, 0.27, 0.14), 0.62).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	strap.material_override = m
	strap.layers |= LAYER
	held.add_child(strap)

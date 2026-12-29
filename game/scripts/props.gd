class_name Props
extends RefCounted
## Loads the Sketchfab models at their real size: standing on y = 0, centred, with
## the longest side as noted in data/sizes.json.

static var _scenes := {}
static var _sizes := {}
static var _boxes := {}          # name -> [scale, offset, size]

static var _exact := {}          # dev/models/true_bounds.py

static func sizes() -> Dictionary:
	if _sizes.is_empty():
		_sizes = JSON.parse_string(FileAccess.get_file_as_string("res://data/sizes.json"))
	return _sizes

static func raw(n: String) -> Node3D:
	if not _scenes.has(n):
		_scenes[n] = load("res://assets/m/%s.glb" % n)
		var root := (_scenes[n] as PackedScene).instantiate() as Node3D
		_honest(n, root)
		return root
	return (_scenes[n] as PackedScene).instantiate()

## Black or mirror-like as the model came: [colour, roughness, metal]. In a room there is little to mirror, so bare metal is a black hole.
const FIX := {
	"vase": {"Material_34": [Color(0.80, 0.76, 0.68), 0.35, 0.0]},                     # cream glaze
	"coffeetable": {"Ceramic": [Color(0.40, 0.49, 0.42), 0.32, 0.0], "Nickel": [Color(0.72, 0.58, 0.36), 0.35, 0.5]},      # sage
	"tablelamp": {"ceramic_black": [Color(0.55, 0.33, 0.22), 0.5, 0.0], "fabric_black": [Color(0.80, 0.73, 0.62), 0.9, 0.0], "chrom": [Color(0.6, 0.5, 0.36), 0.35, 0.5]},
	"copperpots": {"Copper": [Color(0.78, 0.40, 0.25), 0.28, 0.55], "Aluminium": [Color(0.72, 0.70, 0.67), 0.35, 0.5], "Cast_Iron": [Color(0.10, 0.10, 0.10), 0.6, 0.2]},
	"mokapot": {"": [Color(0.66, 0.66, 0.67), 0.33, 0.5]},
	"yogamat": {"Material": [Color(0.22, 0.38, 0.38), 0.9, 0.0]},
	"slippers": {"shvy": [Color(0.55, 0.44, 0.33), 0.9, 0.0], "voylok": [Color(0.78, 0.71, 0.60), 0.95, 0.0]},      # felt
	"floorlamp": {"Metal": [Color(0.42, 0.33, 0.20), 0.4, 0.5]},
}
const PIERCED := ["lanternfloor"]
const NOT_LAMPS := ["slippers", "cocktails", "hat", "necklace"]
## Many scans come without shading, so they shine at night. They take the light like everything else. (The meshes are shared: once per model.)
static func _honest(n: String, root: Node3D) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m == null:
				continue
			if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				m.metallic = 0.0
				m.metallic_specular = 0.25
				m.roughness = 0.92
			elif m.metallic > 0.9 and m.metallic_texture == null and m.albedo_texture != null:
				m.metallic = 0.0              # nobody said it was metal: glTF's default. Bread and turtles came out dark
			for k: String in FIX.get(n, {}):
				if m.resource_name.begins_with(k):
					m.albedo_texture = null
					m.albedo_color = FIX[n][k][0]
					m.roughness_texture = null
					m.roughness = FIX[n][k][1]
					m.metallic_texture = null
					m.metallic = FIX[n][k][2]
			if n in PIERCED:                      # holes, not half-seen glass: by day the whole lantern looked like a ghost
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.5
				m.roughness = 0.45
				m.albedo_color = Color(0.80, 0.62, 0.42)      # brass gone dark
			if n in NOT_LAMPS:
				m.emission_enabled = false

## `tight`: around the points themselves; a turned part's own box is too big, and the thing would float.
static func bounds(root: Node3D, tight := false) -> AABB:
	var out := AABB()
	var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.mesh == null:
			continue
		var x := Transform3D.IDENTITY
		var p: Node = mi
		while p != root and p is Node3D:
			x = (p as Node3D).transform * x
			p = p.get_parent()
		var b := x * mi.get_aabb()
		if tight and mi.skin == null:
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for s in mi.mesh.get_surface_count():
				for v in x * (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					lo = lo.min(v)
					hi = hi.max(v)
			b = AABB(lo, hi - lo)
		out = b if first else out.merge(b)
		first = false
	return out

## `only`: keep just the nodes whose name contains one of these; `size`: another longest side; `tall`: exactly this high, whatever its width.
static func make(n: String, o := {}) -> Node3D:
	var root := raw(n)
	for c in root.find_children("*", "Light3D", true, false) + root.find_children("*", "Camera3D", true, false):
		c.free()
	var only: Array = o.get("only", [])
	var drop: Array = o.get("drop", [])
	if not only.is_empty() or not drop.is_empty():
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var path := str(root.get_path_to(mi))
			var keep: bool = only.is_empty() or only.any(func(s: String) -> bool: return path.contains(s))
			if keep and drop.any(func(s: String) -> bool: return path.contains(s)):
				keep = false
			if not keep:
				mi.visible = false
				mi.queue_free()
	var key := n if only.is_empty() and drop.is_empty() else n + str(only) + str(drop) + str(o.has("loose"))
	if not _boxes.has(key):
		if _exact.is_empty():
			_exact = JSON.parse_string(FileAccess.get_file_as_string("res://data/boxes.json"))
		if _exact.has(n) and only.is_empty() and drop.is_empty():
			var e: Array = _exact[n]
			var lo := Vector3(e[0][0], e[0][1], e[0][2])
			_boxes[key] = AABB(lo, Vector3(e[1][0], e[1][1], e[1][2]) - lo)
		else:
			_boxes[key] = bounds(root, key != n and not o.has("loose"))
	var b: AABB = _boxes[key]
	var want: float = o.get("size", sizes().get(n, 1.0))
	var s := want / maxf(0.0001, maxf(b.size.x, maxf(b.size.y, b.size.z)))
	var hold := Node3D.new()
	hold.name = n
	hold.set_meta("size", b.size * s)
	root.scale = root.scale * s
	root.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * s + root.position * s
	if o.has("tall"):
		var k := float(o["tall"]) / (b.size.y * s)
		root.transform = Transform3D(Basis.from_scale(Vector3(1, k, 1)), Vector3.ZERO) * root.transform
		hold.set_meta("size", Vector3(b.size.x * s, o["tall"], b.size.z * s))
	hold.add_child(root)
	return hold

## The meshes of a model baked into one ArrayMesh per material set, for MultiMeshes.
static func merged(n: String, o := {}) -> ArrayMesh:
	var hold := make(n, o.merged({"loose": true}))
	var st := {}
	var mats := {}
	for mi: MeshInstance3D in hold.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.is_queued_for_deletion():
			continue
		var x := Transform3D.IDENTITY
		var p: Node = mi
		while p != hold:
			x = (p as Node3D).transform * x
			p = p.get_parent()
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			var id := m.get_instance_id() if m else 0
			if not st.has(id):
				st[id] = SurfaceTool.new()
				(st[id] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
				mats[id] = m
			var src := mi.mesh
			var ix: PackedInt32Array = src.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
			if ix.size() % 3:                     # a model with a broken last triangle
				var a := src.surface_get_arrays(i)
				ix.resize(ix.size() - ix.size() % 3)
				a[Mesh.ARRAY_INDEX] = ix
				var am := ArrayMesh.new()
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				(st[id] as SurfaceTool).append_from(am, 0, x)
				continue
			(st[id] as SurfaceTool).append_from(src, i, x)
	var out := ArrayMesh.new()
	for id in st:
		(st[id] as SurfaceTool).set_material(mats[id])
		(st[id] as SurfaceTool).commit(out)
	hold.free()
	return out

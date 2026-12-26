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
	return (_scenes[n] as PackedScene).instantiate()

static func bounds(root: Node3D) -> AABB:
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
		out = b if first else out.merge(b)
		first = false
	return out

## `only`: keep just the nodes whose name contains one of these; `size`: another longest side.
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
	var key := n + str(only) + str(drop)
	if not _boxes.has(key):
		if _exact.is_empty():
			_exact = JSON.parse_string(FileAccess.get_file_as_string("res://data/boxes.json"))
		if _exact.has(n) and only.is_empty() and drop.is_empty():
			var e: Array = _exact[n]
			var lo := Vector3(e[0][0], e[0][1], e[0][2])
			_boxes[key] = AABB(lo, Vector3(e[1][0], e[1][1], e[1][2]) - lo)
		else:
			_boxes[key] = bounds(root)
	var b: AABB = _boxes[key]
	var want: float = o.get("size", sizes().get(n, 1.0))
	var s := want / maxf(0.0001, maxf(b.size.x, maxf(b.size.y, b.size.z)))
	var hold := Node3D.new()
	hold.name = n
	hold.set_meta("size", b.size * s)
	root.scale = root.scale * s
	root.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * s + root.position * s
	hold.add_child(root)
	return hold

## The meshes of a model baked into one ArrayMesh per material set, for MultiMeshes.
static func merged(n: String, o := {}) -> ArrayMesh:
	var hold := make(n, o)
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
			(st[id] as SurfaceTool).append_from(mi.mesh, i, x)
	var out := ArrayMesh.new()
	for id in st:
		(st[id] as SurfaceTool).set_material(mats[id])
		(st[id] as SurfaceTool).commit(out)
	hold.free()
	return out

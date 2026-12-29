extends Node3D
## Finds what doesn't make sense in the world: things that float, stick into each other or stand in water, and women who
## hover over their seat or sink into it. Prints a list, worst first.
##   python dev/hidden.py engine:res://dev/audit.tscn --what=float,overlap,plants,women [--only=pool_rim,towel0] [--who=freya]
##   --what=probe "--at=name:x,y,z;name:x,y,z"   how high the surfaces below these points are, from top to bottom
##   --what=dump --to=<folder>   writes every triangle of what is built, with the line of the script that made it; dev/world/clash.py finds
##                  faces that flicker (two materials in one plane) and models that stand in each other in it
##   --what=lawn    writes game/data/lawn.bin: where no blade of grass can stand on the lawns, because something lies or stands there
##   --what=clear   writes dev/world/built.json: where something is built or somebody lies, so that island.py grows no grass there
## float: nothing within 3 cm of it. gap: its lowest points hang that far above what is below them.

const LAYER := 1 << 19
var w: World
const LAWNS := Rect2(-44, -116, 192, 168)      # as in scripts/lawn.gd
var space: PhysicsDirectSpaceState3D
var things := []             # {name, node, verts (world), box, body, rid}
var by_body := {}

func _ready() -> void:
	var what := "float,overlap,plants,women"
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--what="):
			what = a.substr(7)
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	w = World.new()
	add_child(w)
	if "dump" in what:
		get_tree().node_added.connect(_made)
	await w.build()
	w.set_hour(12.0)
	if "dump" in what:
		_dump()
		get_tree().quit()
		return
	await _collect()
	space = get_world_3d().direct_space_state
	print("[audit] ", things.size(), " things")
	for part in what.split(","):
		print("[audit] ==== ", part)
		match part:
			"float": _float()
			"overlap": _overlap()
			"plants": _plants()
			"women": await _women(only)
			"probe": _probe()
			"clear": _clear()
			"lawn": _lawn()
	get_tree().quit()

## Which line of villa.gd, places.gd, … made this: the callers outside build.gd and props.gd, innermost first.
var _src := {}
func _made(n: Node) -> void:
	if not n is MeshInstance3D or n is Woman:
		return
	var out := PackedStringArray()
	for t in Engine.capture_script_backtraces():
		for i in t.get_frame_count():
			var f := t.get_frame_file(i).get_file()
			if f in ["villa.gd", "places.gd", "nooks.gd", "life.gd"] and out.size() < 3:
				out.append("%s:%d" % [f, t.get_frame_line(i)])
	_src[n.get_instance_id()] = " < ".join(out)

func _dump() -> void:
	var to := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--to="):
			to = a.substr(5)
	DirAccess.make_dir_recursive_absolute(to)
	var f := FileAccess.open(to + "/tris.bin", FileAccess.WRITE)
	var list := []
	var at := 0
	for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m == w.sea or m.get_parent() == w:
			continue
		var top: Node3D = m
		while top.get_parent() not in [w.villa, w.places, w.nooks, w.life, w] and top.get_parent() != null:
			top = top.get_parent()
		for i in m.mesh.get_surface_count():
			var k := m.get_active_material(i)
			var kind := ""
			var see := false
			var both := false
			if k is ShaderMaterial:
				kind = (k as ShaderMaterial).shader.resource_path.get_file().get_basename()
				if kind != "surface":
					continue
			elif k is BaseMaterial3D:
				see = k.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
				both = k.cull_mode == BaseMaterial3D.CULL_DISABLED
				kind = k.albedo_texture.resource_path.get_file() if k.albedo_texture else str(k.albedo_color)
			var arr := m.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix = arr[Mesh.ARRAY_INDEX]
			var x := m.global_transform
			var o := PackedVector3Array()
			if ix == null or (ix as PackedInt32Array).is_empty():
				for q in v:
					o.append(x * q)
			else:
				for q: int in ix:
					o.append(x * v[q])
			o.resize(o.size() / 3 * 3)                # wires are strips, not triangles: a corner too many
			f.store_buffer(o.to_byte_array())
			list.append({"at": at, "n": o.size(), "name": _name(top, m), "part": str(top.get_path_to(m)), "top": top.get_instance_id(), "prim": m.mesh is PrimitiveMesh, "box": m.mesh is BoxMesh,
				"mat": k.get_instance_id() if k else 0, "kind": kind, "see": see, "both": both, "shown": m.is_visible_in_tree(), "world": k is ShaderMaterial or k is BaseMaterial3D and (k.uv1_world_triplanar or k.albedo_texture == null),
				"src": _src.get(m.get_instance_id(), ""), "place": str(top.get_parent().name)})
			at += o.size()
	f.close()
	FileAccess.open(to + "/list.json", FileAccess.WRITE).store_string(JSON.stringify(list))
	print("[audit] dumped ", list.size(), " surfaces, ", at / 3, " triangles")

func _probe() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			for q in a.substr(5).split(";", false):
				var v := q.get_slice(":", 1).split_floats(",")
				var at := Vector3(v[0], v[1], v[2])
				var text := ""
				var not_: Array[RID] = []
				for i in 5:
					var h := _ray(at, Vector3(at.x, at.y - 6.0, at.z), not_)
					if h.is_empty():
						break
					text += "  %.3f %s" % [h["position"].y, by_body[h["rid"]]["name"] if by_body.has(h["rid"]) else "ground"]
					not_.append(h["rid"])
				print("[audit] probe %-12s %s" % [q.get_slice(":", 0), text])

func _clear() -> void:
	var out := []
	for t: Dictionary in things:
		var b: AABB = t["box"]
		var c := b.get_center()
		if b.position.y < w.height(c.x, c.z) + 0.9 and b.size.x < 60.0 and b.size.z < 60.0 and not str(t["name"]).begins_with("Multi"):
			out.append([snappedf(b.position.x, 0.01), snappedf(b.position.z, 0.01), snappedf(b.end.x, 0.01), snappedf(b.end.z, 0.01)])
	for n in Build.marks:
		var p: Vector3 = Build.marks[n]["at"]
		if absf(p.y - w.height(p.x, p.z)) < 0.6 and Build.marks[n]["clip"] != "":
			var r := 1.0 if str(Build.marks[n]["clip"]).left(4) in ["sun-", "lean", "hug-"] else 0.35
			out.append([snappedf(p.x - r, 0.01), snappedf(p.z - r, 0.01), snappedf(p.x + r, 0.01), snappedf(p.z + r, 0.01)])
	var f := FileAccess.open("res://../dev/world/built.json", FileAccess.WRITE)
	f.store_string("[\n" + ",\n".join(out.map(func(q: Array) -> String: return JSON.stringify(q))) + "\n]\n")
	print("[audit] ", out.size(), " places kept clear")

## Every triangle that comes within a blade's height of the ground, drawn into a picture of the lawns, 8 points to the metre.
func _lawn() -> void:
	var im := Image.create(int(LAWNS.size.x) * 8, int(LAWNS.size.y) * 8, false, Image.FORMAT_L8)
	im.fill(Color.WHITE)
	var n := 0
	for top: Node3D in [w.villa, w.places, w.nooks]:
		for g: GeometryInstance3D in top.find_children("*", "GeometryInstance3D", true, false):
			var mesh: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null)
			if mesh == null or mesh.get_surface_count() == 0:
				continue
			var k: Material = g.material_override if g.material_override else (g.get_active_material(0) if g is MeshInstance3D else mesh.surface_get_material(0))
			if k is ShaderMaterial and (k as ShaderMaterial).shader.resource_path.get_file() in ["plant.gdshader", "halo.gdshader", "flame.gdshader", "beam.gdshader", "pool.gdshader"]:
				continue
			var f := mesh.get_faces()
			var xs := [g.global_transform]
			if g is MultiMeshInstance3D:
				xs = range(g.multimesh.instance_count).map(func(i: int) -> Transform3D: return g.global_transform * g.multimesh.get_instance_transform(i))
			for x: Transform3D in xs:
				var b: AABB = x * mesh.get_aabb()
				if not LAWNS.intersects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z)):
					continue
				for i in range(0, f.size(), 3):
					n += _stamp(im, x * f[i], x * f[i + 1], x * f[i + 2])
	for q in Build.marks:                       # and where somebody lies the grass is flat
		var p: Vector3 = Build.marks[q]["at"]
		if absf(p.y - w.height(p.x, p.z)) < 0.3 and str(Build.marks[q]["clip"]).left(4) in ["sun-", "lean", "hug-"]:
			for i in 400:
				var a := Vector2.from_angle(i * 2.4) * sqrt(i / 400.0) * 0.9
				_dot(im, p.x + a.x, p.z + a.y)
	var b := im.get_data()                      # what walls close in is taken as well: water poured in from the edge doesn't get there
	var wide := im.get_width()
	var seen := PackedByteArray()
	seen.resize(b.size())
	var todo := PackedInt32Array([0])
	seen[0] = 1
	while not todo.is_empty():
		var q := todo[-1]
		todo.remove_at(todo.size() - 1)
		for d: int in [-1, 1, -wide, wide]:
			var k := q + d
			if k < 0 or k >= b.size() or absi(k % wide - q % wide) > 1 or seen[k] == 1 or b[k] < 128:
				continue
			seen[k] = 1
			todo.append(k)
	for i in b.size():
		b[i] = 255 * seen[i]
	im = Image.create_from_data(wide, im.get_height(), false, Image.FORMAT_L8, b)
	im.save_png("res://data/lawn.png")
	DirAccess.rename_absolute(ProjectSettings.globalize_path("res://data/lawn.png"), ProjectSettings.globalize_path("res://data/lawn.bin"))
	print("[audit] lawn: ", n, " points taken")

func _dot(im: Image, x: float, z: float) -> void:
	var u := int((x - LAWNS.position.x) * 8.0)
	var v := int((z - LAWNS.position.y) * 8.0)
	if u >= 0 and v >= 0 and u < im.get_width() and v < im.get_height():
		im.set_pixel(u, v, Color.BLACK)

func _stamp(im: Image, a: Vector3, b: Vector3, c: Vector3) -> int:
	var lo := minf(a.y, minf(b.y, c.y))
	var hi := maxf(a.y, maxf(b.y, c.y))
	var g := w.height(a.x, a.z)
	if lo > g + 12.0 or hi < g - 12.0 or not LAWNS.has_point(Vector2(a.x, a.z)) and not LAWNS.has_point(Vector2(b.x, b.z)):
		return 0
	var steps := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.08), 1, 500)
	var n := 0
	for i in steps + 1:
		for j in steps + 1 - i:
			var p := a + (b - a) * (float(i) / steps) + (c - a) * (float(j) / steps)
			var h := p.y - w.height(p.x, p.z)
			if h > -0.03 and h < 0.13:
				_dot(im, p.x, p.z)
				n += 1
	return n

func _skip(m: MeshInstance3D) -> bool:
	if m.get_parent() == w and m.mesh is PlaneMesh or m == w.sea or not m.visible or m.mesh == null:
		return true
	var k := m.get_active_material(0)
	if k is ShaderMaterial and (k as ShaderMaterial).shader.resource_path.get_file() != "surface.gdshader":      # water, leaves, flames; walls and floors stay
		return true
	var p: Node = m
	while p != w and p != null:
		if p is Flame or p == w.life or p is Build.Afloat or str(p.name) in ["beam"]:
			return true
		p = p.get_parent()
	return false

func _collect() -> void:
	for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		if _skip(m):
			continue
		var top: Node3D = m
		while top.get_parent() != w.villa and top.get_parent() != w.places and top.get_parent() != w.nooks and top.get_parent() != w and top.get_parent() != null:
			top = top.get_parent()
		var id := top.get_instance_id()
		if not by_body.has(id):
			by_body[id] = {"name": _name(top, m), "node": top, "faces": PackedVector3Array(), "part": m.mesh is PrimitiveMesh}
			things.append(by_body[id])
		var f := m.mesh.get_faces()
		var x := m.global_transform
		var o := PackedVector3Array()
		o.resize(f.size())
		for i in f.size():
			o[i] = x * f[i]
		var all: PackedVector3Array = by_body[id]["faces"]
		all.append_array(o)
		by_body[id]["faces"] = all
	by_body.clear()
	for t: Dictionary in things:
		var f: PackedVector3Array = t["faces"]
		if f.is_empty():
			f = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		var box := AABB(f[0], Vector3.ZERO)
		for v in f:
			box = box.expand(v)
		t["box"] = box
		var b := StaticBody3D.new()
		b.collision_layer = LAYER
		b.collision_mask = 0
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		s.set_faces(f)
		var c := CollisionShape3D.new()
		c.shape = s
		b.add_child(c)
		add_child(b)
		t["rid"] = b.get_rid()
		by_body[b.get_rid()] = t
	for g in w.find_children("Ground", "StaticBody3D", false, false):
		(g as StaticBody3D).collision_layer |= LAYER
	for i in 4:
		await get_tree().physics_frame

func _name(top: Node3D, m: MeshInstance3D) -> String:
	var n := str(top.name)
	if n.begins_with("@"):
		n = m.mesh.get_class().trim_suffix("Mesh").to_lower()
	return n

func _at(t: Dictionary) -> String:
	var b: AABB = t["box"]
	return "%s (%.1f, %.2f, %.1f)" % [t["name"], b.get_center().x, b.position.y, b.get_center().z]

func _ray(a: Vector3, b: Vector3, not_: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, LAYER, not_)
	q.hit_back_faces = true
	q.hit_from_inside = false
	return space.intersect_ray(q)

func _some(f: PackedVector3Array, n: int) -> PackedVector3Array:
	if f.size() <= n:
		return f
	var out := PackedVector3Array()
	for i in n:
		out.append(f[int(float(i) * f.size() / n)])
	return out

func _float() -> void:
	var out := []
	for t: Dictionary in things:
		var me: Array[RID] = [t["rid"]]
		var f: PackedVector3Array = t["faces"]
		var box: AABB = t["box"]
		var low := PackedVector3Array()
		for v in f:
			if v.y < box.position.y + 0.02 + box.size.y * 0.01:
				low.append(v)
		var least := INF
		var most := -INF
		for v in _some(low, 60):
			var h := _ray(v + Vector3(0, 0.12, 0), v - Vector3(0, 6, 0), me)
			var g: float = v.y - h["position"].y if not h.is_empty() else 6.0
			least = minf(least, g)
			most = maxf(most, g)
		var touch := least < 0.03
		if not touch:
			for v in _some(f, 700):
				for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
					if not _ray(v - d * 0.02, v + d * 0.035, me).is_empty():
						touch = true
						break
				if touch:
					break
		if not touch:
			out.append([least + 100.0, "FLOATS  %s  %.2f above" % [_at(t), least]])
		elif not t["part"] and most > 0.05 and least < 0.5 and box.size.y < 6.0:
			out.append([most, "uneven  %s  gap %.2f..%.2f" % [_at(t), least, most]])
		elif not t["part"] and least > 0.03 and least < 90.0:
			out.append([least, "hangs   %s  %.2f above, touches something" % [_at(t), least]])
	_print(out)

func _overlap() -> void:
	var out := []
	for i in things.size():
		var a: Dictionary = things[i]
		if a["part"]:
			continue
		var hits := {}
		var f: PackedVector3Array = a["faces"]
		var step := maxi(1, f.size() / 3 / 2500)
		var k := 0
		var me: Array[RID] = [a["rid"]]
		while k + 2 < f.size():
			for e in [[k, k + 1], [k + 1, k + 2]]:
				var h := _ray(f[e[0]], f[e[1]], me)
				if not h.is_empty():
					var id = h["rid"]
					if not hits.has(id):
						hits[id] = [0, AABB(h["position"], Vector3.ZERO)]
					hits[id][0] += 1
					hits[id][1] = (hits[id][1] as AABB).expand(h["position"])
			k += 3 * step
		for id in hits:
			var b: AABB = hits[id][1]
			var other: String = _at(by_body[id]) if by_body.has(id) else "ground"
			var size := b.size.y * maxf(b.size.x, b.size.z)          # a line where it stands is fine; an area is not
			if other == "ground" and b.size.y < 0.35 or size < 0.004:
				continue
			out.append([size, "through %s  <->  %s   %s, %d edges, at %s" % [_at(a), other, b.size.snappedf(0.01), hits[id][0], b.get_center().snappedf(0.1)]])
	_print(out)

## Every plant: does it stand on the ground, is it dry, and is nothing built where it grows?
func _plants() -> void:
	var blob := FileAccess.get_file_as_bytes("res://data/island_plants.bin").to_float32_array()
	var spread := {"palm1": 0.45, "palm2": 0.4, "palm3": 0.35, "jungletree1": 1.0, "jungletree2": 0.45, "frangipani": 0.2, "bananaplant": 0.35, "bamboo": 0.7, "monstera_wild": 0.2, "fern": 0.2, "hibiscus": 0.12, "beachgrass": 0.3, "grass_tall": 0.12, "grass_low": 0.12, "rock": 0.9}
	for n in w.data["plants"]:
		var at: int = w.data["plants"][n][0]
		var count: int = w.data["plants"][n][1]
		var wet := []
		var up := []
		var built := []
		for i in count:
			var o := (at + i) * 5
			var p := Vector3(blob[o], blob[o + 1], blob[o + 2])
			var r: float = spread[n] * blob[o + 4]
			var gap := -INF
			for k in 6:
				var q := Vector2.from_angle(k * TAU / 6.0) * r
				gap = maxf(gap, p.y - w.height(p.x + q.x, p.z + q.y))
			if gap > 0.03:
				up.append([gap, p.snappedf(0.1)])
			var l := w.water(p + Vector3(0, 0.6, 0))
			if l > -100.0 and l > w.height(p.x, p.z) - 0.02 and n != "rock":
				wet.append(p.snappedf(0.1))
			var h := _ray(p + Vector3(0, 3.0, 0), p + Vector3(0, 0.15, 0), [])
			if not h.is_empty() and by_body.has(h["rid"]):
				built.append("%s %s" % [p.snappedf(0.1), by_body[h["rid"]]["name"]])
		up.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		print("[audit] %-14s %5d  lifted %d %s  wet %d %s  under something %d %s" % [n, count, up.size(), up.slice(0, 3), wet.size(), wet.slice(0, 3), built.size(), built.slice(0, 6)])

## Every place she can be in, with her skin worked out: how deep it goes into things and how far the parts that carry her are from them.
func _women(only: PackedStringArray) -> void:
	var out := []
	var who := "freya"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--who="):
			who = a.substr(6)
	for n: String in Build.marks:
		var k: Dictionary = Build.marks[n]
		if k["clip"] == "" or only.size() and n not in only:
			continue
		var her := Woman.make(who, k.get("wear", "day"))
		add_child(her)
		her.close = true
		her.jump_to(k["at"], k["yaw"], k["clip"])
		her.down = k.get("down", 0.0)
		for i in 3:
			await get_tree().process_frame
		for i in 60:
			her.animate(0.05)
		her.set_process(false)
		out.append(touching(her, n, k))
		if "--soles" in OS.get_cmdline_user_args():       # what the feet of the clip do
			for q: String in ["L", "R"]:
				var a: Vector3 = her._rest["foot" + q]
				var t: Vector3 = her._rest["toe" + q]
				var f: Transform3D = her.motion.x["foot" + q]
				print("[audit]   %s %s heel %.3f ball %.3f tip %.3f  mark %.3f" % [n, q, (f * Vector3(a.x, 0, a.z + 0.05)).y, (f * Vector3(t.x, 0, t.z)).y, ((her.motion.x["toe" + q] as Transform3D) * Vector3(t.x, 0, t.z - 0.05)).y, her._hip])
		her.free()
	_print(out)

const PARTS := {"seat": ["Hip", "Pelvis"], "thighs": ["L_Thigh", "R_Thigh"], "elbows": ["L_Forearm", "R_Forearm"], "feet": ["L_Foot", "R_Foot", "L_ToeBase", "R_ToeBase"], "calves": ["L_Calf", "R_Calf"], "hands": ["L_Hand", "R_Hand"], "back": ["Waist", "Spine01", "Spine02"]}
func touching(her: Woman, n: String, k: Dictionary) -> Array:
	var skel := her.skel
	var parts := {}
	for p in PARTS:
		parts[p] = [INF, 0.0]           # least gap below it, deepest point under a surface
	var where := {}
	var ext := {}                        # every part in her own directions: lowest point, foremost, hindmost
	for mi: MeshInstance3D in her.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or not (str(mi.name).begins_with("body") or str(mi.name) == "head") or mi.skin == null:
			continue
		var bind := []
		var bone := []
		for b in mi.skin.get_bind_count():
			var id := mi.skin.get_bind_bone(b)
			if id < 0:
				id = skel.find_bone(mi.skin.get_bind_name(b))
			bone.append(skel.get_bone_name(id))
			bind.append(skel.global_transform * skel.get_bone_global_pose(id) * mi.skin.get_bind_pose(b))
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bi.size() / v.size()
			for i in range(0, v.size(), maxi(1, v.size() / 2500)):
				var p := Vector3.ZERO
				var best := 0.0
				var main := ""
				for j in per:
					var q := bw[i * per + j]
					if q > 0.0:
						p += (bind[bi[i * per + j]] as Transform3D) * v[i] * q
						if q > best:
							best = q
							main = bone[bi[i * per + j]]
				for part in PARTS:
					if (PARTS[part] as Array).any(func(b: String) -> bool: return main.begins_with(b)):
						var lp := her.global_transform.affine_inverse() * p
						if not ext.has(part):
							ext[part] = [lp, lp, lp]
						if lp.y < ext[part][0].y:
							ext[part][0] = lp
						if lp.z < ext[part][1].z:
							ext[part][1] = lp
						if lp.z > ext[part][2].z:
							ext[part][2] = lp
						var h := _ray(p + Vector3(0, 0.30, 0), p - Vector3(0, 1.5, 0), [])
						if h.is_empty():
							continue
						var g: float = p.y - h["position"].y
						if g < parts[part][0]:
							parts[part][0] = g
							where[part] = p.snappedf(0.01)
	var text := "%-14s %-16s" % [n, k["clip"]]
	var bad := 0.0
	for p in parts:
		text += "  %s %+.2f" % [p, parts[p][0]]
	if "--shape" in OS.get_cmdline_user_args():
		for part in ext:
			text += "\n[audit]      %-7s lowest y %+.2f at x %+.2f z %+.2f   z from %+.2f to %+.2f   gap at %s" % [part, ext[part][0].y, ext[part][0].x, ext[part][0].z, ext[part][1].z, ext[part][2].z, where.get(part, "-")]
	var least := INF
	for p in parts:
		least = minf(least, parts[p][0])
	bad = maxf(-least, least)
	return [bad, text]

func _print(out: Array) -> void:
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for q in out:
		print("[audit] ", q[1])

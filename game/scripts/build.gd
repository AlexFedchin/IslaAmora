class_name Build
extends Node3D
## Helpers for places made in code: boxes with real textures, stairs, glass, railings,
## furniture with simple collision, walking points and things to use.

## Where people can walk indoors: name -> Vector3; links: "a b" (outdoors comes from island.json).
static var nodes := {}
static var links: Array[String] = []
## Where somebody can stand, sit or dance: name -> {at, yaw, clip}
static var marks := {}
## What the player can use: {at, reach, text, call, when}
static var uses: Array[Dictionary] = []

var body: StaticBody3D

static func reset() -> void:
	nodes.clear()
	links.clear()
	marks.clear()
	uses.clear()

func _solid() -> StaticBody3D:
	if body == null:
		body = StaticBody3D.new()
		add_child(body)
	return body

func col(center: Vector3, size: Vector3, basis_ := Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size.abs().max(Vector3.ONE * 0.02)
	cs.shape = b
	cs.transform = Transform3D(basis_, center)
	_solid().add_child(cs)

## A box between two corners.
func box(a: Vector3, b: Vector3, m: Material, solid := true) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = (b - a).abs()
	bm.material = m
	g.mesh = bm
	g.position = (a + b) * 0.5
	add_child(g)
	if solid:
		col(g.position, bm.size)
	return g

func cyl(at: Vector3, r: float, h: float, m: Material, solid := true, r2 := -1.0) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if r2 < 0.0 else r2
	c.height = h
	c.radial_segments = 32
	c.material = m
	g.mesh = c
	g.position = at + Vector3(0, h * 0.5, 0)
	add_child(g)
	if solid:
		var cs := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = r
		s.height = h
		cs.shape = s
		cs.position = g.position
		_solid().add_child(cs)
	return g

## A wall along x or z with holes: [from, to, bottom, top] along the wall.
func wall(a: Vector3, b: Vector3, thick: float, m: Material, holes := []) -> void:
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var p0: float = a.x if along_x else a.z
	var p1: float = b.x if along_x else b.z
	var off: float = a.z if along_x else a.x
	var piece := func(s0: float, s1: float, y0: float, y1: float) -> void:
		if s1 - s0 < 0.01 or y1 - y0 < 0.01:
			return
		if along_x:
			box(Vector3(s0, y0, off - thick * 0.5), Vector3(s1, y1, off + thick * 0.5), m)
		else:
			box(Vector3(off - thick * 0.5, y0, s0), Vector3(off + thick * 0.5, y1, s1), m)
	var at := p0
	holes.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for h in holes:
		piece.call(at, h[0], a.y, b.y)
		piece.call(h[0], h[1], a.y, h[2])
		piece.call(h[0], h[1], h[3], b.y)
		at = h[1]
	piece.call(at, p1, a.y, b.y)

## Glass from floor to ceiling with thin dark frames; `open`: [from, to] stretches without glass.
func glazing(a: Vector3, b: Vector3, step: float, open := [], frame: Material = null) -> void:
	if frame == null:
		frame = Mats.flat(Color(0.045, 0.045, 0.05), 0.4, 0.6)
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var len := absf(b.x - a.x) if along_x else absf(b.z - a.z)
	var n := maxi(1, roundi(len / step))
	var dir := Vector3.RIGHT if along_x else Vector3.BACK
	var side := Vector3.BACK if along_x else Vector3.RIGHT
	var from := Vector3(minf(a.x, b.x), a.y, minf(a.z, b.z))
	var h := b.y - a.y
	var t := side * 0.035
	box(from - t + Vector3(0, h - 0.07, 0), from + dir * len + t + Vector3(0, h, 0), frame, false)
	for i in n + 1:
		var p := from + dir * (len * i / n)
		box(p - dir * 0.025 - t, p + dir * 0.025 + t + Vector3(0, h, 0), frame, false)
	for i in n:
		var p0 := from + dir * (len * i / n)
		var p1 := from + dir * (len * (i + 1) / n)
		var mid: float = (p0 + p1).dot(dir) * 0.5
		var gap := false
		for o in open:
			if mid > o[0] and mid < o[1]:
				gap = true
		if gap:
			continue
		box(p0 - side * 0.008 + Vector3(0, 0.03, 0), p1 + side * 0.008 + Vector3(0, h - 0.07, 0), Mats.glass(), false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box(p0 - t, p1 + t + Vector3(0, 0.03, 0), frame, false)
		col((p0 + p1) * 0.5 + Vector3(0, h * 0.5, 0), dir * p0.distance_to(p1) + side * 0.1 + Vector3(0, h, 0))

func rail(a: Vector3, b: Vector3, h := 1.0) -> void:
	var steel := Mats.pbr("Metal012", 1.0, Color(0.8, 0.8, 0.82), {"metal": 0.9})
	var d := (b - a)
	var n := maxi(1, roundi(d.length() / 1.8))
	var dir := d.normalized()
	var side := dir.cross(Vector3.UP).abs()
	for i in n:
		var p0 := a + d * (float(i) / n) + dir * 0.03
		var p1 := a + d * (float(i + 1) / n) - dir * 0.03
		box(p0 - side * 0.008 + Vector3(0, 0.05, 0), p1 + side * 0.008 + Vector3(0, h - 0.03, 0), Mats.glass(Color(0.78, 0.92, 0.92, 0.12)), false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(a - side * 0.025 + Vector3(0, h - 0.03, 0), b + side * 0.025 + Vector3(0, h + 0.01, 0), steel, false)
	col((a + b) * 0.5 + Vector3(0, h * 0.5 + 0.1, 0), d.abs() + side * 0.12 + Vector3(0, h + 0.2, 0))

## Steps from a (bottom, middle of the first edge) to b (top edge), with a smooth ramp to walk on.
func steps(a: Vector3, b: Vector3, width: float, m: Material, solid_under := false) -> void:
	var rise := b.y - a.y
	var n := roundi(rise / 0.18)
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var dir := flat.normalized()
	var side := dir.cross(Vector3.UP).abs()
	var run := flat.length() / n
	for i in n:
		var p := a + dir * run * i
		var top := a.y + rise * (i + 1) / n
		var q := p + dir * (run + 0.02)
		var low := a.y - 0.4 if solid_under else top - 0.09
		box(Vector3(p.x, low, p.z) - side * width * 0.5, Vector3(q.x, top, q.z) + side * width * 0.5, m, false)
	var len := (b - a).length()
	var up := (b - a).normalized()
	var bs := Basis(side.cross(up).cross(up).normalized(), side.cross(up).normalized(), up).orthonormalized()
	bs = Basis.looking_at(up, Vector3.UP)
	col((a + b) * 0.5 - bs.y * 0.10, Vector3(width, 0.2, len + 0.1), bs)

## A model with a box to bump into. `flat`: no collision.
func put(n: String, at: Vector3, yaw := 0.0, o := {}) -> Node3D:
	var g := Props.make(n, o)
	g.position = at
	g.rotation.y = deg_to_rad(yaw)
	add_child(g)
	var s: Vector3 = g.get_meta("size")
	if not o.get("flat", false) and s.y > 0.25:
		var k: float = o.get("slim", 0.92)
		col(at + Vector3(0, s.y * 0.5, 0), Vector3(s.x * k, s.y, s.z * k), Basis(Vector3.UP, g.rotation.y))
	var reach: float = o.get("far", clampf(maxf(s.x, maxf(s.y, s.z)) * 45.0, 18.0, 260.0))
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = reach
		if maxf(s.x, maxf(s.y, s.z)) < 0.6:
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return g

func paint(g: Node3D, m: Material, only := "") -> void:
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if only == "" or str(mi.name).contains(only):
			mi.material_override = m

func node(n: String, at: Vector3, to := "") -> void:
	nodes[n] = at
	for t in to.split(" ", false):
		links.append("%s %s" % [n, t])

## yaw 180 looks south, to the sea. `you`: where you stand in a scene here, seen from her (default: in front of her).
## `more`: wear (an outfit that goes with the place), seat (how much lower your eyes are), laps [a, b] (swims to and fro),
## face (her mood there), far (she can be talked to from this far).
func mark(n: String, at: Vector3, yaw := 0.0, clip := "", you := Vector3.INF, more := {}) -> void:
	marks[n] = {"at": at, "yaw": deg_to_rad(yaw), "clip": clip, "you": you}
	marks[n].merge(more)

## A beach towel lying on the sand (or on a lounger): soft stripes, a little uneven.
func towel(at: Vector3, yaw: float, a: Color, b: Color, size := Vector2(0.95, 1.95)) -> MeshInstance3D:
	var im := Image.create(64, 128, true, Image.FORMAT_RGB8)
	for y in 128:
		for x in 64:
			var v := y / 128.0
			var stripe := fposmod(v * 9.0, 1.0) < 0.5
			var c := a if stripe else b
			if v < 0.05 or v > 0.95:
				c = b
			var weave := 0.94 + 0.06 * ((x + y) % 2)
			im.set_pixel(x, y, c * weave)
	im.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.normal_enabled = true
	m.normal_texture = (Mats.pbr("Fabric032", 0.3) as StandardMaterial3D).normal_texture
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 8
	var nz := 16
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	for z in nz + 1:
		for x in nx + 1:
			var u := Vector2(x / float(nx), z / float(nz))
			var q := Vector3((u.x - 0.5) * size.x, 0.0, (u.y - 0.5) * size.y)
			q.x += sin(u.y * 9.0 + at.x) * 0.012
			var wp := at + turn * q
			var h := 0.012 + 0.010 * absf(sin(u.x * 11.0 + u.y * 5.0 + at.z)) * float(x % 2)
			if World.me and World.me.heights.size() and absf(World.me.height(wp.x, wp.z) - at.y) < 0.35:
				h += World.me.height(wp.x, wp.z) - at.y      # it lies on the sand as the sand lies
			st.set_uv(u)
			st.add_vertex(q + Vector3(0, h, 0))
	for z in nz:
		for x in nx:
			var i := z * (nx + 1) + x
			for k in [i, i + 1, i + nx + 1, i + 1, i + nx + 2, i + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var g := MeshInstance3D.new()
	g.mesh = st.commit()
	g.material_override = m
	g.position = at
	g.basis = turn
	g.visibility_range_end = 70.0
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(g)
	return g

## Something that lies on the water and rocks with it.
class Afloat extends Node3D:
	var home := Vector3.ZERO
	var _k := randf() * TAU
	func _process(_dt: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_to(home) > 60.0:
			return
		var t := Time.get_ticks_msec() * 0.001 + _k
		position = home + Vector3(sin(t * 0.21) * 0.25, sin(t * 1.3) * 0.018, cos(t * 0.17) * 0.25)
		rotation = Vector3(sin(t * 0.9) * 0.025, _k + sin(t * 0.13) * 0.5, sin(t * 1.1 + 1.0) * 0.03)

func afloat(n: String, at: Vector3, o := {}) -> Afloat:
	var a := Afloat.new()
	var g := Props.make(n, o)
	g.position.y = -float(o.get("sink", 0.06))
	a.add_child(g)
	a.home = at
	a.position = at
	add_child(a)
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 80.0
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return a

static func use(id: String, at: Vector3, text: String, call: Callable, reach := 2.2, when := Callable()) -> void:
	uses.append({"id": id, "at": at, "text": text, "call": call, "reach": reach, "when": when})

static func unuse(id: String) -> void:
	uses = uses.filter(func(u: Dictionary) -> bool: return u["id"] != id)

func text3(s: String, at: Vector3, yaw: float, size := 0.3, c := Color.WHITE, font := "") -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = load("res://assets/ui/title.ttf") if font == "" else load(font)
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = c
	l.outline_size = 0
	l.shaded = false
	l.position = at
	l.rotation.y = deg_to_rad(yaw)
	l.visibility_range_end = 60.0
	add_child(l)
	return l

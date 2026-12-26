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
func mark(n: String, at: Vector3, yaw := 0.0, clip := "", you := Vector3.INF) -> void:
	marks[n] = {"at": at, "yaw": deg_to_rad(yaw), "clip": clip, "you": you}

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

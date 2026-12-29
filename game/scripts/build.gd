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

## A wall along x or z with holes: [from, to, bottom, top] along the wall. `trim`: skirting boards, door frames and window sills of this,
## on the sides in `where` (-1, 1: towards smaller or larger x or z).
func wall(a: Vector3, b: Vector3, thick: float, m: Material, holes := [], trim: Material = null, where := [-1, 1]) -> void:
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
	if trim == null:
		return
	var bar := func(s0: float, s1: float, y0: float, y1: float, t0: float, t1: float) -> void:
		if along_x:
			box(Vector3(s0, y0, off + t0), Vector3(s1, y1, off + t1), trim, false)
		else:
			box(Vector3(off + t0, y0, s0), Vector3(off + t1, y1, s1), trim, false)
	var h2 := thick * 0.5
	at = p0
	for h: Array in holes + [[p1, p1, a.y, a.y]]:
		if h[2] > a.y + 0.05:                  # a window: a sill that stands out a little, the skirting runs on below it
			for d: float in where:
				bar.call(h[0] - 0.05, h[1] + 0.05, h[2] - 0.035, h[2] + 0.004, d * (h2 - 0.02), d * (h2 + 0.05))
			continue
		for d: float in where:                 # 2 mm short of the wall's own ends and off its underside, or the two flicker
			if h[0] - at > 0.05:
				bar.call(at + (0.002 if at == p0 else 0.0), h[0] - (0.075 if h[1] > h[0] else 0.002), a.y + 0.002, a.y + 0.085, d * (h2 - 0.01), d * (h2 + 0.014))
		if h[1] > h[0]:                        # a doorway: jambs and a head
			bar.call(h[0] - 0.075, h[0] + 0.02, a.y + 0.002, h[3] + 0.075, -h2 - 0.02, h2 + 0.02)
			bar.call(h[1] - 0.02, h[1] + 0.075, a.y + 0.002, h[3] + 0.075, -h2 - 0.02, h2 + 0.02)
			bar.call(h[0] + 0.02, h[1] - 0.02, h[3] - 0.02, h[3] + 0.075, -h2 - 0.02, h2 + 0.02)
		at = h[1] + 0.075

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
## It never stands exactly at the height asked for: its underside and the floor in one plane flicker wherever one can look in or under it.
## Big things go 3 mm into the floor, small ones 1 mm (they stand on the big ones too), and what is as thin as paper lies 1.5 mm over it.
func put(n: String, at: Vector3, yaw := 0.0, o := {}) -> Node3D:
	var g := Props.make(n, o)
	g.position = at
	g.rotation.y = deg_to_rad(yaw)
	add_child(g)
	var s: Vector3 = g.get_meta("size")
	g.position.y += 0.0015 if s.y < 0.03 else (-0.002 if s.y < 0.5 else -0.003)
	if not o.get("flat", false) and s.y > 0.25:
		var k: float = o.get("slim", 0.92)
		col(at + Vector3(0, s.y * 0.5, 0), Vector3(s.x * k, s.y, s.z * k), Basis(Vector3.UP, g.rotation.y))
	var reach: float = o.get("far", clampf(maxf(s.x, maxf(s.y, s.z)) * 45.0, 18.0, 260.0))
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = reach
		if maxf(s.x, maxf(s.y, s.z)) < 0.6:
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return g

## Like put(), but it leans as the ground does (`sink`: how deep it sits). For long things on a slope.
func lay(n: String, x: float, z: float, yaw := 0.0, o := {}, sink := 0.0) -> Node3D:
	var at := Vector3(x, World.me.height(x, z), z)
	var g := put(n, at, yaw, o.merged({"flat": true}, true))
	var s: Vector3 = g.get_meta("size")
	g.basis = slope(x, z, yaw, s.x * 0.5, s.z * 0.5)
	g.position = at - g.basis.y * sink
	if not o.get("flat", false):
		var k: float = o.get("slim", 0.92)
		col(at + g.basis.y * (s.y * 0.5 - sink), Vector3(s.x * k, s.y, s.z * k), g.basis)
	return g

## Turned by `yaw` and tilted like the ground under a thing that reaches so far to both sides.
static func slope(x: float, z: float, yaw: float, rx: float, rz: float) -> Basis:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var w := World.me
	var a := b.x * maxf(rx, 0.1)
	var c := b.z * maxf(rz, 0.1)
	a.y = (w.height(x + a.x, z + a.z) - w.height(x - a.x, z - a.z)) * 0.5
	c.y = (w.height(x + c.x, z + c.z) - w.height(x - c.x, z - c.z)) * 0.5
	var up := c.cross(a).normalized()
	var ax := a.normalized()
	return Basis(ax, up, ax.cross(up))

## Wires with bulbs: from a to b, hanging through in the middle. A bulb every `gap` metres, each in a socket under the wire.
static var _bulb_m := {}
func string_lights(a: Vector3, b: Vector3, sag := 0.5, gap := 0.55) -> void:
	var w := World.me
	if _bulb_m.is_empty() or not is_instance_valid(_bulb_m.get("w")):
		var glow := Mats.lamp(Color(1.0, 0.74, 0.40), 7.0).duplicate() as StandardMaterial3D
		glow.albedo_color = Color(1.0, 0.93, 0.80)
		glow.roughness = 0.15
		w.glows.append([glow, 7.0, false])
		var s := SphereMesh.new()              # a small pear
		s.radius = 0.028
		s.height = 0.072
		s.radial_segments = 12
		s.rings = 6
		s.material = glow
		var c := CylinderMesh.new()
		c.bottom_radius = 0.016
		c.top_radius = 0.012
		c.height = 0.045
		c.radial_segments = 8
		c.rings = 0
		c.material = Mats.flat(Color(0.03, 0.03, 0.035), 0.6)
		_bulb_m = {"w": w, "bulb": s, "cap": c}
	var len := a.distance_to(b)
	var at := func(t: float) -> Vector3: return a.lerp(b, t) - Vector3(0, 4.0 * t * (1.0 - t) * sag, 0)
	var n := maxi(8, int(len * 2.5))
	var pts := PackedVector3Array()
	for i in n + 1:
		pts.append(at.call(float(i) / n))
	rope(pts, 0.006, Mats.flat(Color(0.03, 0.03, 0.035), 0.6)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var count := maxi(1, int((len - 0.3) / gap))
	for kind: String in ["bulb", "cap"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _bulb_m[kind]
		mm.instance_count = count
		for i in count:
			var p: Vector3 = at.call((i + 0.5) / count)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p - Vector3(0, 0.074 if kind == "bulb" else 0.024, 0)))
			if kind == "bulb":
				w.halo(p - Vector3(0, 0.074, 0), 0.34, Color(1.0, 0.66, 0.30), 0.22)
		var g := MultiMeshInstance3D.new()
		g.multimesh = mm
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.visibility_range_end = 140.0
		add_child(g)

## A round rope or wire through these points.
func rope(pts: PackedVector3Array, r: float, m: Material, sides := 5) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var s := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var u := s.cross(d)
		for k in sides:
			var a := TAU * k / sides
			var o := s * cos(a) + u * sin(a)
			st.set_normal(o)
			st.set_uv(Vector2(float(k) / sides, i))
			st.set_tangent(Plane(d.x, d.y, d.z, 1.0))
			st.add_vertex(pts[i] + o * r)
	for i in pts.size() - 1:
		for k in sides:
			var a := i * sides + k
			var b := i * sides + (k + 1) % sides
			for q in [a, b, a + sides, b, b + sides, a + sides]:
				st.add_index(q)
	var g := MeshInstance3D.new()
	g.mesh = st.commit()
	g.material_override = m
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.visibility_range_end = 120.0
	add_child(g)
	return g

func sagging(a: Vector3, b: Vector3, sag: float, n := 12) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(b, t) - Vector3(0, 4.0 * t * (1.0 - t) * sag, 0))
	return out

## A low garden lamp: a post, a frosted glass and a little roof.
func bollard(p: Vector3, m: Material, light: Material) -> void:
	cyl(p - Vector3(0, 0.12, 0), 0.075, 0.15, Mats.pbr("Concrete034", 0.8, Color(0.62, 0.60, 0.57)), false)
	cyl(p + Vector3(0, 0.03, 0), 0.042, 0.42, m, false)
	cyl(p + Vector3(0, 0.45, 0), 0.056, 0.012, m, false)
	cyl(p + Vector3(0, 0.462, 0), 0.045, 0.12, light, false)
	for i in 3:
		var a := i * TAU / 3.0
		cyl(p + Vector3(cos(a) * 0.052, 0.46, sin(a) * 0.052), 0.005, 0.125, m, false)
	cyl(p + Vector3(0, 0.582, 0), 0.088, 0.035, m, false, 0.03)
	World.me.halo(p + Vector3(0, 0.52, 0), 0.9, Color(1.0, 0.66, 0.32), 0.20)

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
	var sand := World.me and World.me.heights.size() and absf(World.me.height(at.x, at.z) - at.y) < 0.12      # not on a deck just above it
	for z in nz + 1:
		for x in nx + 1:
			var u := Vector2(x / float(nx), z / float(nz))
			var q := Vector3((u.x - 0.5) * size.x, 0.0, (u.y - 0.5) * size.y)
			q.x += sin(u.y * 9.0 + at.x) * 0.012
			var wp := at + turn * q
			var h := 0.012 + 0.010 * absf(sin(u.x * 11.0 + u.y * 5.0 + at.z)) * float(x % 2)
			if sand and absf(World.me.height(wp.x, wp.z) - at.y) < 0.35:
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
	var calm := 1.0          # how much less than an air mattress it turns and drifts
	var yaw := INF           # a boat on its rope keeps its heading
	var _k := randf() * TAU
	func _process(_dt: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_to(home) > 60.0:
			return
		var t := Time.get_ticks_msec() * 0.001 + _k
		position = home + Vector3(sin(t * 0.21) * 0.25 / calm, sin(t * 1.3) * 0.018, cos(t * 0.17) * 0.25 / calm)
		rotation = Vector3(sin(t * 0.9) * 0.025, (_k if yaw == INF else yaw) + sin(t * 0.13) * 0.5 / calm, sin(t * 1.1 + 1.0) * 0.03)

func afloat(n: String, at: Vector3, o := {}) -> Afloat:
	var a := Afloat.new()
	var g := Props.make(n, o)
	g.position.y = -float(o.get("sink", 0.06))
	a.add_child(g)
	a.home = at
	a.calm = o.get("calm", 1.0)
	if o.has("yaw"):
		a.yaw = deg_to_rad(o["yaw"])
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

## A lantern with a candle in it: the flame, its light and its shine.
func lantern_at(p: Vector3, yaw := 0.0, size := 0.5, e := 0.8, reach := 4.5) -> void:
	put("lanternfloor", p, yaw, {"size": size, "flat": true})
	var m: StandardMaterial3D = Mats.lamp(Color(1.0, 0.62, 0.24), 6.0).duplicate()
	World.me.glows.append([m, 6.0, true])
	cyl(p + Vector3(0, size * 0.10, 0), size * 0.07, size * 0.22, m, false, size * 0.055).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	World.me.lamp(p + Vector3(0, size * 0.9, 0), Color(1.0, 0.68, 0.36), e, reach, {"fire": true})
	World.me.halo(p + Vector3(0, size * 0.42, 0), size * 2.4, Color(1.0, 0.58, 0.24), 0.26, true)

## A low cupboard between two corners, its doors towards `front` ("x", "-x", "z", "-z"): a dark plinth, a top that stands out, gaps between the doors, handles.
func cabinet(a: Vector3, b: Vector3, m: Material, front: String, doors := 3, top: Material = null) -> void:
	var dark := Mats.flat(Color(0.03, 0.028, 0.026), 0.7)
	var brass := Mats.flat(Color(0.72, 0.56, 0.30), 0.35, 0.9)
	var out := 1.0 if not front.begins_with("-") else -1.0
	var on_x := front.ends_with("x")
	box(a + Vector3(0.05, 0, 0.05), Vector3(b.x - 0.05, a.y + 0.08, b.z - 0.05), dark, false)
	box(Vector3(a.x, a.y + 0.08, a.z), Vector3(b.x, b.y - 0.035, b.z), dark)
	box(Vector3(a.x - 0.012, b.y - 0.035, a.z - 0.012), Vector3(b.x + 0.012, b.y, b.z + 0.012), top if top else m)
	var face: float = (b.x if out > 0.0 else a.x) if on_x else (b.z if out > 0.0 else a.z)
	var p0: float = a.z if on_x else a.x
	var p1: float = b.z if on_x else b.x
	for i in doors:
		var s0 := lerpf(p0, p1, float(i) / doors) + 0.004
		var s1 := lerpf(p0, p1, float(i + 1) / doors) - 0.004
		var h := lerpf(s0, s1, 0.86 if i % 2 == 0 else 0.14)
		if on_x:
			box(Vector3(face, a.y + 0.09, s0), Vector3(face + out * 0.018, b.y - 0.045, s1), m, false)
			box(Vector3(face + out * 0.018, b.y - 0.22, h - 0.006), Vector3(face + out * 0.036, b.y - 0.10, h + 0.006), brass, false)
		else:
			box(Vector3(s0, a.y + 0.09, face), Vector3(s1, b.y - 0.045, face + out * 0.018), m, false)
			box(Vector3(h - 0.006, b.y - 0.22, face + out * 0.018), Vector3(h + 0.006, b.y - 0.10, face + out * 0.036), brass, false)
	if on_x:                              # and the back: a cupboard in the middle of a room is seen from there
		var bx: float = a.x if out > 0.0 else b.x
		box(Vector3(bx - 0.006, a.y + 0.077, a.z), Vector3(bx + 0.006, b.y - 0.035, b.z), m, false)
	else:
		var bz: float = a.z if out > 0.0 else b.z
		box(Vector3(a.x, a.y + 0.077, bz - 0.006), Vector3(b.x, b.y - 0.035, bz + 0.006), m, false)
	var d0 := 0.003 if out < 0.0 else 0.0     # not quite to the front, where the dark gap beside the doors is
	var d1 := 0.003 - d0
	for q in [a, b]:                      # the ends in wood too
		if on_x:
			box(Vector3(a.x + d0, a.y + 0.077, q.z - 0.004), Vector3(b.x - d1, b.y - 0.035, q.z + 0.004), m, false)
		else:
			box(Vector3(q.x - 0.004, a.y + 0.077, a.z + d0), Vector3(q.x + 0.004, b.y - 0.035, b.z - d1), m, false)

## Metal that came out black or mirror-like: skin it down to what it should be. `metal`, `rough`: new values.
func tame(g: Node3D, metal := 0.0, rough := -1.0, tint := Color.WHITE, only := "") -> Node3D:
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if only != "" and not str(g.get_path_to(mi)).contains(only):
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m:
				m = m.duplicate()
				m.metallic = metal
				if metal == 0.0:
					m.metallic_texture = null
				if rough >= 0.0:
					m.roughness = rough
					m.roughness_texture = null
				m.albedo_color *= tint
				mi.set_surface_override_material(i, m)
	return g

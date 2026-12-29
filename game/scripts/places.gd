class_name Places
extends Build
## Everything outside the villa: beach bar, bonfire, surf shack, dock, lab,
## lagoon with its waterfall, gazebo, lighthouse, cliff bench, secret cove.

const WARM := Color(1.0, 0.72, 0.42)
var w: World
var wood: Material
var old: Material
var hemp: Material
var white: Material
var thatch: Material
var lanterns: Array[Node3D] = []

func _materials() -> void:
	w = World.me
	wood = Mats.pbr("Planks012", 1.6, Color(0.80, 0.62, 0.45))
	old = Mats.pbr("Planks012", 1.4, Color(0.86, 0.77, 0.67))
	hemp = Mats.pbr("Rope001", 0.4, Color(0.9, 0.8, 0.62))
	white = Mats.pbr("Planks012", 1.8, Color(0.90, 0.90, 0.87), {"paint": 1})
	thatch = Mats.pbr("Rope001", 0.7, Color(0.78, 0.62, 0.38))

func build() -> void:
	name = "Places"
	_materials()
	for f in [_bar, _bonfire, _surf, _dock, _lab, _lagoon, _gazebo, _lighthouse, _cliff, _cove, _paths, _shore]:
		f.call()
		await get_tree().process_frame
	for n in w.data["nodes"]:
		var p: Array = w.data["nodes"][n]
		nodes[n] = Vector3(p[0], p[1], p[2])
	var shack := w.spot("surf")
	nodes["surf"] = g(shack.x - 5.4, shack.z - 5.4)
	for e: String in w.data["lines"]:         # along the paths as they are drawn, not straight across
		var pts: Array = w.data["lines"][e]
		var last := e.get_slice(" ", 0)
		for i in range(1, pts.size() - 1):
			var n := "%s %d" % [e.replace(" ", "/"), i]
			n = n.replace(" ", "#")
			nodes[n] = g(pts[i][0], pts[i][1])
			if absf(pts[i][0] - shack.x) < 5.4 and absf(pts[i][1] - shack.z) < 5.4:      # behind the surf shack, not through it
				nodes[n] = g(pts[i][0], shack.z - 5.4)
			links.append(last + " " + n)
			last = n
		links.append(last + " " + e.get_slice(" ", 1))

func g(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, w.height(x, z) + up, z)

func fire(at: Vector3, size: float, o := {}) -> Flame:
	var f := Flame.make(size, o)
	f.position = at
	add_child(f)
	w.halo(at + Vector3(0, 0.36 * size, 0), 1.5 * size + 0.5, Color(1.0, 0.52, 0.20), 0.30, true)
	return f

func torch(x: float, z: float, h := 1.8) -> void:
	var p := g(x, z, -0.05)
	put("torch", p, 0, {"size": h, "slim": 0.2})
	fire(p + Vector3(0, h + 0.02, 0), 0.5)

func glow(c: Color, e: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = Mats.lamp(c, e).duplicate()
	w.glows.append([m, e, false])
	return m

## A cup hook lamp on a cord: a woven shade with a bulb in it.
func hanging(p: Vector3, cord: float) -> void:
	cyl(p + Vector3(0, 0.18, 0), 0.006, cord, Mats.flat(Color(0.05, 0.04, 0.035), 0.8), false)
	cyl(p, 0.13, 0.18, thatch, false, 0.035).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.08
	sm.radial_segments = 12
	sm.rings = 6
	sm.material = _warm()
	bulb.mesh = sm
	bulb.position = p + Vector3(0, 0.01, 0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)
	w.halo(p, 0.8, Color(1.0, 0.66, 0.32), 0.24)

var _warm_m: StandardMaterial3D
func _warm() -> StandardMaterial3D:
	if _warm_m == null:
		_warm_m = glow(WARM, 4.0)
	return _warm_m

## Platform on posts, level at y.
func deck(x0: float, z0: float, x1: float, z1: float, y: float, m: Material = null) -> void:
	box(Vector3(x0, y - 0.12, z0), Vector3(x1, y, z1), m if m else wood)
	var nx := maxi(2, int((x1 - x0) / 2.4) + 1)
	var nz := maxi(2, int((z1 - z0) / 2.4) + 1)
	for i in nx:
		for k in nz:
			var x := lerpf(x0 + 0.12, x1 - 0.12, float(i) / (nx - 1))
			var z := lerpf(z0 + 0.12, z1 - 0.12, float(k) / (nz - 1))
			var h := w.height(x, z) - 0.6
			box(Vector3(x - 0.08, h, z - 0.08), Vector3(x + 0.08, y - 0.12, z + 0.08), old, false)
	for k in nz:                                 # beams from post to post, and a board round the edge
		var z := lerpf(z0 + 0.12, z1 - 0.12, float(k) / (nz - 1))
		box(Vector3(x0 + 0.03, y - 0.27, z - 0.05), Vector3(x1 - 0.03, y - 0.12, z + 0.05), old, false)
	var e: Material = m if m else wood
	box(Vector3(x0 - 0.03, y - 0.19, z0 - 0.03), Vector3(x1 + 0.03, y - 0.012, z0), e, false)
	box(Vector3(x0 - 0.03, y - 0.19, z1), Vector3(x1 + 0.03, y - 0.012, z1 + 0.03), e, false)
	box(Vector3(x0 - 0.03, y - 0.19, z0), Vector3(x0, y - 0.012, z1), e, false)
	box(Vector3(x1, y - 0.19, z0), Vector3(x1 + 0.03, y - 0.012, z1), e, false)

## Something leaning: `lean` tips its top towards the +z side of its own yaw.
func lean(n: String, at: Vector3, yaw: float, by: float, o := {}) -> Node3D:
	var q := put(n, at, yaw, {"flat": true}.merged(o))
	q.basis = q.basis * Basis(Vector3.RIGHT, by)
	return q

## A life ring on a post or a wall that faces `yaw`.
func life_ring(at: Vector3, yaw: float) -> void:
	var q := tame(put("lifering", Vector3.ZERO, 0, {"flat": true, "size": 0.68}), 0.0, 0.6)
	q.basis = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -PI * 0.5)
	q.position = at

func _bar() -> void:
	var b := w.spot("bar")
	var y := b.y + 0.35
	deck(b.x - 6.5, b.z - 4.5, b.x + 6.5, b.z + 3.6, y)
	steps(Vector3(b.x, w.height(b.x, b.z + 4.5) - 0.02, b.z + 4.5), Vector3(b.x, y, b.z + 3.6), 3.4, wood, true)
	col(Vector3(b.x, y - 0.35, b.z + 4.0), Vector3(12, 0.4, 1.6), Basis(Vector3.RIGHT, 0.36))
	put("tikibar", Vector3(b.x, y, b.z - 1.6), 0, {"size": 6.4, "flat": true})
	col(Vector3(b.x, y + 0.6, b.z - 0.6), Vector3(5.6, 1.2, 0.7))
	col(Vector3(b.x, y + 1.0, b.z - 3.4), Vector3(5.6, 2.0, 0.4))
	for h: float in [1.10, 1.62]:                 # the back shelf
		box(Vector3(b.x - 1.75, y + h - 0.05, b.z - 3.14), Vector3(b.x + 1.35, y + h, b.z - 2.86), old, false)
	for x: float in [-1.75, 1.30]:
		box(Vector3(b.x + x, y, b.z - 3.12), Vector3(b.x + x + 0.05, y + 2.05, b.z - 2.88), old, false)
	for i in 5:
		put("barbottles", Vector3(b.x - 1.42 + i * 0.6, y + 1.10, b.z - 3.0), 90 if i % 2 else 270, {"flat": true})
		if i != 2:
			put("barbottles", Vector3(b.x - 1.38 + i * 0.6, y + 1.62, b.z - 3.0), 270 if i % 2 else 90, {"flat": true})
	var top := y + 0.97                          # the counter
	put("cocktails", Vector3(b.x + 1.15, top, b.z - 1.28), 90, {"size": 0.55, "flat": true})
	put("shaker", Vector3(b.x + 0.55, top, b.z - 1.36), 0, {"flat": true})
	put("fruitbowl", Vector3(b.x - 1.55, top, b.z - 1.28), 0, {"flat": true})
	put("succulent", Vector3(b.x + 1.62, top, b.z - 1.42), 40, {"flat": true, "size": 0.24})
	put("cocktails", Vector3(b.x - 0.95, top, b.z - 1.2), 20, {"only": ["Highball"], "size": 0.16, "flat": true})
	lean("surfboard", Vector3(b.x - 6.0, y - 0.03, b.z - 4.12), 200, 0.10)
	put("barrel", Vector3(b.x - 4.7, y, b.z - 3.7), 20)
	put("pearcrate", Vector3(b.x - 4.7, y + 0.945, b.z - 3.7), 35, {"flat": true})
	put("barrel", Vector3(b.x - 5.0, y, b.z - 2.75), 130, {"size": 0.8})
	lantern_at(Vector3(b.x - 5.0, y + 0.795, b.z - 2.75), 20, 0.34, 0.6, 4.0)
	put("firewood", Vector3(b.x + 2.9, y, b.z - 3.9), 90, {"size": 0.7})
	put("pouf", Vector3(b.x + 5.7, y, b.z - 3.7), 20)
	put("pouf", Vector3(b.x + 5.75, y, b.z - 2.3), 70)
	put("sidetable", Vector3(b.x + 5.75, y, b.z - 3.0), 10, {"size": 0.46})
	lantern_at(Vector3(b.x + 5.75, y + 0.455, b.z - 3.0), 0, 0.26, 0.6, 3.5)
	put("ropecoil", Vector3(b.x - 5.7, y, b.z + 2.9), 0, {"flat": true})
	put("cactuspot", Vector3(b.x + 5.9, y, b.z + 3.1), 30, {"flat": true, "size": 0.45})
	put("flipflops", Vector3(b.x + 2.2, y, b.z + 3.2), 160, {"flat": true})
	text3("the Tipsy Parrot", Vector3(b.x, y + 3.05, b.z + 0.62), 0, 0.5, Color(1.0, 0.82, 0.5), "res://assets/ui/hand.ttf")
	for s in [-1.0, 1.0]:
		string_lights(Vector3(b.x + s * 6.3, y + 3.0, b.z - 4.35), Vector3(b.x + s * 6.3, y + 3.0, b.z + 3.45), 0.45)
		string_lights(Vector3(b.x + s * 6.3, y + 3.0, b.z + 3.45), Vector3(b.x + s * 2.6, y + 3.0, b.z + 0.35), 0.35)
		for z in [-4.35, 3.45]:
			cyl(Vector3(b.x + s * 6.3, y, b.z + z), 0.06, 3.05, old)
			cyl(Vector3(b.x + s * 6.3, y + 3.05, b.z + z), 0.075, 0.05, old, false, 0.03)
			cyl(Vector3(b.x + s * 6.3, y, b.z + z), 0.09, 0.10, old, false, 0.075)
	string_lights(Vector3(b.x - 6.3, y + 3.0, b.z + 3.45), Vector3(b.x + 6.3, y + 3.0, b.z + 3.45), 0.5)
	for x in [-1.6, 0.0, 1.6]:
		hanging(Vector3(b.x + x, y + 2.05, b.z - 1.0), 1.2)
	w.lamp(Vector3(b.x, y + 2.1, b.z - 1.4), WARM, 2.4, 8.0, {"shadow": true})
	w.lamp(Vector3(b.x, y + 2.6, b.z + 2.4), Color(1.0, 0.6, 0.35), 1.7, 9.0)
	w.lamp(Vector3(b.x - 4.8, y + 2.4, b.z), Color(1.0, 0.35, 0.5), 1.1, 6.0)
	w.lamp(Vector3(b.x + 4.8, y + 2.4, b.z), Color(0.35, 0.8, 1.0), 0.9, 6.0)
	torch(b.x - 4.0, b.z + 6.0)
	torch(b.x + 4.0, b.z + 6.0)
	mark("bar", Vector3(b.x - 0.3, y, b.z - 1.36), 180, "idle-rail", Vector3(0, 0, 2.15))
	mark("bar_front", Vector3(b.x + 3.4, y, b.z + 1.4), 200, "idle-subtle")
	mark("bar_side", Vector3(b.x - 3.8, y, b.z + 1.2), 160, "idle-a")
	for i in 6:
		mark("salsa%d" % i, Vector3(b.x + [-4.6, -3.0, -1.4, 1.6, 3.4, 5.0][i], y, b.z + [0.9, 2.4, 1.2, 2.6, 1.0, 2.5][i]), [200, 160, 185, 170, 190, 150][i], ["idle-a", "dance-simple", "idle-listening", "dance-reach-hip", "idle-subtle", "dance-simple"][i])
	mark("dance", Vector3(b.x + 0.2, y, b.z + 2.2), 0, "dance-reach-hip")
	node("bar_in", Vector3(b.x, y, b.z + 2.4), "bar bar_s")
	node("bar_s", Vector3(b.x + 4.7, y, b.z - 0.2), "bar_b")
	node("bar_b", Vector3(b.x + 3.6, y, b.z - 2.1), "")

func _bonfire() -> void:
	var b := w.spot("bonfire")
	put("firepit", g(b.x, b.z, 0.02), 0, {"size": 1.25, "slim": 0.7})
	w.set_meta("bonfire", fire(g(b.x, b.z, 0.12), 1.7))
	for i in 8:                              # a log to sit on for everybody
		var a := deg_to_rad(-143.5 + i * 41.0)
		var r := 2.75
		var ends := [g(b.x + sin(a) * r + cos(a) * 0.6, b.z + cos(a) * r - sin(a) * 0.6), g(b.x + sin(a) * r - cos(a) * 0.6, b.z + cos(a) * r + sin(a) * 0.6)]
		var l := put("log", (ends[0] + ends[1]) * 0.5 - Vector3(0, 0.05, 0), rad_to_deg(a) + 90.0 + (180.0 if i % 2 else 0.0), {"size": 1.5 + 0.03 * (i % 3), "far": 160.0, "slim": 0.78})
		l.basis = Basis(Vector3(cos(a), 0, -sin(a)).cross(Vector3.UP).normalized(), atan2((ends[0] as Vector3).y - (ends[1] as Vector3).y, 1.2)) * l.basis
	put("firewood", g(b.x + 5.0, b.z - 2.6, -0.02), 40)
	put("coolbox", g(b.x - 4.3, b.z - 1.9, -0.01), 60, {"flat": true})
	put("barbottles", g(b.x - 4.3, b.z - 1.9, 0.05), 60, {"flat": true, "size": 0.42})
	put("pillowbasket", g(b.x - 4.4, b.z + 1.2, -0.02), 100, {"flat": true})
	put("flipflops", g(b.x + 1.9, b.z + 3.9, 0.0), 210, {"flat": true})
	lantern_at(g(b.x - 3.9, b.z + 2.1), 20, 0.42)
	lantern_at(g(b.x + 4.1, b.z + 0.9), 80, 0.42)
	for i in 8:
		var a := deg_to_rad(-143.5 + i * 41.0)
		mark("fire%d" % i, g(b.x + sin(a) * 2.42, b.z + cos(a) * 2.42), rad_to_deg(a), "sitting-idle", Vector3.INF, {"down": 0.02})
	ring("circle", Vector3(b.x - 24.0, 0, b.z + 1.6), 0.0, 2.7)
	mark("beach_l", g(b.x - 24.0, b.z + 4.5), 180, "idle-subtle", Vector3(0.9, 0, -1.0))
	for i in 6:
		mark("beach_l%d" % i, g(b.x - 29.5 + i * 2.2, b.z + 4.0 + (i % 2) * 1.2), 180, "idle-subtle", Vector3(0.8, 0, -1.1))
	var ga := deg_to_rad(143.5)              # the guitar leans on the last log
	lean("guitar", g(b.x + sin(ga) * 3.28, b.z + cos(ga) * 3.28, -0.02), 143.5 + 180.0, 0.30)
	put("signpost", g(b.x - 9.6, b.z - 8.2, -0.06), 20, {"slim": 0.2})
	for p in [Vector2(-7, -3), Vector2(7, -3), Vector2(-6, 5), Vector2(6.5, 5)]:
		torch(b.x + p.x, b.z + p.y)

func _surf() -> void:
	var b := w.spot("surf")
	var y := b.y + 0.3
	deck(b.x - 4, b.z - 4, b.x + 4, b.z + 3, y, white)
	var sea_blue := Mats.pbr("Planks012", 1.6, Color(0.16, 0.56, 0.58), {"paint": 1})
	wall(Vector3(b.x - 4, y, b.z - 4), Vector3(b.x + 4, y + 2.8, b.z - 4), 0.12, sea_blue, [[b.x - 0.2, b.x + 1.9, y + 1.0, y + 2.0]], white)
	wall(Vector3(b.x + 4, y, b.z - 4), Vector3(b.x + 4, y + 2.8, b.z + 0.4), 0.12, sea_blue, [], white)
	for q in [Vector2(-4, -4), Vector2(4, -4), Vector2(4, 0.4)]:         # corner posts
		box(Vector3(b.x + q.x - 0.08, y, b.z + q.y - 0.08), Vector3(b.x + q.x + 0.08, y + 2.79, b.z + q.y + 0.08), white, false)
	for z: float in [-0.055, 0.055]:                                     # the hatch: a frame and a shelf to lean on
		box(Vector3(b.x - 0.28, y + 1.0, b.z - 4 + z - 0.02), Vector3(b.x - 0.19, y + 2.08, b.z - 4 + z + 0.02), white, false)
		box(Vector3(b.x + 1.89, y + 1.0, b.z - 4 + z - 0.02), Vector3(b.x + 1.98, y + 2.08, b.z - 4 + z + 0.02), white, false)
		box(Vector3(b.x - 0.19, y + 1.99, b.z - 4 + z - 0.02), Vector3(b.x + 1.89, y + 2.08, b.z - 4 + z + 0.02), white, false)
	box(Vector3(b.x - 0.3, y + 0.96, b.z - 4.075), Vector3(b.x + 2.0, y + 1.007, b.z - 3.66), old, false)
	for x in [-3.9, 3.9]:
		cyl(Vector3(b.x + x, y, b.z + 2.8), 0.07, 2.66, old)
		cyl(Vector3(b.x + x, y, b.z + 2.8), 0.10, 0.12, old, false, 0.08)
		for k in 5:
			cyl(Vector3(b.x + x, y + 1.9 + k * 0.035, b.z + 2.8), 0.078, 0.032, hemp, false)
	# the roof: beams, rafters, and palm thatch that hangs over the edge
	var roof := Node3D.new()
	roof.position = Vector3(b.x, y + 2.8, b.z - 0.4)
	roof.rotation.x = deg_to_rad(3.0)
	add_child(roof)
	var part := func(p: Vector3, size: Vector3, m: Material, tip := 0.0) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = m
		mi.mesh = bm
		mi.position = p
		mi.rotation.x = tip
		roof.add_child(mi)
	for z in [-3.62, -0.2, 3.2]:
		part.call(Vector3(0, -0.02, z), Vector3(9.0, 0.14, 0.12), old)
	for k in 9:
		part.call(Vector3(-4.3 + k * 1.075, 0.10, 0), Vector3(0.07, 0.11, 8.5), old)
	for k in 6:                                  # laid in rows, each over the next, the upper ones at the back
		part.call(Vector3(0, 0.245 - k * 0.004, -3.6 + k * 1.45), Vector3(9.4 + 0.05 * (k % 2), 0.12, 1.75), thatch, 0.045)
	part.call(Vector3(0, 0.12, 4.42), Vector3(9.44, 0.24, 0.07), thatch, -0.15)
	part.call(Vector3(0, 0.14, -4.42), Vector3(9.44, 0.24, 0.07), thatch, 0.15)
	for sx in [-1.0, 1.0]:
		part.call(Vector3(sx * 4.70, 0.15, 0), Vector3(0.07, 0.24, 8.7), thatch)
	col(Vector3(b.x, y + 3.0, b.z - 0.4), Vector3(9.4, 0.15, 8.6), Basis(Vector3.RIGHT, deg_to_rad(3.0)))
	box(Vector3(b.x - 3.75, y, b.z - 3.52), Vector3(b.x - 0.45, y + 0.07, b.z - 3.46), old, false)      # what the boards stand against
	box(Vector3(b.x - 3.75, y + 1.42, b.z - 3.94), Vector3(b.x - 0.45, y + 1.48, b.z - 3.86), old, false)
	for i in 5:
		var s := lean("surfboard", Vector3(b.x - 3.4 + i * 0.66, y - 0.02, b.z - 3.70), 0, -0.07, {"size": 2.0 + 0.12 * (i % 3)})
		if i % 2 == 1:
			var m := (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_active_material(0).duplicate() as StandardMaterial3D
			m.albedo_color = [Color(0.6, 1.0, 1.0), Color(1.0, 0.75, 0.6)][i / 2 % 2]
			paint(s, m)
	steps(Vector3(b.x - 4.9, w.height(b.x - 4.9, b.z + 0.8) - 0.02, b.z + 0.8), Vector3(b.x - 4.0, y, b.z + 0.8), 1.8, white, true)
	put("hammock", Vector3(b.x + 1.6, y, b.z + 0.3), 90, {"size": 2.6, "slim": 0.6})
	put("pearcrate", Vector3(b.x + 3.55, y, b.z - 1.2), 8, {"size": 0.62})
	put("towelfolded", Vector3(b.x + 3.55, y + 0.44, b.z - 1.2), 96, {"flat": true, "size": 0.42})
	put("towelfolded", Vector3(b.x + 3.56, y + 0.575, b.z - 1.19), 88, {"flat": true, "size": 0.40})
	put("barrel", Vector3(b.x + 3.45, y, b.z - 0.25), 0, {"size": 0.8})
	lantern_at(Vector3(b.x + 3.45, y + 0.795, b.z - 0.25), 40, 0.34, 0.6, 4.0)
	life_ring(Vector3(b.x + 3.90, y + 1.75, b.z - 1.7), -90)
	put("ropecoil", Vector3(b.x + 3.45, y, b.z - 3.5), 0, {"flat": true, "size": 0.5})
	put("beachbag", Vector3(b.x - 3.55, y, b.z - 0.7), 60, {"flat": true, "size": 0.55})
	put("flipflops", Vector3(b.x - 3.45, y, b.z + 1.95), 250, {"flat": true})
	put("flipflops", Vector3(b.x - 3.4, y, b.z + 2.35), 265, {"flat": true, "size": 0.24})
	put("pouf", Vector3(b.x + 0.3, y, b.z + 2.0), 30, {"size": 0.5})
	put("snorkel", Vector3(b.x + 1.55, y + 1.004, b.z - 3.84), 90, {"flat": true})
	put("cactuspot", Vector3(b.x + 0.02, y + 1.004, b.z - 3.86), 10, {"flat": true, "size": 0.22})
	put("doormat", Vector3(b.x - 3.55, y + 0.002, b.z + 0.8), 90, {"flat": true, "size": 0.8})
	put("yogamat", Vector3(b.x + 3.4, y, b.z - 2.6), 0, {"flat": true})
	Ski.body = put("jetski", g(b.x + 8.0, b.z + 11.5, -0.12), 200, {"flat": true})
	use("jetski", Ski.body.position + Vector3(0, 0.8, 0), "Take the jet ski", Ski.alone, 2.8, Ski.can)
	put("kayak", g(b.x - 11.5, b.z + 1.5, 0.0), 60, {"drop": ["Object_19", "Object_14", "Object_15", "Object_16"], "size": 3.6})
	put("volleyballnet", g(b.x - 21.0, b.z + 9.5), -10, {"size": 8.5, "flat": true})
	put("cocktails", Vector3(b.x + 0.75, y + 1.004, b.z - 3.84), 0, {"only": ["Highball"], "size": 0.16, "flat": true})
	text3("Reyes Surf & Salsa", Vector3(b.x, y + 2.38, b.z - 4.08), 180, 0.42, Color(1, 0.95, 0.8), "res://assets/ui/hand.ttf")
	text3("Reyes Surf & Salsa", Vector3(b.x, y + 2.45, b.z - 3.9), 0, 0.42, Color(1, 0.95, 0.8), "res://assets/ui/hand.ttf")
	string_lights(Vector3(b.x - 3.9, y + 2.5, b.z + 2.88), Vector3(b.x + 3.9, y + 2.5, b.z + 2.88), 0.30)
	string_lights(Vector3(b.x - 3.9, y + 2.5, b.z + 2.8), Vector3(b.x - 3.95, y + 2.62, b.z - 3.9), 0.28)
	hanging(Vector3(b.x, y + 2.15, b.z - 0.6), 0.6)
	w.lamp(Vector3(b.x, y + 2.4, b.z - 0.6), WARM, 1.9, 8.0, {"shadow": true})
	mark("surf", Vector3(b.x - 1.6, y, b.z + 1.0), 180, "idle-a")
	mark("surf_sea", g(b.x - 4.0, b.z + 13.0), 180, "idle-subtle", Vector3(0.7, 0, -1.1))
	node("surf_w", g(b.x - 5.2, b.z - 1.5), "surf shore_e")
	_beach_day()
	node("surf_in", Vector3(b.x - 1.0, y, b.z + 1.0), "surf_w")
	node("shore_e", g(b.x - 5.6, b.z + 10.5), "beach_e")

## Towels, a net, and the sea in front of it all.
func _beach_day() -> void:
	var sw := {"wear": "swim"}
	var cream := Color(0.95, 0.92, 0.84)
	var c := [Color(0.93, 0.45, 0.36), Color(0.10, 0.17, 0.33), Color(0.20, 0.20, 0.22), Color(0.12, 0.48, 0.34), Color(0.72, 0.62, 0.48), Color(0.95, 0.74, 0.28)]
	var o := Vector2(30.5, 70.5)              # the middle of the towels
	for i in 6:
		var a := deg_to_rad(-62.0 + i * 25.0)
		var q := o + Vector2(sin(a), -cos(a)) * 4.0 + Vector2(0, 1.4)
		var yaw := rad_to_deg(-a) + 180.0 + 48.0      # a fan, turned aside: from the middle you see faces and shoulders, not feet
		towel(g(q.x, q.y, 0.01), yaw, c[i], cream)
		mark("towel%d" % i, g(q.x, q.y, 0.03), yaw - (90.0 if i == 3 else 0.0), ["lean-hands", "hug-knees", "sun-back", "sun-side", "lean-hands", "sun-front"][i], Vector3.INF, sw.merged({"seat": 0.95}))
	mark("towel_you", g(o.x + 0.1, o.y + 0.5), 0, "idle-subtle", Vector3.INF, {"seat": 0.95})
	for i in 2:
		put("parasol", g(o.x - 2.4 + i * 4.8, o.y - 3.6, -0.05), 40 * i, {"slim": 0.12, "size": 2.5})
	put("coolbox", g(o.x - 0.2, o.y - 5.0, -0.01), 15, {"flat": true})
	put("barbottles", g(o.x - 0.2, o.y - 5.0, 0.05), 15, {"flat": true, "size": 0.42})
	put("beachbag", g(o.x + 2.75, o.y - 3.2, -0.01), 200, {"flat": true, "size": 0.55})
	put("flipflops", g(o.x + 1.95, o.y - 0.7, 0.0), 150, {"flat": true})
	put("flipflops", g(o.x - 3.0, o.y - 2.1, 0.0), 40, {"flat": true, "size": 0.24})
	put("openbook", g(o.x - 1.35, o.y - 2.9, 0.01), 70, {"flat": true, "size": 0.32, "only": ["Book_Opened"]})
	put("sandcastle", g(o.x + 7.4, o.y + 4.2, -0.03), 30, {"flat": true, "size": 1.1})
	put("sandcastle", g(o.x + 8.5, o.y + 4.9, -0.03), 120, {"flat": true, "size": 0.6})
	put("shell2", g(o.x + 7.9, o.y + 5.1, 0.0), 30, {"flat": true})
	put("volleyball", g(o.x + 4.6, o.y + 1.4), 0, {"flat": true})
	put("sunscreen", g(o.x - 1.4, o.y - 1.0), 70, {"flat": true})
	put("snorkel", g(o.x - 4.3, o.y + 0.75), 20, {"flat": true})
	put("beachball", g(o.x + 3.1, o.y + 4.0), 0, {"flat": true})
	put("swimrings", g(o.x - 4.6, o.y + 2.6), 0, {"flat": true, "only": ["Ring_06"], "size": 1.0})
	for i in 2:                                 # at the net
		mark("net%d" % i, g(38.2 + i * 1.6, 72.0 + i * 2.6), -80, ["hip-stand", "idle-a"][i], Vector3(1.6, 0, 0.4), sw)
	mark("sea_wade", g(30.0, 92.0), 180, "water-stand", Vector3(0.35, 0, 1.25), sw)
	mark("sea_float", Vector3(58.0, -0.02, 112.0), 200, "float-back", Vector3(0.56, -1.34, -1.1), sw)
	mark("sea_deep", Vector3(58.0, -1.30, 112.0), 180, "swim-idle", Vector3(0.1, -0.06, 1.25), sw)

func _dock() -> void:
	var b := w.spot("dock")
	var y := 1.15
	var z0 := b.z - 1.0
	deck(b.x - 1.4, z0, b.x + 1.4, b.z + 37.97, y, old)
	deck(b.x - 5.0, b.z + 38.0, b.x + 5.0, b.z + 46.2, y, old)
	steps(Vector3(b.x, w.height(b.x, z0 - 0.9), z0 - 0.9), Vector3(b.x, y, z0), 2.8, old)
	for s in [-1.0, 1.0]:                       # posts on both sides with a rope from one to the next
		var last := Vector3.INF
		for i in 8:
			var p := Vector3(b.x + s * 1.31, y, b.z + 1.0 + i * 5.2)
			cyl(p, 0.07, 0.98, old)
			cyl(p + Vector3(0, 0.98, 0), 0.085, 0.045, old, false, 0.05)
			for k in 3:
				cyl(p + Vector3(0, 0.80 + k * 0.032, 0), 0.080, 0.03, hemp, false)
			var tie := p + Vector3(0, 0.845, 0)
			if last != Vector3.INF:
				rope(sagging(last, tie, 0.24, 14), 0.017, hemp, 6)
			last = tie
			if (i % 2 == 0) == (s > 0.0):
				var at := p + Vector3(-s * 0.02, 0, 0.36)
				if i % 4 < 2:
					lantern_at(at, i * 40, 0.38, 1.0, 5.5)
				else:
					put("lanternfloor", at, i * 40, {"size": 0.38, "flat": true})
	for q in [Vector2(-4.75, 38.3), Vector2(4.75, 38.3), Vector2(-4.75, 45.95), Vector2(4.75, 45.95)]:      # to tie boats to
		cyl(Vector3(b.x + q.x, y - 0.4, b.z + q.y), 0.11, 0.86, old)
		cyl(Vector3(b.x + q.x, y + 0.46, b.z + q.y), 0.13, 0.05, old, false, 0.09)
		for k in 4:
			cyl(Vector3(b.x + q.x, y + 0.20 + k * 0.034, b.z + q.y), 0.125, 0.032, hemp, false)
	life_ring(Vector3(b.x + 1.31, y + 0.40, b.z + 37.30), 180)
	put("ropecoil", Vector3(b.x - 4.35, y, b.z + 38.75), 0, {"flat": true})
	put("ropecoil", Vector3(b.x + 0.98, y, b.z + 27.4), 60, {"flat": true, "size": 0.5})
	put("lobsterpot", Vector3(b.x + 4.45, y, b.z + 41.4), 82, {"flat": true})
	put("lobsterpot", Vector3(b.x + 4.42, y + 0.455, b.z + 41.45), 94, {"flat": true, "size": 0.74})
	put("barrel", Vector3(b.x + 4.45, y, b.z + 40.4), 0)
	put("beachbag", Vector3(b.x - 2.75, y, b.z + 42.35), 100, {"flat": true, "size": 0.5})
	lantern_at(Vector3(b.x + 4.4, y, b.z + 42.5), 10, 0.42)
	lantern_at(Vector3(b.x - 4.4, y, b.z + 42.3), 50, 0.42)
	put("sidetable", Vector3(b.x - 4.3, y, b.z + 39.75), 0, {"size": 0.44})
	put("openbook", Vector3(b.x - 4.3, y + 0.435, b.z + 39.75), 30, {"flat": true, "size": 0.26, "only": ["Book_Opened"]})
	# a ladder into the water
	var steel := Mats.pbr("Metal012", 1.0, Color(0.8, 0.8, 0.82), {"metal": 0.9})
	for dz in [-0.24, 0.24]:
		var p := Vector3(b.x + 5.09, 0, b.z + 44.6 + dz)
		var arc := PackedVector3Array([p + Vector3(-0.42, y, 0), p + Vector3(-0.42, y + 0.55, 0)])
		for k in 7:
			var a := PI - PI * k / 6.0
			arc.append(p + Vector3(-0.17 + cos(a) * 0.25, y + 0.60 + sin(a) * 0.22, 0))
		arc.append(p + Vector3(0.08, -1.5, 0))
		rope(arc, 0.022, steel, 8)
	for k in 7:
		box(Vector3(b.x + 5.13, y - 0.25 - k * 0.32, b.z + 44.37), Vector3(b.x + 5.22, y - 0.22 - k * 0.32, b.z + 44.83), steel, false)
	put("outdoorsofa", Vector3(b.x - 3.6, y, b.z + 41.0), 90, {"size": 1.6})
	put("bench", Vector3(b.x + 3.2, y, b.z + 39.0), 0, {"size": 1.7, "tall": 0.88})
	afloat("rowboat", Vector3(b.x + 3.0, 0.0, b.z + 30.0), {"size": 4.0, "sink": 0.14, "calm": 8.0, "yaw": 8.0})
	rope(sagging(Vector3(b.x + 1.38, y + 0.80, b.z + 27.0), Vector3(b.x + 2.75, 0.50, b.z + 28.15), 0.20, 10), 0.014, hemp, 6)
	col(Vector3(b.x + 3.0, 0.1, b.z + 30.0), Vector3(1.4, 0.7, 3.8), Basis(Vector3.UP, deg_to_rad(8.0)))
	var yacht := put("speedboat", Vector3(b.x - 13.5, -1.5, b.z + 46.0), 0, {"far": 900.0, "size": 24.0, "slim": 0.8})
	yacht.name = "yacht"
	w.lamp(Vector3(b.x - 13.5, 4.5, b.z + 44.0), WARM, 1.6, 12.0, {"far": 200.0})
	mark("dock_end", Vector3(b.x + 0.4, y, b.z + 44.6), 180, "idle-subtle", Vector3(-1.15, 0, -0.6))
	mark("dock_side", Vector3(b.x - 1.6, y, b.z + 44.2), 140, "idle-subtle", Vector3(1.25, 0, -0.4))
	for i in 6:
		mark("dock_%d" % i, Vector3(b.x + [-3.2, -2.0, -0.7, 0.9, 2.2, 3.4][i], y, b.z + [43.6, 44.8, 45.2, 45.2, 44.8, 43.6][i]), 180, "idle-subtle", Vector3(0.3, 0, -1.3))
		mark("dockseat%d" % i, Vector3(b.x + [-3.3, -2.3, -1.3, 1.3, 2.3, 3.3][i], y - 0.555, b.z + 46.25), 205 if i < 3 else 155, "sitting-idle")     # on the edge, legs over the water
	mark("dockseat_you", Vector3(b.x, y, b.z + 45.9), 180, "idle-subtle")
	mark("dock_sit", Vector3(b.x + 0.75, y - 0.555, b.z + 46.26), 142, "sitting-idle", Vector3(-1.0, 0.555, -0.25))
	node("dock_a", Vector3(b.x, y, b.z), "dock")
	node("dock_b", Vector3(b.x, y, b.z + 40.0), "dock_a")
	node("dock_c", Vector3(b.x, y, b.z + 43.8), "dock_b")

func _lab() -> void:
	var b := w.spot("lab")
	var y := b.y + 0.4
	deck(b.x - 4, b.z - 4, b.x + 4.4, b.z + 4, y, Mats.pbr("Planks012", 1.6, Color(0.72, 0.68, 0.61), {"paint": 1}))
	var teal := Mats.pbr("Planks012", 1.6, Color(0.20, 0.44, 0.50), {"paint": 1})
	wall(Vector3(b.x - 4, y, b.z - 4), Vector3(b.x + 4, y + 2.9, b.z - 4), 0.14, white, [[b.x - 3.0, b.x + 0.5, y + 1.0, y + 2.3]], teal)
	wall(Vector3(b.x + 4, y, b.z - 4), Vector3(b.x + 4, y + 2.9, b.z + 2.5), 0.14, white, [[b.z - 0.6, b.z + 0.9, y, y + 2.3]], teal)
	wall(Vector3(b.x - 4, y, b.z + 2.5), Vector3(b.x + 4, y + 2.9, b.z + 2.5), 0.14, white, [[b.x - 3.2, b.x + 2.6, y + 0.95, y + 2.4]], teal)
	for q in [Vector2(-4, -4), Vector2(4, -4), Vector2(4, 2.5), Vector2(-4, 2.5)]:
		box(Vector3(b.x + q.x - 0.09, y + 0.003, b.z + q.y - 0.09), Vector3(b.x + q.x + 0.09, y + 2.9, b.z + q.y + 0.09), teal, false)
	for k in 10:                                 # rafters under the roof
		box(Vector3(b.x - 4.3 + k * 0.99, y + 2.80, b.z - 4.55), Vector3(b.x - 4.24 + k * 0.99, y + 2.905, b.z + 3.35), white, false)
	box(Vector3(b.x - 4.53, y + 2.82, b.z + 3.38), Vector3(b.x + 4.83, y + 3.07, b.z + 3.42), teal, false)
	box(Vector3(b.x - 4.53, y + 2.82, b.z - 4.62), Vector3(b.x + 4.83, y + 3.07, b.z - 4.58), teal, false)
	box(Vector3(b.x + 4.79, y + 2.82, b.z - 4.6), Vector3(b.x + 4.83, y + 3.07, b.z + 3.4), teal, false)
	box(Vector3(b.x - 4.53, y + 2.82, b.z - 4.6), Vector3(b.x - 4.49, y + 3.07, b.z + 3.4), teal, false)
	glazing(Vector3(b.x - 3.0, y + 1.0, b.z - 4), Vector3(b.x + 0.5, y + 2.3, b.z - 4), 1.7)
	box(Vector3(b.x - 4.5, y + 2.9, b.z - 4.6), Vector3(b.x + 4.8, y + 3.05, b.z + 3.4), Mats.pbr("Metal012", 1.4, Color(0.75, 0.85, 0.9), {"metal": 0.4}))
	box(Vector3(b.x - 3.8, y + 0.86, b.z - 3.85), Vector3(b.x + 3.0, y + 0.92, b.z - 3.0), Mats.flat(Color(0.9, 0.92, 0.92), 0.4), true)
	for x in [-3.7, -0.5, 2.9]:
		box(Vector3(b.x + x - 0.04, y, b.z - 3.8), Vector3(b.x + x + 0.04, y + 0.86, b.z - 3.05), old, false)
	put("microscope", Vector3(b.x - 2.4, y + 0.92, b.z - 3.4), 0, {"flat": true})
	put("laptop", Vector3(b.x - 1.2, y + 0.92, b.z - 3.35), 0, {"flat": true})
	put("coral", Vector3(b.x + 0.2, y + 0.92, b.z - 3.5), 0, {"size": 0.4, "flat": true})
	put("shell1", Vector3(b.x + 0.8, y + 0.92, b.z - 3.3), 40, {"flat": true})
	put("starfish", Vector3(b.x + 1.2, y + 0.92, b.z - 3.45), 40, {"flat": true})
	put("books", Vector3(b.x + 2.2, y + 0.92, b.z - 3.4), 0, {"flat": true, "size": 0.4})
	put("bookshelf", Vector3(b.x + 3.55, y, b.z - 2.4), -90, {"size": 1.9})
	put("aquarium", Vector3(b.x + 0.6, y + 0.72, b.z + 2.0), 90, {"size": 1.7, "slim": 0.9})
	box(Vector3(b.x - 0.4, y, b.z + 1.6), Vector3(b.x + 1.6, y + 0.72, b.z + 2.4), old)
	w.lamp(Vector3(b.x + 0.6, y + 1.3, b.z + 1.5), Color(0.3, 0.9, 1.0), 1.3, 4.5, {"fire": true})
	w.lamp(Vector3(b.x - 0.6, y + 2.5, b.z - 1.4), Color(1.0, 0.85, 0.65), 2.0, 8.0, {"shadow": true})
	hanging(Vector3(b.x - 0.6, y + 2.18, b.z - 1.4), 0.6)
	box(Vector3(b.x + 4.07, y + 1.30, b.z - 3.53), Vector3(b.x + 4.11, y + 2.02, b.z - 1.07), teal, false)       # the sign
	for z: float in [-3.55, -1.09]:
		box(Vector3(b.x + 4.07, y + 1.27, b.z + z), Vector3(b.x + 4.12, y + 2.05, b.z + z + 0.04), white, false)
	for h: float in [1.27, 2.01]:
		box(Vector3(b.x + 4.07, y + h, b.z - 3.55), Vector3(b.x + 4.12, y + h + 0.04, b.z - 1.05), white, false)
	text3("Marine Station", Vector3(b.x + 4.118, y + 1.79, b.z - 2.3), 90, 0.27, Color(0.97, 0.95, 0.88))
	text3("Isla Amora", Vector3(b.x + 4.118, y + 1.47, b.z - 2.3), 90, 0.20, Color(1.0, 0.84, 0.58))
	life_ring(Vector3(b.x + 4.10, y + 1.65, b.z + 1.75), 90)
	put("ropecoil", Vector3(b.x + 4.75, w.height(b.x + 4.75, b.z - 1.6), b.z - 1.6), 0, {"flat": true})
	put("lobsterpot", g(b.x + 5.0, b.z - 2.5, -0.01), 95)
	put("pearcrate", g(b.x + 4.95, b.z - 3.35, -0.01), 80, {"size": 0.55})
	put("snorkel", Vector3(b.x + 4.95, w.height(b.x + 4.95, b.z - 3.35) + 0.37, b.z - 3.35), 0, {"flat": true})
	put("doormat", Vector3(b.x + 3.35, y + 0.002, b.z + 0.15), 90, {"flat": true, "size": 0.8})
	put("slippers", Vector3(b.x + 3.5, y, b.z + 1.2), 95, {"flat": true})
	put("barstool", Vector3(b.x - 1.0, y, b.z - 2.62), 180, {"size": 0.66, "slim": 0.6})
	put("coffee", Vector3(b.x - 0.75, y + 0.92, b.z - 3.15), 40, {"flat": true})
	put("openbook", Vector3(b.x - 1.8, y + 0.922, b.z - 3.2), 8, {"flat": true, "size": 0.32, "only": ["Book_Opened"]})
	put("succulent", Vector3(b.x + 2.72, y + 0.92, b.z - 3.5), 0, {"flat": true, "size": 0.26})
	put("rug", Vector3(b.x - 1.0, y + 0.004, b.z - 0.7), 90, {"flat": true, "size": 2.7})
	put("pouf", Vector3(b.x + 2.9, y, b.z + 1.9), 0)
	put("oldradio", Vector3(b.x + 0.55, y + 0.92, b.z - 3.3), 10, {"flat": true})
	for h: float in [1.62, 2.02]:                # shelves over the bench, right of the window
		box(Vector3(b.x + 1.0, y + h, b.z - 3.93), Vector3(b.x + 2.9, y + h + 0.03, b.z - 3.70), old, false)
		for x: float in [1.2, 2.66]:
			box(Vector3(b.x + x, y + h - 0.14, b.z - 3.93), Vector3(b.x + x + 0.03, y + h, b.z - 3.76), old, false)
	put("coral", Vector3(b.x + 1.35, y + 1.65, b.z - 3.81), 30, {"size": 0.24, "flat": true})
	put("books", Vector3(b.x + 2.1, y + 1.65, b.z - 3.81), 0, {"size": 0.34, "flat": true})
	put("shell1", Vector3(b.x + 2.65, y + 1.65, b.z - 3.81), 140, {"size": 0.2, "flat": true})
	put("cactuspot", Vector3(b.x + 1.3, y + 2.05, b.z - 3.81), 0, {"size": 0.22, "flat": true})
	put("starfish", Vector3(b.x + 1.8, y + 2.05, b.z - 3.81), 10, {"size": 0.18, "flat": true})
	put("shell2", Vector3(b.x + 2.4, y + 2.05, b.z - 3.81), 0, {"flat": true})
	# the island on a pinboard
	var pin := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(1.0, 1.0)
	var pm2 := StandardMaterial3D.new()
	pm2.albedo_texture = load("res://assets/ui/map.png")
	pm2.roughness = 0.9
	pq.material = pm2
	pin.mesh = pq
	pin.position = Vector3(b.x + 3.895, y + 1.68, b.z - 1.18)
	pin.rotation.y = -PI * 0.5
	add_child(pin)
	box(Vector3(b.x + 3.90, y + 1.13, b.z - 1.73), Vector3(b.x + 3.93, y + 2.23, b.z - 0.63), old, false)
	mark("reef", Vector3(-73.6, -1.30, 112.0), 90, "swim-idle", Vector3(-1.25, -0.06, 0.1), {"wear": "swim"})
	mark("reef_float", Vector3(-73.6, -0.02, 112.0), 160, "float-back", Vector3(1.13, -1.34, -0.49), {"wear": "swim"})
	mark("lab", Vector3(b.x - 1.9, y, b.z - 2.45), 0, "idle-a", Vector3(1.2, 0, 0.55))
	mark("lab_talk", Vector3(b.x - 0.8, y, b.z - 1.0), 90, "idle-subtle")
	mark("pools", g(-134.5, 33.5), -110, "idle-a")
	node("lab_o", Vector3(b.x + 5.6, w.height(b.x + 5.6, b.z + 0.2), b.z + 0.2), "lab")
	node("lab_d", Vector3(b.x + 3.4, y, b.z + 0.2), "lab_o")
	node("lab_i", Vector3(b.x - 0.6, y, b.z - 0.8), "lab_d")
	steps(Vector3(b.x + 5.2, w.height(b.x + 5.2, b.z), b.z + 0.15), Vector3(b.x + 4.43, y, b.z + 0.15), 1.8, white, true)
	var xs := []                      # rocks around the tide pools
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 34:
		var p := Vector2(-141, 30) + Vector2.from_angle(r.randf() * TAU) * r.randf_range(3.5, 13.0)
		xs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.18, 0.62)), g(p.x, p.y, -0.25)))
	w.place_rocks("rock3", 2.8, xs)
	for i in 7:
		var p := Vector2(-136, 31) + Vector2.from_angle(i * 1.9) * r.randf_range(1.5, 4.0)
		put("starfish", g(p.x, p.y, 0.02), i * 70, {"flat": true})

func _lagoon() -> void:
	var b := w.spot("lagoon")
	var o := {"tint": Color(0.02, 0.36, 0.34), "murk": 0.20, "choppy": 0.07, "splash": Vector3(b.x + 0.5, b.z - 12.5, 4.0)}
	w.still(Vector2(46, 40), Vector3(b.x, 9.55, b.z), o)
	# rocks behind, water over them
	var xs := []
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 34:
		var a := deg_to_rad(lerpf(192.0, 348.0, (i % 17) / 16.0) + r.randf_range(-3.0, 3.0))
		var low := i < 17
		var d := r.randf_range(12.6, 14.0) if low else r.randf_range(17.0, 19.5)
		var p := Vector2(b.x + cos(a) * d * 1.12, b.z + sin(a) * d)
		if not low:
			continue
		var sc := r.randf_range(1.0, 1.7) if low else r.randf_range(0.7, 1.1)
		xs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * 1.25, sc)), Vector3(p.x, 8.7 if low else w.height(p.x, p.y) - 0.9, p.y)))
	for i in 12:
		var a := r.randf_range(0.15, PI - 0.15)
		xs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.25, 0.6)), Vector3(b.x + cos(a) * 17.0, 9.35, b.z + sin(a) * 14.6)))
	w.place_rocks("rock1", 3.4, xs)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/fall.gdshader")
	fm.set_shader_parameter("noise", Mats.noise("soft"))
	var top := w.height(b.x + 0.5, b.z - 18.0) + 0.4
	for k in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var hw := [2.7, 1.9, 1.2][k] as float
		for i in 15:
			var t := i / 14.0
			var y := lerpf(top, 9.45, clampf(t * 1.25 - 0.25, 0.0, 1.0) ** 1.4)
			var z := b.z - 17.6 + minf(t * 14.0, 3.6) + t * 1.5 + k * 0.25
			for s in [-1.0, 1.0]:
				st.set_uv(Vector2(s * 0.5 + 0.5 + k * 0.3, t))
				st.set_normal(Vector3(0, 0.3, 1).normalized())
				st.add_vertex(Vector3(b.x + 0.5 + s * hw * (1.0 + t * 0.12) + [0.0, -0.7, 1.0][k], y, z))
		for i in 14:
			for q in [0, 2, 1, 1, 2, 3]:
				st.add_index(i * 2 + q)
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = fm
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var mist := GPUParticles3D.new()
	mist.amount = 60
	mist.lifetime = 3.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.0, 0.1, 0.8)
	pm.direction = Vector3(0, 1, 0.5)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.7
	pm.gravity = Vector3(0, -0.25, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.8
	mist.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	var mm := StandardMaterial3D.new()
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.albedo_color = Color(0.9, 0.96, 1.0, 0.07)
	mm.albedo_texture = soft()
	mm.proximity_fade_enabled = true
	q.material = mm
	mist.draw_pass_1 = q
	mist.position = Vector3(b.x + 0.5, 9.8, b.z - 12.3)
	add_child(mist)
	var fv := FogVolume.new()
	fv.size = Vector3(44, 14, 44)
	fv.position = Vector3(b.x, 13, b.z)
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	var fmat := FogMaterial.new()
	fmat.density = 0.016
	fmat.albedo = Color(0.85, 1.0, 0.92)
	fmat.edge_fade = 0.7
	fv.material = fmat
	add_child(fv)
	for a in [26.0, 94.0, 130.0, 160.0]:
		var p := Vector2(b.x, b.z) + Vector2.from_angle(deg_to_rad(a)) * 19.0
		var at := g(p.x, p.y)
		lantern_at(at, a, 0.45, 1.0, 6.0)
	w.lamp(Vector3(b.x, 9.0, b.z - 4.0), Color(0.2, 0.95, 0.8), 1.8, 13.0, {"fire": true, "fog": 0.2})
	w.lamp(Vector3(b.x + 0.5, 10.4, b.z - 11.0), Color(0.45, 0.8, 1.0), 2.6, 12.0, {"fire": true, "fog": 1.2, "far": 80.0})
	put("picnic", g(b.x + 17.5, b.z + 9.0), 200, {"flat": true})
	# the cliff in real rock: pieces side by side, on both sides of the fall
	for cl in [[-13.2, -13.4, 16, 20.0], [13.6, -13.4, -14, 20.0], [-21.5, -4.0, 66, 14.0], [22.0, -4.5, -64, 14.0], [15.6, -8.4, -40, 18.0], [12.6, -11.4, 150, 14.0], [-18.4, -9.6, 42, 17.0], [9.8, -14.6, 170, 15.0]]:
		var c := put("cliff1", Vector3(b.x + cl[0], 8.0, b.z + cl[1]), cl[2], {"size": cl[3], "flat": true, "far": 260.0})
		tame(c, 0.0, -1.0, Color(0.80, 0.78, 0.68))
		c.name = "cliff"
	for cl in [[176.0, 8.4, 1.5], [190.0, 9.0, 1.1], [32.0, 9.8, 1.3], [16.0, 10.6, 1.6], [163.0, 7.4, 0.9]]:
		var at := deg_to_rad(cl[0])
		tame(afloat("waterlily", Vector3(b.x + cos(at) * cl[1] * 1.1, 9.55, b.z + sin(at) * cl[1]), {"size": cl[2], "sink": 0.415 * cl[2], "calm": 3.0}), 0.0, 0.5)
	for i in 12:
		var at := deg_to_rad([140, 146, 152, 158, 165, 24, 30, 36, 43, 12, 172, 50][i])
		put("cattail", g(b.x + cos(at) * 15.4 * 1.12, b.z + sin(at) * 15.4, -0.05), i * 67.0, {"flat": true, "drop": ["Leaves"], "size": 0.9 + 0.2 * (i % 3), "far": 60.0})
	mark("lagoon", g(b.x + 14.5, b.z + 11.0), 140, "idle-subtle")
	mark("lagoon_sit", g(b.x + 12.0, b.z + 13.5), 160, "idle-subtle")
	var sw := {"wear": "swim"}
	towel(g(b.x + 1.9, b.z + 17.4, 0.01), 4, Color(0.20, 0.20, 0.22), Color(0.78, 0.20, 0.22))
	mark("lagoon_sun", g(b.x + 1.9, b.z + 17.4, 0.03), 4, "hug-knees", Vector3(1.1, 0, 0.1), sw.merged({"seat": 0.95}))
	mark("lagoon_wade", g(b.x - 0.6, b.z + 11.9), 0, "water-stand", Vector3(0.2, 0, -1.25), sw)
	mark("lagoon_float", Vector3(b.x - 0.4, 9.52, b.z + 9.0), 0, "float-back", Vector3(0.9, -0.9, 0.8), sw)
	mark("lagoon_deep", Vector3(b.x + 0.4, 9.55 - 1.30, b.z + 2.0), 180, "swim-idle", Vector3(0.1, -0.06, 1.25), sw)
	node("lagoon_in", g(b.x + 15.0, b.z + 11.5), "lagoon")

static var _soft: Texture2D
static func soft() -> Texture2D:
	if _soft == null:
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = gr
		_soft = gt
	return _soft

func _gazebo() -> void:
	var b := w.spot("gazebo")
	var m := put("gazebo", g(b.x, b.z, -0.05), 0, {"size": 6.2, "flat": true})
	paint(m, Mats.pbr("Marble012", 1.8, Color(1.0, 0.98, 0.95), {"rough": 0.8}))
	cyl(g(b.x, b.z, -0.3), 2.3, 0.62, Mats.pbr("Marble012", 1.8, Color(1.0, 0.98, 0.95), {"rough": 0.8}))
	for i in 8:
		var a := deg_to_rad(22.5 + i * 45.0)
		if i != 5 and i != 6:
			col(g(b.x + cos(a) * 1.9, b.z + sin(a) * 1.9, 1.5), Vector3(0.35, 3, 0.35))
	w.lamp(g(b.x, b.z, 3.1), WARM, 1.7, 8.0, {"shadow": true, "fire": true})
	for p in [Vector2(-6, 3), Vector2(5, 6), Vector2(6, -5)]:
		put("statue", g(b.x + p.x, b.z + p.y), p.x * 22, {"size": 2.0, "slim": 0.6})
	put("bench", g(b.x - 5.0, b.z + 6.0), 150, {"tall": 0.90})
	for i in 12:
		var a := i * TAU / 12.0
		var p := g(b.x + cos(a) * 8.6, b.z + sin(a) * 8.6)
		if absf(sin(a)) > 0.35 and i != 2:                        # there the way to the ridge goes out
			put("hibiscus", p, i * 50, {"flat": true, "size": 1.8})
	var fl := w.height(b.x, b.z) + 0.32
	for i in 8:                                 # lights from column to column
		var a0 := deg_to_rad(22.5 + i * 45.0)
		var a1 := deg_to_rad(67.5 + i * 45.0)
		string_lights(Vector3(b.x + cos(a0) * 1.95, fl + 2.75, b.z + sin(a0) * 1.95), Vector3(b.x + cos(a1) * 1.95, fl + 2.75, b.z + sin(a1) * 1.95), 0.22, 0.34)
	for i in 3:
		var q := put("cushions", Vector3(b.x + [1.15, 0.75, 1.35][i], fl - 0.01, b.z + [-0.55, -1.05, 0.1][i]), [20, 75, -30][i], {"only": ["pillow %d" % (i + 1)], "size": 0.62, "flat": true})
		q.rotation.x = 0.0
	lantern_at(Vector3(b.x + 0.55, fl, b.z - 0.55), 30, 0.36, 0.8, 4.0)
	lantern_at(Vector3(b.x + 0.85, fl, b.z + 0.75), 70, 0.30, 0.6, 3.5)
	put("champagne", Vector3(b.x + 0.62, fl, b.z + 0.05), 20, {"flat": true, "size": 0.38})
	for q in [Vector2(-3.0, -3.0), Vector2(-2.9, 1.4)]:
		put("plant_palm", g(b.x + q.x, b.z + q.y), q.y * 40, {"flat": true, "size": 1.2})
	for n in ["bench"]:
		mark("garden_bench", g(b.x - 4.855, b.z + 5.75), -30, "sitting-idle", Vector3.INF, {"down": 0.17})
	mark("gazebo", g(b.x - 0.3, b.z + 0.2, 0.32), 250, "idle-a")
	mark("garden", g(b.x - 8.5, b.z + 1.5), 30, "idle-subtle")
	node("gazebo_in", g(b.x - 1.0, b.z, 0.32), "gazebo")

func _lighthouse() -> void:
	var b := w.spot("lighthouse")
	var p := g(b.x, b.z, -0.1)
	put("lighthouse", p, rad_to_deg(atan2(8.0, 2.6)), {"flat": true, "far": 1500.0, "size": 26.6, "drop": ["#325"]})      # its own doorway, a metre up in the wall, is behind ours
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 3.6
	cy.height = 25.0
	cs.shape = cy
	cs.position = p + Vector3(0, 12.5, 0)
	_solid().add_child(cs)
	_light_door(b)
	var head := Node3D.new()
	head.name = "beam"
	head.position = p + Vector3(0, 23.2, 0)
	add_child(head)
	for s in [0.0, PI]:
		var l := SpotLight3D.new()
		l.spot_range = 130.0
		l.spot_angle = 5.0
		l.spot_attenuation = 0.4
		l.light_color = Color(1.0, 0.88, 0.62)
		l.light_volumetric_fog_energy = 26.0
		l.rotation = Vector3(-0.05, s, 0)
		head.add_child(l)
		w.lamps.append([l, 9.0, true])
	w.set_meta("beam", head)
	for s in [0.0, PI]:                       # what you see of it
		var cone := CylinderMesh.new()
		cone.top_radius = 0.35
		cone.bottom_radius = 5.5
		cone.height = 75.0
		cone.cap_top = false
		cone.cap_bottom = false
		cone.radial_segments = 32
		_beam(head, cone, Transform3D(Basis(Vector3.UP, s) * Basis(Vector3.RIGHT, PI * 0.5 - 0.05), Basis(Vector3.UP, s) * Vector3(0, -1.9, -38.4)), false)
	var quad := QuadMesh.new()
	quad.size = Vector2(10, 10)
	_beam(head, quad, Transform3D(), true)
	put("bench", g(b.x + 6.5, b.z + 5.0), 230, {"tall": 0.90})
	put("chest", g(b.x - 4.0, b.z + 3.6), 30, {"size": 0.8})
	mark("lighthouse", g(b.x + 7.0, b.z + 1.0), 240, "idle-subtle")
	mark("lighthouse2", g(b.x + 25.0, b.z + 0.5), 90, "idle-subtle")      # the rim above the sea
	mark("light_top", p + Vector3(-31.0, 14.0, 24.0), 0, "", Vector3(28.9, 6.6, -22.4))      # you, with the whole island below
	col(p + Vector3(-2.1, 20.4, 1.6), Vector3(1.6, 0.3, 1.6))
	mark("light_look", p + Vector3(0, 17.5, 0), 0, "", Vector3(13.5, -15.0, 5.0))      # up at the lamp
	ring("rim", Vector3(b.x + 23.4, 0, b.z + 0.5), 90.0, 2.5)
	mark("light_door", g(b.x + 8.0, b.z + 2.6), 225, "idle-subtle")
	lantern_at(g(b.x + 25.7, b.z + 3.3), 0, 0.45, 1.0, 5.0)
	node("light_in", g(b.x + 1.0, b.z + 6.0), "lighthouse")
	node("light_e", g(b.x + 6.0, b.z + 2.8), "light_in")
	node("light_rim", g(b.x + 22.0, b.z + 1.0), "light_e")

## The way in: a blue door in a stone frame, two steps, a lamp over it.
func _light_door(b: Vector3) -> void:
	var a := atan2(8.0, 2.6)                     # towards where the path ends
	var root := Node3D.new()
	root.position = g(b.x, b.z)
	root.rotation.y = a
	add_child(root)
	var stone := Mats.pbr("Concrete034", 1.2, Color(0.80, 0.77, 0.71))
	var blue := Mats.pbr("Planks012", 1.0, Color(0.14, 0.34, 0.46), {"paint": 1})
	var iron := Mats.flat(Color(0.05, 0.05, 0.055), 0.5, 0.7)
	var part := func(lo: Vector3, hi: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = hi - lo
		bm.material = m
		mi.mesh = bm
		mi.position = (lo + hi) * 0.5
		root.add_child(mi)
	part.call(Vector3(-0.95, -0.3, 2.6), Vector3(0.95, 0.32, 4.15), stone)
	part.call(Vector3(-1.15, -0.3, 2.6), Vector3(1.15, 0.16, 4.50), stone)
	part.call(Vector3(-0.72, 0.32, 2.6), Vector3(-0.52, 2.62, 3.62), stone)
	part.call(Vector3(0.52, 0.32, 2.6), Vector3(0.72, 2.62, 3.62), stone)
	part.call(Vector3(-0.80, 2.50, 2.6), Vector3(0.80, 2.78, 3.70), stone)
	part.call(Vector3(-0.90, 2.78, 2.6), Vector3(0.90, 2.86, 3.82), stone)
	part.call(Vector3(-0.84, 1.0, 2.3), Vector3(0.84, 2.80, 3.24), stone)
	part.call(Vector3(-0.86, 2.86, 2.3), Vector3(0.86, 3.62, 3.16), stone)      # over the top of the tower's own doorway
	part.call(Vector3(-0.52, 0.32, 2.6), Vector3(0.52, 2.50, 3.50), blue)
	for k in 4:
		part.call(Vector3(-0.40 + k * 0.265, 0.36, 3.5), Vector3(-0.395 + k * 0.265, 2.48, 3.504), iron)
	for h: float in [0.72, 1.92]:
		part.call(Vector3(-0.50, h, 3.5), Vector3(0.22, h + 0.055, 3.512), iron)
	part.call(Vector3(0.34, 1.30, 3.5), Vector3(0.40, 1.48, 3.51), iron)
	part.call(Vector3(0.35, 1.36, 3.5), Vector3(0.38, 1.39, 3.57), iron)
	part.call(Vector3(0.26, 1.365, 3.55), Vector3(0.38, 1.39, 3.575), iron)
	part.call(Vector3(-0.03, 2.60, 3.70), Vector3(0.03, 2.64, 3.92), iron)
	var out := Vector3(sin(a), 0, cos(a))
	var lp := root.position + out * 3.92
	cyl(lp + Vector3(0, 2.32, 0), 0.075, 0.20, _warm(), false, 0.06).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cyl(lp + Vector3(0, 2.52, 0), 0.10, 0.09, iron, false, 0.02)
	cyl(lp + Vector3(0, 2.29, 0), 0.08, 0.03, iron, false)
	w.lamp(lp + Vector3(0, 2.2, 0) + out * 0.25, WARM, 1.6, 7.0)
	w.halo(lp + Vector3(0, 2.42, 0), 1.3, Color(1.0, 0.68, 0.34), 0.26)
	col(root.position + out * 3.4 + Vector3(0, 0.0, 0), Vector3(1.9, 0.62, 1.5), Basis(Vector3.UP, a))
	var side := out.cross(Vector3.UP)
	put("plant_palm", g(b.x + out.x * 4.0 + side.x * 1.7, b.z + out.z * 4.0 + side.z * 1.7), 30, {"flat": true, "size": 1.3})
	put("plant_palm", g(b.x + out.x * 4.0 - side.x * 1.7, b.z + out.z * 4.0 - side.z * 1.7), 110, {"flat": true, "size": 1.3})
	var bc := g(b.x + out.x * 3.75 - side.x * 2.9, b.z + out.z * 3.75 - side.z * 2.9)
	put("barrel", bc, 0)

func _beam(to: Node3D, m: Mesh, at: Transform3D, halo: bool) -> void:
	var mi := MeshInstance3D.new()
	var k := ShaderMaterial.new()
	k.shader = load("res://shaders/beam.gdshader")
	k.set_shader_parameter("halo", halo)
	mi.mesh = m
	mi.material_override = k
	mi.transform = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 8.0
	to.add_child(mi)

## Six marks in a half circle around you.
func ring(n: String, c: Vector3, towards: float, r: float) -> void:
	for i in 6:
		var a := deg_to_rad(towards - 62.0 + i * 24.8)
		mark("%s%d" % [n, i], g(c.x + sin(a) * r, c.z + cos(a) * r), rad_to_deg(a), ["idle-subtle", "idle-a", "idle-foldarms", "idle-subtle", "idle-a", "idle-subtle"][i])
	mark(n + "_you", g(c.x, c.z), towards + 180.0, "idle-subtle")

func _cliff() -> void:
	var b := w.spot("cliff")
	put("bench", g(b.x + 1.0, b.z), 90, {"tall": 0.90})
	lantern_at(g(b.x + 1.2, b.z + 1.5), 0, 0.45, 1.0, 5.0)
	lantern_at(g(b.x + 1.3, b.z - 1.5), 40, 0.34, 0.8, 4.0)
	put("pillowbasket", g(b.x + 0.6, b.z + 2.1, -0.01), 70, {"flat": true})
	put("log", g(b.x + 3.4, b.z + 3.0, -0.08), 60, {"size": 1.5})
	mark("cliff", g(b.x + 4.5, b.z + 0.8), -90, "idle-subtle", Vector3(-1.25, 0, 0.45))
	mark("cliff_sit", g(b.x + 1.29, b.z - 0.45), -90, "sitting-idle", Vector3.INF, {"down": 0.18})

func _cove() -> void:
	var b := w.spot("cove")
	put("daybed", g(b.x + 3.0, b.z + 3.0, -0.08), 170, {"size": 2.6})
	put("rowboat", g(b.x - 6.0, b.z - 1.0, -0.15), 50)
	for p in [Vector2(5.5, 0.5), Vector2(-1.0, 5.0)]:
		torch(b.x + p.x, b.z + p.y)
	put("picnic", g(b.x + 0.5, b.z + 1.5), 200, {"flat": true})
	put("champagne", g(b.x + 1.2, b.z + 1.6), 0, {"flat": true})
	lantern_at(g(b.x + 1.35, b.z + 2.5), 10, 0.45, 0.9, 5.0)
	lantern_at(g(b.x - 0.4, b.z + 2.6), 60, 0.36, 0.7, 4.0)
	put("log", g(b.x - 2.6, b.z + 3.0, -0.06), 50, {"size": 1.6})
	put("firewood", g(b.x - 3.4, b.z + 1.4, -0.02), 100, {"size": 0.7})
	put("pillowbasket", g(b.x + 5.0, b.z + 2.4, -0.02), 30, {"flat": true})
	put("flipflops", g(b.x - 1.9, b.z - 3.0, 0.0), 190, {"flat": true})
	put("beachbag", g(b.x - 2.0, b.z - 4.2, -0.01), 80, {"flat": true, "size": 0.5})
	for i in 9:                                 # somebody laid shells around the picnic
		var a := i * TAU / 9.0
		put(["shell1", "shell2", "starfish"][i % 3], g(b.x + 0.7 + cos(a) * 1.05, b.z + 1.55 + sin(a) * 0.8, 0.0), i * 77, {"flat": true, "size": 0.12})
	mark("cove", g(b.x - 0.8, b.z - 1.4), 0, "idle-subtle", Vector3(1.2, 0, 0.5))
	mark("cove_sit", g(b.x - 0.2, b.z + 0.6), 0, "idle-subtle")
	towel(g(b.x - 1.0, b.z - 4.0, 0.01), 0, Color(0.12, 0.48, 0.34), Color(0.95, 0.92, 0.84))
	mark("cove_sun", g(b.x - 1.0, b.z - 4.0, 0.03), 0, "sun-front", Vector3(0.95, 0, -0.95), {"wear": "swim", "seat": 1.15})
	mark("cove_side", g(b.x - 1.0, b.z - 4.0, 0.03), -90, "sun-side", Vector3(1.15, 0, 0.15), {"wear": "swim", "seat": 1.05})
	mark("cove_wade", g(b.x - 2.5, b.z - 17.6), 180, "water-stand", Vector3(0.2, 0, 1.25), {"wear": "swim"})

func _paths() -> void:
	# low lanterns along the paths
	var iron := Mats.flat(Color(0.055, 0.052, 0.05), 0.45, 0.5)
	for e in w.data["lines"]:
		if e in ["beach bonfire", "bonfire beach_e", "beach_e surf", "beach beach_w", "beach_w bar", "lab pools"]:
			continue
		var pts: Array = w.data["lines"][e]
		var walked := 4.0
		for i in range(1, pts.size()):
			var a := Vector2(pts[i - 1][0], pts[i - 1][1])
			var b := Vector2(pts[i][0], pts[i][1])
			walked += a.distance_to(b)
			if walked > 13.0:
				walked = 0.0
				var side := (b - a).normalized().orthogonal() * (1.45 if i % 2 else -1.45)
				var p := g(b.x + side.x, b.y + side.y)
				if Vector2(p.x + 62.0, p.z + 78.0).length() < 26.0 and p.y < 9.9:      # not in the lagoon
					p = g(b.x - side.x, b.y - side.y)
				if absf(p.x) < 21.0 and p.z > -13.0 and p.z < 20.0:
					continue
				for q: Vector2 in [Vector2(-44.3, -68.7), Vector2(-112.7, -114.6), Vector2(10.7, -70.3)]:      # something stands there already
					if q.distance_to(Vector2(p.x, p.z)) < 0.6:
						p = g(b.x - side.x, b.y - side.y)
				bollard(p, iron, _warm())
				w.lamp(p + Vector3(0, 0.75, 0), WARM, 0.8, 5.0, {"far": 38.0})

func _shore() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 21
	for i in 46:                     # what the sea leaves behind
		var x := r.randf_range(-95.0, 95.0)
		var z := 60.0
		while w.height(x, z) > 0.75 and z < 100.0:
			z += 0.25
		z -= r.randf_range(0.0, 3.0)
		var n: String = ["shell2", "starfish", "shell1", "coconut", "shell2", "coral"][i % 6]
		put(n, g(x, z, -0.02), r.randf() * 360.0, {"flat": true, "far": 40.0})
	var xs := []
	for i in 60:                     # rocks at the foot of the cliffs
		var a := r.randf() * TAU
		var p := Vector2.ZERO
		var d := 90.0
		while d < 190.0 and w.height(cos(a) * d, sin(a) * d - 20.0) > -1.0:
			d += 0.5
		p = Vector2(cos(a) * d, sin(a) * d - 20.0)
		if p.y > 55.0 and absf(p.x) < 108.0 or p.distance_to(Vector2(-116, -120)) < 20.0:
			continue
		xs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.8, 2.4)), g(p.x, p.y, -0.8)))
	w.place_rocks("rock2", 2.8, xs)
	var rims := []
	for p in [Vector3(168, -11, 60), Vector3(182, -12, 32), Vector3(-176, -12, -60)]:      # deep enough that the slab of sea floor in the scan isn't seen
		var s := put("seastack", p, p.z * 3.0, {"size": 38.0, "far": 900.0, "slim": 0.5})
		s.name = "stack"
		rims.append(Vector4(p.x, p.z, 19.0, 0))
	while rims.size() < 3:
		rims.append(Vector4.ZERO)
	w.sea_m.set_shader_parameter("stacks", rims)

## Lantern Night: paper lanterns on the water and in the sky.
func lantern_night() -> void:
	if not lanterns.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 90:
		var l := lantern(0.5)
		var a := r.randf_range(-0.6, PI + 0.6)
		var d := r.randf_range(18.0, 110.0)
		l.position = Vector3(cos(a) * d * 1.3 - 10.0, r.randf_range(8.0, 60.0), 78.0 + sin(a) * d * 0.7)
		l.set_meta("v", Vector3(r.randf_range(-0.2, 0.3), r.randf_range(0.1, 0.35), r.randf_range(0.05, 0.3)))
		add_child(l)
		lanterns.append(l)
	for i in 26:
		var l := lantern(0.42)
		l.position = Vector3(r.randf_range(-60.0, 60.0), 0.05, r.randf_range(92.0, 120.0))
		l.set_meta("v", Vector3(r.randf_range(-0.05, 0.05), 0, 0.05))
		add_child(l)
		lanterns.append(l)
	for i in 5:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.6, 0.25)
		o.light_energy = 1.6
		o.omni_range = 26.0
		o.position = Vector3(-50.0 + i * 25.0, 7.0, 82.0)
		add_child(o)

static var _paper: ShaderMaterial
func lantern(size: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = size * 0.32
	c.top_radius = size * 0.44
	c.height = size
	c.radial_segments = 14
	c.cap_bottom = false
	if _paper == null:
		_paper = ShaderMaterial.new()
		var s := Shader.new()
		s.code = "shader_type spatial; render_mode unshaded, cull_disabled; void fragment(){ float y=UV.y; float r=sin(UV.x*44.0)*0.04+0.96; vec3 c=mix(vec3(1.0,0.52,0.16),vec3(1.0,0.30,0.08),clamp(1.0-y*2.0,0.0,1.0)); float f=0.85+0.15*sin(TIME*7.0+NODE_POSITION_WORLD.x*9.0); ALBEDO=c*r*f*(1.6+2.6*smoothstep(0.1,0.5,y)); }"
		_paper.shader = s
	c.material = _paper
	m.mesh = c
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func _process(dt: float) -> void:
	if w == null:
		return
	if w.has_meta("beam"):                    # dark since 1961, until somebody goes up and turns it
		var beam := w.get_meta("beam") as Node3D
		beam.visible = Game.women.is_empty() or Game.s.get("flags", {}).has("saved")
		beam.rotation.y += dt * 0.35
	for l in lanterns:
		l.position += (l.get_meta("v") as Vector3) * dt
		if l.position.y > 75.0:
			l.position.y = 6.0
	var t := Time.get_ticks_msec() * 0.001
	var y := get_node_or_null("yacht") as Node3D
	if y:
		y.position.y = -1.5 + sin(t * 0.6) * 0.09
		y.rotation.z = sin(t * 0.45) * 0.012

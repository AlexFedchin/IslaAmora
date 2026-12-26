class_name Places
extends Build
## Everything outside the villa: beach bar, bonfire, surf shack, dock, lab,
## lagoon with its waterfall, gazebo, lighthouse, cliff bench, secret cove.

const WARM := Color(1.0, 0.72, 0.42)
var w: World
var wood: Material
var old: Material
var rope: Material
var white: Material
var thatch: Material
var lanterns: Array[Node3D] = []

func build() -> void:
	name = "Places"
	w = World.me
	wood = Mats.pbr("Planks012", 1.6, Color(0.80, 0.62, 0.45))
	old = Mats.pbr("Planks012", 1.4, Color(0.62, 0.56, 0.50))
	rope = Mats.pbr("Rope001", 0.4, Color(0.9, 0.8, 0.62))
	white = Mats.pbr("Planks012", 1.8, Color(0.90, 0.90, 0.87), {"paint": 1})
	thatch = Mats.pbr("Rope001", 0.7, Color(0.78, 0.62, 0.38))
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
	return f

func torch(x: float, z: float, h := 1.8) -> void:
	var p := g(x, z, -0.05)
	put("torch", p, 0, {"size": h, "slim": 0.2})
	fire(p + Vector3(0, h + 0.02, 0), 0.5)

func glow(c: Color, e: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = Mats.lamp(c, e).duplicate()
	w.glows.append([m, e, false])
	return m

var _bulb: StandardMaterial3D
func bulbs(a: Vector3, b: Vector3, n: int, sag := 0.5) -> void:
	if _bulb == null:
		_bulb = glow(Color(1.0, 0.72, 0.38), 7.0)
	for k in n:
		var t := float(k) / (n - 1)
		var s := SphereMesh.new()
		s.radius = 0.04
		s.height = 0.08
		s.radial_segments = 8
		s.rings = 4
		s.material = _bulb
		var m := MeshInstance3D.new()
		m.mesh = s
		m.position = a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)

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
	put("cocktails", Vector3(b.x + 1.6, y + 1.14, b.z - 0.55), 0, {"size": 0.7, "flat": true})
	put("shaker", Vector3(b.x + 0.9, y + 1.14, b.z - 0.7), 0, {"flat": true})
	put("fruitbowl", Vector3(b.x - 1.8, y + 1.14, b.z - 0.6), 0, {"flat": true})
	put("surfboard", Vector3(b.x - 5.9, y, b.z - 4.0), 25, {"flat": true})
	text3("the Tipsy Parrot", Vector3(b.x, y + 3.05, b.z + 0.62), 0, 0.5, Color(1.0, 0.82, 0.5), "res://assets/ui/hand.ttf")
	for s in [-1.0, 1.0]:
		bulbs(Vector3(b.x + s * 6.3, y + 3.0, b.z - 4.3), Vector3(b.x + s * 6.3, y + 3.0, b.z + 3.5), 12)
		bulbs(Vector3(b.x + s * 6.3, y + 3.0, b.z + 3.5), Vector3(b.x + s * 1.2, y + 3.3, b.z + 0.8), 10)
		for z in [-4.35, 3.45]:
			cyl(Vector3(b.x + s * 6.3, y, b.z + z), 0.06, 3.05, old)
	for x in [-1.6, 0.4, 2.0]:
		cyl(Vector3(b.x + x, y + 2.15, b.z - 1.0), 0.10, 0.2, glow(WARM, 3.0), false, 0.05)
	w.lamp(Vector3(b.x, y + 2.1, b.z - 1.4), WARM, 2.4, 8.0, {"shadow": true})
	w.lamp(Vector3(b.x, y + 2.6, b.z + 2.4), Color(1.0, 0.6, 0.35), 1.7, 9.0)
	w.lamp(Vector3(b.x - 4.8, y + 2.4, b.z), Color(1.0, 0.35, 0.5), 1.1, 6.0)
	w.lamp(Vector3(b.x + 4.8, y + 2.4, b.z), Color(0.35, 0.8, 1.0), 0.9, 6.0)
	torch(b.x - 4.0, b.z + 6.0)
	torch(b.x + 4.0, b.z + 6.0)
	mark("bar", Vector3(b.x - 0.3, y, b.z - 1.75), 180, "idle-rail", Vector3(0, 0, 2.15))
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
	var log_ := Mats.pbr("Planks012", 0.7, Color(0.62, 0.52, 0.42), {"spec": 0.15})
	for i in 8:                              # a log to sit on for everybody
		var a := deg_to_rad(-165.0 + i * 41.0)
		var p := g(b.x + sin(a) * 2.75, b.z + cos(a) * 2.75)
		var c := cyl(p, 0.24, 1.25, log_, false)
		c.position = p + Vector3(0, 0.2, 0)
		c.rotation = Vector3(0, a, PI / 2)
		col(c.position, Vector3(1.25, 0.45, 0.45), Basis(Vector3.UP, a))
	for i in 8:
		var a := deg_to_rad(-165.0 + i * 41.0)
		mark("fire%d" % i, g(b.x + sin(a) * 2.42, b.z + cos(a) * 2.42), rad_to_deg(a), "sitting-idle")
	ring("circle", Vector3(b.x - 24.0, 0, b.z + 1.6), 0.0, 2.7)
	mark("beach_l", g(b.x - 24.0, b.z + 4.5), 180, "idle-subtle", Vector3(0.9, 0, -1.0))
	for i in 6:
		mark("beach_l%d" % i, g(b.x - 29.5 + i * 2.2, b.z + 4.0 + (i % 2) * 1.2), 180, "idle-subtle", Vector3(0.8, 0, -1.1))
	put("guitar", g(b.x + 3.1, b.z - 1.6), 30, {"flat": true})
	for p in [Vector2(-7, -3), Vector2(7, -3), Vector2(-6, 5), Vector2(6.5, 5)]:
		torch(b.x + p.x, b.z + p.y)

func _surf() -> void:
	var b := w.spot("surf")
	var y := b.y + 0.3
	deck(b.x - 4, b.z - 4, b.x + 4, b.z + 3, y, white)
	wall(Vector3(b.x - 4, y, b.z - 4), Vector3(b.x + 4, y + 2.8, b.z - 4), 0.12, Mats.pbr("Planks012", 1.6, Color(0.16, 0.56, 0.58), {"paint": 1}), [[b.x - 1.2, b.x + 1.2, y + 1.0, y + 2.0]])
	wall(Vector3(b.x + 4, y, b.z - 4), Vector3(b.x + 4, y + 2.8, b.z + 0.4), 0.12, Mats.pbr("Planks012", 1.6, Color(0.16, 0.56, 0.58), {"paint": 1}))
	for x in [-3.9, 3.9]:
		cyl(Vector3(b.x + x, y, b.z + 2.8), 0.07, 2.7, old)
	var r := box(Vector3(b.x - 4.7, y + 2.8, b.z - 4.7), Vector3(b.x + 4.7, y + 2.95, b.z + 3.9), thatch)
	r.rotation.x = deg_to_rad(3.0)
	for i in 5:
		var s := put("surfboard", Vector3(b.x - 3.2 + i * 0.75, y + 0.02, b.z - 3.7), 0, {"flat": true, "size": 2.0 + 0.12 * (i % 3)})
		s.rotation.x = -0.12
		if i % 2 == 1:
			var m := (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_active_material(0).duplicate() as StandardMaterial3D
			m.albedo_color = [Color(0.6, 1.0, 1.0), Color(1.0, 0.75, 0.6)][i / 2 % 2]
			paint(s, m)
	steps(Vector3(b.x - 4.9, w.height(b.x - 4.9, b.z + 0.8) - 0.02, b.z + 0.8), Vector3(b.x - 4.0, y, b.z + 0.8), 1.8, white, true)
	put("hammock", Vector3(b.x + 1.6, y, b.z + 0.3), 90, {"size": 2.6, "slim": 0.6})
	put("towel", Vector3(b.x - 3.4, y, b.z + 0.4), 90, {"size": 0.9, "flat": true})
	put("yogamat", Vector3(b.x + 3.4, y, b.z - 2.6), 0, {"flat": true})
	put("jetski", g(b.x + 8.0, b.z + 11.5, -0.12), 200)
	put("kayak", g(b.x - 11.5, b.z + 1.5, 0.0), 60, {"drop": ["Object_19", "Object_14", "Object_15", "Object_16"], "size": 3.6})
	put("volleyballnet", g(b.x - 21.0, b.z + 9.5), -10, {"size": 8.5, "flat": true})
	put("cocktails", Vector3(b.x + 0.2, y + 1.0, b.z - 3.94), 0, {"only": ["Highball"], "size": 0.16, "flat": true})
	text3("Reyes Surf & Salsa", Vector3(b.x, y + 2.35, b.z - 4.08), 180, 0.42, Color(1, 0.95, 0.8), "res://assets/ui/hand.ttf")
	text3("Reyes Surf & Salsa", Vector3(b.x, y + 2.45, b.z - 3.9), 0, 0.42, Color(1, 0.95, 0.8), "res://assets/ui/hand.ttf")
	bulbs(Vector3(b.x - 4.5, y + 2.75, b.z + 3.7), Vector3(b.x + 4.5, y + 2.75, b.z + 3.7), 16, 0.35)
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
		mark("towel%d" % i, g(q.x, q.y, 0.03), yaw, ["lean-hands", "hug-knees", "sun-recline", "sun-side", "lean-hands", "sun-front"][i], Vector3.INF, sw.merged({"seat": 0.95}))
	mark("towel_you", g(o.x + 0.1, o.y + 0.5), 0, "idle-subtle", Vector3.INF, {"seat": 0.95})
	for i in 2:
		put("parasol", g(o.x - 2.4 + i * 4.8, o.y - 3.6, -0.05), 40 * i, {"slim": 0.12, "size": 2.5})
	put("coolbox", g(o.x + 0.9, o.y - 3.4), 15, {"flat": true})
	put("barbottles", g(o.x + 0.9, o.y - 3.4, 0.10), 15, {"flat": true, "size": 0.42})
	put("volleyball", g(o.x + 4.6, o.y + 1.4), 0, {"flat": true})
	put("sunscreen", g(o.x - 1.4, o.y - 1.0), 70, {"flat": true})
	put("snorkel", g(o.x - 3.6, o.y - 0.2), 20, {"flat": true})
	put("beachball", g(o.x + 3.1, o.y + 4.0), 0, {"flat": true})
	put("swimrings", g(o.x - 4.6, o.y + 2.6), 0, {"flat": true, "only": ["Ring_06"], "size": 1.0})
	for i in 2:                                 # at the net
		mark("net%d" % i, g(38.2 + i * 1.6, 72.0 + i * 2.6), -80, ["hip-stand", "idle-a"][i], Vector3(1.6, 0, 0.4), sw)
	mark("sea_wade", g(30.0, 92.0), 180, "water-stand", Vector3(0.35, 0, 1.25), sw)
	mark("sea_float", Vector3(58.0, -0.02, 112.0), 200, "float-back", Vector3(0.56, -1.34, -1.1), sw)
	mark("sea_deep", Vector3(58.0, -1.30, 112.0), 180, "swim-idle", Vector3(0.1, -0.06, 1.25), sw)
	mark("sea_board", Vector3(56.0, -0.02, 114.0), 180, "sit-rim", Vector3(1.0, -0.4, 0.5), sw)

func _dock() -> void:
	var b := w.spot("dock")
	var y := 1.15
	var z0 := b.z - 1.0
	deck(b.x - 1.4, z0, b.x + 1.4, b.z + 46.0, y, old)
	deck(b.x - 5.0, b.z + 38.0, b.x + 5.0, b.z + 46.2, y + 0.005, old)
	steps(Vector3(b.x, w.height(b.x, z0 - 0.9), z0 - 0.9), Vector3(b.x, y, z0), 2.8, old)
	for i in 8:
		var z := b.z + 2.0 + i * 5.0
		var s := -1.0 if i % 2 else 1.0
		cyl(Vector3(b.x + s * 1.32, y, z), 0.07, 1.05, old)
		put("lanternfloor", Vector3(b.x + s * 1.15, y, z + 0.4), i * 40, {"size": 0.38, "flat": true})
		if i % 2 == 0:
			w.lamp(Vector3(b.x + s * 1.1, y + 0.5, z + 0.4), WARM, 1.1, 5.5, {"fire": true})
	put("outdoorsofa", Vector3(b.x - 3.6, y, b.z + 41.0), 90, {"size": 1.6})
	put("bench", Vector3(b.x + 3.2, y, b.z + 39.0), 0, {"size": 1.7})
	put("rowboat", Vector3(b.x + 2.9, -0.25, b.z + 24.0), 8, {"size": 4.0})
	var yacht := put("speedboat", Vector3(b.x - 13.5, -1.5, b.z + 46.0), 0, {"far": 900.0, "size": 24.0, "slim": 0.8})
	yacht.name = "yacht"
	w.lamp(Vector3(b.x - 13.5, 4.5, b.z + 44.0), WARM, 1.6, 12.0, {"far": 200.0})
	mark("dock_end", Vector3(b.x + 0.4, y, b.z + 44.6), 180, "idle-subtle", Vector3(-1.15, 0, -0.6))
	mark("dock_side", Vector3(b.x - 1.6, y, b.z + 44.2), 140, "idle-subtle", Vector3(1.25, 0, -0.4))
	for i in 6:
		mark("dock_%d" % i, Vector3(b.x + [-3.2, -2.0, -0.7, 0.9, 2.2, 3.4][i], y, b.z + [43.6, 44.8, 45.2, 45.2, 44.8, 43.6][i]), 180, "idle-subtle", Vector3(0.3, 0, -1.3))
		mark("dockseat%d" % i, Vector3(b.x + [-3.3, -2.3, -1.3, 1.3, 2.3, 3.3][i], y - 0.43, b.z + 46.45), 205 if i < 3 else 155, "sitting-idle")     # on the edge, legs over the water
	mark("dockseat_you", Vector3(b.x, y, b.z + 45.9), 180, "idle-subtle")
	mark("dock_sit", Vector3(b.x + 0.75, y - 0.43, b.z + 46.45), 142, "sitting-idle", Vector3(-1.0, 0.43, -0.45))
	node("dock_a", Vector3(b.x, y, b.z), "dock")
	node("dock_b", Vector3(b.x, y, b.z + 40.0), "dock_a")
	node("dock_c", Vector3(b.x, y, b.z + 43.8), "dock_b")

func _lab() -> void:
	var b := w.spot("lab")
	var y := b.y + 0.4
	deck(b.x - 4, b.z - 4, b.x + 4.4, b.z + 4, y, white)
	wall(Vector3(b.x - 4, y, b.z - 4), Vector3(b.x + 4, y + 2.9, b.z - 4), 0.14, white, [[b.x - 3.0, b.x + 0.5, y + 1.0, y + 2.3]])
	wall(Vector3(b.x + 4, y, b.z - 4), Vector3(b.x + 4, y + 2.9, b.z + 2.5), 0.14, white, [[b.z - 0.6, b.z + 0.9, y, y + 2.3]])
	wall(Vector3(b.x - 4, y, b.z + 2.5), Vector3(b.x + 4, y + 2.9, b.z + 2.5), 0.14, white, [[b.x - 3.2, b.x + 2.6, y + 0.95, y + 2.4]])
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
	put("bookshelf", Vector3(b.x + 3.7, y, b.z - 2.4), -90, {"size": 1.9})
	put("aquarium", Vector3(b.x + 0.6, y + 0.72, b.z + 2.0), 90, {"size": 1.7, "slim": 0.9})
	box(Vector3(b.x - 0.4, y, b.z + 1.6), Vector3(b.x + 1.6, y + 0.72, b.z + 2.4), old)
	w.lamp(Vector3(b.x + 0.6, y + 1.3, b.z + 1.5), Color(0.3, 0.9, 1.0), 1.3, 4.5, {"fire": true})
	w.lamp(Vector3(b.x - 0.6, y + 2.5, b.z - 1.4), Color(1.0, 0.85, 0.65), 2.0, 8.0, {"shadow": true})
	text3("Marine Station Nº 1", Vector3(b.x + 4.1, y + 2.55, b.z + 0.15), 90, 0.26, Color(0.1, 0.25, 0.32))
	mark("reef", Vector3(-73.6, -1.30, 112.0), 90, "swim-idle", Vector3(-1.25, -0.06, 0.1), {"wear": "swim"})
	mark("reef_float", Vector3(-73.6, -0.02, 112.0), 160, "float-back", Vector3(1.13, -1.34, -0.49), {"wear": "swim"})
	mark("lab", Vector3(b.x - 1.9, y, b.z - 2.45), 0, "idle-a", Vector3(1.2, 0, 0.55))
	mark("lab_talk", Vector3(b.x - 0.8, y, b.z - 1.0), 90, "idle-subtle")
	mark("pools", g(-134.5, 33.5), -110, "idle-a")
	node("lab_o", Vector3(b.x + 5.6, w.height(b.x + 5.6, b.z + 0.2), b.z + 0.2), "lab")
	node("lab_d", Vector3(b.x + 3.4, y, b.z + 0.2), "lab_o")
	node("lab_i", Vector3(b.x - 0.6, y, b.z - 0.8), "lab_d")
	steps(Vector3(b.x + 5.2, w.height(b.x + 5.2, b.z), b.z + 0.15), Vector3(b.x + 4.4, y, b.z + 0.15), 1.8, white)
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
		if absf(p.x - b.x - 0.5) < 3.4 and not low:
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
	for a in [30.0, 75.0, 130.0, 160.0]:
		var p := Vector2(b.x, b.z) + Vector2.from_angle(deg_to_rad(a)) * 19.0
		var at := g(p.x, p.y)
		put("lanternfloor", at, a, {"size": 0.45, "flat": true})
		w.lamp(at + Vector3(0, 0.5, 0), WARM, 1.0, 6.0, {"fire": true})
	w.lamp(Vector3(b.x, 9.0, b.z - 4.0), Color(0.2, 0.95, 0.8), 1.8, 13.0, {"fire": true, "fog": 0.2})
	w.lamp(Vector3(b.x + 0.5, 10.4, b.z - 11.0), Color(0.45, 0.8, 1.0), 2.6, 12.0, {"fire": true, "fog": 1.2, "far": 80.0})
	put("picnic", g(b.x + 17.5, b.z + 9.0), 200, {"flat": true})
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
	put("bench", g(b.x - 5.0, b.z + 6.0), 150)
	for i in 12:
		var a := i * TAU / 12.0
		var p := g(b.x + cos(a) * 8.6, b.z + sin(a) * 8.6)
		if absf(sin(a)) > 0.35:
			put("hibiscus", p, i * 50, {"flat": true, "size": 1.8})
	for n in ["bench"]:
		mark("garden_bench", g(b.x - 5.1, b.z + 6.1), -30, "sitting-idle")
	mark("gazebo", g(b.x - 0.3, b.z + 0.2, 0.32), 250, "idle-a")
	mark("garden", g(b.x - 8.5, b.z + 1.5), 30, "idle-subtle")
	node("gazebo_in", g(b.x - 1.0, b.z, 0.32), "gazebo")

func _lighthouse() -> void:
	var b := w.spot("lighthouse")
	var p := g(b.x, b.z, -0.1)
	put("lighthouse", p, 200, {"flat": true, "far": 1500.0, "size": 26.6})
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 3.6
	cy.height = 25.0
	cs.shape = cy
	cs.position = p + Vector3(0, 12.5, 0)
	_solid().add_child(cs)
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
	put("bench", g(b.x + 6.5, b.z + 5.0), 230)
	put("chest", g(b.x - 4.0, b.z + 3.6), 30, {"size": 0.8})
	mark("lighthouse", g(b.x + 7.0, b.z + 1.0), 240, "idle-subtle")
	mark("lighthouse2", g(b.x + 25.0, b.z + 0.5), 90, "idle-subtle")      # the rim above the sea
	mark("light_top", p + Vector3(-31.0, 14.0, 24.0), 0, "", Vector3(28.9, 6.6, -22.4))      # you, with the whole island below
	col(p + Vector3(-2.1, 20.4, 1.6), Vector3(1.6, 0.3, 1.6))
	mark("light_look", p + Vector3(0, 17.5, 0), 0, "", Vector3(13.5, -15.0, 5.0))      # up at the lamp
	ring("rim", Vector3(b.x + 23.4, 0, b.z + 0.5), 90.0, 2.5)
	mark("light_door", g(b.x + 8.0, b.z + 2.6), 225, "idle-subtle")
	put("lanternfloor", g(b.x + 25.6, b.z + 2.0), 0, {"size": 0.45, "flat": true})
	w.lamp(g(b.x + 25.6, b.z + 2.0, 0.5), WARM, 1.0, 5.0, {"fire": true})
	node("light_in", g(b.x + 1.0, b.z + 6.0), "lighthouse")
	node("light_e", g(b.x + 6.0, b.z + 2.8), "light_in")
	node("light_rim", g(b.x + 22.0, b.z + 1.0), "light_e")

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
	put("bench", g(b.x + 1.0, b.z), 90)
	put("lanternfloor", g(b.x + 1.2, b.z + 1.5), 0, {"size": 0.45, "flat": true})
	w.lamp(g(b.x + 1.2, b.z + 1.5, 0.5), WARM, 1.0, 5.0, {"fire": true})
	mark("cliff", g(b.x + 4.5, b.z + 0.8), -90, "idle-subtle", Vector3(-1.25, 0, 0.45))
	mark("cliff_sit", g(b.x + 1.15, b.z - 0.45), -90, "sitting-idle")

func _cove() -> void:
	var b := w.spot("cove")
	put("daybed", g(b.x + 3.0, b.z + 3.0, -0.08), 170, {"size": 2.6})
	put("rowboat", g(b.x - 6.0, b.z - 1.0, -0.15), 50)
	for p in [Vector2(5.5, 0.5), Vector2(-1.0, 5.0)]:
		torch(b.x + p.x, b.z + p.y)
	put("picnic", g(b.x + 0.5, b.z + 1.5), 200, {"flat": true})
	put("champagne", g(b.x + 1.2, b.z + 1.6), 0, {"flat": true})
	mark("cove", g(b.x - 0.8, b.z - 1.4), 0, "idle-subtle", Vector3(1.2, 0, 0.5))
	mark("cove_sit", g(b.x - 0.2, b.z + 0.6), 0, "idle-subtle")
	towel(g(b.x - 1.0, b.z - 4.0, 0.01), 0, Color(0.12, 0.48, 0.34), Color(0.95, 0.92, 0.84))
	mark("cove_sun", g(b.x - 1.0, b.z - 4.0, 0.03), 0, "sun-front", Vector3(0.95, 0, -0.95), {"wear": "swim", "seat": 1.15})
	mark("cove_side", g(b.x - 1.0, b.z - 4.0, 0.03), 0, "sun-side", Vector3(0.15, 0, -1.15), {"wear": "swim", "seat": 1.05})
	mark("cove_wade", g(b.x - 2.5, b.z - 17.6), 180, "water-stand", Vector3(0.2, 0, 1.25), {"wear": "swim"})

func _paths() -> void:
	# low lanterns along the paths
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
				if absf(p.x) < 21.0 and p.z > -13.0 and p.z < 20.0:
					continue
				cyl(p - Vector3(0, 0.1, 0), 0.05, 0.62, old, false)
				cyl(p + Vector3(0, 0.52, 0), 0.075, 0.13, glow(WARM, 3.0), false, 0.06)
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
	for p in [Vector3(168, -7, 60), Vector3(182, -8, 32), Vector3(-176, -8, -60)]:
		var s := put("seastack", p, p.z * 3.0, {"size": 34.0, "far": 900.0, "slim": 0.5})
		s.name = "stack"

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

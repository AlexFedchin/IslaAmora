class_name Villa
extends Build
## Villa Amora: ground floor, upper floor, roof deck, terrace and infinity pool.
## South (+z) looks over the sea. F: ground floor, U: upper floor.

const F := 9.0
const C := 12.4
const U := 12.75
const T := 15.85
const WARM := Color(1.0, 0.72, 0.42)

var plaster: Material
var stone: Material
var wood: Material
var slat: Material
var trav: Material
var oak: Material
var dark: Material
var w: World

func build() -> void:
	name = "Villa"
	w = World.me
	plaster = Mats.pbr("Plaster001", 2.4, Color(0.97, 0.955, 0.93), {"spec": 0.12})
	stone = Mats.pbr("Bricks075A", 2.2, Color(0.95, 0.90, 0.82))
	wood = Mats.pbr("Wood066", 1.6, Color(0.92, 0.74, 0.56))
	slat = Mats.pbr("Planks012", 1.8, Color(0.98, 0.80, 0.60), {"spec": 0.15})
	trav = Mats.pbr("Travertine009", 2.4, Color(1.0, 0.97, 0.92), {"rough": 0.75})
	oak = Mats.pbr("WoodFloor051", 2.0, Color(0.96, 0.86, 0.74), {"rough": 0.8})
	dark = Mats.flat(Color(0.045, 0.045, 0.05), 0.4, 0.6)
	_shell()
	await get_tree().process_frame
	_terrace()
	await get_tree().process_frame
	_living()
	_kitchen()
	await get_tree().process_frame
	_music()
	_library()
	await get_tree().process_frame
	_upstairs()
	_ways()
	var day := Color(1.0, 0.93, 0.84)
	room(Vector3(-7, F, -12), Vector3(7, C, 2), day, 0.62)
	room(Vector3(7, F, -12), Vector3(16, C, 2), day, 0.60)
	room(Vector3(-16, F, -5), Vector3(-7, C, 2), day, 0.60)
	room(Vector3(-16, F, -12), Vector3(-7, C, -5), day, 0.42)
	room(Vector3(3, U, -8.4), Vector3(14, T, -1), day, 0.60)
	room(Vector3(-8, U, -8.4), Vector3(3, T, -1), day, 0.62)
	room(Vector3(-8, U, -12), Vector3(14, T, -8.4), day, 0.5)

func _shell() -> void:
	# floors: solid down into the ground
	box(Vector3(-16, 5, -12), Vector3(16, F, 2), trav)
	# ground floor ceiling = upper floor, with a hole for the stairs
	var hx0 := 0.3
	var hx1 := 6.6
	box(Vector3(-16.8, C, -10.3), Vector3(16.8, U, 3.2), plaster)
	box(Vector3(-16.8, C, -12.4), Vector3(hx0, U, -10.3), plaster)
	box(Vector3(hx1, C, -12.4), Vector3(16.8, U, -10.3), plaster)
	box(Vector3(hx0, C, -12.4), Vector3(hx1, U, -12.0), plaster)
	# warm wood under the overhang and over the living room
	box(Vector3(-16.7, C - 0.03, 0.0), Vector3(16.7, C, 3.1), slat, false)
	box(Vector3(-6.8, C - 0.03, -10.2), Vector3(6.8, C, 0.0), slat, false)
	# outer walls
	wall(Vector3(-16, F, -12), Vector3(16, C, -12), 0.3, plaster, [[-4.2, -1.4, F, F + 2.8], [8.2, 13.6, F + 1.1, F + 2.4], [-14.4, -9.0, F + 1.9, F + 2.9]])
	wall(Vector3(-16, F, -12), Vector3(-16, C, 2), 0.4, stone, [[-3.4, 0.2, F + 0.5, F + 2.9]])
	wall(Vector3(16, F, -12), Vector3(16, C, 2), 0.3, plaster, [[-4.4, -1.8, F, F + 2.8]])
	glazing(Vector3(8.2, F + 1.1, -12), Vector3(13.6, F + 2.4, -12), 1.8)
	glazing(Vector3(-14.4, F + 1.9, -12), Vector3(-9.0, F + 2.9, -12), 1.8)
	glazing(Vector3(-16, F + 0.5, -3.4), Vector3(-16, F + 2.9, 0.2), 1.8)
	glazing(Vector3(-15.85, F, 2), Vector3(15.85, C, 2), 1.98, [[-4.0, 2.0], [9.9, 13.9], [-13.8, -11.9]])
	# inside
	wall(Vector3(-7, F, -11.9), Vector3(-7, C, 1.9), 0.2, plaster, [[-3.4, -0.9, F, F + 2.7], [-9.9, -7.4, F, F + 2.7]])
	wall(Vector3(-15.8, F, -5), Vector3(-7.1, C, -5), 0.2, plaster)
	wall(Vector3(7, F, -11.9), Vector3(7, C, -6.2), 0.24, stone)
	for x in [-16.0, 7.0]:
		box(Vector3(x - 0.02, F, 1.9), Vector3(x + 0.02, C, 2.1), dark, false)
	# porch
	box(Vector3(-7, 8.4, -15.6), Vector3(2, F, -12), trav)
	box(Vector3(-7.4, F + 3.0, -16.0), Vector3(2.4, F + 3.2, -12), slat, false)
	for x in [-6.8, 1.8]:
		box(Vector3(x - 0.09, F, -15.6), Vector3(x + 0.09, F + 3.0, -15.42), dark)
	box(Vector3(-7.0, F, -12.22), Vector3(-4.2, F + 3.0, -12.14), wood, false)
	box(Vector3(-1.4, F, -12.22), Vector3(2.0, F + 3.0, -12.14), wood, false)
	put("plant_palm", Vector3(-5.9, F, -14.6))
	put("plant_monstera", Vector3(1.0, F, -14.4), 40)
	put("lanternfloor", Vector3(-4.5, F, -13.0))
	put("lanternfloor", Vector3(-1.1, F, -13.0), 40)
	text3("Villa Amora", Vector3(0.45, F + 2.0, -12.24), 180, 0.42, Color(1.0, 0.86, 0.6))
	w.lamp(Vector3(-2.8, F + 2.7, -14.2), WARM, 2.2, 8.0)
	# upper storey
	wall(Vector3(-8, U, -12), Vector3(14, T, -12), 0.3, plaster, [[10.0, 13.4, U + 1.3, U + 2.4], [-6.0, -3.0, U + 1.0, U + 2.3], [0.8, 6.2, U + 1.0, U + 2.5]])
	glazing(Vector3(10.0, U + 1.3, -12), Vector3(13.4, U + 2.4, -12), 1.7)
	glazing(Vector3(-6.0, U + 1.0, -12), Vector3(-3.0, U + 2.3, -12), 1.5)
	glazing(Vector3(0.8, U + 1.0, -12), Vector3(6.2, U + 2.5, -12), 1.8)
	wall(Vector3(-8, U, -12), Vector3(-8, T, -1), 0.3, stone, [[-11.6, -9.4, U, U + 2.5]])
	wall(Vector3(14, U, -12), Vector3(14, T, -1), 0.3, plaster, [[-6.8, -3.2, U + 0.4, U + 2.5]])
	glazing(Vector3(14, U + 0.4, -6.8), Vector3(14, U + 2.5, -3.2), 1.8)
	glazing(Vector3(-7.85, U, -1), Vector3(13.85, T, -1), 1.97, [[-4.0, -1.9], [5.9, 8.0]])
	wall(Vector3(-7.85, U, -8.4), Vector3(13.85, T, -8.4), 0.18, plaster, [[-3.2, -1.7, U, U + 2.4], [3.5, 5.0, U, U + 2.4], [11.2, 12.5, U, U + 2.4]])
	wall(Vector3(3, U, -8.3), Vector3(3, T, -1.1), 0.18, plaster)
	wall(Vector3(9.8, U, -11.9), Vector3(9.8, T, -8.5), 0.18, plaster)
	box(Vector3(-7.85, U, -10.3), Vector3(13.85, U + 0.02, -1), oak, false)
	box(Vector3(6.6, U, -11.85), Vector3(9.7, U + 0.02, -10.3), oak, false)
	box(Vector3(-7.85, U, -11.85), Vector3(0.3, U + 0.02, -10.3), oak, false)
	box(Vector3(9.9, U, -11.85), Vector3(13.85, U + 0.03, -8.5), Mats.pbr("Tiles141", 1.6), false)
	box(Vector3(-9.2, T, -13.0), Vector3(15.2, T + 0.35, 0.9), plaster)
	box(Vector3(-9.1, T - 0.03, -12.9), Vector3(15.1, T, 0.8), slat, false)
	# light strips under the roofs
	for s in [[Vector3(-16.6, C - 0.06, 3.0), Vector3(16.6, C - 0.03, 3.06)], [Vector3(-9.0, T - 0.06, 0.7), Vector3(15.0, T - 0.03, 0.76)]]:
		box(s[0], s[1], glow(WARM, 5.0), false)
	# balcony and roof deck
	box(Vector3(-16.6, U, -12.2), Vector3(-8.15, U + 0.05, 3.1), slat)
	box(Vector3(-8.15, U, -0.9), Vector3(16.7, U + 0.05, 3.1), slat)
	rail(Vector3(-16.6, U, 3.0), Vector3(16.6, U, 3.0))
	rail(Vector3(-16.6, U, -12.2), Vector3(-16.6, U, 3.0))
	rail(Vector3(16.6, U, -0.9), Vector3(16.6, U, 3.0))
	rail(Vector3(14.2, U, -0.9), Vector3(16.6, U, -0.9))
	rail(Vector3(-16.6, U, -12.2), Vector3(-8.2, U, -12.2))
	# stairs
	steps(Vector3(0.5, F, -11.05), Vector3(6.6, U, -11.05), 1.4, wood)
	rail(Vector3(0.3, U, -10.25), Vector3(6.6, U, -10.25))
	rail(Vector3(0.3, U, -11.9), Vector3(0.3, U, -10.3))

func glow(c: Color, e: float, fire := false) -> StandardMaterial3D:
	var m: StandardMaterial3D = Mats.lamp(c, e).duplicate()
	w.glows.append([m, e, fire])
	return m

## Everything for a day in the sun: who lies, sits, floats and swims where. W: the surface of the pool.
const W := 8.86
func _poolside() -> void:
	var sw := {"wear": "swim"}
	var coral := Color(0.93, 0.45, 0.36)
	var cream := Color(0.95, 0.92, 0.84)
	var teal := Color(0.12, 0.52, 0.56)
	var sun := Color(0.95, 0.74, 0.28)
	var navy := Color(0.10, 0.17, 0.33)
	put("towelfolded", Vector3(-9.1, F, 8.1), 20, {"flat": true, "size": 0.42})
	put("towelfolded", Vector3(-9.05, F + 0.10, 8.12), 32, {"flat": true, "size": 0.40})
	put("sunscreen", Vector3(-5.65, F, 7.9), 40, {"flat": true})
	put("coolbox", Vector3(2.3, F, 6.9), -20, {"flat": true, "size": 0.62})
	put("barbottles", Vector3(2.3, F + 0.10, 6.9), -20, {"flat": true, "size": 0.42})
	put("beachball", Vector3(-12.9, F, 8.3), 0, {"flat": true})
	towel(Vector3(1.6, F, 8.3), 90, coral, cream)
	towel(Vector3(-13.4, F, 6.4), 0, navy, cream)
	var fl := afloat("flamingofloat", Vector3(-9.4, W, 13.8))
	fl.name = "Flamingo"
	afloat("swimrings", Vector3(1.8, W, 15.3), {"only": ["Ring_04"], "size": 1.15, "sink": 0.10})
	afloat("swimrings", Vector3(-12.4, W, 11.0), {"only": ["Ring_05"], "size": 1.10, "sink": 0.10})
	for i in 4:                       # on the loungers
		var x := -10.8 + i * 3.4
		mark("pool_sun%d" % i, Vector3(x, F + 0.36, 7.25), 180, ["sun-recline", "sun-recline", "sun-front", "sun-recline"][i], Vector3(1.25, 0, 0.45), sw.merged({"seat": 0.88}))
	mark("pool_towel", Vector3(1.6, F + 0.02, 8.3), 180, "lean-hands", Vector3(-1.1, 0, 0.2), sw.merged({"seat": 0.95}))
	mark("pool_rim", Vector3(-1.6, F - 0.01, 9.10), 180, "sit-rim", Vector3(-0.95, 0, -0.12), sw.merged({"seat": 0.85}))
	mark("pool_rim2", Vector3(-0.5, F - 0.01, 9.10), 180, "sit-rim", Vector3(-0.95, 0, -0.12), sw.merged({"seat": 0.85}))
	mark("pool_arms", Vector3(-2.3, F, 9.03), 0, "edge-arms", Vector3(0.15, 0, -1.05), sw.merged({"seat": 1.12}))
	mark("pool_float", Vector3(-5.0, W - 0.03, 12.6), 160, "float-back", Vector3(1.13, -1.36, -0.49), sw)
	mark("pool_deep", Vector3(-3.0, W - 1.36, 12.4), 0, "swim-idle", Vector3(0.1, -0.08, -1.25), sw.merged({"far": 2.0}))
	mark("pool_steps", Vector3(4.7, 8.04, 9.9), 90, "water-stand", Vector3(-1.3, -0.35, 0.25), sw)
	mark("pool_lap", Vector3(-2.0, W - 1.36, 10.4), 90, "swim-idle", Vector3(0.0, 0.3, -1.6), sw.merged({"far": 2.4, "laps": [Vector3(-12.4, W, 10.5), Vector3(2.4, W, 10.5)]}))
	mark("pool_stand", Vector3(3.3, F, 7.9), 150, "hip-stand", Vector3(-0.7, 0, 1.2), sw)
	mark("pool_stand2", Vector3(-6.2, F, 8.3), 180, "sunscreen", Vector3(0.9, 0, -0.9), sw)
	# the party: a place for each of them, and yours on the edge
	mark("party0", Vector3(-0.8, F - 0.01, 9.10), 180, "sit-rim", Vector3.INF, sw)
	mark("party1", Vector3(-13.4 + 11.6, F - 0.01, 9.10), 180, "sit-rim", Vector3.INF, sw)
	mark("party2", Vector3(-0.6, F + 0.36, 7.25), 180, "sun-recline", Vector3.INF, sw)
	mark("party3", Vector3(-3.3, F, 8.75), 120, "hip-stand", Vector3.INF, sw)
	mark("party4", Vector3(-4.0, F + 0.36, 7.25), 180, "sun-recline", Vector3.INF, sw)
	mark("party5", Vector3(-1.4, W - 1.36, 10.9), -35, "swim-idle", Vector3.INF, sw)
	mark("party_you", Vector3(1.9, F, 8.4), 82, "idle-subtle")

func _terrace() -> void:
	var deck := Mats.pbr("Travertine009", 1.8, Color(0.96, 0.92, 0.85), {"rough": 0.95})
	var azul := Mats.pbr("Tiles101", 1.2, Color(0.75, 1.0, 1.0), {"rough": 0.6})
	box(Vector3(-20, 4.5, 2), Vector3(20, F - 0.02, 9), deck)
	box(Vector3(-20, 4.5, 9), Vector3(-14, F - 0.02, 19), deck)
	box(Vector3(6, 4.5, 9), Vector3(20, F - 0.02, 19), deck)
	box(Vector3(-20, 4.5, -3), Vector3(-16, F - 0.02, 2), deck)
	box(Vector3(16, 4.5, -6), Vector3(20, F - 0.02, 2), deck)
	# the pool and its vanishing edge
	box(Vector3(-14, 4.4, 9), Vector3(6, 7.4, 17), azul)
	box(Vector3(-14, 7.3, 8.98), Vector3(6, F - 0.03, 9.02), azul, false)
	box(Vector3(-14.02, 7.3, 9), Vector3(-13.98, F - 0.03, 17), azul, false)
	box(Vector3(5.98, 7.3, 9), Vector3(6.02, F - 0.03, 17), azul, false)
	box(Vector3(-14, 4.4, 17), Vector3(6, 8.84, 17.3), azul)
	box(Vector3(-14, 4.4, 17.3), Vector3(6, 7.9, 19), stone)
	for i in 4:                       # steps into the water
		box(Vector3(3.6, 7.4, 9.0 + i * 0.35), Vector3(6, F - 0.25 - i * 0.36, 9.35 + i * 0.35), azul, false)
	col(Vector3(4.8, 8.0, 9.7), Vector3(2.4, 0.2, 2.3), Basis(Vector3.RIGHT, 0.72))
	w.still(Vector2(20, 8.28), Vector3(-4, 8.86, 13.14), {"tint": Color(0.02, 0.50, 0.55), "murk": 0.10, "choppy": 0.055})
	for x in [-11.0, -4.0, 3.0]:
		w.lamp(Vector3(x, 7.7, 16.4), Color(0.25, 0.85, 1.0), 2.6, 7.5, {"fog": 0.0})
	rail(Vector3(6.2, F - 0.02, 18.9), Vector3(13.9, F - 0.02, 18.9))
	rail(Vector3(17.1, F - 0.02, 18.9), Vector3(19.9, F - 0.02, 18.9))
	rail(Vector3(-19.9, F - 0.02, 18.9), Vector3(-14.1, F - 0.02, 18.9))
	rail(Vector3(-19.9, F - 0.02, 9.5), Vector3(-19.9, F - 0.02, 18.9))
	rail(Vector3(19.9, F - 0.02, 9.5), Vector3(19.9, F - 0.02, 18.9))
	col(Vector3(-4, 8.9, 18.9), Vector3(20, 2.4, 0.2))
	# down to the beach
	var foot := w.height(15.5, 27.2)
	steps(Vector3(15.5, foot, 27.2), Vector3(15.5, F - 0.02, 19.0), 3.0, deck, true)
	for x in [13.9, 17.1]:
		put("torch", Vector3(x, foot, 27.4), 0, {"size": 1.8, "slim": 0.2})
		fire(Vector3(x, foot + 1.84, 27.4), 0.5)
	# sun loungers, daybeds, dining outside
	for i in 4:
		put("lounger", Vector3(-10.8 + i * 3.4, F, 7.3), 0)
	for x in [-9.1, -2.3]:
		put("parasol", Vector3(x, F, 7.0), 0, {"slim": 0.12})
	put("daybed", Vector3(-17.4, F, 13.6), 90, {"size": 2.5})
	put("daybed", Vector3(9.2, F, 16.6), 180, {"size": 2.5})
	put("diningtable", Vector3(12, F, 6.2), 90, {"size": 2.15})
	for i in 3:
		put("diningchair", Vector3(11.3 + i * 0.7, F, 5.45), 0, {"slim": 0.6})
		put("diningchair", Vector3(11.3 + i * 0.7, F, 6.95), 180, {"slim": 0.6})
	put("candles", Vector3(12, F + 0.75, 6.2), 0, {"size": 0.3})
	put("champagne", Vector3(12.7, F + 0.75, 6.2), 0, {"size": 0.38})
	for p in [Vector3(-15, F, 3.2), Vector3(15, F, 3.4), Vector3(-19, F, 8.4), Vector3(19, F, 8.6)]:
		put("plant_palm", p, p.x * 20.0, {"size": 2.1, "slim": 0.4})
	for p in [Vector3(6.9, F, 9.6), Vector3(-14.9, F, 9.6), Vector3(6.9, F, 14.0), Vector3(-14.9, F, 17.6), Vector3(13.4, F, 18.3), Vector3(17.6, F, 18.3)]:
		put("lanternfloor", p, p.x * 31.0, {"size": 0.55})
		w.lamp(p + Vector3(0, 0.45, 0), WARM, 0.9, 4.5, {"fire": true})
	# a lounge corner around the fire bowl
	put("outdoorsofa", Vector3(16.4, F, 11.0), -90, {"size": 1.7})
	put("outdoorsofa", Vector3(12.3, F, 13.2), 0, {"size": 1.7})
	cyl(Vector3(14.0, F, 11.4), 0.62, 0.42, Mats.pbr("Concrete034", 1.5, Color(0.5, 0.5, 0.5)))
	fire(Vector3(14.0, F + 0.42, 11.4), 1.2)
	mark("terrace_rail", Vector3(9.6, F, 18.2), 180, "idle-subtle", Vector3(-0.9, 0, -0.95))
	mark("pool_edge", Vector3(-1.0, F, 8.3), 180, "idle-a", Vector3(1.2, 0, -0.6))
	mark("terrace_fire", Vector3(13.2, F, 10.2), 150, "idle-subtle")
	mark("terrace_yoga", Vector3(-17.0, F, 10.8), 180, "meditate")
	mark("terrace_toast", Vector3(9.8, F, 9.6), 200, "idle-listening")
	for i in 6:
		var a := deg_to_rad(-75.0 + i * 30.0)
		mark("toast%d" % i, Vector3(12.0 + sin(a) * 3.2, F, 9.4 + cos(a) * 2.6), rad_to_deg(a), ["idle-subtle", "idle-a", "idle-listening"][i % 3])
	_poolside()
	for i in 8:                     # strings of bulbs over the terrace
		for k in 9:
			var t := k / 8.0
			var p := Vector3(-16.0 + i * 4.6, C - 0.3, 3.1).lerp(Vector3(-16.0 + i * 4.6 + 1.0, F + 3.0, 8.7), t) - Vector3(0, sin(t * PI) * 0.55, 0)
			bulb(p)
	for x in [-10.0, 0.0, 10.0]:
		w.lamp(Vector3(x, F + 2.8, 6.2), WARM, 1.5, 10.0, {"far": 70.0})
	for x in [-16.0, -6.8, 11.6, 18.0]:
		cyl(Vector3(x, F, 8.72), 0.03, 3.05, dark, false)

var _bulb: StandardMaterial3D
func bulb(p: Vector3) -> void:
	if _bulb == null:
		_bulb = glow(Color(1.0, 0.75, 0.4), 7.0)
	var g := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	s.radial_segments = 8
	s.rings = 4
	s.material = _bulb
	g.mesh = s
	g.position = p
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)

func fire(at: Vector3, size: float, o := {}) -> Node3D:
	var f := Flame.make(size, o)
	f.position = at
	add_child(f)
	return f

func _living() -> void:
	put("rug", Vector3(-1.0, F + 0.005, -5.0), 90, {"size": 4.6, "flat": true})
	put("sofa", Vector3(-1.0, F, -7.0), 0, {"size": 2.9})
	put("sofa", Vector3(-3.9, F, -4.8), 90, {"size": 2.5})
	put("armchair", Vector3(1.9, F, -5.4), -70)
	put("armchair", Vector3(1.9, F, -3.6), -110)
	put("coffeetable", Vector3(-1.0, F, -4.8), 0, {"size": 1.25})
	put("fruitbowl", Vector3(-0.72, F + 0.40, -4.55), 0, {"size": 0.34, "flat": true})
	put("floorlamp", Vector3(-3.9, F, -7.5), 40, {"size": 2.0, "slim": 0.2})
	put("plant_monstera", Vector3(-6.1, F, 1.0), 0, {"size": 1.5, "slim": 0.4})
	put("plant_palm", Vector3(6.0, F, 0.9), 0, {"size": 2.0, "slim": 0.4})
	put("bookshelf", Vector3(-3.4, F, -11.65) + Vector3(-1.9, 0, 0), 0, {"size": 2.0})
	put("statue", Vector3(6.2, F, -6.9), -90, {"size": 1.7, "slim": 0.6})
	art(Vector3(6.86, F + 1.75, -8.8), -90, "abstract_1", 1.5)
	put("recordplayer", Vector3(-6.45, F + 0.62, -5.6), 180, {"size": 0.42, "flat": true})
	box(Vector3(-6.88, F, -6.6), Vector3(-6.1, F + 0.6, -4.6), wood)
	put("vase", Vector3(-6.45, F + 0.6, -6.25), 0, {"size": 0.7, "flat": true})
	w.lamp(Vector3(-1.0, F + 2.9, -5.0), WARM, 2.6, 9.0, {"shadow": true})
	w.lamp(Vector3(-3.4, F + 1.7, -7.0), WARM, 1.2, 5.0)
	w.lamp(Vector3(4.6, F + 2.6, -9.8), WARM, 1.3, 7.0)
	w.lamp(Vector3(3.6, F + 2.8, -1.0), WARM, 1.2, 7.0)
	curtain(Vector3(-6.8, F, 1.75), Vector3(-4.6, C, 1.75))
	curtain(Vector3(2.4, F, 1.75), Vector3(3.6, C, 1.75))
	curtain(Vector3(6.4, F, 1.75), Vector3(7.4, C, 1.75))
	box(Vector3(-6.88, F, -11.84), Vector3(-4.4, C, -11.78), slat, false)
	box(Vector3(-4.8, F, -8.75), Vector3(2.0, F + 0.72, -8.35), wood)
	for x in [-4.4, -3.4, 0.6, 1.6]:
		put(["books", "plant_monstera", "tablelamp", "vase"][int(x + 5.5) % 4], Vector3(x, F + 0.72, -8.55), x * 50.0, {"flat": true, "size": 0.55} if x != 0.6 else {"flat": true, "size": 0.55, "only": ["Object_14", "Object_16", "Object_17"]})
	put("rug", Vector3(4.9, F + 0.005, -5.2), 0, {"size": 3.0, "flat": true})
	put("daybed", Vector3(5.0, F, -5.6), 0, {"size": 2.4})
	mark("sofa", Vector3(-1.5, F, -6.65), 180, "sitting-idle")
	mark("sofa2", Vector3(-3.55, F, -4.4), -90, "sitting-idle")
	mark("living0", Vector3(-1.5, F, -6.65), 180, "sitting-idle")        # everybody, the evening of the storm
	mark("living1", Vector3(-0.4, F, -6.65), 180, "sitting-idle")
	mark("living2", Vector3(-3.55, F, -4.4), -90, "sitting-idle")
	mark("living3", Vector3(1.9, F, -4.6), 100, "idle-foldarms")
	mark("living4", Vector3(1.2, F, -6.2), 150, "idle-subtle")
	mark("living5", Vector3(-3.3, F, -2.6), -40, "idle-a")
	mark("living_you", Vector3(-0.6, F, -3.0), 0, "idle-subtle")
	mark("living_window", Vector3(4.4, F, 0.9), 180, "idle-foldarms", Vector3(-1.0, 0, -0.9))
	use("records", Vector3(-6.45, F + 0.8, -5.6), "Put on a record", func() -> void: Game.records())

## Linen curtains with soft folds.
static var _linen: Material
func curtain(a: Vector3, b: Vector3) -> void:
	if _linen == null:
		var m := Mats.pbr("Fabric045", 0.8, Color(1.0, 0.98, 0.93)).duplicate() as StandardMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = Color(0.55, 0.50, 0.42)
		_linen = m
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var len := b.x - a.x
	var n := int(len * 26.0)
	for i in n + 1:
		var t := float(i) / n
		var f := sin(t * len * 21.0) * 0.055 + sin(t * len * 8.3) * 0.02
		for y in [a.y + 0.03, b.y - 0.05]:
			st.set_normal(Vector3(-cos(t * len * 21.0) * 0.8, 0, 1).normalized())
			st.set_uv(Vector2(t, 0))
			st.add_vertex(Vector3(a.x + len * t, y, a.z + f))
	for i in n:
		for q in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + q)
	st.generate_tangents()
	var g := MeshInstance3D.new()
	g.mesh = st.commit()
	g.material_override = _linen
	add_child(g)

## Warm light that bounces inside a room.
func room(a: Vector3, b: Vector3, day: Color, e := 1.0) -> void:
	var p := ReflectionProbe.new()
	p.position = (a + b) * 0.5
	p.size = (b - a).abs() + Vector3.ONE * 0.6
	p.box_projection = true
	p.interior = true
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.ambient_color = day
	p.ambient_color_energy = e
	p.max_distance = 60.0
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.blend_distance = 0.4
	add_child(p)
	rooms.append([p, e])

var rooms: Array = []
var _probe_h := -1.0
func _process(_dt: float) -> void:
	if w == null or rooms.is_empty():
		return
	var h := snappedf(w.hour, 1.0) + (100.0 if not w.power else 0.0)
	var day := lerpf(1.0, 0.10, w.night) * lerpf(1.0, 0.45, w.storm)
	for r in rooms:
		(r[0] as ReflectionProbe).ambient_color_energy = r[1] * day
		(r[0] as ReflectionProbe).intensity = lerpf(0.02, 1.0, w.night)      # by day the sun's glare in it turns skin and stone to chrome
		if h != _probe_h:
			(r[0] as ReflectionProbe).position.y += 0.001 if int(h) % 2 else -0.001      # look around again
	_probe_h = h

func art(at: Vector3, yaw: float, part: String, size: float) -> void:
	var tex := {"abstract_1": "Object_3", "abstract_2": "Object_4", "abstract_3": "Object_2"}
	var g := Props.make("painting", {"only": [tex[part]], "size": size})
	g.rotation.y = deg_to_rad(yaw)
	g.position = at - Vector3(0, size * 0.5, 0)
	add_child(g)

func _kitchen() -> void:
	put("kitchen", Vector3(13.9, F, -10.3), 0, {"size": 3.9})
	put("fridge", Vector3(11.3, F, -11.4), 0, {"size": 1.95})
	var marble := Mats.pbr("Marble006", 1.6, Color.WHITE, {"rough": 0.4})
	box(Vector3(9.4, F, -7.6), Vector3(13.2, F + 0.86, -6.7), wood)
	box(Vector3(9.25, F + 0.86, -7.75), Vector3(13.35, F + 0.92, -6.4), marble)
	for i in 4:
		put("barstool", Vector3(9.9 + i * 0.95, F, -5.95), 0, {"slim": 0.6})
	put("fruitbowl", Vector3(12.4, F + 0.92, -7.1), 0, {"flat": true})
	put("wineglass", Vector3(10.4, F + 0.92, -6.9), 0, {"flat": true})
	put("wineglass", Vector3(10.7, F + 0.92, -7.1), 0, {"flat": true})
	put("diningtable", Vector3(11.4, F, -1.8), 90, {"size": 2.2})
	for i in 3:
		put("diningchair", Vector3(10.7 + i * 0.7, F, -2.6), 0, {"slim": 0.6})
		put("diningchair", Vector3(10.7 + i * 0.7, F, -1.0), 180, {"slim": 0.6})
	put("vase", Vector3(11.4, F + 0.78, -1.8), 20, {"size": 0.75, "flat": true})
	for x in [10.4, 11.4, 12.4]:
		cyl(Vector3(x, F + 2.0, -7.1), 0.11, 0.24, glow(WARM, 2.6), false, 0.05)
		cyl(Vector3(x, F + 2.24, -7.1), 0.006, 1.15, dark, false)
	w.lamp(Vector3(11.4, F + 1.9, -6.9), WARM, 1.8, 6.5, {"shadow": true})
	w.lamp(Vector3(11.4, F + 2.6, -1.8), WARM, 1.6, 7.0)
	mark("kitchen", Vector3(11.0, F, -8.35), 180, "idle-rail", Vector3(0, 0, 2.95))
	mark("dining", Vector3(8.6, F, -1.6), 90, "idle-a")

func _music() -> void:
	curtain(Vector3(-15.7, F, 1.75), Vector3(-14.2, C, 1.75))
	curtain(Vector3(-8.6, F, 1.75), Vector3(-7.2, C, 1.75))
	box(Vector3(-15.7, F, -4.89), Vector3(-7.2, F + 1.0, -4.85), slat, false)
	put("rug", Vector3(-11.4, F + 0.005, -1.6), 0, {"size": 4.0, "flat": true})
	put("piano", Vector3(-12.8, F, -2.6), 0, {"size": 2.1, "slim": 0.8})
	put("guitar", Vector3(-7.45, F, -4.4), -60, {"flat": true})
	put("armchair", Vector3(-9.2, F, -3.9), -30)
	put("floorlamp", Vector3(-15.0, F, -4.2), 60, {"size": 1.95, "slim": 0.2})
	put("plant_monstera", Vector3(-15.1, F, 1.1), 0, {"size": 1.4, "slim": 0.4})
	art(Vector3(-10.6, F + 1.8, -4.88), 0, "abstract_2", 1.5)
	art(Vector3(-13.2, F + 1.8, -4.88), 0, "abstract_3", 1.5)
	put("books", Vector3(-9.0, F, -0.3), 40, {"flat": true})
	w.lamp(Vector3(-11.6, F + 2.8, -1.8), WARM, 1.9, 8.0)
	mark("piano", Vector3(-12.9, F, -0.9), 0, "sitting-idle", Vector3(1.25, 0, -0.25))
	mark("piano_lean", Vector3(-11.2, F, -2.2), 60, "idle-subtle")
	mark("guitar_room", Vector3(-9.6, F, -1.4), -40, "guitar-playing")

func _library() -> void:
	for i in 4:
		put("bookshelf", Vector3(-14.4 + i * 1.85, F, -5.4), 180, {"size": 2.3})
	box(Vector3(-13.6, F + 0.72, -10.2), Vector3(-11.0, F + 0.79, -9.0), Mats.pbr("Wood066", 1.4, Color(0.45, 0.28, 0.18)))
	for x in [-13.4, -11.2]:
		box(Vector3(x - 0.05, F, -10.1), Vector3(x + 0.05, F + 0.72, -9.1), dark)
	put("laptop", Vector3(-12.3, F + 0.79, -9.7), 180, {"flat": true})
	put("books", Vector3(-11.4, F + 0.79, -9.5), 20, {"size": 0.38, "flat": true})
	put("tablelamp", Vector3(-13.25, F + 0.79, -9.7), 0, {"only": ["Object_14", "Object_16", "Object_17"], "size": 0.55, "flat": true})
	put("armchair", Vector3(-12.3, F, -10.9), 0)
	put("armchair", Vector3(-9.4, F, -10.6), -40)
	put("rug", Vector3(-11.6, F + 0.005, -8.6), 90, {"size": 4.0, "flat": true})
	w.lamp(Vector3(-13.2, F + 1.4, -9.4), WARM, 1.4, 5.0)
	w.lamp(Vector3(-11.2, F + 2.8, -8.0), WARM, 1.6, 7.5, {"shadow": true})
	mark("desk", Vector3(-12.3, F, -10.5), 180, "sitting-idle", Vector3(0.2, 0, 2.2))
	mark("library", Vector3(-10.6, F, -7.0), 0, "idle-foldarms")

func _upstairs() -> void:
	# your bedroom
	put("bed", Vector3(8.4, U + 0.02, -7.1), 180, {"size": 2.3})
	for x in [6.6, 10.2]:
		put("nightstand", Vector3(x, U + 0.02, -7.9), 0)
	put("tablelamp", Vector3(6.6, U + 0.67, -7.9), 0, {"only": ["Object_19", "Object_21", "Object_22"], "size": 0.5, "flat": true})
	put("tablelamp", Vector3(10.2, U + 0.67, -7.9), 0, {"only": ["Object_19", "Object_21", "Object_22"], "size": 0.5, "flat": true})
	put("rug", Vector3(8.4, U + 0.025, -4.2), 90, {"size": 3.6, "flat": true})
	var glass := put("mirror", Vector3(3.2, U + 0.1, -5.6), 270, {"flat": true})
	for mi: MeshInstance3D in glass.find_children("*Metal*", "MeshInstance3D", true, false):      # polished silver: a real mirror would show that you have no face
		var silver := StandardMaterial3D.new()
		silver.albedo_color = Color(0.66, 0.70, 0.75)
		silver.roughness = 0.16
		silver.metallic_specular = 0.9
		mi.material_override = silver
	put("armchair", Vector3(4.6, U + 0.02, -2.4), 130)
	put("plant_monstera", Vector3(12.9, U + 0.02, -2.1), 0, {"slim": 0.4, "size": 1.3})
	art(Vector3(8.4, U + 1.9, -8.23), 0, "abstract_2", 1.3)
	put("letter", Vector3(12.9, U + 0.02, -6.4), -90, {"size": 0.7})
	w.lamp(Vector3(6.6, U + 1.2, -7.6), WARM, 1.0, 5.0)
	w.lamp(Vector3(10.2, U + 1.2, -7.6), WARM, 1.0, 5.0)
	w.lamp(Vector3(8.4, U + 2.7, -4.6), WARM, 1.1, 8.0, {"shadow": true})
	box(Vector3(5.4, U, -8.29), Vector3(11.15, T, -8.24), slat, false)
	curtain(Vector3(3.3, U, -1.25), Vector3(5.7, T, -1.25))
	curtain(Vector3(8.2, U, -1.25), Vector3(10.0, T, -1.25))
	curtain(Vector3(12.6, U, -1.25), Vector3(13.8, T, -1.25))
	put("outdoorsofa", Vector3(8.4, U + 0.02, -4.7), 90, {"size": 1.5})
	put("bookshelf", Vector3(3.35, U + 0.02, -3.9), 90, {"size": 1.4})
	put("recordplayer", Vector3(6.6, U + 0.02, -1.9), 200, {"flat": true})
	put("lanternfloor", Vector3(12.0, U + 0.02, -1.7), 0, {"size": 0.5, "flat": true})
	# bathroom
	put("bathtub", Vector3(12.0, U + 0.03, -11.1), 0, {"size": 1.9})
	put("rubberduck", Vector3(12.6, U + 0.62, -11.1), 20, {"flat": true})
	put("sink", Vector3(10.05 + 0.4, U + 0.03, -10.0), 90, {"size": 1.9})
	put("towel", Vector3(13.5, U + 0.03, -9.4), 90, {"size": 0.7, "flat": true})
	w.lamp(Vector3(11.8, U + 2.6, -10.2), WARM, 1.5, 6.0)
	# the studio: Naomi's
	put("easel", Vector3(-6.2, U + 0.02, -6.6), 40, {"only": ["Easel2"], "size": 1.9, "slim": 0.5})
	put("easel", Vector3(0.9, U + 0.02, -7.3), -30, {"only": ["Easel_"], "size": 1.9, "slim": 0.5})
	put("diningtable", Vector3(-2.4, U + 0.02, -4.4), 90, {"size": 2.0})
	put("laptop", Vector3(-2.0, U + 0.80, -4.4), 0, {"flat": true})
	put("camera", Vector3(-2.9, U + 0.80, -4.3), 150, {"flat": true})
	put("books", Vector3(-1.4, U + 0.80, -4.6), 0, {"flat": true, "size": 0.35})
	put("sofa", Vector3(2.3, U + 0.02, -3.8), -90, {"size": 2.1})
	put("plant_palm", Vector3(-7.1, U + 0.02, -1.9), 0, {"slim": 0.4})
	art(Vector3(2.88, U + 1.8, -6.4), -90, "abstract_3", 1.2)
	w.lamp(Vector3(-2.4, U + 2.7, -4.6), WARM, 1.6, 8.0, {"shadow": true})
	w.lamp(Vector3(-2.4, U + 2.7, -10.4), WARM, 0.9, 7.0)
	w.lamp(Vector3(7.6, U + 2.7, -10.4), WARM, 0.8, 6.0)
	# the roof deck
	put("telescope", Vector3(-14.8, U + 0.05, 0.8), 160, {"slim": 0.4})
	put("daybed", Vector3(-13.6, U + 0.05, -8.6), 0, {"size": 2.5})
	put("outdoorsofa", Vector3(-10.0, U + 0.05, -4.6), 180, {"size": 1.6})
	put("plant_palm", Vector3(-9.0, U + 0.05, -8.6), 0, {"size": 1.9, "slim": 0.4})
	put("plant_monstera", Vector3(-15.8, U + 0.05, -5.0), 0, {"size": 1.4, "slim": 0.4})
	for p in [Vector3(-11.6, U + 0.05, -2.0), Vector3(-15.9, U + 0.05, -6.2), Vector3(-9.0, U + 0.05, 2.2)]:
		put("lanternfloor", p, p.x * 40, {"size": 0.5})
		w.lamp(p + Vector3(0, 0.45, 0), WARM, 0.8, 4.5, {"fire": true})
	mark("studio", Vector3(-3.4, U + 0.02, -5.4), 0, "idle-foldarms")
	mark("roof", Vector3(-13.4, U + 0.05, 1.4), 180, "idle-subtle", Vector3(1.2, 0, -0.5))
	mark("roof_side", Vector3(-12.2, U + 0.05, 0.6), 180, "idle-subtle", Vector3(1.1, 0, -0.7))
	mark("balcony", Vector3(9.4, U + 0.05, 2.2), 180, "idle-subtle", Vector3(-1.2, 0, -0.45))
	mark("bedroom", Vector3(6.0, U + 0.02, -3.2), 60, "idle-subtle")
	use("bed", Vector3(8.4, U + 0.7, -5.6), "Sleep until morning", func() -> void: Game.ask_sleep(), 2.6)
	use("telescope", Vector3(-14.8, U + 1.4, 0.8), "Look through the telescope", func() -> void: Game.stars(), 2.2, func() -> bool: return World.me.night > 0.6 and World.me.storm < 0.3)
	use("mirror", Vector3(3.2, U + 1.1, -5.6), "Check yourself out", func() -> void: Game.mirror())
	use("invite", Vector3(12.9, U + 0.6, -6.4), "Read the invitation", func() -> void: Game.invitation())

func _ways() -> void:
	node("in", Vector3(-1.0, F, 1.4), "living out")
	node("out", Vector3(-1.0, F, 4.0), "t_w t_e t_mid")
	node("living", Vector3(0.4, F, -2.0), "liv_a music_d")
	node("liv_a", Vector3(3.0, F, -2.6), "liv_b k_door")
	node("liv_b", Vector3(3.0, F, -7.6), "liv_c")
	node("liv_c", Vector3(2.8, F, -9.6), "stair0")
	node("k_door", Vector3(5.6, F, -2.6), "living in")
	node("kitchen", Vector3(8.6, F, -4.4), "k_door")
	node("k_out", Vector3(8.6, F, 0.2), "kitchen")
	node("stair0", Vector3(-0.6, F, -10.2), "stair_f entry")
	node("stair_f", Vector3(0.2, F, -11.05), "stair_t")
	node("stair_t", Vector3(7.1, U, -11.05), "hall")
	node("entry", Vector3(-2.8, F, -10.9), "porch")
	node("porch", Vector3(-2.8, F, -14.8), "back")
	node("music_d", Vector3(-5.0, F, -2.1), "music")
	node("music", Vector3(-8.6, F, -2.1), "")
	node("lib_d", Vector3(-5.8, F, -9.0), "stair0 library")
	node("library", Vector3(-8.6, F, -8.7), "")
	node("hall", Vector3(8.3, U, -9.4), "hall_b")
	node("hall_b", Vector3(4.25, U, -9.4), "bed hall_w")
	node("bed", Vector3(4.25, U, -7.6), "bed_s")
	node("bed_s", Vector3(5.2, U, -5.2), "bed_v")
	node("bed_v", Vector3(6.0, U, -3.4), "balc_e")
	node("bed_e", Vector3(11.7, U, -3.4), "bed_v")
	node("balc_e", Vector3(6.9, U, 0.8), "balc_w")
	node("hall_w", Vector3(-2.4, U, -9.4), "studio roof_d")
	node("studio", Vector3(-2.4, U, -7.2), "studio_w")
	node("studio_w", Vector3(-4.6, U, -4.4), "studio_s")
	node("studio_s", Vector3(-3.0, U, -1.8), "balc_w")
	node("balc_w", Vector3(-3.0, U, 0.8), "roof")
	node("roof_d", Vector3(-9.2, U, -10.5), "roof_n")
	node("roof_n", Vector3(-11.6, U, -10.6), "roof_m")
	node("roof_m", Vector3(-11.4, U, -5.8), "roof")
	node("roof", Vector3(-12.4, U, 0.2), "")
	node("t_mid", Vector3(-1.0, F, 5.8), "")
	node("t_w", Vector3(-15.4, F, 5.8), "terrace_w")
	node("t_e", Vector3(8.6, F, 4.0), "t_e2 terrace_se")
	node("t_e2", Vector3(17.6, F, 4.0), "terrace_e")
	node("terrace_se", Vector3(8.8, F, 9.0), "t_low")
	node("t_low", Vector3(10.6, F, 15.4), "t_st")
	node("t_st", Vector3(15.5, F, 17.8), "stairs")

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
var trim: Material
var w: World

func build() -> void:
	name = "Villa"
	w = World.me
	plaster = Mats.wild("Plaster001", 2.4, Color(0.97, 0.955, 0.93), {"spec": 0.12, "vary": 0.05})
	stone = Mats.wild("Bricks075A", 1.7, Color(0.95, 0.90, 0.82))
	wood = Mats.wild("Wood066", 1.6, Color(0.98, 0.80, 0.62), {"still": 1, "sat": 0.30, "light": 2.3, "vary": 0.10})          # walnut; by itself the picture is red as wine
	slat = Mats.pbr("Planks012", 1.8, Color(0.98, 0.80, 0.60), {"spec": 0.15})
	trav = Mats.wild("Travertine009", 2.4, Color(1.0, 0.97, 0.92), {"rough": 0.75, "vary": 0.07})
	oak = Mats.pbr("WoodFloor051", 2.0, Color(0.96, 0.86, 0.74), {"rough": 0.8})
	dark = Mats.flat(Color(0.045, 0.045, 0.05), 0.4, 0.6)
	trim = Mats.flat(Color(0.90, 0.885, 0.85), 0.45)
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
	await get_tree().process_frame
	_lived_in()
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
	wall(Vector3(-16, F, -12), Vector3(16, C, -12), 0.3, plaster, [[-4.2, -1.4, F, F + 2.8], [8.2, 10.7, F + 1.1, F + 2.4], [-14.4, -9.0, F + 1.9, F + 2.9]], trim, [1])
	wall(Vector3(-16, F, -12), Vector3(-16, C, 2), 0.4, stone, [[-3.4, 0.2, F + 0.5, F + 2.9]], trim, [1])
	wall(Vector3(16, F, -12), Vector3(16, C, 2), 0.3, plaster, [[-4.4, -1.8, F, F + 2.8]], trim, [-1])
	glazing(Vector3(8.2, F + 1.1, -12), Vector3(10.7, F + 2.4, -12), 1.25)
	glazing(Vector3(-14.4, F + 1.9, -12), Vector3(-9.0, F + 2.9, -12), 1.8)
	glazing(Vector3(-16, F + 0.5, -3.4), Vector3(-16, F + 2.9, 0.2), 1.8)
	glazing(Vector3(-15.85, F, 2), Vector3(15.85, C, 2), 1.98, [[-4.0, 2.0], [9.9, 13.9], [-13.8, -11.9]])
	# inside
	wall(Vector3(-7, F, -11.9), Vector3(-7, C, 1.9), 0.2, plaster, [[-3.4, -0.9, F, F + 2.7], [-9.9, -7.4, F, F + 2.7]], trim)
	wall(Vector3(-15.8, F, -5), Vector3(-7.1, C, -5), 0.2, plaster, [], trim)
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
	put("plant_monstera", Vector3(1.0, F, -14.9), 40)
	lantern_at(Vector3(-4.5, F, -13.0))
	lantern_at(Vector3(-1.1, F, -13.0), 40)
	put("doormat", Vector3(-2.8, F, -12.75), 90, {"flat": true, "size": 1.1})
	put("flipflops", Vector3(-1.75, F, -12.55), 170, {"flat": true})
	put("slippers", Vector3(-3.85, F, -11.4), -20, {"flat": true})
	put("bench", Vector3(0.4, F, -12.75), 180, {"size": 1.5})
	put("beachbag", Vector3(0.85, F, -13.38), 220, {"flat": true, "size": 0.55})
	box(Vector3(-2.95, F + 2.94, -14.35), Vector3(-2.65, F + 3.0, -14.05), glow(WARM, 4.0), false)
	w.halo(Vector3(-2.8, F + 2.9, -14.2), 1.3, WARM, 0.22)
	text3("Villa Amora", Vector3(0.45, F + 2.0, -12.24), 180, 0.42, Color(1.0, 0.86, 0.6))
	w.lamp(Vector3(-2.8, F + 2.7, -14.2), WARM, 2.2, 8.0)
	# upper storey
	wall(Vector3(-8, U, -12), Vector3(14, T, -12), 0.3, plaster, [[10.0, 13.4, U + 1.3, U + 2.4], [-6.0, -3.0, U + 1.0, U + 2.3], [0.8, 6.2, U + 1.0, U + 2.5]], trim, [1])
	glazing(Vector3(10.0, U + 1.3, -12), Vector3(13.4, U + 2.4, -12), 1.7)
	glazing(Vector3(-6.0, U + 1.0, -12), Vector3(-3.0, U + 2.3, -12), 1.5)
	glazing(Vector3(0.8, U + 1.0, -12), Vector3(6.2, U + 2.5, -12), 1.8)
	wall(Vector3(-8, U, -12), Vector3(-8, T, -1), 0.3, stone, [[-11.6, -9.4, U, U + 2.5]], trim, [1])
	wall(Vector3(14, U, -12), Vector3(14, T, -1), 0.3, plaster, [[-6.8, -3.2, U + 0.4, U + 2.5]], trim, [-1])
	glazing(Vector3(14, U + 0.4, -6.8), Vector3(14, U + 2.5, -3.2), 1.8)
	glazing(Vector3(-7.85, U, -1), Vector3(13.85, T, -1), 1.97, [[-4.0, -1.9], [5.9, 8.0]])
	wall(Vector3(-7.85, U, -8.4), Vector3(13.85, T, -8.4), 0.18, plaster, [[-3.2, -1.7, U, U + 2.4], [3.5, 5.0, U, U + 2.4], [11.2, 12.5, U, U + 2.4]], trim)
	wall(Vector3(3, U, -8.3), Vector3(3, T, -1.1), 0.18, plaster, [], trim)
	wall(Vector3(9.8, U, -11.9), Vector3(9.8, T, -8.5), 0.18, plaster, [], trim)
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
	steps(Vector3(0.5, F, -11.05), Vector3(6.6, U, -11.05), 1.6, wood)
	for i in 20:                      # each tread hangs from the ceiling on a thin rod
		var at := Vector3(0.5 + 6.1 * (i + 0.5) / 21.0, F + (U - F) * (i + 1) / 21.0, -10.28)
		cyl(at, 0.009, C - at.y, dark, false)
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
		mark("pool_sun%d" % i, Vector3(x, F + (0.44 if i == 2 else 0.43), 7.74 if i == 2 else 7.17), 180, ["sun-recline", "sun-recline", "sun-front", "sun-recline"][i], Vector3(1.25, 0, 0.45), sw.merged({"seat": 0.88}))
	mark("pool_towel", Vector3(1.6, F + 0.02, 8.3), 180, "lean-hands", Vector3(-1.1, 0, 0.2), sw.merged({"seat": 0.95}))
	mark("pool_rim", Vector3(-1.6, F + 0.012, 8.86), 180, "sit-rim", Vector3(-0.95, 0, 0.10), sw.merged({"seat": 0.85}))
	mark("pool_rim2", Vector3(-0.5, F + 0.012, 8.86), 180, "sit-rim", Vector3(-0.95, 0, 0.10), sw.merged({"seat": 0.85}))
	mark("pool_arms", Vector3(-2.3, F, 9.03), 0, "edge-arms", Vector3(0.15, 0, -1.05), sw.merged({"seat": 1.12}))
	mark("pool_float", Vector3(-5.0, W - 0.03, 12.6), 160, "float-back", Vector3(1.13, -1.36, -0.49), sw)
	mark("pool_deep", Vector3(-3.0, W - 1.36, 12.4), 0, "swim-idle", Vector3(0.1, -0.08, -1.25), sw.merged({"far": 2.0}))
	mark("pool_steps", Vector3(4.7, 8.03, 9.88), 90, "water-stand", Vector3(-1.3, -0.35, 0.25), sw)
	mark("pool_lap", Vector3(-2.0, W - 1.36, 10.4), 90, "swim-idle", Vector3(0.0, 0.3, -1.6), sw.merged({"far": 2.4, "laps": [Vector3(-12.4, W, 10.5), Vector3(2.4, W, 10.5)]}))
	mark("pool_stand", Vector3(3.3, F, 7.9), 150, "hip-stand", Vector3(-0.7, 0, 1.2), sw)
	mark("pool_stand2", Vector3(-6.2, F, 8.3), 180, "sunscreen", Vector3(0.9, 0, -0.9), sw)
	# the party: a place for each of them, and yours on the edge
	mark("party0", Vector3(-0.8, F + 0.012, 8.86), 180, "sit-rim", Vector3.INF, sw)
	mark("party1", Vector3(-13.4 + 11.6, F + 0.012, 8.86), 180, "sit-rim", Vector3.INF, sw)
	mark("party2", Vector3(-0.6, F + 0.43, 7.17), 180, "sun-recline", Vector3.INF, sw)
	mark("party3", Vector3(-3.3, F, 8.75), 120, "hip-stand", Vector3.INF, sw)
	mark("party4", Vector3(-4.0, F + 0.43, 7.17), 180, "sun-recline", Vector3.INF, sw)
	mark("party5", Vector3(-1.4, W - 1.36, 10.9), -35, "swim-idle", Vector3.INF, sw)
	mark("party_you", Vector3(1.9, F, 8.4), 82, "idle-subtle")

func _terrace() -> void:
	var deck := Mats.wild("Travertine009", 1.8, Color(0.96, 0.92, 0.85), {"rough": 0.95, "vary": 0.10})
	var azul := Mats.pbr("Tiles101", 1.2, Color(0.75, 1.0, 1.0), {"rough": 0.6})
	box(Vector3(-20, 4.5, 2), Vector3(20, F, 9), deck)
	box(Vector3(-20, 4.5, 9), Vector3(-14, F, 19), deck)
	box(Vector3(6, 4.5, 9), Vector3(20, F, 19), deck)
	box(Vector3(-20, 4.5, -3), Vector3(-16, F, 2), deck)
	box(Vector3(16, 4.5, -6), Vector3(20, F, 2), deck)
	# the pool and its vanishing edge
	box(Vector3(-14, 4.4, 9), Vector3(6, 7.4, 17), azul)
	box(Vector3(-14, 7.3, 8.98), Vector3(6, F - 0.03, 9.02), azul, false)
	box(Vector3(-14.02, 7.3, 9), Vector3(-13.98, F - 0.03, 17), azul, false)
	box(Vector3(5.98, 7.3, 9), Vector3(6.02, F - 0.03, 17), azul, false)
	box(Vector3(-14, 4.4, 17), Vector3(6, 8.84, 17.3), azul)
	box(Vector3(-14, 4.4, 17.3), Vector3(6, 7.9, 19), stone)
	var cope := Mats.pbr("Travertine009", 1.2, Color(0.88, 0.80, 0.68), {"rough": 0.95})      # a border of darker stone, a finger's width over the water
	box(Vector3(-14.32, F - 0.045, 8.70), Vector3(6.32, F + 0.012, 9.05), cope, false)
	box(Vector3(-14.32, F - 0.045, 9.05), Vector3(-13.95, F + 0.012, 17.02), cope, false)
	box(Vector3(5.95, F - 0.045, 9.05), Vector3(6.32, F + 0.012, 17.02), cope, false)
	for i in 4:                       # steps into the water
		box(Vector3(3.6, 7.4, 9.0 + i * 0.35), Vector3(6, F - 0.25 - i * 0.36, 9.35 + i * 0.35), azul, false)
	col(Vector3(4.8, 8.0, 9.7), Vector3(2.4, 0.2, 2.3), Basis(Vector3.RIGHT, 0.72))
	col(Vector3(4.7, 7.98, 9.875), Vector3(1.0, 0.1, 0.34))         # the step she stands on is flat
	w.still(Vector2(20, 8.28), Vector3(-4, 8.86, 13.14), {"tint": Color(0.02, 0.50, 0.55), "murk": 0.10, "choppy": 0.055})
	for x in [-11.0, -4.0, 3.0]:
		w.lamp(Vector3(x, 7.7, 16.4), Color(0.25, 0.85, 1.0), 2.6, 7.5, {"fog": 0.0})
	rail(Vector3(6.2, F, 18.9), Vector3(13.9, F, 18.9))
	rail(Vector3(17.1, F, 18.9), Vector3(19.9, F, 18.9))
	rail(Vector3(-19.9, F, 18.9), Vector3(-14.1, F, 18.9))
	rail(Vector3(-19.9, F, 9.5), Vector3(-19.9, F, 18.9))
	rail(Vector3(19.9, F, 9.5), Vector3(19.9, F, 18.9))
	col(Vector3(-4, 8.9, 18.9), Vector3(20, 2.4, 0.2))
	# down to the beach
	var foot := w.height(15.5, 27.2)
	steps(Vector3(15.5, foot, 27.2), Vector3(15.5, F, 19.0), 3.0, deck, true)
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
	put("diningtable", Vector3(12, F, 6.2), 90, {"size": 2.15, "tall": 0.76})
	for i in 3:
		put("diningchair", Vector3(11.3 + i * 0.7, F, 5.45), 0, {"slim": 0.6})
		put("diningchair", Vector3(11.3 + i * 0.7, F, 6.95), 180, {"slim": 0.6})
	put("candles", Vector3(12, F + 0.76, 6.2), 0, {"size": 0.3})
	put("champagne", Vector3(12.7, F + 0.76, 6.2), 0, {"size": 0.38})
	for p in [Vector3(-15, F, 3.2), Vector3(15, F, 3.4), Vector3(-19, F, 8.4), Vector3(19, F, 8.6)]:
		put("plant_palm", p, p.x * 20.0, {"size": 2.1, "slim": 0.4})
	put("wineglass", Vector3(11.4, F + 0.76, 6.05), 0, {"flat": true})
	put("wineglass", Vector3(12.35, F + 0.76, 6.42), 0, {"flat": true})
	put("fruitbowl", Vector3(11.35, F + 0.76, 6.35), 30, {"flat": true, "size": 0.36})
	put("sidetable", Vector3(-9.1, F, 7.75), 0, {"flat": true, "size": 0.42})
	put("cocktails", Vector3(-9.15, F + 0.42, 7.72), 0, {"only": ["Highball"], "size": 0.16, "flat": true})
	put("openbook", Vector3(-9.0, F + 0.42, 7.85), 60, {"flat": true, "size": 0.26, "only": ["Book_Opened"]})
	put("sidetable", Vector3(-2.3, F, 7.75), 0, {"flat": true, "size": 0.42})
	put("coffee", Vector3(-2.38, F + 0.42, 7.74), 140, {"flat": true})
	put("sunglasses", Vector3(-2.2, F + 0.42, 7.84), 200, {"flat": true})
	put("flipflops", Vector3(-6.7, F, 6.55), 200, {"flat": true})
	put("flipflops", Vector3(0.35, F, 8.0), 95, {"flat": true})
	put("beachbag", Vector3(-3.4, F, 6.15), 12, {"flat": true, "size": 0.56})
	put("pillowbasket", Vector3(-18.9, F, 11.9), 0, {"flat": true, "size": 0.62})
	put("cactuspot", Vector3(7.25, F, 16.9), 0, {"flat": true, "size": 0.5})
	put("succulent", Vector3(7.5, F, 17.4), 40, {"flat": true, "size": 0.42})
	put("birdofparadise", Vector3(-15.2, F, 18.2), 20, {"slim": 0.5, "size": 1.5})
	put("birdofparadise", Vector3(18.9, F, 16.6), 100, {"slim": 0.5, "size": 1.5})
	put("sidetable", Vector3(13.35, F, 12.35), 0, {"flat": true, "size": 0.40})
	put("coffee", Vector3(13.35, F + 0.40, 12.35), 30, {"flat": true})
	put("pouf", Vector3(15.1, F, 12.9), 25, {"size": 0.5})
	for p in [Vector3(6.9, F, 9.6), Vector3(-14.9, F, 9.6), Vector3(6.9, F, 14.0), Vector3(-14.9, F, 17.6), Vector3(13.4, F, 18.3), Vector3(17.6, F, 18.3)]:
		lantern_at(p, p.x * 31.0, 0.55, 0.9)
	# a lounge corner around the fire bowl
	put("outdoorsofa", Vector3(16.4, F, 11.0), -90, {"size": 1.7})
	put("outdoorsofa", Vector3(12.3, F, 13.2), 0, {"size": 1.7})
	var bowl := Mats.pbr("Concrete034", 1.5, Color(0.5, 0.5, 0.5))       # a wide bowl on a foot, stones in it
	cyl(Vector3(14.0, F, 11.4), 0.34, 0.14, bowl)
	cyl(Vector3(14.0, F + 0.14, 11.4), 0.40, 0.26, bowl, true, 0.66)
	cyl(Vector3(14.0, F + 0.40, 11.4), 0.66, 0.05, bowl, false, 0.67)
	cyl(Vector3(14.0, F + 0.45, 11.4), 0.55, 0.004, Mats.flat(Color(0.02, 0.018, 0.016), 1.0), false)
	var coals := Mats.lamp(Color(1.0, 0.25, 0.05), 1.6).duplicate() as StandardMaterial3D
	w.glows.append([coals, 1.6, true])
	for i in 26:
		var a := i * 2.4
		var d := 0.09 * sqrt(float(i))
		var r3 := put("rock3", Vector3(14.0 + cos(a) * d, F + 0.42, 11.4 + sin(a) * d), i * 77.0, {"flat": true, "size": 0.10 + 0.05 * (i % 3)})
		if i % 4 == 1:
			paint(r3, coals)
	fire(Vector3(14.0, F + 0.45, 11.4), 1.2)
	mark("terrace_rail", Vector3(9.6, F, 18.2), 180, "idle-subtle", Vector3(-0.9, 0, -0.95))
	mark("pool_edge", Vector3(-1.0, F, 8.3), 180, "idle-a", Vector3(1.2, 0, -0.6))
	mark("terrace_fire", Vector3(13.2, F, 10.2), 150, "idle-subtle")
	mark("terrace_yoga", Vector3(-17.0, F, 10.8), 180, "meditate")
	mark("terrace_toast", Vector3(9.8, F, 9.6), 200, "idle-listening")
	for i in 6:
		var a := deg_to_rad(-75.0 + i * 30.0)
		mark("toast%d" % i, Vector3(10.8 + sin(a) * 3.1, F, 9.3 + cos(a) * 2.6), rad_to_deg(a), ["idle-subtle", "idle-a", "idle-listening"][i % 3])
	_poolside()
	var posts := [-16.0, -6.8, 2.95, 11.6, 18.0]
	for x: float in posts:
		cyl(Vector3(x, F, 8.62), 0.032, 3.06, dark, false)
		cyl(Vector3(x, F, 8.62), 0.09, 0.02, dark, false)
		cyl(Vector3(x, F + 3.06, 8.62), 0.045, 0.03, dark, false, 0.02)
	var cable := func(x: float) -> Vector3:                 # it hangs a little between the posts
		for i in posts.size() - 1:
			if x <= posts[i + 1]:
				var t := inverse_lerp(posts[i], posts[i + 1], x)
				return Vector3(x, F + 3.02 - 4.0 * t * (1.0 - t) * 0.10, 8.62)
		return Vector3(x, F + 3.02, 8.62)
	for i in posts.size() - 1:
		rope(sagging(Vector3(posts[i], F + 3.02, 8.62), Vector3(posts[i + 1], F + 3.02, 8.62), 0.10), 0.006, dark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 8:                     # strings of bulbs over the terrace, from the edge of the balcony to the cable
		var x := -15.8 + i * 4.6
		cyl(Vector3(x, C + 0.10, 3.205), 0.012, 0.05, dark, false)
		string_lights(Vector3(x, C + 0.11, 3.215), cable.call(x + 1.0), 0.5)
	for x in [-10.0, 0.0, 10.0]:
		w.lamp(Vector3(x, F + 2.8, 6.2), WARM, 1.5, 10.0, {"far": 70.0})

func fire(at: Vector3, size: float, o := {}) -> Node3D:
	var f := Flame.make(size, o)
	f.position = at
	add_child(f)
	w.halo(at + Vector3(0, 0.38 * size, 0), 0.8 + size * 1.7, Color(1.0, 0.50, 0.18), 0.22, true)
	return f

func _living() -> void:
	put("rug", Vector3(-1.0, F + 0.005, -5.0), 90, {"size": 4.6, "flat": true})
	put("sofa", Vector3(-1.0, F, -7.0), 0, {"size": 2.9})
	put("sofa", Vector3(-3.9, F, -4.8), 90, {"size": 2.5})
	put("armchair", Vector3(1.9, F, -5.4), -70)
	put("armchair", Vector3(1.9, F, -3.6), -110)
	put("coffeetable", Vector3(-1.0, F, -4.8), 0, {"size": 1.25})
	put("fruitbowl", Vector3(-0.72, F + 0.366, -4.62), 0, {"size": 0.34, "flat": true})
	put("floorlamp", Vector3(-3.9, F, -7.5), 40, {"size": 2.0, "slim": 0.2})
	put("plant_monstera", Vector3(-6.1, F, 1.0), 0, {"size": 1.5, "slim": 0.4})
	put("plant_palm", Vector3(6.0, F, 0.9), 0, {"size": 2.0, "slim": 0.4})
	put("bookshelf", Vector3(-3.4, F, -11.65) + Vector3(-1.9, 0, 0), 0, {"size": 2.0})
	put("statue", Vector3(6.2, F, -6.9), -90, {"size": 1.7, "slim": 0.6})
	art(Vector3(6.86, F + 1.75, -8.8), -90, "abstract_1", 1.5)
	put("recordplayer", Vector3(-6.45, F + 0.60, -5.6), 180, {"size": 0.42, "flat": true})
	cabinet(Vector3(-6.88, F, -6.6), Vector3(-6.1, F + 0.6, -4.6), wood, "x", 4)
	put("vase", Vector3(-6.45, F + 0.6, -6.25), 0, {"size": 0.7, "flat": true})
	w.lamp(Vector3(-1.0, F + 2.9, -5.0), WARM, 2.6, 9.0, {"shadow": true})
	w.lamp(Vector3(-3.4, F + 1.7, -7.0), WARM, 1.2, 5.0)
	w.lamp(Vector3(4.6, F + 2.6, -9.8), WARM, 1.3, 7.0)
	w.lamp(Vector3(3.6, F + 2.8, -1.0), WARM, 1.2, 7.0)
	curtain(Vector3(-6.8, F, 1.75), Vector3(-4.6, C, 1.75))
	curtain(Vector3(2.4, F, 1.75), Vector3(3.6, C, 1.75))
	curtain(Vector3(6.4, F, 1.75), Vector3(7.4, C, 1.75))
	box(Vector3(-6.88, F, -11.84), Vector3(-4.4, C, -11.78), slat, false)
	cabinet(Vector3(-4.8, F, -8.75), Vector3(2.0, F + 0.72, -8.35), wood, "-z", 8)
	for x in [-4.4, -3.4, 0.6, 1.6]:
		put(["books", "plant_monstera", "tablelamp", "vase"][int(x + 5.5) % 4], Vector3(x, F + 0.72, -8.55), x * 50.0, {"flat": true, "size": 0.55} if x != 0.6 else {"flat": true, "size": 0.55, "only": ["Object_14", "Object_16", "Object_17"]})
	put("rug", Vector3(4.9, F + 0.005, -5.2), 0, {"size": 3.0, "flat": true})
	put("armchair", Vector3(5.7, F + 0.02, -5.9), -40)            # a corner to read in
	put("pouf", Vector3(4.85, F + 0.02, -5.05), -40, {"size": 0.46})
	put("sidetable", Vector3(6.35, F, -5.0), 0, {"slim": 0.7, "size": 0.48})
	put("coffee", Vector3(6.28, F + 0.48, -4.93), 60, {"flat": true})
	put("openbook", Vector3(6.44, F + 0.48, -5.1), -70, {"flat": true, "size": 0.27, "only": ["Book_Opened"]})
	put("pillowbasket", Vector3(6.35, F, -4.1), 30, {"slim": 0.7, "size": 0.62})
	put("floorlamp", Vector3(6.45, F, -5.95), 200, {"size": 1.95, "slim": 0.2})
	put("coffee", Vector3(-1.25, F + 0.366, -4.55), 200, {"flat": true})
	put("coffee", Vector3(-0.62, F + 0.366, -5.08), 20, {"flat": true})
	put("openbook", Vector3(-1.35, F + 0.366, -4.95), 15, {"flat": true, "size": 0.26, "only": ["Book_Opened"]})
	put("succulent", Vector3(-6.45, F + 0.60, -4.9), 0, {"flat": true, "size": 0.26})
	put("slippers", Vector3(-2.65, F + 0.022, -5.9), 100, {"flat": true})
	cushion(Vector3(-2.08, F + 0.45, -6.98), 14, 0, Color(0.80, 0.52, 0.36))
	cushion(Vector3(0.12, F + 0.45, -6.98), -12, 1, Color(0.62, 0.70, 0.66))
	cushion(Vector3(-0.02, F + 0.45, -6.80), -20, 2, Color(1.0, 0.97, 0.90))
	cushion(Vector3(-3.88, F + 0.40, -5.62), 78, 1, Color(0.78, 0.60, 0.30))
	for q: Array in [[Vector3(6.45, F + 1.55, -5.6), 1.2], [Vector3(-3.7, F + 1.6, -7.2), 1.2]]:
		w.halo(q[0], q[1], WARM, 0.10)
	mark("sofa", Vector3(-1.5, F, -6.55), 180, "sitting-idle", Vector3.INF, {"down": 0.11})
	mark("sofa2", Vector3(-3.50, F, -5.18), -90, "sitting-idle", Vector3.INF, {"down": 0.155})
	mark("living0", Vector3(-1.5, F, -6.55), 180, "sitting-idle", Vector3.INF, {"down": 0.11})        # everybody, the evening of the storm
	mark("living1", Vector3(-0.55, F, -6.55), 180, "sitting-idle", Vector3.INF, {"down": 0.11})
	mark("living2", Vector3(-3.50, F, -5.18), -90, "sitting-idle", Vector3.INF, {"down": 0.155})
	mark("living3", Vector3(1.9, F, -4.6), 100, "idle-foldarms")
	mark("living4", Vector3(1.2, F, -6.2), 150, "idle-subtle")
	mark("living5", Vector3(-3.3, F, -2.6), -40, "idle-a")
	mark("living_you", Vector3(-0.6, F, -3.0), 0, "idle-subtle")
	mark("living_window", Vector3(4.4, F, 0.9), 180, "idle-foldarms", Vector3(-1.0, 0, -0.9))
	use("records", Vector3(-6.45, F + 0.8, -5.6), "Put on a record", func() -> void: Game.records())

## A stretched canvas on the floor, leaning on the wall behind it.
func canvas(p: Vector3, yaw: float, only: Array, size: float) -> void:
	var g := put("canvases", p, yaw, {"only": only, "size": size, "flat": true, "far": 40.0})
	g.rotate_object_local(Vector3.RIGHT, deg_to_rad(-9.0))
	g.position += g.global_basis.z * size * 0.10 if g.is_inside_tree() else Vector3.ZERO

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
	cabinet(Vector3(9.4, F, -7.6), Vector3(13.2, F + 0.94, -6.75), wood, "-z", 6)
	box(Vector3(9.25, F + 0.92, -7.75), Vector3(13.35, F + 0.98, -6.4), marble)
	for i in 4:
		put("barstool", Vector3(9.9 + i * 0.95, F, -5.95), 0, {"slim": 0.6})
	put("fruitbowl", Vector3(12.6, F + 0.98, -7.15), 0, {"flat": true})
	put("wineglass", Vector3(10.4, F + 0.98, -6.75), 0, {"flat": true})
	put("wineglass", Vector3(10.7, F + 0.98, -6.95), 0, {"flat": true})
	put("diningtable", Vector3(11.4, F, -1.8), 90, {"size": 2.2, "tall": 0.76})
	for i in 3:
		put("diningchair", Vector3(10.7 + i * 0.7, F, -2.6), 0, {"slim": 0.6})
		put("diningchair", Vector3(10.7 + i * 0.7, F, -1.0), 180, {"slim": 0.6})
	put("vase", Vector3(11.4, F + 0.76, -1.8), 20, {"size": 0.75, "flat": true})
	for x in [10.4, 11.4, 12.4]:
		pendant(Vector3(x, F + 1.95, -7.1), 0.42)
	w.lamp(Vector3(11.4, F + 1.9, -6.9), WARM, 1.8, 6.5, {"shadow": true})
	w.lamp(Vector3(11.4, F + 2.6, -1.8), WARM, 1.6, 7.0)
	put("bread", Vector3(11.99, F + 0.98, -7.2), 70, {"flat": true})
	put("coffee", Vector3(9.8, F + 0.98, -6.85), 160, {"flat": true})
	put("succulent", Vector3(13.05, F + 0.98, -6.75), 0, {"flat": true, "size": 0.26})
	put("pearcrate", Vector3(15.45, F, -6.2), 80, {"flat": true})
	put("cactuspot", Vector3(9.0, F + 1.10, -11.93), 0, {"flat": true, "size": 0.24})
	put("plant_palm", Vector3(15.1, F, 1.1), 40, {"size": 1.9, "slim": 0.4})
	_cooking()
	mark("kitchen", Vector3(11.0, F, -7.56), 180, "idle-rail", Vector3(0, 0, 2.95))
	mark("dining", Vector3(8.6, F, -1.6), 90, "idle-a")

## What people who cook leave standing about: pots on the hob, a coffee corner under two shelves, the table laid.
func _cooking() -> void:
	var small := func(n: String, at: Vector3, yaw := 0.0, size := 0.0, only := []) -> Node3D:
		var o := {"flat": true}
		if size > 0.0:
			o["size"] = size
		if not only.is_empty():
			o["only"] = only
		return put(n, at, yaw, o)
	# along the back wall; the hob is at x 14.2 to 14.9, the sink at 13.2 to 14.1
	var top := F + 0.975
	small.call("copperpots", Vector3(14.52, F + 0.99, -11.12), 118, 0.62, ["Pot/", "Handle/"])
	small.call("knifeblock", Vector3(15.12, top, -11.28), 165, 0.33)
	small.call("kitchenstuff", Vector3(15.50, top, -11.36), 0, 0.34, ["CutBoard1", "CutBoard2"])
	small.call("kitchenstuff", Vector3(12.98, top, -11.34), 0, 0.30, ["OilBottle1", "OilBottle2"])
	small.call("jars", Vector3(12.42, top, -11.20), 30, 0.30)
	var pot := Vector3(14.02, top, -11.34)                     # wooden spoons in a crock
	cyl(pot, 0.052, 0.15, Mats.flat(Color(0.74, 0.66, 0.54), 0.55), false, 0.058)
	cyl(pot + Vector3(0, 0.151, 0), 0.050, 0.001, Mats.flat(Color(0.12, 0.09, 0.07), 0.9), false)
	for i in 4:
		var s: Node3D = small.call("utensils", pot + Vector3(0, 0.10, 0), i * 90.0 + 25.0, 0.29, [["Object_16", "Object_18", "Object_22", "Object_14"][i]])
		s.basis = Basis(Vector3.UP, deg_to_rad(i * 90.0 + 25.0)) * Basis(Vector3.RIGHT, deg_to_rad(-78.0))
	small.call("basil", Vector3(9.75, F + 1.10, -11.93), 20, 0.27)
	small.call("basil", Vector3(10.15, F + 1.10, -11.93), 140, 0.22)
	put("plant_palm", Vector3(7.85, F, -11.1), 80, {"size": 2.1, "slim": 0.4})
	# on the island
	small.call("cuttingboard", Vector3(10.35, F + 0.98, -7.38), 80, 0.42)
	small.call("lemons", Vector3(10.33, F + 0.999, -7.38), 40, 0.21)
	small.call("tulips", Vector3(11.10, F + 0.98, -6.92), 60, 0.42, ["Object_17", "Object_18", "Object_19", "Object_20"])
	# the coffee corner: a low cupboard, two shelves over it
	cabinet(Vector3(15.38, F, -9.7), Vector3(15.84, F + 0.90, -6.9), wood, "-x", 5)
	for y in [1.42, 1.84]:
		box(Vector3(15.58, F + y - 0.035, -9.5), Vector3(15.85, F + y, -7.5), wood, false)
	var c := F + 0.90
	small.call("mokapot", Vector3(15.62, c, -9.35), -60, 0.23)
	small.call("coffee", Vector3(15.56, c, -9.02), 40)
	small.call("coffee", Vector3(15.66, c, -8.78), 200)
	small.call("kitchenstuff", Vector3(15.68, c, -8.42), -90, 0.19, ["GrainCan"])
	small.call("fruitbowl", Vector3(15.60, c, -7.85), 100, 0.36)
	small.call("orchid", Vector3(15.62, c, -7.15), 30, 0.66)
	var s1 := F + 1.42
	for i in 7:
		small.call("dinnerware", Vector3(15.71, s1 + i * 0.013, -9.28), i * 40.0, 0.25, ["Plate 1_001"])
	for i in 6:
		small.call("dinnerware", Vector3(15.71, s1 + i * 0.012, -8.98), i * 40.0, 0.20, ["Plate 2_002"])
	for i in 3:
		small.call("dinnerware", Vector3(15.71, s1 + i * 0.030, -8.72), i * 70.0, 0.16, ["Bowl_001"])
	for i in 4:
		small.call("dinnerware", Vector3(15.71, s1, -8.42 + i * 0.13), -70.0 + i * 25.0, 0.115, ["Cup_001"])
	small.call("kitchenstuff", Vector3(15.71, s1, -7.72), -90, 0.16, ["PumpkinVase"])
	var s2 := F + 1.84
	small.call("palevases", Vector3(15.72, s2, -9.15), 45, 0.33)
	small.call("books", Vector3(15.72, s2, -8.55), 90, 0.30)
	small.call("succulent", Vector3(15.70, s2, -8.10), 0, 0.22)
	small.call("kitchenstuff", Vector3(15.71, s2, -7.72), -90, 0.17, ["AcornVase"])
	art(Vector3(15.84, F + 1.75, -5.55), -90, "abstract_3", 1.15)
	w.lamp(Vector3(15.2, F + 2.35, -8.5), WARM, 0.8, 3.2)
	# the table
	put("rug", Vector3(11.4, F + 0.005, -1.8), 90, {"size": 3.7, "flat": true})
	pendant(Vector3(11.4, F + 1.80, -1.8), 0.62)
	for i in 3:
		for side in [-1.0, 1.0]:
			var p := Vector3(10.7 + i * 0.7, F + 0.76, -1.8 + side * 0.30)
			small.call("dinnerware", p, 0, 0.25, ["Plate 1_001"])
			small.call("dinnerware", p + Vector3(0, 0.014, 0), 90, 0.15, ["Bowl_001"])
			small.call("wineglass", p + Vector3(0.17 * -side, 0, -side * 0.10), 0)

## A woven shade on a cord, a bulb inside.
func pendant(p: Vector3, size: float) -> void:
	var shade := put("rattanlamp", p, 0, {"only": ["Bara Suport", "Inel Suport", "Pendul Forma", "Slot Bec"], "size": size, "flat": true})
	for mi: MeshInstance3D in shade.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF       # light comes through the weave; a hard shadow on the ceiling looks wrong
	var b := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.045
	s.height = 0.09
	s.material = glow(WARM, 5.0)
	b.mesh = s
	b.position = p + Vector3(0, size * 0.42, 0)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	cyl(p + Vector3(0, size * 0.78, 0), 0.005, C - p.y - size * 0.78, dark, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cyl(Vector3(p.x, C - 0.03, p.z), 0.05, 0.03, dark, false)
	w.halo(b.position, 1.1, WARM, 0.16)

## How the three pillows of the model lie in it: along the edge, across the edge. Used to set them upright.
const PILLOWS := [[Vector3(0.639, 0.662, -0.391), Vector3(-0.654, 0.736, 0.176)], [Vector3(0.646, 0.003, 0.763), Vector3(0.412, -0.843, -0.346)],
		[Vector3(0.654, 0.657, 0.376), Vector3(-0.681, 0.727, -0.087)]]

## A linen cushion on its lower edge, leaning back (`lean`; -90 lies flat). `p`: under its middle; `yaw`: the way it faces, 0 is south.
func cushion(p: Vector3, yaw: float, kind := 0, tint := Color.WHITE, lean := -18.0) -> void:
	var g := put("cushions", p, yaw, {"only": [["pillow 1/", "pillow 2/", "pillow 3/"][kind % 3]], "size": 0.48, "flat": true, "far": 40.0})
	tame(g, 0.0, -1.0, tint)
	var n: Vector3 = (PILLOWS[kind % 3][1] as Vector3).normalized()
	var u: Vector3 = (PILLOWS[kind % 3][0] as Vector3).slide(n).normalized()
	var turn := g.get_child(0) as Node3D
	turn.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(lean)) * Basis(u, n.cross(u), n).transposed(), Vector3.ZERO) * turn.transform
	var b := Props.bounds(g, true)
	turn.position -= Vector3(b.get_center().x, b.position.y, b.get_center().z)

func _music() -> void:
	curtain(Vector3(-15.7, F, 1.75), Vector3(-14.2, C, 1.75))
	curtain(Vector3(-8.6, F, 1.75), Vector3(-7.2, C, 1.75))
	box(Vector3(-15.7, F, -4.89), Vector3(-7.2, F + 1.0, -4.85), slat, false)
	put("rug", Vector3(-9.9, F + 0.005, -1.3), 0, {"size": 4.0, "flat": true})
	put("piano", Vector3(-12.8, F, -2.6), 0, {"size": 2.1, "slim": 0.8})
	var g := put("guitar", Vector3(-7.45, F, -4.4), -60, {"flat": true})
	g.add_to_group("her_guitar")
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		Woman.black_guitar(mi)
	put("armchair", Vector3(-9.2, F, -3.9), -30)
	put("floorlamp", Vector3(-15.0, F, -4.2), 60, {"size": 1.95, "slim": 0.2})
	put("plant_monstera", Vector3(-15.1, F, 1.1), 0, {"size": 1.4, "slim": 0.4})
	art(Vector3(-10.6, F + 1.8, -4.88), 0, "abstract_2", 1.5)
	art(Vector3(-13.2, F + 1.8, -4.88), 0, "abstract_3", 1.5)
	put("books", Vector3(-9.0, F, -0.3), 40, {"flat": true})
	put("pouf", Vector3(-10.3, F + 0.02, -2.9), 20, {"size": 0.46})
	put("pillowbasket", Vector3(-7.6, F, -5.0 + 1.55), 0, {"flat": true, "size": 0.6})
	put("sidetable", Vector3(-8.35, F, -4.35), 0, {"flat": true, "size": 0.46})
	put("wineglass", Vector3(-8.42, F + 0.46, -4.3), 0, {"flat": true})
	put("candles", Vector3(-8.27, F + 0.46, -4.42), 0, {"flat": true, "size": 0.16})
	cushion(Vector3(-9.35, F + 0.42, -4.1), -30, 0, Color(0.55, 0.30, 0.28))
	w.halo(Vector3(-14.8, F + 1.6, -3.9), 1.2, WARM, 0.10)
	w.lamp(Vector3(-11.6, F + 2.8, -1.8), WARM, 1.9, 8.0)
	mark("piano", Vector3(-12.79, F, -1.66), 0, "sitting-piano", Vector3(1.35, 0, 0.35))
	mark("piano_lean", Vector3(-11.2, F, -2.2), 60, "idle-subtle")
	mark("guitar_room", Vector3(-9.6, F, -1.4), -40, "guitar-playing")

func _library() -> void:
	for i in 4:
		put("bookshelf", Vector3(-14.4 + i * 1.85, F, -5.4), 180, {"size": 2.3})
	var walnut := Mats.wild("Wood066", 1.4, Color(0.90, 0.72, 0.55), {"still": 1, "sat": 0.30, "light": 1.5})         # the desk: a top on slim legs, drawers on the left
	box(Vector3(-13.6, F + 0.695, -10.2), Vector3(-11.0, F + 0.735, -9.0), walnut)
	for x in [-13.5, -11.1]:
		for z in [-10.1, -9.1]:
			cyl(Vector3(x, F, z), 0.018, 0.695, dark, false, 0.028)
	box(Vector3(-13.45, F + 0.61, -9.08), Vector3(-11.15, F + 0.695, -9.06), walnut, false)
	cabinet(Vector3(-13.42, F + 0.42, -10.05), Vector3(-12.95, F + 0.695, -9.12), walnut, "-z", 1)
	col(Vector3(-12.3, F + 0.4, -9.6), Vector3(2.5, 0.8, 1.0))
	put("laptop", Vector3(-12.3, F + 0.735, -9.7), 180, {"flat": true})
	put("books", Vector3(-11.4, F + 0.735, -9.5), 20, {"size": 0.38, "flat": true})
	tame(put("bankerlamp", Vector3(-13.22, F + 0.735, -9.75), 180, {"size": 0.42, "flat": true}), 0.0, 0.35)
	put("armchair", Vector3(-12.3, F, -10.9), 0)
	put("armchair", Vector3(-9.4, F, -10.6), -40)
	put("sidetable", Vector3(-8.35, F, -11.3), 0, {"flat": true, "size": 0.48})
	put("openbook", Vector3(-8.35, F + 0.48, -11.3), 200, {"flat": true, "size": 0.28, "only": ["Book_Opened"]})
	put("plant_monstera", Vector3(-15.1, F, -11.1), 60, {"size": 1.5, "slim": 0.4})
	put("coffee", Vector3(-11.75, F + 0.735, -9.95), 200, {"flat": true})
	put("succulent", Vector3(-11.2, F + 0.735, -10.0), 0, {"flat": true, "size": 0.24})
	cushion(Vector3(-9.52, F + 0.42, -10.78), -40, 2, Color(0.42, 0.50, 0.46))
	w.halo(Vector3(-13.25, F + 1.18, -9.7), 0.8, WARM, 0.14)
	put("rug", Vector3(-11.6, F + 0.005, -8.6), 90, {"size": 4.0, "flat": true})
	w.lamp(Vector3(-13.2, F + 1.4, -9.4), WARM, 1.4, 5.0)
	w.lamp(Vector3(-11.2, F + 2.8, -8.0), WARM, 1.6, 7.5, {"shadow": true})
	mark("desk", Vector3(-12.3, F, -10.50), 180, "sitting-writing", Vector3(0.2, 0, 2.2), {"down": 0.01})
	cushion(Vector3(-12.3, F + 0.475, -10.42), 0, 1, Color(0.42, 0.50, 0.46), -90.0)
	mark("library", Vector3(-10.6, F, -7.0), 0, "idle-foldarms")

func _upstairs() -> void:
	# your bedroom
	put("bed", Vector3(8.4, U + 0.02, -7.1), 180, {"size": 2.3})
	for x in [6.6, 10.2]:
		put("nightstand", Vector3(x, U + 0.02, -7.9), 0)
	put("tablelamp", Vector3(6.6, U + 0.67, -7.9), 0, {"only": ["Object_19", "Object_21", "Object_22"], "size": 0.5, "flat": true})
	put("tablelamp", Vector3(10.2, U + 0.67, -7.9), 0, {"only": ["Object_19", "Object_21", "Object_22"], "size": 0.5, "flat": true})
	put("rug", Vector3(8.4, U + 0.025, -4.2), 90, {"size": 3.6, "flat": true})
	var glass := put("mirror", Vector3(3.15, U + 0.02, -5.6), 270, {"flat": true})
	for mi: MeshInstance3D in glass.find_children("*Metal*", "MeshInstance3D", true, false):      # polished silver: a real mirror would show that you have no face
		var silver := StandardMaterial3D.new()
		silver.albedo_color = Color(0.66, 0.70, 0.75)
		silver.roughness = 0.16
		silver.metallic_specular = 0.9
		mi.material_override = silver
	put("armchair", Vector3(4.6, U + 0.02, -2.4), 130)
	put("plant_monstera", Vector3(12.9, U + 0.02, -2.1), 0, {"slim": 0.4, "size": 1.3})
	art(Vector3(8.4, U + 1.9, -8.23), 0, "abstract_2", 1.3)
	cabinet(Vector3(13.36, U + 0.02, -7.4), Vector3(13.84, U + 0.60, -5.2), wood, "-x", 4)      # below the window
	put("letter", Vector3(13.58, U + 0.60, -6.4), -90, {"size": 0.42, "flat": true})
	put("rose", Vector3(13.6, U + 0.60, -7.05), 30, {"size": 0.42, "flat": true})
	put("openbook", Vector3(10.18, U + 0.67, -7.72), 175, {"flat": true, "size": 0.24, "only": ["Book_Opened"]})
	put("slippers", Vector3(9.75, U + 0.02, -6.2), 185, {"flat": true})
	put("towelfolded", Vector3(8.4, U + 0.585, -6.05), 90, {"flat": true, "size": 0.5})
	put("pouf", Vector3(5.25, U + 0.02, -2.95), 30, {"size": 0.46})
	put("sidetable", Vector3(3.75, U + 0.02, -1.95), 0, {"flat": true, "size": 0.46})
	put("coffee", Vector3(3.72, U + 0.48, -1.92), 80, {"flat": true})
	cushion(Vector3(4.5, U + 0.44, -2.5), 130, 0, Color(0.80, 0.52, 0.36))
	put("pillowbasket", Vector3(13.35, U + 0.02, -4.3), 0, {"flat": true, "size": 0.62})
	for x in [6.6, 10.2]:
		w.halo(Vector3(x, U + 1.0, -7.9), 0.8, WARM, 0.14)
	w.lamp(Vector3(6.6, U + 1.2, -7.6), WARM, 1.0, 5.0)
	w.lamp(Vector3(10.2, U + 1.2, -7.6), WARM, 1.0, 5.0)
	w.lamp(Vector3(8.4, U + 2.7, -4.6), WARM, 1.1, 8.0, {"shadow": true})
	box(Vector3(5.4, U, -8.29), Vector3(11.15, T, -8.24), slat, false)
	curtain(Vector3(3.3, U, -1.25), Vector3(5.7, T, -1.25))
	curtain(Vector3(8.2, U, -1.25), Vector3(10.0, T, -1.25))
	curtain(Vector3(12.6, U, -1.25), Vector3(13.8, T, -1.25))
	put("outdoorsofa", Vector3(8.4, U + 0.02, -4.7), 90, {"size": 1.5})
	put("bookshelf", Vector3(3.36, U + 0.02, -3.9), 90, {"size": 1.4})
	put("recordplayer", Vector3(13.58, U + 0.60, -5.62), -90, {"flat": true})
	lantern_at(Vector3(12.0, U + 0.02, -1.7))
	# bathroom
	put("bathtub", Vector3(12.0, U + 0.03, -11.1), 0, {"size": 1.9})
	put("rubberduck", Vector3(12.6, U + 0.42, -11.1), 20, {"flat": true})
	_silver(put("sink", Vector3(10.05 + 0.4, U + 0.03, -10.0), 90, {"size": 1.9}), "Mirror")
	put("towelfolded", Vector3(13.5, U + 0.03, -9.4), 90, {"size": 0.46, "flat": true})
	put("towelfolded", Vector3(13.49, U + 0.135, -9.41), 82, {"size": 0.43, "flat": true})
	put("sidetable", Vector3(13.45, U + 0.03, -10.35), 0, {"flat": true, "size": 0.45})
	tame(put("bathset", Vector3(13.45, U + 0.48, -10.35), 90, {"flat": true, "only": ["Circle_0", "Circle_001_2", "Circle_005_7"], "size": 0.34}))
	put("candles", Vector3(10.98, U + 0.03, -11.45), 0, {"flat": true, "size": 0.3})
	put("succulent", Vector3(13.5, U + 0.03, -11.6), 0, {"flat": true, "size": 0.4})
	put("slippers", Vector3(11.2, U + 0.03, -9.6), 240, {"flat": true})
	w.lamp(Vector3(11.8, U + 2.6, -10.2), WARM, 1.5, 6.0)
	# the studio: Naomi's
	put("easel", Vector3(-6.2, U + 0.02, -6.6), 40, {"only": ["Easel2"], "size": 1.9, "slim": 0.5})
	put("easel", Vector3(0.9, U + 0.02, -7.3), -30, {"only": ["Easel_"], "size": 1.9, "slim": 0.5})
	put("diningtable", Vector3(-2.4, U + 0.02, -4.4), 90, {"size": 2.0, "tall": 0.76})
	put("laptop", Vector3(-2.0, U + 0.78, -4.4), 0, {"flat": true})
	put("camera", Vector3(-2.9, U + 0.78, -4.3), 150, {"flat": true})
	put("books", Vector3(-1.4, U + 0.78, -4.6), 0, {"flat": true, "size": 0.35})
	put("sofa", Vector3(2.3, U + 0.02, -3.8), -90, {"size": 2.1})
	put("plant_palm", Vector3(-7.1, U + 0.02, -1.9), 0, {"slim": 0.4})
	put("rug", Vector3(-2.4, U + 0.025, -4.4), 0, {"size": 3.8, "flat": true})
	tame(put("brushpot", Vector3(-2.75, U + 0.78, -4.75), 30, {"flat": true}), 0.0, 0.6)
	put("coffee", Vector3(-1.75, U + 0.78, -4.15), 0, {"flat": true})
	put("armchair", Vector3(-2.5, U + 0.02, -5.55), 5)
	var soft := put("softbox", Vector3(-7.1, U + 0.02, -4.6), 75, {"slim": 0.3})
	tame(soft, 0.0, 0.6)
	canvas(Vector3(-5.2, U + 0.02, -8.13), 0, ["Cube_0/", "Cube_001_1", "Cube_002_2"], 1.0)
	canvas(Vector3(-4.55, U + 0.02, -8.02), 4, ["Cube_009_10", "Cube_011_11", "Cube_010_12"], 1.15)
	canvas(Vector3(-6.4, U + 0.02, -8.13), 0, ["Cube_006_7", "Cube_007_8", "Cube_008_9"], 1.2)
	put("pillowbasket", Vector3(2.4, U + 0.02, -5.4), 40, {"flat": true, "size": 0.62})
	put("sidetable", Vector3(2.45, U + 0.02, -2.35), 0, {"flat": true, "size": 0.46})
	put("succulent", Vector3(2.45, U + 0.48, -2.35), 0, {"flat": true, "size": 0.28})
	cushion(Vector3(2.38, U + 0.36, -4.35), -80, 1, Color(0.80, 0.52, 0.36))
	cushion(Vector3(2.38, U + 0.36, -3.2), -98, 0, Color(1.0, 0.97, 0.90))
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
		lantern_at(p, p.x * 40)
	put("rug", Vector3(-10.9, U + 0.055, -4.6), 0, {"size": 3.2, "flat": true})
	put("sidetable", Vector3(-10.0, U + 0.05, -3.45), 0, {"flat": true, "size": 0.46})
	put("champagne", Vector3(-10.0, U + 0.51, -3.45), 0, {"flat": true, "size": 0.36})
	put("pouf", Vector3(-11.75, U + 0.07, -5.4), 15, {"size": 0.46})
	put("pouf", Vector3(-11.9, U + 0.07, -4.1), 70, {"size": 0.46})
	put("succulent", Vector3(-8.65, U + 0.05, -5.9), 0, {"flat": true, "size": 0.4})
	for z: float in [-9.6, -5.4, -1.2]:              # bulbs over the deck, from the wall to thin poles on the railing
		cyl(Vector3(-16.45, U + 0.05, z), 0.025, 2.75, dark, false)
		string_lights(Vector3(-8.17, U + 2.85, z), Vector3(-16.45, U + 2.78, z), 0.42)
	rope(sagging(Vector3(-16.45, U + 2.78, -9.6), Vector3(-16.45, U + 2.78, -1.2), 0.12), 0.006, dark)
	mark("studio", Vector3(-3.4, U + 0.02, -5.4), 0, "idle-foldarms")
	mark("roof", Vector3(-13.4, U + 0.05, 1.4), 180, "idle-subtle", Vector3(1.2, 0, -0.5))
	mark("roof_side", Vector3(-12.2, U + 0.05, 0.6), 180, "idle-subtle", Vector3(1.1, 0, -0.7))
	mark("balcony", Vector3(9.4, U + 0.05, 2.2), 180, "idle-subtle", Vector3(-1.2, 0, -0.45))
	mark("bed_door", Vector3(4.25, U + 0.02, -7.35), 180, "idle-subtle", Vector3(0.30, 0, 1.30))
	mark("bedroom", Vector3(6.0, U + 0.02, -3.2), 60, "idle-subtle")
	use("bed", Vector3(8.4, U + 0.7, -5.6), "Sleep until morning", func() -> void: Game.ask_sleep(), 2.6)
	use("telescope", Vector3(-14.8, U + 1.4, 0.8), "Look through the telescope", func() -> void: Game.stars(), 2.2, func() -> bool: return World.me.night > 0.6 and World.me.storm < 0.3)
	use("mirror", Vector3(3.2, U + 1.1, -5.6), "Check yourself out", func() -> void: Game.mirror())
	use("invite", Vector3(12.9, U + 0.6, -6.4), "Read the invitation", func() -> void: Game.invitation())

## What people leave in a house once they live in it: a game of chess, a drum, a bar on wheels, pictures of fish.
func _lived_in() -> void:
	# living room: chess by the glass, a bar on wheels, a sun over the records
	var t := Vector3(4.55, F, -0.55)
	cyl(t, 0.20, 0.03, dark, false)
	cyl(t, 0.03, 0.60, dark, false)
	cyl(t + Vector3(0, 0.60, 0), 0.40, 0.035, wood, true)
	put("chess", t + Vector3(0, 0.635, 0), 90, {"flat": true, "size": 0.46})
	for q: float in [-1.0, 1.0]:
		tame(put("caneseat", t + Vector3(0.92 * q, 0, 0.03 * q), -87 * q, {"slim": 0.75, "size": 0.78}), 0.0, 0.8, Color(0.90, 0.77, 0.60))
	tame(put("barcart", Vector3(6.35, F, -8.85), -90, {"slim": 0.8}), 0.0, 0.45, Color(1.5, 1.4, 1.25))
	_silver(put("sunmirror", Vector3(-6.87, F + 1.35, -5.6), 90, {"flat": true}), "Silver")
	put("ficus", Vector3(2.0, F, 0.95), 0, {"slim": 0.35, "size": 2.1})
	fan(Vector3(-1.0, C, -5.0), 1.5)
	# music room: hers to be loud in
	tame(put("amp", Vector3(-8.0, F, -3.1), -65, {"slim": 0.9, "size": 0.56}), 0.0, 0.7)
	put("conga", Vector3(-14.75, F, -1.0), 0, {"slim": 0.8})
	put("conga", Vector3(-14.35, F, -0.35), 50, {"slim": 0.8, "size": 0.78})
	tame(put("musicstand", Vector3(-10.9, F, -0.35), 215, {"slim": 0.4}), 0.0, 0.5, Color(2.2, 2.2, 2.2))
	put("sheetmusic", Vector3(-10.3, F + 0.46, -2.9), 20, {"flat": true, "size": 0.34})
	put("ficus", Vector3(-7.75, F, 1.05), 90, {"slim": 0.35, "size": 2.0})
	put("polaroids", Vector3(-8.55, F + 1.65, -4.86), 90, {"flat": true, "size": 1.3})
	# library
	put("globe", Vector3(-14.7, F, -8.1), 30, {"slim": 0.8})
	put("ficus", Vector3(-7.75, F, -6.2), 200, {"slim": 0.35, "size": 1.9})
	fan(Vector3(-10.4, C, -8.4), 1.3)
	put("seaprints", Vector3(-10.9, F + 0.72, -11.83), 0, {"flat": true, "size": 1.15})
	# kitchen: breakfast
	put("tray", Vector3(11.4, F + 0.98, -7.1), 4, {"flat": true})
	for q: Array in [[-0.10, 0.03, 20], [0.04, -0.03, 110], [0.13, 0.05, 250]]:
		put("croissant", Vector3(11.4 + q[0], F + 0.995, -7.1 + q[1]), q[2], {"flat": true, "size": 0.15})
	# the bedroom and its balcony
	_silver(put("tablemirror", Vector3(13.58, U + 0.60, -5.98), -90, {"flat": true}), "")
	put("macrame", Vector3(3.12, U + 1.15, -2.75), 90, {"flat": true, "size": 1.15})
	fan(Vector3(8.4, T, -4.0), 1.4)
	put("eggchair", Vector3(12.6, U + 0.05, 0.75), 150, {"slim": 0.7})
	put("sidetable", Vector3(11.5, U + 0.05, 0.4), 0, {"flat": true, "size": 0.44})
	put("coconutdrink", Vector3(11.5, U + 0.49, 0.4), 40, {"flat": true})
	put("ficus", Vector3(13.35, U + 0.05, -0.75) + Vector3(0, 0, 0.35), 0, {"slim": 0.35, "size": 1.9})
	# the studio
	put("screen", Vector3(1.75, U + 0.02, -7.75), 8, {"slim": 0.8})
	put("polaroids", Vector3(-0.35, U + 1.75, -8.28), 90, {"flat": true, "size": 1.7})
	put("ficus", Vector3(-7.25, U + 0.02, -7.6), 0, {"slim": 0.35, "size": 2.0})
	put("tray", Vector3(-2.55, U + 0.78, -4.12), 95, {"flat": true, "size": 0.40})
	put("croissant", Vector3(-2.55, U + 0.795, -4.10), 70, {"flat": true})
	fan(Vector3(-2.4, T, -4.4), 1.3)
	# outside: a place to swing by the pool, breakfast left on the table
	put("eggchair", Vector3(-18.6, F, 5.2), 120, {"slim": 0.7})
	put("ixora", Vector3(-19.2, F, 3.9), 0, {"flat": true, "size": 0.9})
	put("geraniums", Vector3(19.1, F, 10.4), -90, {"flat": true, "only": ["Pots_1", "Geranium_02"], "size": 0.95})
	put("geraniums", Vector3(19.2, F, 11.4), 40, {"flat": true, "only": ["Pots_2", "Geranium_01"], "size": 0.85})
	put("croissant", Vector3(11.95, F + 0.76, 6.55), 30, {"flat": true})
	put("coconutdrink", Vector3(13.35, F + 0.40, 12.47), 0, {"flat": true})
	put("claypots", Vector3(19.0, F, 13.2), 60, {"flat": true})

## Polished glass that shows brightness but no room: there's nobody in this one, and a real mirror would say so.
func _silver(g: Node3D, only: String) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.76, 0.80)
	m.roughness = 0.16
	m.metallic_specular = 0.9
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if only != "" and mi.get_active_material(0).resource_name.contains(only):
			mi.material_override = m
	if only == "":
		tame(g, 0.0, 0.25, Color(1.6, 1.6, 1.7))
	else:
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			var k := mi.get_active_material(0) as BaseMaterial3D
			if mi.material_override == null and k:
				k.metallic = 0.25
				k.roughness = 0.5

## A slow fan under the ceiling; `at`: where it hangs from.
func fan(at: Vector3, size: float) -> void:
	var g := put("ceilingfan", at - Vector3(0, size * 0.44, 0), 0, {"flat": true, "size": size, "far": 45.0})
	create_tween().set_loops().tween_property(g, "rotation:y", TAU, 5.0).as_relative()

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

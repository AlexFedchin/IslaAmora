class_name Nooks
extends Places
## The quiet places between the big ones: the old house with the red door, the hot spring, the kitchen garden,
## the boat on the east beach, and what lies along the paths and the sand.
## The house changes with the story: what each of the six has done for it shows (refresh).

const RY := 14.06                            # the floor of the old house
const X0 := 0.2
const X1 := 7.4
const Z0 := -78.2
const Z1 := -72.6
const TOP := RY + 2.6
const PITCH := 0.536                          # how fast its roof falls

static var sits: Array[Dictionary] = []       # where you can sit down: {id, at, yaw, name, seat}

var door: Node3D
var _door_col: CollisionShape3D
var _open := false
var _when := {}                               # flag -> [shown with it]
var _until := {}                              # flag -> [shown until it]
var _lit := {}                                # flag -> [[light, energy], …]
var _shutters: Array = []                     # [leaf, how it turns open]
var lime: Material
var rubble: Material
var tiles: Material
var paving: Material
var swing: Node3D

func build() -> void:
	name = "Nooks"
	sits.clear()
	_materials()
	lime = Mats.pbr("PaintedPlaster015", 2.6, Color(1.0, 0.97, 0.90))
	rubble = Mats.pbr("Bricks089", 1.5, Color(0.98, 0.93, 0.84))
	tiles = Mats.pbr("RoofingTiles014B", 1.7, Color(1.0, 0.90, 0.82))
	paving = Mats.pbr("PavingStones138", 2.2, Color(0.95, 0.92, 0.86))
	for f in [_old_house, _old_rooms, _old_yard, _spring, _orchard, _east_beach, _sand, _lagoon_side, _on_the_hill, _wayside, _front_garden]:
		f.call()
		await get_tree().process_frame
	refresh()

# ------------------------------------------------------------------ what the story changes
## Shown once this flag is set.
func after(flag: String, n: Node3D) -> Node3D:
	if not _when.has(flag):
		_when[flag] = []
	_when[flag].append(n)
	return n

## Shown until this flag is set.
func before(flag: String, n: Node3D) -> Node3D:
	if not _until.has(flag):
		_until[flag] = []
	_until[flag].append(n)
	return n

func _lamp_after(flag: String, at: Vector3, c: Color, e: float, reach: float, o := {}) -> void:
	var l := w.lamp(at, c, e, reach, o.merged({"always": true}))
	l.visible = false
	l.light_energy = 0.0
	if not _lit.has(flag):
		_lit[flag] = []
	_lit[flag].append([l, e, true])

func has(flag: String) -> bool:
	return Game.s.get("flags", {}).has(flag)

func refresh() -> void:
	for f: String in _when:
		for n: Node3D in _when[f]:
			n.visible = has(f)
	for f: String in _until:
		for n: Node3D in _until[f]:
			n.visible = not has(f)
	for f: String in _lit:
		for l: Array in _lit[f]:
			w.lamps.erase(l)
			(l[0] as Light3D).visible = false
			if has(f):
				w.lamps.append(l)
	for q: Array in _shutters:
		(q[0] as Node3D).rotation.y = q[1] if has("red_marisol") else 0.0
	if has("red_found") != _open:
		open_door(has("red_found"), true)
	w.light_lamps()

func open_door(on := true, now := false) -> void:
	_open = on
	_door_col.set_deferred("disabled", on)
	var to := deg_to_rad(104.0) if on else 0.0
	if now or not is_inside_tree():
		door.rotation.y = to
		return
	Sfx.play("door_open", -3.0, 0.8)
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(door, "rotation:y", to, 1.9)

## You can sit down here. `at`: where your hips are; yaw as in marks (180: you look south).
func sit(id: String, at: Vector3, yaw: float, title: String, reach := 2.0) -> void:
	sits.append({"id": id, "at": at, "yaw": deg_to_rad(yaw), "name": title})
	Build.use("sit_" + id, at + Vector3(0, 0.25, 0), "Sit down", func() -> void: Game.moments.sit(id), reach)

# ------------------------------------------------------------------ the house with the red door, 1961
func _old_house() -> void:
	var stone := rubble
	box(Vector3(X0 - 0.26, RY - 0.7, Z0 - 0.26), Vector3(X1 + 0.26, RY, Z1 + 0.26), stone)                    # what it stands on
	box(Vector3(X0 + 0.15, RY, Z0 + 0.15), Vector3(X1 - 0.15, RY + 0.012, Z1 - 0.15), Mats.pbr("Tiles141", 1.9, Color(0.80, 0.50, 0.37)), false)
	box(Vector3(2.95, RY - 0.5, Z1 + 0.2), Vector3(4.65, RY - 0.075, Z1 + 1.05), paving)
	col(Vector3(3.8, RY - 0.12, Z1 + 0.55), Vector3(1.6, 0.2, 1.4), Basis(Vector3.RIGHT, 0.14))
	wall(Vector3(X0, RY, Z1), Vector3(X1, TOP, Z1), 0.36, lime, [[3.3, 4.3, RY, RY + 2.08], [1.1, 2.1, RY + 0.85, RY + 1.95], [5.4, 6.4, RY + 0.85, RY + 1.95]])
	wall(Vector3(X0, RY, Z0), Vector3(X1, TOP, Z0), 0.36, lime, [[3.0, 4.0, RY + 1.0, RY + 1.9]])
	wall(Vector3(X0, RY, Z0), Vector3(X0, TOP, Z1), 0.36, lime, [[-76.0, -75.0, RY + 0.85, RY + 1.95]])
	wall(Vector3(X1, RY, Z0), Vector3(X1, TOP, Z1), 0.36, lime, [])
	# a foot of bare stone all round, and stone at the corners
	for q: Array in [[Vector3(X0 - 0.21, RY, Z1 + 0.17), Vector3(3.22, RY + 0.42, Z1 + 0.225)], [Vector3(4.38, RY, Z1 + 0.17), Vector3(X1 + 0.21, RY + 0.42, Z1 + 0.225)],
			[Vector3(X0 - 0.21, RY, Z0 - 0.225), Vector3(X1 + 0.21, RY + 0.42, Z0 - 0.17)], [Vector3(X0 - 0.225, RY, Z0 - 0.2), Vector3(X0 - 0.17, RY + 0.42, Z1 + 0.2)], [Vector3(X1 + 0.17, RY, Z0 - 0.2), Vector3(X1 + 0.225, RY + 0.42, Z1 + 0.2)]]:
		box(q[0], q[1], stone, false)
	for x: float in [X0, X1]:
		for z: float in [Z0, Z1]:
			for k in 7:
				var o := 0.30 if k % 2 else 0.22
				var u := 0.22 if k % 2 else 0.30
				var y := RY + 0.42 + k * 0.312
				box(Vector3(x - (o if x > 3.0 else 0.2), y, z - (u if z > -75.0 else 0.2)), Vector3(x + (0.2 if x > 3.0 else o), y + 0.30, z + (0.2 if z > -75.0 else u)), stone, false)
	# gables and roof
	var ridge := TOP + (Z1 - Z0 + 0.36) * 0.5 * PITCH
	var mid := (Z0 + Z1) * 0.5
	for x: float in [X0, X1]:
		var pm := PrismMesh.new()
		pm.size = Vector3(Z1 - Z0 + 0.36, ridge - TOP, 0.36)
		pm.material = lime
		var gable := MeshInstance3D.new()
		gable.mesh = pm
		gable.position = Vector3(x, (ridge + TOP) * 0.5, mid)
		gable.rotation.y = PI * 0.5
		add_child(gable)
	var tilt := atan(PITCH)
	var half := ((Z1 - Z0) * 0.5 + 0.62) / cos(tilt)
	for s: float in [-1.0, 1.0]:
		var bs := Basis(Vector3.RIGHT, s * tilt)
		var down := Vector3(0, -sin(tilt), s * cos(tilt))
		var up := Vector3(0, cos(tilt), s * sin(tilt))
		var slab := func(x0: float, x1: float, from: float, to: float, low: float, thick: float, m: Material) -> void:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(x1 - x0, thick, to - from)
			bm.material = m
			mi.mesh = bm
			mi.transform = Transform3D(bs, Vector3((x0 + x1) * 0.5, ridge, mid) + down * (from + to) * 0.5 + up * (low + thick * 0.5))
			add_child(mi)
		slab.call(X0 - 0.42, X1 + 0.42, 0.0, half, 0.0, 0.03, old)
		for k in 6:                                    # in courses, each a little over the next
			slab.call(X0 - 0.46, X1 + 0.46, half * k / 6.0 - 0.03, half * (k + 1) / 6.0 + 0.03, 0.03 + 0.012 * (6 - k) * 0.2 + 0.01 * (k % 2), 0.055, tiles)
		for k in 10:
			var x := lerpf(X0 - 0.30, X1 + 0.30, k / 9.0)
			slab.call(x - 0.04, x + 0.04, 0.02, half - 0.05, -0.11, 0.11, old)
		col(Vector3((X0 + X1) * 0.5, ridge, mid) + down * half * 0.5, Vector3(X1 - X0 + 0.9, 0.1, half), bs)
	for k in 16:                                     # round tiles along the ridge
		var c := cyl(Vector3(X0 - 0.40 + k * 0.50, ridge - 0.17, mid), 0.13, 0.52, tiles, false, 0.115)
		c.rotation.z = PI * 0.5
		c.position = Vector3(X0 - 0.20 + k * 0.50, ridge + 0.02, mid)
	box(Vector3(X0 + 0.05, ridge - 0.30, mid - 0.09), Vector3(X1 - 0.05, ridge - 0.06, mid + 0.09), old, false)
	for x: float in [1.9, 3.8, 5.7]:                 # the beams it hangs on
		box(Vector3(x - 0.08, TOP - 0.20, Z0 + 0.1), Vector3(x + 0.08, TOP - 0.02, Z1 - 0.1), old, false)
	_window(Vector3(1.6, RY + 0.85, Z1 + 0.18), 0.0)
	_window(Vector3(5.9, RY + 0.85, Z1 + 0.18), 0.0)
	_window(Vector3(X0 - 0.18, RY + 0.85, -75.5), -90.0)
	_window(Vector3(3.5, RY + 1.0, Z0 - 0.18), 180.0, 0.9, false)
	_red_door()

## A small window: a wooden frame with a cross, thin glass, a sill, and two shutters that open when somebody has seen to them.
func _window(at: Vector3, yaw: float, h := 1.10, shut := true) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = deg_to_rad(yaw)
	add_child(root)
	var paint_ := Mats.pbr("Planks012", 1.0, Color(0.93, 0.91, 0.85), {"paint": 1})
	var part := func(lo: Vector3, hi: Vector3, m: Material, to: Node3D) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = hi - lo
		bm.material = m
		mi.mesh = bm
		mi.position = (lo + hi) * 0.5
		to.add_child(mi)
		return mi
	for q: Array in [[Vector3(-0.5, 0, -0.20), Vector3(-0.44, h, -0.13)], [Vector3(0.44, 0, -0.20), Vector3(0.5, h, -0.13)], [Vector3(-0.5, 0, -0.20), Vector3(0.5, 0.06, -0.13)], [Vector3(-0.5, h - 0.06, -0.20), Vector3(0.5, h, -0.13)],
			[Vector3(-0.02, 0.05, -0.185), Vector3(0.02, h - 0.05, -0.145)], [Vector3(-0.45, h * 0.6 - 0.018, -0.185), Vector3(0.45, h * 0.6 + 0.018, -0.145)]]:
		part.call(q[0], q[1], paint_, root)
	(part.call(Vector3(-0.45, 0.05, -0.168), Vector3(0.45, h - 0.05, -0.162), Mats.glass(Color(0.82, 0.90, 0.86, 0.14)), root) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.call(Vector3(-0.58, -0.07, -0.215), Vector3(0.58, 0.006, 0.07), rubble, root)
	part.call(Vector3(-0.62, h - 0.006, -0.02), Vector3(0.62, h + 0.13, 0.02), old, root)
	if not shut:
		return
	var blue := Mats.pbr("Planks012", 0.8, Color(0.20, 0.44, 0.46), {"turn": 1, "uv": 1, "paint": 1})
	var worn := Mats.flat(Color(0.12, 0.11, 0.10), 0.7, 0.4)
	for s: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(s * 0.52, 0, 0.035)
		root.add_child(hinge)
		for k in 4:
			var x0 := -s * (0.005 + k * 0.128)
			var x1 := -s * (0.005 + (k + 1) * 0.128 - 0.006)
			part.call(Vector3(minf(x0, x1), 0.0, -0.014), Vector3(maxf(x0, x1), h, 0.014), blue, hinge)
		for y: float in [0.16, h - 0.24]:
			part.call(Vector3(minf(0, -s * 0.50), y, 0.014), Vector3(maxf(0, -s * 0.50), y + 0.09, 0.034), blue, hinge)
			part.call(Vector3(minf(0, -s * 0.34), y + 0.03, 0.034), Vector3(maxf(0, -s * 0.34), y + 0.06, 0.040), worn, hinge)
		_shutters.append([hinge, s * deg_to_rad(168.0)])

func _red_door() -> void:
	var red := Mats.pbr("Planks012", 0.9, Color(0.60, 0.06, 0.04), {"uv": 1, "paint": 1})
	var frame := Mats.pbr("Planks012", 0.9, Color(0.56, 0.06, 0.045), {"paint": 1})
	var iron := Mats.flat(Color(0.07, 0.065, 0.06), 0.55, 0.6)
	box(Vector3(3.22, RY, Z1 + 0.06), Vector3(3.33, RY + 2.16, Z1 + 0.23), frame, false)
	box(Vector3(4.27, RY, Z1 + 0.06), Vector3(4.38, RY + 2.16, Z1 + 0.23), frame, false)
	box(Vector3(3.22, RY + 2.05, Z1 + 0.06), Vector3(4.38, RY + 2.17, Z1 + 0.23), frame, false)
	box(Vector3(3.05, RY + 2.17, Z1 + 0.10), Vector3(4.55, RY + 2.34, Z1 + 0.24), old, false)
	box(Vector3(3.3, RY - 0.02, Z1 - 0.2), Vector3(4.3, RY + 0.02, Z1 + 0.24), rubble, false)
	door = Node3D.new()
	door.position = Vector3(3.33, RY + 0.025, Z1 + 0.10)
	add_child(door)
	var part := func(lo: Vector3, hi: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = hi - lo
		bm.material = m
		mi.mesh = bm
		mi.position = (lo + hi) * 0.5
		door.add_child(mi)
	for k in 6:
		part.call(Vector3(0.002 + k * 0.156, 0, -0.022), Vector3(0.002 + k * 0.156 + 0.151, 2.02, 0.022), red)
	part.call(Vector3(0.004, 0.004, -0.006), Vector3(0.934, 2.016, 0.006), Mats.flat(Color(0.10, 0.012, 0.01), 0.9))      # no daylight between the planks
	for y: float in [0.22, 1.02, 1.74]:
		part.call(Vector3(0.0, y, -0.045), Vector3(0.94, y + 0.13, -0.022), red)
	for y: float in [0.30, 1.72]:
		part.call(Vector3(-0.01, y, 0.022), Vector3(0.62, y + 0.05, 0.030), iron)
	part.call(Vector3(0.80, 0.96, 0.022), Vector3(0.87, 1.16, 0.030), iron)
	part.call(Vector3(0.82, 1.06, 0.030), Vector3(0.85, 1.09, 0.075), iron)
	part.call(Vector3(0.70, 1.062, 0.062), Vector3(0.85, 1.088, 0.080), iron)
	_door_col = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 2.1, 0.12)
	_door_col.shape = b
	_door_col.position = Vector3(3.8, RY + 1.05, Z1 + 0.10)
	_solid().add_child(_door_col)
	Build.use("red_door", Vector3(3.8, RY + 1.1, Z1 + 0.25), "Open the red door", func() -> void: Game.moments.red_door(), 2.2, func() -> bool: return not _open)

## Inside: one room. The furniture is Lucia's; the rest comes with the six.
func _old_rooms() -> void:
	var y := RY + 0.012
	put("oldbed", Vector3(0.95, y, -77.0), 0, {"slim": 0.9})
	put("bluedresser", Vector3(2.35, y, -77.68), -90)
	put("farmtable", Vector3(4.55, y, -74.95), 0, {"slim": 0.85})
	put("farmchair", Vector3(3.55, y, -74.95), 90, {"slim": 0.7})
	put("farmchair", Vector3(5.62, y, -74.95), -90, {"slim": 0.7})
	put("rockingchair", Vector3(1.05, y, -73.65), 140, {"slim": 0.6})
	put("stove", Vector3(6.55, y + 0.10, -77.35), 180, {"size": 4.4, "slim": 1.3})
	box(Vector3(6.05, y, -77.85), Vector3(7.05, y + 0.10, -76.85), rubble, false)
	put("firewood", Vector3(5.35, y, -77.72), 90, {"size": 0.62, "slim": 0.7})
	put("basket", Vector3(6.85, y, -76.35), 20, {"flat": true})
	put("rug", Vector3(3.3, y + 0.004, -75.9), 0, {"flat": true, "size": 2.3})
	for h: float in [1.25, 1.72]:                    # two shelves on the east wall
		box(Vector3(X1 - 0.42, y + h, -75.9), Vector3(X1 - 0.17, y + h + 0.035, -74.2), old, false)
		for z: float in [-75.7, -74.4]:
			box(Vector3(X1 - 0.38, y + h - 0.16, z - 0.015), Vector3(X1 - 0.17, y + h, z + 0.015), old, false)
	put("claymugs", Vector3(X1 - 0.29, y + 1.755, -75.05), 0, {"flat": true, "size": 0.62})
	put("enamel", Vector3(X1 - 0.32, y + 1.285, -75.6), 0, {"flat": true, "size": 0.40})
	put("jars", Vector3(X1 - 0.32, y + 1.285, -75.0), 90, {"flat": true, "size": 0.28})
	put("oldphoto", Vector3(X0 + 0.20, y + 1.42, -74.35), 0, {"flat": true, "size": 0.36})
	put("stormlamp", Vector3(0.31, y + 0.838, -75.72), 40, {"flat": true, "size": 0.27})                     # on the sill
	put("openbook", Vector3(4.40, y + 0.725, -74.80), 12, {"flat": true, "size": 0.30, "only": ["Book_Opened"]})
	# Scarlett: the gramophone
	put("gramophone", Vector3(2.35, y + 0.955, -77.60), 0, {"flat": true, "size": 0.72})
	after("red_scarlett", put("sheetmusic", Vector3(4.95, y + 0.732, -75.35), 70, {"flat": true}))
	# Isadora: linen, two glasses, the bed made
	var cloth := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.30, 0.006, 0.62)
	bm.material = Mats.pbr("Fabric032", 0.5, Color(0.97, 0.95, 0.90))
	cloth.mesh = bm
	cloth.position = Vector3(4.55, y + 0.726, -74.95)
	add_child(cloth)
	after("red_isadora", cloth)
	after("red_isadora", put("candles", Vector3(4.62, y + 0.73, -75.15), 0, {"flat": true, "size": 0.26}))
	after("red_isadora", towel(Vector3(0.95, 14.478, -76.42), 90, Color(0.86, 0.42, 0.30), Color(0.96, 0.91, 0.82), Vector2(0.62, 0.96)))
	_lamp_after("red_isadora", Vector3(4.5, y + 1.95, -75.35), Color(1.0, 0.70, 0.38), 1.15, 5.5, {"shadow": true})
	# Bianca: a fire in the stove, and something to drink
	after("red_bianca", put("barbottles", Vector3(X1 - 0.30, y + 1.285, -74.45), 0, {"flat": true, "size": 0.36}))
	after("red_bianca", put("mokapot", Vector3(6.55, y + 1.05, -77.35), 30, {"flat": true}))
	_lamp_after("red_bianca", Vector3(6.4, y + 0.55, -76.75), Color(1.0, 0.50, 0.18), 1.4, 3.6)
	after("red_bianca", _smoke(Vector3(6.55, y + 4.45, -77.35)))
	# Naomi: the photographs
	var ph := put("polaroids", Vector3(4.9, y + 1.42, Z0 + 0.22), 90, {"flat": true, "size": 1.5})
	after("red_naomi", ph)
	_lamp_after("red_naomi", Vector3(0.75, y + 1.35, -75.3), Color(1.0, 0.68, 0.36), 1.1, 4.5)
	Build.use("gramophone", Vector3(2.35, y + 1.3, -77.6), "Wind the gramophone", func() -> void: Game.moments.gramophone(), 2.0, func() -> bool: return has("red_scarlett"))
	Build.use("red_list", Vector3(4.4, y + 0.76, -74.8), "The open book on the table", func() -> void: Game.moments.red_list(), 2.0)
	mark("red_gram", Vector3(3.15, y, -76.75), 200, "idle-subtle", Vector3(0.9, 0, 0.75))
	mark("red_wall", Vector3(4.55, y, -76.9), 150, "idle-subtle", Vector3(-1.0, 0, 0.7))
	mark("red_table", Vector3(4.0, y, -74.0), 160, "idle-a", Vector3(-1.2, 0, 0.1))
	mark("red_stove", Vector3(5.75, y, -76.4), 205, "idle-listening", Vector3(-1.1, 0, 0.55))
	mark("red_seat", Vector3(5.52, y, -74.95), 90, "sitting-idle", Vector3(-1.95, 0, 0.02), {"down": 0.05, "seat": 0.48})
	mark("red_floor", Vector3(3.2, y, -75.95), 180, "dance-simple", Vector3(0.0, 0, 1.0))
	node("red_in", Vector3(3.8, y, -73.6), "red_step")
	node("red_mid", Vector3(3.15, y, -75.9), "red_in")

func _smoke(at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 5.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.2, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0.10, 0.05, 0.02)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var c := CurveTexture.new()
	var k := Curve.new()
	k.add_point(Vector2(0, 0.25))
	k.add_point(Vector2(1, 1.0))
	c.curve = k
	pm.scale_curve = c
	var a := GradientTexture1D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.0))
	gr.set_color(1, Color(1, 1, 1, 0.0))
	gr.add_point(0.12, Color(1, 1, 1, 0.9))
	a.gradient = gr
	pm.color_ramp = a
	p.process_material = pm
	p.draw_pass_1 = _puff(1.7, Color(0.86, 0.86, 0.88, 0.16))
	p.position = at
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	add_child(p)
	return p

func _puff(size: float, c: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.albedo_texture = soft()
	m.proximity_fade_enabled = true
	m.disable_receive_shadows = true
	q.material = m
	return q

func _old_yard() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 61
	# flat stones to the door, and up the slope from the path
	for i in 15:
		var t := i / 14.0
		var x := lerpf(5.9, 3.8, smoothstep(0.25, 0.9, t)) + r.randf_range(-0.12, 0.12)
		var z := lerpf(-62.8, -71.2, t)
		_slab(x, z, r.randf_range(0.75, 1.05), r.randf_range(0.5, 0.62), r.randf() * 0.5 - 0.25)
	for q: Array in [[-1.1, -66.0, 4], [1.35, -65.75, -3], [8.85, -68.1, 54], [10.33, -70.2, 57]]:      # the wall of the yard, with a gap to come in by
		_old_wall(q[0], q[1], q[2], 2.5, 0.16)
	put("well", g(9.4, -71.9, -0.10), 35, {"slim": 0.72})
	put("claymugs", g(8.35, -72.6), 60, {"flat": true, "size": 0.7})
	put("ivy", Vector3(6.75, RY + 0.88, Z1 + 0.30), 0, {"flat": true, "size": 1.7})
	put("ivy", Vector3(X0 - 0.42, RY + 1.05, -77.3), -90, {"flat": true, "size": 1.6})
	put("ivy", Vector3(X1 + 0.40, RY + 0.95, -74.0), 90, {"flat": true, "size": 1.7})
	swing = put("benchswing", g(-0.2, -69.6, -0.04), 0, {"slim": 0.7})
	put("barrel", Vector3(X1 + 0.75, 13.88, -73.4), 0, {"size": 0.85})
	put("frangipani", g(11.6, -76.6), 40, {"flat": true})
	# the beds: bare earth and long grass, until Freya
	var soil := Mats.wild("Ground054", 1.6, Color(0.42, 0.32, 0.25))
	for b: Array in [[0.4, -71.55], [6.9, -69.2]]:
		var p := g(b[0], b[1])
		box(p + Vector3(-1.25, -0.2, -0.55), p + Vector3(1.25, 0.09, 0.55), soil, false)
		for e: Array in [[Vector3(-1.36, -0.2, -0.66), Vector3(1.36, 0.15, -0.55)], [Vector3(-1.36, -0.2, 0.55), Vector3(1.36, 0.15, 0.66)], [Vector3(-1.36, -0.2, -0.55), Vector3(-1.25, 0.15, 0.55)], [Vector3(1.25, -0.2, -0.55), Vector3(1.36, 0.15, 0.55)]]:
			box(p + e[0], p + e[1], rubble, false)
		col(p + Vector3(0, 0, 0), Vector3(2.7, 0.3, 1.3))
		for k in 6:
			var at := p + Vector3(-1.0 + k * 0.4, 0.07, r.randf_range(-0.3, 0.3))
			before("red_freya", put("tropgrass", at, r.randf() * 360.0, {"flat": true, "only": ["Grass tall high_"], "size": 0.6}))
		for k in 4:
			var kind: String = [["Tomato_Plants", "Carrot_Plants", "Onion_Plants", "Pumpkin_Plants"], ["Onion_Plants", "Tomato_Plants", "Peas_Plants", "Carrot_Plants"]][0 if b[0] < 3.0 else 1][k]
			after("red_freya", put("crops", p + Vector3(-0.92 + k * 0.62, 0.07, 0), 90.0 * k, {"flat": true, "only": [kind], "size": 0.72}))
	after("red_freya", put("wateringcan", g(2.3, -71.0), 40, {"flat": true}))
	# Marisol: flowers by the door
	after("red_marisol", put("geraniums", Vector3(2.55, 13.92, Z1 + 0.72), 0, {"flat": true, "only": ["Pots_1", "Geranium_02"], "size": 0.95}))
	after("red_marisol", put("geraniums", Vector3(5.0, 13.92, Z1 + 0.72), 60, {"flat": true, "only": ["Pots_2", "Geranium_01"], "size": 0.95}))
	after("red_marisol", put("geraniums", Vector3(5.75, 13.92, Z1 + 0.62), 200, {"flat": true, "only": ["Pots_5", "Geranium_04"], "size": 0.75}))
	# everybody: lights from the house to the frangipani
	_lamp_after("red_all", Vector3(3.8, RY + 2.6, -69.0), WARM, 1.8, 9.0)
	_lamp_after("red_all", Vector3(8.0, RY + 2.4, -70.5), WARM, 1.2, 7.0)
	for q: Array in [[Vector3(0.0, TOP - 0.1, Z1 + 0.5), Vector3(-0.9, RY + 2.6, -66.4)], [Vector3(-0.9, RY + 2.6, -66.4), Vector3(8.2, RY + 2.6, -66.5)], [Vector3(8.2, RY + 2.6, -66.5), Vector3(7.5, TOP - 0.1, Z1 + 0.5)]]:
		after("red_all", _lights(q[0], q[1]))
	for q: Vector2 in [Vector2(-0.9, -66.4), Vector2(8.2, -66.5)]:
		after("red_all", cyl(g(q.x, q.y, -0.3), 0.045, RY + 2.95 - w.height(q.x, q.y), old, false))
	lantern_at(g(3.0, -66.6), 20, 0.42, 0.9, 5.0)
	lantern_at(g(6.8, -64.6), 60, 0.36, 0.7, 4.5)
	mark("red_step", Vector3(3.8, 13.99, -70.9), 180, "idle-subtle", Vector3(0.5, 0, 1.25))
	mark("red_shutter", g(1.9, -71.3), 200, "idle-a", Vector3(0.85, 0, 0.95))
	mark("red_well", g(8.0, -70.6), 215, "idle-subtle", Vector3(-1.1, 0, 0.75))
	mark("red_yard", g(4.0, -68.6), 170, "idle-subtle", Vector3(0.4, 0, 1.2))
	node("red_step", Vector3(3.8, 13.99, -70.8), "red_gap")
	node("red_gap", g(5.2, -66.0), "redhouse")
	sit("swing_red", g(-0.2, -69.52, 0.44), 180, "Lucía's swing")

## String lights in one node, so they can come on later.
func _lights(a: Vector3, b: Vector3) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var m: StandardMaterial3D = Mats.lamp(Color(1.0, 0.74, 0.40), 6.0).duplicate()
	w.glows.append([m, 6.0, false])
	var pts := sagging(a, b, 0.45, 20)
	var wire := rope(pts, 0.006, Mats.flat(Color(0.03, 0.03, 0.035), 0.6))
	wire.reparent(root)
	var n := int(a.distance_to(b) / 0.55)
	var s := SphereMesh.new()
	s.radius = 0.028
	s.height = 0.07
	s.radial_segments = 10
	s.rings = 5
	s.material = m
	for i in n:
		var t := (i + 0.5) / n
		var b_ := MeshInstance3D.new()
		b_.mesh = s
		b_.position = a.lerp(b, t) - Vector3(0, 4.0 * t * (1.0 - t) * 0.45 + 0.04, 0)
		b_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_.visibility_range_end = 90.0
		root.add_child(b_)
	return root

## A flat stone let into the ground, lying as it lies.
func _slab(x: float, z: float, a: float, b: float, yaw: float) -> void:
	var t := w.on_slope(x, z, yaw, 1.0, 0.0)
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.52
	c.height = 0.12
	c.radial_segments = 7 + int(absf(x * 7.0)) % 3
	c.rings = 0
	c.material = paving
	mi.mesh = c
	mi.transform = Transform3D(t.basis * Basis.from_scale(Vector3(a, 1, b)), t.origin + Vector3(0, -0.02, 0))
	mi.visibility_range_end = 70.0
	add_child(mi)

# ------------------------------------------------------------------ the hot spring in the west
func _spring() -> void:
	var b := w.spot("spring")
	var s := World.SPRING
	w.still(Vector2(12.4, 9.6), Vector3(b.x, s, b.z), {"tint": Color(0.05, 0.42, 0.42), "murk": 0.30, "choppy": 0.03})
	var r := RandomNumberGenerator.new()
	r.seed = 36
	var big := []
	var small := []
	for i in 30:                                 # rocks round the rim: high in the north, low in the west where the view is, none at the deck
		var a := TAU * i / 30.0 + r.randf_range(-0.07, 0.07)
		var dir := Vector2(cos(a), sin(a))
		if dir.x > 0.72:
			continue
		var at := Vector2(b.x + dir.x * 5.9, b.z + dir.y * 4.75)
		var low := dir.x < -0.55
		var k := r.randf_range(0.16, 0.24) if low else r.randf_range(0.28, 0.50) * (1.35 if dir.y < -0.4 else 1.0)
		(small if low or i % 3 else big).append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k * 1.2, k, k * 1.2)), Vector3(at.x, w.height(at.x, at.y) - 0.30 * k, at.y)))
	w.place_rocks("rock1", 3.4, big)
	w.place_rocks("rock3", 2.8, small)
	var stones := []
	for i in 9:                                    # and some under water
		var a := r.randf() * TAU
		var k := r.randf_range(0.08, 0.16)
		stones.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * k), Vector3(b.x + cos(a) * 3.9, w.height(b.x + cos(a) * 3.9, b.z + sin(a) * 2.9) - 0.05, b.z + sin(a) * 2.9)))
	w.place_rocks("rock3", 2.8, stones)
	var y := s + 0.14
	var ex := b.x + 4.6                          # the edge you sit on
	deck(ex, b.z - 2.6, ex + 4.6, b.z + 2.6, y, wood)
	col(Vector3(ex + 4.85, y - 0.12, b.z), Vector3(0.7, 0.2, 5.0), Basis(Vector3.BACK, -0.12))
	# a screen of bamboo canes behind it, two benches' worth of towels, a rail to hang them on
	var cane := Mats.pbr("Wood066", 0.8, Color(0.70, 0.55, 0.30), {"paint": 1})
	for i in 34:
		var x := ex + 0.5 + i * 0.105
		cyl(Vector3(x, y - 0.3, b.z - 2.52), 0.042, 1.75 + 0.10 * sin(i * 1.7) + 0.05 * (i % 3), cane, false)
	for h: float in [0.45, 1.15]:
		box(Vector3(ex + 0.42, y + h, b.z - 2.48), Vector3(ex + 4.1, y + h + 0.04, b.z - 2.44), hemp, false)
	col(Vector3(ex + 2.3, y + 0.8, b.z - 2.52), Vector3(3.7, 1.7, 0.14))
	box(Vector3(ex + 1.2, y + 0.40, b.z - 2.36), Vector3(ex + 3.6, y + 0.46, b.z - 1.96), wood)
	for x: float in [1.35, 3.40]:
		box(Vector3(ex + x, y, b.z - 2.32), Vector3(ex + x + 0.07, y + 0.40, b.z - 2.0), old, false)
	put("towelfolded", Vector3(ex + 1.6, y + 0.46, b.z - 2.16), 88, {"flat": true, "size": 0.42})
	put("towelfolded", Vector3(ex + 1.6, y + 0.565, b.z - 2.16), 96, {"flat": true, "size": 0.40})
	put("candles", Vector3(ex + 3.25, y + 0.46, b.z - 2.18), 0, {"flat": true, "size": 0.30})
	put("bathset", Vector3(ex + 2.5, y + 0.46, b.z - 2.18), 0, {"flat": true, "size": 0.36})
	put("tray", Vector3(ex + 0.65, y, b.z + 1.75), 80, {"flat": true})
	put("cocktails", Vector3(ex + 0.62, y + 0.02, b.z + 1.70), 0, {"only": ["Highball"], "size": 0.15, "flat": true})
	put("flipflops", Vector3(ex + 3.6, y, b.z + 0.9), 80, {"flat": true})
	put("basket", Vector3(ex + 4.0, y, b.z - 1.8), 30, {"flat": true, "size": 0.40})
	lantern_at(Vector3(ex + 0.35, y, b.z + 2.25), 20, 0.42, 0.9, 5.0)
	lantern_at(Vector3(ex + 0.35, y, b.z - 2.15), 60, 0.36, 0.8, 4.5)
	for q: Vector2 in [Vector2(-3.2, -5.6), Vector2(-1.0, 5.7), Vector2(3.0, 5.8), Vector2(2.6, -5.9)]:
		lantern_at(g(b.x + q.x, b.z + q.y), q.x * 40.0, 0.34, 0.7, 4.0)
	torch(ex + 4.4, b.z - 3.6, 1.7)
	torch(ex + 4.4, b.z + 3.6, 1.7)
	for q: Vector2 in [Vector2(-2.6, 1.2), Vector2(0.4, -1.6), Vector2(2.6, 1.3)]:      # light from below, as if the water had its own
		w.lamp(Vector3(b.x + q.x, s - 0.35, b.z + q.y), Color(0.42, 0.85, 0.80), 0.9, 6.5, {"fog": 0.0})
	for q: Array in [["taro", -2.0, -6.4, 1.3], ["fern", 0.4, -6.2, 1.2], ["taro", 1.6, 6.3, 1.2], ["fern", -3.6, 5.9, 1.1], ["ixora", 4.6, 5.6, 1.1], ["fern", 5.6, -5.4, 1.2], ["monstera_wild", 7.4, -5.6, 1.0], ["goldflower", 3.6, 5.0, 0.42], ["goldflower", -0.4, 5.4, 0.40]]:
		put(q[0], g(b.x + q[1], b.z + q[2], -0.03), q[1] * 77.0, {"flat": true, "size": Props.sizes()[q[0]] * q[3] if q[0] != "goldflower" else q[3]})
	var steam := GPUParticles3D.new()
	steam.amount = 70
	steam.lifetime = 6.0
	steam.preprocess = 5.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.6, 0.02, 3.4)
	pm.direction = Vector3(0.1, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.10
	pm.initial_velocity_max = 0.34
	pm.gravity = Vector3(0.02, 0.02, 0.0)
	pm.scale_min = 0.7
	pm.scale_max = 1.8
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.0))
	gr.set_color(1, Color(1, 1, 1, 0.0))
	gr.add_point(0.35, Color(1, 1, 1, 1.0))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	steam.process_material = pm
	steam.draw_pass_1 = _puff(1.5, Color(0.95, 0.98, 1.0, 0.10))
	steam.position = Vector3(b.x, s + 0.1, b.z)
	steam.visibility_aabb = AABB(Vector3(-7, -1, -6), Vector3(14, 6, 12))
	add_child(steam)
	var sw := {"wear": "swim"}
	mark("spring_rim", Vector3(ex + 0.20, y + 0.012, b.z - 0.5), 90, "sit-rim", Vector3(0.10, 0, 0.95), sw.merged({"seat": 0.85}))
	mark("spring_rim_you", Vector3(ex + 0.20, y + 0.012, b.z + 0.5), 90, "sit-rim", Vector3.INF, sw)
	mark("spring_arms", Vector3(ex + 0.05, y, b.z + 0.9), -90, "edge-arms", Vector3(1.05, 0, 0.12), sw.merged({"seat": 1.12}))
	mark("spring_stand", g(b.x + 2.2, b.z - 0.2), 90, "water-stand", Vector3(-0.35, 0, 1.15), sw)
	mark("spring_west", g(b.x - 1.6, b.z + 0.4), 60, "water-stand", Vector3(1.1, 0, 0.55), sw)
	node("spring_deck", Vector3(ex + 3.2, y, b.z), "spring")
	sit("spring", Vector3(ex + 0.20, y + 0.06, b.z + 0.55), 90, "The hot spring")

# ------------------------------------------------------------------ the kitchen garden
func _orchard() -> void:
	var b := w.spot("orchard")
	var soil := Mats.wild("Ground054", 1.6, Color(0.42, 0.32, 0.25))
	var beds := [[1.6, 4.6, "Tomato_Plants"], [4.9, 4.6, "Carrot_Plants"], [1.6, 2.4, "Onion_Plants"], [4.9, 2.4, "Pumpkin_Plants"]]
	for q: Array in beds:                       # raised beds of old boards
		var p := g(b.x + q[0], b.z + q[1])
		box(p + Vector3(-1.3, -0.2, -0.6), p + Vector3(1.3, 0.24, 0.6), soil, false)
		for e: Array in [[Vector3(-1.36, -0.2, -0.65), Vector3(1.36, 0.30, -0.60)], [Vector3(-1.36, -0.2, 0.60), Vector3(1.36, 0.30, 0.65)], [Vector3(-1.36, -0.2, -0.60), Vector3(-1.31, 0.30, 0.60)], [Vector3(1.31, -0.2, -0.60), Vector3(1.36, 0.30, 0.60)]]:
			box(p + e[0], p + e[1], old, false)
		col(p + Vector3(0, 0.05, 0), Vector3(2.72, 0.5, 1.3))
		for k in 3:
			put("crops", p + Vector3(-0.85 + k * 0.85, 0.22, 0), 90.0 * k + q[0] * 30.0, {"flat": true, "only": [q[2]], "size": 0.95})
	for q: Vector3 in [Vector3(-4.6, 5.0, 3.5), Vector3(7.4, -0.8, 3.2), Vector3(-1.2, 6.9, 3.0), Vector3(7.6, 5.8, 3.4), Vector3(-6.0, -4.4, 3.1)]:
		put("lemontree", g(b.x + q.x, b.z + q.y, -0.04), q.x * 61.0, {"flat": true, "size": q.z, "far": 160.0})
		col(g(b.x + q.x, b.z + q.y, 0.8), Vector3(0.3, 1.8, 0.3))
	for q: Vector2 in [Vector2(-4.0, 4.3), Vector2(-5.2, 5.6), Vector2(7.9, -1.6)]:
		put("lemons", g(b.x + q.x, b.z + q.y, -0.01), q.x * 50.0, {"flat": true, "size": 0.26})
	put("wheelbarrow", g(b.x - 1.3, b.z + 3.6), 215, {"slim": 0.7})
	put("wateringcan", g(b.x + 3.25, b.z + 3.5), 100, {"flat": true})
	put("basket", g(b.x - 3.4, b.z + 5.3), 20, {"flat": true, "size": 0.46})
	put("lemons", g(b.x - 3.4, b.z + 5.3, 0.13), 20, {"flat": true, "size": 0.26})
	put("claypots", g(b.x + 4.7, b.z - 0.2), 12, {"flat": true})
	# the herb table: boards on two crates
	var t := g(b.x + 1.5, b.z + 0.1)
	for x: float in [-0.75, 0.75]:
		put("pearcrate", t + Vector3(x, 0, 0), 90, {"size": 0.6, "flat": true})
		put("pearcrate", t + Vector3(x, 0.38, 0), 84, {"size": 0.6, "flat": true})
	box(t + Vector3(-1.2, 0.74, -0.30), t + Vector3(1.2, 0.78, 0.30), old, false)
	col(t + Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 0.6))
	for i in 4:
		put("basil", t + Vector3(-0.9 + i * 0.33, 0.78, 0.04 * (i % 2)), i * 80.0, {"flat": true, "size": 0.26 + 0.03 * (i % 2)})
	put("claypots", t + Vector3(0.62, 0.78, 0.0), 0, {"flat": true, "only": ["small-stacked", "round_4"], "size": 0.62})
	# two hives in the corner
	for i in 2:
		var h := g(b.x + 5.6 + i * 1.15, b.z + 7.4)
		var c: Material = Mats.pbr("Planks012", 0.9, [Color(0.95, 0.88, 0.62), Color(0.62, 0.80, 0.82)][i], {"paint": 1})
		for k in 3:
			box(h + Vector3(-0.25, 0.28 + k * 0.23, -0.21), h + Vector3(0.25, 0.50 + k * 0.23, 0.21), c, false)
		box(h + Vector3(-0.30, 0.97, -0.26), h + Vector3(0.30, 1.03, 0.26), Mats.pbr("Metal012", 0.8, Color(0.75, 0.76, 0.78)), false)
		box(h + Vector3(-0.27, 0.24, -0.23), h + Vector3(0.27, 0.28, 0.30), old, false)
		box(h + Vector3(-0.10, 0.285, 0.208), h + Vector3(0.10, 0.305, 0.214), Mats.flat(Color(0.03, 0.02, 0.02), 0.9), false)
		for q: Vector2 in [Vector2(-0.2, -0.16), Vector2(0.2, -0.16), Vector2(-0.2, 0.16), Vector2(0.2, 0.16)]:
			box(h + Vector3(q.x - 0.03, -0.2, q.y - 0.03), h + Vector3(q.x + 0.03, 0.24, q.y + 0.03), old, false)
		col(h + Vector3(0, 0.5, 0), Vector3(0.6, 1.1, 0.5))
	for i in 7:
		put("ixora" if i % 2 else "goldflower", g(b.x - 7.0 + i * 0.95, b.z + 7.6 + 0.3 * (i % 2), -0.02), i * 70.0, {"flat": true, "size": 1.15 if i % 2 else 0.42})
	put("bench", g(b.x - 6.6, b.z + 2.6), 90, {"tall": 0.90})
	sit("orchard", g(b.x - 6.45, b.z + 2.6, 0.46), -90, "The kitchen garden")
	lantern_at(g(b.x - 6.5, b.z + 3.9), 0, 0.40, 0.8, 4.5)
	mark("orchard", g(b.x + 0.2, b.z + 1.5), 215, "idle-subtle", Vector3(-1.0, 0, 0.8))
	node("orchard_in", g(b.x - 0.6, b.z + 1.0), "orchard")

# ------------------------------------------------------------------ the beaches
func _east_beach() -> void:
	var b := w.spot("wreck")
	var t := put("fishingboat", g(b.x, b.z, -0.30), 24, {"slim": 0.7, "size": 5.2, "far": 200.0})
	t.basis = t.basis * Basis(Vector3.BACK, 0.30) * Basis(Vector3.RIGHT, -0.10)
	put("ropecoil", g(b.x - 2.9, b.z - 1.0, -0.02), 0, {"flat": true})
	put("lobsterpot", g(b.x + 2.9, b.z - 2.2, -0.05), 30, {"flat": true})
	put("log", g(b.x - 3.6, b.z - 3.4, -0.09), 24, {"size": 1.45})
	put("firepit", g(b.x - 5.6, b.z - 1.2, 0.0), 40, {"size": 0.95, "slim": 0.6})
	fire(g(b.x - 5.6, b.z - 1.2, 0.08), 0.85)
	put("mossylog", g(b.x - 7.4, b.z - 2.6, -0.08), -30, {"size": 1.7, "slim": 0.7})
	lantern_at(g(b.x - 2.6, b.z - 2.7), 0, 0.40, 0.8, 5.0)
	sit("boat", g(b.x - 3.72, b.z - 3.22, 0.33), 200, "The boat on the east beach")
	mark("wreck", g(b.x - 4.2, b.z - 0.4), 150, "idle-subtle", Vector3(-1.0, 0, 0.8))
	Build.use("boat_name", g(b.x, b.z, 0.7), "Look at the old boat", func() -> void: Game.moments.boat(), 2.9)

func _sand() -> void:
	# the lookout on stilts between the bonfire and the surf shack
	var t := g(51.0, 78.0, -0.25)
	put("lifeguard", t, 0, {"flat": true, "size": 6.4, "far": 260.0})
	col(t + Vector3(0, 1.35, -0.4), Vector3(4.0, 2.6, 4.0))
	# deck chairs by twos, with something cold between them
	for q: Array in [[-25.5, 75.6, 200.0], [-1.0, 76.0, 170.0], [70.5, 72.0, 195.0]]:
		var c := g(q[0], q[1])
		var a := deg_to_rad(q[2])
		var side := Vector3(cos(a), 0, -sin(a))
		for s: float in [-1.0, 1.0]:
			var p := c + side * 0.75 * s
			put("beachchair", g(p.x, p.z, -0.02), q[2] + 180.0 + 8.0 * s, {"slim": 0.7})
		put("coconutdrink", g(c.x + side.x * 0.12, c.z, 0.0), 0, {"flat": true})
		put("coconutdrink", g(c.x - side.x * 0.14, c.z - 0.12, 0.0), 130, {"flat": true})
		var back := Vector3(sin(a), 0, cos(a)) * -0.9
		put("parasol", g(c.x + back.x, c.z + back.z, -0.05), q[2], {"slim": 0.12, "size": 2.5})
		var at := c + side * 0.75
		sit("chair%d" % int(q[0] + 100.0), g(at.x, at.z, 0.34), q[2] + 8.0, "The deck chairs")
	# where the boats are pulled up, east of the dock
	var f := Vector2(-60.0, 73.0)
	put("fishingboat", g(f.x, f.y, -0.12), 62, {"slim": 0.75, "size": 4.6})
	put("rowboat", g(f.x + 5.2, f.y - 1.5, -0.15), 100, {})
	for q: Vector2 in [Vector2(-2.6, 2.2), Vector2(2.6, 1.9)]:
		put("lobsterpot", g(f.x + q.x, f.y + q.y, -0.02), q.x * 50.0, {"flat": true})
	put("lobsterpot", g(f.x + 2.7, f.y + 1.9, 0.45), 20, {"flat": true, "size": 0.74})
	put("ropecoil", g(f.x + 1.7, f.y + 2.7, 0.0), 0, {"flat": true})
	put("barrel", g(f.x + 3.4, f.y + 2.8, -0.05), 0, {"size": 0.85})
	put("anchor", g(f.x - 4.4, f.y - 0.6, -0.25), 130, {"slim": 0.5})
	for i in 5:                                 # nets on a line to dry
		var p0 := g(f.x - 3.0 + i * 1.6, f.y - 4.2, -0.3)
		cyl(p0, 0.045, 2.25, old, i % 2 == 0)
	rope(sagging(g(f.x - 3.0, f.y - 4.2, 1.85), g(f.x + 3.4, f.y - 4.2, 1.85), 0.10), 0.012, hemp)
	_net(g(f.x - 2.9, f.y - 4.2, 1.82), g(f.x + 1.6, f.y - 4.2, 1.80))
	# a fire bowl beside the bar
	var gr := g(-29.4, 66.0)
	put("grill", gr, 0, {"slim": 0.8, "size": 0.95})
	fire(gr + Vector3(0, 0.20, 0), 0.42)
	put("firewood", g(-28.0, 64.8, -0.02), 60, {"size": 0.7})
	put("pouf", g(-30.6, 67.2), 0, {"size": 0.5})
	put("log", g(-28.4, 67.4, -0.05), 40, {"size": 1.3})
	# buoys that mark the bay
	for q: Vector3 in [Vector3(26, 0, 158), Vector3(-48, 0, 152), Vector3(92, 0, 140)]:
		var by := afloat("buoy", q, {"sink": 0.75, "calm": 1.5})
		for mi: MeshInstance3D in by.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 500.0
		w.halo(q + Vector3(0, 2.4, 0), 2.6, Color(1.0, 0.25, 0.15), 0.35, true)
	# the swing between the bar and the beach
	put("benchswing", g(-21.0, 70.4, -0.06), 0, {"slim": 0.7})
	sit("swing_beach", g(-21.0, 70.48, 0.44), 180, "The swing on the beach")
	var sk := g(-6.0, 80.6)
	Build.use("skip_beach", sk + Vector3(0, 0.25, 0), "Skip stones", func() -> void: Game.moments.skip(0.0), 2.2)
	put("beachstones", sk - Vector3(0, 0.02, 0), 40, {"flat": true, "only": ["rock_005", "rock_006", "rock_010", "rock_013", "rock_014"], "size": 0.42})
	# what lies about
	for q: Array in [["starfish", 3.0, 79.6, 0.22], ["shell1", -34.0, 80.5, 0.2], ["coconut", -14.0, 66.5, 0.0], ["coconut", -13.4, 66.9, 0.0], ["coconut", 45.5, 65.0, 0.0], ["volleyball", 37.0, 77.5, 0.0]]:
		put(q[0], g(q[1], q[2], -0.03), q[1] * 37.0, {"flat": true} if q[3] == 0.0 else {"flat": true, "size": q[3]})

	for q: Vector3 in [Vector3(-46, 78.0, 40), Vector3(22, 79.0, 10), Vector3(80, 79.5, 75), Vector3(92.4, 77.6, 70), Vector3(101.8, 72.0, 10)]:
		lay("driftwood", q.x, q.y, q.z, {"flat": true, "size": [1.7, 1.3, 1.6, 1.2, 1.5][int(absf(q.x)) % 5]}, 0.10)

## A fishing net hung up: thin lines that sag.
func _net(a: Vector3, b: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var n := 34
	var m := 11
	var at := func(i: int, k: int) -> Vector3:
		var t := float(i) / n
		var p := a.lerp(b, t)
		return p + Vector3(sin(k * 0.9 + i * 0.25) * 0.05 * k / m, -k * 0.125 - 0.07 * sin(t * PI * 3.0) * k / m, sin(i * 0.7) * 0.05 * (k + 1.0) / m)
	for k in m + 1:
		for i in n:
			if (i + k) % 2 == 0 and k < m:
				st.add_vertex(at.call(i, k))
				st.add_vertex(at.call(i + 1, k + 1))
			elif k < m:
				st.add_vertex(at.call(i + 1, k))
				st.add_vertex(at.call(i, k + 1))
	var g_ := MeshInstance3D.new()
	g_.mesh = st.commit()
	g_.material_override = Mats.flat(Color(0.30, 0.42, 0.40), 0.95)
	g_.visibility_range_end = 45.0
	add_child(g_)

# ------------------------------------------------------------------ the lagoon, west side
func _lagoon_side() -> void:
	var y := 10.50
	deck(-75.6, -72.6, -68.6, -69.4, y, wood)
	box(Vector3(-76.1, 10.1, -71.9), Vector3(-75.62, 10.40, -70.1), old, false)
	col(Vector3(-75.95, y - 0.17, -71.0), Vector3(1.1, 0.2, 2.6), Basis(Vector3.BACK, 0.22))
	for q: Array in [[-69.2, -69.9, 0.42], [-69.2, -72.1, 0.36], [-75.1, -72.15, 0.36]]:
		lantern_at(Vector3(q[0], y, q[1]), q[0] * 30.0, q[2], 1.0, 6.0)
	put("cushions", Vector3(-71.4, y - 0.01, -72.0), 20, {"only": ["pillow 1"], "size": 0.62, "flat": true})
	put("cushions", Vector3(-70.7, y - 0.01, -72.1), 75, {"only": ["pillow 2"], "size": 0.62, "flat": true})
	towel(Vector3(-72.6, y + 0.008, -71.7), 12, Color(0.24, 0.52, 0.52), Color(0.95, 0.91, 0.82), Vector2(1.25, 0.95))
	put("openbook", Vector3(-71.0, y, -71.4), 40, {"flat": true, "size": 0.28, "only": ["Book_Opened"]})
	Build.use("skip_lagoon", Vector3(-69.0, y + 0.3, -71.6), "Skip stones", func() -> void: Game.moments.skip(9.55), 1.6)
	put("beachstones", Vector3(-69.15, y, -71.6), 0, {"flat": true, "only": ["rock_005", "rock_006", "rock_010", "rock_013", "rock_014"], "size": 0.42})
	sit("lagoon", Vector3(-68.85, y + 0.03, -70.7), -90, "The deck by the lagoon", 1.6)
	node("lagoon_deck", Vector3(-73.0, y, -70.8), "lagoon_d2")
	node("lagoon_d2", g(-77.4, -70.0), "lagoon_w")
	mark("lagoon_deck", Vector3(-71.0, y, -70.6), -90, "idle-subtle", Vector3(1.1, 0, 0.6))
	# paper lanterns in the trees round the water
	var b := w.spot("lagoon")
	for a: float in [22.0, 50.0, 76.0, 122.0, 148.0]:
		var p := Vector2(b.x, b.z) + Vector2.from_angle(deg_to_rad(a)) * 20.5
		var at := g(p.x, p.y)
		cyl(at - Vector3(0, 0.3, 0), 0.04, 2.5, old, true)
		box(at + Vector3(-0.02, 2.12, -0.02), at + Vector3(0.42, 2.16, 0.02), old, false)
		put("stormlamp", at + Vector3(0.36, 1.74, 0), a, {"flat": true, "size": 0.38})
		w.lamp(at + Vector3(0.36, 1.85, 0), Color(1.0, 0.66, 0.34), 1.5, 8.0, {"fire": true, "far": 70.0})
		w.halo(at + Vector3(0.36, 1.90, 0), 1.0, Color(1.0, 0.60, 0.26), 0.34, true)

# ------------------------------------------------------------------ the lighthouse and the cliff
func _on_the_hill() -> void:
	var b := w.spot("lighthouse")
	put("anchor", g(b.x + 9.5, b.z + 5.6, -0.10), 40, {"slim": 0.6})
	put("fishingboat", g(b.x + 5.6, b.z - 4.9, 0.08), 100, {"slim": 0.75, "size": 4.2})
	for s: float in [-1.0, 1.0]:                 # on two blocks, ready for a keeper
		box(g(b.x + 5.6 - 0.7, b.z - 4.9 + s * 1.1 - 0.1, -0.2), g(b.x + 5.6 + 0.7, b.z - 4.9 + s * 1.1 + 0.1, 0.13), old, false)
	put("barrel", g(b.x + 7.7, b.z - 6.6, -0.02), 0)
	put("ropecoil", g(b.x + 7.6, b.z - 4.6, 0.0), 0, {"flat": true})
	put("lobsterpot", g(b.x + 7.6, b.z - 7.7, 0.0), 70, {"flat": true})
	for q: Array in [[-6.4, 6.2, 40.0], [-8.0, 4.0, 65.0], [4.9, 7.85, 8.0], [7.4, 7.85, -10.0]]:
		_old_wall(b.x + q[0], b.z + q[1], q[2], 2.4, 0.18)
	for i in 9:                                  # white stones along the way to the door
		var t := i / 8.0
		put("beachstones", g(lerpf(113.5, 125.5, t), lerpf(-83.4, -87.6, t) + 1.15 * (1 if i % 2 else -1), -0.02), i * 40.0, {"flat": true, "only": ["rock_0%02d_" % (i + 6)], "size": 0.42})
	for q: Array in [["ixora", 5.2, 7.2, 1.1], ["goldflower", 4.3, 7.0, 0.42], ["goldflower", 7.6, 7.2, 0.40], ["ixora", -5.4, 7.6, 1.2], ["goldflower", 11.0, 7.0, 0.42], ["taro", -7.6, 5.6, 1.1]]:
		put(q[0], g(b.x + q[1], b.z + q[2], -0.02), q[1] * 60.0, {"flat": true, "size": q[3]})
	# the bell of the house, on a post
	var p := g(b.x + 8.6, b.z - 1.2)
	cyl(p - Vector3(0, 0.3, 0), 0.07, 2.4, old)
	put("shipbell", p + Vector3(0.24, 1.50, 0), 90, {"flat": true, "size": 0.46})
	Build.use("bell", p + Vector3(0.2, 1.6, 0), "Ring the bell", func() -> void: Game.moments.bell(), 2.0)
	sit("lighthouse", g(b.x + 6.4, b.z + 4.9, 0.46), 50, "The lighthouse bench")
	# the cliff: a frame of driftwood with things that ring in the wind, and a pile of flat stones
	var c := w.spot("cliff")
	var a := g(c.x + 4.6, c.z - 2.3, -0.3)
	var d := g(c.x + 4.6, c.z - 4.2, -0.3)
	cyl(a, 0.055, 2.6, old)
	cyl(d, 0.055, 2.6, old)
	var beam := cyl(Vector3(a.x, 0, a.z), 0.05, 2.5, old, false)
	beam.rotation.x = PI * 0.5
	beam.position = (a + d) * 0.5 + Vector3(0, 2.55, 0)
	var posts: Array[Vector3] = []                 # a rope before the edge
	for i in 8:
		var z := c.z - 9.6 + i * 2.6
		var x := c.x + 10.6 - 0.035 * (z - c.z) * (z - c.z) * 0.6
		var at := g(x, z, -0.35)
		cyl(at, 0.06, 1.32, old, true, 0.05)
		posts.append(at + Vector3(0, 1.20, 0))
	for i in 7:
		rope(sagging(posts[i], posts[i + 1], 0.14), 0.016, hemp)
		rope(sagging(posts[i] - Vector3(0, 0.42, 0), posts[i + 1] - Vector3(0, 0.42, 0), 0.12), 0.013, hemp)
		var m := (posts[i] + posts[i + 1]) * 0.5
		var v := posts[i + 1] - posts[i]
		col(m - Vector3(0, 0.1, 0), Vector3(0.12, 2.4, v.length() + 0.1), Basis(Vector3.UP, atan2(v.x, v.z)))
	var brass := Mats.flat(Color(0.80, 0.64, 0.36), 0.3, 0.85)
	for i in 7:
		var z := lerpf(a.z - 0.25, d.z + 0.25, i / 6.0)
		var top := lerpf(a.y, d.y, i / 6.0) + 2.5
		var long := 0.35 + 0.09 * absf(i - 3)
		cyl(Vector3(a.x, top - 0.45, z), 0.003, 0.45, hemp, false)
		if i % 2:
			cyl(Vector3(a.x, top - 0.45 - long, z), 0.016, long, brass, false)
		else:
			put("shell1", Vector3(a.x, top - 0.62, z), i * 50.0, {"flat": true, "size": 0.13})
	var ch := AudioStreamPlayer3D.new()
	ch.stream = load("res://assets/sfx/chime_wind.ogg")
	ch.position = (a + d) * 0.5 + Vector3(0, 2.2, 0)
	ch.unit_size = 3.0
	ch.max_distance = 26.0
	ch.volume_db = -8.0
	ch.bus = "Sfx" if AudioServer.get_bus_index("Sfx") >= 0 else "Master"
	ch.finished.connect(ch.play)
	add_child(ch)
	ch.play()
	var h := 0.0
	for i in 6:                                   # seven stones, the smallest on top
		var k := 0.40 - i * 0.055
		var st := put("beachstones", g(c.x + 3.6, c.z - 5.6, h - 0.02), i * 70.0, {"flat": true, "only": ["rock_0%02d_" % [3, 9, 16, 1, 12, 14][i]], "size": k})
		st.scale.y = 0.62
		h += (st.get_meta("size") as Vector3).y * 0.62 * 0.90
	for q: Array in [["goldflower", 0.2, -3.4, 0.42], ["goldflower", 2.6, -4.8, 0.40], ["ixora", -1.0, 3.4, 1.1], ["goldflower", 5.4, 3.0, 0.42]]:
		put(q[0], g(c.x + q[1], c.z + q[2], -0.02), q[1] * 60.0, {"flat": true, "size": q[3]})
	sit("cliff", g(c.x + 1.25, c.z + 0.45, 0.46), -90, "The cliff bench")

# ------------------------------------------------------------------ along the paths
func _wayside() -> void:
	_signpost(Vector2(2.6, -32.6), [["Lagoon", Vector2(-46, -68)], ["Gazebo", Vector2(52, -30)], ["The old house", Vector2(6, -62)]])
	_signpost(Vector2(-27.8, -51.6), [["Lagoon", Vector2(-46, -68)], ["Secret cove", Vector2(-114, -114)], ["Villa", Vector2(0, -19)]])
	_signpost(Vector2(-86.2, -67.4), [["Hot spring", Vector2(-112, -36)], ["Secret cove", Vector2(-114, -114)], ["Lagoon", Vector2(-62, -78)]])
	_signpost(Vector2(84.4, -59.6), [["Lighthouse", Vector2(112, -84)], ["Cliff", Vector2(127, 9)], ["The old house", Vector2(18, -84)]])
	_signpost(Vector2(8.2, 62.4), [["Bar", Vector2(-38, 67)], ["Surf", Vector2(60, 60)], ["Villa", Vector2(12, 46)]])
	_signpost(Vector2(-99.8, 54.4), [["Reef lab", Vector2(-110, 38)], ["Dock", Vector2(-76, 72)]])
	_signpost(Vector2(-96.4, -2.6), [["Hot spring", Vector2(-112, -36)], ["Reef lab", Vector2(-110, 38)]])
	_signpost(Vector2(105.6, 41.6), [["Cliff", Vector2(127, 9)], ["Beach", Vector2(60, 60)], ["Old boat", Vector2(92, 70)]])
	# benches where the view is
	for q: Array in [["west", -100.6, -5.4, 90.0, "The west hill"], ["north", 54.0, -80.4, 180.0, "Above the trees"], ["ridge", 99.0, -13.2, 200.0, "The ridge"], ["slope", 14.4, 47.0, 180.0, "Halfway down"]]:
		var a := deg_to_rad(q[3])
		var p := g(q[1], q[2])
		lay("bench", q[1], q[2], q[3] + 180.0, {"tall": 0.90}, 0.01)
		sit(q[0], p + Vector3(-sin(a), 0, -cos(a)) * -0.12 + Vector3(0, 0.46, 0), q[3], q[4])
		lantern_at(g(q[1] + cos(a) * 1.25, q[2] - sin(a) * 1.25), 0, 0.38, 0.8, 4.5)
	# the west wall of an older garden, going back to the jungle
	for q: Array in [[-38.0, -58.5, 38.0], [-41.6, -61.4, 42.0], [-93.8, -47.4, 52.0], [-103.0, -14.0, 100.0], [22.0, -86.6, 0.0], [34.0, -88.0, 4.0]]:
		_old_wall(q[0], q[1], q[2], 2.4, 0.26, 80.0)

## An old wall of field stones, `long` metres, that follows the ground. The scan is only the front of one: two of them, back to back, make a whole.
var _wall_m: ArrayMesh
func _old_wall(x: float, z: float, yaw: float, long: float, sink: float, far := 120.0) -> void:
	const LEN := 2.35                                    # of the scan at 2.75 m, without the ground round it
	if _wall_m == null:
		var src := Props.merged("stonewall", {"size": 2.75})
		var a := src.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			var c := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0
			var up := (n[ix[i]] + n[ix[i + 1]] + n[ix[i + 2]]).y / 3.0
			if c.x > 1.02 or c.y < 0.24 and up > 0.7 or c.z < (-0.11 if c.x > 0.75 else 0.03) or c.x < -1.16 and c.y > 0.86 and up > 0.6:
				continue
			keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
		a[Mesh.ARRAY_INDEX] = keep
		var half := ArrayMesh.new()
		half.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for turn: float in [0.0, PI]:
			st.append_from(half, 0, Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0.2, 0, -0.06)))
		var core := BoxMesh.new()                           # the scans don't quite meet at the corners: stone behind the gaps, all of one colour of theirs
		core.size = Vector3(1.94, 0.97, 0.27)
		var box_a := core.get_mesh_arrays()
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var pale := Vector2.ZERO
		for i in v.size():
			if v[i].y > 1.0 and absf(v[i].x) < 0.1:
				pale = uv[i]
				break
		var flat: PackedVector2Array = box_a[Mesh.ARRAY_TEX_UV]
		flat.fill(pale)
		box_a[Mesh.ARRAY_TEX_UV] = flat
		var inside := ArrayMesh.new()
		inside.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box_a)
		st.append_from(inside, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.485, 0)))
		st.set_material(src.surface_get_material(0))
		_wall_m = st.commit()
	var s := long / LEN
	var tilt := slope(x, z, yaw, long * 0.5, 0.25)
	tilt = Basis(tilt.x, tilt.x.cross(Vector3.UP).cross(tilt.x).normalized(), tilt.x.cross(Vector3.UP).normalized())      # it follows the slope lengthwise only
	var at := g(x, z) - Vector3(0, sink, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = _wall_m
	mi.transform = Transform3D(tilt.scaled_local(Vector3.ONE * s), at)
	mi.visibility_range_end = far
	add_child(mi)
	col(at + tilt.y * 0.5 * s, Vector3(long, 1.0 * s, 0.46 * s), tilt)

## Beds with a stone rim on both sides of the way to the front door, and a corner in the shade.
func _front_garden() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 19
	var soil := Mats.wild("Ground054", 1.6, Color(0.52, 0.38, 0.26))
	var bed := func(a: Vector2, b: Vector2, wide: float, kinds: Array) -> void:
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var len := a.distance_to(b)
		var m := g((a.x + b.x) * 0.5, (a.y + b.y) * 0.5)
		var turn := Basis(Vector3.UP, atan2(-d.y, d.x))
		var part := func(size: Vector3, off: Vector3, k: Material) -> void:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = size
			bm.material = k
			mi.mesh = bm
			mi.transform = Transform3D(turn, m + turn * off)
			add_child(mi)
		part.call(Vector3(len, 0.5, wide), Vector3(0, -0.15, 0), soil)
		for q: float in [-1.0, 1.0]:
			part.call(Vector3(len + 0.24, 0.62, 0.12), Vector3(0, -0.15, q * (wide * 0.5 + 0.06)), rubble)
			part.call(Vector3(0.12, 0.62, wide), Vector3(q * (len * 0.5 + 0.06), -0.15, 0), rubble)
		col(m, Vector3(len + 0.24, 0.34, wide + 0.24), turn)
		var count := int(len / 0.62)
		for i in count:
			var c := a.lerp(b, (i + 0.5) / count) + n * r.randf_range(-0.18, 0.18) * wide
			var k: Array = kinds[i % kinds.size()]
			put(k[0], Vector3(c.x, m.y + 0.07, c.y), r.randf() * 360.0, {"flat": true, "size": k[1] * r.randf_range(0.88, 1.15), "far": 70.0})
	var low := [["goldflower", 0.44], ["ixora", 0.86], ["goldflower", 0.40], ["fern", 0.85]]
	var high := [["ixora", 1.05], ["hibiscus", 1.25], ["goldflower", 0.44], ["taro", 0.95], ["ixora", 0.95]]
	for s: float in [-1.0, 1.0]:
		bed.call(Vector2(-2.9 + s * 3.4, -16.4), Vector2(-2.9 + s * 5.9, -16.4), 0.9, low)
	bed.call(Vector2(4.4, -13.1), Vector2(13.6, -13.1), 0.9, high)
	bed.call(Vector2(-15.2, -13.1), Vector2(-8.6, -13.1), 0.9, high)
	for q: Array in [[-3.2, -23.5, -3.4, -29.6], [3.3, -23.5, 3.3, -29.0]]:
		bed.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 1.0, low)
	# in the shade of a frangipani: two chairs, something cold, a book nobody finishes
	put("frangipani", g(12.8, -24.6, -0.05), 70, {"flat": true})
	col(g(12.8, -24.6, 0.9), Vector3(0.34, 1.8, 0.34))
	put("beachchair", g(10.6, -23.2, -0.01), 190, {"slim": 0.7})
	put("beachchair", g(12.3, -22.2, -0.01), 215, {"slim": 0.7})
	put("sidetable", g(11.35, -22.9), 0, {"flat": true, "size": 0.44})
	put("coconutdrink", g(11.35, -22.9, 0.44), 60, {"flat": true})
	put("openbook", g(11.9, -21.2, 0.0), 40, {"flat": true, "size": 0.27, "only": ["Book_Opened"]})
	sit("garden_shade", g(10.6, -23.2, 0.34), 10, "In the shade of the frangipani")
	lantern_at(g(9.7, -24.4), 30, 0.40, 0.8, 4.5)
	put("frangipani", g(-11.6, -25.4, -0.05), 200, {"flat": true})
	col(g(-11.6, -25.4, 0.9), Vector3(0.34, 1.8, 0.34))
	_old_wall(-13.4, -27.6, 20, 2.4, 0.20)
	put("claypots", g(-9.2, -14.6), 40, {"flat": true})
	put("wateringcan", g(-8.2, -14.4), 130, {"flat": true})

## A post with boards that point where the paths go.
func _signpost(at: Vector2, boards: Array) -> void:
	var p := g(at.x, at.y)
	cyl(p - Vector3(0, 0.3, 0), 0.055, 2.55, old, true, 0.045)
	cyl(p + Vector3(0, 2.25, 0), 0.06, 0.03, old, false, 0.02)
	for i in boards.size():
		var to: Vector2 = boards[i][1] - at
		var a := atan2(-to.y, to.x)              # the board's long side points there
		var root := Node3D.new()
		root.position = p + Vector3(0, 2.02 - i * 0.27, 0)
		root.rotation.y = a
		add_child(root)
		var paint_: Material = Mats.pbr("Planks012", 0.9, [Color(0.90, 0.85, 0.72), Color(0.46, 0.68, 0.68), Color(0.88, 0.66, 0.44)][i % 3], {"uv": 1, "paint": 1})
		var mi := MeshInstance3D.new()
		var pm := ArrayMesh.new()
		pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrow(0.94, 0.20, 0.028))
		pm.surface_set_material(0, paint_)
		mi.mesh = pm
		mi.position = Vector3(0.36, 0, 0.055)
		mi.visibility_range_end = 90.0
		root.add_child(mi)
		for s: float in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = boards[i][0]
			l.font = load("res://assets/ui/hand.ttf")
			l.font_size = 72
			l.pixel_size = 0.135 / 72.0
			l.modulate = Color(0.13, 0.10, 0.08)
			l.outline_size = 0
			l.shaded = true
			l.position = Vector3(0.33, 0, 0.055 + s * 0.0165)
			l.rotation.y = 0.0 if s > 0.0 else PI
			l.visibility_range_end = 26.0
			root.add_child(l)

func _arrow(long: float, high: float, thick: float) -> Array:
	var x0 := -long * 0.5
	var x1 := long * 0.5 - high * 0.55
	var x2 := long * 0.5
	var h := high * 0.5
	var out := [Vector2(x0, -h), Vector2(x1, -h), Vector2(x2, 0), Vector2(x1, h), Vector2(x0, h)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [1.0, -1.0]:
		for t: Array in [[0, 1, 2], [0, 2, 4], [2, 3, 4]]:
			for k in 3:
				var v: Vector2 = out[t[k if s < 0.0 else 2 - k]]
				st.set_normal(Vector3(0, 0, s))
				st.set_uv(Vector2(v.x, v.y * 2.0) + Vector2(0.5, 0.5))
				st.add_vertex(Vector3(v.x, v.y, s * thick * 0.5))
	for i in 5:
		var a: Vector2 = out[i]
		var b: Vector2 = out[(i + 1) % 5]
		var n := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var q := [Vector3(a.x, a.y, thick * 0.5), Vector3(b.x, b.y, thick * 0.5), Vector3(b.x, b.y, -thick * 0.5), Vector3(a.x, a.y, -thick * 0.5)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(Vector2((q[k] as Vector3).x, (q[k] as Vector3).z))
			st.add_vertex(q[k])
	st.generate_tangents()
	return st.commit_to_arrays()

func _process(_dt: float) -> void:
	pass

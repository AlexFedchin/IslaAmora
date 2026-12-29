class_name Life
extends Node3D
## Animals: gulls over the bay, parrots over the jungle, butterflies and dragonflies, fish, turtles, rays, crabs, a cat,
## flamingos in the shallows, lizards on warm stones, and Lawyer on his perch. At night: fireflies. In the jungle, leaves come down.

var flock: Array = []          # [node, centre, radius, speed, phase, height wobble, kind]
var cat: Node3D
var w: World

func build() -> void:
	name = "Life"
	w = World.me
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in 7:
		_add("seagull", Vector3(r.randf_range(-70, 60), r.randf_range(10, 24), r.randf_range(82, 118)), r.randf_range(10, 26), r.randf_range(0.18, 0.3), "air")
	for i in 5:
		_add("parrot", Vector3([-50, 40, -10, 70, -80][i], 27.0 + i * 1.6, [-60, -60, -75, -45, -20][i]), r.randf_range(14, 24), r.randf_range(0.3, 0.42), "air")
	for i in 10:
		var p := Vector2([-62, -50, 58, 52, 64, 30, -25, 22, 118, 60][i], [-62, -66, -22, -36, -34, -34, -32, 8, -80, -26][i])
		_add("butterfly", Vector3(p.x, w.height(p.x, p.y) + 1.3, p.y), r.randf_range(0.8, 2.2), r.randf_range(0.7, 1.2), "flit")
	for i in 5:
		_add("fish", Vector3([-10, 28, -40, 5, -62][i], -3.0 - (i % 2) * 0.5, [104, 107, 105, 110, -78][i]) if i < 4 else Vector3(-62, 7.3, -79), 4.0 + i, 0.16, "swim")
	for i in 2:
		_add("turtle", Vector3([20, -30][i], -1.5, [102, 106][i]), 11.0, 0.05, "swim")
		_add("ray", Vector3([-20, 45][i], -2.4, [112, 110][i]), 15.0, 0.07, "swim")
	for i in 5:
		var x := r.randf_range(-60, 60)
		_add("crab", Vector3(x, 0, 78), 1.6, 0.12, "crab")
	for i in 9:                                    # dragonflies over still water
		var p: Vector2 = [Vector2(-66, -69), Vector2(-71, -74), Vector2(-60, -67), Vector2(-54, -72), Vector2(-68, -78), Vector2(-117, -39), Vector2(-123, -34), Vector2(-52, -78), Vector2(-74, -69)][i]
		_add("dragonfly", Vector3(p.x, maxf(w.height(p.x, p.y), World.SPRING if p.x < -100.0 else 9.55) + 0.75, p.y), r.randf_range(0.7, 1.8), r.randf_range(0.9, 1.5), "flit")
	for i in 4:
		_add("hermitcrab", Vector3([-12, 40, 88, -52][i], 0, [76, 75, 79, 77][i]), 0.9, 0.05, "hermit")
	for q: Array in [[-65.4, -65.3, 200, 0.0], [-63.6, -66.4, 150, 1.0], [-67.0, -66.9, 250, 2.0], [-144.2, 28.0, 100, 3.0], [-145.6, 30.4, 60, 4.0]]:
		_stay("flamingo", Vector3(q[0], w.height(q[0], q[1]) - 0.01, q[1]), q[2], 1.25 - 0.05 * int(q[3]), "", 70.0)
	for q: Array in [[Vector3(-0.4, 14.02, -72.05), 200.0], [Vector3(-112.6, World.SPRING + 0.155, -38.3), 80.0], [Vector3(-75.0, 10.515, -69.7), 20.0], [Vector3(13.2, 0.0, 45.4), 130.0], [Vector3(54.4, 0.0, -25.8), 60.0], [Vector3(128.2, 0.0, 6.2), 210.0]]:
		var at: Vector3 = q[0]
		_stay("lizard", at if at.y > 0.0 else Vector3(at.x, w.height(at.x, at.z) + 0.01, at.z), q[1], -0.36, "idle", 22.0)
	_lawyer()
	_fireflies()
	_leaves()
	cat = Props.make("cat")
	cat.position = Vector3(3.4, Villa.F, 1.0)
	cat.rotation.y = 0.6
	add_child(cat)
	_play(cat)
	Build.use("cat", cat.position + Vector3(0, 0.3, 0), "Pet Limón the cat", func() -> void: Game.pet_cat(), 2.0)

## One that stays where it is. `tall`: how high it stands in metres; negative: how long it is instead.
func _stay(n: String, at: Vector3, yaw: float, tall: float, clip: String, far: float) -> Node3D:
	var a := Props.make(n)
	add_child(a)
	for p: AnimationPlayer in a.find_children("*", "AnimationPlayer", true, false):
		for l in p.get_animation_list():
			if clip == "" or clip in l:
				p.get_animation(l).loop_mode = Animation.LOOP_LINEAR
				p.play(l)
				p.seek(0.0, true)
				break
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for sk: Skeleton3D in a.find_children("*", "Skeleton3D", true, false):
		for b in sk.get_bone_count():
			var q := a.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(b).origin)
			lo = lo.min(q)
			hi = hi.max(q)
	var k := 1.0
	if lo.x < hi.x:
		k = tall / (hi.y - lo.y) if tall > 0.0 else -tall / maxf(hi.x - lo.x, hi.z - lo.z)
	a.scale *= k
	a.rotation.y = deg_to_rad(yaw)
	var foot := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5) if lo.x < hi.x else Vector3.ZERO
	a.position = at - Basis(Vector3.UP, a.rotation.y) * foot * k
	if OS.get_cmdline_user_args().has("--sizes"):
		print("[life] ", n, " ", lo, " ", hi, " x", k)
	for p: AnimationPlayer in a.find_children("*", "AnimationPlayer", true, false):
		if p.is_playing():
			p.seek(randf() * p.current_animation_length)
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = far
	still.append(a)
	return a

var still: Array = []
var macaw: Node3D

## Lawyer, on a perch beside the counter of the Tipsy Parrot.
func _lawyer() -> void:
	var b := w.spot("bar")
	var y := b.y + 0.35
	var at := Vector3(b.x + 3.35, y, b.z - 1.05)
	var old: Material = (w.places as Places).old
	w.places.cyl(at, 0.19, 0.035, old, true)
	w.places.cyl(at, 0.028, 1.22, old, true)
	w.places.box(at + Vector3(-0.27, 1.20, -0.018), at + Vector3(0.27, 1.236, 0.018), old, false)
	macaw = _stay("macaw", at + Vector3(0, 1.115, 0), 20, 0.36, "idle", 45.0)
	Build.use("lawyer", at + Vector3(0, 1.35, 0), "Consult Lawyer, the parrot", func() -> void: Game.moments.lawyer(), 2.0, func() -> bool: return Game.s["flags"].has("met_bianca"))

## Fireflies where it is dark and damp.
var _flies: Array = []
func _fireflies() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.042, 0.042)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Places.soft()
	m.albedo_color = Color(5.0, 6.5, 1.6)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # one before your nose isn't a lamp
	m.distance_fade_min_distance = 0.5
	m.distance_fade_max_distance = 3.0
	q.material = m
	var blink := Gradient.new()
	blink.set_color(0, Color(1, 1, 1, 0))
	blink.set_color(1, Color(1, 1, 1, 0))
	for k: Array in [[0.14, 1.0], [0.24, 0.05], [0.40, 0.0], [0.50, 1.0], [0.60, 0.05], [0.74, 0.0], [0.84, 0.9]]:
		blink.add_point(k[0], Color(1, 1, 1, k[1]))
	var ramp := GradientTexture1D.new()
	ramp.gradient = blink
	for c: Vector2 in [Vector2(-60, -64), Vector2(-74, -66), Vector2(5, -68), Vector2(-27, -48), Vector2(-108, -34), Vector2(-90, -56), Vector2(42, -12), Vector2(30, -36), Vector2(-1, -40), Vector2(14, -80), Vector2(-104, -98)]:
		var p := GPUParticles3D.new()
		p.amount = 70
		p.lifetime = 9.0
		p.preprocess = 9.0
		p.randomness = 1.0
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(9.0, 0.75, 9.0)
		pm.gravity = Vector3.ZERO
		pm.spread = 180.0
		pm.initial_velocity_min = 0.08
		pm.initial_velocity_max = 0.30
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.35
		pm.turbulence_noise_scale = 3.0
		pm.color_ramp = ramp
		pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
		p.process_material = pm
		p.draw_pass_1 = q
		p.position = Vector3(c.x, w.height(c.x, c.y) + 1.15, c.y)
		p.visibility_aabb = AABB(Vector3(-11, -2, -11), Vector3(22, 5, 22))
		p.visibility_range_end = 60.0
		p.emitting = false
		p.visible = false
		add_child(p)
		_flies.append(p)
	var out := GPUParticlesCollisionBox3D.new()      # none of them in the old house
	out.size = Vector3(Nooks.X1 - Nooks.X0 + 0.3, 5.0, Nooks.Z1 - Nooks.Z0 + 0.3)
	out.position = Vector3((Nooks.X0 + Nooks.X1) * 0.5, Nooks.RY + 1.5, (Nooks.Z0 + Nooks.Z1) * 0.5)
	add_child(out)

## A leaf now and then, along the jungle paths.
func _leaves() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := [Vector2(0, -0.055), Vector2(0.018, -0.02), Vector2(0.020, 0.012), Vector2(0, 0.055), Vector2(-0.020, 0.012), Vector2(-0.018, -0.02)]
	for i in 6:
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i + 1) % 6]
		for v: Vector3 in [Vector3(0, 0.006, 0), Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y)]:
			st.set_normal(Vector3(0, 1, 0))
			st.add_vertex(v)
	var leaf := st.commit()
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	leaf.surface_set_material(0, m)
	var hues := Gradient.new()
	hues.set_color(0, Color(0.62, 0.48, 0.10))
	hues.set_color(1, Color(0.42, 0.20, 0.07))
	hues.add_point(0.5, Color(0.36, 0.44, 0.10))
	var ht := GradientTexture1D.new()
	ht.gradient = hues
	for c: Vector2 in [Vector2(-14, -43), Vector2(-36, -60), Vector2(-62, -64), Vector2(-86, -62), Vector2(-100, -88), Vector2(4, -54), Vector2(18, -84), Vector2(66, -48), Vector2(-104, -44), Vector2(-100, -10)]:
		var p := GPUParticles3D.new()
		p.amount = 24
		p.lifetime = 10.0
		p.preprocess = 10.0
		p.randomness = 1.0
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(9.0, 1.2, 9.0)
		pm.direction = Vector3(0.3, -1, 0.1)
		pm.spread = 30.0
		pm.initial_velocity_min = 0.45
		pm.initial_velocity_max = 0.8
		pm.gravity = Vector3(0.02, -0.03, 0.0)
		pm.angle_max = 360.0
		pm.angular_velocity_min = -90.0
		pm.angular_velocity_max = 90.0
		pm.particle_flag_rotate_y = true
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.6
		pm.turbulence_noise_scale = 2.0
		pm.color_initial_ramp = ht
		p.process_material = pm
		p.draw_pass_1 = leaf
		p.position = Vector3(c.x, w.height(c.x, c.y) + 7.0, c.y)
		p.visibility_aabb = AABB(Vector3(-11, -10, -11), Vector3(22, 13, 22))
		p.visibility_range_end = 45.0
		add_child(p)

func _add(n: String, c: Vector3, radius: float, speed: float, kind: String) -> void:
	var a := Props.make(n)
	add_child(a)
	_play(a)
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in mi.mesh.get_surface_count():      # see-through things would be drawn over the water
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				m = m.duplicate()
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mi.set_surface_override_material(i, m)
		mi.visibility_range_end = {"air": 220.0, "flit": 30.0, "swim": 60.0, "crab": 30.0, "hermit": 25.0}[kind]
	if kind == "swim":
		c.y = _under(a, c)
	flock.append([a, c, radius, speed, randf() * TAU, kind, randf() * 10.0])

## A school is taller than some water is deep: how high and low it swims in its own animation, then small enough and deep enough. Returns the height for it.
func _under(a: Node3D, c: Vector3) -> float:
	var top := -INF
	var low := INF
	for p: AnimationPlayer in a.find_children("*", "AnimationPlayer", true, false):
		var n := p.get_animation_list()
		for i in 10 if n.size() else 0:
			p.seek(p.get_animation(n[0]).length * i / 10.0, true)
			for sk: Skeleton3D in a.find_children("*", "Skeleton3D", true, false):
				for b in sk.get_bone_count():
					var y := (sk.global_transform * sk.get_bone_global_pose(b).origin).y - a.global_position.y
					top = maxf(top, y)
					low = minf(low, y)
	if top < low:
		return c.y
	var face := 9.55 if c.y > 5.0 else 0.0
	var bed := w.height(c.x, c.z)
	var room := maxf(0.8, face - bed - 0.9)
	var k := minf(1.0, room / maxf(0.1, top - low + 0.3))
	a.scale *= k
	return maxf(minf(c.y, face - 0.55 - top * k), bed + 0.25 - low * k)

func _play(a: Node3D) -> void:
	for p: AnimationPlayer in a.find_children("*", "AnimationPlayer", true, false):
		var l := p.get_animation_list()
		if l.size():
			p.get_animation(l[0]).loop_mode = Animation.LOOP_LINEAR
			p.play(l[0])
			p.seek(randf() * p.get_animation(l[0]).length)

var _i := 0
func _process(dt: float) -> void:
	var day := w.night < 0.5 and w.storm < 0.4
	var dark := w.night > 0.55 and w.storm < 0.3
	if _flies.size() and _flies[0].visible != dark:
		for p: GPUParticles3D in _flies:
			p.visible = dark
			p.emitting = dark
	for a: Node3D in still:
		if a != macaw and a.visible != (w.storm < 0.4):
			a.visible = w.storm < 0.4
	for f in flock:
		var a: Node3D = f[0]
		var kind: String = f[5]
		var show := day or kind == "swim"
		if a.visible != show:
			a.visible = show
		if not show:
			continue
		f[4] += dt * f[3]
		f[6] += dt
		var t: float = f[4]
		var c: Vector3 = f[1]
		var r: float = f[2]
		var p := c + Vector3(cos(t) * r, sin(f[6] * 0.5) * 0.12 * r * (0.25 if kind == "swim" else 0.6), sin(t) * r * 0.7)
		if kind == "flit":
			p += Vector3(sin(f[6] * 2.3), sin(f[6] * 3.7) * 0.5, cos(f[6] * 1.9)) * 0.35
		if kind == "crab":
			p = c + Vector3(sin(t * 3.0) * r, 0, cos(t) * 0.5)
			p.y = w.height(p.x, p.z) + 0.01
		if kind == "hermit":
			p = Vector3(c.x + cos(t) * r, 0, c.z + sin(t) * r)
			p.y = w.height(p.x, p.z)
		var v := p - a.position
		if v.length() > 0.0005 and a.position != Vector3.ZERO:
			var yaw := atan2(v.x, v.z)
			a.rotation.y = lerp_angle(a.rotation.y, yaw + (PI / 2 if kind == "crab" else 0.0), minf(1.0, dt * 4.0))
			if kind == "air":
				a.rotation.z = lerpf(a.rotation.z, -0.35 * signf(f[3]), dt)
		a.position = p

class_name Life
extends Node3D
## Animals: gulls over the bay, parrots over the jungle, butterflies, fish, turtles, rays, crabs, a cat.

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
	cat = Props.make("cat")
	cat.position = Vector3(3.4, Villa.F, 1.0)
	cat.rotation.y = 0.6
	add_child(cat)
	_play(cat)
	Build.use("cat", cat.position + Vector3(0, 0.3, 0), "Pet Limón the cat", func() -> void: Game.pet_cat(), 2.0)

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
		mi.visibility_range_end = {"air": 220.0, "flit": 30.0, "swim": 60.0, "crab": 30.0}[kind]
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
		var v := p - a.position
		if v.length() > 0.0005 and a.position != Vector3.ZERO:
			var yaw := atan2(v.x, v.z)
			a.rotation.y = lerp_angle(a.rotation.y, yaw + (PI / 2 if kind == "crab" else 0.0), minf(1.0, dt * 4.0))
			if kind == "air":
				a.rotation.z = lerpf(a.rotation.z, -0.35 * signf(f[3]), dt)
		a.position = p

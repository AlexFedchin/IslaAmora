class_name Ski
extends Node3D
## The jet ski: round the island past twelve buoys, alone or with somebody behind you holding on.

static var body: Node3D          # the one that lies on the beach (places.gd)
static var on: Ski
const EYES := 1.42               # yours over the water
const BACK := 0.50               # how far behind you she sits

var who := ""
var hull: Node3D
var speed := 0.0
var turn := 0.0
var yaw := PI
var pos := Vector3.ZERO
var y := 0.0
var vy := 0.0
var air := false
var ring: Array[Vector3] = []
var next := 0
var lap := 0.0
var going := false
var said := 0
var t := 0.0
var _wave := 4.0
var _snd: AudioStreamPlayer
var _spray: Array[CPUParticles3D] = []
var _marks: Array[Node3D] = []
var _arms: Array = []
var _beam: MeshInstance3D
var _wake: MeshInstance3D
var _run := 0.0
var _msg := ""
var _msg_left := 0.0
signal over

static func can() -> bool:
	var h: float = Game.s["hour"]
	var e: Dictionary = Game.event()
	return on == null and body != null and h > 6.5 and h < 20.0 and Game.world.storm < 0.3 and Game.heat.searching.is_empty() and (e.is_empty() or h < float(e["hour"]) - 0.5)

static func alone() -> void:
	var id: String = Game.heat.beside
	Game.heat.leave()
	if id != "":
		Game.s["flags"]["ride_" + id] = Game.s["day"]
	await ride(id)

static func ride(id := "") -> void:
	if Game.story.fast:
		await Game.get_tree().process_frame
		Game.add_aff(id, 4)
		return
	var from := Game.player.global_position
	Game.set_mode("busy")
	await Game.ui.fade(true, 0.5)
	on = Ski.new()
	on.who = id
	Game.world.add_child(on)
	Game.set_mode("play")
	Game.ui.fade(false, 0.7)
	await on.over
	Game.set_mode("busy")
	await Game.ui.fade(true, 0.5)
	var secs := on.t
	on.finish()
	on = null
	Game.player.place(Game.world.spot("surf") + Vector3(6.5, 0, 7.5) if id != "" or from.distance_to(body.global_position) > 12.0 else from)
	Game.player.place(Vector3(Game.player.global_position.x, Game.world.height(Game.player.global_position.x, Game.player.global_position.z) + 0.1, Game.player.global_position.z), PI)
	if id != "":
		Game.add_aff(id, 6 if secs > 25.0 else 3)
		Game._mark[id] = "?"
		Game.put_at(id, "surf")
	Game._pass(0.4)
	Game.set_mode("play")
	Game.ui.fade(false, 0.7)

func _ready() -> void:
	name = "Ski"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it is moved every frame
	hull = body.duplicate()
	hull.rotation = Vector3(0, PI, 0)            # the model looks the other way
	hull.position = Vector3.ZERO
	add_child(hull)
	for mi: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 0.0
	body.visible = false
	var w: World = Game.world
	pos = Vector3(body.global_position.x, 0, body.global_position.z)
	while w.height(pos.x, pos.z) > -1.1 and pos.z < 190.0:
		pos.z += 1.0
	var far: Array[float] = []
	for i in N:                              # just off the shore, all the way round
		var r := 210.0
		while r > 40.0 and w.height(_dir(i).x * r, _dir(i).z * r) < -1.0:
			r -= 2.0
		far.append(minf(r + 13.0, 205.0))
	for pass_ in 40:                         # and no headland between one and the next
		for i in N:
			var j := (i + 1) % N
			for k in range(1, 12):
				var p := (_dir(i) * far[i]).lerp(_dir(j) * far[j], k / 12.0)
				var q := p - p.normalized() * 14.0             # nobody drives a perfectly straight line
				if maxf(w.height(p.x, p.z), w.height(q.x, q.z)) > -1.0:
					far[i] = minf(far[i] + 2.0, 222.0)
					far[j] = minf(far[j] + 2.0, 222.0)
					break
	for i in N:
		ring.append(_dir(i) * far[i])
		_marks.append(_buoy(ring[i]))
	_beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.5
	c.height = 26.0
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = [Color(1.0, 0.62, 0.35, 0.0), Color(1.0, 0.62, 0.35, 0.34)]
	g.fill_to = Vector2(0, 0.5)
	g.height = 128
	m.albedo_texture = g
	c.material = m
	_beam.mesh = c
	add_child(_beam)
	_beam.top_level = true
	for s in [-1.0, 1.0]:
		_spray.append(_foam(Vector3(0.50 * s, 0.32, 0.3), Vector3(2.2 * s, 1.9, 1.0), 220))
	_spray.append(_foam(Vector3(0, 0.32, 1.5), Vector3(0, 2.6, 2.6), 260))
	_wake = MeshInstance3D.new()                 # foam behind you, on the water
	var pl := PlaneMesh.new()
	pl.size = Vector2(3.4, 9.0)
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/wake.gdshader")
	wm.set_shader_parameter("foam_t", Mats.noise("foam"))
	wm.render_priority = 10
	pl.material = wm
	_wake.mesh = pl
	_wake.top_level = true
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wake)
	_snd = AudioStreamPlayer.new()
	var st: AudioStreamOggVorbis = load("res://assets/sfx/boat_engine.ogg").duplicate()
	st.loop = true
	_snd.stream = st
	_snd.bus = "Sfx"
	add_child(_snd)
	_snd.play()
	var p: Player = Game.player
	p.riding = true
	p.attend(null)
	p.seated = Player.EYE - EYES
	p.yaw = yaw
	p.pitch = -0.08
	_arms = [Hands.Arm.new("L"), Hands.Arm.new("R")]
	for a in _arms:
		add_child(a)
	if who != "":
		var her: Woman = Game.women[who]
		her.close = true
		her.visible = true
		her.look_at_me = null
		her.jump_to(pos, yaw, "sitting-idle")
		her.down = 0.0
		her.face = "grin"
	Sfx.hold = "ski"
	Sfx.music("party")
	_say("Buoys all the way round the island. Your time starts at the first one.")
	_place(0.0)

const N := 12
static func _dir(i: int) -> Vector3:
	var a := PI * 0.5 - TAU * (i + 0.6) / N
	return Vector3(cos(a), 0, sin(a))

func _say(s: String, secs := 4.0) -> void:
	_msg = s
	_msg_left = secs

func _buoy(at: Vector3) -> Node3D:
	var n := Node3D.new()
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.90, 0.20, 0.12)
	red.roughness = 0.45
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.91, 0.86)
	white.roughness = 0.5
	for q in [[0.55, 0.62, 0.55, -0.05, red], [0.50, 0.55, 0.24, 0.34, white], [0.10, 0.50, 0.75, 0.83, red]]:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = q[0]
		c.bottom_radius = q[1]
		c.height = q[2]
		c.radial_segments = 28
		c.material = q[4]
		mi.mesh = c
		mi.position.y = q[3]
		n.add_child(mi)
	add_child(n)
	n.top_level = true
	n.global_position = at
	return n

func _foam(at: Vector3, v: Vector3, n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = 0.75
	p.position = at
	p.direction = v.normalized()
	p.spread = 22.0
	p.initial_velocity_min = v.length() * 0.7
	p.initial_velocity_max = v.length() * 1.5
	p.gravity = Vector3(0, -7.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = [Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)]
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = g
	m.render_priority = 20                       # over the sea, which is see-through as well
	q.material = m
	p.mesh = q
	var fade := Gradient.new()
	fade.colors = [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)]
	p.color_ramp = fade
	p.extra_cull_margin = 60.0
	add_child(p)
	return p

func _physics_process(dt: float) -> void:
	if Game.mode != "play" or on != self:
		return
	t += dt
	var w: World = Game.world
	var gas := Input.get_action_strength("forward") - Input.get_action_strength("back") * 0.7
	var steer := Input.get_axis("left", "right")
	var top := 23.0 if Input.is_action_pressed("run") else 17.0
	if not air:
		speed = move_toward(speed, gas * (top if gas > 0.0 else 4.0), dt * (6.5 if gas != 0.0 else 3.0))
	turn = lerpf(turn, steer, 1.0 - exp(-dt * 4.0))
	var dy := -turn * dt * 1.15 * clampf(absf(speed) / 5.0, 0.0, 1.0) * signf(speed + 0.001) * (0.4 if air else 1.0)
	yaw += dy
	Game.player.yaw += dy
	var step := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1) * speed * dt
	var to := pos + step
	if w.height(to.x + step.normalized().x * 1.6, to.z + step.normalized().z * 1.6) > -0.45 or Vector2(to.x, to.z).length() > 236.0:
		if absf(speed) > 3.0:
			Game.player.shake = 1.0
			Pad.rumble(0.5, 0.8, 0.25)
			Sfx.play("splash_small", -4.0)
		speed *= -0.30
	else:
		pos = to
	var sea := sin(t * 1.5 + pos.x * 0.11) * 0.07 + sin(t * 2.3 + pos.z * 0.17) * 0.05
	if air:
		vy -= 9.0 * dt
		y += vy * dt
		if y <= sea and vy < 0.0:
			air = false
			y = sea
			Game.player.shake = 1.0
			Pad.rumble(0.7, 1.0, 0.3)
			Sfx.play("splash_big", -5.0)
			if who != "" and said == 1:
				said = 2
				Game.women[who].react("glad")
				Game.speak(who, Game.story.scenes[who + "_ride_2"]["body"][0])
	else:
		y = lerpf(y, sea, 1.0 - exp(-dt * 8.0))
		_wave -= dt * clampf(speed / 14.0, 0.0, 1.4)
		if _wave <= 0.0:
			_wave = randf_range(4.0, 8.0)
			air = true
			vy = 2.2 + speed * 0.10
			Pad.rumble(0.3, 0.5, 0.15)
	if who != "" and said == 0 and speed > 9.0:
		said = 1
		Game.speak(who, Game.story.scenes[who + "_ride_1"]["body"][0])
	if going:
		lap += dt
	var goal := ring[next % N]
	if Vector2(pos.x - goal.x, pos.z - goal.z).length() < 9.0:
		_reached()

func _reached() -> void:
	Sfx.play("bell", -8.0)
	Pad.rumble(0.2, 0.4, 0.12)
	if not going:
		going = true
		next = 1
		lap = 0.0
		return
	next += 1
	if next <= N:
		return
	going = false
	next = 0
	var best := float(Game.heat.book.get("lap", 0.0))
	if best <= 0.0 or lap < best:
		Game.heat.book["lap"] = snappedf(lap, 0.1)
		Game.heat._keep()
		Sfx.play("success", -6.0)
		_say("Round the island in %.1f seconds. Nobody has ever done it faster." % lap, 8.0)
	else:
		_say("Round the island in %.1f seconds. Your best is %.1f." % [lap, best], 8.0)

func _process(dt: float) -> void:
	if on != self:
		return
	_place(dt)
	_msg_left -= dt
	if Game.mode != "play":
		return
	var k := clampf(absf(speed) / 20.0, 0.0, 1.0)
	_snd.pitch_scale = lerpf(0.75, 1.65, k) * (1.18 if air else 1.0)
	_snd.volume_db = lerpf(-19.0, -8.0, k)
	for i in 3:
		if _spray[i].emitting != (speed > 3.0 and not air):      # (setting it again starts them over)
			_spray[i].emitting = not _spray[i].emitting
		_spray[i].speed_scale = lerpf(0.8, 1.5, k)
	_run += speed * dt
	_wake.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, 0.16, pos.z) - Basis(Vector3.UP, yaw) * Vector3.FORWARD * 6.3)
	var fm := (_wake.mesh as PlaneMesh).material as ShaderMaterial
	fm.set_shader_parameter("run", _run)
	fm.set_shader_parameter("power", smoothstep(2.0, 13.0, speed) * (0.35 if air else 1.0))
	var goal := ring[next % N]
	_beam.global_position = goal + Vector3(0, 13, 0)
	var to := goal - pos
	var a := wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
	var way := "ahead" if absf(a) < 0.35 else ("behind you" if absf(a) > 2.5 else ("to the left" if a > 0.0 else "to the right"))
	Game.ui.hint(_msg if _msg_left > 0.0 else ("%sBuoy %d of %d, %d m %s        %s  back to the beach" % ["%.1f s        " % lap if going else "", next % N + 1, N, int(to.length()), way, Pad.key("E")]))
	if Input.is_action_just_pressed("use") and t > 1.5:
		over.emit()

func _place(dt: float) -> void:
	var p: Player = Game.player
	var k := clampf(speed / 20.0, 0.0, 1.0)
	var nose := (vy * 0.05 if air else k * 0.09 + sin(t * 5.0) * 0.012 * k)
	var x := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.BACK, -turn * 0.30 * k), pos + Vector3(0, y - 0.22, 0))
	global_transform = x
	p.global_position = Vector3(pos.x, y, pos.z) + Basis(Vector3.UP, yaw) * Vector3(-turn * 0.10 * k, 0, SIT)
	p.velocity = Vector3.ZERO
	p.pitch = maxf(p.pitch, -0.72)               # below that there would have to be a body
	p.reset_physics_interpolation()
	p.roll = lerpf(p.roll, -turn * 0.16 * k, 1.0 - exp(-dt * 6.0))
	var eye := p.cam.global_position
	var side := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	for a: Hands.Arm in _arms:
		var s := 1.0 if a.side == "R" else -1.0
		var bar := x * Vector3(BAR.x * s, BAR.y, BAR.z)
		a.pose(eye + side * 0.21 * s - Vector3(0, 0.20, 0) - fwd * 0.12, bar - fwd * 0.085 + Vector3(0, 0.025, 0), (fwd - side * 0.25 * s - Vector3(0, 0.10, 0)).normalized(), Vector3(0, -1, 0), (side * s - Vector3(0, 0.7, 0)).normalized(), 1.05, 0.6)
	if who != "":
		var her: Woman = Game.women[who]
		her.global_position = x * Vector3(0, SEAT, SIT + BACK)
		her.rotation = Vector3(0, yaw, 0)
		her._target_yaw = yaw
		var waist := p.global_position + Vector3(0, EYES - 0.62, 0) + fwd * 0.17
		her.give = {"L": {"at": waist - side * 0.10, "fwd": (side - Vector3(0, 0.1, 0)).normalized(), "palm": -fwd, "k": 1.0}, "R": {"at": waist + side * 0.10 - Vector3(0, 0.05, 0), "fwd": -side, "palm": -fwd, "k": 1.0}}
const BAR := Vector3(0.33, 0.98, -0.42)
const SEAT := 0.28
const SIT := -0.06

func finish() -> void:
	var p: Player = Game.player
	p.riding = false
	p.seated = 0.0
	p.roll = 0.0
	Game.ui.hint("")
	Sfx.hold = ""
	body.visible = true
	if who != "":
		var her: Woman = Game.women[who]
		her.give = {}
		her.close = false
	queue_free()

class_name Player
extends CharacterBody3D
## You: first person. WASD, Shift to run, Space to jump, swimming, E to use or talk.

const EYE := 1.66
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var free := true                 # you can move and look
var target := {}                 # what E would do now: {kind: "woman"/"use", ...}
var swim := false
var _bob := 0.0
var _step := 0.0
var _eye := EYE
var _look = null                 # Vector3 or Woman: the eyes are led there (dialogue)
var _look_fov := 0.0
var _lead := Vector2.ZERO        # small free look while led
var attrs: CameraAttributesPractical
var _dof := 0.0
var slide_to = null              # Vector3: walked there by the scene
var dip := 0.0                  # looks this much lower than her eyes, to see the hands
var wobble := 0.0                # The Look
var _was_floor := true
var _fall := 0.0
var _fill: Array[OmniLight3D] = []
var push := Vector3.ZERO        # wind
var shake := 0.0
var roll := 0.0
var riding := false             # on the jet ski: it moves you
var seated := 0.0                # eye height lowered
var sitting := false             # on a bench: you look round, nothing else

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.28
	c.height = 1.75
	cs.shape = c
	cs.position.y = 0.875
	add_child(cs)
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.45
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 4000.0
	cam.fov = Settings.v["fov"]
	add_child(cam)
	cam.position.y = EYE
	for r in [2.6, 7.5]:                   # a little light on faces when it's dark: one for her, one for the company
		var l := OmniLight3D.new()
		l.omni_range = r
		l.light_cull_mask = Woman.LAYER
		l.light_color = Color(1.0, 0.84, 0.70)
		l.light_specular = 0.25
		l.light_volumetric_fog_energy = 0.0
		l.light_energy = 0.0
		l.top_level = true
		add_child(l)
		_fill.append(l)
	attrs = CameraAttributesPractical.new()
	attrs.dof_blur_amount = 0.07
	cam.attributes = attrs
	var ears := AudioListener3D.new()
	cam.add_child(ears)

func place(p: Vector3, yaw_ := 0.0, pitch_ := 0.0) -> void:
	var g := World.me.height(p.x, p.z) if World.me and World.me.heights.size() else p.y
	if p.y < g + 0.05 and p.y > g - 2.5:
		p.y = g + 0.05                     # never inside a slope
	global_position = p
	velocity = Vector3.ZERO
	slide_to = null
	yaw = yaw_
	pitch = pitch_
	reset_physics_interpolation()

func face(p: Vector3) -> void:
	var d := p - (global_position + Vector3(0, EYE, 0))
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())

## Lead the eyes to somebody and come closer, for a talk. null: let go.
func attend(who, fov := 42.0) -> void:
	if who is Woman and who.speed < 0.1 and not (who as Woman).fixed():      # she doesn't talk over her shoulder
		var d: Vector3 = global_position - (who as Woman).global_position
		d.y = 0.0
		if d.length() > 0.3 and (-(who as Woman).global_basis.z).angle_to(d) > 1.2:
			(who as Woman).face_to(global_position)
	_look = who
	_look_fov = fov
	_lead = Vector2.ZERO

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.0021 * float(Settings.v["mouse"]) * (cam.fov / 78.0)
		var m := (e as InputEventMouseMotion).relative * k
		if Settings.v["invert"]:
			m.y = -m.y
		if _look != null:
			_lead = (_lead + Vector2(-m.x, -m.y) * 0.6).limit_length(0.22 if wobble <= 0.0 else 0.27)
		elif free or sitting:
			yaw -= m.x
			pitch = clampf(pitch - m.y, -1.45, 1.45)

func eye() -> Vector3:
	return cam.global_position

func _physics_process(dt: float) -> void:
	var w: World = World.me
	if w == null or riding or sitting:
		return
	var in2 := Vector2.ZERO
	if free and _look == null:
		in2 = Input.get_vector("left", "right", "forward", "back")
	var run := Input.is_action_pressed("run")
	var wl := w.water(global_position + Vector3(0, 1.0, 0))
	if wl == -INF:
		wl = w.water(global_position + Vector3(0, 0.1, 0))
	var deep := wl - global_position.y if wl > -100.0 else -1.0
	swim = deep > 1.25
	var dir := Basis(Vector3.UP, yaw) * Vector3(in2.x, 0, in2.y)
	if slide_to != null:
		var d: Vector3 = (slide_to as Vector3) - global_position
		d.y = 0
		if d.length() < 0.06:
			slide_to = null
		else:
			dir = d.normalized() * minf(1.0, d.length() * 2.0)
			run = false
	var sp := 5.2 if run else 2.7
	if not is_on_floor() and not swim and push != Vector3.ZERO:
		sp *= 0.9
	if deep > 0.4:
		sp *= 0.62
	if swim:
		var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(in2.x, 0, in2.y)
		var up := 0.0
		if free and Input.is_action_pressed("jump"):
			up = 1.0
		var to := look * (2.4 if run else 1.7) + Vector3(0, up * 1.4, 0)
		var surface := wl - 1.38
		if absf(in2.y) < 0.1 or pitch > -0.25:
			to.y += clampf((surface - global_position.y) * 2.0, -0.6, 1.2)
		if global_position.y > surface + 0.05:
			to.y = minf(to.y, -0.4)
		velocity = velocity.lerp(to, 1.0 - exp(-dt * 2.8))
	else:
		var k := 1.0 - exp(-dt * (11.0 if is_on_floor() else 2.0))
		velocity.x = lerpf(velocity.x, dir.x * sp + push.x * minf(1.0, dir.length() + 0.25), k)
		velocity.z = lerpf(velocity.z, dir.z * sp + push.z * minf(1.0, dir.length() + 0.25), k)
		if is_on_floor():
			if free and _look == null and Input.is_action_just_pressed("jump"):
				velocity.y = 3.9
		else:
			velocity.y -= 11.0 * dt
			_fall = minf(_fall, velocity.y)
	if dir.length() > 0.1 and is_on_floor() and not swim:
		_climb(dir.normalized() * maxf(0.12, sp * dt))
	move_and_slide()
	var lim := Vector2(global_position.x, global_position.z)
	if lim.length() > 205.0:              # the current brings you back
		lim = lim.normalized() * 205.0
		global_position.x = lim.x
		global_position.z = lim.y
	if global_position.y < -30.0:
		place(w.spot("beach") + Vector3(0, 1, 0))
	if is_on_floor() and not _was_floor and _fall < -3.0:
		_steps(w, deep, 1.0)
	if is_on_floor():
		_fall = 0.0
	_was_floor = is_on_floor()
	var v := Vector2(velocity.x, velocity.z).length()
	if v > 0.4 and (is_on_floor() or swim):
		_step += v * dt
		_bob += v * dt
		if _step > (1.9 if swim else (2.1 if run else 1.45)):
			_step = 0.0
			if swim:
				Sfx.play("swim", -8.0, randf_range(0.9, 1.1))
			else:
				_steps(w, deep, 0.0)

## Up onto a deck or a step, up to knee height.
func _climb(d: Vector3) -> void:
	var up := Vector3(0, 0.46, 0)
	var t := global_transform
	if not test_move(t, d) or test_move(t, up) or test_move(t.translated(up), d):
		return
	var c := KinematicCollision3D.new()
	if test_move(t.translated(up + d), -up, c) and c.get_normal().y > 0.7:
		var h := up.y + c.get_travel().y
		if h > 0.02:
			global_position += d + Vector3(0, h + 0.01, 0)
			_eye -= h                          # the eyes follow smoothly

func _steps(w: World, deep: float, extra: float) -> void:
	var n := "step_" + w.surface(global_position.x, global_position.z)
	if deep > 0.06:
		n = "step_water"
	else:
		for i in get_slide_collision_count():
			var c := get_slide_collision(i).get_collider()
			if c is StaticBody3D and str((c as Node).name) != "Ground":
				var p := global_position
				n = "step_wood" if p.y > 12.0 or (c as Node).get_parent() is Places else "step_stone"
	Sfx.play(n, -13.0 + extra * 4.0, randf_range(0.92, 1.08))

func _process(dt: float) -> void:
	var fov: float = Settings.v["fov"]
	var dof := 0.0
	if _look != null:
		var p: Vector3 = _look if _look is Vector3 else (_look as Woman).eye_point() + Vector3(0, -0.055, 0)
		var d := p - cam.global_position
		var ty := atan2(-d.x, -d.z)
		var tp := atan2(d.y, Vector2(d.x, d.z).length())
		var k := 1.0 - exp(-dt * 3.6)
		if wobble > 0.0:
			var t := Time.get_ticks_msec() * 0.001
			_lead += Vector2(sin(t * 0.9) + sin(t * 1.73 + 1.0), sin(t * 1.21 + 2.0) * 0.7 + sin(t * 0.57)) * wobble * dt
			_lead = _lead.limit_length(0.27)
			_lead.y = maxf(_lead.y, -0.03)          # her face, always: the eyes drift aside or up
		else:
			_lead = _lead.lerp(Vector2.ZERO, 1.0 - exp(-dt * 0.8))
		yaw = lerp_angle(yaw, ty + _lead.x, k)
		pitch = lerpf(pitch, tp + _lead.y - dip, k)
		fov = _look_fov
		dof = d.length()
	cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-dt * 3.0))
	_dof = move_toward(_dof, 1.0 if dof > 0.0 else 0.0, dt * 1.6)
	attrs.dof_blur_far_enabled = _dof > 0.01
	if dof > 0.0:
		attrs.dof_blur_far_distance = dof + 0.7
		attrs.dof_blur_far_transition = 3.0
	attrs.dof_blur_amount = 0.075 * _dof
	var e := EYE - seated
	if swim:
		e = 1.5 + sin(Time.get_ticks_msec() * 0.0016) * 0.035
	_eye = lerpf(_eye, e, 1.0 - exp(-dt * 5.0))
	var bob := Vector3.ZERO
	if Settings.v["bob"] and not swim:
		var v := clampf(Vector2(velocity.x, velocity.z).length() / 5.0, 0.0, 1.0)
		bob = Vector3(cos(_bob * 2.1) * 0.016, sin(_bob * 4.2) * 0.022, 0) * v
	cam.position = Vector3(0, _eye, 0) + Basis(Vector3.UP, yaw) * bob
	shake = move_toward(shake, 0.0, dt * 1.6)
	var q := Time.get_ticks_msec() * 0.001
	cam.rotation = Vector3(pitch + sin(q * 19.0) * 0.006 * shake, yaw + sin(q * 13.0) * 0.005 * shake, sin(q * 7.0) * 0.012 * shake + roll)
	_light(dt)
	_aim()

func _light(dt: float) -> void:
	var w: World = World.me
	var on := 0.0
	var key := 0.0                         # by day: a soft light from the side, for shape
	if _look is Woman and w:
		on = clampf(w.night + w.storm * 0.35, 0.0, 1.0)
		key = lerpf(0.55 - 0.30 * smoothstep(8.0, 10.0, w.hour) * (1.0 - smoothstep(15.0, 17.0, w.hour)), 0.42, on)
		var e := (_look as Woman).eye_point()
		var to := (cam.global_position - e).normalized()
		_fill[0].global_position = e + to * 0.75 + to.cross(Vector3.UP) * lerpf(0.95, 0.45, on) + Vector3(0, 0.25, 0)
	_fill[1].global_position = cam.global_position + Vector3(0, 0.7, 0)
	_fill[0].light_energy = lerpf(_fill[0].light_energy, key, 1.0 - exp(-dt * 3.0))
	_fill[1].light_energy = lerpf(_fill[1].light_energy, on * 0.30, 1.0 - exp(-dt * 3.0))
	for l in _fill:
		l.visible = l.light_energy > 0.01

## What is in front of you.
func _aim() -> void:
	target = {}
	if not free or _look != null or Game.world == null or riding or not Game.heat.searching.is_empty():
		return
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var best := 0.72
	for id in Game.women:
		var w: Woman = Game.women[id]
		if not w.visible:
			continue
		var d := w.head_point() + Vector3(0, -0.15, 0) - from
		if d.length() < 3.0 + w.reach:
			d.y = clampf(fwd.y / maxf(Vector2(fwd.x, fwd.z).length(), 0.05) * Vector2(d.x, d.z).length(), d.y - 0.5, d.y)      # head to waist, wherever you look at her
			var a := d.normalized().dot(fwd) + 0.06
			if a > 0.80 and a - d.length() * 0.02 > best:      # of two in a line, the nearer
				best = a - d.length() * 0.02
				target = {"kind": "woman", "id": id, "text": "Talk to " + Game.WOMEN[id]["name"]}
	best = maxf(best, 0.80)
	for u in Build.uses:
		var d: Vector3 = (u["at"] as Vector3) - from
		if d.length() < float(u["reach"]) + 0.6:
			var a := d.normalized().dot(fwd)
			if a > best and (not (u["when"] as Callable).is_valid() or u["when"].call()):
				best = a
				target = {"kind": "use", "use": u, "text": u["text"]}

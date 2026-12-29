class_name DevMode
extends CanvasLayer
## Developer mode (Settings > Testing): F3 lets go of your body and flies anywhere, through walls too. The story stands still meanwhile;
## the hour and the weather change only for the eye and are put back afterwards.

const PLACES := [["villa", "Villa"], ["beach", "Beach"], ["bar", "Bar"], ["dock", "Dock"], ["lagoon", "Lagoon"], ["gazebo", "Gazebo"], ["lighthouse", "Lighthouse"], ["cliff", "Cliff"], ["cove", "Cove"], ["lab", "Lab"]]
var on := false
var cam := Camera3D.new()
var speed := 8.0                 # metres a second
var hour := 12.0
var storm := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _go := Vector3.ZERO
var _info: Label
var _help: Control
var _all: Control

func _init() -> void:
	name = "DevMode"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	cam.near = 0.05
	cam.far = 4000.0
	cam.top_level = true
	add_child(cam)
	_all = Kit.full(Control.new())
	_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_all)
	var v := Kit.vbox(8)
	v.position = Vector2(28, 24)
	_all.add_child(v)
	var p := Kit.panel(Color(0.05, 0.03, 0.06, 0.72), 12, 14)
	_info = Kit.label("", 20)
	p.add_child(_info)
	v.add_child(p)
	_help = Kit.panel(Color(0.05, 0.03, 0.06, 0.72), 12, 14)
	var where := ""
	for i in PLACES.size():
		where += "%d %s%s" % [(i + 1) % 10, PLACES[i][1], "\n" if i == 4 else "   "]
	_help.add_child(Kit.label("W A S D  fly     E / Space  up     Q / Ctrl  down\nShift  faster     Wheel  speed     [ ]  hour     R  storm\n%s\nEnter  stand here     H  hide this     F3 / Esc  back to where you were" % where, 18))
	v.add_child(_help)
	visible = false

func can() -> bool:
	return Game.mode == "play" and bool(Settings.v["dev"]) and Game.world != null

func start() -> void:
	var from: Camera3D = Game.player.cam
	cam.global_transform = Transform3D(Basis.IDENTITY, from.global_position)
	cam.fov = Settings.v["fov"]
	_yaw = Game.player.yaw
	_pitch = Game.player.pitch
	_go = Vector3.ZERO
	hour = fposmod(float(Game.s["hour"]), 24.0)
	storm = Game.world.storm
	on = true
	visible = true
	_all.visible = true
	Game.set_mode("dev")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.player.set_physics_process(false)
	cam.make_current()

## `here`: you come down under the camera; otherwise you are where you were.
func stop(here := false) -> void:
	on = false
	visible = false
	Game.world.set_hour(Game.s["hour"])
	Game.world.set_storm(_was_storm, true)
	if here:
		Game.player.place(_ground(cam.global_position), _yaw, clampf(_pitch, -1.2, 1.2))
	Game.player.set_physics_process(true)
	Game.player.cam.make_current()
	Game.set_mode("play")
var _was_storm := 0.0

func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 400, 0), 1)
	var r := Game.world.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		return (r["position"] as Vector3) + Vector3(0, 0.05, 0)
	return Vector3(p.x, Game.world.height(p.x, p.z) + 0.1, p.z)          # under the ground: up onto it

func jump(i: int) -> void:
	var s: Vector3 = Game.world.spot(PLACES[i][0])
	var g := maxf(s.y, Game.world.height(s.x, s.z))
	var best := INF
	for i_ in 16:                              # from the lowest side, where nothing is in the way
		var o := Vector3(0, 0, 26).rotated(Vector3.UP, TAU * i_ / 16.0)
		var h := maxf(0.0, maxf(Game.world.height(s.x + o.x, s.z + o.z), Game.world.height(s.x + o.x * 0.5, s.z + o.z * 0.5)))
		if h < best - 0.05:
			best = h
			cam.global_position = Vector3(s.x + o.x, maxf(g + 11.0, h + 6.0), s.z + o.z)
	var d := Vector3(s.x, g + 2.0, s.z) - cam.global_position
	_yaw = atan2(-d.x, -d.z)
	_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	_go = Vector3.ZERO

func _input(e: InputEvent) -> void:
	if Reports.open:
		return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_F3:
		if on:
			stop()
		elif can():
			_was_storm = Game.world.storm
			start()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not on:
		return
	if e is InputEventMouseMotion:
		var m := (e as InputEventMouseMotion).relative * 0.0021 * float(Settings.v["mouse"])
		_yaw -= m.x
		_pitch = clampf(_pitch - (-m.y if Settings.v["invert"] else m.y), -1.55, 1.55)
	elif e is InputEventMouseButton and e.pressed:
		var b := (e as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 1.25, 150.0)
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 1.25, 0.5)
	elif e is InputEventKey and e.pressed:
		var k := (e as InputEventKey).physical_keycode
		if k == KEY_BRACKETLEFT or k == KEY_BRACKETRIGHT:
			hour = fposmod(hour + (0.25 if k == KEY_BRACKETRIGHT else -0.25), 24.0)
			Game.world.set_hour(hour)
		elif not e.echo:
			match k:
				KEY_ESCAPE:
					stop()
				KEY_ENTER, KEY_KP_ENTER:
					stop(true)
				KEY_H:
					_all.visible = not _all.visible
				KEY_R:
					storm = 0.0 if storm > 0.5 else 1.0
					Game.world.set_storm(storm)
				_:
					if k >= KEY_0 and k <= KEY_9:
						jump((k - KEY_1 + 10) % 10)
	get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if not on:
		return
	var key := func(k: Key) -> float: return 1.0 if Input.is_physical_key_pressed(k) else 0.0
	var flat := Input.get_vector("left", "right", "forward", "back")
	var up: float = maxf(key.call(KEY_E), key.call(KEY_SPACE)) - maxf(key.call(KEY_Q), key.call(KEY_CTRL))
	cam.global_basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	var want := (cam.global_basis * Vector3(flat.x, 0, flat.y) + Vector3(0, up, 0)).limit_length(1.0) * speed * (4.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	_go = _go.lerp(want, 1.0 - exp(-dt * 9.0))
	cam.global_position = (cam.global_position + _go * dt).clamp(Vector3(-600, -30, -600), Vector3(600, 400, 600))
	var p := cam.global_position
	_info.text = "Developer mode   x %.1f   y %.1f   z %.1f   (%.1f over the ground)\n%02d:%02d   %.1f m/s   %d fps" % [p.x, p.y, p.z, p.y - Game.world.height(p.x, p.z), int(hour), int(fposmod(hour, 1.0) * 60.0), speed, Engine.get_frames_per_second()]

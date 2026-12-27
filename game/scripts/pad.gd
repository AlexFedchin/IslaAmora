extends Node
## A controller does everything a mouse does: the right stick looks round, and where there is a pointer (minigames) it moves it;
## A clicks, LT is the right button, the shoulders are the wheel. `used`: the last thing touched was a pad, so hints show its buttons.

var used := false
var _lt := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.4):
		used = true
	elif e is InputEventKey or (e is InputEventMouseMotion and e.device != -9 and (e as InputEventMouseMotion).relative.length() > 3.0):
		used = false
	if not e is InputEventJoypadButton or Game.mode not in ["mini", "photo"] or Reports.open:
		return
	var b := (e as InputEventJoypadButton).button_index
	if b == JOY_BUTTON_A:
		_click(MOUSE_BUTTON_LEFT, e.pressed)
	elif e.pressed and b in [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER]:
		_click(MOUSE_BUTTON_WHEEL_UP if b == JOY_BUTTON_RIGHT_SHOULDER else MOUSE_BUTTON_WHEEL_DOWN, true)

func _click(i: MouseButton, down: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = i
	m.pressed = down
	m.device = -9
	m.position = get_viewport().get_mouse_position()
	m.global_position = m.position
	get_viewport().push_input(m, true)

static func curve(v: Vector2) -> Vector2:
	var l := v.length()
	return Vector2.ZERO if l < 0.16 else v / l * pow((minf(l, 1.0) - 0.16) / 0.84, 1.8)

func _process(dt: float) -> void:
	if Input.get_connected_joypads().is_empty():
		return
	var id: int = Input.get_connected_joypads()[0]
	var v := curve(Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y)))
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if v != Vector2.ZERO:
			var m := InputEventMouseMotion.new()
			m.relative = v * dt * 1150.0
			m.device = -9
			Input.parse_input_event(m)
	elif Game.mode == "mini":
		v += curve(Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)))
		if v != Vector2.ZERO:
			var vp := get_viewport()
			vp.warp_mouse((vp.get_mouse_position() + v * dt * 1100.0).clamp(Vector2.ZERO, vp.get_visible_rect().size - Vector2.ONE))
	var lt := Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT) > 0.5
	if lt != _lt:
		_lt = lt
		if Game.mode in ["mini", "photo"]:
			_click(MOUSE_BUTTON_RIGHT, lt)

func rumble(weak: float, strong: float, secs: float) -> void:
	if used and bool(Settings.v["rumble"]) and not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(Input.get_connected_joypads()[0], clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), secs)

func key(k: String) -> String:
	return ({"E": "A", "Tab": "Y", "S": "B"}.get(k, k) as String) if used else k

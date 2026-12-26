class_name Flame
extends Node3D
## Fire: a few flickering sheets, embers, and a light that breathes.

var light: OmniLight3D
var base := 1.0
var _t := randf() * 50.0
var size := 1.0
static var _m: ShaderMaterial

static func make(s: float, o := {}) -> Flame:
	var f := Flame.new()
	f.size = s
	f.base = o.get("light", 1.6 + s * 1.2)
	f.set_meta("o", o)
	return f

func _ready() -> void:
	if _m == null:
		_m = ShaderMaterial.new()
		_m.shader = load("res://shaders/flame.gdshader")
		_m.set_shader_parameter("noise", Mats.noise("rgb"))
	for i in 3:
		var g := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 0.95) * size
		q.center_offset = Vector3(0, 0.42 * size, 0)
		q.material = _m
		g.mesh = q
		g.rotation.y = i * PI / 3.0
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.visibility_range_end = 120.0
		add_child(g)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.52, 0.20)
	light.omni_range = 4.0 + size * 5.0
	light.omni_attenuation = 1.3
	light.position.y = 0.5 * size
	light.shadow_enabled = size > 1.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 50.0
	add_child(light)
	if size > 0.9:
		var p := GPUParticles3D.new()
		p.amount = 26
		p.lifetime = 2.6
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.18 * size
		pm.direction = Vector3.UP
		pm.spread = 16.0
		pm.initial_velocity_min = 0.7
		pm.initial_velocity_max = 1.9
		pm.gravity = Vector3(0.12, 0.3, 0)
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.7
		pm.turbulence_noise_scale = 2.0
		var c := Curve.new()
		c.add_point(Vector2(0, 1))
		c.add_point(Vector2(1, 0))
		var ct := CurveTexture.new()
		ct.curve = c
		pm.scale_curve = ct
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.026, 0.026)          # most of it is glow
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(4.0, 1.5, 0.35)
		var dot := GradientTexture2D.new()
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(1.0, 0.5)
		dot.gradient = Gradient.new()
		dot.gradient.set_color(0, Color.WHITE)
		dot.gradient.set_color(1, Color(1, 1, 1, 0))
		dot.gradient.add_point(0.3, Color(1, 1, 1, 0.75))
		m.albedo_texture = dot
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		q.material = m
		p.draw_pass_1 = q
		p.visibility_aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 5, 4))
		add_child(p)

func _process(dt: float) -> void:
	_t += dt
	var day := 1.0 - World.me.night if World.me else 0.0
	var on: bool = World.me == null or World.me.hour > 17.6 or World.me.hour < 7.0 or World.me.storm > 0.5 or get_meta("o").has("always")
	if visible != on:
		visible = on
	if not on:
		return
	light.light_energy = base * (0.82 + 0.12 * sin(_t * 9.1) + 0.08 * sin(_t * 23.7 + 1.0)) * lerpf(1.0, 0.35, day)

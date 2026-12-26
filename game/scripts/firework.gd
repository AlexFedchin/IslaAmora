class_name Firework
extends Node3D
## One rocket: it rises, bursts, and is reflected by the sea.
static func launch(parent: Node3D, from: Vector3) -> void:
	var f := Firework.new()
	parent.add_child(f)
	f.global_position = from + Vector3(0, 2, 0)

func _ready() -> void:
	var c: Color = [Color(1.0, 0.55, 0.3), Color(1.0, 0.35, 0.55), Color(0.5, 0.75, 1.0), Color(1.0, 0.85, 0.45), Color(0.75, 0.5, 1.0)][randi() % 5]
	var top := global_position + Vector3(randf_range(-8, 8), randf_range(48, 74), 0)
	var trail := _dots(40, 0.6, c.lerp(Color.WHITE, 0.5), 1.5, false)
	add_child(trail)
	var tw := create_tween()
	tw.tween_property(self, "global_position", top, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	trail.emitting = false
	Sfx.play("firework", randf_range(-10.0, -4.0), randf_range(0.85, 1.1))
	add_child(_dots(260, 2.6, c, 15.0, true))
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = 160.0
	l.light_energy = 14.0
	add_child(l)
	var t2 := create_tween()
	t2.tween_property(l, "light_energy", 0.0, 1.6)
	await get_tree().create_timer(3.4).timeout
	queue_free()

func _dots(n: int, life: float, c: Color, speed: float, burst: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = burst
	p.explosiveness = 1.0 if burst else 0.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = speed * 0.72
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -3.2, 0)
	pm.damping_min = speed * 0.28
	pm.damping_max = speed * 0.32
	var cu := Curve.new()
	cu.add_point(Vector2(0, 1))
	cu.add_point(Vector2(0.6, 0.8))
	cu.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = cu
	pm.scale_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.42)
	var m := Mats.lamp(c, 7.0).duplicate() as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * 5.0
	m.albedo_texture = Places.soft()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.draw_pass_1 = q
	return p

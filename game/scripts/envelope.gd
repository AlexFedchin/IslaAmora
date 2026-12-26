class_name Envelope
extends Node3D
## One of Lucia's letters: a yellowed envelope with a red seal and a slow glimmer.
func _ready() -> void:
	var g := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.24, 0.006, 0.16)
	b.material = Mats.flat(Color(0.86, 0.76, 0.56), 0.9)
	g.mesh = b
	g.rotation = Vector3(0.04, 0.5, 0)
	add_child(g)
	var s := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.018
	c.bottom_radius = 0.02
	c.height = 0.01
	c.material = Mats.flat(Color(0.55, 0.05, 0.06), 0.35)
	s.mesh = c
	s.position.y = 0.006
	g.add_child(s)
	var p := GPUParticles3D.new()
	p.amount = 10
	p.lifetime = 2.4
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.gravity = Vector3(0, 0.08, 0)
	pm.scale_min = 0.5
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.014)
	var m := Mats.lamp(Color(1.0, 0.8, 0.45), 4.0).duplicate() as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.45)
	l.light_energy = 0.35
	l.omni_range = 1.6
	l.position.y = 0.25
	add_child(l)

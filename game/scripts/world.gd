class_name World
extends Node3D
## The island: ground, sea, sky, plants, weather and the time of day.
## data/island.* comes from dev/world/island.py.

signal progress(part: float, what: String)

const SIZE := 512
const N := SIZE + 1
const SPRING := 9.30           # the water of the hot spring (dev/world/island.py)
static var me: World

var data := {}
var heights := PackedFloat32Array()
var hour := 9.0
var storm := 0.0               # 0 calm, 1 the storm of day six
var _storm_to := 0.0
var shower := 0.0              # falling stars
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_m: ShaderMaterial
var sea_m: ShaderMaterial
var sea: MeshInstance3D
var stills: Array[ShaderMaterial] = []
var lamps: Array = []          # [light, energy]: lit from dusk to dawn
var glows: Array = []          # [material, energy]
var night := 0.0
var power := true              # false in the storm: electric lamps are off
var villa: Node3D
var places: Node3D
var nooks: Nooks
var life: Node3D
var rain: GPUParticles3D
var under := false             # the camera is below the surface
var _flash := 0.0
var _next_flash := 6.0
var _hmap: ImageTexture
var _mask_t: ImageTexture
var ground_m: ShaderMaterial
var lawn: Lawn

func _init() -> void:
	me = self
	name = "World"

func height(x: float, z: float) -> float:
	var u := clampf(x + SIZE * 0.5, 0.0, SIZE - 0.001)
	var v := clampf(z + SIZE * 0.5, 0.0, SIZE - 0.001)
	var i := int(u)
	var j := int(v)
	var a := j * N + i
	return lerpf(lerpf(heights[a], heights[a + 1], u - i), lerpf(heights[a + N], heights[a + N + 1], u - i), v - j)

func spot(n: String) -> Vector3:
	var p: Array = data["spots"][n]
	return Vector3(p[0], p[1], p[2])

func build() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/island.json"))
	heights = FileAccess.get_file_as_bytes("res://data/island_h.bin").to_float32_array()
	progress.emit(0.05, "Raising the island")
	await get_tree().process_frame
	_sky()
	_ground()
	_sea()
	await get_tree().process_frame
	progress.emit(0.15, "Planting palms")
	await _plants()
	lawn = Lawn.new()
	add_child(lawn)
	lawn.build(self, _mask_im, _hmap, _mask_t)
	progress.emit(0.5, "Building the villa")
	await get_tree().process_frame
	villa = Villa.new()
	add_child(villa)
	await villa.build()
	progress.emit(0.7, "Setting up the beach bar")
	await get_tree().process_frame
	places = Places.new()
	add_child(places)
	await places.build()
	nooks = Nooks.new()
	add_child(nooks)
	await nooks.build()
	progress.emit(0.85, "Waking the parrots")
	await get_tree().process_frame
	life = Life.new()
	add_child(life)
	life.build()
	_weather()
	_shine()
	for m: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):      # anything that sways would have the lamps redraw their shadows every frame
		if _sways(m):
			m.layers = 2
	set_hour(hour)

func _sways(m: GeometryInstance3D) -> bool:
	if m is GPUParticles3D or m is CPUParticles3D:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return true
	if m.material_override:
		return m.material_override is ShaderMaterial
	var mesh: Mesh = m.mesh if m is MeshInstance3D else (m.multimesh.mesh if m is MultiMeshInstance3D else null)
	if mesh == null:
		return false
	for i in mesh.get_surface_count():
		var k: Material = m.get_active_material(i) if m is MeshInstance3D else mesh.surface_get_material(i)
		if k is ShaderMaterial:
			return true
	return false

# ------------------------------------------------------------------ ground
func _ground() -> void:
	var im := Image.create_from_data(N, N, false, Image.FORMAT_RF, heights.to_byte_array())
	_hmap = ImageTexture.create_from_image(im)
	var mi := Image.new()
	mi.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/island_mask.bin"))
	mi.generate_mipmaps()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("heights", _hmap)
	_mask_im = mi
	_mask_t = ImageTexture.create_from_image(mi)
	m.set_shader_parameter("mask", _mask_t)
	ground_m = m
	m.set_shader_parameter("noise", Mats.noise("rgb"))
	m.set_shader_parameter("patches", Mats.noise("rgb"))
	var of := {"sand": "Ground080", "lawn": "Grass004", "soil": "Ground037", "leaf": "Ground023", "rock": "Rock030", "path": "Ground054"}
	for k: String in of:
		var t: String = of[k]
		m.set_shader_parameter(k + "_c", Mats.tex(t))
		m.set_shader_parameter(k + "_n", Mats.tex(t, "NormalGL"))
		m.set_shader_parameter(k + "_r", Mats.tex(t, "Roughness"))
	var c := 64
	for cz in SIZE / c:
		for cx in SIZE / c:
			var x0 := cx * c - SIZE / 2
			var z0 := cz * c - SIZE / 2
			var lo := INF
			var hi := -INF
			for j in range(0, c + 1, 2):
				for i in range(0, c + 1, 2):
					var h := heights[(cz * c + j) * N + cx * c + i]
					lo = minf(lo, h)
					hi = maxf(hi, h)
			var p := PlaneMesh.new()
			p.size = Vector2(c, c)
			var detail := c if hi > -4.0 else 16
			p.subdivide_width = detail - 1
			p.subdivide_depth = detail - 1
			p.material = m
			var g := MeshInstance3D.new()
			g.mesh = p
			g.position = Vector3(x0 + c * 0.5, 0, z0 + c * 0.5)
			g.custom_aabb = AABB(Vector3(-c * 0.5, lo - 1.0, -c * 0.5), Vector3(c, hi - lo + 2.0, c))
			g.gi_mode = GeometryInstance3D.GI_MODE_STATIC if hi > 0.0 else GeometryInstance3D.GI_MODE_DISABLED
			add_child(g)
	var far := MeshInstance3D.new()              # the sea floor beyond
	var fp := PlaneMesh.new()
	fp.size = Vector2(6000, 6000)
	fp.material = Mats.flat(Color(0.10, 0.16, 0.16), 1.0)
	far.mesh = fp
	far.position.y = -27.0
	add_child(far)
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("step", "ground")
	var shape := HeightMapShape3D.new()
	shape.map_width = N
	shape.map_depth = N
	shape.map_data = heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

## What is underfoot: sand, grass or stone (for footsteps).
var _mask_im: Image
func surface(x: float, z: float) -> String:
	if _mask_im == null:
		_mask_im = Image.new()
		_mask_im.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/island_mask.bin"))
	var c := _mask_im.get_pixel(clampi(int((x + 256.0) * 2.0), 0, 1024), clampi(int((z + 256.0) * 2.0), 0, 1024))
	return "sand" if c.r > 0.5 else ("grass" if c.b < 0.5 else "sand")

# --------------------------------------------------------------------- sea
func _sea() -> void:
	sea_m = ShaderMaterial.new()
	sea_m.shader = load("res://shaders/sea.gdshader")
	sea_m.set_shader_parameter("heights", _hmap)
	sea_m.set_shader_parameter("waves_a", Mats.noise("wave"))
	sea_m.set_shader_parameter("foam_t", Mats.noise("foam"))
	sea_m.render_priority = -1
	var st := SurfaceTool.new()                  # rings that get wider with distance
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 192
	var rings := 170
	st.add_vertex(Vector3.ZERO)
	var r := 0.5
	for i in rings:
		for k in seg:
			var a := TAU * k / seg
			st.add_vertex(Vector3(cos(a) * r, 0, sin(a) * r))
		r += maxf(0.45, r * 0.0445)
	for k in seg:
		st.add_index(0)
		st.add_index(1 + k)
		st.add_index(1 + (k + 1) % seg)
	for i in rings - 1:
		for k in seg:
			var a := 1 + i * seg + k
			var b := 1 + i * seg + (k + 1) % seg
			for q in [a, a + seg, b, b, a + seg, b + seg]:
				st.add_index(q)
	var mesh := st.commit()
	mesh.surface_set_material(0, sea_m)
	sea = MeshInstance3D.new()
	sea.mesh = mesh
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	sea.custom_aabb = AABB(Vector3(-4000, -3, -4000), Vector3(8000, 6, 8000))
	add_child(sea)

func still(size: Vector2, at: Vector3, o := {}) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pool.gdshader")
	m.set_shader_parameter("waves_a", Mats.noise("wave"))
	m.set_shader_parameter("foam_t", Mats.noise("foam"))
	for k in o:
		if k != "round":
			m.set_shader_parameter(k, o[k])
	stills.append(m)
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	p.material = m
	g.mesh = p
	g.position = at
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(g)
	return g

## Height of the water at this place, or -INF.
func water(p: Vector3) -> float:
	if absf(p.x + 4.0) < 9.9 and p.z > 9.1 and p.z < 17.0 and p.y > 6.5:
		return 8.86
	var l := spot("lagoon")
	if Vector2(p.x - l.x, p.z - l.z).length() < 21.0 and p.y > 5.0:
		return 9.55
	var h := spot("spring")
	if Vector2((p.x - h.x) / 1.25, p.z - h.z).length() < 4.2 and p.y > 5.0:
		return SPRING
	return 0.0 if height(p.x, p.z) < 0.5 else -INF

## Rings around everybody who is in the water, and around you.
var _rings := PackedVector4Array()
var _lull := 0.0
func _ripples() -> void:
	if Game.player and Game.player.get_parent():
		_lull = move_toward(_lull, 1.0 if Game.player.swim else 0.0, get_process_delta_time() * 0.8)
		sea_m.set_shader_parameter("lull", Vector3(Game.player.global_position.x, Game.player.global_position.z, _lull))
	var r := PackedVector4Array()
	r.resize(8)
	var i := 0
	var all := (Game.women as Dictionary).values() if "women" in Game else []
	if Game.player and Game.player.get_parent():
		all.append(Game.player)
	for b: Node3D in all:
		if i >= 8 or not b.visible or not b.is_inside_tree():
			continue
		var at: Vector3 = (b as Woman).body_point() if b is Woman else b.global_position
		var w := water(at + Vector3(0, 0.2, 0))
		if w < -100.0:
			continue
		var top: float = at.y + (0.45 if b is Woman else 1.6)
		if top < w - 0.1 or b.global_position.y > w - 0.12 and not (b is Woman and (b as Woman).afloat()):
			continue
		var v: float = (b as Woman).speed if b is Woman else Vector2(b.velocity.x, b.velocity.z).length()
		r[i] = Vector4(at.x, at.z, clampf(0.35 + v * 0.55, 0.0, 1.3), 0.0)
		i += 1
	if i == 0 and _rings.size() and _rings[0].z == 0.0:
		return
	_rings = r
	sea_m.set_shader_parameter("rings", r)
	for m in stills:
		m.set_shader_parameter("rings", r)

# --------------------------------------------------------------------- sky
func _sky() -> void:
	sky_m = ShaderMaterial.new()
	sky_m.shader = load("res://shaders/sky.gdshader")
	sky_m.set_shader_parameter("noise", Mats.noise("cloud"))
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_m
	env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.22
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.ssil_enabled = false
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN          # soft light does nothing against a dark sky
	env.glow_bloom = 0.0
	env.glow_hdr_luminance_cap = 8.0
	for l: Array in [[1, 0.0], [2, 0.5], [3, 0.9], [4, 0.8], [5, 0.5], [6, 0.2], [7, 0.0]]:
		env.set_glow_level(l[0] - 1, l[1])
	env.fog_enabled = true
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_gi_inject = 0.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.55
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.17
	sun.directional_shadow_split_3 = 0.42
	sun.shadow_blur = 1.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.shadow_enabled = true
	moon.light_color = Color(0.62, 0.74, 1.0)
	moon.directional_shadow_max_distance = 70.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.light_specular = 0.8
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)

## hour: [sun colour, sun energy, sky top, mid, rim, cloud lit, cloud dark, sky energy, volumetric fog, glow]
const DAY := {
	0.0: ["000000", 0.0, "020410", "070d22", "121a34", "1c2438", "060812", 0.9, 0.012, 0.0],
	4.8: ["000000", 0.0, "040818", "121a38", "33304c", "2c3048", "0a0c18", 0.9, 0.014, 0.0],
	6.0: ["ff8a4a", 0.5, "24386e", "8a7a9c", "f2a070", "f6b49a", "5a5474", 0.9, 0.012, 1.0],
	7.2: ["ffd0a0", 1.6, "2f69b6", "96b8d4", "fbdcb8", "ffecd8", "949cb0", 1.0, 0.007, 1.0],
	9.5: ["fff0da", 2.4, "1f62b8", "78b4e0", "d6e8ea", "ffffff", "b4c0cc", 1.05, 0.0018, 0.8],
	13.0: ["fff6e6", 2.8, "1a5cb2", "6cb0e0", "cde6ea", "ffffff", "b8c2cc", 1.1, 0.0010, 0.7],
	16.0: ["ffeccc", 2.5, "2060ae", "7cb4d8", "e4e6d8", "fffaf0", "acb4c0", 1.05, 0.0018, 0.9],
	17.6: ["ffd09a", 2.1, "2e62aa", "a8bac8", "ffdca4", "ffe8c8", "9c98a8", 1.0, 0.006, 1.2],
	18.7: ["ffb070", 1.6, "3a5a9a", "c8a0ac", "ffb878", "ffb890", "7c6684", 0.95, 0.009, 1.5],
	19.4: ["ff8a56", 0.7, "2a3c78", "9a7098", "ff945c", "f48a90", "4c4068", 0.88, 0.011, 1.3],
	20.2: ["ff6a44", 0.0, "101a46", "3a3c70", "a8627c", "744e74", "1e1e3a", 0.85, 0.011, 0.3],
	21.2: ["000000", 0.0, "040820", "0c1636", "242a50", "26304a", "080a18", 0.9, 0.012, 0.0],
	24.0: ["000000", 0.0, "020410", "070d22", "121a34", "1c2438", "060812", 0.9, 0.012, 0.0],
}

func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	var ks := DAY.keys()
	var i := 0
	while i < ks.size() - 2 and ks[i + 1] <= hour:
		i += 1
	var a: Array = DAY[ks[i]]
	var b: Array = DAY[ks[i + 1]]
	var t: float = (hour - ks[i]) / (ks[i + 1] - ks[i])
	var c := func(k: int) -> Color: return Color(a[k]).srgb_to_linear().lerp(Color(b[k]).srgb_to_linear(), t)
	var f := func(k: int) -> float: return lerpf(a[k], b[k], t)
	# the sun rises over the ridge in the east and sets over the sea in the south-west
	var part := clampf((hour - 5.7) / (19.75 - 5.7), -0.05, 1.05)
	var east := Vector3(0.95, 0, -0.3)
	var west := Vector3(-0.60, 0, 0.80)
	var dir := (east.slerp(west, part) if part < 1.0 else west).normalized()
	dir = (dir * cos(sin(part * PI) * 1.12) + Vector3.UP * sin(sin(part * PI) * 1.12)).normalized()
	if part <= 0.0 or part >= 1.0:
		dir.y = -0.06
	sun.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var gloom := 1.0 - storm * 0.88
	sun.light_color = (c.call(0) as Color).linear_to_srgb()
	sun.light_energy = f.call(1) * gloom
	sun.visible = sun.light_energy > 0.01
	night = clampf((smoothstep(19.2, 20.6, hour) if hour > 12.0 else 1.0 - smoothstep(5.2, 6.6, hour)), 0.0, 1.0)
	var mt := fposmod(hour - 19.5, 24.0) / 10.0
	var md := Vector3(cos(0.5 + mt * 1.9) , 0.55 + sin(clampf(mt, 0.0, 1.0) * PI) * 0.4, 0.75).normalized()
	moon.look_at_from_position(Vector3.ZERO, -md, Vector3.UP)
	moon.light_energy = 0.62 * night * (1.0 - storm * 0.8)
	moon.visible = moon.light_energy > 0.01
	var grey := Color(0.085, 0.10, 0.125) * lerpf(1.0, 0.14, night)
	var g := func(q: Color, k: float) -> Color: return q.lerp(grey, storm * k).linear_to_srgb()
	sky_m.set_shader_parameter("top", g.call(c.call(2), 0.9))
	sky_m.set_shader_parameter("mid", g.call(c.call(3), 0.92))
	sky_m.set_shader_parameter("rim", g.call(c.call(4), 0.9))
	sky_m.set_shader_parameter("cloud_lit", g.call(c.call(5), 0.75))
	sky_m.set_shader_parameter("cloud_dark", g.call(c.call(6) * lerpf(1.0, 0.5, storm), 0.6))
	sky_m.set_shader_parameter("sun_c", (c.call(0) as Color).linear_to_srgb())
	sky_m.set_shader_parameter("sun_at", dir)
	sky_m.set_shader_parameter("moon_at", md)
	sky_m.set_shader_parameter("cover", lerpf(0.42, 1.0, storm))
	sky_m.set_shader_parameter("stars", night * (1.0 - storm))
	sky_m.set_shader_parameter("glow", f.call(9) * gloom)
	sky_m.set_shader_parameter("shower", shower)
	sky_m.set_shader_parameter("energy", f.call(7))
	env.ambient_light_energy = lerpf(0.80, 1.5, night) * lerpf(1.0, 0.85, storm)
	env.adjustment_contrast = lerpf(1.13, 1.04, night)          # AgX is soft: full daylight wants more
	env.adjustment_saturation = lerpf(1.22, 1.12, night)
	if Game.ui:
		(Game.ui.vignette.material as ShaderMaterial).set_shader_parameter("amount", lerpf(0.13, 0.28, night))
	env.ambient_light_color = Color(0.86, 0.84, 0.80).lerp((c.call(4) as Color).linear_to_srgb(), 0.35).lerp(Color(0.17, 0.22, 0.40), night)
	var rim: Color = (c.call(4) as Color).lerp(grey, storm)
	env.fog_light_color = rim.lerp(c.call(3), 0.45).linear_to_srgb()
	env.fog_light_energy = 0.75
	env.fog_density = lerpf(lerpf(0.0004, 0.0008, night), 0.0065, storm)
	env.volumetric_fog_density = f.call(8) * (1.0 + storm * 0.8)
	env.volumetric_fog_albedo = Color(0.95, 0.96, 1.0)
	sun.light_volumetric_fog_energy = 1.3
	moon.light_volumetric_fog_energy = 0.8
	RenderingServer.global_shader_parameter_set("night", night)
	RenderingServer.global_shader_parameter_set("sun_dir", dir)
	RenderingServer.global_shader_parameter_set("wind", lerpf(0.35, 1.5, storm))
	RenderingServer.global_shader_parameter_set("wet", storm)
	var bright := clampf(sun.light_energy * 0.32 + 0.10, 0.02, 1.0) * lerpf(1.0, 0.10, night)
	sea_m.set_shader_parameter("light", bright)
	sea_m.set_shader_parameter("swell", lerpf(1.0, 2.6, storm))
	for m in stills:
		m.set_shader_parameter("light", bright)
	light_lamps()

func light_lamps() -> void:
	var on := maxf(night, clampf((storm - 0.4) * 1.5, 0.0, 0.8))
	on = maxf(on, smoothstep(17.8, 19.2, hour) if hour > 12.0 else 0.0)
	for l in lamps:
		var e: float = l[1] * on * (1.0 if power or l[2] else 0.0)
		(l[0] as Light3D).light_energy = e
		(l[0] as Light3D).visible = e > 0.01
	env.glow_intensity = lerpf(0.30, 0.85, on)                         # by day only the sparks on the water, at night every lamp
	env.glow_hdr_threshold = lerpf(1.8, 0.95, on)
	for fire: bool in _halo_m:
		(_halo_m[fire] as ShaderMaterial).set_shader_parameter("on", on * (1.0 if power or fire else 0.0))
	for l in glows:
		(l[0] as StandardMaterial3D).emission_energy_multiplier = l[1] * on * (1.0 if power or l[2] else 0.0)

## A lamp that comes on at dusk. `fire`: it needs no electricity.
func lamp(at: Vector3, c: Color, energy: float, reach: float, o := {}) -> Light3D:
	var l: Light3D
	if o.has("spot"):
		l = SpotLight3D.new()
		l.spot_range = reach
		l.spot_angle = o["spot"]
		l.rotation = Vector3(-PI / 2, 0, 0)
	else:
		l = OmniLight3D.new()
		l.omni_range = reach
		l.omni_attenuation = 1.4
	l.position = at
	l.light_color = c
	l.light_energy = energy
	l.shadow_enabled = o.get("shadow", false)
	l.distance_fade_enabled = true
	l.distance_fade_begin = o.get("far", 45.0)
	l.distance_fade_length = 15.0
	l.distance_fade_shadow = 16.0
	l.shadow_caster_mask = 0xFFFFF ^ 2          # leaves are too many to redraw for every lamp
	l.light_volumetric_fog_energy = o.get("fog", 0.6)
	add_child(l)
	if not o.get("always", false):
		lamps.append([l, energy, o.get("fire", false)])
	return l

## A soft shine at a lamp. They are gathered while building and drawn together: electric ones, and fires.
var _halos := {false: [], true: []}
var _halo_m := {}
func halo(at: Vector3, size: float, c: Color, e := 0.25, fire := false) -> void:
	_halos[fire].append([at, size, Color(c.r, c.g, c.b, e)])

func _shine() -> void:
	for fire: bool in _halos:
		var list: Array = _halos[fire]
		if list.is_empty():
			continue
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/halo.gdshader")
		m.set_shader_parameter("flicker", 1.0 if fire else 0.0)
		_halo_m[fire] = m
		var q := QuadMesh.new()
		q.material = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = q
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(list[i][1])), list[i][0]))
			mm.set_instance_color(i, list[i][2])
		var g := MultiMeshInstance3D.new()
		g.multimesh = mm
		g.name = "Halos"
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.extra_cull_margin = 4.0
		add_child(g)

# ------------------------------------------------------------------ weather
func set_storm(v: float, now := false) -> void:
	_storm_to = v
	if now:
		storm = v
		set_hour(hour)

func _weather() -> void:
	rain = GPUParticles3D.new()
	rain.amount = 7000
	rain.lifetime = 0.9
	rain.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 1, 16)
	pm.direction = Vector3(0.16, -1, 0.1)
	pm.spread = 2.0
	pm.initial_velocity_min = 17.0
	pm.initial_velocity_max = 21.0
	pm.gravity = Vector3.ZERO
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.55)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.82, 0.9, 0.30)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	q.material = m
	rain.draw_pass_1 = q
	rain.emitting = false
	rain.visible = false
	add_child(rain)
	var roof := GPUParticlesCollisionHeightField3D.new()      # no rain under a roof
	roof.size = Vector3(44, 40, 44)
	roof.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	roof.follow_camera_enabled = true
	roof.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	roof.name = "Roof"
	roof.visible = false
	add_child(roof)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and sea:
		var p := cam.global_position
		sea.position = Vector3(snappedf(p.x, 0.45), 0, snappedf(p.z, 0.45))
		if rain:
			rain.global_position = p + Vector3(0, 12, 0)
			(get_node("Roof") as Node3D).global_position = Vector3(p.x, p.y + 2.0, p.z)
		_ripples()
		var w := water(p)
		var u := w > -100.0 and p.y < w - 0.02
		if u != under:
			under = u
			env.volumetric_fog_enabled = not u
			env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			if not u:
				set_hour(hour)                  # the air is clear again
		if under:
			env.fog_light_color = Color(0.03, 0.30, 0.34)
			env.fog_light_energy = lerpf(0.7, 0.05, night)
			env.fog_density = 0.085
			env.fog_sky_affect = 1.0
		else:
			env.fog_sky_affect = 0.0
	if absf(storm - _storm_to) > 0.001:
		storm = move_toward(storm, _storm_to, dt * 0.05)
	if rain:
		var wet := storm > 0.35
		if wet != rain.visible:
			rain.visible = wet
			rain.emitting = wet
			(get_node("Roof") as Node3D).visible = wet
		rain.amount_ratio = clampf((storm - 0.35) / 0.6, 0.0, 1.0)
	if storm > 0.7:
		_next_flash -= dt
		if _next_flash <= 0.0:
			_next_flash = randf_range(5.0, 16.0)
			_flash = 1.0
			if Sfx.has_method("thunder"):
				Sfx.thunder()
	_flash = move_toward(_flash, 0.0, dt * 2.2)
	if sky_m:
		var fl := _flash * (0.6 + 0.4 * sin(_flash * 40.0))
		sky_m.set_shader_parameter("flash", fl * 1.4)

# ------------------------------------------------------------------ plants
## name in island.json -> [model, options, how far it shows, trunk radius (0: none), sway]
const PLANTS := {
	"palm1": [["palm1", {}], 0.0, 0.32, 1.0],
	"palm2": [["palm2", {"only": ["PALMLOW_"], "size": 11.0}], 0.0, 0.25, 0.9],
	"jungletree1": [["jungletree1", {}], 0.0, 0.7, 0.35],
	"jungletree2": [["jungletree2", {}], 0.0, 0.35, 0.5],
	"palm3": [["palm3", {}], 150.0, 0.28, 0.9],
	"frangipani": [["frangipani", {}], 0.0, 0.15, 0.8],
	"bananaplant": [["bananaplant", {}], 95.0, 0.0, 1.0],
	"bamboo": [["bamboo", {}], 0.0, 0.0, 0.8],
	"monstera_wild": [["monstera_wild", {}], 65.0, 0.0, 1.0],
	"fern": [["fern", {}], 55.0, 0.0, 1.0],
	"hibiscus": [["hibiscus", {}], 80.0, 0.0, 1.0],
	"taro": [["taro", {}], 60.0, 0.0, 0.9],
	"ixora": [["ixora", {}], 60.0, 0.0, 0.7],
	"goldflower": [["goldflower", {}], 32.0, 0.0, 1.0],
	"mossylog": [["mossylog", {}], 90.0, 0.42, -1.0],
	"mushrooms": [["mushrooms", {}], 30.0, 0.0, -1.0],
	"beachgrass": [["beachgrass", {}], 60.0, 0.0, 1.0],
	"grass_tall": [["tropgrass", {"only": ["Grass tall high_"], "size": 0.75}], 34.0, 0.0, 1.0],
	"grass_low": [["tropgrass", {"only": ["Grass main fresh_"], "size": 0.42}], 28.0, 0.0, 1.0],
}

func _plants() -> void:
	var blob := FileAccess.get_file_as_bytes("res://data/island_plants.bin").to_float32_array()
	var trunks := StaticBody3D.new()
	trunks.name = "Trunks"
	add_child(trunks)
	var done := 0
	for n in data["plants"]:
		var at: int = data["plants"][n][0]
		var count: int = data["plants"][n][1]
		done += 1
		if n == "rock":
			_rocks(blob, at, count)
			continue
		var d: Array = PLANTS[n]
		var mesh := lodded(Props.merged(d[0][0], d[0][1]), d[3])
		var chunks := {}
		var cell := 64.0 if not n.begins_with("grass") else 32.0
		for i in count:
			var o := (at + i) * 5
			var x := Transform3D(Basis(Vector3.UP, blob[o + 3]).scaled(Vector3.ONE * blob[o + 4]), Vector3(blob[o], blob[o + 1], blob[o + 2]))
			var k := Vector2i(floori(blob[o] / cell), floori(blob[o + 2] / cell))
			if not chunks.has(k):
				chunks[k] = []
			chunks[k].append(x)
			if d[2] > 0.0:
				var cs := CollisionShape3D.new()
				var cy := CylinderShape3D.new()
				cy.radius = d[2] * blob[o + 4]
				cy.height = 5.0
				cs.shape = cy
				cs.position = x.origin + Vector3(0, 2.4, 0)
				trunks.add_child(cs)
		for k in chunks:
			scatter(mesh, chunks[k], d[1], cell)
		progress.emit(0.15 + 0.35 * done / data["plants"].size(), "Planting palms")
		await get_tree().process_frame

func scatter(mesh: Mesh, xs: Array, reach := 0.0, cell := 64.0) -> MultiMeshInstance3D:
	var mid := Vector3.ZERO
	for x: Transform3D in xs:
		mid += x.origin
	mid /= xs.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, Transform3D(xs[i].basis, xs[i].origin - mid))
	var g := MultiMeshInstance3D.new()
	g.multimesh = mm
	g.position = mid
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.layers = 2
	if reach > 0.0:
		g.visibility_range_end = reach + cell * 0.5
		g.visibility_range_end_margin = 6.0
	add_child(g)
	return g

## Swaying materials, and coarser versions for far away.
static func lodded(m: ArrayMesh, bend := 1.0) -> Mesh:
	var im := ImporterMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mats.plant(m.surface_get_material(s), bend) if bend >= 0.0 else m.surface_get_material(s))
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()

func _rocks(blob: PackedFloat32Array, at: int, count: int) -> void:
	var kinds := [["rock1", 3.4], ["rock2", 2.4], ["rock3", 2.8]]
	var xs := [[], [], []]
	for i in count:
		var o := (at + i) * 5
		xs[i % 3].append(on_slope(blob[o], blob[o + 2], blob[o + 3], blob[o + 4], [1.05, 1.6, 0.9][i % 3] * 0.30 * blob[o + 4]))
	for k in 3:
		place_rocks(kinds[k][0], kinds[k][1], xs[k])

## A stone that lies as the ground lies and is sunk into it a little, more on steep ground.
func on_slope(x: float, z: float, yaw: float, s: float, sink: float) -> Transform3D:
	var e := 0.9 * s + 0.2
	var n := Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()
	var tilt := Basis(Quaternion(Vector3.UP, n))
	return Transform3D(tilt * Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, height(x, z), z) - n * sink * (1.0 + 1.2 * (1.0 - n.y)))

var _rock := {}
func place_rocks(n: String, size: float, xs: Array) -> void:
	if not _rock.has(n):
		var am := Props.merged(n, {"size": size})
		_rock[n] = [lodded(am, -1.0), am.create_convex_shape(true, true)]
	scatter(_rock[n][0], xs)
	var b := StaticBody3D.new()
	b.set_meta("step", "stone")
	for x in xs:
		var cs := CollisionShape3D.new()
		cs.shape = _rock[n][1]
		cs.transform = x
		b.add_child(cs)
	add_child(b)

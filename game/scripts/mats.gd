class_name Mats
extends RefCounted
## Materials: ambientCG pictures for everything built in code, noises, plant leaves.

static var _pbr := {}
static var _noise := {}

static func tex(n: String, part := "Color") -> Texture2D:
	return load("res://assets/tex/%s_%s.jpg" % [n, part])

## Mapped by position in the world, so walls and floors need no UVs. `m`: metres per picture.
static func pbr(n: String, m := 2.0, tint := Color.WHITE, o := {}) -> StandardMaterial3D:
	var key := "%s %s %s %s" % [n, m, tint, o]
	if _pbr.has(key):
		return _pbr[key]
	var k := StandardMaterial3D.new()
	k.albedo_texture = tex(n)
	k.albedo_color = tint
	k.normal_enabled = true
	k.normal_texture = tex(n, "NormalGL")
	k.normal_scale = o.get("bump", 1.0)
	k.roughness_texture = tex(n, "Roughness")
	k.roughness = o.get("rough", 1.0)
	k.metallic = o.get("metal", 0.0)
	k.metallic_specular = o.get("spec", 0.5)
	k.uv1_triplanar = not o.get("uv", false)
	k.uv1_world_triplanar = k.uv1_triplanar
	if o.has("paint"):                 # painted: the boards show only as bumps
		k.albedo_texture = null
	k.uv1_triplanar_sharpness = 8.0
	k.uv1_scale = Vector3.ONE / m
	if o.has("turn"):                  # planks the other way
		k.uv1_world_triplanar = false
	k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_pbr[key] = k
	return k

## The same for large natural surfaces (shaders/surface.gdshader): the picture never lines up with itself. `m`: metres per picture's height; the picture
## keeps its shape. "still": repeat it as it is (boards); "sat": how much of its own colour; "vary": lighter and darker areas.
static func wild(n: String, m := 2.0, tint := Color.WHITE, o := {}) -> ShaderMaterial:
	var key := "wild %s %s %s %s" % [n, m, tint, o]
	if _pbr.has(key):
		return _pbr[key]
	var k := ShaderMaterial.new()
	k.shader = load("res://shaders/surface.gdshader")
	var t := tex(n)
	k.set_shader_parameter("colour", t)
	k.set_shader_parameter("bumps", tex(n, "NormalGL"))
	k.set_shader_parameter("rough_t", tex(n, "Roughness"))
	k.set_shader_parameter("patches", noise("rgb"))
	k.set_shader_parameter("size", Vector2(m * t.get_width() / t.get_height(), m))
	var c := tint.srgb_to_linear()
	k.set_shader_parameter("tint", Vector3(c.r, c.g, c.b) * float(o.get("light", 1.0)))
	k.set_shader_parameter("wild", not o.has("still"))
	for p in {"sat": 1.0, "vary": 0.16, "rough": 1.0, "spec": 0.5, "bump": 1.0}:
		if o.has(p):
			k.set_shader_parameter(p, float(o[p]))
	_pbr[key] = k
	return k

static func flat(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var key := "flat %s %s %s" % [c, rough, metal]
	if not _pbr.has(key):
		var k := StandardMaterial3D.new()
		k.albedo_color = c
		k.roughness = rough
		k.metallic = metal
		_pbr[key] = k
	return _pbr[key]

static func lamp(c: Color, e := 3.0) -> StandardMaterial3D:
	var key := "lamp %s %s" % [c, e]
	if not _pbr.has(key):
		var k := StandardMaterial3D.new()
		k.albedo_color = c
		k.emission_enabled = true
		k.emission = c
		k.emission_energy_multiplier = e
		_pbr[key] = k
	return _pbr[key]

static func glass(tint := Color(0.75, 0.9, 0.92, 0.10)) -> StandardMaterial3D:
	var key := "glass %s" % tint
	if not _pbr.has(key):
		var k := StandardMaterial3D.new()
		k.albedo_color = tint
		k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		k.roughness = 0.03
		k.metallic_specular = 0.7
		k.cull_mode = BaseMaterial3D.CULL_DISABLED
		_pbr[key] = k
	return _pbr[key]

static func noise(kind: String) -> Texture2D:
	if _noise.has(kind):
		return _noise[kind]
	var f := FastNoiseLite.new()
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.width = 512
	t.height = 512
	t.generate_mipmaps = true
	f.fractal_octaves = 5
	match kind:
		"soft":
			f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			f.frequency = 0.008
		"rgb":                         # three different noises in one picture
			f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			f.frequency = 0.012
			var ims: Array[Image] = []
			for i in 3:
				f.seed = 11 + i * 7
				ims.append(f.get_seamless_image(256, 256))
			var im := Image.create(256, 256, false, Image.FORMAT_RGB8)
			for y in 256:
				for x in 256:
					im.set_pixel(x, y, Color(ims[0].get_pixel(x, y).r, ims[1].get_pixel(x, y).r, ims[2].get_pixel(x, y).r))
			im.generate_mipmaps()
			_noise[kind] = ImageTexture.create_from_image(im)
			return _noise[kind]
		"cloud":
			f.noise_type = FastNoiseLite.TYPE_PERLIN
			f.frequency = 0.007
			f.fractal_octaves = 6
			t.width = 1024
			t.height = 1024
		"wave":
			f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			f.frequency = 0.013
			f.fractal_octaves = 5
			f.fractal_gain = 0.42
			t.as_normal_map = true
			t.bump_strength = 6.0
		"foam":
			f.noise_type = FastNoiseLite.TYPE_CELLULAR
			f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			f.frequency = 0.022
			f.fractal_octaves = 3
			f.domain_warp_enabled = true
			f.domain_warp_amplitude = 24.0
			t.invert = true
	t.noise = f
	_noise[kind] = t
	return t

static var _plant := {}
## A plant's own material, swaying and letting light through.
static func plant(m: Material, bend := 1.0) -> Material:
	var b := m as BaseMaterial3D
	if b == null:
		return m
	if _plant.has(b):
		return _plant[b]
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/plant.gdshader")
	s.set_shader_parameter("albedo", b.albedo_texture)
	s.set_shader_parameter("tint", b.albedo_color)
	if b.normal_texture:
		s.set_shader_parameter("normal_t", b.normal_texture)
		s.set_shader_parameter("has_normal", 1.0)
	var solid := b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	s.set_shader_parameter("leaf", 0.0 if solid else 1.0)
	s.set_shader_parameter("cut", 0.0 if solid else 0.42)
	s.set_shader_parameter("bend", bend)
	_plant[b] = s
	return s

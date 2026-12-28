class_name Lawn
extends Node3D
## Real grass on the lawns: a square metre of blades in four versions (fine close by, fewer and wider ones farther off), laid out
## wherever the island's mask says lawn. shaders/grass.gdshader does the rest: height, wind, colour, and no blade on paths, sand or things.
## data/lawn.bin says where something stands on the grass: game/dev/audit.gd --what=lawn, after anything on a lawn was moved.

## blades in a square metre, segments of a blade, half its width, how much taller, and the metres of a square that is drawn or left out as one
const KINDS := [[2300, 3, 0.0024, 1.0, 4], [900, 2, 0.0040, 1.0, 4], [300, 1, 0.0085, 1.05, 8], [90, 1, 0.0190, 1.12, 8]]
## for each quality: where each kind begins and ends (from, from, to, to: it changes blade by blade in between); nothing: not drawn
const SPANS := [
	[[], [-2.0, -1.0, 5.0, 8.0], [5.0, 8.0, 14.0, 20.0], [14.0, 20.0, 28.0, 40.0]],
	[[-2.0, -1.0, 2.5, 4.5], [2.5, 4.5, 9.0, 13.0], [9.0, 13.0, 20.0, 29.0], [20.0, 29.0, 42.0, 60.0]],
	[[-2.0, -1.0, 4.0, 6.5], [4.0, 6.5, 11.0, 16.0], [11.0, 16.0, 26.0, 36.0], [26.0, 36.0, 60.0, 85.0]],
	[[-2.0, -1.0, 7.0, 11.0], [7.0, 11.0, 20.0, 28.0], [20.0, 28.0, 42.0, 56.0], [42.0, 56.0, 90.0, 125.0]],
]
var mats: Array[ShaderMaterial] = []
var parts: Array = [[], [], [], []]
var cells := 0
var _ground: ShaderMaterial

func build(w: World, mask: Image, hmap: Texture2D, mask_t: Texture2D) -> void:
	name = "Lawn"
	var room := Image.new()
	room.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/lawn.bin"))
	var room_t := ImageTexture.create_from_image(room)
	var box: Array = w.data["lawn"] if w.data.has("lawn") else [-44.0, -116.0, 192.0, 168.0]
	var meshes: Array[ArrayMesh] = []
	for k in KINDS.size():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/grass.gdshader")
		m.set_shader_parameter("heights", hmap)
		m.set_shader_parameter("mask", mask_t)
		m.set_shader_parameter("room", room_t)
		m.set_shader_parameter("room_at", Vector4(box[0], box[1], box[2], box[3]))
		m.set_shader_parameter("noise", Mats.noise("rgb"))
		m.set_shader_parameter("lawn_c", Mats.tex("Grass004"))
		m.set_shader_parameter("wide", KINDS[k][2])
		m.set_shader_parameter("tall", KINDS[k][3])
		mats.append(m)
		meshes.append(_patch(KINDS[k][0], KINDS[k][1], m, k))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var spots := {}                    # every square metre with grass
	for z in range(int(box[1]), int(box[1] + box[3])):
		for x in range(int(box[0]), int(box[0] + box[2])):
			if _grows(mask, room, box, x + 0.5, z + 0.5):
				spots[Vector2i(x, z)] = r.randi_range(0, 3) * PI / 2.0
	cells = spots.size()
	for size: int in [4, 8]:
		var groups := {}
		for q: Vector2i in spots:
			var at := Vector2i(floori(q.x / float(size)), floori(q.y / float(size)))
			if not groups.has(at):
				groups[at] = []
			groups[at].append(q)
		for at: Vector2i in groups:
			var mid := Vector3((at.x + 0.5) * size, 0, (at.y + 0.5) * size)
			var lo := INF
			var hi := -INF
			for q: Vector2i in groups[at]:
				var h := w.height(q.x + 0.5, q.y + 0.5)
				lo = minf(lo, h)
				hi = maxf(hi, h)
			for k in KINDS.size():
				if KINDS[k][4] != size:
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[k]
				mm.instance_count = groups[at].size()
				for i in groups[at].size():
					var q: Vector2i = groups[at][i]
					mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, spots[q]), Vector3(q.x + 0.5, 0, q.y + 0.5) - mid))
				var g := MultiMeshInstance3D.new()
				g.multimesh = mm
				g.position = Vector3(mid.x, lo, mid.z)
				g.custom_aabb = AABB(Vector3(-size * 0.5 - 0.3, -1.2, -size * 0.5 - 0.3), Vector3(size + 0.6, hi - lo + 2.6, size + 0.6))
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				g.layers = 2
				add_child(g)
				parts[k].append(g)
	_ground = w.ground_m
	Settings.changed.connect(reach)
	reach()

## How far the grass goes, by the quality in the options.
func reach() -> void:
	var s: Array = SPANS[clampi(int(Settings.v["quality"]), 0, 3)]
	_ground.set_shader_parameter("blades", s[3][3] * 0.5)
	for k in KINDS.size():
		var q: Array = s[k]
		if not q.is_empty():
			mats[k].set_shader_parameter("span", Vector4(q[0], q[1], q[2], q[3]))
		for g: MultiMeshInstance3D in parts[k]:
			g.visible = not q.is_empty()
			if g.visible:
				g.visibility_range_begin = maxf(0.0, q[0] - KINDS[k][4] * 0.75)
				g.visibility_range_end = q[3] + KINDS[k][4] * 0.75

func _grows(mask: Image, room: Image, box: Array, x: float, z: float) -> bool:
	var free := false
	for d: Vector2 in [Vector2.ZERO, Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
		var c := mask.get_pixel(clampi(roundi((x + d.x + 256.0) * 2.0), 0, 1024), clampi(roundi((z + d.y + 256.0) * 2.0), 0, 1024))
		var u := int((x + d.x - box[0]) / box[2] * room.get_width())
		var v := int((z + d.y - box[1]) / box[3] * room.get_height())
		free = free or c.g > 0.18 and c.b < 0.72 and c.r < 0.8 and room.get_pixel(clampi(u, 0, room.get_width() - 1), clampi(v, 0, room.get_height() - 1)).r > 0.02
	return free

## A square metre of blades, evenly spread but in no rows.
func _patch(count: int, segments: int, m: Material, which: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 31 + which
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var side := ceili(sqrt(count))
	for q in side * side:
		var root := Vector3((q % side + r.randf()) / side - 0.5, 0, (q / side + r.randf()) / side - 0.5)
		var a := r.randf() * TAU
		var lean := Vector3(cos(a), 0, sin(a))
		var luck := Vector2(r.randf(), r.randf())
		var at := v.size()
		for s in segments + 1:
			var t := float(s) / segments
			for e in ([-1.0, 1.0] if s < segments else [0.0]):
				v.append(root)
				n.append(lean)
				uv.append(Vector2(e, t))
				uv2.append(luck)
		for s in segments - 1:
			var o := at + s * 2
			ix.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
		var o2 := at + (segments - 1) * 2
		ix.append_array([o2, o2 + 1, o2 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, m)
	return mesh

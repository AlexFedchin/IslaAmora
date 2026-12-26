"""Pictures of built women, with Blender:  blender -b --python dev/people/look.py -- <out folder> <glb> ...   (each outfit, front/side/face)"""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]; out = a[0]
for f in a[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f); sc = bpy.context.scene; n = f.replace("\\", "/").split("/")[-1][:-4]
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.75, .82, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
    l = bpy.data.lights.new("s", "SUN"); l.energy = 3; l.angle = .1; lo = bpy.data.objects.new("s", l); sc.collection.objects.link(lo); lo.rotation_euler = (math.radians(55), 0, math.radians(180 + 35))
    cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; cam.lens = 70; cam.clip_start = .01
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try: sc.render.engine = e; break
        except Exception: pass
    sc.view_settings.view_transform = "Standard"; sc.render.resolution_x = 420; sc.render.resolution_y = 640; sc.render.image_settings.file_format = "JPEG"
    ms = [o for o in sc.objects if o.type == "MESH"]
    for o in ms:
        if "cosphere" in o.name: o.hide_render = True
    hd = next(o for o in ms if o.name.startswith("head")); top = max((o_ := hd).matrix_world @ v.co for v in hd.data.vertices)[2] if False else max((hd.matrix_world @ v.co).z for v in hd.data.vertices)
    for when in ("day", "eve"):
        for o in ms:
            if o.name.startswith(("body_", "day_", "eve_")): o.hide_render = not (o.name.startswith(when) or o.name.startswith("body_" + when))
        for k, (t, d, ang) in {"front": ((0, 0, top * .52), 3.9, 0), "back": ((0, 0, top * .52), 3.9, 150), "face": ((0, 0, top - .14), .95, 20)}.items():
            if k == "face" and hd.data.shape_keys:
                for o in ms:
                    if o.data.shape_keys and "smile" in o.data.shape_keys.key_blocks:
                        for s, v in (("smile", .7), ("squint", .3), ("blink_l", .9 if when == "eve" else 0)): o.data.shape_keys.key_blocks[s].value = v
            t = Vector(t); r = math.radians(ang); co.location = t + Vector((math.sin(r) * d, math.cos(r) * d, .05)); co.rotation_euler = (t - co.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = f"{out}/{n}_{when}_{k}.jpg"; bpy.ops.render.render(write_still=True)

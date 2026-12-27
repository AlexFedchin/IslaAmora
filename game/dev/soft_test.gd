extends Node3D
## How far and how fast the soft part of the chest moves (soft.gd), in numbers: walking, stopping, lying.
##   godot --headless --path game res://dev/soft_test.tscn
func _ready() -> void:
	for who: String in ["marisol", "naomi", "isadora"]:
		for what: String in ["walk", "jog", "stop", "stand", "sun-back", "sun-side", "sun-front"]:
			var w := Woman.make(who, "swim")
			add_child(w)
			w.set_process(false)
			w.close = true
			if what not in ["walk", "jog", "stop"]:
				w.stand_clip = "hip-easy" if what == "stand" else what
			var lo := Vector3.ONE * 9
			var hi := -lo
			var fast := 0.0
			var last := Vector3.ZERO
			for f in 360:
				w.speed = {"walk": 1.0, "jog": 2.6, "stop": 1.1 if f < 200 else 0.0}.get(what, 0.0)
				w.global_position.z -= w.speed / 60.0
				w.animate(1.0 / 60.0)
				var d: Array = w.bust._sides[0]
				var o: Vector3 = (d[3] as Basis).inverse() * (w.skel.get_bone_pose_position(d[0]) - (d[1] as Vector3))
				if f > (205 if what == "stop" else 120):
					lo = lo.min(o); hi = hi.max(o); fast = maxf(fast, (o - last).length() * 60)
				last = o
			print("%-8s %-9s mm  side %5.1f..%5.1f  up %5.1f..%5.1f  front %5.1f..%5.1f  fastest %.0f mm/s, at the end %.1f" % [who, what, lo.x * 1000, hi.x * 1000, lo.y * 1000, hi.y * 1000, lo.z * 1000, hi.z * 1000, fast * 1000, last.length() * 1000])
			w.queue_free()
	get_tree().quit()

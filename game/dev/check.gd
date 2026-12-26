extends Node
func _ready() -> void:
	var n := 0
	for d in ["res://scripts/", "res://dev/"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				if load(d + f) == null:
					print("BAD ", f)
				n += 1
	print("checked ", n)
	get_tree().quit()

extends SceneTree
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var bad := 0
	for f in _scan("res://"):
		var s = load(f)
		if s == null or (s is GDScript and not s.can_instantiate()):
			print("FALLO: ", f)
			bad += 1
	print("scripts con error: ", bad)
	quit()

func _scan(dir: String) -> Array:
	var out: Array = []
	for d in DirAccess.get_directories_at(dir):
		if d.begins_with("."):
			continue
		out += _scan(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out
extends SceneTree
## Prepara los modelos persona_*.glb y los guarda en assets/people/<id>.res (lento: segundos por persona).
## Godot --headless --path game -s res://tests/bake_people.gd -- [desde] [hasta]
const FIT := Vector3(0, 1.8, 0)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var ids := PersonLook.PEOPLE.keys()
	ids = ids.slice(int(a[0]) if a.size() > 0 else 0, int(a[1]) if a.size() > 1 else ids.size())
	DirAccess.make_dir_recursive_absolute(PersonLook.DIR)
	for id: String in ids:
		var t := Time.get_ticks_msec()
		var d := PersonBake.bake(AutoRig.mesh_in_root(id, FIT), id)
		var e := ResourceSaver.save(d, PersonLook.DIR + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%s: %d ms, %d vértices, brazos %.0f y %.0f grados, error %d" % [id, Time.get_ticks_msec() - t,
			d.mesh.surface_get_array_len(0), rad_to_deg(d.splay[0]), rad_to_deg(d.splay[1]), e])
	quit()

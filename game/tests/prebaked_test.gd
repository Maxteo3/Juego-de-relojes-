extends SceneTree
## Lo guardado en assets/prebaked está al día y es igual a lo que se calcula en el momento.
## Si falla: Godot --headless --path game -s res://tests/bake_props.gd

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("FALLO: ", what)


func _run() -> void:
	for id in Prebaked.SOURCES:
		check(not Prebaked.fetch(id).is_empty(), "%s está guardado y al día" % id)
	WatchDisplay.warm([])
	var saved: Dictionary = WatchDisplay._cache.duplicate()
	WatchDisplay._cache.clear()
	Prebaked.skip = true
	for id in WatchDisplay.all_ids():
		var a: Dictionary = saved.get(id, {})
		var b: Dictionary = WatchDisplay._template(id)
		check(not a.is_empty(), "%s está guardado" % id)
		if a.is_empty():
			continue
		check(_size(a["still"]) == _size(b["still"]), "%s: mismas mallas" % id)
		check(_size(a["moving"].map(func(m): return m[0])) == _size(b["moving"].map(func(m): return m[0])), "%s: mismas agujas" % id)
		var text := func(l): return [l.get_meta("fecha", l.text), l.position]  # la fecha cambia cada día
		check(a["labels"].map(text) == b["labels"].map(text), "%s: mismos rótulos" % id)
		for hand in 2:
			check(id == "edevane_salto" or a["moving"].any(func(m): return m[1] == hand), "%s: tiene aguja de %s" % [id, ["horas", "minutos"][hand]])
		for m: Mesh in b["still"] + b["moving"].map(func(x): return x[0]):
			check(m.surface_get_array_index_len(0) % 3 == 0, "%s: triángulos completos" % id)
	# Las piezas de Triverse vienen con índices: al juntarlas tienen que quedar sus mismos triángulos.
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	var into := {}
	WatchDisplay._add(into, "x", plane, Vector3.ZERO, StandardMaterial3D.new(), null, [])
	check(into["x"][0].commit_to_arrays()[Mesh.ARRAY_VERTEX].size() == 6, "las mallas con índices se juntan bien")
	plane.free()
	print("RESULTADO: %d fallos" % failed)
	quit(failed)


func _size(meshes: Array) -> Array:
	return meshes.map(func(m: ArrayMesh): return [m.surface_get_array_len(0), m.surface_get_array_index_len(0), m.get_aabb().size.snappedf(0.00001)])

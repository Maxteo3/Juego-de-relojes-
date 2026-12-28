extends SceneTree
## Los clientes: que estén las veinte personas, que no se repitan seguidas y que cada una esté bien armada.
## Godot --headless --path game -s res://tests/look_test.gd
var bad := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("FALLO: " + what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(3)
	var ids := PersonLook.PEOPLE.keys()
	check(ids.filter(func(i): return "mujer" in i).size() == 10, "diez mujeres")
	check(ids.filter(func(i): return "hombre" in i).size() == 10, "diez hombres")
	var last := []
	var seen := {}
	for i in 300:
		var id := PersonLook.pick()
		check(not last.has(id), "no se repite ninguna de las últimas (%s)" % id)
		last.append(id)
		if last.size() > PersonLook.REMEMBER:
			last.pop_front()
		seen[id] = int(seen.get(id, 0)) + 1
	check(seen.size() == 20, "aparecen las veinte (%d)" % seen.size())
	check(seen.values().min() >= 5, "nadie queda casi sin salir (%s)" % [seen.values()])
	PersonLook.warm()
	var worst := 0.0
	for id: String in ids:
		var t := Time.get_ticks_usec()
		var rig := PersonLook.create(id)
		check(rig != null, "falta " + id)
		if rig == null:
			continue
		root.add_child(rig)
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		var d := PersonLook.data(id)
		check(absf(rig.height() * rig.scale.y - PersonLook.PEOPLE[id]) < 0.01, "altura de " + id)
		check(d.bones.size() == AutoRig.PERSON_BONES.size(), "huesos de " + id)
		var a := d.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		for k in 2:
			var fore := AutoRig.B_FORE_L + AutoRig.ARM_STEP * k
			var n := 0
			var wrong := 0
			for i in v.size():
				for s in 4:
					if bo[i * 4 + s] == fore and we[i * 4 + s] > 0.5:
						n += 1
						# Nada de la pierna ni del centro del cuerpo puede seguir a la mano.
						if v[i].y < 0.35 * d.height or absf(v[i].x) < 0.05 * d.height:
							wrong += 1
			check(n > 500 and n < 9000, "antebrazo %d de %s con %d vértices" % [k, id, n])
			check(wrong == 0, "%d vértices del cuerpo pegados a la mano %d de %s" % [wrong, k, id])
			check(d.bones[fore]["pos"].x * (1 if k == 0 else -1) > 0.08 * d.height, "codo %d de %s en su sitio" % [k, id])
		rig.free()
	check(worst < 25.0, "crear un cliente no da un tirón (%.1f ms)" % worst)
	print("RESULTADO: %d fallos (el más lento en crearse: %.1f ms)" % [bad, worst])
	quit(1 if bad else 0)

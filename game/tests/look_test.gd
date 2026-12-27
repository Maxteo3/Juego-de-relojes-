extends SceneTree
## Aspecto de los clientes: variedad, sin repetidos seguidos, y que la malla y los accesorios estén bien.
## Godot --headless --path game -s res://tests/look_test.gd
const FIT := Vector3(0.6, 1.8, 0.5)
var bad := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("FALLO: " + what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(3)
	var looks := []
	var near := 0
	for i in 300:
		var l := PersonLook.pick(0.35)
		for j in range(maxi(0, looks.size() - PersonLook.REMEMBER), looks.size()):
			near += int(PersonLook.alike(looks[j], l))
		looks.append(l)
	check(near <= 3, "casi nunca se repite uno de los últimos (%d de 300)" % near)
	for k in ["top", "pants", "hair", "skin", "shoes"]:
		var seen := {}
		for l in looks:
			seen[l[k]] = true
		check(seen.size() >= 6, "variedad de %s" % k)
	var coats := looks.filter(func(l): return l["body"] == "persona_vendedor").size()
	check(coats > 60 and coats < 150, "proporción de abrigos (%d)" % coats)
	var worn := {}
	var worst := 0.0
	AutoRig.warm("persona_cliente", FIT, "person")
	AutoRig.warm("persona_vendedor", FIT, "person")
	PersonLook.warm()
	for i in 60:
		var l: Dictionary = looks[i]
		var t := Time.get_ticks_usec()
		var rig := PersonLook.create(l, FIT)
		root.add_child(rig)
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		var mi: MeshInstance3D = rig.skel.get_node("Malla")
		check(mi.material_override is ShaderMaterial, "usa el shader de zonas")
		check((mi.material_override as ShaderMaterial).get_shader_parameter("zones") != null, "tiene máscara")
		check((mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size() > 1000 if i < 8 else true, "altura en UV2")
		for e in l["extras"]:
			worn[e[0]] = true
			var n := rig.find_child(e[0], true, false) as MeshInstance3D
			check(n != null, "lleva " + e[0])
			if n:
				var y := n.global_position.y / rig.scale.y
				check(y > 1.45 and y < 1.8, "%s a la altura de la cabeza (%.2f)" % [e[0], y])
		rig.free()
	check(worn.size() == 4, "aparecen los cuatro accesorios %s" % [worn.keys()])
	check(worst < 25.0, "crear un cliente no da un tirón (%.1f ms)" % worst)
	print("RESULTADO: %d fallos (el más lento en crearse: %.1f ms)" % [bad, worst])
	quit(1 if bad else 0)

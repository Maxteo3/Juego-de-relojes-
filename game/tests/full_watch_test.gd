extends SceneTree
## Los relojes que se desarman enteros: cada uno se desmonta pieza por pieza en el banco, se vuelve a
## montar, anda y hace su función. También comprueba emblemas y rarezas de todos los modelos.
## Ejecutar: Godot --headless --path game -s res://tests/full_watch_test.gd
## Con ventana y una carpeta detrás de "--" (más un id si se quiere uno solo), guarda capturas del banco.

const Catalog = preload("res://scripts/core/catalog.gd")
const BrandSites = preload("res://scripts/core/brand_sites.gd")
var failed := 0


func _initialize() -> void:
	_go.call_deferred()


func check(cond: bool, what: String) -> void:
	if cond:
		print("OK   " + what)
	else:
		failed += 1
		printerr("FALLO " + what)


func _go() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 and DisplayServer.get_name() != "headless" else ""
	var seen := {}
	for id: String in WatchDisplay.all_ids():
		var logo := str(BrandLogo.shapes(id.get_slice("_", 0)))
		check(logo.length() > 10 and not seen.has(logo), "%s tiene su propio emblema" % id)
		seen[logo] = true
		check(Rarity.WATCHES.has(id), "%s tiene rareza (%s)" % [id, Rarity.name_of(id)])
	for w in Catalog.WATCHES:
		check(not BrandSites.site(w["id"]).is_empty(), "%s tiene página de licencia" % w["id"])
	var bench = load("res://workshop/workbench.tscn").instantiate()
	root.add_child(bench)
	for i in 4:
		await process_frame
	for id: String in WatchDisplay.FULL_WATCHES if args.size() < 2 else [args[1]]:
		await _one(bench, id, out)
	bench.free()
	print("RESULTADO: %s" % ("todo bien" if failed == 0 else "%d con error" % failed))
	quit(mini(failed, 1))


func _one(bench, id: String, out: String) -> void:
	var w: WatchInstance = bench._sample(id)
	bench.set_watch(w)
	var total := w.model.slots.size()
	check(w.is_running() and w.is_complete(), "%s: la muestra viene entera y andando" % id)
	check(bench.function_of(w) != "", "%s: tiene una función especial" % id)
	bench.show_function()
	check(bench._demo_tween != null and bench._demo_tween.is_running(), "%s: la función se puede probar" % id)
	if out != "":
		bench._demo_tween.kill()
		await _photo(bench, out, id + "_entero")
		bench.toggle_exploded()
		await _photo(bench, out, id + "_capas")
		bench.flip()
		await _photo(bench, out, id + "_capas_detras")
		bench.toggle_exploded()
		await _photo(bench, out, id + "_detras")
	# El rotor sale lanzado al dar vuelta el reloj y se frena solo, con el contrapeso hacia abajo.
	bench.set_process(false)
	WatchHands.rotor = 0.0
	bench._rotor_speed = 0.0
	bench.flip()
	bench._rig_tween.kill()
	bench.rig.rotation.z = PI if bench.flipped else 0.0
	bench._throw_rotor()
	var turned := 0.0
	var last := 0.0
	for i in 60 * 14:
		bench._swing_rotor(1.0 / 60.0)
		turned += absf(wrapf(WatchHands.rotor - last, -PI, PI))
		last = WatchHands.rotor
		if i == 60:
			check(absf(bench._rotor_speed) > 0.5, "%s: el rotor sigue girando un segundo después" % id)
	check(turned > TAU, "%s: el rotor da más de una vuelta (%.1f)" % [id, turned / TAU])
	check(absf(bench._rotor_speed) < 0.1 and absf(WatchHands.rotor) < 0.1, "%s: el rotor termina quieto y abajo" % id)
	bench.rig.position = bench._rig_home()
	bench.set_process(true)
	# Desarmar: en cada vuelta se saca lo que se pueda.
	var order: Array[StringName] = []
	var moved := true
	while moved:
		moved = false
		for s in w.model.slots:
			if s.removable and w.is_installed(s.slot) and w.removal_blockers(s.slot).is_empty():
				var tool: String = w.part(s.slot).def.tool_required
				if tool != "":
					bench.select_tool("hand")
					if bench.try_remove(s.slot):
						check(false, "%s: %s salió sin su herramienta" % [id, s.slot])
				bench.select_tool(tool if tool != "" else "hand")
				if bench.try_remove(s.slot):
					order.append(s.slot)
					moved = true
	check(order.size() == total - 1, "%s: se desarma en %d piezas" % [id, total])
	check(not w.is_running(), "%s: desarmado no anda" % id)
	var spots := {}
	for s in order:
		var p: Vector3 = bench._tray_pos(s)
		for q: Vector3 in spots.values():
			if p.distance_to(q) < 0.03:
				check(false, "%s: %s cae encima de otra pieza" % [id, s])
		spots[s] = p
	if out != "":
		bench.set_view(4)
		await _photo(bench, out, id + "_bandejas")
		bench.set_view(0)
	order.reverse()
	for s in order:
		var tool: String = w.part(s).def.tool_required
		bench.select_tool(tool if tool != "" else "hand")
		if not bench.try_install(s):
			check(false, "%s: %s no se pudo volver a poner" % [id, s])
	check(w.is_complete() and w.is_running(), "%s: vuelve a andar al armarlo" % id)
	await process_frame


func _photo(_bench, out: String, name: String) -> void:
	await create_timer(0.8).timeout
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

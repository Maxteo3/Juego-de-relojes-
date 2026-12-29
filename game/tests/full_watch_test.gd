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
	# "1/3" hace un tercio: así se corren en paralelo.
	var ids: Array = WatchDisplay.FULL_WATCHES + WatchDisplay.NEW_WATCHES.keys()
	if args.size() == 1 and args[0].contains("/"):
		var share := args[0].split("/")
		ids = range(ids.size()).filter(func(i: int) -> bool: return i % int(share[1]) == int(share[0]) - 1).map(func(i: int) -> String: return ids[i])
		out = ""
	elif args.size() > 1:
		ids = [args[1]]
	for id: String in ids:
		await _one(bench, id, out)
	for id in ["diver_1968", "dress_1975", "field_1962"]:  # el movimiento es una sola pieza, pero anda
		bench.set_watch(load("res://workshop/modes.gd").sample(id))
		await _turning(bench, id)
	await _new_functions(bench)
	_old_save()
	bench.free()
	print("RESULTADO: %s" % ("todo bien" if failed == 0 else "%d con error" % failed))
	quit(mini(failed, 1))


func _one(bench, id: String, out: String) -> void:
	var w: WatchInstance = load("res://workshop/modes.gd").sample(id)
	bench.set_watch(w)
	var total := w.model.slots.size()
	check(w.is_running() and w.is_complete(), "%s: la muestra viene entera y andando" % id)
	await _turning(bench, id)
	if WatchDisplay.FULL_WATCHES.has(id):
		check(bench.function_of(w) != "", "%s: tiene una función especial" % id)
		bench.show_function()
		check(bench._demo_tween != null and bench._demo_tween.is_running(), "%s: la función se puede probar" % id)
	if out != "":
		if bench._demo_tween:
			bench._demo_tween.kill()
		await _photo(bench, out, id + "_entero")
		bench.toggle_exploded()
		await _photo(bench, out, id + "_capas")
		bench.flip()
		await _photo(bench, out, id + "_capas_detras")
		bench.toggle_exploded()
		await _photo(bench, out, id + "_detras")
	if w.is_installed(&"rotor"):
		_spin(bench, id)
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
			if p.distance_to(q) < 0.02:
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


func _spin(bench, id: String) -> void:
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


## Las ruedas giran de verdad en el banco, y se paran si el reloj no anda.
func _turning(bench, id: String) -> void:
	bench.active = true
	var wheels := func() -> Array:
		var out := []
		for n in bench.nodes.values():
			for h in n.get_meta("agujas", []):
				if h[1] in [WatchHands.FOURTH, WatchHands.THIRD, WatchHands.TICK, WatchHands.TICK_THIRD, WatchHands.BALANCE, WatchHands.ESCAPE, WatchHands.MOTOR, WatchHands.SWEEP] and h[0] is MeshInstance3D:
					out.append((h[0] as Node3D).rotation.y)
		return out
	await process_frame
	var a: Array = wheels.call()
	# Varias lecturas: el volante va y viene, y en dos puede caer justo en el mismo ángulo.
	var later := []
	for wait: float in [1.13, 0.07, 0.07, 0.07]:
		await create_timer(wait).timeout
		later.append(wheels.call())
	var still := range(a.size()).filter(func(i): return later.all(func(b): return absf(a[i] - b[i]) < 0.0001))
	check(a.size() >= 4 and still.is_empty(), "%s: giran sus %d ruedas" % [id, a.size()])
	var mv: PartInstance = bench.watch.part(&"movement")
	var oil := mv.condition.lubrication
	mv.condition.lubrication = 0.0
	await create_timer(0.15).timeout
	# El volante todavía se mece un rato con lo que traía; las ruedas ya no.
	bench.train.look()
	var held: Array = bench.train.turned.duplicate()
	await create_timer(0.1).timeout
	check(bench.train.turned == held and not bench.train.is_going(), "%s: seco, se para" % id)
	mv.condition.lubrication = oil


## Las funciones que no son agujas de reloj: qué ángulo dan y para dónde van.
func _new_functions(bench) -> void:
	WatchHands.demo = 0.0
	await process_frame
	var at := WatchHands.angle(WatchHands.JUMP)
	var t := Time.get_datetime_dict_from_system()
	check(absf(wrapf(at + TAU * (int(t["hour"]) % 12) / 12.0, -PI, PI)) < 0.01 or int(t["minute"]) == 59, "hora saltante: en la hora de ahora")
	var step := WatchHands.angle(WatchHands.REGATTA) / deg_to_rad(16.0)
	check(step >= 0.0 and step <= 5.0, "regata: entre cero y cinco ventanas (%.2f)" % step)
	var fan := rad_to_deg(WatchHands.angle(WatchHands.RETRO))
	check(absf(fan - (240.0 - 4.0 * (int(t["day"]) - 1))) < 0.5, "abanico: señala el día %d" % t["day"])
	bench.set_watch(load("res://workshop/modes.gd").sample("zarkeron_doble"))
	await process_frame
	var cages := {}
	for n in bench.nodes.values():
		for h in n.get_meta("agujas", []):
			if h[1] in [WatchHands.CAGE, WatchHands.CAGE_BACK]:
				cages[h[1]] = h[0]
	check(cages.size() == 2, "doble tourbillon: dos jaulas")
	if cages.size() == 2:
		var from := {}
		for k in cages:
			from[k] = cages[k].rotation.y
		await create_timer(0.8).timeout
		var one := wrapf(cages[WatchHands.CAGE].rotation.y - from[WatchHands.CAGE], -PI, PI)
		var two := wrapf(cages[WatchHands.CAGE_BACK].rotation.y - from[WatchHands.CAGE_BACK], -PI, PI)
		check(absf(one) > 0.01 and absf(one + two) < 0.001, "doble tourbillon: una jaula gira al revés de la otra")


## Un reloj guardado cuando el movimiento era una sola pieza no se pierde.
func _old_save() -> void:
	for loose in [false, true]:
		var w := WatchFactory.brand_new("kronel_basic")
		w.part(&"movement").condition.dirt = 33.0
		if loose:
			for s in [&"strap", &"caseback", &"crown", &"bezel", &"crystal", &"second_hand", &"minute_hand", &"hour_hand", &"dial", &"motion", &"stem", &"balance", &"escapement", &"screw_1", &"screw_2", &"bridge", &"third_wheel", &"fourth_wheel", &"barrel", &"center_wheel", &"movement"]:
				check(w.remove(s), "se saca %s" % s)
		var d: Dictionary = JSON.parse_string(JSON.stringify(WatchSerializer.to_dict(w)))
		# Como lo guardaba el juego antes: agujas en una pieza y todo el interior en el movimiento.
		for home in ["parts", "loose"]:
			if d[home].has("minute_hand"):
				d[home]["hands"] = d[home]["minute_hand"].duplicate()
				d[home]["hands"]["dirt"] = 21.0
			for s in ["barrel", "bridge", "escapement", "balance", "motion", "stem", "screw_1", "screw_2", "center_wheel", "third_wheel", "fourth_wheel", "hour_hand", "minute_hand", "second_hand"]:
				d[home].erase(s)
		var back := WatchSerializer.from_dict(d)
		check(back != null and back.parts.size() == w.parts.size() and back.loose.size() == w.loose.size() and back.part(&"third_wheel").condition.dirt == 33.0 and back.part(&"hour_hand").condition.dirt == 21.0,
			"una partida anterior conserva el reloj (%s)" % ("desarmado" if loose else "armado"))


func _photo(_bench, out: String, name: String) -> void:
	await create_timer(0.8).timeout
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

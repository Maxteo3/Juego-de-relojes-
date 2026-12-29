extends SceneTree
## Muebles en cajas (comprar sin colocar, guardar, colocar, devolver) y la luz según la hora.
## Godot --headless --path game -s res://tests/pack_test.gd   (con ventana: -- <carpeta> para fotos)

const Furn = preload("res://scripts/core/furniture_catalog.gd")
var failed := 0
var out := ""
var main
var gs


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	print(("OK   " if cond else "FALLO ") + what)
	if not cond:
		failed += 1


func shot(n: String) -> void:
	if out != "":
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("caja_%s.png" % n))


func frames(n := 3) -> void:
	for i in n:
		await physics_frame


func press(key: int) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = true
	root.push_input(e)
	await process_frame


func boxed() -> Array:
	return get_nodes_in_group("furniture_boxes")


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
		root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	gs = root.get_node("GameState")
	gs.reset()
	for f in main.furniture_nodes():
		main.furniture_root.remove_child(f)
		f.free()
	main._sync_furniture()
	gs.expansion = 3
	main._on_expansion_bought()
	gs.xp = 100000
	gs.money = 10000000
	main.player.position = Vector3(0, 0.05, 2.0)
	main.player.rotation = Vector3.ZERO
	main.player._pitch = -0.35
	main.player.camera.rotation.x = -0.35
	await frames(5)
	for f in Furn.FURNITURE:
		check(ResourceLoader.exists("res://assets/textures/cajas/mueble_%s.png" % f["id"]), "imagen en la caja: " + f["id"])
	await _buy()
	await _keep()
	await _give_back()
	await _customers()
	await _save()
	_light()
	print("PACK: %d fallos" % failed)
	quit(failed)


# --- Comprar y no colocar
func _buy() -> void:
	var p = main.player
	var m: int = gs.money
	main._on_buy_furniture("workbench")
	check(gs.money == m - int(Furn.get_def("workbench")["cost"]) and main.placement.active, "se paga y pasa a colocar")
	check(gs.furniture_error("workbench") == "Ya tienes el máximo", "el que está en su caja cuenta para el máximo")
	await press(KEY_ESCAPE)
	check(not main.placement.active and boxed().size() == 1 and p.held_box == boxed()[0] and p.held_box.visible, "sin colocar, queda en su caja, en los brazos")
	check(not gs.has_workbench() and main.workbench() == null, "guardado no se puede usar")
	await create_timer(0.4).timeout
	await frames()
	check("Clic: Colocar · X: Devolver" in p._last_prompt, "ayuda: " + p._last_prompt)
	await shot("en_brazos")
	p.drop_box()
	await create_timer(0.8).timeout
	check(p.held_box == null and boxed()[0].get_parent() == main, "se suelta como las demás")
	await shot("suelo")
	main._on_buy_furniture("sofa")
	main.placement.cancel()
	main._on_buy_furniture("plant")
	main.placement.cancel()
	check(boxed().size() == 3 and p.held_box.type == "sofa", "con otra en brazos, la nueva queda en el suelo")
	p.drop_box()
	p.pick_up(boxed().filter(func(b): return b.type == "workbench")[0])
	main.open_box(p.held_box)
	main.placement.set_target(Vector3(-4.0, 0, 1.0))
	m = gs.money
	check(main.placement.confirm() and gs.has_workbench() and gs.money == m, "se coloca desde la caja, sin volver a pagar")
	await frames()
	check(boxed().size() == 2 and p.held_box == null, "y la caja desaparece")


# --- Guardar lo que ya está puesto
func _keep() -> void:
	var p = main.player
	var c = main.spawn_furniture({"uid": gs.new_uid(), "type": "case_medium", "x": 0.0, "z": 0.0, "rot": 0})
	main._sync_furniture()
	c.set_stock("kronel_basic", 5)
	for i in boxed().size():  # a un lado, para no taparla
		boxed()[i].stay()
		boxed()[i].position = Vector3(-5.0 + i, 0.2, 4.0)
	p.position = Vector3(0, 0.05, 1.7)
	await frames(6)
	check(p.looked_at == c and "B: Guardar" in p._last_prompt, "ayuda al mirar una vitrina: " + p._last_prompt)
	await press(KEY_B)
	await create_timer(0.9).timeout
	check(main.cases().is_empty() and p.held_box != null and p.held_box.type == "case_medium" and p.held_box.used, "B: la vitrina queda en su caja")
	var w: Array = get_nodes_in_group("boxes").filter(func(b): return b.is_stock())
	check(w.size() == 1 and w[0].watch_id == "kronel_basic" and w[0].count == 5, "sus relojes, en otra caja")
	await shot("vitrina_guardada")
	# Una caja de mueble no repone vitrinas.
	var small = main.spawn_furniture({"uid": gs.new_uid(), "type": "case_small", "x": 4.0, "z": 0.0, "rot": 0})
	check(not small.can_accept(p.held_box.watch_id) and small.get_prompt(p) == "", "no se mezcla con los relojes")
	main.open_box(p.held_box)
	main.placement.set_target(Vector3(-2.0, 0, -4.0))
	check(main.placement.confirm() and main.cases().size() == 2, "se vuelve a colocar")
	w[0].free()
	# Guardar también desde el modo mover.
	main.start_move(small)
	await press(KEY_B)
	check(p.held_box != null and p.held_box.type == "case_small" and main.cases().size() == 1, "B mientras se mueve")
	p.drop_box()
	# Vitrina de ocasión: los relojes van al cajón, si caben.
	var u = main.spawn_furniture({"uid": gs.new_uid(), "type": "case_used", "x": 4.0, "z": 0.0, "rot": 0})
	main._sync_furniture()
	var watch = gs.buy_lot(3)
	check(watch != null and u.place(watch, 0), "un reloj usado en la vitrina")
	check(main.pack(u) and watch.location == "storage" and gs.storage_watches().has(watch), "el usado vuelve al cajón")
	p.drop_box()
	# La segunda caja.
	var r = main.spawn_furniture({"uid": gs.new_uid(), "type": "register2", "x": 0.0, "z": 0.0, "rot": 0})
	main._sync_furniture()
	r.reg.queue.append(p)
	check(not main.pack(r) and main.registers().size() == 2, "con gente en la fila no se guarda")
	r.reg.queue.clear()
	check(main.pack(r) and main.registers().size() == 1, "vacía, sí")
	await frames()
	check(main.cash.till in [null, main.register] and main.best_register() == main.register, "se cobra en la principal")
	p.drop_box()


# --- Devolver
func _give_back() -> void:
	var p = main.player
	for t in [["floor_lamp", false, 1.0], ["floor_clock", true, 0.7]]:
		main._box_up(t[0], t[1])
		var m: int = gs.money
		var n := boxed().size()
		await press(KEY_X)
		check(main.return_ui.visible and p.frozen, "X abre la devolución")
		if t[1]:
			await shot("devolver")
		main.return_ui.confirm()
		await frames()
		check(gs.money == m + roundi(int(Furn.get_def(t[0])["cost"]) * t[2]) and boxed().size() == n - 1, "%s: devuelven el %d %%" % [t[0], roundi(t[2] * 100)])
		check(p.held_box == null and not p.frozen and not main.return_ui.visible, "manos libres")
	main._box_up("plant", false)
	await press(KEY_X)
	main.return_ui.close_panel()
	check(p.held_box != null and not p.frozen, "cerrar no devuelve nada")
	p.drop_box()


# --- Que un cliente vaya a una vitrina que se guarda
func _customers() -> void:
	var c = main.cases()[0]
	c.set_stock("kronel_basic", 3)
	var who = main.spawn_customer("buyer")
	who.position = main.door_inside
	who.path = []
	who._choose_case()
	check(who.target_case == c, "un cliente va a la vitrina")
	main.pack(c)
	check(who.target_case == null, "se guarda: ya no va a ella")
	who._decide()
	check(who.state == who.State.LEAVE, "no queda nada que mirar y se va")
	main.player.drop_box()
	who.free()


# --- Al guardar la partida
func _save() -> void:
	main._collect_state()
	var before: Array = boxed().map(func(b): return [b.type, b.used])
	before.sort()
	var clean: Array = gs._clean_boxes(JSON.parse_string(JSON.stringify(gs.boxes)))
	var kept: Array = clean.filter(func(b): return b.has("furniture")).map(func(b): return [b["furniture"], b["used"]])
	kept.sort()
	check(before == kept and before.size() >= 5, "las %d cajas de muebles se guardan con la partida" % before.size())
	check(gs._clean_boxes([{"furniture": "nada"}, {"id": "nada", "count": 2}]).is_empty(), "lo desconocido se descarta")
	for b in get_nodes_in_group("boxes"):
		b.free()
	for b in clean:
		main._restore_box(b)
	check(boxed().size() == before.size(), "y vuelven al cargarla")
	if out != "":  # una de cada
		for b in get_nodes_in_group("boxes"):
			b.free()
		for f in main.furniture_nodes():
			f.visible = false
		for i in Furn.FURNITURE.size():
			var b = main._restore_box({"furniture": Furn.FURNITURE[i]["id"], "used": false, "count": 1, "x": (i % 5 - 2) * 0.72, "y": 0.2 + (i / 5) * 0.4, "z": 0.6, "rot": 0.35 if i % 5 == 4 else 0.0})
		main.player.position = Vector3(0, 0.05, 2.7)
		main.player.camera.rotation.x = -0.3
		main.player._pitch = -0.3
		await shot("todas")


func _light() -> void:
	var l = main.day_light
	var seen := []
	for m: float in [540.0, 780.0, 1110.0, 1260.0]:
		main.clock = m
		l.refresh()
		seen.append([l.sun.light_energy, l.night, l._env.ambient_light_energy])
	check(seen[1][1] == 0.0 and seen[2][1] > 0.2 and seen[3][1] == 1.0, "de día a noche según la hora")
	check(seen[3][0] < 0.3 * seen[1][0] and l._night_lights.all(func(x): return x[0].visible), "de noche, farolas encendidas y poca luz")
	main.clock = 540.0
	l.refresh()
	check(l.night == 0.0 and l._night_lights.all(func(x): return not x[0].visible), "por la mañana vuelve el sol")

extends SceneTree
## Empleados (contratar, sueldos, cobrar, reponer, reparar, despedir) y cajas del camión que no se
## atraviesan. Godot --headless --fixed-fps 30 --path game -s res://tests/staff_test.gd
## Con ventana: -- <carpeta> [tienda|web] guarda además fotos (de todo o de una parte).

const Staff = preload("res://scripts/core/staff.gd")

var failed := 0
var out := ""
var main
var gs


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	if cond:
		print("OK   " + what)
	else:
		failed += 1
		printerr("FALLO " + what)


func shot(n: String) -> void:
	if out != "":
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


## Espera (en tiempo de juego) a que se cumpla `what`.
func until(what: Callable, seconds: float) -> bool:
	Engine.time_scale = 4.0 if out != "" else 1.0  # con ventana, a cámara rápida
	var t := 0.0
	while t < seconds:
		if what.call():
			Engine.time_scale = 1.0
			return true
		await process_frame
		t += root.get_process_delta_time()
	Engine.time_scale = 1.0
	return what.call()


func boxes() -> Array:
	return get_nodes_in_group("boxes").filter(func(b): return not b.is_queued_for_deletion())


func look_from(p: Vector3, at: Vector3) -> void:
	var cam: Camera3D = root.get_node_or_null("Foto")
	if cam == null:
		cam = Camera3D.new()
		cam.name = "Foto"
		cam.fov = 60
		root.add_child(cam)
	cam.look_at_from_position(p, at)
	cam.make_current()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	var part := a[1] if a.size() > 1 else ""
	seed(3)
	gs = root.get_node("GameState")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	gs.reset()
	gs.money = 1000000
	gs.licenses.append("vantor_sport")
	for b in boxes():
		b.free()
	if part != "web":
		await _shop()
	if part != "tienda":
		await _web()
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)


func _shop() -> void:
	var save := "user://prueba_empleados.json"
	# --- Cajas del camión
	gs.order("kronel_basic", 1)
	gs.order("vantor_sport", 1)
	gs.order("kronel_basic", 2)
	await until(func(): return main.truck and main.pending_deliveries.is_empty(), 60)
	await create_timer(1.6).timeout
	var bs := boxes()
	check(bs.size() == 4, "llegan las 4 cajas")
	var clear := true
	for i in bs.size():
		for j in i:
			var d: Vector3 = (bs[i].position - bs[j].position).abs()
			if d.x < 0.5 and d.y < 0.38 and d.z < 0.4:
				clear = false
	check(clear, "ninguna caja atraviesa a otra")
	look_from(Vector3(-3.6, 2.2, 3.9 + 5.2), Vector3(-3.9, 0.2, 5.8))
	await shot("cajas")

	# --- Reglas
	check(Staff.stars("nico", "cajero") == 3 and Staff.stars("nico", "reparador") == 1, "estrellas por puesto")
	check(gs.hire_error("lorenzo", "reparador").contains("nivel"), "los mejores piden nivel")
	check(gs.hire_error("tobias", "repositor").contains("nivel 3"), "antes del nivel 3, ninguno")
	gs.xp = gs.LEVEL_XP[2]
	var before: int = gs.money
	check(gs.hire("tobias", "repositor") and gs.money == before - Staff.wage("tobias"), "contratar paga el primer día")
	check(not gs.hire("nico", "cajero"), "en el nivel 3 solo cabe uno")
	var kinds := {}
	for p in Staff.PEOPLE:
		var l := Staff.look(p["id"], "cajero")
		check(l["uniform"] == "cajero" and l.has("head"), "aspecto propio: " + p["name"])
		kinds[[l["body"], l["hair"], l["skin"], l["head"]]] = true
	check(kinds.size() == Staff.PEOPLE.size(), "no hay dos empleados iguales")

	# --- Repositor
	for c in main.cases():
		c.set_stock("", 0)
	var e = main.employees["tobias"]
	check(e.position.z > 5.0, "llega andando desde la calle")
	check(await until(func(): return e.box != null, 60), "coge una caja")
	await create_timer(1.0).timeout
	look_from(e.position + Vector3(-1.6, 1.7, -2.2), e.position + Vector3(0, 1.1, 0))
	await shot("repositor_lleva")
	check(await until(func(): return main.cases()[0].count > 0 or main.cases()[1].count > 0, 60), "coloca relojes")
	look_from(e.position + Vector3(1.8, 1.8, 1.6), e.position + Vector3(0, 1.0, -0.5))
	await shot("repositor_coloca")
	check(await until(func(): return main.cases().all(func(c): return c.count == c.capacity), 150), "llena las vitrinas")
	check(await until(func(): return e.box == null, 60), "devuelve la caja que sobra")
	var total := 0
	for b in boxes():
		total += b.count
	for c in main.cases():
		total += c.count
	var ordered := 0
	for id in ["kronel_basic", "vantor_sport", "kronel_basic", "kronel_basic"]:
		ordered += int(load("res://scripts/core/catalog.gd").get_watch(id)["box"])
	check(total == ordered, "no se pierde ni un reloj (%d de %d)" % [total, ordered])

	# --- Cajero
	gs.xp = gs.LEVEL_XP[gs.GATES[6] - 1]
	check(gs.hire("nico", "cajero"), "contrata cajero")
	var nico = main.employees["nico"]
	check(await until(func(): return nico.position.distance_to(main.register.behind()) < 0.1, 60), "va detrás del mostrador")
	main._open_store()
	main._spawn_timer = 999.0
	var c = main.spawn_customer("buyer")
	c.carrying_id = "kronel_basic"
	c.carrying_count = 2
	c.price = 5800
	c.position = Vector3(2.0, 0, 1.2)
	c.path = []
	c._go_pay()
	var sales: int = gs.day_stats["sales"]
	check(await until(func(): return nico.client != null, 20), "atiende al cliente")
	await create_timer(1.0).timeout
	look_from(Vector3(3.0, 1.9, 3.6), Vector3(4.8, 1.1, 1.1))
	await shot("cajero")
	check(await until(func(): return gs.day_stats["sales"] == sales + 2, 25), "cobra los dos relojes")
	var s = main.spawn_customer("seller")
	s.position = Vector3(2.0, 0, 1.2)
	s.path = []
	s.state = s.State.TO_QUEUE
	main.register.join_queue(s)
	check(await until(func(): return nico._called == s, 20), "te avisa si traen un reloj")
	check(s.state == s.State.IN_QUEUE, "comprar relojes lo decides tú")
	s._give_up()

	# --- Reparador
	check(gs.hire("evaristo", "reparador"), "contrata reparador")
	var ev = main.employees["evaristo"]
	check(await until(func(): return ev.status.contains("banco"), 20), "sin banco, lo dice")
	main.spawn_furniture({"uid": gs.new_uid(), "type": "workbench", "x": -4.8, "z": 1.0, "rot": 1})
	main._sync_furniture()
	main._rebuild_nav()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var job: Dictionary = gs.Jobs.create(rng, 6, gs.day, {})
	job["needs"] = ["run", "deep"]
	for p in job["watch"].parts.values():
		p.condition.dirt = 60.0
	job["watch"].part(&"movement").condition.lubrication = 0.0
	gs.jobs.append(job)
	check(await until(func(): return ev.watch != null and ev.path.is_empty(), 40), "se pone con el encargo")
	await create_timer(1.0).timeout
	look_from(ev.position + Vector3(1.9, 1.7, 1.9), ev.position + Vector3(-0.3, 0.95, 0))
	await shot("reparador")
	check(await until(func(): return gs.Jobs.missing(job).is_empty(), 200), "deja el encargo listo: %s" % [gs.Jobs.missing(job)])
	# Una estrella: limpia, pero no sabe lubricar.
	var w: WatchInstance = gs.Jobs.create(rng, 6, gs.day, {})["watch"]
	for p in w.parts.values():
		p.condition.dirt = 0.0
	w.part(&"movement").condition.lubrication = 0.0
	check(Staff.next_task(w, ["run"], 1, false).is_empty() and not Staff.next_task(w, ["run"], 2, false).is_empty(), "con una estrella no sabe lubricar")

	# --- Cambiar de puesto, guardar, sueldos y despedir
	check(gs.assign("nico", "repositor") and gs.role_of("tobias") == "cajero", "se intercambian el puesto")
	check(main.employees["nico"].role == "repositor", "y cambian de uniforme en la tienda")
	gs.save_game(save)
	var team: Array = gs.staff.duplicate(true)
	gs.load_game(save)
	check(gs.staff == team, "se guardan con la partida")
	gs.money = Staff.wage(team[0]["id"]) + 100
	var msgs: Array = gs.pay_wages()
	check(gs.staff.size() == 1 and msgs.size() == 3, "quien no cobra se va")
	var last = main.employees[gs.staff[0]["id"]]
	gs.fire(last.id)
	var gone: WeakRef = weakref(last)
	check(main.employees.is_empty() and last.leaving, "despedido, se marcha")
	check(await until(func(): return gone.get_ref() == null, 90), "sale a la calle y desaparece")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))


func _web() -> void:
	gs.xp = gs.LEVEL_XP[gs.GATES[6] - 1]
	gs.money = 90000
	gs.jobs.clear()
	gs.hire("nico", "cajero")
	main._open_computer()
	var ui = main.computer_ui
	ui.open_app("staff")
	check(ui.tabs.get_tab_title(ui.staff.get_index()) == "Empleados", "hay una pestaña Empleados")
	await create_timer(2.5).timeout
	await shot("web_lista")
	ui.staff.show_list("reparador")
	await shot("web_filtro")
	ui.staff.open_profile("evaristo")
	await shot("web_perfil")
	ui.staff._hire("evaristo", "reparador")
	check(gs.role_of("evaristo") == "reparador", "se contrata desde el perfil")
	await shot("web_contratado")
	ui.staff._scroll.scroll_vertical = 9999
	await shot("web_perfil_abajo")

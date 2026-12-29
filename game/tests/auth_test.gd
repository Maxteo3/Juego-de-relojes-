extends SceneTree
## Puesto de autenticidad: qué delata cada prueba, los veredictos y el vendedor que espera.
## Godot --headless --path game -s res://tests/auth_test.gd   (con ventana: -- <carpeta> para fotos)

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
		await create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func make(auth: int, seed_value: int, model := "diver_1968") -> WatchInstance:
	var w := WatchFactory.create(load("res://data/watches/%s.tres" % model), seed_value, 0.0)
	w.authenticity = auth
	w.part(&"movement").condition.lubrication = 80.0
	return w


func seller(auth: int, n: int) -> Node:
	var c = main.spawn_customer("seller")
	c.offer["watch"] = make(auth, n)
	c.offer["asking"] = 40000
	main._open_checkout(c)
	return c


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	seed(4)
	gs = root.get_node("GameState")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	gs.reset()
	_rules()
	await _seller()
	await _mine()
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)


func _rules() -> void:
	var fair := true
	var same := true
	var caught := [0, 0, 0, 0]
	for m in AuthTests.SPECS:
		var s: Dictionary = AuthTests.SPECS[m]
		for n in 40:
			for auth in 4:
				var w := make(auth, n, m)
				# Lo que vería un jugador atento, con todas las herramientas.
				var g: float = AuthTests.run(w, "peso")["grams"]
				var off: Array = []
				if AuthTests.run(w, "lupa")["crooked"]: off.append("lupa")
				if absf(g - s["weight"]) > AuthTests.WEIGHT_MARGIN: off.append("peso")
				if AuthTests.run(w, "sonido")["ticks"] != s["ticks"]: off.append("sonido")
				var num: String = AuthTests.run(w, "serie")["number"]
				var tail := int(num.get_slice("-", 1))
				if int(num.get_slice("-", 0)) != s["year"] or tail < s["serial"][0] or tail > s["serial"][1]: off.append("serie")
				if AuthTests.run(w, "uv")["glow"] > 0.5: off.append("uv")
				var cal := AuthTests.run(w, "calibre")
				if cal["rubies"] != s["rubies"] or cal["mark"] != s["calibre"]: off.append("calibre")
				var should: Array = AuthTests.TESTS.filter(func(t): return auth > 0 and t["catches"].has(auth)).map(func(t): return t["id"])
				if off != should:
					fair = false
					printerr(m, " ", n, " ", auth, " ", off, " ", should)
				caught[auth] = off.size()
				same = same and AuthTests.run(w, "peso") == AuthTests.run(w, "peso")
	check(fair, "cada medida delata justo a las copias que debe, y nunca a un original")
	check(caught == [0, 6, 4, 1], "burda, buena y casi perfecta se delatan en %s pruebas" % [caught])
	check(same, "un reloj da siempre la misma medida")
	var dry := make(1, 3)
	dry.part(&"movement").condition.lubrication = 0.0
	check(AuthTests.run(dry, "sonido")["ticks"] == 0 and not AuthTests.gives_away(dry, "sonido"), "un reloj parado no se puede escuchar")


func _seller() -> void:
	gs.xp = gs.LEVEL_XP[gs.GATES[2] - 1]
	gs.money = 500000
	var ui = main.seller_ui
	var view = main.auth
	var c = seller(2, 11)
	check(ui.visible and ui._station_btn.disabled, "sin el puesto, solo hay lupa")
	ui.reject_offer()
	check(gs.furniture_error("auth_station") == "", "el puesto se compra en el nivel 3")
	main.spawn_furniture({"uid": gs.new_uid(), "type": "auth_station", "x": -3.2, "z": 0.4, "rot": 0})
	main._sync_furniture()
	main._rebuild_nav()
	check(gs.has_auth_station() and gs.furniture_error("auth_station") == "Ya tienes el máximo", "uno por tienda")
	main.player.position = Vector3(-3.0, 0.1, 3.0)
	main.player.rotation.y = 0.0
	await shot("puesto")

	c = seller(2, 12)
	check(not ui._station_btn.disabled, "con el puesto se puede llevar allí")
	await shot("vendedor")
	ui.examine()
	check(view.active and not ui.visible and main.player.frozen, "se examina en el puesto")
	await shot("examen_inicio")
	view.verdict(true)
	check(view.active, "sin pruebas no hay veredicto")
	view.run_test("serie")
	check(view.done.is_empty(), "el número de serie pide el kit")
	view.run_test("peso")
	await create_timer(0.6).timeout
	await shot("examen_peso")
	view.close_panel()
	check(ui.visible and ui.customer == c and main.player.frozen, "cerrar sin decidir vuelve con el vendedor")
	ui.examine()
	view.run_test("peso")
	var xp: int = gs.xp
	view.verdict(true)
	check(ui.visible and c.offer["watch"].auth_detected and gs.xp == xp + gs.XP_DETECT_REPLICA, "acertar que es copia da experiencia")
	check(c.offer["asking"] < 40000 * 0.4, "y el vendedor baja el precio (%d)" % c.offer["asking"])
	await shot("vendedor_pillado")
	ui.reject_offer()
	check(not main.player.frozen and not view.active, "se vuelve a la tienda")

	c = seller(0, 13)
	ui.examine()
	view.run_test("lupa")
	xp = gs.xp
	view.verdict(true)
	check(not ui.visible and ui.customer == null and not main.player.frozen, "acusar a un original: el vendedor se ofende y se va")
	check(gs.xp == maxi(xp + gs.XP_FALSE_ALARM, gs.xp_for_current()), "y pierdes experiencia")
	c = seller(3, 14)
	ui.examine()
	view.run_test("lupa")
	view.verdict(false)
	check(ui.visible and c.offer["watch"].auth_passed, "darlo por original vuelve a la compra")
	var honest := make(0, 15)
	honest.auth_passed = true
	check(Authenticity.status_text(c.offer["watch"]) == Authenticity.status_text(honest), "el juego no te avisa si te equivocaste")
	check(ui.buy(), "se puede comprar")


func _mine() -> void:
	var view = main.auth
	var w := make(3, 20, "dress_1975")
	gs.add_used_watch(w)
	gs.equipment = ["auth_kit", "calibre_analyzer"]
	main._open_station()
	check(view.active and view._list.size() == 2, "examina tus relojes")
	view._set_watch(w)
	for id in ["lupa", "sonido", "serie", "uv", "calibre"]:
		view.run_test(id)
		await shot("prueba_" + id)
	check(view.done.size() == 5, "con todo el equipo, todas las pruebas")
	view.verdict(true)
	check(w.auth_detected and view.active, "el calibre delata la casi perfecta")
	await shot("examen_copia")
	var crude := make(1, 21)
	gs.add_used_watch(crude)
	view.close_panel()
	main._open_station()
	view._set_watch(crude)
	for id in ["lupa", "sonido", "uv", "calibre"]:
		view.run_test(id)
		await shot("burda_" + id)
	var o := make(0, 22, "field_1962")
	gs.add_used_watch(o)
	view.close_panel()
	main._open_station()
	view._set_watch(o)
	view.run_test("peso")
	var money: int = gs.money
	view.verdict(true)
	check(gs.money == money - view.EXPERT_COST and Authenticity.status_text(o).begins_with("Original"), "equivocarte con uno tuyo cuesta el perito")
	view.close_panel()
	await process_frame
	check(not main.player.frozen, "al cerrar se vuelve a andar")
	var back := WatchSerializer.from_dict(WatchSerializer.to_dict(o))
	check(back.auth_passed and back.auth_checked == 3, "el veredicto se guarda")

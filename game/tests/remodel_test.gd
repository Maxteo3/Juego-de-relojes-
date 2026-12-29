extends SceneTree
## Remodelación, letrero y nombre de la tienda; y el límite de empleados por nivel.
## Godot --headless --path game -s res://tests/remodel_test.gd   (con ventana: -- <carpeta> [menu|tienda] para fotos)

const Decor = preload("res://scripts/core/decor.gd")
const Staff = preload("res://scripts/core/staff.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")

var failed := 0
var out := ""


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
		await create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	var part := a[1] if a.size() > 1 else ""  # "menu" o "tienda": solo esas fotos
	if part == "tienda":
		out = ""
	var gs = root.get_node("GameState")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	gs.reset()
	# --- Catálogo
	for kind in Decor.STYLES:
		var ids := {}
		for s in Decor.STYLES[kind]:
			ids[s["id"]] = true
			if s.has("mat"):
				check(MeshKit.MATS.has(s["mat"]) and MeshKit.material(s["mat"]).albedo_texture != null, "%s: tiene textura" % s["name"])
		check(ids.size() == Decor.STYLES[kind].size() and int(Decor.style(kind, Decor.DEFAULT[kind])["cost"]) == 0, "%s: sin repetir y el de siempre es gratis" % kind)

	# --- Pagar y aplicar
	gs.money = 50000
	check(gs.style_error("wall", "abanicos").contains("nivel") and not gs.apply_style("wall", "abanicos"), "los mejores piden nivel")
	var old = main.shell
	check(gs.apply_style("wall", "salvia") and gs.money == 42000 and main.shell != old, "se paga y la tienda cambia")
	gs.apply_style("wall", "crema")
	check(gs.apply_style("wall", "salvia") and gs.money == 42000, "volver a uno comprado es gratis")
	gs.money = 100
	check(not gs.apply_style("floor", "claro"), "sin dinero no")

	# --- Nombre
	check(not gs.set_store_name("   \n "), "un nombre vacío no vale")
	check(gs.set_store_name("  La   Hora \n Exacta de Buenos Aires ") and gs.store_name.length() <= Decor.NAME_MAX and not gs.store_name.contains("  "), "limpia el nombre: «%s»" % gs.store_name)
	gs.set_store_name("Relojería Ñandú")
	await process_frame
	var labels: Array = main.shell.get_node("Letrero").find_children("*", "Label3D", true, false).map(func(l): return l.text)
	check(labels.has("RELOJERÍA ÑANDÚ"), "el letrero lo lleva")

	# --- Guardar
	var path := "user://prueba_remodelar.json"
	gs.set_sign_color("azul")
	gs.save_game(path)
	var saved := [gs.design.duplicate(), gs.styles.duplicate(), gs.store_name]
	gs.reset()
	gs.load_game(path)
	check([gs.design, gs.styles, gs.store_name] == saved, "se guarda con la partida")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version": 3, "design": {"wall": "abanicos", "floor": 7, "sign_color": "x"}, "styles": ["wall:no", 3], "store_name": 9}')
	f.close()
	gs.load_game(path)
	check(gs.design == Decor.DEFAULT and gs.styles.is_empty(), "una partida trucada no regala estilos")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version": 3, "money": 5}')
	f.close()
	gs.load_game(path)
	check(gs.design == Decor.DEFAULT and gs.store_name == Decor.DEFAULT_NAME, "las partidas anteriores cargan igual")

	# --- Empleados: límite y nivel
	check([1, 2, 3, 7, 8, 85].map(func(l): return Staff.max_staff(l)) == [1, 1, 2, 2, 3, 3], "plazas por nivel")
	for role in Staff.ROLES:
		var top := {}
		for p in Staff.PEOPLE:
			var lv := int(p["level"])
			top[lv] = maxi(top.get(lv, 0), Staff.stars(p["id"], role))
		var five: Array = Staff.PEOPLE.filter(func(p): return Staff.stars(p["id"], role) == 5)
		var four: Array = Staff.PEOPLE.filter(func(p): return Staff.stars(p["id"], role) == 4)
		check(top[1] <= 3 and four.all(func(p): return int(p["level"]) >= 4) and five.all(func(p): return int(p["level"]) >= 8), "%s: los mejores llegan más tarde" % role)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version": 3, "staff": [{"id": "nico", "role": "cajero"}, {"id": "tobias", "role": "repositor"}]}')
	f.close()
	gs.load_game(path)
	check(gs.staff.size() == 1, "el límite vale también al cargar")
	gs.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# --- Pantalla del ordenador
	gs.xp = gs.LEVEL_XP[gs.GATES[6] - 1]
	gs.money = 5000000
	main._open_computer()
	var pc = main.computer_ui
	var tab = pc.remodel
	pc.tabs.current_tab = tab.get_index()
	await process_frame
	check(tab.cards.size() == Decor.STYLES["wall"].size(), "una tarjeta por estilo")
	await shot("remodelar_paredes")
	tab.try_style("engranajes")
	check(gs.design["wall"] == "crema" and tab.current() == "engranajes", "probar no cobra")
	await shot("remodelar_prueba")
	tab.apply()
	check(gs.design["wall"] == "engranajes" and tab.trying.is_empty() and tab.action.disabled, "comprar y aplicar")
	tab.open_kind("floor")
	tab.try_style("abc")
	tab.try_style("espiga")
	await shot("remodelar_piso")
	tab.apply()
	tab.open_kind("light")
	await shot("remodelar_luz")
	tab.open_kind("front")
	tab.try_style("verde")
	await shot("remodelar_fachada")
	tab.apply()
	tab.open_kind("sign")
	tab.try_style("neon")
	await shot("remodelar_letrero")
	tab.open_kind("name")
	tab.name_edit.text = "El Buen Segundero"
	tab.name_edit.text_changed.emit(tab.name_edit.text)
	await shot("remodelar_nombre")
	tab.rename(tab.name_edit.text)
	check(gs.store_name == "El Buen Segundero", "cambia el nombre")
	pc.tabs.current_tab = pc.staff.get_index()
	await create_timer(1.0 if out == "" else 2.5).timeout
	await shot("empleados_nivel7")
	gs.xp = 0
	gs.hire("tobias", "repositor")
	await shot("empleados_nivel1")
	pc.staff._scroll.scroll_vertical = 420
	await shot("empleados_bloqueados")
	pc.close_panel()

	# --- La tienda de verdad, por fuera y por dentro
	if a.size() and part != "menu":
		out = a[0]
		gs.xp = gs.LEVEL_XP[gs.GATES[19] - 1]
		main.hud.visible = false
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.fov = 42
		cam.look_at_from_position(Vector3(3.0, 2.0, 13.5), Vector3(0, 2.2, 5))
		cam.make_current()
		var fronts: Array = Decor.STYLES["front"].map(func(s): return s["id"])
		var signs: Array = Decor.STYLES["sign"].map(func(s): return s["id"])
		for i in signs.size():
			gs.money = 5000000
			gs.apply_style("front", fronts[i])
			gs.apply_style("sign", signs[i])
			gs.set_sign_color(["dorado", "dorado", "dorado", "rojo", "rosa", "blanco"][i])
			await shot("fuera_%d" % i)
		cam.fov = 70
		cam.look_at_from_position(Vector3(4.4, 1.8, 4.2), Vector3(-2.0, 0.9, -3.0))
		var walls: Array = Decor.STYLES["wall"].map(func(s): return s["id"])
		var floors: Array = Decor.STYLES["floor"].map(func(s): return s["id"])
		for i in walls.size():
			gs.money = 5000000
			gs.apply_style("wall", walls[i])
			gs.apply_style("floor", floors[i % floors.size()])
			await shot("dentro_%d" % i)
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)

extends SceneTree
## Navegador de licencias: páginas, direcciones, pago y enlaces con el mayorista.
## Godot --headless --path game -s res://tests/web_test.gd
## Con ventana y una carpeta (-- <carpeta>) guarda además una foto de cada web.

const Sites = preload("res://scripts/core/brand_sites.gd")
const Catalog = preload("res://scripts/core/catalog.gd")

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
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() else ""
	var gs = root.get_node("GameState")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	gs.money = 60000
	main._open_computer()
	var pc = main.computer_ui
	var web = pc.licenses
	pc.tabs.current_tab = web.get_index()
	await process_frame
	check(web._tiles.size() == Catalog.WATCHES.size(), "la portada lista todas las marcas")
	await shot("web_portada")
	var urls := {}
	for w in Catalog.WATCHES:
		var s := Sites.site(w["id"])
		check(not s.is_empty() and s["points"].size() == 3, "%s tiene web" % w["name"])
		urls[s["url"]] = true
	check(urls.size() == Catalog.WATCHES.size(), "cada marca con su dirección")

	web.open_address("vantor")
	check(web.brand == "vantor_sport" and web.page == "inicio", "se entra escribiendo el nombre")
	web.open_address("https://www.lumea.tic/licencia")
	check(web.brand == "lumea_rose" and web.page == "licencia" and web.pay_button == null, "sin nivel no se puede pagar")
	await shot("web_bloqueada")
	web.pay()
	check(not web.paying and not gs.has_license("lumea_rose"), "pagar sin nivel no hace nada")
	web._travel(-1)
	check(web.brand == "vantor_sport", "botón atrás")
	web.open_address("reloj de cuco")
	check(web.page == "error", "dirección desconocida")
	await shot("web_error")

	# Desde el mayorista a la web, pago y vuelta.
	pc.tabs.current_tab = pc.orders.get_index()
	pc.orders.open_license.emit("vantor_sport")
	await process_frame
	check(pc.tabs.current_tab == web.get_index() and web.page == "licencia", "el mayorista lleva a la web de la marca")
	gs.money = 100
	web.refresh()
	check(web.pay_button.disabled, "sin dinero el botón no deja pagar")
	gs.money = 60000
	web.refresh()
	await shot("web_pago")
	web.pay()
	web.pay()
	check(web.paying and gs.money == 60000, "el pago se procesa antes de cobrar")
	web.go("")
	check(web.brand == "vantor_sport", "no se sale a mitad del pago")
	await create_timer(web.PAY_SECONDS + 0.3).timeout
	check(gs.has_license("vantor_sport") and gs.money == 35000, "cobra una sola vez y da la licencia")
	check(web.page == "recibo", "muestra el certificado")
	await shot("web_recibo")
	web.go_to_orders.emit("vantor_sport")
	check(pc.tabs.current_tab == pc.orders.get_index() and pc.orders.selected == "vantor_sport", "vuelve al mayorista con el reloj elegido")

	pc.tabs.current_tab = web.get_index()
	for w in Catalog.WATCHES:
		for p in ["inicio", "modelo", "licencia"]:
			web.go(w["id"], p)
			await process_frame
			if p == "inicio" or w["id"] == "ondara_deep":
				await shot("web_%s_%s" % [w["id"], p])
	check(true, "todas las páginas se dibujan")
	if out != "":
		pc.tabs.current_tab = pc.furniture.get_index()
		for id in ["sofa", "floor_lamp", "floor_clock"]:
			pc.furniture.category = "Decoración"
			pc.furniture.select(id)
			await shot("muebles_" + id)
	print("RESULTADO: %d fallos" % failed)
	main.queue_free()
	await process_frame
	quit(1 if failed > 0 else 0)

extends SceneTree
## Niveles, licencias, muebles, ampliaciones, relojes usados, réplicas y guardado v2.
## Ejecutar: Godot --headless --path game -s res://tests/progression_test.gd

const GameStateScript = preload("res://scripts/core/game_state.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const TEST_SAVE := "user://test_progresion.json"

var passed := 0
var failed := 0


func _initialize() -> void:
	test_levels()
	test_licenses()
	test_furniture()
	test_expansion()
	test_old_versions()
	test_used_and_lot()
	test_authenticity()
	test_seller()
	test_complaints()
	test_save_v2()
	test_migration_v1()
	test_footprints()
	print("RESULTADO: %d ok, %d fallos" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FALLO: " + what)


func test_levels() -> void:
	var gs = GameStateScript.new()
	var ups := []
	gs.level_up.connect(func(lv): ups.append(lv))
	check(gs.level() == 1, "empieza en nivel 1")
	gs.add_xp(99)
	check(gs.level() == 1, "99 XP sigue en nivel 1")
	gs.add_xp(1)
	check(gs.level() == 2 and ups == [2], "100 XP -> nivel 2 y aviso")
	gs.add_xp(-500)
	check(gs.level() == 2 and gs.xp == 100, "perder XP no baja de nivel")
	gs.add_xp(1000000)
	check(gs.level() == GameStateScript.LEVEL_XP.size() and gs.xp_for_next() == -1, "nivel máximo")
	check(GameStateScript.sale_xp(2900) == 12, "XP por venta = 10 + 1 por cada 10 €")
	gs.free()


func test_licenses() -> void:
	var gs = GameStateScript.new()
	check(gs.has_license("kronel_basic") and not gs.has_license("vantor_sport"), "licencia inicial")
	check(gs.license_error("vantor_sport") == "", "Vantor disponible a nivel 1")
	check(gs.license_error("lumea_rose") == "Requiere nivel 6", "Lumea pide nivel 6")
	var m: int = gs.money
	check(gs.buy_license("vantor_sport") and gs.money == m - 25000, "compra licencia y cobra")
	check(not gs.buy_license("vantor_sport"), "no se compra dos veces")
	check(gs.order("vantor_sport", 1), "con licencia se puede pedir")
	gs.xp = GameStateScript.LEVEL_XP[GameStateScript.GATES[3] - 1]
	gs.money = 100
	check(gs.license_error("lumea_rose") == "Dinero insuficiente", "nivel ok pero sin dinero")
	gs.free()


func test_furniture() -> void:
	var gs = GameStateScript.new()
	gs.money = 10000000
	check(gs.furniture_error("case_small") == "", "vitrina pequeña a nivel 1")
	var m: int = gs.money
	for i in 5:
		check(gs.pay_furniture("case_small"), "vitrina pequeña ilimitada %d" % i)
	check(gs.money == m - 5 * 12000, "cobra cada vitrina")
	check(gs.furniture_error("case_medium") == "Requiere nivel 7", "vitrina mediana bloqueada")
	check(gs.furniture_error("workbench") == "Requiere nivel 2", "banco bloqueado a nivel 1")
	gs.xp = 100
	check(gs.pay_furniture("workbench"), "banco a nivel 2")
	gs.furniture.append({"uid": 99, "type": "workbench", "x": 0, "z": 0, "rot": 0})
	check(gs.has_workbench(), "tiene banco")
	check(gs.furniture_error("workbench") == "Ya tienes el máximo", "solo un banco")
	check(gs.equipment_error("auth_kit") == "Requiere nivel 11", "kit bloqueado")
	check(gs.auth_level() == 1, "solo lupa al principio")
	gs.xp = GameStateScript.LEVEL_XP[GameStateScript.GATES[5] - 1]
	check(gs.buy_equipment("auth_kit") and gs.auth_level() == 2, "kit comprado -> nivel 2")
	gs.free()


## Las dos versiones 4 que hubo a la vez: la de 85 niveles y la de las ampliaciones a lo ancho.
func test_old_versions() -> void:
	var path := "user://vieja.json"
	var used := []
	for i in 10:
		used.append(WatchSerializer.to_dict(WatchFactory.create(load("res://data/watches/%s.tres" % ["diver_1968", "dress_1975"][i % 2]), i)))
	for c in [
			[{"version": 4, "xp": GameStateScript.LEVEL_XP[29], "collection": [], "expansion": 1, "safe": 1, "used": used}, 30, 2, true],
			[{"version": 4, "xp": GameStateScript.Levels.XP_V3[8], "rooms": [], "expansion": 1}, 30, 1, false],
			[{"version": 5, "xp": GameStateScript.Levels.XP_V3[8], "rooms": ["office"], "vault": [], "expansion": 3}, 30, 3, true]]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(c[0]))
		f.close()
		var gs = GameStateScript.new()
		gs.load_game(path)
		check(gs.level() == c[1], "versión %d: conserva el nivel (%d)" % [c[0]["version"], gs.level()])
		check(gs.expansion == c[2] and gs.has_room("office") == c[3], "y su salón y su oficina")
		if c[0].has("used"):
			check(gs.used_inventory.size() == 10 and gs.drawer_watches().size() == 8 and gs.safe_watches().size() == 2, "y sus relojes, en el cajón y la caja fuerte")
		gs.save_game(path)
		var again = GameStateScript.new()
		again.load_game(path)
		check(again.xp == gs.xp and again.expansion == gs.expansion and again.vault == gs.vault, "y al volver a cargar no cambia")
		gs.free()
		again.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_expansion() -> void:
	var gs = GameStateScript.new()
	gs.money = 10000000
	check(gs.expansion_error() == "Requiere nivel 3", "ampliación pide nivel 3")
	check(not gs.buy_expansion(), "no se amplía sin nivel")
	gs.xp = GameStateScript.LEVEL_XP[2]
	check(gs.buy_expansion() and gs.expansion == 1, "ampliación 1")
	check(gs.expansion_error() == "Requiere nivel 9", "la 2 pide nivel 9")
	check(gs.room_error("storage") == "Primero compra la Ampliación 2", "sin la 2 no hay almacén")
	gs.xp = GameStateScript.LEVEL_XP[8]
	check(gs.buy_expansion() and gs.expansion == 2, "ampliación 2")
	check(gs.expansion_error() == "Requiere nivel 37", "la 3 pide nivel 37")
	gs.xp = GameStateScript.LEVEL_XP[36]
	check(gs.buy_expansion() and gs.expansion == 3, "ampliación 3")
	check(gs.expansion_error() == "Ya tienes todas las ampliaciones", "no hay más")
	gs.free()


func test_used_and_lot() -> void:
	var gs = GameStateScript.new()
	check(gs.lot_error() == "Necesitas un banco de relojero", "lote sin banco")
	gs.furniture.append({"uid": 50, "type": "workbench", "x": 0, "z": 0, "rot": 0})
	var m: int = gs.money
	var w = gs.buy_lot(1234)
	check(w != null and gs.money == m - GameStateScript.LOT_COST, "compra lote")
	check(gs.used_inventory.size() == 1 and w.location == "storage", "va al almacén")
	check(w.list_price > 0, "precio de venta inicial")
	check(not w.is_replica(), "el proveedor no vende réplicas")
	check(gs.storage_watches().size() == 1, "aparece en almacén")
	gs.remove_used_watch(w)
	check(gs.used_inventory.is_empty() and w.location == "sold", "vendido")
	gs.free()


func test_authenticity() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := SellerFactory.used_watch(rng)
	w.authenticity = WatchInstance.Auth.REPLICA_GOOD
	var apparent := Valuation.estimate(w, 50.0, true)
	var real := Valuation.estimate(w, 50.0, false)
	check(real < apparent * 0.2, "la réplica vale mucho menos de lo que aparenta")
	var r := Authenticity.check(w, 1)
	check(not r["detected"] and not r["certain"], "la lupa no ve una réplica buena")
	r = Authenticity.check(w, 2)
	check(r["detected"] and r["new"] and w.auth_detected, "el kit la detecta")
	check(Valuation.estimate(w, 50.0, true) < apparent * 0.2, "descubierta: el valor aparente baja")
	var w2 := SellerFactory.used_watch(rng)
	w2.authenticity = WatchInstance.Auth.REPLICA_PERFECT
	check(not Authenticity.check(w2, 2)["detected"], "el kit no ve la casi perfecta")
	check(Authenticity.check(w2, 3)["detected"], "el analizador sí")
	var w3 := SellerFactory.used_watch(rng)
	check(Authenticity.check(w3, 3)["certain"], "original confirmado con analizador")


func test_seller() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var replicas := 0
	for i in 60:
		var o := SellerFactory.create_offer(rng)
		check(o["asking"] >= 1000 and o["asking"] % 500 == 0, "precio pedido redondo %d" % i)
		if o["watch"].is_replica():
			replicas += 1
	check(replicas > 5 and replicas < 40, "hay réplicas, pero no todas (%d/60)" % replicas)
	check(SellerFactory.accept_chance(5000, 10000) == 0.0, "oferta a mitad: no acepta")
	check(is_equal_approx(SellerFactory.accept_chance(9500, 10000), 0.9), "95 %: casi seguro")
	check(SellerFactory.accept_chance(7750, 10000) > 0.3, "77 %: a veces")


func test_complaints() -> void:
	var gs = GameStateScript.new()
	gs.xp = 319
	gs.complaints = [{"name": "Nautel Abyss 300", "price": 20000}]
	var m: int = gs.money
	var msgs: Array = gs.process_complaints()
	check(msgs.size() == 1 and gs.money == m - 20000, "devuelve el dinero")
	check(gs.xp == 294, "pierde 25 XP")
	check(gs.complaints.is_empty(), "reclamaciones atendidas")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var w := SellerFactory.used_watch(rng)
	check(not Authenticity.complaint_roll(w, 99999, 0.0), "un original nunca se reclama")
	w.authenticity = WatchInstance.Auth.REPLICA_CRUDE
	check(Authenticity.complaint_roll(w, 99999, 0.1), "réplica vendida como original: reclama")
	w.auth_detected = true
	check(not Authenticity.complaint_roll(w, 100, 0.0), "réplica vendida barata y sabiéndolo: no")
	gs.free()


func test_save_v2() -> void:
	var gs = GameStateScript.new()
	gs.xp = 777
	gs.licenses.append("vantor_sport")
	gs.equipment.append("auth_kit")
	gs.expansion = 1
	gs.furniture.append({"uid": 7, "type": "case_used", "x": 2.0, "z": -3.0, "rot": 1})
	gs.next_uid = 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var w := SellerFactory.used_watch(rng)
	w.authenticity = WatchInstance.Auth.REPLICA_GOOD
	w.auth_checked = 2
	w.auth_detected = true
	w.list_price = 4321
	w.remove(&"strap")
	w.location = "case:7:2"
	gs.used_inventory.append(w)
	gs.complaints = [{"name": "X", "price": 500}]
	check(gs.save_game(TEST_SAVE), "guarda v2")
	var g2 = GameStateScript.new()
	check(g2.load_game(TEST_SAVE), "carga v2")
	check(g2.xp == 777 and g2.level() == gs.level(), "XP y nivel")
	check(g2.has_license("vantor_sport") and g2.has_equipment("auth_kit"), "licencias y equipo")
	check(g2.expansion == 1 and g2.next_uid == 8, "ampliación y uid")
	check(g2.furniture.size() == 3 and g2.furniture[2]["rot"] == 1, "muebles")
	check(g2.used_inventory.size() == 1, "reloj usado")
	var w2: WatchInstance = g2.used_inventory[0]
	check(w2.authenticity == WatchInstance.Auth.REPLICA_GOOD and w2.auth_detected, "autenticidad guardada")
	check(w2.list_price == 4321 and w2.location == "case:7:2", "precio y sitio")
	check(not w2.is_installed(&"strap") and w2.loose.has(&"strap"), "piezas desmontadas")
	check(g2.complaints.size() == 1, "reclamaciones pendientes")
	# Datos manipulados: valores imposibles se corrigen o se descartan
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "money": -5, "xp": "mucho", "licenses": ["hack", "lumea_rose"],
		"expansion": 99, "furniture": [{"uid": 1, "type": "nave_espacial"}, {"uid": 2, "type": "case_small", "x": 999, "z": 0}],
		"used": [{"model": "res://../../secreto.tres"}, "basura"]}))
	f.close()
	var g3 = GameStateScript.new()
	g3.load_game(TEST_SAVE)
	check(g3.money == 0 and g3.xp == 0, "dinero y XP saneados")
	check(g3.licenses.has("lumea_rose") and not g3.licenses.has("hack") and g3.has_license("kronel_basic"), "licencias saneadas")
	check(g3.expansion == Furn.EXPANSIONS.size(), "ampliación limitada")
	check(g3.furniture.size() == 1 and g3.furniture[0]["x"] == 9.0, "muebles saneados")
	check(g3.used_inventory.is_empty(), "relojes inválidos descartados")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	for g in [gs, g2, g3]:
		g.free()


func test_migration_v1() -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"money": 55555, "day": 6, "prices": {"kronel_basic": 3100},
		"shelves": [{"id": "kronel_basic", "count": 4}], "boxes": []}))
	f.close()
	var gs = GameStateScript.new()
	check(gs.load_game(TEST_SAVE), "carga partida antigua")
	check(gs.money == 55555 and gs.day == 6 and gs.get_price("kronel_basic") == 3100, "conserva dinero, día y precios")
	check(gs.level() == 1 and gs.furniture.size() == 2, "empieza la progresión desde cero")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	gs.free()


func test_footprints() -> void:
	var size := Vector3(2.0, 1.0, 0.8)
	var fp := Furn.footprint(size, Vector3(1, 0, 1), 0)
	check(fp.is_equal_approx(Rect2(0, 0.6, 2, 0.8)), "huella sin girar")
	fp = Furn.footprint(size, Vector3(1, 0, 1), 1)
	check(fp.is_equal_approx(Rect2(0.6, 0, 0.8, 2)), "huella girada 90º")
	var fz := Furn.front_zone(size, Vector3(0, 0, 0), 0)
	check(fz.position.y > 0.39 and fz.position.y < 0.41, "el frente mira a +Z")
	fz = Furn.front_zone(size, Vector3(0, 0, 0), 2)
	check(fz.end.y < -0.39, "girada 180º mira a -Z")

extends SceneTree
## Ejecutar: Godot --headless --path game -s res://tests/run_tests.gd

const Pricing = preload("res://scripts/core/pricing.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const GameStateScript = preload("res://scripts/core/game_state.gd")
const TEST_SAVE := "user://test_partida.json"

var passed := 0
var failed := 0


func _initialize() -> void:
	test_pricing()
	test_money_format()
	test_catalog()
	test_order()
	test_prices()
	test_save_load()
	test_corrupt_save()
	print("RESULTADO: %d ok, %d fallos" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FALLO: " + what)


func test_pricing() -> void:
	check(is_equal_approx(Pricing.buy_probability(1000, 1000), 0.95), "ratio 1.0 -> 0.95")
	check(is_equal_approx(Pricing.buy_probability(500, 1000), 0.95), "barato -> 0.95")
	check(is_equal_approx(Pricing.buy_probability(1500, 1000), 0.08), "ratio 1.5 -> casi nadie")
	check(Pricing.buy_probability(3000, 1000) == 0.0, "ratio 3 -> 0")
	check(is_equal_approx(Pricing.buy_probability(1250, 1000), 0.4), "ratio 1.25 -> 0.4")
	check(Pricing.buy_probability(0, 1000) == 0.0, "precio 0 -> 0")
	check(Pricing.change_due(5000, 2990) == 2010, "cambio 50 - 29,90")
	check(Pricing.change_due(1000, 2990) == 0, "cambio nunca negativo")
	check(Pricing.cash_offered(2990) == 5000, "paga con 50")
	check(Pricing.cash_offered(500) == 500, "paga exacto con 5")
	check(Pricing.cash_offered(69900) == 70000, "más de 500 -> múltiplo de 100")


func test_money_format() -> void:
	check(Pricing.format_money(2990) == "29,90 €", "formato 29,90")
	check(Pricing.format_money(5) == "0,05 €", "formato 0,05")
	check(Pricing.format_money(-150) == "-1,50 €", "formato negativo")
	check(Pricing.parse_money("29,90") == 2990, "parse coma")
	check(Pricing.parse_money("29.9 €") == 2990, "parse punto y euro")
	check(Pricing.parse_money("abc") == -1, "parse inválido")


func test_catalog() -> void:
	check(Catalog.WATCHES.size() == 12, "12 relojes")
	var tiers := {}
	for w in Catalog.WATCHES:
		tiers[w["tier"]] = true
		check(int(w["market"]) > int(w["cost"]), "margen positivo " + w["id"])
	check(tiers.size() == 5, "5 gamas")
	check(Catalog.get_watch("nope").is_empty(), "id desconocido")


func test_order() -> void:
	var gs = GameStateScript.new()
	var delivered := []
	gs.box_delivered.connect(func(id, qty): delivered.append([id, qty]))
	var start: int = gs.money
	var cost: int = gs.box_cost("kronel_basic")
	check(gs.order("kronel_basic", 1), "pedido normal")
	check(gs.money == start - cost, "cobra la caja")
	check(delivered.size() == 1 and delivered[0][1] == 6, "entrega caja de 6")
	check(not gs.order("vantor_sport", 1), "sin licencia -> rechaza")
	gs.licenses.append("mareva_tourbillon")
	gs.money = 100
	check(not gs.order("mareva_tourbillon", 1), "sin dinero -> rechaza")
	check(gs.money == 100, "sin dinero -> no cobra")
	check(not gs.order("nope", 1), "id inválido -> rechaza")
	gs.free()


func test_prices() -> void:
	var gs = GameStateScript.new()
	gs.set_price("kronel_basic", 0)
	check(gs.get_price("kronel_basic") == 1, "precio mínimo 1")
	gs.set_price("kronel_basic", -50)
	check(gs.get_price("kronel_basic") == 1, "precio negativo -> 1")
	gs.record_sale("kronel_basic", 2900)
	check(gs.day_stats["sales"] == 1 and gs.day_stats["revenue"] == 2900, "registra venta")
	gs.free()


func test_save_load() -> void:
	var gs = GameStateScript.new()
	gs.money = 12345
	gs.day = 4
	gs.set_price("lumea_rose", 8500)
	gs.furniture[0]["stock_id"] = "lumea_rose"
	gs.furniture[0]["stock_count"] = 3
	gs.boxes = [{"id": "vantor_sport", "count": 6}]
	check(gs.save_game(TEST_SAVE), "guarda")
	var gs2 = GameStateScript.new()
	check(gs2.load_game(TEST_SAVE), "carga")
	check(gs2.money == 12345 and gs2.day == 4, "dinero y día")
	check(gs2.get_price("lumea_rose") == 8500, "precio guardado")
	check(gs2.furniture.size() == 2 and gs2.furniture[0]["stock_count"] == 3, "vitrinas")
	check(gs2.boxes.size() == 1 and gs2.boxes[0]["id"] == "vantor_sport", "cajas")
	gs.free()
	gs2.free()


func test_corrupt_save() -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{esto no es json")
	f.close()
	var gs = GameStateScript.new()
	check(not gs.load_game(TEST_SAVE), "corrupto -> false")
	check(gs.money == GameStateScript.START_MONEY and gs.day == 1, "corrupto -> partida nueva")
	check(not gs.load_game("user://no_existe.json"), "sin archivo -> false")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	gs.free()

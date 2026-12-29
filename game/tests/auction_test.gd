extends SceneTree
## Subastas: reglas, equilibrio, guardado y pantalla en vivo.
## Godot --headless --path game -s res://tests/auction_test.gd
const GS = preload("res://scripts/core/game_state.gd")
const Auction = preload("res://scripts/core/auction.gd")
const SAVE := "user://test_subasta.json"
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("FALLO: " + what)


func _initialize() -> void:
	_rules()
	_balance()
	_state()
	_screen.call_deferred()


func _lot(seed_value: int, level: int, i := 0) -> WatchInstance:
	return Auction.make_lots(seed_value, level)[i]


func _rules() -> void:
	check(Auction.is_day(1) and not Auction.is_day(2) and Auction.is_day(3), "día por medio")
	for lv in [20, 45, 70]:
		var a := Auction.make_lots(5, lv)
		var b := Auction.make_lots(5, lv)
		check(a.size() == Auction.lot_count(lv) and a[-1].edition > 0, "lotes nivel %d, el último es especial" % lv)
		for i in a.size():
			check(JSON.stringify(WatchSerializer.to_dict(a[i])) == JSON.stringify(WatchSerializer.to_dict(b[i])), "misma semilla, mismos lotes")
	var g := Auction.new()
	for s in 150:
		var lv: int = GS.GATES[6 + s % 14]
		g.start(_lot(s, lv, s % 3), lv, s)
		var last := 0
		var t := 0.0
		while not g.over and t < 400.0:
			g.advance(0.1)
			t += 0.1
			check(g.price >= last, "el precio no baja")
			last = g.price
			if g.leader >= 0:
				check(g.price <= int(g.rivals[g.leader]["limit"]), "nadie pasa su límite")
		check(g.over and t < 200.0, "termina sola (%.0f s)" % t)
	g.start(_lot(1, 7), 7, 1)
	var first := g.next_price()
	check(not g.can_bid(first - 1) and g.bid(first) and g.price == first, "sin dinero no se puja; la primera es la salida")
	check(not g.bid(99999999), "no pujas contra ti mismo")
	g.leader = 0
	check(g.next_price(true) == g.price + g.step * Auction.HARD_STEPS, "puja fuerte")
	for r in g.rivals:
		r["out"] = true
	g.bid(99999999)
	for i in 70:
		g.advance(0.1)
	check(g.over and g.leader == Auction.PLAYER and not g.bid(99999999), "adjudicado")


## Lo que valdría arreglado (las piezas rotas se cambian: cuestan y dejan de ser originales).
func _restored(w: WatchInstance) -> int:
	var cost := 0
	for p in w.parts.values():
		p.condition.dirt = 0.0
		p.condition.polish = 100.0
		p.condition.lubrication = 100.0
		if p.condition.is_broken():
			cost += p.def.base_value
			p.condition.integrity = 100.0
			p.condition.hidden_defect = false
			p.condition.is_original = false
	return Valuation.estimate(w, 50.0, false) - cost


## Alguien que puja hasta `top` veces lo que parece valer: gana algunas y le sale rentable, sin ser regalado.
func _play(level: int, top: float) -> Array:
	var won := 0
	var paid := 0
	var worth := 0
	var secs := 0.0
	var n := 0
	for s in 120:
		for w in Auction.make_lots(s * 31 + level, level):
			n += 1
			var g := Auction.new()
			g.start(w, level, s + n)
			var limit := int(Valuation.estimate(w) * top)
			while not g.over:
				g.advance(0.2)
				secs += 0.2
				if g.leader != Auction.PLAYER and g.next_price() <= limit:
					g.bid(100000000)
			if g.leader == Auction.PLAYER:
				won += 1
				paid += g.price
				worth += _restored(w)
	return [float(won) / n, float(worth) / maxf(paid, 1), paid / 100 / maxi(won, 1), secs / n]


func _balance() -> void:
	for lv in [20, 45, 75]:
		var low := _play(lv, 0.7)
		var mid := _play(lv, 0.95)
		var all := _play(lv, 9.0)
		print("EQUILIBRIO nivel %d (gana, rinde x, paga €, segundos): 70%% %s | 95%% %s | siempre %s" % [lv, low, mid, all])
		check(low[0] > 0.03 and low[0] < 0.5 and mid[0] > low[0] and mid[0] < 0.9, "ganar cuesta, nivel %d" % lv)
		check(low[1] > all[1], "pagar de más rinde menos, nivel %d" % lv)
		check(mid[3] < 60.0, "un lote no se hace eterno")


func _state() -> void:
	var gs = GS.new()
	check(gs.auction_error() != "" and gs.today_auction().is_empty(), "nivel 1: no hay")
	gs.xp = GS.LEVEL_XP[GS.GATES[6] - 1]
	check(gs.auction_error() == "", "nivel 20: sí")
	gs.day = 2
	check(gs.auction_error() != "", "día 2: no toca")
	gs.day = 3
	var a: Dictionary = gs.today_auction()
	check(a["lots"].size() == 3 and gs.auction_looks_left() == 1, "3 lotes y 1 revisión con la lupa")
	check(gs.inspect_lot(1) and not gs.inspect_lot(0) and not gs.inspect_lot(1), "no revisas de más")
	a["next"] = 1
	gs.save_game(SAVE)
	var g2 = GS.new()
	g2.load_game(SAVE)
	var b: Dictionary = g2.today_auction()
	check(b["next"] == 1 and b["seen"] == [1] and g2.auction_looks_left() == 0, "guarda por dónde iba")
	check(b["lots"][2].display_name() == a["lots"][2].display_name() and b["lots"][1].auth_checked == 1, "mismos lotes al cargar")
	var w: WatchInstance = a["lots"][2]
	var m: int = gs.money
	check(gs.win_lot(w, m + 1) == 0 and gs.used_inventory.is_empty(), "sin dinero no te lo llevas")
	check(gs.win_lot(w, 5000) > 0 and gs.money == m - 5000 and gs.used_inventory == [w], "pagas y es tuyo")
	gs.save_game(SAVE)
	g2.load_game(SAVE)
	check(g2.used_inventory[0].edition == w.edition and g2.used_inventory[0].display_name().contains(WatchInstance.EDITIONS[w.edition]), "guarda la edición")
	a["next"] = 3
	check(gs.auction_error() != "", "terminada")
	gs.day = 5
	check(gs.auction_error() == "" and int(gs.today_auction()["next"]) == 0, "a los dos días hay otra")
	for raw in ["basura", {}, {"day": 3, "seen": "x"}, {"day": 3, "seen": [9, -1, "a", 0, 0], "next": 99, "level": 900}]:
		var c: Dictionary = GS._clean_auction(raw, 3)
		check(c.is_empty() or (c["seen"] == [0] and c["next"] <= 5 and c["level"] == 85), "guardado dañado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	gs.free()
	g2.free()


func _screen() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	gs.reset()
	gs.xp = GS.LEVEL_XP[GS.GATES[6] - 1]
	gs.money = 100000000
	main._open_computer()
	var tab = main.computer_ui.auction
	main.computer_ui.tabs.current_tab = 2
	await process_frame
	check(tab.is_visible_in_tree() and tab._root.get_child_count() == 6, "se ven los 3 lotes y el botón")
	tab.start_lot()
	tab.set_process(false)
	check(tab.live and not tab._next.visible, "empieza el primer lote")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	check(tab.game.leader == Auction.PLAYER, "Espacio puja")
	gs.add_xp(1)
	check(tab.live, "ganar XP no corta la subasta")
	while tab.live:
		tab.step_live(0.2)
		tab.bid(false)
	check(gs.used_inventory.size() == 1 and tab._next.visible, "me lo llevo")
	tab.start_lot()
	tab.pass_lot()
	while tab.live:
		tab.step_live(0.2)
	check(gs.used_inventory.size() == 1, "lo dejé pasar")
	tab.start_lot()
	tab.pass_lot()
	while tab.live:
		tab.step_live(0.2)
	tab.start_lot()
	check(gs.auction_error() != "" and not tab.live, "termina la subasta del día")
	main.computer_ui.close_panel()
	# Esc también cierra la ventana de encargos.
	gs.furniture.append({"uid": 90, "type": "workbench", "x": 0, "z": 0, "rot": 0})
	main._open_checkout(main.spawn_customer("job"))
	check(main.job_ui.visible and main._any_panel_open(), "ventana de encargo abierta")
	key.keycode = KEY_ESCAPE
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	check(not main.job_ui.visible and not main.player.frozen, "Esc la cierra")
	print("RESULTADO: %d fallos" % bad)
	quit(1 if bad else 0)

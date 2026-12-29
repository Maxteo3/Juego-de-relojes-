extends SceneTree
## Modos del banco, y agarrar piezas con la mano. Godot --headless --path game -s res://tests/modes_test.gd

var bench
var M  ## se carga cuando ya existe GameState
var TABS: Array
var gs
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	if cond:
		print("OK   " + what)
	else:
		failed += 1
		printerr("FALLO " + what)


## Pasa el tiempo del modo sin esperar de verdad.
func tick(t := 0.1) -> Array:
	return bench.modes.update(t)


## Lo que haría un jugador: sacar todo lo que se pueda con la herramienta que pide cada pieza.
func strip() -> void:
	var moved := true
	while moved:
		moved = false
		for s in bench.watch.model.slots:
			if bench.watch.is_installed(s.slot) and s.removable and bench.watch.removal_blockers(s.slot).is_empty():
				bench.select_tool(tool_for(s.slot))
				moved = bench.try_remove(s.slot) or moved


func tool_for(slot: StringName) -> String:
	var t := String(bench.watch.part(slot).def.tool_required)
	return t if t != "" else "hand"


func mount() -> void:
	var moved := true
	while moved:
		moved = false
		for s in bench.watch.model.slots:
			if bench.watch.loose.has(s.slot) and bench.watch.missing_supports(s.slot).is_empty() and bench.watch.removal_blockers(s.slot).is_empty():
				bench.select_tool(tool_for(s.slot))
				moved = bench.try_install(s.slot) or moved


func fix() -> void:
	for slot: StringName in bench.watch.loose.keys():
		if bench.watch.part(slot).condition.is_broken():
			bench.buy_replacement(slot, true)
	if bench.watch.part(&"movement").condition.lubrication < 10.0:
		bench.restore(&"movement", "lubricate")


func _run() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.reset()
	M = load("res://workshop/modes.gd")
	TABS = load("res://ui/modes_panel.gd").TABS
	bench = load("res://workshop/workbench.tscn").instantiate()
	root.add_child(bench)
	await process_frame
	var money: int = gs.money
	_grab()
	_build()
	_repair()
	_strip()
	_challenge()
	_collection()
	check(gs.money == money + 3000, "practicar no cuesta nada y solo paga el desafío (%d)" % (gs.money - money))
	_save()
	await _panel()
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)


func _grab() -> void:
	bench.set_watch(M.sample("kronel_basic"))
	bench.select_tool("hand")
	check(not bench.grab(&"caseback"), "no se agarra una pieza tapada por la correa")
	check(bench.grab(&"strap"), "agarra la correa y la saca")
	check(bench.watch.loose.has(&"strap") and bench.loose.held == bench.nodes[&"strap"], "la correa queda en la mano")
	bench.nodes[&"strap"].position = Vector3(-0.05, 0.05, 0.12)
	bench.let_go()
	check(bench.loose.held == null and bench.watch.loose.has(&"strap"), "lejos del reloj se suelta y no se monta")
	for i in 200:
		bench.loose.update(0.016, bench.nodes.values().filter(func(n): return n.get_parent() == bench.tray), bench.TRAY_POS)
	check(not bench.loose.busy(), "la pieza cae y se queda quieta")
	check(absf(bench.nodes[&"strap"].position.y - bench._rest_height(&"strap")) < 0.004, "queda apoyada en la mesa")
	bench.grab(&"strap")
	bench.nodes[&"strap"].global_position = bench.rig.to_global(bench._home_pos(&"strap")) + Vector3(0.004, 0.02, 0)
	bench.let_go()
	check(bench.watch.is_installed(&"strap"), "encima de su sitio se monta sola")
	# Dos piezas en el mismo lugar se empujan.
	bench.try_remove(&"strap")
	bench.select_tool("caseback_wrench")
	bench.try_remove(&"caseback")
	bench.select_tool("bezel_knife")
	bench.try_remove(&"bezel")
	bench.select_tool("hand")
	var a: PartNode = bench.nodes[&"bezel"]
	var b: PartNode = bench.nodes[&"caseback"]
	a.stop()
	b.stop()
	b.position = Vector3(0, bench._rest_height(&"caseback"), 0)
	bench.grab(&"bezel")
	a.position = b.position + Vector3(0.006, 0.03, 0)
	bench.let_go()
	for i in 300:
		bench.loose.update(0.016, [a, b], bench.TRAY_POS)
	check(Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length() > 0.02, "dos piezas no quedan una dentro de otra")


func _build() -> void:
	gs.licenses.append_array(["telmaro_reserva", "solenne_classic"])
	var m = bench.modes
	check(m.start_build("astrelle_noir") == null, "no se construye con un reloj bloqueado")
	bench.start_mode(m.start_build("telmaro_reserva"))
	check(m.kind == M.BUILD and bench.watch.parts.size() == 1, "la creación empieza con la caja sola")
	var was: PartDef = bench.watch.part(&"dial").def
	bench.swap_parts("Esfera", "solenne_classic")
	check(bench.watch.part(&"dial").def != was and m.current("Esfera") == "solenne_classic", "cambia la esfera por la de otra marca")
	check(m.swap("Esfera", "astrelle_noir").is_empty(), "no deja usar piezas de un reloj bloqueado")
	bench.swap_parts("Caja", "solenne_classic")
	check(bench.watch.part(&"bezel").def.resource_path.contains("solenne"), "la caja cambia con su bisel")
	mount()
	check(bench.watch.is_complete(), "se arma entera")
	check(tick().is_empty() and m.left().contains("cuerda"), "sin cuerda todavía no anda")
	for i in 60:
		bench.train.wind(0.1)
	check(not tick().is_empty() and m.over, "con cuerda queda terminada")
	bench.train.update(1.0)
	check(bench.train.is_going(), "el mecanismo de la creación anda")


func _repair() -> void:
	var m = bench.modes
	check(m.start_repair(5) == null, "no hay reparación de una rareza que aún no apareció")
	for t in 1:
		bench.start_mode(m.start_repair(t))
		check(not m.finished() and not bench.train.is_going(), "el reloj a reparar está parado")
		strip()
		fix()
		mount()
		bench.watch.wound = 0.5
		check(not tick().is_empty() and m.over, "reparado: " + m.line())
	# Todas las rarezas se pueden arreglar.
	var rng := RandomNumberGenerator.new()
	for t in Rarity.TIERS.size():
		var c: Dictionary = M.CHALLENGES[t]
		for id: String in M.all_of(t):
			rng.seed = hash(id)
			var w: WatchInstance = M.faulty(id, c["broken"], c["loose"], c["dry"], rng)
			var broken: int = (w.parts.values() + w.loose.values()).filter(func(p): return p.condition.is_broken()).size()
			if w.is_running() or broken != c["broken"] or w.loose.size() != mini(c["loose"], w.loose.size()) or w.loose.size() < mini(c["loose"], 3):
				check(false, "%s: rotas %d, sueltas %d" % [id, broken, w.loose.size()])
	# La falla para el mecanismo aunque tenga cuerda, aceite y todo puesto.
	var walking := {}
	for id: String in M.all_of(0) + M.all_of(1) + M.all_of(4) + M.all_of(7):
		for i in 25:
			rng.seed = i
			var w: WatchInstance = M.faulty(id, 1, 0, false, rng)
			w.wound = 0.5
			if GearTrain.new(w).is_going():
				walking[id] = walking.get(id, 0) + 1
	check(walking.is_empty(), "ninguno anda con su pieza rota %s" % walking)


func _strip() -> void:
	var m = bench.modes
	bench.start_mode(m.start_strip("kronel_basic"))
	tick(5.0)
	strip()
	check(tick().size() == 2 and m.rebuilding, "desarmado entero: ahora toca armarlo")
	check(gs.records.has("desmontar:kronel_basic"), "guarda el tiempo del desmontaje")
	mount()
	tick(8.0)
	check(m.over and is_equal_approx(gs.records["armar:kronel_basic"], 8.0), "guarda el tiempo de armado")


func _challenge() -> void:
	var m = bench.modes
	bench.start_mode(m.start_challenge(0))
	var news := tick(181.0)
	check(m.over and news.size() == 2 and news[1], "se acaba el tiempo y se pierde")
	check(not gs.rewards.has("desafio:0"), "perder no da premio")
	var xp: int = gs.xp
	for round in 2:
		bench.start_mode(m.start_challenge(0))
		strip()
		fix()
		mount()
		bench.watch.wound = 0.5
		tick(60.0 - round * 10.0)
		check(m.over and gs.rewards.count("desafio:0") == 1, "desafío superado %d" % (round + 1))
	check(gs.xp - xp == 40, "el premio se cobra una sola vez")
	check(is_equal_approx(gs.records["desafio:0"], 50.0), "queda el mejor tiempo")
	bench.set_watch(null)
	check(m.kind == M.NONE, "al sacar el reloj termina el modo")


func _collection() -> void:
	check(not gs.in_collection("dress_1975"), "el antiguo empieza bloqueado")
	gs.add_used_watch(WatchFactory.create(M.model_of("dress_1975"), 3))
	check(gs.in_collection("dress_1975"), "un usado que pasa por tus manos entra en la colección")
	var n := 0
	for t in Rarity.TIERS.size():
		n += M.all_of(t).size()
		check(M.all_of(t).size() >= 2 and M.tier_level(t) == [1, 6, 20, 50, 75, 77, 81, 85][t], "%s: %d relojes desde el nivel %d" % [Rarity.TIERS[t]["name"], M.all_of(t).size(), M.tier_level(t)])
	check(n == 49, "49 relojes en la colección")


func _save() -> void:
	var path := "user://prueba_modos.json"
	gs.save_game(path)
	var was := [gs.collection.duplicate(), gs.records.duplicate(), gs.rewards.duplicate(), gs.creations[0]["watch"].part(&"dial").def]
	check(gs.load_game(path), "carga la partida")
	check(gs.collection == was[0] and gs.records.size() == was[1].size() and gs.records.keys().all(func(k): return is_equal_approx(gs.records[k], was[1][k])) and gs.rewards == was[2], "colección, tiempos y premios se guardan")
	check(gs.creations.size() == 1 and gs.creations[0]["watch"].part(&"dial").def == was[3], "la creación conserva sus piezas combinadas")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version":4,"creations":[5,{"name":3,"watch":{}}],"records":{"a":"x"},"rewards":7,"collection":["nada","kronel_basic"]}')
	f.close()
	check(gs.load_game(path) and gs.creations.is_empty() and gs.records.is_empty() and gs.collection == ["kronel_basic"], "datos rotos no rompen nada")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _panel() -> void:
	bench.modes.start_build("kronel_basic")
	bench.set_watch(bench.modes.watch)
	bench.open_modes()
	for i in TABS.size():
		bench.modes_panel.show_tab(i)
		await process_frame
		check(bench.modes_panel._list.get_child_count() > 0, "pestaña " + TABS[i])
	var before: float = bench.modes.elapsed
	await create_timer(0.3).timeout
	check(bench.modes.elapsed == before, "con la ventana abierta el tiempo no corre")
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	bench._unhandled_input(key)
	check(not bench.modes_panel.visible, "M cierra la ventana")
	bench._unhandled_input(key)
	check(bench.modes_panel.visible, "y la vuelve a abrir")
	bench.modes_panel.close_panel()
	check(bench.cam.enabled, "al cerrar vuelve la cámara")

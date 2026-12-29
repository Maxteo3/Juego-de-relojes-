extends SceneTree
## Curva de niveles, encargos, marcha (cronocomparador), decoración y paso de partidas antiguas.
## Ejecutar: Godot --headless --path game -s res://tests/jobs_test.gd

const GS = preload("res://scripts/core/game_state.gd")
const Jobs = preload("res://scripts/core/jobs.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const SAVE := "user://test_encargos.json"
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("FALLO: " + what)


func _initialize() -> void:
	_curve()
	_jobs()
	_save()
	_run_bench.call_deferred()


func _curve() -> void:
	var last := 0
	for i in range(1, GS.LEVEL_XP.size()):
		var step: int = GS.LEVEL_XP[i] - GS.LEVEL_XP[i - 1]
		check(step > last, "el nivel %d cuesta más que el anterior" % (i + 1))
		last = step
	for n in range(1, GS.LEVEL_XP.size() + 1):
		check(not Unlocks.for_level(n).is_empty(), "el nivel %d trae algo nuevo" % n)
	for w in Catalog.WATCHES:
		check(WatchDisplay.has(w["id"]) and int(w["market"]) > int(w["cost"]), "reloj %s con modelo y margen" % w["id"])
	for i in GS.Levels.XP_V3.size():
		for extra in [0, 40]:
			var gs = GS.new()
			gs.xp = GS.Levels.convert_xp(GS.Levels.XP_V3[i] + extra, GS.Levels.XP_V3)
			check(gs.level() >= GS.GATES[i] and (i == 19 or gs.level() < GS.GATES[i + 1]), "partida de 20 niveles: sigue en su etapa (%d)" % (i + 1))
			if i < GS.Levels.XP_V2.size():
				gs.xp = GS.Levels.convert_xp(GS.Levels.XP_V2[i] + extra, GS.Levels.XP_V2)
				check(gs.level() >= GS.GATES[i] and gs.level() < GS.GATES[i + 1], "partida de 12 niveles: sigue en su etapa (%d)" % (i + 1))
			gs.free()
	var a = GS.new()
	var slow: Vector2 = a.spawn_interval()
	a.xp = GS.LEVEL_XP[-1]
	check(a.level() == 85 and a.spawn_interval().y < slow.x + 1.0 and a.patience() < 70.0, "con el nivel sube la intensidad")
	check(a.comfort() == 0.0, "sin decoración no hay margen")
	a.furniture += [{"type": "plant"}, {"type": "plant"}, {"type": "sofa"}]
	check(is_equal_approx(a.comfort(), 0.02), "cuenta cada tipo de decoración una vez")
	var full: int = a.box_cost("kronel_basic")
	a.equipment.append("wholesale")
	check(a.box_cost("kronel_basic") == int(full * 0.9), "mayorista: 10 % menos")
	a.free()


## Arregla de verdad un reloj con las reglas del banco.
func _fix(w: WatchInstance) -> void:
	var order := _take_apart(w)
	for s in order:
		check(w.remove(s), "se desmonta " + s)
	for d in w.model.slots:
		if d.removable and w.part(d.slot).condition.is_broken():
			Restoration.replace(w, d.slot, true)
		for act in ["clean", "polish", "lubricate"]:
			if Restoration.check_action(w, d.slot, act) == "":
				Restoration.apply(w, d.slot, act)
	order.reverse()
	for s in order:
		check(w.install(s), "se monta " + s)


func _jobs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var gs = GS.new()
	check(not gs.can_take_job(), "sin banco no hay encargos")
	gs.furniture.append({"uid": 9, "type": "workbench", "x": 0, "z": 0, "rot": 0})
	check(not gs.can_take_job(), "nivel 1: todavía no")
	var avg := []
	for lv in [2, 15, 45, 85]:
		gs.xp = GS.LEVEL_XP[lv - 1]
		var pay := 0
		for i in 60:
			var j: Dictionary = gs.new_job(rng)
			var n: int = j["needs"].size()
			check(n >= 1 and n <= Jobs.max_needs(lv) + 1, "cantidad de pedidos nivel %d" % lv)
			check(not j["needs"].has("rate"), "sin cronocomparador no piden marcha")
			check(not Jobs.missing(j).is_empty(), "llega sin arreglar: %s" % [j["needs"]])
			_fix(j["watch"])
			check(Jobs.missing(j).is_empty(), "se puede terminar: %s falta %s" % [j["needs"], Jobs.missing(j)])
			pay += j["pay"]
		avg.append(pay / 60)
	check(avg[0] < avg[1] and avg[1] < avg[2] and avg[2] < avg[3], "pagan mejor con el nivel %s" % [avg])
	gs.xp = 100
	var a: Dictionary = gs.new_job(rng)
	var b: Dictionary = gs.new_job(rng)
	check(gs.accept_job(a) and gs.accept_job(b) and not gs.accept_job(gs.new_job(rng)), "máximo 2 a la vez")
	check(gs.storage_watches().is_empty() and gs.bench_watches().size() == 2, "va al banco, pero no se puede vender")
	check(not gs.deliver_job(a), "sin terminar no se entrega")
	_fix(a["watch"])
	var m: int = gs.money
	var x: int = gs.xp
	check(gs.deliver_job(a) and gs.money == m + a["pay"] and gs.xp == x + a["xp"], "entregar paga y da XP")
	check(not gs.deliver_job(a), "no se cobra dos veces")
	gs.day = b["due"]
	check(gs.process_jobs().size() == 1 and gs.jobs.size() == 1, "avisa el último día")
	gs.day += 1
	check(gs.process_jobs().size() == 1 and gs.jobs.is_empty(), "fuera de plazo se lo lleva")
	gs.free()


func _rate() -> void:
	var w := WatchFactory.create(load("res://data/watches/diver_1968.tres"), 5, 0.0)
	check(absf(w.rate) >= 35.0 and not w.regulated, "llega sin ajustar")
	_fix(w)
	var v0 := Valuation.estimate(w)
	var t := Timegrapher.new()
	root.add_child(t)
	var got := []
	t.finished.connect(func(p, first): got.append([p, first]))
	t.open(w, 10)
	t.fix()
	check(got.is_empty() and t.visible and not w.regulated, "torcido no se acepta")
	t.lever = -t._rate0 / Timegrapher.RATE_RANGE
	t.beat_lever = -t._beat0 / Timegrapher.BEAT_RANGE
	t.advance(1.0)
	t.fix()
	check(got.size() == 1 and got[0][0] > 0.99 and got[0][1] and not t.visible, "recto y junto: precisión máxima")
	check(w.regulated and absf(w.rate) < 0.1 and Valuation.estimate(w) > v0 * 1.12, "ajustado vale más")
	t.open(w, 10)
	t.fix()
	check(got.size() == 2 and not got[1][1], "la segunda vez no da XP")
	var worst := 0.0
	for i in 200:  # la palanca siempre alcanza para corregir
		var r := WatchFactory.create(w.model, i, 0.0)
		worst = maxf(worst, maxf(absf(r.rate) / Timegrapher.RATE_RANGE, absf(r.beat) / Timegrapher.BEAT_RANGE))
	check(worst < 0.95, "siempre se puede ajustar")
	for s in _take_apart(w):
		w.remove(s)
	Restoration.replace(w, &"movement", true)
	check(not w.regulated and w.precision == 0.0, "movimiento nuevo: hay que ajustarlo otra vez")
	t.free()


func _save() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var gs = GS.new()
	gs.xp = GS.LEVEL_XP[GS.GATES[9] - 1]
	gs.furniture.append({"uid": 9, "type": "workbench", "x": 0, "z": 0, "rot": 0})
	var j: Dictionary = gs.new_job(rng)
	gs.accept_job(j)
	j["watch"].regulated = true
	j["watch"].precision = 0.8
	j["watch"].rate = -3.0
	gs.save_game(SAVE)
	var g2 = GS.new()
	check(g2.load_game(SAVE) and g2.jobs.size() == 1 and g2.level() == 35, "guarda y carga el encargo")
	var k: Dictionary = g2.jobs[0]
	check(k["needs"] == j["needs"] and k["pay"] == j["pay"] and k["due"] == j["due"] and k["client"] == j["client"], "mismos datos")
	check(k["watch"].regulated and is_equal_approx(k["watch"].precision, 0.8) and is_equal_approx(k["watch"].rate, -3.0), "marcha guardada")
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "money": 100, "xp": 1638, "jobs": ["basura", {"watch": {}}, {"needs": 3}]}))
	f.close()
	var g3 = GS.new()
	g3.load_game(SAVE)
	check(g3.level() >= 20 and g3.level() < 25 and g3.jobs.is_empty(), "partida antigua: sigue en su nivel y descarta basura")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	for g in [gs, g2, g3]:
		g.free()


## En la tienda: llega el cliente, se acepta, se arregla en el banco y se entrega.
func _run_bench() -> void:
	await process_frame
	_rate()
	var gs = root.get_node("GameState")
	var main = load("res://scenes/main.tscn").instantiate()
	main.robbery_chance = 0.0
	root.add_child(main)
	await process_frame
	gs.reset()
	gs.xp = GS.LEVEL_XP[GS.GATES[4] - 1]
	gs.furniture.append({"uid": 90, "type": "workbench", "x": 0, "z": 0, "rot": 0})
	var c = main.spawn_customer("job")
	check(c.is_job() and c.is_seller() and c._held != null, "llega con el reloj en la mano")
	c.path = []
	c.state = c.State.IN_QUEUE
	main.register.queue.append(c)
	main.register.interact(main.player)
	check(main.job_ui.visible and not main.seller_ui.visible, "se abre la ventana del encargo")
	check(main.job_ui.accept() and gs.jobs.size() == 1 and not main.job_ui.visible, "se acepta")
	main._enter_bench()
	var bench = main.bench
	check(bench.watch == gs.jobs[0]["watch"], "el reloj está en el banco")
	bench.open_timegrapher()
	check(not bench.timegrapher.visible, "sin cronocomparador no se abre")
	gs.equipment.append("timegrapher")
	_fix(bench.watch)
	bench.set_watch(bench.watch)
	bench.open_timegrapher()
	check(bench.timegrapher.visible, "con él, sí")
	bench.timegrapher.lever = -bench.timegrapher._rate0 / Timegrapher.RATE_RANGE
	bench.timegrapher.beat_lever = -bench.timegrapher._beat0 / Timegrapher.BEAT_RANGE
	var x: int = gs.xp
	bench.timegrapher.fix()
	check(gs.xp > x and bench.cam.enabled, "da XP y vuelve al banco")
	check(bench.hud.deliver_button.visible, "aparece el botón de entregar")
	bench.deliver_job()
	check(gs.jobs.is_empty() and bench.watch == null, "entregado desde el banco")
	main._exit_bench()
	gs.day = 3
	main._show_summary()
	check(main.summary_ui._text.text.contains("Encargos entregados: 1"), "sale en el resumen")
	print("RESULTADO: %d fallos" % bad)
	quit(1 if bad else 0)


## En qué orden se puede desmontar este reloj (unos tienen 9 piezas y otros 16).
func _take_apart(w: WatchInstance) -> Array[StringName]:
	var order: Array[StringName] = []
	var left := w.model.slots.filter(func(d): return d.removable)
	while not left.is_empty():
		var next = left.filter(func(d): return d.blocked_by.all(func(b): return order.has(b)))
		if next.is_empty():
			return order
		order.append(next[0].slot)
		left.erase(next[0])
	return order

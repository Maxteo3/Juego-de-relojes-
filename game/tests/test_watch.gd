extends SceneTree
## Ejecutar: Godot --headless --path game -s res://tests/test_watch.gd

const MODEL_PATH := "res://data/watches/diver_1968.tres"
const ORDER := [
	["strap", "hand"], ["caseback", "caseback_wrench"], ["crown", "hand"],
	["bezel", "bezel_knife"], ["crystal", "crystal_press"], ["hands", "hand_levers"],
	["dial", "hand"], ["movement", "hand"],
]

var passed := 0
var failed := 0
var model: WatchModel


func _initialize() -> void:
	model = load(MODEL_PATH)
	test_model()
	test_factory()
	test_blockers_and_tools()
	test_full_cycle()
	test_running_and_value()
	test_hidden_defect()
	print("RESULTADO: %d ok, %d fallos" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FALLO: " + what)


func fresh(defects: float = 0.0) -> WatchInstance:
	return WatchFactory.create(model, 42, defects)


func test_model() -> void:
	check(model != null, "carga el modelo")
	check(model.slots.size() == 9, "9 huecos")
	check(model.full_name() == "Nautel Abyss 300 (1968)", "nombre completo")
	var mv: SlotDef = null
	for s in model.slots:
		if s.slot == &"movement":
			mv = s
	check(mv != null and mv.blocked_by.size() == 3 and mv.required_to_run, "movimiento con 3 bloqueos")
	check(mv.default_part.category == PartDef.Category.MOVEMENT, "categoría movimiento")


func test_factory() -> void:
	var a := WatchFactory.create(model, 7)
	var b := WatchFactory.create(model, 7)
	check(a.parts.size() == 9 and a.is_complete(), "reloj completo")
	check(is_equal_approx(a.part(&"dial").condition.dirt, b.part(&"dial").condition.dirt), "misma semilla, mismo reloj")


func test_blockers_and_tools() -> void:
	var w := fresh()
	check(Disassembly.check_remove(w, &"case", "hand").begins_with("Es la base"), "la caja no se desmonta")
	check(Disassembly.check_remove(w, &"movement", "hand").begins_with("Primero retira"), "movimiento bloqueado")
	check(Disassembly.check_remove(w, &"caseback", "caseback_wrench") == "Primero retira: Correa de caucho", "fondo bloqueado por correa")
	check(Disassembly.check_remove(w, &"strap", "hand") == "", "correa sale a mano")
	check(w.remove(&"strap"), "quita correa")
	check(Disassembly.check_remove(w, &"caseback", "hand") == "Necesitas: Llave de fondo", "fondo pide llave")
	check(Disassembly.check_remove(w, &"caseback", "caseback_wrench") == "", "fondo con llave")
	check(not w.remove(&"movement"), "remove() también respeta el orden")
	check(Disassembly.check_install(w, &"dial", "hand") == "Esa pieza no está en la bandeja", "no monta lo ya montado")


func test_full_cycle() -> void:
	var w := fresh()
	for step in ORDER:
		var err := Disassembly.check_remove(w, StringName(step[0]), step[1])
		check(err == "", "desmontar %s: %s" % [step[0], err])
		check(w.remove(StringName(step[0])), "remove " + step[0])
	check(w.parts.size() == 1 and w.is_installed(&"case"), "solo queda la caja")
	check(w.loose.size() == 8, "8 piezas en la bandeja")
	check(Disassembly.check_install(w, &"dial", "hand") == "Primero monta: Calibre automático A-28", "esfera necesita movimiento")
	check(Disassembly.check_install(w, &"caseback", "caseback_wrench").begins_with("Primero monta"), "fondo necesita movimiento y corona")
	var rev := ORDER.duplicate()
	rev.reverse()
	for step in rev:
		var err := Disassembly.check_install(w, StringName(step[0]), step[1])
		check(err == "", "montar %s: %s" % [step[0], err])
		check(w.install(StringName(step[0])), "install " + step[0])
	check(w.is_complete() and w.loose.is_empty(), "reloj montado de nuevo")


func test_running_and_value() -> void:
	var w := fresh()
	check(w.is_running(), "sin defectos funciona")
	check(is_equal_approx(w.originality(), 1.0), "100 % original")
	var full := Valuation.estimate(w)
	check(full > 0 and full <= int(model.mint_value * 1.1), "valor razonable")
	for step in ORDER:
		w.remove(StringName(step[0]))
	check(not w.is_running(), "sin movimiento no funciona")
	check(Valuation.estimate(w) < full, "desmontado vale menos")
	w.part(&"dial").condition.is_original = false
	check(w.originality() < 1.0, "pieza no original baja originalidad")


func test_hidden_defect() -> void:
	var w := fresh(1.0)
	var defective: PartInstance = null
	for p in w.parts.values():
		if p.condition.hidden_defect:
			defective = p
	check(defective != null, "hay un defecto oculto")
	check(defective.condition.defect_note != "", "el defecto tiene descripción")
	check(defective.condition.is_broken(), "la pieza está rota de verdad")
	check(defective.condition.quality(true) > defective.condition.quality(false), "aparenta estar mejor")
	check(Valuation.estimate(w, 50, true) > Valuation.estimate(w, 50, false), "el valor aparente engaña")
	defective.condition.revealed = true
	check(is_equal_approx(defective.condition.quality(true), defective.condition.quality(false)), "al inspeccionar se ve la verdad")

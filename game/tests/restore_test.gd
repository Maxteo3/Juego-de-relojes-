extends SceneTree
## Restaurar piezas: limpiar, pulir, lubricar, recambios y su efecto en el valor.
## Ejecutar: Godot --headless --path game -s res://tests/restore_test.gd

const DIVER := "res://data/watches/diver_1968.tres"
const ORDER := [["strap", "hand"], ["caseback", "caseback_wrench"], ["crown", "hand"],
	["bezel", "bezel_knife"], ["crystal", "crystal_press"], ["hands", "hand_levers"],
	["dial", "hand"], ["movement", "hand"]]

var passed := 0
var failed := 0


func _initialize() -> void:
	test_rules()
	test_value_and_running()
	test_replacement()
	test_full_restoration()
	print("RESULTADO: %d ok, %d fallos" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FALLO: " + what)


func dirty_watch(seed_value := 11, defects := 0.0) -> WatchInstance:
	var w := WatchFactory.create(load(DIVER), seed_value, defects)
	for p in w.parts.values():
		p.condition.dirt = 70.0
		p.condition.polish = 40.0
		p.condition.lubrication = 30.0
	return w


func strip(w: WatchInstance) -> void:
	for s in ORDER:
		w.remove(StringName(s[0]))


func test_rules() -> void:
	var w := dirty_watch()
	check(Restoration.check_action(w, &"movement", "clean") == "Desmóntala primero para trabajarla", "montada no se trabaja")
	check(Restoration.check_action(w, &"case", "clean") == "", "la caja se limpia montada")
	strip(w)
	check(Restoration.check_action(w, &"movement", "lubricate").begins_with("Límpiala antes"), "no se lubrica sucia")
	check(Restoration.check_action(w, &"dial", "polish") == "Esta pieza no se puede pulir", "la esfera no se pule")
	check(Restoration.check_action(w, &"strap", "lubricate") == "Esta pieza no se puede lubricar", "la correa no se lubrica")
	check(Restoration.check_action(w, &"movement", "clean") == "", "el movimiento suelto se limpia")
	Restoration.apply(w, &"movement", "clean")
	check(w.part(&"movement").condition.dirt == 0.0, "limpio")
	check(Restoration.check_action(w, &"movement", "clean") == "Ya está limpia", "no se limpia dos veces")
	check(Restoration.check_action(w, &"movement", "lubricate") == "", "limpio se puede lubricar")
	Restoration.apply(w, &"movement", "lubricate")
	check(w.part(&"movement").condition.lubrication == 100.0, "lubricado")
	Restoration.apply(w, &"case", "clean")
	Restoration.apply(w, &"case", "polish")
	check(w.part(&"case").condition.polish == 100.0, "caja pulida")
	check(Restoration.action_for_machine("polisher") == "polish", "la pulidora pule")
	check(WorkTools.is_machine("cleaner") and not WorkTools.is_machine("loupe"), "máquinas vs herramientas")


func test_value_and_running() -> void:
	var w := dirty_watch()
	check(w.is_running(), "con aceite anda")
	w.part(&"movement").condition.lubrication = 5.0
	check(not w.is_running(), "un movimiento seco no anda")
	var dry := Valuation.estimate(w, 50.0, false)
	w.part(&"movement").condition.lubrication = 100.0
	check(w.is_running() and Valuation.estimate(w, 50.0, false) > dry, "lubricarlo lo hace andar y valer más")


func test_replacement() -> void:
	var w := dirty_watch(12, 1.0)
	var bad: StringName = &""
	for s in w.parts:
		if w.parts[s].condition.hidden_defect:
			bad = s
	check(bad != &"", "hay una pieza rota")
	check(Restoration.check_replace(w, &"case") != "", "la caja no tiene recambio")
	check(Restoration.check_replace(w, bad) == "Desmóntala primero para cambiarla", "hay que desmontarla")
	strip(w)
	var old := w.part(bad)
	check(Restoration.replacement_cost(old, false) < Restoration.replacement_cost(old, true), "el genérico es más barato")
	var p := Restoration.replace(w, bad, false)
	check(w.part(bad) == p and p.def == old.def, "la pieza nueva ocupa su sitio")
	check(not p.condition.is_broken() and p.condition.dirt == 0.0 and p.condition.revealed, "está nueva")
	check(not p.condition.is_original and w.originality() < 1.0, "el genérico baja la originalidad")
	Restoration.replace(w, bad, true)
	check(is_equal_approx(w.originality(), 1.0), "el original la recupera")
	var d := WatchSerializer.to_dict(w)
	var w2 := WatchSerializer.from_dict(d)
	check(w2 != null and w2.part(bad).condition.integrity == 100.0, "el recambio se guarda")


## Desmontar, restaurar todo, volver a montar: el reloj vale bastante más.
func test_full_restoration() -> void:
	var w := dirty_watch(13)
	var before := Valuation.estimate(w, 50.0, false)
	strip(w)
	for slot in w.model.slots.map(func(s): return s.slot):
		for a in ["clean", "polish", "lubricate"]:
			if Restoration.check_action(w, slot, a) == "":
				Restoration.apply(w, slot, a)
	var rev := ORDER.duplicate()
	rev.reverse()
	for s in rev:
		w.install(StringName(s[0]))
	check(w.is_complete() and w.is_running(), "montado y funcionando")
	var after := Valuation.estimate(w, 50.0, false)
	check(after > before * 1.3, "restaurado vale mucho más (%d -> %d)" % [before, after])

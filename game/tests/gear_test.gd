extends SceneTree
## El mecanismo simulado: relaciones contadas por dientes, sentidos de giro, marcha, y qué pasa al
## sacar cada pieza. También mira en las mallas que los dientes engranen sin atravesarse.
## Ejecutar: Godot --headless --path game -s res://tests/gear_test.gd

const C := preload("res://workshop/calibre_builder.gd")
var failed := 0


func _initialize() -> void:
	_go.call_deferred()


func check(cond: bool, what: String) -> void:
	if cond:
		print("OK   " + what)
	else:
		failed += 1
		printerr("FALLO " + what)


func fresh(id: String) -> WatchInstance:
	var w := WatchFactory.brand_new(id)
	w.rate = 0.0
	w.wound = 0.8
	return w


## Deja pasar `seconds` de tiempo del reloj.
func run(t: GearTrain, seconds: float) -> void:
	t.speed = 60.0
	while seconds > 5.999:
		t.update(0.1)
		seconds -= 6.0
	if seconds > 0.001:
		t.speed = seconds * 10.0
		t.update(0.1)


func take(w: WatchInstance, slot: StringName) -> void:  # sin pasar por el banco
	w.loose[slot] = w.parts[slot]
	w.parts.erase(slot)


func _go() -> void:
	await process_frame
	_ratios()
	_missing()
	_winding()
	_quartz()
	_rate()
	_meshes()
	for id: String in WatchDisplay.all_ids():
		var w := fresh(id)
		var t := GearTrain.new(w)
		var from := t.turned.duplicate()
		run(t, 30.0)
		var still := range(1 if t.quartz else 0, 5).filter(func(i: int) -> bool: return t.turned[i] <= from[i])
		check(t.is_going() and still.is_empty(), "%s anda y giran todas sus ruedas" % id)
	print("RESULTADO: %s" % ("todo bien" if failed == 0 else "%d con error" % failed))
	quit(mini(failed, 1))


func _ratios() -> void:
	var w := fresh("vantor_sport")
	var t := GearTrain.new(w)
	run(t, 60.0)  # que agarre ritmo
	var a := t.turned.duplicate()
	var hands := [t._cannon, t._hour, t._sweep]
	run(t, 600.0)
	var d := range(5).map(func(i: int) -> float: return (t.turned[i] - a[i]) / TAU)
	check(absf(d[4] - 100.0) < 0.2, "escape: 100 vueltas en diez minutos (%.2f)" % d[4])
	check(absf(d[3] - 10.0) < 0.02, "cuarta rueda: una por minuto (%.3f)" % d[3])
	check(absf(d[2] - 10.0 / 7.5) < 0.005, "tercera: una cada siete minutos y medio (%.4f)" % d[2])
	check(absf(d[1] - 1.0 / 6.0) < 0.001, "centro: una por hora (%.4f)" % d[1])
	check(absf(d[0] - 1.0 / 48.0) < 0.0002, "barrilete: una cada ocho horas (%.5f)" % d[0])
	check(absf((t._cannon - hands[0]) / TAU - 1.0 / 6.0) < 0.001, "el minutero avanza diez minutos")
	check(absf((t._cannon - hands[0]) / (t._hour - hands[1]) - 12.0) < 0.001, "la aguja de las horas va doce veces más lenta")
	check(absf((t._sweep - hands[2]) / TAU - 10.0) < 0.02, "el segundero da diez vueltas")
	var s := [WatchHands.DRUM, WatchHands.SLOW, WatchHands.THIRD, WatchHands.FOURTH, WatchHands.ESCAPE].map(func(k: int) -> float: return signf(t.angle(k)))
	check(s == [-1.0, 1.0, -1.0, 1.0, -1.0], "cada rueda gira al revés que su vecina %s" % str(s))
	check(t.amplitude() > 220.0 and t.amplitude() < 330.0, "el volante late con buena amplitud (%d°)" % t.amplitude())


## Al sacar una pieza, lo que viene después se para; lo de antes empuja al aire.
func _missing() -> void:
	for slot: StringName in [&"center_wheel", &"third_wheel", &"fourth_wheel"]:
		var w := fresh("astrelle_noir")
		var t := GearTrain.new(w)
		run(t, 6.0)
		take(w, slot)
		var i := GearTrain.CHAIN.find(slot)
		t.look()
		var a := t.turned.duplicate()
		run(t, 6.0)
		var after := range(i, 5).all(func(k: int) -> bool: return t.turned[k] == a[k])
		var before := range(0, i).all(func(k: int) -> bool: return t.turned[k] > a[k])
		check(not t.is_going() and after and before and t.stopped_by().begins_with("falta"), "sin %s se para lo que sigue y se suelta lo de antes" % slot)
	for slot: StringName in [&"mainspring", &"barrel"]:
		var w := fresh("astrelle_noir")
		var t := GearTrain.new(w)
		run(t, 6.0)
		take(w, slot)
		t.look()
		var a := t.turned.duplicate()
		run(t, 30.0)
		check(t.turned == a and t.amplitude() < 25.0, "sin %s no hay fuerza y el volante se va parando (%d°)" % [slot, t.amplitude()])
	var w := fresh("astrelle_noir")
	var t := GearTrain.new(w)
	run(t, 6.0)
	take(w, &"balance")
	t.look()
	run(t, 0.6)
	var a := t.turned.duplicate()
	run(t, 12.0)
	check(t.turned == a and w.wound > 0.7, "sin volante, el áncora sujeta el tren y no se pierde cuerda")
	take(w, &"fork")
	run(t, 30.0)
	check(t.turned[4] - a[4] > 100.0, "sin áncora el tren se dispara (%d vueltas de escape en medio minuto)" % ((t.turned[4] - a[4]) / TAU))
	w = fresh("astrelle_noir")
	w.parts[&"third_wheel"].condition.integrity = 5.0
	t = GearTrain.new(w)
	check(not t.is_going() and t.stopped_by().begins_with("roto"), "una rueda rota corta la cadena: %s" % t.stopped_by())
	w = fresh("astrelle_noir")
	w.parts[&"movement"].condition.lubrication = 0.0
	t = GearTrain.new(w)
	a = t.turned.duplicate()
	run(t, 6.0)
	check(t.turned == a and t.stopped_by() == "está seco", "seco no anda")
	# Sacar y volver a poner: los dientes entran en los huecos.
	w = fresh("astrelle_noir")
	t = GearTrain.new(w)
	run(t, 7.0)
	take(w, &"third_wheel")
	run(t, 1.3)
	w.parts[&"third_wheel"] = w.part(&"third_wheel")
	w.loose.erase(&"third_wheel")
	t.mesh()
	var fits := range(0, 4).all(func(k: int) -> bool:
		var x: float = (t.turned[k] * GearTrain.TEETH[k] - t.turned[k + 1] * GearTrain.PINION[k + 1]) / TAU
		return absf(x - roundf(x)) < 0.001)
	run(t, 6.0)
	check(fits and t.is_going(), "al volver a montar una rueda, engrana y sigue andando")


func _winding() -> void:
	var w := fresh("casteline_perla")
	w.wound = 0.0
	var t := GearTrain.new(w)
	run(t, 6.0)
	check(not t.is_going() and t.stopped_by() == "sin cuerda", "sin cuerda está parado")
	check(t.wind(1.0) == "" and w.wound > 0.1, "la corona da cuerda")
	run(t, 12.0)
	check(t.is_going() and t.amplitude() > 100.0, "con cuerda arranca solo (%d°)" % t.amplitude())
	var before := w.wound
	run(t, 3600.0)
	check(absf((before - w.wound) * 48.0 - 1.0) < 0.05, "una hora gasta una hora de cuerda (%.2f)" % ((before - w.wound) * 48.0))
	take(w, &"stem")
	check(t.wind(1.0) != "", "sin tija la corona gira en falso")
	w = fresh("vantor_sport")
	w.wound = 0.1
	t = GearTrain.new(w)
	t.wind_by_rotor(TAU * 10.0)
	check(w.wound > 0.1, "el rotor da cuerda")
	var full := GearTrain.new(fresh("vantor_sport"))
	var low := fresh("vantor_sport")
	low.wound = 0.05
	var weak := GearTrain.new(low)
	run(full, 30.0)
	run(weak, 30.0)
	check(weak.amplitude() < full.amplitude() - 30.0, "con poca cuerda el volante late menos (%d° contra %d°)" % [weak.amplitude(), full.amplitude()])


func _quartz() -> void:
	var w := fresh("kronel_basic")
	var t := GearTrain.new(w)
	run(t, 600.0)
	check(absf(t._sweep / TAU - 10.0) < 0.05 and absf(t._cannon / TAU - 1.0 / 6.0) < 0.002, "cuarzo: diez minutos son diez vueltas de segundero")
	check(t.wind(1.0) != "", "cuarzo: no lleva cuerda")
	for slot: StringName in [&"barrel", &"balance", &"escapement"]:
		var v := fresh("kronel_basic")
		var u := GearTrain.new(v)
		run(u, 6.0)
		take(v, slot)
		u.look()
		run(u, 0.6)
		var a := u.turned.duplicate()
		run(u, 6.0)
		check(u.turned == a, "cuarzo: sin %s se para" % v.part(slot).display_name().to_lower())


func _rate() -> void:
	for rate: float in [120.0, -120.0]:
		var w := fresh("vantor_sport")
		w.rate = rate
		var t := GearTrain.new(w)
		run(t, 30.0)
		var a := t.beats
		run(t, 3600.0)
		var got := ((t.beats - a) / 5.0 - 3600.0) * 24.0
		check(absf(got - rate) < 12.0, "marcha de %+d s/día: la cuenta de golpes da %+d" % [rate, got])


## Los dientes dibujados: en varios momentos del giro, los de una rueda caen en los huecos de la otra.
func _meshes() -> void:
	var pairs := [["barrilete y centro", C.BARREL, Vector2.ZERO, C.R_BARREL, 0.0008, 80, 10], ["centro y tercera", Vector2.ZERO, C.THIRD, C.R_CENTER, 0.0007, 80, 10],
		["tercera y cuarta", C.THIRD, C.FOURTH, C.R_THIRD, 0.000741, 75, 10], ["cuarta y escape", C.FOURTH, C.ESCAPE, C.R_FOURTH, 0.000418, 80, 8],
		["tercera y segundero", C.THIRD, Vector2.ZERO, C.R_THIRD, 0.00074, 75, 10],
		["cañón y minutos", Vector2.ZERO, C.MINUTES, 0.0009, 0.0027, 10, 30], ["minutos y horas", C.MINUTES, Vector2.ZERO, 0.00072, 0.00288, 8, 32]]
	for p in pairs:
		var way: float = (p[2] - p[1]).angle()
		var gap: float = p[1].distance_to(p[2])
		check(absf(gap - p[3] - p[4]) < 0.00005, "%s: a la distancia justa (%.3f mm)" % [p[0], gap * 1000.0])
		var phase := C._mesh_phase(0.0, p[5], way, p[6])
		var worst := 0.0
		for i in 12:
			var a: float = TAU / p[5] * i / 12.0
			var area := 0.0
			for q in Geometry2D.intersect_polygons(_outline(p[1], p[3], p[5], a), _outline(p[2], p[4], p[6], phase - a * p[5] / p[6])):
				var s := 0.0
				for k in q.size():
					s += q[k].cross(q[(k + 1) % q.size()])
				area += absf(s) / 2.0
			worst = maxf(worst, area)
		var wrong := Geometry2D.intersect_polygons(_outline(p[1], p[3], p[5], 0.0), _outline(p[2], p[4], p[6], phase + PI / p[6]))
		check(not wrong.is_empty(), "%s: corridos medio diente, chocarían" % p[0])
		var module: float = 2000.0 * p[3] / p[5]
		check(worst < module * module * 0.22, "%s: los dientes no se atraviesan (%.4f mm²)" % [p[0], worst])


## El contorno que dibuja CalibreBuilder._gear, en milímetros.
func _outline(at: Vector2, r: float, teeth: int, phase: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := 2.0 * r / teeth
	var step := TAU / teeth
	for i in teeth:
		var a := phase + i * step
		for k in [[r - 1.25 * m, -0.31], [r, -0.235], [r + 0.95 * m, -0.11], [r + 0.95 * m, 0.11], [r, 0.235], [r - 1.25 * m, 0.31]]:
			out.append((at + Vector2.from_angle(a + step * k[1]) * k[0]) * 1000.0)
	return out

class_name WatchHands
extends Node3D
## Agujas que marcan la hora del ordenador: horas, minutos y un segundero de barrido (8 pasos
## por segundo, como un reloj automático). Cada aguja es un nodo que gira sobre su eje Y;
## `base` es el ángulo al que apunta su malla sin girar (0 = las 12, hacia -Z del reloj).

## Lo demás que se mueve en un reloj, además de horas (0), minutos (1) y segundos (2).
enum { GMT = 3, MOON, DAY_RING, WEEKDAY, MONTH, DATE, RESERVE, BALANCE, ESCAPE, FOURTH, SLOW, CHRONO, ROTOR, THIRD, DRUM, FORK, TICK, TICK_THIRD, TICK_SLOW, MOTOR,
	JUMP, REGATTA, RETRO, MERCURY, VENUS, EARTH, MARS, CAGE, CAGE_BACK, SWEEP, CANNON, MINUTE_WHEEL, HOUR_WHEEL,
	SUNRISE, SUNSET, TIDE, AUTOMATON, CAROUSEL, SKY, EQUATION, ECLIPSE, SECULAR }
## Segundos que tarda en dar una vuelta cada rueda: lo que sale de contar sus dientes (GearTrain). Las
## vecinas giran al revés. Esto es para los relojes expuestos; en el banco manda el mecanismo.
const TURN := {FOURTH: 60.0, THIRD: -450.0, SLOW: 3600.0, DRUM: -28800.0, TICK: 60.0, TICK_THIRD: -450.0, TICK_SLOW: 3600.0,
	SWEEP: 60.0, CANNON: 3600.0, MINUTE_WHEEL: -10800.0, HOUR_WHEEL: 43200.0}
## Órbitas: [vuelta en días, longitud el 1/1/2000 a mediodía, perihelio (grados), excentricidad, vueltas en la prueba].
const PLANETS := {MERCURY: [87.969, 252.25, 77.46, 0.2056, 8], VENUS: [224.701, 181.98, 131.56, 0.0068, 3],
	EARTH: [365.256, 100.46, 102.94, 0.0167, 2], MARS: [686.980, 355.43, 336.06, 0.0934, 1]}
const LUNATION := 2551442.877  ## segundos de luna nueva a luna nueva
const NEW_MOON := 947182440.0  ## una luna nueva conocida (6 de enero de 2000)

var hands: Array = []  # [nodo, qué marca (0 horas, 1 minutos, 2 segundos), ángulo base]
var running := true

static var _frame := -1
static var _now := Vector3.ZERO
static var _tz := INF
static var _meshes := {}
static var _time := 0.0  ## hora local, en segundos desde 1970
static var _date := {}
## Prueba de la función en el banco: de 0 a 1, da vueltas de más a lo que no es la hora.
static var demo := 0.0
## Ángulo del rotor: lo mueve el banco, con su peso y su inercia (`Workbench._swing_rotor`).
static var rotor := 0.0


## Ángulos (horas, minutos, segundos) desde las 12, en el sentido de las agujas del reloj.
static func now() -> Vector3:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		if _tz == INF:
			_tz = float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0
		var t := Time.get_unix_time_from_system() + _tz
		_time = t
		var sec := floorf(fmod(t, 60.0) * 8.0) / 8.0
		_now = Vector3(fmod(t / 3600.0, 12.0) / 12.0 * TAU, fmod(t / 60.0, 60.0) / 60.0 * TAU, sec / 60.0 * TAU)
	return _now


## Hora local, en segundos desde 1970.
static func local_time() -> float:
	now()
	return _time


## Ángulo de cualquier cosa que gire en el reloj (ver la lista de arriba). `shift`: segundos de
## diferencia con la hora del ordenador (en el banco, lo que marque el mecanismo).
static func angle(which: int, shift := 0.0) -> float:
	if shift != 0.0:
		now()
		var keep := _time
		_time += shift
		var out := _angle(which, Vector3(fmod(_time / 3600.0, 12.0) / 12.0, fmod(_time / 60.0, 60.0) / 60.0, fmod(_time, 60.0) / 60.0) * TAU)
		_time = keep
		return out
	return _angle(which, now())


static func _angle(which: int, a: Vector3) -> float:
	if which <= 2:
		return a[which]
	var spin := demo * TAU
	match which:
		GMT:  # la hora de Londres
			return fmod(_time - _tz, 86400.0) / 86400.0 * TAU + spin
		MOON:
			return moon_phase(_time - _tz) * PI - PI / 2.0 + spin
		DAY_RING:  # arriba queda la hora de ahora (el mediodía está dibujado arriba)
			return -(fmod(_time, 86400.0) / 86400.0 - 0.5) * TAU - spin
		WEEKDAY:
			return (_today()["weekday"] + 6) % 7 / 7.0 * TAU + spin
		MONTH:
			return (_today()["month"] - 1) / 12.0 * TAU + spin
		DATE:
			return (_today()["day"] - 1) / 31.0 * TAU + spin
		RESERVE:  # se le da cuerda cada mañana
			return deg_to_rad(lerpf(48.0, -20.0, fmod(_time + 57600.0, 86400.0) / 86400.0) - 60.0 * sin(PI * demo))
		BALANCE:
			return sin(Time.get_ticks_msec() / 1000.0 * TAU * 2.5) * 2.4
		ESCAPE:
			return -beat(5.0) * TAU / 30.0
		FOURTH, THIRD, SLOW, DRUM, SWEEP, CANNON, MINUTE_WHEEL, HOUR_WHEEL:  # avanzan a saltitos, con cada golpe del escape
			return fmod(beat(5.0) / 5.0 / TURN[which], 1.0) * TAU
		FORK:  # el áncora cae de un lado al otro
			return (0.5 - absf(fmod(beat(5.0), 2.0) - 1.0)) * 0.2
		TICK, TICK_THIRD, TICK_SLOW:  # cuarzo: un paso por segundo
			return fmod(beat(1.0) / TURN[which], 1.0) * TAU
		MOTOR:
			return -beat(1.0) * TAU / 6.0
		CHRONO:
			return spin * 3.0
		ROTOR:
			return rotor
		JUMP:  # el disco trae la hora a la ventana y salta al cumplirse
			return -_snap(fmod(_time / 3600.0, 12.0) + demo * 12.0, 0.0002) * TAU / 12.0
		REGATTA:  # cuenta hacia el próximo múltiplo de cinco minutos: una ventana más, azul
			return deg_to_rad(16.0) * _snap(fmod(_time / 60.0 + demo * 5.0, 5.0), 0.008)
		RETRO:  # abanico de 31 días, de izquierda a derecha; después del 31 vuelve de un salto
			return deg_to_rad(lerpf(240.0, 120.0, minf(_snap(fposmod(_today()["day"] - 1 + demo * 31.0 + 0.001, 31.0), 0.0), 30.0) / 30.0))
		MERCURY, VENUS, EARTH, MARS:  # vistos desde el norte giran al revés que las agujas
			return -planet(which, _time - _tz) - PLANETS[which][4] * spin
		CAGE:
			return a.z + spin * 2.0
		CAROUSEL:  # una vuelta por hora, como el minutero
			return a.y + spin
		SUNRISE, SUNSET:  # sobre una escala de 24 horas, con el mediodía arriba
			var half := daylight(_time) / 2.0
			return ((-half if which == SUNRISE else half) / 24.0) * TAU + spin
		TIDE:  # pleamar arriba: dos por cada día de la luna
			return fposmod((_time - _tz - NEW_MOON) / 44714.16, 1.0) * TAU + spin
		AUTOMATON:  # una leva de seis dientes en el eje del segundero
			return 0.42 * pow(maxf(0.0, cos(a.z * 6.0 + spin * 4.0)), 4.0)
		SKY:  # las estrellas dan la vuelta cuatro minutos antes que el sol
			return fposmod((280.46061837 + 360.98564736629 * (_time - _tz - 946728000.0) / 86400.0 + _tz / 240.0) / 360.0, 1.0) * TAU + spin
		EQUATION:  # seis grados por minuto, a cada lado de las doce
			return deg_to_rad(equation_of_time(_time) * 6.0) + sin(spin) * 1.6
		ECLIPSE:  # dos grados por día que falta
			return deg_to_rad(fmod(days_to_eclipse(_time - _tz), 180.0) * 2.0) + spin
		SECULAR:  # cuatro siglos por vuelta
			return (int(_today()["year"]) % 400) / 400.0 * TAU + spin
		CAGE_BACK:
			return -a.z - spin * 2.0
	return 0.0


## Avanza a saltos: espera en cada número y pasa al siguiente en el último tramo (`last`, de 0 a 1).
static func _snap(x: float, last: float) -> float:
	var soft := 0.3 if demo > 0.0 else last
	return floorf(x) + (smoothstep(1.0 - soft, 1.0, x - floorf(x)) if soft > 0.0 else 0.0)


## Dónde está un planeta alrededor del sol (longitud, en radianes).
static func planet(which: int, unix: float) -> float:
	var p: Array = PLANETS[which]
	var mean := deg_to_rad(p[1]) + fmod((unix - 946728000.0) / 86400.0 / p[0], 1.0) * TAU
	var m := mean - deg_to_rad(p[2])
	return mean + 2.0 * p[3] * sin(m) + 1.25 * p[3] * p[3] * sin(2.0 * m)


## Golpes que lleva dados algo que da `per_second` golpes por segundo: salta y espera al siguiente.
static func beat(per_second: float) -> float:
	var t := Time.get_ticks_msec() / 1000.0 * per_second
	return floorf(t) + smoothstep(0.0, 0.09 * per_second if per_second < 2.0 else 0.4, t - floorf(t))


const LATITUDE := 40.0  ## la de la ciudad de la tienda


static func _year_day(t: float) -> float:
	var d := Time.get_datetime_dict_from_unix_time(int(t))
	return (t - Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": 1, "day": 1})) / 86400.0 + 1.0


## Horas de luz del día.
static func daylight(t: float) -> float:
	var tilt := deg_to_rad(-23.44) * cos(TAU * (_year_day(t) + 10.0) / 365.25)
	return 24.0 / PI * acos(clampf(-tan(deg_to_rad(LATITUDE)) * tan(tilt), -1.0, 1.0))


## Minutos que el sol verdadero va adelantado (+) o atrasado (-) respecto del reloj.
static func equation_of_time(t: float) -> float:
	var b := TAU * (_year_day(t) - 81.0) / 364.0
	return 9.87 * sin(2.0 * b) - 7.53 * cos(b) - 1.5 * sin(b)


static var _eclipse := 0.0


## Días hasta el próximo eclipse de sol: una luna nueva que cae cerca del nodo de su órbita.
static func days_to_eclipse(unix: float) -> float:
	if _eclipse < unix or _eclipse > unix + 200.0 * 86400.0:
		var k := floorf((unix - NEW_MOON) / LUNATION)
		for i in 14:
			# Argumento de latitud de la luna y anomalías, contando lunas nuevas desde enero de 2000.
			var n := k + i
			var f := deg_to_rad(fposmod(160.7108 + 390.67050284 * n, 360.0))
			var sun := deg_to_rad(fposmod(2.5534 + 29.1053567 * n, 360.0))
			var moon := deg_to_rad(fposmod(201.5643 + 385.81693528 * n, 360.0))
			var when := NEW_MOON + LUNATION * n + (0.1734 * sin(sun) - 0.4072 * sin(moon) - 0.146) * 86400.0
			if absf(sin(f)) < 0.36 and when > unix:
				var gamma := absf(sin(f) * 5.2207 + 0.007 * sin(sun) * cos(f)) * 0.998
				if gamma < 1.55:
					_eclipse = when
					break
	return (_eclipse - unix) / 86400.0


## Fase de la luna: 0 nueva, 0,5 llena, 1 nueva otra vez.
static func moon_phase(unix: float) -> float:
	return fposmod(unix - NEW_MOON, LUNATION) / LUNATION


## Rótulos de fecha: guardan en "fecha" si son el día entero, la decena o la unidad.
static func show_date(l: Label3D, which := "") -> void:
	if which != "":
		l.set_meta("fecha", which)
	if l.has_meta("fecha"):
		var day := int(Time.get_datetime_dict_from_system()["day"])
		l.text = {"decena": str(day / 10), "unidad": str(day % 10)}.get(l.get_meta("fecha"), str(day))


static func _today() -> Dictionary:
	if _date.is_empty() or absf(float(_date["at"]) - _time) > 60.0:
		_date = Time.get_datetime_dict_from_unix_time(int(_time))
		_date["at"] = _time
	return _date


func add_hand(node: Node3D, which: int, base := 0.0) -> void:
	hands.append([node, which, base])


func _process(_delta: float) -> void:
	if not running or hands.is_empty():
		return
	for h in hands:
		(h[0] as Node3D).rotation.y = -(angle(h[1]) - h[2])


## Agujas sencillas sobre una esfera de radio r cuya cara está a la altura y.
static func simple(parent: Node3D, r: float, y: float, steel := Color(0.85, 0.86, 0.88)) -> WatchHands:
	var w := WatchHands.new()
	w.name = "Agujas"
	w.position.y = y
	parent.add_child(w)
	var specs := [[0, 0.55, 0.09, steel, 0.0], [1, 0.82, 0.06, steel, 0.0],
		[2, 0.9, 0.022, Color(0.85, 0.15, 0.1), 0.22]]
	for s in specs:
		var pivot := Node3D.new()
		pivot.position.y = 0.0006 * (s[0] + 1)
		w.add_child(pivot)
		var len: float = s[1] * r
		var tail: float = s[4] * r
		var mi := MeshInstance3D.new()
		mi.mesh = _hand_mesh(len + tail, s[2] * r, s[3])
		mi.position.z = -(len - tail) / 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		w.add_hand(pivot, s[0])
	return w


static func _hand_mesh(length: float, width: float, color: Color) -> Mesh:
	var key := "%.4f|%.4f|%s" % [length, width, color.to_html()]
	if not _meshes.has(key):
		var bm := BoxMesh.new()
		bm.size = Vector3(width, 0.0005, length)
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = 0.6
		m.roughness = 0.3
		bm.material = m
		_meshes[key] = bm
	return _meshes[key]


class_name WatchHands
extends Node3D
## Agujas que marcan la hora del ordenador: horas, minutos y un segundero de barrido (8 pasos
## por segundo, como un reloj automático). Cada aguja es un nodo que gira sobre su eje Y;
## `base` es el ángulo al que apunta su malla sin girar (0 = las 12, hacia -Z del reloj).

## Lo demás que se mueve en un reloj, además de horas (0), minutos (1) y segundos (2).
enum { GMT = 3, MOON, DAY_RING, WEEKDAY, MONTH, DATE, RESERVE, BALANCE, ESCAPE, FOURTH, SLOW, CHRONO, ROTOR }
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


## Ángulo de cualquier cosa que gire en el reloj (ver la lista de arriba).
static func angle(which: int) -> float:
	var a := now()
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
			return floorf(Time.get_ticks_msec() / 200.0) * TAU / 30.0
		FOURTH:
			return a.z
		SLOW:
			return a.y * 4.0
		CHRONO:
			return spin * 3.0
		ROTOR:
			return rotor
	return 0.0


## Fase de la luna: 0 nueva, 0,5 llena, 1 nueva otra vez.
static func moon_phase(unix: float) -> float:
	return fposmod(unix - NEW_MOON, LUNATION) / LUNATION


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


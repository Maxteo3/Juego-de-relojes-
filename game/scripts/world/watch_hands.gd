class_name WatchHands
extends Node3D
## Agujas que marcan la hora del ordenador: horas, minutos y un segundero de barrido (8 pasos
## por segundo, como un reloj automático). Cada aguja es un nodo que gira sobre su eje Y;
## `base` es el ángulo al que apunta su malla sin girar (0 = las 12, hacia -Z del reloj).

var hands: Array = []  # [nodo, qué marca (0 horas, 1 minutos, 2 segundos), ángulo base]
var running := true

static var _frame := -1
static var _now := Vector3.ZERO
static var _tz := INF
static var _meshes := {}


## Ángulos (horas, minutos, segundos) desde las 12, en el sentido de las agujas del reloj.
static func now() -> Vector3:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		if _tz == INF:
			_tz = float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0
		var t := Time.get_unix_time_from_system() + _tz
		var sec := floorf(fmod(t, 60.0) * 8.0) / 8.0
		_now = Vector3(fmod(t / 3600.0, 12.0) / 12.0 * TAU, fmod(t / 60.0, 60.0) / 60.0 * TAU, sec / 60.0 * TAU)
	return _now


func add_hand(node: Node3D, which: int, base := 0.0) -> void:
	hands.append([node, which, base])


func _process(_delta: float) -> void:
	if not running or hands.is_empty():
		return
	var a := now()
	for h in hands:
		(h[0] as Node3D).rotation.y = -(a[h[1]] - h[2])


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


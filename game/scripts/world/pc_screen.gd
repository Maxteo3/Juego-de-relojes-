class_name PcScreen
extends Node3D
## Pantalla encendida del ordenador: escritorio de la tienda con la hora, tarjetas de relojes,
## una gráfica y un cursor que se pasea. Va pegada al monitor del modelo escritorio_pc.

const Geo = preload("res://scripts/world/geo.gd")
const SIZE := Vector2(0.636, 0.366)

var time_fn: Callable = Callable()  ## devuelve los minutos del reloj de la tienda
var _clock: Label3D
var _title: Label3D
var _cursor: Node3D
var _shown := ""
var _t := 0.0


func _ready() -> void:
	name = "Pantalla"
	var k := ShapeKit.new()
	var w := SIZE.x
	var h := SIZE.y
	_flat(k, Rect2(-w / 2, -h / 2, w, h), 0.0, Color(0.10, 0.15, 0.22))
	_flat(k, Rect2(-w / 2, h / 2 - 0.034, w, 0.034), 1.0, Color(0.05, 0.08, 0.13))
	_flat(k, Rect2(-w / 2, -h / 2, 0.092, h - 0.034), 1.0, Color(0.07, 0.11, 0.17))
	for i in 5:
		var y := h / 2 - 0.072 - i * 0.046
		_flat(k, Rect2(-w / 2 + 0.010, y, 0.072, 0.028), 2.0, Color(0.83, 0.62, 0.26) if i == 0 else Color(0.13, 0.19, 0.28))
		_flat(k, Rect2(-w / 2 + 0.016, y + 0.010, 0.008, 0.008), 3.0, Color(0.9, 0.93, 0.97))
		_flat(k, Rect2(-w / 2 + 0.030, y + 0.0115, 0.040 - (i % 3) * 0.008, 0.005), 3.0, Color(0.9, 0.93, 0.97))
	# Tarjetas de relojes: esfera, agujas, nombre y botón.
	var dials := [Color(0.93, 0.92, 0.88), Color(0.12, 0.25, 0.48), Color(0.10, 0.32, 0.22), Color(0.12, 0.12, 0.13)]
	for i in 4:
		var x := -0.216 + i * 0.130
		_flat(k, Rect2(x, 0.010, 0.120, 0.132), 1.0, Color(0.17, 0.24, 0.34))
		var c := Vector3(x + 0.060, 0.094, 0.0012)
		k.box("luz", Vector3(0.018, 0.084, 0.0001), c, Color(0.30, 0.20, 0.14))
		k.turn("luz", [[0.030, 0.0], [0.0, 0.0001]], c + Vector3(0, 0, 0.0003), Vector3.BACK, Color(0.75, 0.77, 0.80), 28)
		k.turn("luz", [[0.025, 0.0], [0.0, 0.0001]], c + Vector3(0, 0, 0.0006), Vector3.BACK, dials[i], 28)
		var ink := Color(0.1, 0.1, 0.12) if i == 0 else Color(0.95, 0.95, 0.92)
		k.box("luz", Vector3(0.0018, 0.020, 0.0001), c + Vector3(0, 0.009, 0.0010), ink)
		k.box("luz", Vector3(0.0022, 0.013, 0.0001), c + Vector3(0.005, 0.003, 0.0010), ink, Vector3(0, 0, -1.1))
		_flat(k, Rect2(x + 0.012, 0.040, 0.070, 0.006), 2.0, Color(0.88, 0.91, 0.95))
		_flat(k, Rect2(x + 0.012, 0.022, 0.044, 0.010), 2.0, Color(0.25, 0.65, 0.42))
	# Gráfica de ventas.
	_flat(k, Rect2(-0.216, -0.170, 0.510, 0.166), 1.0, Color(0.14, 0.20, 0.29))
	var bars := [0.3, 0.45, 0.38, 0.6, 0.52, 0.75, 0.66, 0.9, 0.8, 1.0]
	for i in bars.size():
		_flat(k, Rect2(-0.200 + i * 0.049, -0.160, 0.030, 0.125 * bars[i]), 2.0, Color(0.30, 0.62, 0.88).lerp(Color(0.86, 0.66, 0.30), bars[i]))
	var mi := k.build(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_title = _label("", Vector3(-w / 2 + 0.012, h / 2 - 0.017, 0.002), HORIZONTAL_ALIGNMENT_LEFT)
	_rename()
	GameState.design_changed.connect(_rename)
	_clock = _label("09:00", Vector3(w / 2 - 0.012, h / 2 - 0.017, 0.002), HORIZONTAL_ALIGNMENT_RIGHT)
	var ck := ShapeKit.new()
	ck.quad("luz", [Vector3.ZERO, Vector3(0, -0.017, 0), Vector3(0.004, -0.013, 0), Vector3(0.012, -0.012, 0)], Vector3.BACK, Color.WHITE)
	_cursor = ck.build(self)
	_cursor.position.z = 0.003


func _flat(k: ShapeKit, r: Rect2, layer: float, color: Color) -> void:
	var z := layer * 0.0004
	k.quad("luz", [Vector3(r.position.x, r.position.y, z), Vector3(r.end.x, r.position.y, z), Vector3(r.end.x, r.end.y, z), Vector3(r.position.x, r.end.y, z)], Vector3.BACK, color)


func _label(text: String, pos: Vector3, align: HorizontalAlignment) -> Label3D:
	var l := Geo.label(self, text, pos, 48)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.pixel_size = 0.00044
	l.outline_size = 0
	l.horizontal_alignment = align
	return l


func _process(delta: float) -> void:
	_t += delta
	# El cursor va de un sitio a otro y se para un momento.
	var spots := [Vector2(-0.24, 0.10), Vector2(-0.10, 0.03), Vector2(0.16, 0.06), Vector2(0.05, -0.09)]
	var i := int(_t / 2.6)
	var e := smoothstep(0.55, 1.0, fmod(_t / 2.6, 1.0))
	var p: Vector2 = spots[i % 4].lerp(spots[(i + 1) % 4], e)
	_cursor.position = Vector3(p.x, p.y, 0.003)
	if time_fn.is_valid():
		var m := int(time_fn.call())
		var s := "%02d:%02d" % [m / 60, m % 60]
		if s != _shown:
			_shown = s
			_clock.text = s


func _rename() -> void:
	_title.text = GameState.store_name.to_upper()

extends "res://scripts/world/usable.gd"
## Cartel de abrir la tienda: cuelga de su poste, se mece un poco y da la vuelta al cambiar
## entre CERRADO (rojo) y ABIERTO (verde).

const Geo = preload("res://scripts/world/geo.gd")
const IRON := Color(0.11, 0.12, 0.14)
const BRASS := Color(0.80, 0.62, 0.30)
const RED := Color(0.8, 0.15, 0.15)
const GREEN := Color(0.12, 0.55, 0.25)

var is_open := false
var _board: Node3D
var _mat: StandardMaterial3D
var _texts: Array[Label3D] = []
var _spin := 0.0
var _push := 0.0  ## vaivén que le queda (se va apagando)
var _t := 0.0


func _ready() -> void:
	_build_post()
	Geo.box_shape(self, Vector3(0.6, 1.6, 0.3), Vector3(0, 0.8, 0))
	_board = Node3D.new()
	_board.position = Vector3(0, 1.61, 0)
	add_child(_board)
	_build_board()
	var face := Geo.box_mesh(_board, Vector3(0.53, 0.29, 0.034), Vector3(0, -0.24, 0), RED)
	_mat = face.material_override
	_mat.roughness = 0.45
	for side in [0, 1]:
		var l := Geo.label(_board, "CERRADO", Vector3(0, -0.24, 0.0185 if side == 0 else -0.0185), 64)
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.double_sided = false
		l.pixel_size = 0.0014
		l.outline_size = 0
		l.modulate = Color(0.98, 0.94, 0.84)
		l.rotation.y = PI * side
		_texts.append(l)


## Poste torneado a un lado, con un brazo de forja del que cuelga: así puede girar sin chocar.
func _build_post() -> void:
	var k := ShapeKit.new()
	var x := 0.36
	k.turn("pintura", [[0.0, 0.0], [0.135, 0.0], [0.140, 0.006], [0.136, 0.018], [0.090, 0.028], [0.050, 0.040], [0.034, 0.060], [0.030, 0.085]], Vector3(x, 0, 0), Vector3.UP, IRON, 28)
	k.turn("pintura", [[0.020, 0.0], [0.020, 0.30], [0.027, 0.32], [0.030, 0.34], [0.027, 0.36], [0.018, 0.38], [0.017, 1.36], [0.025, 1.38], [0.028, 1.40], [0.025, 1.42], [0.017, 1.44], [0.017, 1.56]],
		Vector3(x, 0.08, 0), Vector3.UP, IRON, 18)
	k.turn("metal", [[0.018, 0.0], [0.024, 0.006], [0.012, 0.016], [0.022, 0.030], [0.027, 0.046], [0.022, 0.062], [0.008, 0.074], [0.0, 0.086]], Vector3(x, 1.64, 0), Vector3.UP, BRASS, 18)
	k.rod("pintura", [Vector3(x, 1.62, 0), Vector3(-0.25, 1.62, 0)], 0.011, IRON, 10)
	k.turn("metal", [[0.011, 0.0], [0.018, 0.006], [0.018, 0.016], [0.0, 0.026]], Vector3(-0.25, 1.62, 0), Vector3.LEFT, BRASS, 14)
	# Voluta de forja encima del brazo.
	var pts := []
	for i in 31:
		var t := i / 30.0
		var a := PI * 0.5 + t * TAU * 1.35
		var r := lerpf(0.052, 0.010, t)
		pts.append(Vector3(0.245 + cos(a) * r, 1.690 + sin(a) * r * 0.95, 0))
	pts.push_front(Vector3(x - 0.012, 1.690, 0))
	pts.push_front(Vector3(x - 0.004, 1.655, 0))
	k.rod("pintura", pts, 0.0058, IRON, 8, 0.0035)
	pts = []
	for i in 13:
		var t := i / 12.0
		pts.append(Vector3(lerpf(0.19, -0.23, t), 1.632 + sin(t * PI) * 0.032, 0))
	k.rod("pintura", pts, 0.0055, IRON, 8)
	k.build(self)


## Marco de madera, cadenas y cantoneras; el tablero de color va aparte porque cambia.
func _build_board() -> void:
	var k := ShapeKit.new()
	var wood := Color(0.50, 0.32, 0.20)
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.60, 0.040, 0.050), Vector3(0, -0.24 + s * 0.160, 0), wood, 0.007)
		k.rbox("madera", Vector3(0.040, 0.30, 0.048), Vector3(s * 0.280, -0.24, 0), wood, 0.007)
		for t: float in [-1.0, 1.0]:
			k.screw(0.008, Vector3(s * 0.280, -0.24 + t * 0.160, 0.025), Vector3.BACK, BRASS)
			k.screw(0.008, Vector3(s * 0.280, -0.24 + t * 0.160, -0.025), Vector3.FORWARD, BRASS)
			# Filete claro alrededor del texto, por las dos caras.
			k.box("liso", Vector3(0.49, 0.004, 0.036), Vector3(0, -0.24 + t * 0.122, 0), Color(0.93, 0.86, 0.68), Vector3.ZERO, "x-x+y-y+")
			k.box("liso", Vector3(0.004, 0.244, 0.036), Vector3(t * 0.243, -0.24, 0), Color(0.93, 0.86, 0.68), Vector3.ZERO, "x-x+y-y+")
		# Cadena: eslabones alternos.
		for i in 4:
			var ring := []
			for j in 9:
				var a := TAU * j / 8.0
				var u := cos(a) * 0.0055
				ring.append(Vector3(s * 0.2 + (u if i % 2 == 0 else 0.0), -0.010 - i * 0.0135 + sin(a) * 0.0105, 0.0 if i % 2 == 0 else u))
			k.rod("metal", ring, 0.0019, Color(0.72, 0.73, 0.75), 6)
		k.turn("metal", [[0.010, 0.0], [0.010, 0.003], [0.004, 0.006], [0.0, 0.010]], Vector3(s * 0.2, -0.060, 0), Vector3.UP, BRASS, 12)
	k.build(_board)


func set_open(on: bool) -> void:
	if on == is_open:
		return
	is_open = on
	_push = 1.0
	_t = 0.0
	var tw := create_tween()
	# Una vuelta entera; el texto cambia cuando está de canto.
	tw.tween_property(self, "_spin", PI / 2.0, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(_paint)
	tw.tween_property(self, "_spin", TAU, 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(func() -> void: _spin = 0.0)


func _paint() -> void:
	_mat.albedo_color = GREEN if is_open else RED
	for l in _texts:
		l.text = "ABIERTO" if is_open else "CERRADO"


func _process(delta: float) -> void:
	_t += delta
	_push = maxf(0.0, _push - delta * 0.35)
	_board.rotation = Vector3(0.025 * sin(_t * 1.3) + 0.35 * _push * _push * sin(_t * 7.0), _spin, 0)

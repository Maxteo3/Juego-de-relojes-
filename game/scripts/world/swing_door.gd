extends Node3D
## Puerta de una hoja de la oficina o del almacén: se abre hacia dentro sola cuando llega el jugador
## o un empleado, y se cierra detrás. No estorba el paso (no tiene colisión). Origen: centro del hueco.

const Sites = preload("res://scripts/core/brand_sites.gd")
const RANGE := 1.6

var player: Node3D
var amount := 0.0  ## 0 cerrada, 1 abierta
var _hinge: Node3D
var _side := 1.0
var _hold := 0.0


## `side`: en qué lado están las bisagras (-1 izquierda, 1 derecha, vista desde el salón).
func setup(p_player: Node3D, size: Vector2, side: float, text: String, color: Color) -> void:
	player = p_player
	_side = side
	_hinge = Node3D.new()
	_hinge.position = Vector3(side * (size.x / 2.0 - 0.01), 0, -0.05)
	add_child(_hinge)
	var k := ShapeKit.new()
	var w := size.x - 0.03
	var h := size.y - 0.02
	var c := Vector3(-side * w / 2.0, h / 2.0 + 0.01, 0)
	k.rbox("liso", Vector3(w, h, 0.045), c, color, 0.004)
	for z: float in [-1.0, 1.0]:
		for e in [[0.62, 0.72], [-0.52, 0.84]]:  # cuarterones
			k.rbox("liso", Vector3(w - 0.3, e[1], 0.012), c + Vector3(0, e[0], z * 0.024), color.lightened(0.07), 0.005)
		var at := c + Vector3(-side * (w / 2.0 - 0.08), -0.05, z * 0.022)
		k.turn("metal", [[0.028, 0.0], [0.028, 0.008], [0.011, 0.012], [0.011, 0.045], [0.0, 0.045]], at, Vector3(0, 0, z), Color(0.85, 0.68, 0.36), 18)
		k.rod("metal", [at + Vector3(0, 0, z * 0.04), at + Vector3(side * 0.12, 0, z * 0.045)], 0.009, Color(0.85, 0.68, 0.36), 10)
	k.build(_hinge)
	# Placa encima de la puerta, por el lado del salón.
	var p := ShapeKit.new()
	p.rbox("liso", Vector3(0.86, 0.2, 0.02), Vector3(0, size.y + 0.25, 0.115), Color(0.12, 0.13, 0.16), 0.005)
	p.build(self)
	var l := Label3D.new()
	l.text = text
	l.font = Sites.font("clasica", true)
	l.font_size = 64
	l.pixel_size = 0.0017
	l.outline_size = 0
	l.modulate = Color(0.96, 0.82, 0.5)
	l.double_sided = false
	l.position = Vector3(0, size.y + 0.25, 0.128)
	add_child(l)


func _process(delta: float) -> void:
	var near := false
	for n in get_tree().get_nodes_in_group("staff") + ([player] if player else []):
		var p: Vector3 = (n as Node3D).global_position - global_position
		if Vector2(p.x, p.z).length() < RANGE:
			near = true
			break
	_hold = 0.5 if near else maxf(0.0, _hold - delta)
	amount = move_toward(amount, 1.0 if _hold > 0.0 else 0.0, delta * (2.6 if _hold > 0.0 else 1.4))
	_hinge.rotation.y = -_side * deg_to_rad(96.0) * smoothstep(0.0, 1.0, amount)

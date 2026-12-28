extends Node3D
## Reloj de pie: marca la hora real y el péndulo se balancea. El frente mira a +Z.
## Usa el modelo mueble_floor_clock.glb (con sus partes móviles sueltas); si falta, uno hecho
## con código.

const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const WOOD := Color(0.4, 0.23, 0.13)
const BRASS := Color(0.85, 0.66, 0.3)

var _pendulum: Node3D
var _hands: Array = []
var _t := 0.0


func _ready() -> void:
	if not _use_model():
		_build()


func _use_model() -> bool:
	var m := ModelLibrary.instance("mueble_floor_clock", Vector3(0.55, 2.1, 0.4), true)
	if m == null:
		return false
	var parts := ["Pendulo", "AgujaHoras", "AgujaMinutos"].map(func(n): return m.find_child(n, true, false))
	if parts.has(null):  # un modelo de una sola pieza no podría dar la hora
		m.free()
		return false
	add_child(m)
	_pendulum = parts[0]
	_hands = [parts[1], parts[2]]
	return true


func _build() -> void:
	var k := ShapeKit.new()
	var dark := WOOD.darkened(0.25)
	k.rbox("madera", Vector3(0.55, 0.12, 0.4), Vector3(0, 0.06, 0), dark, 0.008)
	k.rbox("madera", Vector3(0.5, 0.36, 0.35), Vector3(0, 0.3, 0), WOOD, 0.008)
	k.rbox("madera", Vector3(0.34, 0.2, 0.012), Vector3(0, 0.3, 0.178), dark, 0.008)
	# Cuerpo hueco: fondo, costados y el hueco del péndulo.
	k.rbox("madera", Vector3(0.42, 0.98, 0.03), Vector3(0, 0.97, -0.12), dark, 0.008)
	for s in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.05, 0.98, 0.28), Vector3(s * 0.185, 0.97, 0.0), WOOD, 0.008)
	k.rbox("madera", Vector3(0.52, 0.05, 0.37), Vector3(0, 0.5, 0), dark, 0.008)
	k.rbox("madera", Vector3(0.52, 0.05, 0.37), Vector3(0, 1.48, 0), dark, 0.008)
	# Cabeza con la esfera.
	k.rbox("madera", Vector3(0.48, 0.44, 0.33), Vector3(0, 1.72, 0), WOOD, 0.008)
	k.rbox("madera", Vector3(0.55, 0.05, 0.4), Vector3(0, 1.96, 0), dark, 0.008)
	k.lathe("pintura", [[0.0, 0.0], [0.17, 0.0], [0.17, 0.32], [0.0, 0.32]], Vector3(0, 1.95, -0.16), Vector3.BACK, WOOD, 28)
	k.lathe("metal", [[0.185, 0.0], [0.19, 0.015], [0.165, 0.02]], Vector3(0, 1.72, 0.165), Vector3.BACK, BRASS, 36)
	k.lathe("liso", [[0.17, 0.012], [0.0, 0.012]], Vector3(0, 1.72, 0.165), Vector3.BACK, Color(0.95, 0.92, 0.84), 36)
	for i in 12:
		var a := TAU * i / 12.0
		k.box("liso", Vector3(0.008, 0.03 if i % 3 == 0 else 0.016, 0.002), Vector3(sin(a) * 0.142, 1.72 + cos(a) * 0.142, 0.179), Color(0.1, 0.08, 0.07), Vector3(0, 0, -a))
	k.box("transparente", Vector3(0.32, 0.92, 0.006), Vector3(0, 0.98, 0.13), Color(0.8, 0.9, 1.0, 0.12))
	k.build(self)
	_pendulum = Node3D.new()
	_pendulum.position = Vector3(0, 1.44, 0.0)
	add_child(_pendulum)
	var p := MeshKit.new()
	p.tube("metal", Vector3.ZERO, Vector3(0, -0.62, 0), 0.006, 0.006, BRASS, 8)
	p.lathe("metal", [[0.0, -0.012], [0.05, -0.01], [0.075, 0.0], [0.05, 0.01], [0.0, 0.012]], Vector3(0, -0.66, 0), Vector3.BACK, BRASS, 28)
	p.build(_pendulum)
	for h in [[0.085, 0.012], [0.13, 0.008]]:
		var n := Node3D.new()
		n.position = Vector3(0, 1.72, 0.182 + 0.003 * _hands.size())
		add_child(n)
		var m := MeshKit.new()
		m.box("liso", Vector3(h[1], h[0], 0.002), Vector3(0, h[0] / 2.0 - 0.012, 0), Color(0.06, 0.06, 0.08))
		m.build(n)
		_hands.append(n)


func _process(delta: float) -> void:
	_t += delta
	_pendulum.rotation.z = deg_to_rad(7.0) * sin(_t * PI)
	var a := WatchHands.now()
	for i in 2:
		_hands[i].rotation.z = -float(a[i])

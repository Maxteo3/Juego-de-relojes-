extends Node3D
## Puerta de una hoja de la oficina o del almacén: al llegar el jugador o un empleado se abre hacia
## donde va (gira para los dos lados) y se cierra detrás. La hoja es sólida. Origen: centro del hueco.

const Sites = preload("res://scripts/core/brand_sites.gd")
const Geo = preload("res://scripts/world/geo.gd")
const UsableScript = preload("res://scripts/world/usable.gd")
const RANGE := 1.9  ## más que el largo de la hoja: nunca se cierra sobre alguien

var player: Node3D
var amount := 0.0  ## 0 cerrada, 1 abierta
var toward := -1.0  ## hacia dónde está abierta: -1 la habitación, 1 el salón
var _hinge: AnimatableBody3D
var _side := 1.0
var _hold := 0.0
var locked := false  ## clausurada: ni se abre ni deja pasar
var _size := Vector2.ZERO
var _guard: StaticBody3D  ## lo que se mira y se choca mientras está clausurada
var _boards: Node3D


## `side`: en qué lado están las bisagras (-1 izquierda, 1 derecha, vista desde el salón).
func setup(p_player: Node3D, size: Vector2, side: float, text: String, color: Color) -> void:
	player = p_player
	_side = side
	_size = size
	_hinge = AnimatableBody3D.new()
	_hinge.sync_to_physics = false
	_hinge.position = Vector3(side * (size.x / 2.0 - 0.01), 0, 0)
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
	Geo.box_shape(_hinge, Vector3(w, h, 0.05), c)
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


func _physics_process(delta: float) -> void:
	if locked:
		return
	var from := INF
	var who = null
	for n in get_tree().get_nodes_in_group("staff") + ([player] if player else []):
		var p: Vector3 = to_local((n as Node3D).global_position)
		var d := Vector2(p.x, p.z).length()
		if d < RANGE and d < from:
			from = d
			who = p
	if who != null and amount <= 0.0:
		toward = -1.0 if who.z > 0.0 else 1.0
	_hold = 0.4 if who != null else maxf(0.0, _hold - delta)
	amount = move_toward(amount, 1.0 if _hold > 0.0 else 0.0, delta * (3.4 if _hold > 0.0 else 1.5))
	_hinge.rotation.y = _side * toward * PI / 2.0 * smoothstep(0.0, 1.0, amount)


## Clausura la puerta: tablones, cinta y un cartel con el nivel `lv` que pide.
func lock(lv: int, prompt_fn: Callable, on_use: Callable) -> void:
	if locked:
		return
	locked = true
	amount = 0.0
	_hinge.rotation.y = 0.0
	_guard = UsableScript.new()
	_guard.prompt_fn = prompt_fn
	_guard.on_use = on_use
	add_child(_guard)
	Geo.box_shape(_guard, Vector3(_size.x + 0.2, _size.y, 0.3), Vector3(0, _size.y / 2.0, 0.03))
	_boards = Node3D.new()
	add_child(_boards)
	var wood := Color(0.66, 0.5, 0.33)
	for e in [[1.72, 0.1], [0.98, -0.16], [0.42, 0.07]]:  # tablones clavados al marco
		var b := _loose_part(Vector3(0, e[0], 0.15))
		b.rotation.z = e[1]
		var k := ShapeKit.new()
		k.rbox("madera", Vector3(_size.x + 0.26, 0.15, 0.025), Vector3.ZERO, wood.darkened(absf(e[1])), 0.004)
		for x: float in [-1.0, 1.0]:
			for y: float in [-0.035, 0.035]:
				k.screw(0.009, Vector3(x * (_size.x / 2.0 + 0.06), y, 0.013), Vector3.BACK)
		k.build(b)
	for s: float in [-1.0, 1.0]:  # cinta de peligro en cruz
		var t := _loose_part(Vector3(0, _size.y * 0.52, 0.166 + s * 0.002))
		t.rotation.z = s * atan2(_size.y * 0.72, _size.x + 0.1)
		var k := ShapeKit.new()
		var l := Vector2(_size.x + 0.1, _size.y * 0.72).length()
		k.box("liso", Vector3(l, 0.07, 0.002), Vector3.ZERO, Color(0.98, 0.78, 0.08))
		var n := int(l / 0.14)
		for i in n:
			k.box("liso", Vector3(0.05, 0.07, 0.0026), Vector3((i - (n - 1) / 2.0) * 0.14, 0, 0), Color(0.09, 0.09, 0.1))
		k.build(t)
	var c := _loose_part(Vector3(0, 1.36, 0.18))
	c.rotation.z = -0.03
	var p := ShapeKit.new()
	p.rbox("liso", Vector3(0.74, 0.36, 0.012), Vector3.ZERO, Color(0.97, 0.96, 0.93), 0.003)
	p.rbox("liso", Vector3(0.7, 0.17, 0.004), Vector3(0, 0.075, 0.007), Color(0.78, 0.11, 0.11), 0.001)
	p.build(c)
	_sign(c, "CLAUSURADO", Vector3(0, 0.075, 0.011), 0.085, Color.WHITE)
	_sign(c, "Se desbloquea en el nivel %d" % lv, Vector3(0, -0.085, 0.009), 0.04, Color(0.13, 0.13, 0.15))


func _loose_part(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	_boards.add_child(n)
	return n


func _sign(parent: Node3D, text: String, at: Vector3, h: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Sites.font("clasica", true)
	l.font_size = 96
	l.pixel_size = h / 96.0
	l.outline_size = 0
	l.modulate = color
	l.double_sided = false
	l.position = at
	parent.add_child(l)


## Quita la clausura: los tablones y el cartel se caen y la puerta vuelve a funcionar.
func unlock() -> void:
	if not locked:
		return
	locked = false
	_guard.queue_free()
	var tw := create_tween().set_parallel(true)
	for i in _boards.get_child_count():
		var b: Node3D = _boards.get_child(i)
		var wait := 0.08 * i
		var fall := 0.25 + b.position.y * 0.18
		tw.tween_property(b, "position", Vector3(b.position.x, 0.05 + 0.01 * i, 0.35 + 0.05 * i), fall).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(b, "rotation:x", -PI / 2.0, fall).set_delay(wait)
	tw.chain().tween_interval(0.8)
	tw.chain().tween_callback(_boards.queue_free)

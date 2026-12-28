extends StaticBody3D
## Mostrador con caja registradora y la cola de clientes.

const Geo = preload("res://scripts/world/geo.gd")

var queue_points: Array = []  # Vector3 globales, el primero es el que paga
var queue: Array = []
var on_checkout: Callable = func(_customer): pass
var drawer: Node3D  ## cajón del dinero (null sin modelo realista)
var top := 1.0      ## altura del tablero
var drawer_open := false
var _drawer_closed_z := 0.0
var _drawer_slide := 0.0
var _drawer_far := 1.0  ## cuánto sale, respecto a lo normal
var _drawer_tw: Tween


## Cajón del dinero en la base de la caja registradora del modelo `model` (hijo del
## mostrador, con el cajero hacia su -Z). Se mide la máquina: lo que sobresale del tablero.
func add_drawer(model: Node3D, id: String, fit: Vector3) -> void:
	var src := AutoRig.mesh_in_root(id, fit, true)
	if src.is_empty():
		return
	var v: PackedVector3Array = src["arrays"][Mesh.ARRAY_VERTEX]
	# Altura del tablero: la mediana de las alturas por celdas de 10 cm (la máquina ocupa pocas).
	var cells := {}
	for p in v:
		var k := Vector2i(int(floor(p.x / 0.1)), int(floor(p.z / 0.1)))
		cells[k] = maxf(float(cells.get(k, 0.0)), p.y)
	var heights: Array = cells.values()
	heights.sort()
	top = heights[heights.size() / 2]
	var box := AABB()
	var first := true
	for p in v:
		if p.y > top + 0.025:
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	if first:
		return
	var w := maxf(box.size.x * 0.8, 0.33)
	var d := maxf(box.size.z * 0.6, 0.38)
	var h := 0.055
	drawer = Node3D.new()
	drawer.name = "Cajon"
	model.add_child(drawer)
	_drawer_closed_z = box.position.z + d / 2.0 + 0.012
	_drawer_slide = d * 0.62
	drawer.position = Vector3(box.get_center().x, top + 0.008 + h / 2.0, _drawer_closed_z)
	var dark := Color(0.13, 0.13, 0.14)
	# Bandeja: fondo, laterales, frente con tirador.
	Geo.box_mesh(drawer, Vector3(w, 0.006, d), Vector3(0, -h / 2.0 + 0.003, 0), dark)
	for sx in [-1.0, 1.0]:
		Geo.box_mesh(drawer, Vector3(0.006, h, d), Vector3(sx * (w / 2.0 - 0.003), 0, 0), dark)
	Geo.box_mesh(drawer, Vector3(w, h, 0.006), Vector3(0, 0, d / 2.0 - 0.003), dark)
	Geo.box_mesh(drawer, Vector3(w + 0.008, h + 0.006, 0.012), Vector3(0, 0, -d / 2.0), dark)
	Geo.box_mesh(drawer, Vector3(w * 0.35, 0.008, 0.012), Vector3(0, -h * 0.15, -d / 2.0 - 0.01), Color(0.55, 0.56, 0.58))


## El cajón, creando uno sencillo si no hay modelo realista del mostrador.
func ensure_drawer() -> Node3D:
	if drawer:
		return drawer
	var holder := Node3D.new()
	holder.rotation.y = -PI / 2
	holder.position = Vector3(0.3, 1.08, 0.6)
	add_child(holder)
	drawer = Node3D.new()
	holder.add_child(drawer)
	_drawer_slide = 0.25
	Geo.box_mesh(drawer, Vector3(0.33, 0.006, 0.38), Vector3(0, -0.025, 0), Color(0.13, 0.13, 0.14))
	return drawer


## Dónde queda el cajón abierto del todo (para enfocarlo con la cámara).
func drawer_open_transform() -> Transform3D:
	var p := drawer.position
	p.z = _drawer_closed_z - _drawer_slide * _drawer_far
	return drawer.get_parent().global_transform * Transform3D(drawer.basis, p)


## Abre o cierra el cajón del dinero (salta hacia fuera con un pequeño rebote).
## `far`: 1 = lo justo para verlo; para cobrar sale entero (ver cash_checkout.gd).
func set_drawer(open: bool, far := 1.0) -> void:
	if drawer == null or (open == drawer_open and (not open or is_equal_approx(far, _drawer_far))):
		return
	if open:
		_drawer_far = far * (1.0 if far == 1.0 else 0.4 / maxf(_drawer_slide, 0.01))
	drawer_open = open
	if _drawer_tw:
		_drawer_tw.kill()
	_drawer_tw = create_tween()
	if open:
		_drawer_tw.tween_property(drawer, "position:z", _drawer_closed_z - _drawer_slide * _drawer_far, 0.28) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_drawer_tw.tween_property(drawer, "position:z", _drawer_closed_z, 0.32) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func join_queue(c) -> void:
	queue.append(c)
	_update_positions()


func leave_queue(c) -> void:
	queue.erase(c)
	_update_positions()


func _update_positions() -> void:
	for i in queue.size():
		var idx: int = min(i, queue_points.size() - 1)
		queue[i].go_to_queue_spot(queue_points[idx])


func front_ready():
	if queue.is_empty():
		return null
	var c = queue[0]
	return c if c.is_waiting_to_pay() else null


func get_prompt(player) -> String:
	if player.held_box:
		return ""
	var c = front_ready()
	if c:
		return "E: Atender" if c.is_seller() else "E: Cobrar"
	return ""


func interact(_player) -> void:
	var c = front_ready()
	if c:
		on_checkout.call(c)

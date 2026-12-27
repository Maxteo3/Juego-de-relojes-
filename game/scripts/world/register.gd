extends StaticBody3D
## Mostrador con caja registradora y la cola de clientes.

const Geo = preload("res://scripts/world/geo.gd")

var queue_points: Array = []  # Vector3 globales, el primero es el que paga
var queue: Array = []
var on_checkout: Callable = func(_customer): pass
var drawer: Node3D  ## cajón del dinero (null sin modelo realista)
var drawer_open := false
var _drawer_closed_z := 0.0
var _drawer_slide := 0.0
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
	var top: float = heights[heights.size() / 2]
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
	var w := box.size.x * 0.8
	var d := box.size.z * 0.6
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
	# Billetes en cuatro huecos y monedas delante.
	var notes := [Color(0.45, 0.66, 0.45), Color(0.42, 0.56, 0.78), Color(0.86, 0.6, 0.38), Color(0.66, 0.5, 0.72)]
	for i in 4:
		var x := -w / 2.0 + w * (i + 0.5) / 4.0
		Geo.box_mesh(drawer, Vector3(0.004, h * 0.8, d * 0.55), Vector3(x - w / 8.0, 0, d * 0.18), Color(0.2, 0.2, 0.22))
		Geo.box_mesh(drawer, Vector3(w / 4.0 - 0.02, 0.012, d * 0.5), Vector3(x, -h / 2.0 + 0.012, d * 0.18), notes[i])
	for i in 6:
		var coin := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = 0.012
		cm.height = 0.008
		cm.radial_segments = 12
		coin.mesh = cm
		coin.position = Vector3(-w / 2.0 + w * (i + 0.5) / 6.0, -h / 2.0 + 0.01, -d * 0.28)
		coin.material_override = Geo.mat(Color(0.8, 0.68, 0.3) if i % 2 == 0 else Color(0.75, 0.76, 0.78))
		drawer.add_child(coin)


## Abre o cierra el cajón del dinero (salta hacia fuera con un pequeño rebote).
func set_drawer(open: bool) -> void:
	if drawer == null or open == drawer_open:
		return
	drawer_open = open
	if _drawer_tw:
		_drawer_tw.kill()
	_drawer_tw = create_tween()
	if open:
		_drawer_tw.tween_property(drawer, "position:z", _drawer_closed_z - _drawer_slide, 0.28) \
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

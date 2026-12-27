extends StaticBody3D
## Caja de cartón con relojes de un solo modelo.

const Geo = preload("res://scripts/world/geo.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const SIZE := Vector3(0.5, 0.4, 0.4)

var watch_id := ""
var count := 0
var _label: Label3D
var _vis: Node3D  # lo que se ve: rebota al caer sin mover la colisión


func setup(id: String, qty: int) -> void:
	watch_id = id
	count = qty
	add_to_group("boxes")
	_vis = Node3D.new()
	_vis.name = "Visual"
	add_child(_vis)
	var real := ModelLibrary.instance("caja_pedido", SIZE, true)
	if real:
		real.position.y = -SIZE.y / 2.0
		_vis.add_child(real)
	else:
		Geo.box_mesh(_vis, SIZE, Vector3.ZERO, Color(0.72, 0.55, 0.33))
	# Cinta del color del reloj: fina sobre la caja realista, gruesa sobre la de colores.
	if real:
		Geo.box_mesh(_vis, Vector3(SIZE.x + 0.01, 0.012, 0.09), Vector3(0, SIZE.y / 2.0 - 0.002, 0), Catalog.watch_color(id))
	else:
		Geo.box_mesh(_vis, Vector3(0.52, 0.06, 0.1), Vector3(0, 0.18, 0), Catalog.watch_color(id))
	Geo.box_shape(self, SIZE)


## Cae desde from hasta to (en arco si arc > 0) y rebota al tocar el suelo. Con via, antes
## sale en línea recta hasta ese punto (por ejemplo, por la puerta trasera del camión).
func fall_to(from: Vector3, to: Vector3, arc := 0.0, time := 0.25, via := Vector3.INF) -> void:
	position = from
	var tw := create_tween()
	if via.is_finite():
		tw.tween_property(self, "position", via, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		from = via
	if arc > 0.0:
		# Parábola: lo horizontal a velocidad constante, la altura sube y cae.
		tw.tween_method(func(t: float) -> void:
			position = from.lerp(to, t) + Vector3(0, arc * 4.0 * t * (1.0 - t), 0), 0.0, 1.0, time)
	else:
		tw.tween_property(self, "position", to, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(land)


## Rebote al caer: se aplasta, salta un poco y se asienta.
func land() -> void:
	if _vis == null:
		return
	var low := SIZE.y * 0.1  # aplastada, el fondo sigue en el suelo
	var tw := create_tween()
	tw.tween_property(_vis, "scale", Vector3(1.1, 0.8, 1.1), 0.06)
	tw.parallel().tween_property(_vis, "position:y", -low, 0.06)
	tw.tween_property(_vis, "scale", Vector3(0.96, 1.06, 0.96), 0.12).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_vis, "position:y", 0.07, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_vis, "scale", Vector3.ONE, 0.3)
	tw.parallel().tween_property(_vis, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func set_held(held: bool) -> void:
	collision_layer = 0 if held else 1


func take_one() -> String:
	if count <= 0:
		return ""
	count -= 1
	_bump()
	return watch_id


## Tironcito al sacar un reloj.
func _bump() -> void:
	if _vis == null or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(_vis, "rotation:x", 0.10, 0.07)
	tw.parallel().tween_property(_vis, "scale", Vector3(1.03, 0.94, 1.03), 0.07)
	tw.tween_property(_vis, "rotation:x", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_vis, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Caja vacía: se pliega y desaparece.
func vanish() -> void:
	remove_from_group("boxes")
	collision_layer = 0
	if not is_inside_tree():
		queue_free()
		return
	var tw := create_tween()
	tw.tween_interval(0.12)
	tw.tween_property(self, "scale", Vector3(1.05, 0.05, 1.05), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "position:y", position.y - 0.25, 0.16)
	tw.tween_callback(queue_free)


func get_prompt(player) -> String:
	if player.held_box:
		return ""
	return "E: Coger · %s x%d" % [Catalog.watch_name(watch_id), count]


func interact(player) -> void:
	player.pick_up(self)

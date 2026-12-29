extends Node3D
## Base de los cobros que se hacen sobre el propio mostrador (efectivo y tarjeta): cámara que se
## acerca, piezas 3D que se pulsan con el ratón y línea de ayuda abajo.

signal closed

const Pricing = preload("res://scripts/core/pricing.gd")

var store  # main.gd
var active := false
var stage := ""  ## solo se pueden pulsar las piezas de la fase actual
var customer = null
var till  ## la caja en la que se cobra
var total := 0

var _clicks: Array = []  ## {node, half: Vector2, call: Callable, stage, lift: bool, y: float, rise}
var _hover = null
var _cam: Camera3D
var _cam_tw: Tween
var _info: Label


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.near = 0.02
	add_child(_cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	_info = Label.new()
	_info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_info.offset_top = -92
	_info.offset_bottom = -16
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_theme_font_size_override("font_size", 22)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 8)
	layer.add_child(_info)


## Empieza a atender a `c`: la vista pasa a la cámara del mostrador.
func _begin(c, first_stage: String) -> void:
	customer = c
	till = c.till()
	total = c.price
	active = true
	stage = first_stage
	c.start_checkout()
	_cam.global_transform = store.player.camera.global_transform
	_cam.fov = store.player.camera.fov
	_cam.make_current()
	store.hud._cross.visible = false


## Devuelve la vista al jugador.
func _leave() -> void:
	active = false
	store.hud._cross.visible = true
	stage = ""
	customer = null
	_info.text = ""
	_set_hover(null)
	_tween_camera(store.player.camera.global_transform, store.player.camera.fov, 0.0, 0.35)
	_cam_tw.chain().tween_callback(store.player.camera.make_current)
	closed.emit()


## Apunta la venta y despide al cliente.
func _sell() -> void:
	store.complete_sale(customer)


## Un desplazamiento visto desde el mostrador (los clientes, hacia -X), en el mundo.
func _w(v: Vector3) -> Vector3:
	return till.global_basis * v


func _say(text: String, warning := false) -> void:
	_info.text = text
	_info.modulate = Color(1, 0.65, 0.55) if warning else Color.WHITE


# ---------- Cámara ----------

func _move_camera(eye: Vector3, at: Vector3, fov: float, delay := 0.0) -> void:
	_tween_camera(Transform3D(Basis.IDENTITY, eye).looking_at(at, Vector3.UP), fov, delay, 0.5)


func _tween_camera(xf: Transform3D, fov: float, delay: float, secs: float) -> void:
	if _cam_tw:
		_cam_tw.kill()
	_cam_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tw.tween_property(_cam, "global_transform", xf, secs).set_delay(delay)
	_cam_tw.tween_property(_cam, "fov", fov, secs).set_delay(delay)


# ---------- Ratón ----------

## Una caja que ya no está: se olvida lo suyo.
func forget(reg) -> void:
	_clicks = _clicks.filter(func(c): return not reg.is_ancestor_of(c["node"]))
	if till == reg:
		till = store.register


func _drop_clicks(of_stage: String) -> void:
	_clicks = _clicks.filter(func(c): return c["stage"] != of_stage)


## La zona pulsable que hay bajo el punto `screen` de la pantalla.
func _under(screen: Vector2):
	var from := _cam.project_ray_origin(screen)
	var dir := _cam.project_ray_normal(screen)
	var best = null
	var best_t := INF
	for c in _clicks:
		if c["stage"] != stage:
			continue
		var inv: Transform3D = c["node"].global_transform.affine_inverse()
		var o := inv * from
		var d: Vector3 = inv.basis * dir
		if absf(d.y) < 0.0001:
			continue
		var t := -o.y / d.y
		var hit := o + d * t
		# A igual altura gana la última añadida (la de encima en la bandeja).
		if t > 0.0 and t <= best_t + 0.003 and absf(hit.x) <= c["half"].x and absf(hit.z) <= c["half"].y:
			best = c
			best_t = t
	return best


func _set_hover(c) -> void:
	if _hover and _hover["lift"] and is_instance_valid(_hover["node"]):
		_hover["node"].position.y = _hover["y"]
	_hover = c
	if c and c["lift"]:
		c["node"].position.y = c["y"] + c.get("rise", 0.008)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if c else Input.CURSOR_ARROW)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		var c = _under(event.position)
		if c != _hover:
			_set_hover(c)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var c = _under(event.position)
		if c:
			c["call"].call()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		_key_pressed(event)


func _key_pressed(_event: InputEventKey) -> void:
	pass

extends Node3D
## Cobro en efectivo en el propio mostrador: el cliente tiende su dinero, lo coges, se abre
## el cajón y preparas el cambio pulsando los billetes y monedas.

signal closed

const Pricing = preload("res://scripts/core/pricing.gd")
const Geo = preload("res://scripts/world/geo.gd")
const BILL_COLORS := {500: Color(0.62, 0.68, 0.6), 1000: Color(0.86, 0.48, 0.45), 2000: Color(0.45, 0.62, 0.86),
	5000: Color(0.93, 0.66, 0.34), 10000: Color(0.47, 0.72, 0.47), 20000: Color(0.86, 0.78, 0.36), 50000: Color(0.68, 0.5, 0.76)}

var store  # main.gd
var active := false
var stage := ""  ## "recibir" o "cajon"
var customer = null
var total := 0
var paid := 0
var given := 0
var pieces: Array = []  ## piezas del cambio sobre la bandeja: {value, node}

var _clicks: Array = []  ## {node, half: Vector2, call: Callable, stage}
var _hover = null
var _money: Node3D  ## lo que tiende el cliente
var _mat: Node3D    ## bandeja del cambio y teclas
var _cam: Camera3D
var _cam_tw: Tween
var _info: Label
var _built := false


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


func open_for(c) -> void:
	_build_drawer()
	customer = c
	total = c.price
	paid = Pricing.cash_offered(total)
	_clear_given()
	active = true
	stage = "recibir"
	c.start_checkout()
	_show_money()
	_cam.global_transform = store.player.camera.global_transform
	_cam.fov = store.player.camera.fov
	_cam.make_current()
	store.hud._cross.visible = false
	var at: Vector3 = c.global_position + Vector3(0.45, 1.16, 0)
	_move_camera(at + Vector3(1.0, 0.4, -0.12), at, 48.0)
	_refresh()


## Coger el dinero del cliente: va a la caja y se abre el cajón.
func receive() -> void:
	if not active or stage != "recibir":
		return
	stage = "cajon"
	var register = store.register
	register.set_drawer(true, 1.05)
	var open_xf: Transform3D = register.drawer_open_transform()
	_drop_clicks("recibir")
	var money := _money
	_money = null
	var tw := create_tween()
	tw.tween_property(money, "global_position", open_xf * Vector3(0, 0.05, 0.08), 0.45).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(money, "scale", Vector3.ONE * 0.5, 0.45)
	tw.tween_callback(money.queue_free)
	_mat.visible = true
	var target := open_xf * Vector3(-0.03, 0, 0)
	_move_camera(target + Vector3(0.27, 0.62, 0), target, 46.0, 0.25)
	_refresh()


func close_panel() -> void:
	if not active:
		return
	if customer and is_instance_valid(customer):
		customer.cancel_checkout()
	_clear_given()
	_end()


func _end() -> void:
	active = false
	store.hud._cross.visible = true
	stage = ""
	customer = null
	if _money:
		_money.queue_free()
		_money = null
	_drop_clicks("recibir")
	_mat.visible = false
	_info.text = ""
	_set_hover(null)
	var back: Transform3D = store.player.camera.global_transform
	_tween_camera(back, store.player.camera.fov, 0.0, 0.35)
	_cam_tw.chain().tween_callback(store.player.camera.make_current)
	closed.emit()


func _move_camera(eye: Vector3, at: Vector3, fov: float, delay := 0.0) -> void:
	_tween_camera(Transform3D(Basis.IDENTITY, eye).looking_at(at, Vector3.UP), fov, delay, 0.5)


func _tween_camera(xf: Transform3D, fov: float, delay: float, secs: float) -> void:
	if _cam_tw:
		_cam_tw.kill()
	_cam_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tw.tween_property(_cam, "global_transform", xf, secs).set_delay(delay)
	_cam_tw.tween_property(_cam, "fov", fov, secs).set_delay(delay)


# ---------- Dinero del cliente ----------

func _show_money() -> void:
	_money = Node3D.new()
	add_child(_money)
	_follow_hand()
	var rest := paid
	var values: Array = Pricing.BILLS.duplicate()
	values.reverse()
	var i := 0
	for v in values:
		while rest >= v:
			var note := _bill(v, Vector2(0.17, 0.085))
			_money.add_child(note)
			# De pie y en abanico, mirando al cajero.
			note.basis = Basis(Vector3.RIGHT, deg_to_rad(8.0 - 9.0 * i)) * Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
			note.position = Vector3(0.004 * i, 0.012 * i, -0.02 * i)
			rest -= v
			i += 1
	var take := Node3D.new()
	_money.add_child(take)
	take.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI / 2)
	_clicks.append({"node": take, "half": Vector2(0.13, 0.1), "call": receive, "stage": "recibir", "lift": false})


## El dinero va en la mano del cliente mientras estira el brazo.
func _follow_hand() -> void:
	var rig = customer.get("_rig")
	var at: Vector3 = rig.hand.global_position if rig else customer.global_position + Vector3(0.4, 1.12, 0)
	_money.global_position = at + Vector3(0.09, 0.05, 0)


func _process(_delta: float) -> void:
	if active and stage == "recibir" and _money:
		_follow_hand()


# ---------- Cajón ----------

## Llena el cajón (una sola vez) con un hueco por cada billete y moneda.
func _build_drawer() -> void:
	if _built:
		return
	_built = true
	var drawer: Node3D = store.register.ensure_drawer()
	var bills := [500, 1000, 2000, 5000]
	for i in 4:
		var x := 0.121 - 0.0807 * i  # de izquierda a derecha visto desde el cajero
		var note := _bill(bills[i], Vector2(0.072, 0.15))
		drawer.add_child(note)
		note.position = Vector3(x, -0.012, 0.085)
		_add_click(note, Vector2(0.038, 0.08), _add.bind(bills[i]))
	var coins := [100, 200, 1, 2, 5, 10, 20, 50]
	var order := [1, 2, 5, 10, 20, 50, 100, 200]
	for i in 8:
		var v: int = order[i]
		var coin := _coin(v)
		drawer.add_child(coin)
		coin.position = Vector3(0.121 - 0.0807 * (i % 4), -0.012, -0.045 if i < 4 else -0.128)
		_add_click(coin, Vector2(0.036, 0.036), _add.bind(v))

	# A la derecha, la bandeja del cambio; a la izquierda, las teclas.
	_mat = Node3D.new()
	drawer.add_child(_mat)
	Geo.box_mesh(_mat, Vector3(0.2, 0.012, 0.38), Vector3(-0.275, -0.035, 0), Color(0.08, 0.25, 0.17))
	_key("ENTREGAR", Color(0.15, 0.6, 0.3), Vector3(0.235, -0.01, 0.05), _confirm_cash)
	_key("VACIAR", Color(0.7, 0.22, 0.18), Vector3(0.235, -0.01, -0.08), _clear_given)
	_mat.visible = false


func _key(text: String, color: Color, at: Vector3, on_press: Callable) -> void:
	var key := Node3D.new()
	key.position = at
	_mat.add_child(key)
	Geo.box_mesh(key, Vector3(0.11, 0.024, 0.08), Vector3(0, -0.012, 0), color)
	_text(key, text, 34, Color.WHITE)
	_add_click(key, Vector2(0.055, 0.04), on_press)


func _add_click(node: Node3D, half: Vector2, on_press: Callable) -> void:
	_clicks.append({"node": node, "half": half, "call": on_press, "stage": "cajon", "lift": true, "y": node.position.y})


func _drop_clicks(of_stage: String) -> void:
	_clicks = _clicks.filter(func(c): return c["stage"] != of_stage)


## Billete tumbado, con su valor. `s` = ancho y fondo en metros.
func _bill(value: int, s: Vector2) -> Node3D:
	var n := Node3D.new()
	var col: Color = BILL_COLORS.get(value, Color.GRAY)
	_flat_box(n, Vector3(s.x, 0.003, s.y), Vector3(0, -0.0015, 0), col)
	_flat_box(n, Vector3(s.x - 0.01, 0.001, s.y - 0.01), Vector3(0, 0, 0), col.lightened(0.25))
	var l := _text(n, _name(value), 56 if s.x < 0.1 else 64, Color(0.08, 0.08, 0.1))
	l.position.y = 0.002
	return n


func _coin(value: int) -> Node3D:
	var n := Node3D.new()
	var col := Color(0.8, 0.48, 0.3) if value <= 5 else (Color(0.9, 0.74, 0.3) if value <= 100 else Color(0.82, 0.83, 0.86))
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.024 + 0.010 * clampf(log(value) / log(200.0), 0.0, 1.0)
	cm.bottom_radius = cm.top_radius
	cm.height = 0.008
	m.mesh = cm
	m.position.y = -0.004
	m.material_override = _flat(col)
	n.add_child(m)
	var l := _text(n, _name(value), 36, Color(0.08, 0.08, 0.08))
	l.position.y = 0.002
	return n


func _name(value: int) -> String:
	return "%d €" % (value / 100) if value >= 100 else "%d c" % value


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _flat_box(parent: Node3D, s: Vector3, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	m.mesh = b
	m.position = at
	m.material_override = _flat(color)
	parent.add_child(m)


## Texto tumbado que se lee desde el lado del cajero.
func _text(parent: Node3D, text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0004
	l.modulate = color
	l.outline_size = 0
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.rotation = Vector3(-PI / 2, PI, 0)
	parent.add_child(l)
	return l


# ---------- Cambio ----------

func _add(cents: int) -> void:
	if stage != "cajon":
		return
	given += cents
	var node := _bill(cents, Vector2(0.075, 0.13)) if cents >= 500 else _coin(cents)
	_mat.add_child(node)
	var p := {"value": cents, "node": node}
	pieces.append(p)
	# Sale de su hueco y vuela a la bandeja.
	var n := pieces.size() - 1
	node.position = Vector3(0, 0.02, 0)
	var spot := Vector3(-0.235 - 0.075 * (n % 2), -0.022 + 0.0012 * n, 0.13 - 0.05 * ((n / 2) % 6))
	create_tween().tween_property(node, "position", spot, 0.22).set_trans(Tween.TRANS_SINE)
	_add_click(node, Vector2(0.037, 0.04), _remove.bind(p))
	_clicks[-1]["y"] = spot.y
	_refresh()


func _remove(p: Dictionary) -> void:
	if not pieces.has(p):
		return
	pieces.erase(p)
	given -= p["value"]
	_forget(p["node"])
	_refresh()


func _forget(node: Node3D) -> void:
	_clicks = _clicks.filter(func(c): return c["node"] != node)
	_hover = null
	node.queue_free()


func _clear_given() -> void:
	for p in pieces.duplicate():
		_remove(p)
	given = 0


func _confirm_cash() -> void:
	if not active or stage != "cajon":
		return
	var due := Pricing.change_due(paid, total)
	if given != due:
		_refresh("Falta cambio: %s" % Pricing.format_money(due - given) if given < due else "Estás dando de más: %s" % Pricing.format_money(given - due))
		return
	var c = customer
	var w: WatchInstance = c.carrying_used
	GameState.record_sale(c.carrying_id, total)
	if w and Authenticity.complaint_roll(w, total, randf()):
		GameState.complaints.append({"name": w.display_name(), "price": total})
	_clear_given()
	c.finish_checkout()
	_end()


func _refresh(warning := "") -> void:
	if not active:
		return
	var due := Pricing.change_due(paid, total)
	if stage == "recibir":
		_info.text = "%s · Total %s\nHaz clic en el dinero del cliente para cogerlo   (Esc: cancelar)" % [customer.carrying_name(), Pricing.format_money(total)]
	else:
		_info.text = "Total %s   ·   Recibido %s   ·   Cambio %s   ·   Preparado %s" % [Pricing.format_money(total),
			Pricing.format_money(paid), Pricing.format_money(due), Pricing.format_money(given)]
		_info.text += "\n" + (warning if warning != "" else "Clic en el cajón para sacar · clic en la bandeja para devolver · Enter: entregar")
	_info.modulate = Color(1, 0.65, 0.55) if warning != "" else Color.WHITE


# ---------- Ratón ----------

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
		c["node"].position.y = c["y"] + 0.008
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
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_confirm_cash()
		elif event.keycode == KEY_BACKSPACE:
			_clear_given()
		elif event.keycode == KEY_E and stage == "recibir":
			receive()

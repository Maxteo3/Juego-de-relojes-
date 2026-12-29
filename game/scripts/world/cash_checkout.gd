extends "res://scripts/world/counter_view.gd"
## Cobro en efectivo en el propio mostrador: el cliente tiende su dinero, lo coges, se abre
## el cajón y preparas el cambio pulsando los billetes y monedas.

const Geo = preload("res://scripts/world/geo.gd")
const Banknote = preload("res://scripts/world/banknote.gd")
const Coin = preload("res://scripts/world/coin.gd")

## Fases (`stage`): "recibir" y "cajon".
var paid := 0
var given := 0
var pieces: Array = []  ## piezas del cambio sobre la bandeja: {value, node}

var _money: Node3D  ## lo que tiende el cliente
var _mat: Node3D    ## bandeja del cambio y teclas
var _built := {}    ## caja -> su bandeja


func forget(reg) -> void:
	super(reg)
	_built.erase(reg)
	_mat = _built.get(store.register)


func open_for(c) -> void:
	_begin(c, "recibir")
	_build_drawer()
	paid = Pricing.cash_offered(total)
	_clear_given()
	_show_money()
	var at: Vector3 = c.global_position + _w(Vector3(0.45, 1.16, 0))
	_move_camera(at + _w(Vector3(1.0, 0.4, -0.12)), at, 48.0)
	_refresh()


## Coger el dinero del cliente: va a la caja y se abre el cajón.
func receive() -> void:
	if not active or stage != "recibir":
		return
	stage = "cajon"
	var register = till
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
	_move_camera(target + _w(Vector3(0.27, 0.62, 0)), target, 46.0, 0.25)
	_refresh()


func close_panel() -> void:
	if not active:
		return
	if customer and is_instance_valid(customer):
		customer.cancel_checkout()
	_clear_given()
	_end()


func _end() -> void:
	if _money:
		_money.queue_free()
		_money = null
	_drop_clicks("recibir")
	_mat.visible = false
	_leave()


# ---------- Dinero del cliente ----------

func _show_money() -> void:
	_money = Node3D.new()
	add_child(_money)
	_money.global_basis = till.global_basis
	_follow_hand()
	var rest := paid
	var values: Array = Pricing.BILLS.duplicate()
	values.reverse()
	var i := 0
	for v in values:
		while rest >= v:
			var note := Banknote.build(v, false, 1, 0.007)
			_money.add_child(note)
			# De pie y en abanico, mirando al cajero.
			note.basis = Basis(Vector3.RIGHT, deg_to_rad(8.0 - 9.0 * i)) * Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
			note.scale = Vector3.ONE * 1.2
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
	var at: Vector3 = rig.hand.global_position if rig else customer.global_position + _w(Vector3(0.4, 1.12, 0))
	_money.global_position = at + _w(Vector3(0.09, 0.085, 0))


func _process(_delta: float) -> void:
	if active and stage == "recibir" and _money:
		_follow_hand()


# ---------- Cajón ----------

## Llena el cajón de esta caja (una sola vez) con un hueco por cada billete y moneda.
func _build_drawer() -> void:
	if _built.has(till):
		_mat = _built[till]
		return
	var drawer: Node3D = till.ensure_drawer()
	var bills := [500, 1000, 2000, 5000]
	for i in 4:
		var x := 0.121 - 0.0807 * i  # de izquierda a derecha visto desde el cajero
		var note := Banknote.build(bills[i], true, 7, 0.003)
		drawer.add_child(note)
		note.position = Vector3(x, -0.012, 0.085)
		_add_click(note, Vector2(0.038, 0.08), _add.bind(bills[i]))
	var coins := [100, 200, 1, 2, 5, 10, 20, 50]
	var order := [1, 2, 5, 10, 20, 50, 100, 200]
	for i in 8:
		var v: int = order[i]
		var coin := Coin.build(v, 4)
		drawer.add_child(coin)
		coin.position = Vector3(0.121 - 0.0807 * (i % 4), -0.012, -0.045 if i < 4 else -0.128)
		_add_click(coin, Vector2(0.036, 0.036), _add.bind(v))

	# A la derecha, la bandeja del cambio; a la izquierda, las teclas.
	_mat = Node3D.new()
	drawer.add_child(_mat)
	_built[till] = _mat
	Geo.box_mesh(_mat, Vector3(0.2, 0.012, 0.38), Vector3(-0.275, -0.035, 0), Color(0.08, 0.25, 0.17))
	_key("ENTREGAR", Color(0.15, 0.6, 0.3), Vector3(0.235, -0.01, 0.05), _confirm_cash)
	_key("VACIAR", Color(0.7, 0.22, 0.18), Vector3(0.235, -0.01, -0.08), _clear_given)
	_mat.visible = false


func _key(text: String, color: Color, at: Vector3, on_press: Callable) -> void:
	var key := Node3D.new()
	key.position = at
	_mat.add_child(key)
	Geo.box_mesh(key, Vector3(0.11, 0.024, 0.08), Vector3(0, -0.012, 0), color)
	_text(key, text, 34, Color.WHITE).position.y = 0.002
	_add_click(key, Vector2(0.055, 0.04), on_press)


func _add_click(node: Node3D, half: Vector2, on_press: Callable) -> void:
	_clicks.append({"node": node, "half": half, "call": on_press, "stage": "cajon", "lift": true, "y": node.position.y})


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
	var node := Banknote.build(cents, true, 1, 0.0006) if cents >= 500 else Coin.build(cents)
	_mat.add_child(node)
	var p := {"value": cents, "node": node}
	pieces.append(p)
	# Sale de su hueco y vuela a la bandeja.
	var n := pieces.size() - 1
	node.position = Vector3(0, 0.02, 0)
	var spot := Vector3(-0.235 - 0.075 * (n % 2), -0.022 + 0.002 * n, 0.13 - 0.05 * ((n / 2) % 6))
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
	_clear_given()
	_sell()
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


func _key_pressed(event: InputEventKey) -> void:
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_confirm_cash()
	elif event.keycode == KEY_BACKSPACE:
		_clear_given()
	elif event.keycode == KEY_E and stage == "recibir":
		receive()

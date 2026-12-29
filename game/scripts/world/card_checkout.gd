extends "res://scripts/world/counter_view.gd"
## Cobro con tarjeta: escribes el importe en el posnet, se lo acercas al cliente, apoya la tarjeta
## y sale el ticket. Entre venta y venta el posnet descansa en el mostrador.
## Fases (`stage`): "importe" y "cobrando" (ya no se puede cancelar).

const Terminal = preload("res://scripts/world/card_terminal.gd")
const MAX_CENTS := 99999999
const CARD_HELD := Vector3(0.075, 0.04, 0)
const CARD_COLORS := [Color(0.12, 0.2, 0.5), Color(0.55, 0.12, 0.2), Color(0.1, 0.1, 0.12), Color(0.1, 0.42, 0.35), Color(0.75, 0.6, 0.3)]

var typed := 0  ## céntimos escritos: las cifras entran por la derecha, como en los de verdad
var terminal
var _terminals := {}  ## caja -> su posnet
var _card: Node3D
var _card_at := CARD_HELD  ## dónde va la tarjeta respecto a la mano
var _flow: Tween
var _move: Tween


## Deja un posnet apoyado en el mostrador `reg` (lo llama main.gd al montar la caja).
func place_terminal(reg) -> void:
	till = reg
	terminal = Terminal.new()
	reg.add_child(terminal)
	_terminals[reg] = terminal
	terminal.global_transform = _rest()
	for id: String in terminal.keys:
		var key: Node3D = terminal.keys[id]
		_clicks.append({"node": key, "half": Vector2(0.0155, 0.0085), "call": press.bind(id), "stage": "importe",
			"lift": true, "y": key.position.y, "rise": 0.0012})


## Inclinado `tilt` grados hacia el cajero, que mira al cliente.
func _facing(at: Vector3, tilt: float) -> Transform3D:
	return Transform3D(till.global_basis * Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, deg_to_rad(tilt)), at)


func _rest() -> Transform3D:
	return _facing(till.global_transform * Vector3(0.18, till.top + 0.046, 0.0), 6.0)


func forget(reg) -> void:
	super(reg)
	_terminals.erase(reg)
	terminal = _terminals[store.register]


func open_for(c) -> void:
	_begin(c, "importe")
	terminal = _terminals[till]
	typed = 0
	terminal.reset()
	_show_card()
	var at: Vector3 = c.global_position + _w(Vector3(0.95, 1.3, 0.0))
	var held := _facing(at, 58.0)
	_move_terminal(held, 0.45)
	_move_camera(at + held.basis.y * 0.34 + Vector3(0, 0.03, 0), at + Vector3(0, 0.02, 0), 46.0)
	_refresh()


func close_panel() -> void:
	if not active or stage != "importe":
		return
	if customer and is_instance_valid(customer):
		customer.cancel_checkout()
	_end()


func _end() -> void:
	if _flow:
		_flow.kill()
	if _card:
		_card.queue_free()
		_card = null
	terminal.reset()
	_move_terminal(_rest(), 0.4)
	_leave()


func _move_terminal(to: Transform3D, secs: float) -> void:
	if _move:
		_move.kill()
	_move = create_tween()
	_move.tween_property(terminal, "global_transform", to, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------- Teclado ----------

func press(id: String) -> void:
	if not active or stage != "importe":
		return
	terminal.press(id)
	match id:
		"ok":
			confirm()
			return
		"cancelar":
			close_panel()
			return
		"borrar":
			typed /= 10
		"limpiar":
			typed = 0
		_:
			for digit in id:
				if typed * 10 <= MAX_CENTS:
					typed = typed * 10 + int(digit)
	_refresh()


func _key_pressed(event: InputEventKey) -> void:
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		press("ok")
	elif event.keycode == KEY_BACKSPACE:
		press("borrar")
	elif event.keycode == KEY_DELETE:
		press("limpiar")
	elif event.unicode >= 48 and event.unicode <= 57:
		press(String.chr(event.unicode))


func _refresh() -> void:
	terminal.show_screen("IMPORTE", Pricing.format_money(typed), "OK para cobrar")
	_say("%s · Total %s\nEscribe el importe en el posnet y pulsa OK   (Esc: cancelar)" % [customer.carrying_name(), Pricing.format_money(total)])


func confirm() -> void:
	if not active or stage != "importe":
		return
	if typed != total:
		terminal.show_screen("IMPORTE INCORRECTO", Pricing.format_money(typed), "Corrige y pulsa OK", terminal.BAD)
		_say("El importe no coincide: hay que cobrar %s y escribiste %s" % [Pricing.format_money(total), Pricing.format_money(typed)], true)
		return
	_charge()


# ---------- Pago ----------

func _charge() -> void:
	stage = "cobrando"
	_set_hover(null)
	_say("Cobrando %s con tarjeta…" % Pricing.format_money(total))
	terminal.show_screen("ACERQUE LA TARJETA", Pricing.format_money(total), ")))")
	# El posnet va hasta la mano del cliente: la tarjeta queda sobre lo de arriba, sin tapar la pantalla.
	var to := _facing(_hand() + _w(CARD_HELD), 28.0)
	to.origin += to.basis.z * 0.125 - to.basis.y * 0.028
	var up := maxf(0.0, till.top + 0.1 - to.origin.y)  # que no se hunda en el mostrador
	to.origin.y += up
	_move_terminal(to, 0.5)
	_move_camera(to.origin + _w(Vector3(0.3, 0.4, -0.04)), to.origin + _w(Vector3(-0.05, 0.02, 0)), 46.0)
	create_tween().tween_property(self, "_card_at", CARD_HELD + Vector3(0, up, 0), 0.5)
	_flow = create_tween()
	_flow.tween_interval(1.0)
	for dots in ["·", "· ·", "· · ·"]:
		_flow.tween_callback(terminal.show_screen.bind("PROCESANDO", Pricing.format_money(total), dots))
		_flow.tween_interval(0.28)
	_flow.tween_callback(func():
		terminal.show_screen("APROBADO", Pricing.format_money(total), "Retire la tarjeta", terminal.GOOD)
		terminal.print_ticket(customer.carrying_name(), total, 0.5)
		# La tarjeta se retira y el posnet vuelve un poco, para que se vean la pantalla y el ticket.
		create_tween().tween_property(self, "_card_at", Vector3(0.02, 0.05, 0.03), 0.35)
		_move_terminal(_facing(to.origin + _w(Vector3(0.09, 0.05, 0)), 45.0), 0.35)
		_say("Pago aprobado: %s" % Pricing.format_money(total)))
	_flow.tween_interval(1.4)
	_flow.tween_callback(finish)


## Pago aprobado: se apunta la venta y el cliente se va.
func finish() -> void:
	if not active or stage != "cobrando":
		return
	if customer and is_instance_valid(customer):
		_sell()
	_end()


## La tarjeta va en la mano del cliente.
func _show_card() -> void:
	_card_at = CARD_HELD
	_card = Node3D.new()
	add_child(_card)
	var k := ShapeKit.new()
	k.slab("pintura", ShapeKit.rounded(0.1, 0.064, 0.006), 0.0014, Vector3.ZERO, CARD_COLORS.pick_random())
	k.rbox("metal", Vector3(0.014, 0.001, 0.011), Vector3(-0.03, 0.0016, -0.004), Color(0.9, 0.72, 0.35), 0.0004)
	for i in 4:
		k.box("luz", Vector3(0.015, 0.0003, 0.003), Vector3(-0.031 + 0.0205 * i, 0.0016, 0.013), Color(0.9, 0.9, 0.92))
	for i in 2:
		k.turn("luz", [[0.008, 0.0], [0.0, 0.0]], Vector3(0.03 + 0.009 * i, 0.0016 + 0.0002 * i, 0.021), Vector3.UP, [Color(0.95, 0.5, 0.2), Color(0.95, 0.8, 0.3)][i], 20)
	k.build(_card)
	_follow_hand()


func _hand() -> Vector3:
	var rig = customer.get("_rig")
	return rig.hand.global_position if rig else customer.global_position + _w(Vector3(0.4, 1.12, 0))


func _follow_hand() -> void:
	_card.global_transform = _facing(_hand() + _w(_card_at), 40.0 if stage == "importe" else 28.0)


func _process(_delta: float) -> void:
	if active and _card and is_instance_valid(customer):
		_follow_hand()

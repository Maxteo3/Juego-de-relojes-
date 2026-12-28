extends "res://scripts/ui/panel_base.gd"
## Un particular quiere venderte un reloj. Puedes comprobarlo, regatear, comprar o rechazar.
## Ojo: puede ser una réplica. Sin buenas herramientas no siempre se nota.

const Pricing = preload("res://scripts/core/pricing.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const MAX_COUNTERS := 3

## Llevar el reloj al puesto de autenticidad (la ventana se esconde y vuelve con resume()).
signal to_station(w: WatchInstance)

var customer = null
var preview  ## el reloj que ofrece, en 3D
var _info: Label
var _auth: Label
var _reply: Label
var _offer_spin: SpinBox
var _buy_btn: Button
var _check_btn: Button
var _station_btn: Button
var _counter_btn: Button
var _checked_now := false


func _ready() -> void:
	build("Un cliente quiere venderte un reloj", Vector2(780, 520))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	body.add_child(top)
	var frame := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.17, 0.19, 0.24)
	back.set_corner_radius_all(8)
	frame.add_theme_stylebox_override("panel", back)
	top.add_child(frame)
	preview = Preview.new()
	preview.spin = true
	preview.setup(Vector2(270, 230))
	frame.add_child(preview)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_theme_constant_override("separation", 10)
	top.add_child(facts)
	_info = label(facts, "", 18)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_auth = label(facts, "", 16)
	_auth.autowrap_mode = TextServer.AUTOWRAP_WORD
	_check_btn = Button.new()
	_check_btn.pressed.connect(check)
	var look := HBoxContainer.new()
	look.add_theme_constant_override("separation", 10)
	body.add_child(look)
	look.add_child(_check_btn)
	_station_btn = Button.new()
	_station_btn.text = "Llevarlo al puesto de autenticidad"
	_station_btn.pressed.connect(examine)
	look.add_child(_station_btn)
	body.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	label(row, "Tu oferta (€):", 16)
	_offer_spin = SpinBox.new()
	_offer_spin.min_value = 1
	_offer_spin.max_value = 99999
	_offer_spin.step = 1
	_offer_spin.custom_minimum_size = Vector2(120, 0)
	row.add_child(_offer_spin)
	_counter_btn = Button.new()
	_counter_btn.text = "Contraofertar"
	_counter_btn.pressed.connect(_on_counter_pressed)
	row.add_child(_counter_btn)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	body.add_child(actions)
	_buy_btn = Button.new()
	_buy_btn.pressed.connect(buy)
	actions.add_child(_buy_btn)
	var reject := Button.new()
	reject.text = "No me interesa"
	reject.pressed.connect(reject_offer)
	actions.add_child(reject)
	_reply = label(body, "", 17)
	_reply.autowrap_mode = TextServer.AUTOWRAP_WORD
	_reply.modulate = Color(1, 0.9, 0.6)


func open_for(c) -> void:
	customer = c
	_checked_now = false
	_reply.text = "\"Hola, ¿le interesa este reloj? Era de mi abuelo.\""
	c.start_checkout()
	var asking: int = c.offer["asking"]
	_offer_spin.value = roundi(asking * 0.75 / 100.0)
	preview.show_watch(watch().model_key())
	_refresh()
	open_panel()


func close_panel() -> void:
	if visible and customer and is_instance_valid(customer):
		customer.cancel_checkout()
	customer = null
	super.close_panel()


func watch() -> WatchInstance:
	return customer.offer["watch"]


func _refresh() -> void:
	var w := watch()
	var asking: int = customer.offer["asking"]
	_info.text = "%s · %s\nEstado aparente: %s · %s\nValor estimado%s: %s\nPide: %s" % [
		w.display_name(), Rarity.name_of(w.model.id), _grade(w), "funciona" if w.is_running() else "no funciona", "" if w.auth_detected else " si es original",
		Pricing.format_money(Valuation.estimate(w)), Pricing.format_money(asking)]
	_check_btn.text = "Mirarlo con la lupa"
	var station := GameState.has_auth_station()
	_station_btn.disabled = not station or w.auth_detected
	_station_btn.tooltip_text = "" if station else "Compra el puesto de autenticidad (nivel 3) en el ordenador, Muebles y equipo."
	_check_btn.disabled = _checked_now
	_auth.text = "Autenticidad: " + Authenticity.status_text(w)
	_auth.modulate = Color(1, 0.5, 0.4) if w.auth_detected else Color(1, 1, 1, 0.85)
	_buy_btn.text = "Comprar por %s" % Pricing.format_money(asking)
	var full := GameState.safe_free() <= 0
	_buy_btn.disabled = GameState.money < asking or full
	_buy_btn.tooltip_text = GameState.SAFE_FULL if full else ""
	var left := MAX_COUNTERS - int(customer.offer["counters"])
	_counter_btn.disabled = left <= 0
	_counter_btn.text = "Contraofertar (%d)" % left


func _grade(w: WatchInstance) -> String:
	var q := w.average_quality(true)
	if q > 0.85:
		return "muy bueno"
	if q > 0.65:
		return "bueno"
	if q > 0.4:
		return "regular"
	return "malo"


func check() -> void:
	if customer == null:
		return
	var w := watch()
	var r := Authenticity.check(w, 1)
	_checked_now = true
	if r["detected"]:
		if r["new"]:
			GameState.add_xp(GameState.XP_DETECT_REPLICA)
		_caught(r["text"])
	else:
		_reply.text = r["text"]
	_refresh()


## Descubierta la copia, el vendedor baja el precio a lo que vale.
func _caught(text: String) -> void:
	var real := Valuation.estimate(watch(), 50.0, false)
	customer.offer["asking"] = max(500, int(round(real * 0.9 / 500.0)) * 500)
	_reply.text = "%s\n\"Eh... bueno, igual no es original. Se lo dejo en %s.\"" % [text, Pricing.format_money(customer.offer["asking"])]


func examine() -> void:
	if customer and GameState.has_auth_station():
		visible = false
		to_station.emit(watch())


## Vuelve del puesto con el veredicto: "original", "copia", "error" (era original) o "" (sin decidir).
func resume(result: String, text: String) -> void:
	if customer == null or not is_instance_valid(customer):
		return
	if result == "error":
		_finish(false, "\"¿Una copia? ¡Es original! Me lo llevo a otra tienda.\"")
		return
	if result == "copia":
		_caught(text)
	elif result == "original":
		_reply.text = "Según tus pruebas, es original. Tú decides."
	_refresh()
	open_panel()


func _on_counter_pressed() -> void:
	counter(roundi(_offer_spin.value * 100.0))


## Devuelve true si el vendedor acepta (y se cierra la compra).
func counter(cents: int) -> bool:
	if customer == null:
		return false
	if GameState.safe_free() <= 0:
		_reply.text = GameState.SAFE_FULL
		return false
	var asking: int = customer.offer["asking"]
	if cents >= asking:
		return buy()
	customer.offer["counters"] += 1
	if randf() < SellerFactory.accept_chance(cents, asking):
		customer.offer["asking"] = cents
		return buy()
	if customer.offer["counters"] >= MAX_COUNTERS:
		_finish(false, "\"Así no hay trato. Adiós.\"")
		return false
	var new_ask: int = max(cents + 100, asking - int((asking - cents) * 0.25 / 100.0) * 100)
	customer.offer["asking"] = new_ask
	_reply.text = "\"Muy poco. Como mucho %s.\"" % Pricing.format_money(new_ask)
	_refresh()
	return false


func buy() -> bool:
	if customer == null:
		return false
	if GameState.safe_free() <= 0:
		_reply.text = GameState.SAFE_FULL
		return false
	var asking: int = customer.offer["asking"]
	if not GameState.spend(asking):
		_reply.text = "No tienes dinero suficiente."
		return false
	var w := watch()
	w.list_price = max(asking + 500, Valuation.estimate(w))
	GameState.add_used_watch(w)
	GameState.add_xp(GameState.XP_BUY_FROM_SELLER)
	_finish(true, "¡Trato hecho!")
	return true


func reject_offer() -> void:
	if customer:
		_finish(false, "Vaya, otra vez será.")


func _finish(sold: bool, text: String) -> void:
	var c = customer
	customer = null
	visible = false
	c.finish_seller(sold, text)
	closed.emit()

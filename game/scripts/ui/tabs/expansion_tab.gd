extends HBoxContainer
## Pantalla "Ampliación": maqueta 3D de tu tienda. Eliges una ampliación (o el almacén o la oficina), ves
## cómo quedaría y la compras.

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const StoreModel = preload("res://scripts/ui/store_model.gd")
const OK := Color(0.55, 0.95, 0.65)
const WAIT := Color(1, 0.75, 0.45)

signal message(text: String)
signal expansion_bought
signal room_bought(id: String)

var sel := ""  ## "e0" salón inicial, "e1".."e3" ampliaciones, "storage" u "office"
var model
var action: Button
var _chips := {}
var _title: Label
var _state: Label
var _desc: Label
var _m2: Label
var _m2_bar: ProgressBar
var _level: Label
var _level_bar: ProgressBar
var _cost: Label
var _cost_bar: ProgressBar
var _needs: VBoxContainer
var _shown_m2 := 0.0
var _tw: Tween
var _pulse: Tween
var _sfx := Sfx.new()


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	add_child(_sfx)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	left.add_child(frame)
	model = StoreModel.new()
	model.custom_minimum_size = Vector2(660, 330)
	model.picked.connect(pick)
	frame.add_child(model)
	var hint := Kit.label(frame, "  Arrastra para girar · Clic en una parte para elegirla", 13, Color(1, 1, 1, 0.6))
	hint.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Línea de obra: cada paso es un botón.
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	left.add_child(line)
	var group := ButtonGroup.new()
	for id in ["e0", "e1", "e2", "storage", "office", "e3"]:
		var b := Kit.button(line, "", pick.bind(id))
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 52
		b.add_theme_font_size_override("font_size", 14)
		_chips[id] = b
	var card := Kit.card(self, Color(0.13, 0.15, 0.2))
	card.custom_minimum_size.x = 350
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	_title = Kit.label(v, "", 25)
	_state = Kit.label(v, "", 15)
	_desc = Kit.label(v, "", 16, Color(1, 1, 1, 0.8))
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_m2 = Kit.label(v, "", 19, Color(0.65, 0.85, 1.0))
	_m2_bar = _bar(v, Color(0.3, 0.65, 1.0))
	_m2_bar.max_value = float(Furn.EXPANSIONS[-1]["m2"])
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	_needs = VBoxContainer.new()
	_needs.add_theme_constant_override("separation", 5)
	v.add_child(_needs)
	_level = Kit.label(_needs, "", 15)
	_level_bar = _bar(_needs, OK)
	_cost = Kit.label(_needs, "", 15)
	_cost_bar = _bar(_needs, Color(0.95, 0.78, 0.3))
	action = Kit.button(v, "", buy)
	action.custom_minimum_size.y = 50
	action.add_theme_font_size_override("font_size", 19)
	action.resized.connect(func() -> void: action.pivot_offset = action.size / 2.0)


func _bar(parent: Node, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = 9
	for e in [["background", Color(1, 1, 1, 0.1)], ["fill", color]]:
		var s := StyleBoxFlat.new()
		s.bg_color = e[1]
		s.set_corner_radius_all(4)
		b.add_theme_stylebox_override(e[0], s)
	parent.add_child(b)
	return b


## Lo próximo que se puede comprar.
func _next() -> String:
	for id: String in ["e1", "e2", "storage", "office", "e3"]:
		if not _owned(id):
			return id
	return "e3"


func _owned(id: String) -> bool:
	return GameState.has_room(id) if id == "storage" or id == "office" else GameState.expansion >= int(id.substr(1))


func _error(id: String) -> String:
	if id == "storage" or id == "office":
		return GameState.room_error(id)
	return GameState.expansion_error() if int(id.substr(1)) == GameState.expansion + 1 else "Primero compra la %s" % Furn.EXPANSIONS[int(id.substr(1)) - 2]["name"]


func _def(id: String) -> Dictionary:
	return Furn.get_room(id) if id == "storage" or id == "office" else Furn.EXPANSIONS[int(id.substr(1)) - 1]


func pick(id: String) -> void:
	sel = id
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if sel == "":
		sel = _next()
	model.sync()
	var stage: int = maxi(GameState.expansion, Furn.ROOMS_FROM) if sel == "storage" or sel == "office" else maxi(GameState.expansion, int(sel.substr(1)))
	model.show_expansion(stage)
	model.select(sel)
	for id: String in _chips:
		var b: Button = _chips[id]
		var name_t: String = "Inicio" if id == "e0" else _def(id)["name"]
		var mine := id == "e0" or _owned(id)
		b.text = "%s\n%s" % [name_t, "✔ Tuya" if mine else "Nivel %d" % int(_def(id)["level"])]
		b.set_pressed_no_signal(id == sel)
		b.modulate = Color(0.75, 1, 0.8) if mine else (Color.WHITE if GameState.level() >= int(_def(id)["level"]) else Color(1, 1, 1, 0.6))
	_details()


func _details() -> void:
	var first := sel == "e0"
	var mine := first or _owned(sel)
	_title.text = "Salón inicial" if first else _def(sel)["name"]
	_desc.text = "Donde empezó todo: el mostrador y las primeras vitrinas." if first else _def(sel)["desc"]
	_state.text = "✔ Ya es tuya" if mine else ("Disponible" if _error(sel) == "" else _error(sel))
	_state.modulate = OK if mine or _error(sel) == "" else WAIT
	var room := sel == "storage" or sel == "office"
	_m2.visible = not room
	_m2_bar.visible = not room
	if not room:
		var goal := float(Furn.START_M2 if first else _def(sel)["m2"])
		if _tw:
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(x: float) -> void:
			_shown_m2 = x
			_m2.text = "Salón de %d m²%s" % [roundi(x), "" if mine else "  (+%d)" % roundi(goal - _now_m2())]
			_m2_bar.value = x, _shown_m2, goal, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_needs.visible = not mine
	action.visible = not mine
	if _pulse:
		_pulse.kill()
		action.scale = Vector2.ONE
	if mine:
		return
	var lv := int(_def(sel)["level"])
	var cost := int(_def(sel)["cost"])
	_level.text = "%s Nivel %d de %d" % ["✔" if GameState.level() >= lv else "•", mini(GameState.level(), lv), lv]
	_level.modulate = OK if GameState.level() >= lv else WAIT
	_level_bar.max_value = float(GameState.LEVEL_XP[lv - 1])
	_level_bar.value = float(GameState.xp)
	_cost.text = "%s %s de %s" % ["✔" if GameState.money >= cost else "•", Pricing.format_money(mini(GameState.money, cost)), Pricing.format_money(cost)]
	_cost.modulate = OK if GameState.money >= cost else WAIT
	_cost_bar.max_value = float(cost)
	_cost_bar.value = float(mini(GameState.money, cost))
	action.disabled = _error(sel) != ""
	action.text = "%s por %s" % ["Desbloquear" if room else "Construir", Pricing.format_money(cost)]
	if not action.disabled:  # late cuando se puede comprar
		_pulse = create_tween().set_loops()
		_pulse.tween_property(action, "scale", Vector2.ONE * 1.025, 0.5).set_trans(Tween.TRANS_SINE)
		_pulse.tween_property(action, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)


func _now_m2() -> int:
	return Furn.START_M2 if GameState.expansion == 0 else int(Furn.EXPANSIONS[GameState.expansion - 1]["m2"])


## Compra lo elegido.
func buy() -> void:
	if sel == "e0" or _owned(sel):
		return
	if _error(sel) != "":
		message.emit(_error(sel))
		return
	if sel == "storage" or sel == "office":
		if not GameState.buy_room(sel):
			return
		room_bought.emit(sel)
	else:
		if not GameState.buy_expansion():
			return
		message.emit("¡Tienda ampliada! " + ("Aparecieron las puertas del almacén y de la oficina." if GameState.expansion == Furn.ROOMS_FROM else "Tienes más espacio al fondo."))
		expansion_bought.emit()
	_sfx.play_sfx("reveal")
	refresh()
	model.celebrate(sel)


## Compra la siguiente ampliación.
func _buy() -> void:
	sel = "e%d" % mini(GameState.expansion + 1, Furn.EXPANSIONS.size())
	buy()

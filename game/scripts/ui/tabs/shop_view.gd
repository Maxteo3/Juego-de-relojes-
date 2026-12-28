extends HBoxContainer
## Base de las tiendas: filtros, rejilla de tarjetas y ficha del artículo elegido.
## Las pestañas heredan y rellenan _items(), _card_info(), _fill_preview() y _fill_detail().

const Kit = preload("res://scripts/ui/ui_kit.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const Pricing = preload("res://scripts/core/pricing.gd")

signal message(text: String)

var selected := ""
var category := "Todo"
var only_available := false
var cards: Dictionary = {}  ## id -> {panel, item, line, picture}
var _grid: HFlowContainer
var _detail: VBoxContainer
var _preview
var _chips: HBoxContainer
var _footer: VBoxContainer
var _to_fill: Array = []  ## [vista, artículo] sin dibujar todavía


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(left)
	_chips = HBoxContainer.new()
	left.add_child(_chips)
	var group := ButtonGroup.new()
	for c in ["Todo"] + _categories():
		var chip := Kit.button(_chips, c, _set_category.bind(c))
		chip.toggle_mode = true
		chip.button_group = group
		chip.button_pressed = c == category
	var avail := CheckBox.new()
	avail.text = "Solo disponibles"
	avail.focus_mode = Control.FOCUS_NONE
	avail.toggled.connect(func(on: bool): only_available = on; refresh())
	_chips.add_child(avail)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	_footer = VBoxContainer.new()
	left.add_child(_footer)

	var side := Kit.card(self, Color(0.14, 0.15, 0.19))
	side.custom_minimum_size = Vector2(330, 0)
	var col := VBoxContainer.new()
	side.add_child(col)
	_preview = Preview.new()
	_preview.spin = true
	_preview.setup(Vector2(300, 170))
	col.add_child(_preview)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	col.add_child(_detail)

	for item in _items():
		_make_card(item)


## Las imágenes se montan al ver la tienda por primera vez, una por fotograma: hacerlas todas al
## abrir el juego tardaba segundos.
func _process(_delta: float) -> void:
	if _to_fill.is_empty():
		set_process(false)
	elif is_visible_in_tree():
		var e: Array = _to_fill.pop_front()
		_fill_preview(e[0], e[1])


func _make_card(item: Dictionary) -> void:
	var id: String = item["id"]
	var panel := Kit.card(_grid, Color(0.15, 0.16, 0.2))
	panel.custom_minimum_size = Vector2(170, 0)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	_card_picture(v, item)
	var picture: Control = v.get_child(0)
	var name_l := Kit.label(v, item["name"], 15)
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.custom_minimum_size = Vector2(146, 0)
	var line := Kit.label(v, "", 13)
	panel.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			select(id))
	panel.mouse_entered.connect(_hover.bind(panel, true))
	panel.mouse_exited.connect(_hover.bind(panel, false))
	cards[id] = {"panel": panel, "item": item, "line": line, "picture": picture}


func _hover(panel: Control, on: bool) -> void:
	panel.pivot_offset = panel.size / 2.0
	create_tween().tween_property(panel, "scale", Vector2.ONE * (1.04 if on else 1.0), 0.1)


func _set_category(c: String) -> void:
	category = c
	refresh()


func select(id: String) -> void:
	selected = id
	_fill_preview(_preview, cards[id]["item"])
	refresh()


## Elige un artículo desde fuera, quitando los filtros que podrían esconderlo.
func show_item(id: String) -> void:
	category = "Todo"
	only_available = false
	(_chips.get_child(0) as BaseButton).set_pressed_no_signal(true)
	(_chips.get_child(-1) as BaseButton).set_pressed_no_signal(false)
	select(id)


func refresh() -> void:
	var first := ""
	for id in cards:
		var c: Dictionary = cards[id]
		var item: Dictionary = c["item"]
		var info := _card_info(item)  # [texto, color, disponible]
		c["picture"].modulate = _picture_tint(item)
		c["line"].text = info[0]
		c["line"].modulate = info[1]
		var shown: bool = (category == "Todo" or item["category"] == category) and (not only_available or info[2])
		c["panel"].visible = shown
		if shown and first == "":
			first = id
	if first != "" and (selected == "" or not cards[selected]["panel"].visible):
		select(first)
		return
	for id in cards:
		var style: StyleBoxFlat = cards[id]["panel"].get_theme_stylebox("panel")
		style.border_color = Color(0.95, 0.75, 0.3)
		style.set_border_width_all(2 if id == selected else 0)
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	if selected != "":
		_preview.modulate = _picture_tint(cards[selected]["item"])
		_fill_detail(_detail, cards[selected]["item"])


func _text(parent: Node, text: String, size := 14, color := Color.WHITE) -> Label:
	var l := Kit.label(parent, text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l


## Color con el que se tiñe la imagen (negro = silueta).
func _picture_tint(_item: Dictionary) -> Color:
	return Color.WHITE


func _categories() -> Array:
	return []


func _items() -> Array:
	return []


func _card_picture(parent: Node, item: Dictionary) -> void:
	var p := Preview.new()
	p.setup(Vector2(146, 100))
	parent.add_child(p)
	_to_fill.append([p, item])


func _card_info(_item: Dictionary) -> Array:
	return ["", Color.WHITE, true]


func _fill_preview(_p, _item: Dictionary) -> void:
	pass


func _fill_detail(_box: VBoxContainer, _item: Dictionary) -> void:
	pass

extends HBoxContainer
## Pantalla "Remodelar": paredes, pisos, luz, fachada, letrero y nombre de la tienda. Al elegir un
## estilo se ve en la maqueta; se paga una vez y después se cambia gratis.

const Decor = preload("res://scripts/core/decor.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const Preview = preload("res://scripts/ui/remodel_preview.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const Sites = preload("res://scripts/core/brand_sites.gd")
const StoreSign = preload("res://scripts/world/store_sign.gd")
const OUTSIDE := ["front", "sign", "name"]

signal message(text: String)

var kind := "wall"  ## apartado abierto ("name" = nombre de la tienda)
var trying := {}    ## tipo -> estilo elegido, aún sin aplicar
var cards := {}     ## id -> tarjeta
var name_edit: LineEdit
var action: Button

var _chips := {}
var _left: VBoxContainer
var _view
var _detail: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(col)
	var chips := HBoxContainer.new()
	col.add_child(chips)
	var group := ButtonGroup.new()
	for k in Decor.KINDS.keys() + ["name"]:
		var b := Kit.button(chips, Decor.KINDS.get(k, "Nombre"), open_kind.bind(k))
		b.toggle_mode = true
		b.button_group = group
		_chips[k] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_left = VBoxContainer.new()
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.add_theme_constant_override("separation", 10)
	scroll.add_child(_left)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 540
	side.add_theme_constant_override("separation", 8)
	add_child(side)
	_view = Preview.new()
	_view.custom_minimum_size = Vector2(540, 304)
	side.add_child(_view)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	side.add_child(_detail)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			trying.clear())


func open_kind(k: String) -> void:
	kind = k
	refresh()


## Lo que se ve en la maqueta: lo puesto más lo que se está probando.
func design() -> Dictionary:
	var d: Dictionary = GameState.design.duplicate()
	d.merge(trying, true)
	return d


func current(k := kind) -> String:
	return Decor.chosen(design(), k)["id"]


## Prueba un estilo en la maqueta, sin pagarlo.
func try_style(id: String) -> void:
	trying[kind] = id
	refresh()


func apply() -> void:
	var id := current()
	var paid := not GameState.has_style(kind, id)
	var err := GameState.style_error(kind, id)
	if err != "":
		message.emit(err)
		return
	trying.erase(kind)
	GameState.apply_style(kind, id)
	var s := Decor.style(kind, id)
	message.emit("%s: %s%s." % [Decor.KINDS[kind], s["name"], " (%s)" % Pricing.format_money(int(s["cost"])) if paid else ""])
	refresh()


func rename(text: String) -> void:
	if is_instance_valid(name_edit):
		name_edit.release_focus()
	if GameState.set_store_name(text):
		message.emit("Tu tienda ahora se llama %s." % GameState.store_name)
	else:
		message.emit("Escribe un nombre para la tienda.")
	refresh()


func refresh() -> void:
	if _left == null or not is_visible_in_tree():
		return
	if kind == "name" and is_instance_valid(name_edit) and name_edit.has_focus():
		return  # no le quita el cursor a quien está escribiendo
	for k in _chips:
		_chips[k].set_pressed_no_signal(k == kind)
	var typed := name_edit.text if is_instance_valid(name_edit) and name_edit.is_inside_tree() else GameState.store_name
	for c in _left.get_children() + _detail.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	cards.clear()
	action = null
	if kind == "name":
		_name_page(typed)
	else:
		_styles_page()
		_view.show_design(design(), GameState.store_name, kind in OUTSIDE)


# ---------- Estilos ----------

func _styles_page() -> void:
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_left.add_child(grid)
	var picked := current()
	for s in Decor.STYLES[kind]:
		_card(grid, s, s["id"] == picked)
	if kind == "sign":
		Kit.label(_left, "Color de las letras (gratis)", 14, Color(1, 1, 1, 0.75))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_left.add_child(row)
		for id in Decor.SIGN_COLORS:
			_color_button(row, id)
	var s := Decor.style(kind, picked)
	var on: bool = Decor.chosen(GameState.design, kind)["id"] == picked
	var owned := GameState.has_style(kind, picked)
	var err := GameState.style_error(kind, picked)
	Kit.label(_detail, s["name"], 20)
	var line := "Puesto en tu tienda" if on else ("Ya es tuyo: cambiarlo es gratis" if owned else "Nivel %d · %s · se paga una sola vez" % [int(s["level"]), Pricing.format_money(int(s["cost"]))])
	Kit.label(_detail, line, 14, Color(0.5, 1, 0.6) if on else Color(1, 1, 1, 0.75))
	action = Kit.button(_detail, "En uso" if on else ("Aplicar" if owned else "Comprar y aplicar"), apply)
	action.custom_minimum_size.y = 38
	action.disabled = on or err != ""
	if err != "":
		Kit.label(_detail, err, 13, Color(1, 0.6, 0.5))


func _card(parent: Node, s: Dictionary, picked: bool) -> void:
	var id: String = s["id"]
	var panel := Kit.card(parent, Color(0.15, 0.16, 0.2), Color(0.95, 0.75, 0.3) if picked else Color(0.15, 0.16, 0.2))
	panel.custom_minimum_size = Vector2(160, 0)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			try_style(id))
	cards[id] = panel
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	_swatch(v, s)
	Kit.label(v, s["name"], 13)
	var text := "Nivel %d" % int(s["level"])
	var color := Color(1, 0.6, 0.5)
	if Decor.chosen(GameState.design, kind)["id"] == id:
		text = "En uso"
		color = Color(0.5, 1, 0.6)
	elif GameState.has_style(kind, id):
		text = "Tuyo"
		color = Color(0.5, 1, 0.6)
	elif GameState.level() >= int(s["level"]):
		text = Pricing.format_money(int(s["cost"]))
		color = Color.WHITE
	Kit.label(v, text, 12, color)


## Muestra del estilo: la textura teñida, los colores de la fachada o las letras del cartel.
func _swatch(parent: Node, s: Dictionary) -> void:
	var size := Vector2(136, 58)
	var pic: Control
	match kind:
		"wall", "floor":
			var tex: Texture2D = MeshKit.material(s["mat"]).albedo_texture
			var t := TextureRect.new()
			t.texture = tex
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			t.self_modulate = s["color"]
			pic = t
		"front":
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 0)
			for part in [["color", 3.0], ["awning", 2.0], ["trim", 1.0]]:
				var c := ColorRect.new()
				c.color = s[part[0]]
				c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				c.size_flags_stretch_ratio = part[1]
				c.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(c)
			pic = row
		"light":
			var g := GradientTexture2D.new()
			g.fill = GradientTexture2D.FILL_RADIAL
			g.fill_from = Vector2(0.5, 0.0)
			g.fill_to = Vector2(0.5, 1.1)
			g.gradient = Gradient.new()
			g.gradient.set_color(0, (s["color"] as Color).lightened(0.3))
			g.gradient.set_color(1, (s["color"] as Color).darkened(0.8))
			var t := TextureRect.new()
			t.texture = g
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic = t
		_:
			var p := PanelContainer.new()
			var box := StyleBoxFlat.new()
			box.bg_color = {"madera": Color(0.42, 0.26, 0.15), "luminoso": Color(0.98, 0.95, 0.88), "neon": Color(0.05, 0.05, 0.07), "bombillas": Color(0.5, 0.09, 0.1)}.get(s["id"], Color(0.2, 0.27, 0.38))
			p.add_theme_stylebox_override("panel", box)
			var l := Kit.label(p, "Relojes" if s["id"] == "madera" else "RELOJES", 22)
			l.add_theme_font_override("font", Sites.font(StoreSign.FONTS[s["id"]], true))
			l.add_theme_color_override("font_color", Decor.sign_color(design()) if s["id"] != "luminoso" else Color(0.2, 0.17, 0.2))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic = p
	pic.custom_minimum_size = size
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pic)


func _color_button(parent: Node, id: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 32)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = id.capitalize()
	for st in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Decor.SIGN_COLORS[id]
		box.set_corner_radius_all(6)
		box.border_color = Color.WHITE
		box.set_border_width_all(3 if GameState.design.get("sign_color") == id else (1 if st == "hover" else 0))
		b.add_theme_stylebox_override(st, box)
	b.pressed.connect(func():
		GameState.set_sign_color(id)
		refresh())
	parent.add_child(b)


# ---------- Nombre ----------

func _name_page(typed: String) -> void:
	Kit.label(_left, "Nombre de la tienda", 20)
	var l := Kit.label(_left, "Sale en el letrero, el ordenador, el posnet, los tickets y las licencias. Cambiarlo es gratis.", 14, Color(1, 1, 1, 0.75))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_edit = LineEdit.new()
	name_edit.text = typed
	name_edit.max_length = Decor.NAME_MAX
	name_edit.placeholder_text = "Escribe el nombre"
	name_edit.add_theme_font_size_override("font_size", 22)
	_left.add_child(name_edit)
	var count := Kit.label(_left, "", 13, Color(1, 1, 1, 0.6))
	action = Kit.button(_left, "Guardar nombre", func(): rename(name_edit.text))
	action.custom_minimum_size.y = 38
	var show := func(t: String) -> void:
		var n := Decor.clean_name(t)
		count.text = "%d de %d letras" % [t.length(), Decor.NAME_MAX]
		action.disabled = n == "" or n == GameState.store_name
		_view.show_design(design(), n if n != "" else " ", true)
	name_edit.text_changed.connect(show)
	name_edit.text_submitted.connect(rename)
	show.call(typed)

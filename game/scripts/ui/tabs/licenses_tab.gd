extends VBoxContainer
## Pantalla "Licencias": un navegador. La portada lista las marcas y cada una tiene su propia web
## (core/brand_sites.gd) con tres páginas: inicio, modelo y licencia, donde se paga.

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Sites = preload("res://scripts/core/brand_sites.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const Motif = preload("res://scripts/ui/web_motif.gd")
const Mark = preload("res://scripts/ui/brand_mark.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const FILTERS := ["Todas", "Disponibles", "Con licencia", "Bloqueadas"]
const PAY_SECONDS := 1.6

signal message(text: String)
signal go_to_orders(id: String)

var brand := ""        ## marca abierta ("" = portada o página no encontrada)
var page := "inicio"   ## "inicio", "modelo", "licencia", "recibo" o "error"
var paying := false
var pay_button: Button ## botón de pagar de la página abierta (null si no hay)

var _history: Array = []  ## [marca, página]
var _at := -1
var _filter := "Todas"
var _query := ""
var _missing := ""      ## lo último que se escribió y no existe
var _drawn := []       ## estado con el que se dibujó la página, para no rehacerla sin motivo
var _bar: LineEdit
var _back: Button
var _next: Button
var _balance: Label
var _load: ProgressBar
var _load_tw: Tween
var _scroll: ScrollContainer
var _site := {}
var _tiles := {}       ## portada: marca -> tarjeta


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	var frame := Kit.card(self, Color(0.2, 0.21, 0.25))
	(frame.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	frame.add_child(row)
	_back = Kit.button(row, " ← ", _travel.bind(-1))
	_next = Kit.button(row, " → ", _travel.bind(1))
	Kit.button(row, "Inicio", go.bind(""))
	_bar = LineEdit.new()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.placeholder_text = "Escribe una marca o su dirección"
	_bar.select_all_on_focus = true
	_bar.text_submitted.connect(open_address)
	row.add_child(_bar)
	_balance = Kit.label(row, "", 15, Color(0.65, 1.0, 0.7))
	_load = ProgressBar.new()
	_load.show_percentage = false
	_load.custom_minimum_size = Vector2(0, 3)
	_load.max_value = 1.0
	_load.add_theme_stylebox_override("background", _box(Color(0.12, 0.13, 0.16)))
	_load.add_theme_stylebox_override("fill", _box(Color(0.35, 0.65, 1.0)))
	add_child(_load)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	visibility_changed.connect(refresh)
	go("")


# ---------- Navegación ----------

func open_address(text: String) -> void:
	_bar.release_focus()
	var id := Sites.find(text)
	if id != "":
		var part := text.to_lower().strip_edges().trim_prefix("https://").get_slice("/", 1)
		go(id, part if part in ["modelo", "licencia"] else "inicio")
	elif text.strip_edges() == "" or text.contains(Sites.HOME):
		go("")
	else:
		_missing = text.strip_edges()
		go("", "error")


func go(id: String, to := "inicio") -> void:
	if paying:
		return
	_history.resize(_at + 1)
	_history.append([id, to])
	_at += 1
	_show_current()


func _travel(step: int) -> void:
	if paying or _at + step < 0 or _at + step >= _history.size():
		return
	_at += step
	_show_current()


func _show_current() -> void:
	brand = _history[_at][0]
	page = _history[_at][1]
	_drawn = []
	refresh()
	_scroll.set_deferred("scroll_vertical", 0)
	if _load_tw:
		_load_tw.kill()
	_load.value = 0.15
	_load_tw = create_tween()
	_load_tw.tween_property(_load, "value", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	_load_tw.tween_property(_load, "value", 0.0, 0.0).set_delay(0.12)


## Vuelve a dibujar la página si cambió algo que se ve en ella.
func refresh() -> void:
	if _scroll == null:
		return
	_balance.text = "Cuenta: %s " % Pricing.format_money(GameState.money)
	_back.disabled = _at <= 0
	_next.disabled = _at >= _history.size() - 1
	if paying or not is_visible_in_tree():
		return
	var now := [brand, page, GameState.money, GameState.xp, GameState.licenses.size()]
	if now == _drawn:
		return
	_drawn = now
	pay_button = null
	_tiles.clear()
	for c in _scroll.get_children():
		_scroll.remove_child(c)
		c.queue_free()
	_site = Sites.site(brand)
	if page == "error":
		_bar.text = _missing
		_not_found()
	elif brand == "":
		_bar.text = Sites.HOME
		_home()
	else:
		_bar.text = String(_site["url"]) + ("" if page == "inicio" else "/" + page)
		_brand_page()


# ---------- Piezas ----------

func _box(bg: Color, radius := 0, border := Color(0, 0, 0, 0), margin := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s


func _panel(parent: Node, style: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p


func _column(parent: Node, gap := 8, margin := 0) -> VBoxContainer:
	if margin > 0:
		var m := MarginContainer.new()
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + side, margin)
		parent.add_child(m)
		parent = m
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v


func _row(parent: Node, gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(h)
	return h


func _say(parent: Node, text: String, s: int, color: Color, font: Font = null, center := false, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, bg: Color, on_press: Callable, big := false) -> Button:
	var b := Kit.button(parent, text, on_press)
	var ink := Color(0.08, 0.08, 0.1) if bg.get_luminance() > 0.45 else Color.WHITE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var c := bg
		if state == "hover":
			c = bg.lightened(0.15)
		elif state == "pressed":
			c = bg.darkened(0.15)
		elif state == "disabled":
			c = Color(bg.r, bg.g, bg.b, 0.35)
		var s := _box(c, 6, Color(0, 0, 0, 0), 8)
		s.content_margin_left = 22 if big else 14
		s.content_margin_right = s.content_margin_left
		b.add_theme_stylebox_override(state, s)
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink.r, ink.g, ink.b, 0.6))
	b.add_theme_font_size_override("font_size", 18 if big else 15)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


func _watch(parent: Node, id: String, s: Vector2) -> void:
	var p := Preview.new()
	p.spin = true
	p.setup(s)
	parent.add_child(p)
	p.show_watch(id)


## Hoja que ocupa toda la ventana del navegador.
func _sheet(bg: Color) -> VBoxContainer:
	var p := _panel(_scroll, _box(bg))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return _column(p, 0)


# ---------- Portada ----------

func _home() -> void:
	var ink := Color(0.13, 0.16, 0.24)
	var v := _sheet(Color(0.93, 0.94, 0.97))
	var top := _panel(v, _box(Color(0.12, 0.2, 0.42)))
	var m := Motif.new()
	m.kind = "rejilla"
	top.add_child(m)
	var head := _column(top, 4, 18)
	_say(head, "Registro de Distribuidores", 28, Color.WHITE, Sites.font("clasica", true))
	_say(head, "Entra en la web de una marca y paga su licencia para poder vender sus relojes.", 15, Color(1, 1, 1, 0.8))
	var body := _column(v, 12, 16)
	var tools := _row(body, 8)
	var search := LineEdit.new()
	search.placeholder_text = "Buscar marca o gama…"
	search.custom_minimum_size = Vector2(260, 0)
	for state in ["normal", "focus"]:
		search.add_theme_stylebox_override(state, _box(Color.WHITE, 6, Color(0.12, 0.2, 0.42, 0.5), 7))
	search.add_theme_color_override("font_color", ink)
	search.add_theme_color_override("caret_color", ink)
	search.add_theme_color_override("font_placeholder_color", Color(ink, 0.5))
	search.text = _query
	search.text_changed.connect(func(t: String): _query = t; _filter_tiles())
	tools.add_child(search)
	var group := ButtonGroup.new()
	for f: String in FILTERS:
		var b := _button(tools, f, Color(0.82, 0.85, 0.92), func(): _filter = f; _filter_tiles())
		b.add_theme_stylebox_override("pressed", _box(Color(0.12, 0.2, 0.42), 6, Color(0, 0, 0, 0), 8))
		b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = f == _filter
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	for w in Catalog.WATCHES:
		_tile(grid, w, ink)
	_filter_tiles()


func _status(id: String) -> String:
	if GameState.has_license(id):
		return "Con licencia"
	return "Bloqueadas" if GameState.level() < int(Catalog.get_watch(id)["license_level"]) else "Disponibles"


func _filter_tiles() -> void:
	for id: String in _tiles:
		var w := Catalog.get_watch(id)
		var text := (String(w["name"]) + " " + String(w["tier"])).to_lower()
		_tiles[id].visible = (_filter == "Todas" or _status(id) == _filter) and (_query == "" or text.contains(_query.to_lower().strip_edges()))


## Tarjeta con los colores de la web de la marca.
func _tile(grid: Node, w: Dictionary, ink: Color) -> void:
	var id: String = w["id"]
	var s := Sites.site(id)
	var accent := Color.html(s["accent"])
	var card := _panel(grid, _box(Color.WHITE, 10, Color(0, 0, 0, 0.15)))
	card.custom_minimum_size = Vector2(248, 0)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.clip_contents = true
	card.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			go.call_deferred(id))
	card.mouse_entered.connect(_hover.bind(card, true))
	card.mouse_exited.connect(_hover.bind(card, false))
	var v := _column(card, 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := _box(Color.html(s["bg"]))
	pic.corner_radius_top_left = 10
	pic.corner_radius_top_right = 10
	var top := _panel(v, pic)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := Preview.new()
	p.setup(Vector2(246, 112))
	top.add_child(p)
	p.show_watch(id)
	var info := _column(v, 2, 10)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(info.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_say(info, w["name"], 18, ink, Sites.font(s["font"], true), false, false)
	_say(info, Rarity.name_of(id), 13, Rarity.color_of(id).darkened(0.35), null, false, false)
	_say(info, s["url"], 12, accent.darkened(0.25) if accent.get_luminance() > 0.35 else accent, null, false, false)
	match _status(id):
		"Con licencia":
			_say(info, "Con licencia", 14, Color(0.1, 0.5, 0.25), null, false, false)
		"Bloqueadas":
			_say(info, "Nivel %d · %s" % [int(w["license_level"]), Pricing.format_money(int(w["license_cost"]))], 14, Color(0.7, 0.25, 0.2), null, false, false)
		_:
			_say(info, "Licencia %s" % Pricing.format_money(int(w["license_cost"])), 14, ink, null, false, false)
	_tiles[id] = card


func _hover(card: Control, on: bool) -> void:
	card.pivot_offset = card.size / 2.0
	create_tween().tween_property(card, "scale", Vector2.ONE * (1.03 if on else 1.0), 0.1)


func _not_found() -> void:
	var v := _column(_sheet(Color(0.95, 0.95, 0.96)), 10, 60)
	_say(v, "Aquí no hay nadie", 34, Color(0.2, 0.22, 0.28), Sites.font("clasica", true), true)
	_say(v, "Ninguna marca tiene esa dirección. Prueba con su nombre, por ejemplo «vantor».", 16, Color(0.35, 0.37, 0.44), null, true)
	var c := CenterContainer.new()
	v.add_child(c)
	_button(c, "Volver al registro", Color(0.12, 0.2, 0.42), go.bind(""))


# ---------- Web de una marca ----------

func _brand_page() -> void:
	var v := _sheet(Color.html(_site["bg"]))
	_nav(v)
	match page:
		"modelo":
			_model_page(v)
		"licencia":
			_license_page(v)
		"recibo":
			_receipt_page(v)
		_:
			_front_page(v)
	var foot := _column(v, 0, 14)
	_say(foot, "© %s · Marca inventada para %s" % [_short(), GameState.store_name], 11, _ink(0.55), null, true)


func _ink(a := 1.0) -> Color:
	var c := Color.html(_site["ink"])
	c.a = a
	return c


func _accent() -> Color:
	return Color.html(_site["accent"])


func _title_font() -> Font:
	return Sites.font(_site["font"], true)


## "Vantor" a partir de "Vantor Sport".
func _short() -> String:
	return Catalog.watch_name(brand).get_slice(" ", 0)


func _nav(v: Node) -> void:
	var p := _panel(v, _box(Color.html(_site["panel"]), 0, Color(0, 0, 0, 0), 10))
	var r := _row(p, 10)
	r.add_child(Mark.make(brand, 30.0, _accent()))
	var logo := _say(r, _short().to_upper(), 22, _accent(), _title_font(), false, false)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in [["Inicio", "inicio"], ["El reloj", "modelo"], ["Licencia", "licencia"]]:
		var b := _button(r, e[0], _accent() if page == e[1] else Color.html(_site["panel"]).lerp(_ink(), 0.08), go.bind(brand, e[1]))
		if page != e[1]:
			for n in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(n, _ink())


func _call_to_action(parent: Node) -> void:
	if GameState.has_license(brand):
		_button(parent, "Pedir relojes", _accent(), func(): go_to_orders.emit(brand), true)
	else:
		_button(parent, "Quiero la licencia", _accent(), go.bind(brand, "licencia"), true)


func _front_page(v: Node) -> void:
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0)))
	v.add_child(hero)
	var m := Motif.new()
	m.kind = _site["motif"]
	m.color = _accent()
	hero.add_child(m)
	match _site["layout"]:
		"centro":
			var c := _column(hero, 6, 18)
			_say(c, _site["motto"], 40, _ink(), _title_font(), true)
			_watch(c, brand, Vector2(300, 170))
			_say(c, _site["lead"], 16, _ink(0.85), null, true)
			var box := CenterContainer.new()
			c.add_child(box)
			_call_to_action(box)
		"cartel":
			var c := _column(hero, 4, 24)
			_say(c, _site["motto"], 46, _ink(), _title_font())
			var r := _row(c, 20)
			_watch(r, brand, Vector2(420, 200))
			var side := _column(r, 14)
			side.alignment = BoxContainer.ALIGNMENT_CENTER
			_say(side, _site["lead"], 19, _ink(0.9))
			var line := _row(side)
			_call_to_action(line)
		_:
			var margin := _column(hero, 0, 24)
			var r := _row(margin, 24)
			var c := _column(r, 14)
			c.alignment = BoxContainer.ALIGNMENT_CENTER
			_say(c, _site["motto"], 42, _ink(), _title_font())
			_say(c, _site["lead"], 17, _ink(0.85))
			var line := _row(c)
			_call_to_action(line)
			_watch(r, brand, Vector2(400, 250))
	var points := _row(_column(v, 0, 18), 14)
	for e in _site["points"]:
		var card := _panel(points, _box(Color.html(_site["panel"]), 8, Color(_accent(), 0.45), 14))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 1.0
		card.custom_minimum_size = Vector2(300, 0)
		var c := _column(card, 4)
		_say(c, e[0], 18, _accent(), _title_font())
		_say(c, e[1], 14, _ink(0.85))
	var q := _column(v, 2, 18)
	_say(q, "«%s»" % _site["quote"][0], 20, _ink(), _title_font(), true)
	_say(q, _site["quote"][1], 13, _ink(0.6), null, true)


func _line(parent: Node, key: String, value: String, strong := false) -> void:
	var r := _row(parent, 8)
	_say(r, key, 18 if strong else 15, _ink(1.0 if strong else 0.7))
	_say(r, value, 20 if strong else 15, _accent() if strong else _ink(), null, false, false)


func _model_page(v: Node) -> void:
	var w := Catalog.get_watch(brand)
	var r := _row(_column(v, 0, 22), 24)
	_watch(r, brand, Vector2(440, 330))
	var c := _column(r, 10)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	_say(c, w["name"], 34, _ink(), _title_font())
	_say(c, _site["lead"], 15, _ink(0.85))
	_line(c, "Gama", w["tier"])
	_line(c, "Rareza", Rarity.name_of(brand))
	var look: Dictionary = PartBuilder.LOOKS[brand.get_slice("_", 0)]
	if look.has("extras"):
		_line(c, "Función", Complications.NAMES[look["extras"][-1]][0])
		_line(c, "Por dentro", "Se desarma en %d piezas" % (load("res://data/watches/%s.tres" % brand) as WatchModel).slots.size())
	_line(c, "Precio habitual de venta", Pricing.format_money(int(w["market"])))
	_line(c, "Te cuesta cada uno", Pricing.format_money(int(w["cost"])))
	_line(c, "Relojes por caja", str(int(w["box"])))
	_line(c, "Ganancia por reloj", Pricing.format_money(int(w["market"]) - int(w["cost"])), true)
	_call_to_action(_row(c))


func _license_page(v: Node) -> void:
	var w := Catalog.get_watch(brand)
	var cost := int(w["license_cost"])
	var need := int(w["license_level"])
	var body := _column(v, 14, 22)
	_say(body, "Licencia de distribución", 30, _ink(), _title_font())
	var r := _row(body, 18)
	var left := _panel(r, _box(Color.html(_site["panel"]), 8, Color(_accent(), 0.45), 18))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var a := _column(left, 8)
	_say(a, "Qué incluye", 20, _accent(), _title_font())
	for t in ["Vender %s en tu tienda, para siempre." % w["name"], "Pedir cajas de %d en el mayorista." % int(w["box"]), "Elegir tu propio precio de venta."] + (["Una muestra en el banco, para desarmarla entera."] if WatchDisplay.FULL_WATCHES.has(brand) else []):
		_say(a, "•  " + t, 15, _ink(0.9))
	_line(a, "Una caja completa cuesta", Pricing.format_money(GameState.box_cost(brand)))
	_line(a, "Vendida entera deja", Pricing.format_money((int(w["market"]) - int(w["cost"])) * int(w["box"])))
	var right := _panel(r, _box(Color.html(_site["panel"]), 8, _accent(), 18))
	right.custom_minimum_size = Vector2(440, 0)
	var p := _column(right, 10)
	if GameState.has_license(brand):
		_say(p, "Ya eres distribuidor", 22, _accent(), _title_font())
		_say(p, "Tu licencia está activa. Puedes pedir relojes cuando quieras.", 15, _ink(0.85))
		_button(p, "Pedir relojes", _accent(), func(): go_to_orders.emit(brand), true)
		return
	if GameState.level() < need:
		_say(p, "Todavía no", 22, _accent(), _title_font())
		_say(p, "%s solo trabaja con tiendas de nivel %d. La tuya es de nivel %d." % [_short(), need, GameState.level()], 15, _ink(0.85))
		var goal: int = GameState.LEVEL_XP[need - 1]
		var bar := ProgressBar.new()
		bar.max_value = goal
		bar.value = GameState.xp
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		bar.add_theme_stylebox_override("background", _box(_ink(0.15), 6))
		bar.add_theme_stylebox_override("fill", _box(_accent(), 6))
		p.add_child(bar)
		_say(p, "%d de %d XP" % [GameState.xp, goal], 13, _ink(0.7))
		_line(p, "Precio de la licencia", Pricing.format_money(cost), true)
		return
	_say(p, "Tu pedido", 22, _accent(), _title_font())
	_line(p, "Licencia %s" % w["name"], Pricing.format_money(cost))
	_line(p, "Dinero de la tienda", Pricing.format_money(GameState.money))
	var left_over := GameState.money - cost
	if left_over < 0:
		_line(p, "Te faltan", Pricing.format_money(-left_over), true)
	else:
		_line(p, "Te quedará", Pricing.format_money(left_over))
		_line(p, "Total a pagar", Pricing.format_money(cost), true)
	pay_button = _button(p, "Pagar %s" % Pricing.format_money(cost) if left_over >= 0 else "No te alcanza el dinero", _accent(), pay, true)
	pay_button.disabled = left_over < 0
	_say(p, "Se descuenta de la caja de la tienda. Pago único.", 12, _ink(0.6), null, true)


## Paga la licencia de la web abierta: un momento de "procesando" y sale el recibo.
func pay() -> void:
	if paying or brand == "" or GameState.license_error(brand) != "":
		return
	paying = true
	if pay_button:
		pay_button.disabled = true
		pay_button.text = "Procesando el pago…"
	if _load_tw:
		_load_tw.kill()
	_load.value = 0.0
	_load_tw = create_tween()
	_load_tw.tween_property(_load, "value", 1.0, PAY_SECONDS)
	_load_tw.tween_callback(_paid)


func _paid() -> void:
	var ok := GameState.buy_license(brand)  # avisa del dinero, pero `paying` evita redibujar a medias
	paying = false
	if ok:
		message.emit("¡Licencia de %s comprada! Ya puedes pedir sus cajas." % Catalog.watch_name(brand))
		go(brand, "recibo")
	else:
		message.emit(GameState.license_error(brand))
		_show_current()


func _receipt_page(v: Node) -> void:
	var w := Catalog.get_watch(brand)
	var out := _column(v, 0, 26)
	var frame := _panel(out, _box(Color.html(_site["panel"]), 4, _accent(), 6))
	var inner := _panel(frame, _box(Color(0, 0, 0, 0), 2, Color(_accent(), 0.6), 22))
	var c := _column(inner, 8)
	_say(c, "CERTIFICADO DE DISTRIBUIDOR", 14, _ink(0.7), null, true)
	var seal := CenterContainer.new()
	c.add_child(seal)
	seal.add_child(Mark.make(brand, 56.0, _accent()))
	_say(c, _short(), 44, _accent(), _title_font(), true)
	_say(c, "La casa autoriza a %s a vender el modelo" % GameState.store_name, 16, _ink(0.85), null, true)
	_say(c, w["name"], 26, _ink(), _title_font(), true)
	_say(c, "Recibo %s-%04d · Pagado %s" % [_short().left(3).to_upper(), int(w["license_level"]) * 137 + 21, Pricing.format_money(int(w["license_cost"]))], 13, _ink(0.65), null, true)
	var box := CenterContainer.new()
	c.add_child(box)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	box.add_child(r)
	_button(r, "Pedir relojes", _accent(), func(): go_to_orders.emit(brand), true)
	_button(r, "Ver otras marcas", Color.html(_site["panel"]).lerp(Color.html(_site["ink"]), 0.25), go.bind(""), true)

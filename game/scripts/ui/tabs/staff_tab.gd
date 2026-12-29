extends PanelContainer
## Pantalla "Empleados": TicTalento, una red profesional inventada. A la izquierda, tu empresa y tu
## equipo; a la derecha, los candidatos. Cada uno tiene su perfil, con estrellas en cada puesto.

const Staff = preload("res://scripts/core/staff.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const Portraits = preload("res://scripts/ui/portraits.gd")
const Stars = preload("res://scripts/ui/star_row.gd")

const BLUE := Color("1c66a8")
const INK := Color("22252a")
const SOFT := Color("666a70")
const LINE := Color("dedbd4")
const PAGE := Color("f1efea")
const GREEN := Color("2c7a4b")
const RED := Color("b3392f")
const LEVEL_WORDS := ["Principiante", "Básico", "Competente", "Experto", "Maestro"]
const BANNERS := {"cajero": Color("7a1f33"), "repositor": Color("24553f"), "reparador": Color("7b4a2a")}

signal message(text: String)

var profile := ""  ## perfil abierto ("" = lista)
var filter := ""   ## puesto por el que se filtra ("" = todos)

var _side: VBoxContainer
var _main: VBoxContainer
var _scroll: ScrollContainer
var _drawn := []
var _photos: Portraits
var _faces := {}   ## id -> [TextureRect] que esperan la foto
var _status := {}  ## id -> etiqueta con lo que está haciendo
var _firing := ""  ## a quién se ha pulsado despedir (hay que confirmarlo)


func _ready() -> void:
	add_theme_stylebox_override("panel", _box(PAGE, 0, 10))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	_top_bar(col)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var left := ScrollContainer.new()
	left.custom_minimum_size.x = 262
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(left)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 10)
	left.add_child(_side)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(_scroll)
	_main = VBoxContainer.new()
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main.add_theme_constant_override("separation", 10)
	_scroll.add_child(_main)
	_photos = Portraits.new()
	add_child(_photos)
	_photos.taken.connect(_on_photo)
	visibility_changed.connect(refresh)
	GameState.design_changed.connect(refresh)
	GameState.staff_changed.connect(refresh)


func _top_bar(parent: Node) -> void:
	var bar := _card(parent, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var logo := PanelContainer.new()
	logo.add_theme_stylebox_override("panel", _box(BLUE, 5, 5))
	row.add_child(logo)
	_text(logo, "tt", 20, Color.WHITE)
	_text(row, "TicTalento", 20, BLUE)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	for r in [""] + Staff.ROLES.keys():
		var b := _button(row, "Todos" if r == "" else Staff.ROLES[r]["plural"], show_list.bind(r), false)
		b.set_meta("role", r)
		b.add_to_group("staff_filters")


# ---------- Navegación ----------

func show_list(role := "") -> void:
	filter = role
	profile = ""
	_redraw()


func open_profile(id: String) -> void:
	profile = id
	_firing = ""
	_redraw()


func _redraw() -> void:
	_drawn = []
	refresh()
	_scroll.set_deferred("scroll_vertical", 0)


## Vuelve a dibujar si cambió algo que se ve.
func refresh() -> void:
	if _side == null or not is_visible_in_tree():
		return
	_photos.take_all()
	var can_pay: Array = Staff.PEOPLE.map(func(p): return GameState.money >= Staff.wage(p["id"]))
	var now := [GameState.store_name, profile, filter, _firing, GameState.level(), str(GameState.staff), GameState.role_seats("cajero"), can_pay]
	if now == _drawn:
		return
	_drawn = now
	_faces.clear()
	_status.clear()
	for c in _side.get_children() + _main.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for b in get_tree().get_nodes_in_group("staff_filters"):
		if is_ancestor_of(b):  # (el ordenador de la oficina tiene los suyos)
			_paint_button(b, b.get_meta("role") == filter and profile == "")
	_company()
	if profile != "":
		_profile_page(profile)
	else:
		_feed()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	for id in _status:
		_status[id].text = _doing(id)


## Lo que está haciendo ahora mismo en la tienda.
func _doing(id: String) -> String:
	for e in get_tree().get_nodes_in_group("staff"):
		if e.id == id:
			return e.status if e.status != "" else "Llegando"
	return "En la tienda"


# ---------- Tu empresa ----------

func _company() -> void:
	var c := _card(_side, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	c.add_child(v)
	_banner(v, BLUE, 16)
	var m := _padded(v, 12)
	_wrap(m, GameState.store_name, 18, INK)
	_text(m, "Relojería · Nivel %d" % GameState.level(), 13, SOFT)
	var top := Staff.max_staff(GameState.level())
	_pair(m, "Empleados", "%d de %d" % [GameState.staff.size(), top])
	_seats(m)
	_pair(m, "Sueldos por día", Pricing.format_money(GameState.payroll()))
	var t := _padded(_card(_side, 0), 12)
	_text(t, "Tu equipo", 16, INK)
	var posts: Array = []  # [puesto, quién]
	for role in Staff.ROLES:
		var who := GameState.all_in(role)
		for i in GameState.role_seats(role):
			posts.append([role, who[i] if i < who.size() else ""])
	for post in posts:
		var role: String = post[0]
		var id: String = post[1]
		t.add_child(_rule())
		if id == "":
			var free := HBoxContainer.new()
			t.add_child(free)
			var l := _text(free, "%s: libre" % Staff.ROLES[role]["name"], 14, SOFT)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_button(free, "Buscar", show_list.bind(role), false)
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		t.add_child(row)
		_face(row, id, 42)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)
		_link(info, Staff.person(id)["name"], 14, open_profile.bind(id))
		var line := HBoxContainer.new()
		info.add_child(line)
		_text(line, Staff.ROLES[role]["name"], 12, SOFT)
		_stars(line, Staff.stars(id, role), 11)
		var s := _wrap(info, _doing(id), 12, GREEN)
		_status[id] = s


## Las plazas: ocupadas, libres y las que se abren más adelante.
func _seats(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	for i in Staff.SEATS.size():
		var open: bool = GameState.level() >= Staff.SEATS[i]
		var busy := i < GameState.staff.size()
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", _box(GREEN if busy else (Color("e2f1e7") if open else Color("e6e4de")), 6, 5))
		row.add_child(p)
		var l := _text(p, "Ocupada" if busy else ("Libre" if open else "Nivel %d" % Staff.SEATS[i]), 12, Color.WHITE if busy else (GREEN if open else SOFT))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Nivel en el que se abre la próxima plaza (0 si ya están todas).
func _next_seat() -> int:
	for l in Staff.SEATS:
		if GameState.level() < l:
			return l
	return 0


# ---------- Candidatos ----------

func _feed() -> void:
	var list: Array = Staff.PEOPLE.duplicate()
	if filter != "":
		list.sort_custom(func(a, b): return a["skills"][filter] > b["skills"][filter])
		_wrap(_padded(_card(_main, 0), 10), Staff.ROLES[filter]["does"], 14, SOFT)
	if GameState.staff.size() >= Staff.max_staff(GameState.level()):
		var next := _next_seat()
		var none := Staff.max_staff(GameState.level()) == 0
		_wrap(_padded(_card(_main, 0), 10), ("Todavía no puedes contratar a nadie." if none else "Equipo completo: no puedes contratar a nadie más con tu nivel.") + (" La %s plaza se abre en el nivel %d." % ["primera" if none else "próxima", next] if next > 0 else ""), 14, RED)
	# Primero los que ya puedes contratar; los demás, por el nivel en que se desbloquean.
	var ready := list.filter(func(p): return GameState.level() >= int(p["level"]))
	var later := list.filter(func(p): return not ready.has(p))
	later.sort_custom(func(a, b): return int(a["level"]) < int(b["level"]))
	_text(_main, "Disponibles para ti (%d)" % ready.size(), 16, INK)
	for p in ready:
		_candidate(p)
	if not later.is_empty():
		_text(_main, "Se desbloquean al subir de nivel (%d)" % later.size(), 16, INK)
		for p in later:
			_candidate(p)


func _candidate(p: Dictionary) -> void:
	var id: String = p["id"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var card := _card(_main, 12)
	card.add_child(row)
	if GameState.level() < int(p["level"]):
		card.modulate = Color(1, 1, 1, 0.62)
	_face(row, id, 88)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	row.add_child(v)
	_link(v, p["name"], 18, open_profile.bind(id))
	_wrap(v, p["headline"], 14, INK)
	_text(v, "%s · %d contactos" % [p["city"], p["contacts"]], 12, SOFT)
	_tag(v, id)
	var skills := VBoxContainer.new()
	skills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skills.add_theme_constant_override("separation", 5)
	row.add_child(skills)
	for role in Staff.ROLES:
		var s := HBoxContainer.new()
		skills.add_child(s)
		var l := _text(s, Staff.ROLES[role]["name"], 13, INK if role == Staff.best_role(id) else SOFT)
		l.custom_minimum_size.x = 76
		_stars(s, Staff.stars(id, role), 15)
	var act := VBoxContainer.new()
	act.custom_minimum_size.x = 136
	act.alignment = BoxContainer.ALIGNMENT_CENTER
	act.add_theme_constant_override("separation", 6)
	row.add_child(act)
	var w := _text(act, Pricing.format_money(Staff.wage(id)) + " / día", 15, INK)
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(act, "Ver perfil", open_profile.bind(id), true)


## Si ya trabaja contigo, o desde qué nivel acepta.
func _tag(parent: Node, id: String) -> void:
	var need := int(Staff.person(id)["level"])
	var role := GameState.role_of(id)
	if role != "":
		_text(parent, "Trabaja contigo · %s" % Staff.ROLES[role]["name"], 13, GREEN)
	elif GameState.level() < need:
		_text(parent, "Se desbloquea en el nivel %d" % need, 13, RED)
	else:
		_text(parent, "Disponible para trabajar", 13, GREEN)


# ---------- Perfil ----------

func _profile_page(id: String) -> void:
	var p := Staff.person(id)
	var best := Staff.best_role(id)
	var role := GameState.role_of(id)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	_card(_main, 0).add_child(head)
	_banner(head, BANNERS[role if role != "" else best], 30)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_padded(head, 12).add_child(row)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", _box(Color("dfe5ea"), 8, 0))
	row.add_child(stage)
	var full := Preview.new()
	full.setup(Vector2(190, 300))
	full.spin = true
	stage.add_child(full)
	full.show_person(Staff.look(id, role if role != "" else best))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	row.add_child(v)
	var line := HBoxContainer.new()
	v.add_child(line)
	var n := _text(line, p["name"], 24, INK)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(line, "Volver", show_list.bind(filter), false)
	_wrap(v, p["headline"], 15, INK)
	_text(v, "%s · %d contactos" % [p["city"], p["contacts"]], 13, SOFT)
	_tag(v, id)
	_text(v, "Pide %s por día" % Pricing.format_money(Staff.wage(id)), 16, INK)
	v.add_child(_rule())
	for r in Staff.ROLES:
		_post_row(v, id, r)
	if role != "":
		if _firing == id:
			var ask := HBoxContainer.new()
			ask.add_theme_constant_override("separation", 8)
			v.add_child(ask)
			_text(ask, "¿Seguro? El día ya está pagado.", 13, RED)
			_button(ask, "Sí, despedir", _fire.bind(id), false)
			_button(ask, "No", _ask_fire.bind(""), false)
		else:
			_button(v, "Despedir", _ask_fire.bind(id), false).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var about := _section("Acerca de")
	_wrap(about, p["about"], 14, INK)
	var xp := _section("Experiencia")
	for j in p["jobs"]:
		_text(xp, j[0], 15, INK)
		_text(xp, "%s · %s" % [j[1], j[2]], 13, SOFT)
	var q := _section("Recomendaciones")
	_wrap(q, "«%s»" % p["quote"][0], 14, INK)
	_text(q, p["quote"][1], 13, SOFT)


## Un puesto en el perfil: estrellas, nivel y el botón para contratarlo o ponerlo ahí.
func _post_row(parent: Node, id: String, role: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var n := Staff.stars(id, role)
	var l := _text(row, Staff.ROLES[role]["name"], 15, INK)
	l.custom_minimum_size.x = 84
	_stars(row, n, 18)
	var word := _text(row, LEVEL_WORDS[n - 1], 13, SOFT)
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mine := GameState.role_of(id)
	var b: Button
	if mine == role:
		b = _button(row, "Puesto actual", Callable(), false)
		b.disabled = true
	elif mine != "":
		var other := GameState.staff_in(role) if GameState.role_full(role) else ""
		b = _button(row, "Pasar aquí" if other == "" else "Cambiar con %s" % String(Staff.person(other)["name"]).get_slice(" ", 0), _assign.bind(id, role), true)
	else:
		var err := GameState.hire_error(id, role)
		b = _button(row, "Contratar" if err == "" else err, _hire.bind(id, role), true)
		b.disabled = err != ""
	b.custom_minimum_size.x = 210
	row.tooltip_text = Staff.ROLES[role]["does"]


func _hire(id: String, role: String) -> void:
	if GameState.hire(id, role):
		message.emit("%s empieza hoy de %s. Primer día pagado: %s." % [Staff.person(id)["name"],
			String(Staff.ROLES[role]["name"]).to_lower(), Pricing.format_money(Staff.wage(id))])


func _assign(id: String, role: String) -> void:
	if GameState.assign(id, role):
		message.emit("%s pasa a ser %s." % [Staff.person(id)["name"], String(Staff.ROLES[role]["name"]).to_lower()])


func _ask_fire(id: String) -> void:
	_firing = id
	refresh()


func _fire(id: String) -> void:
	_firing = ""
	if GameState.fire(id):
		message.emit("%s ya no trabaja en la tienda." % Staff.person(id)["name"])


# ---------- Piezas ----------

static func _box(bg: Color, radius: int, margin: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s


func _card(parent: Node, margin: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color.WHITE, 8, margin, LINE))
	parent.add_child(p)
	return p


func _padded(parent: Node, margin: int) -> VBoxContainer:
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, margin)
	parent.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	m.add_child(v)
	return v


func _section(title: String) -> VBoxContainer:
	var v := _padded(_card(_main, 0), 12)
	_text(v, title, 17, INK)
	return v


func _banner(parent: Node, color: Color, height: int) -> void:
	var p := Panel.new()
	var s := _box(color, 0, 0)
	s.corner_radius_top_left = 7
	s.corner_radius_top_right = 7
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size.y = height
	parent.add_child(p)


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size.y = 1
	return r


func _text(parent: Node, text: String, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _wrap(parent: Node, text: String, px: int, color: Color) -> Label:
	var l := _text(parent, text, px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _pair(parent: Node, name_text: String, value: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_text(row, name_text, 13, SOFT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(row, value, 14, BLUE)


func _stars(parent: Node, n: int, px: float) -> void:
	var s := Stars.new()
	s.setup(n, px)
	parent.add_child(s)


## Nombre que se pulsa, como un enlace.
func _link(parent: Node, text: String, px: int, call: Callable) -> void:
	var b := LinkButton.new()
	b.text = text
	b.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", BLUE)
	b.add_theme_color_override("font_pressed_color", BLUE)
	b.pressed.connect(call)
	parent.add_child(b)


func _button(parent: Node, text: String, call: Callable, solid: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	if call.is_valid():
		b.pressed.connect(call)
	_paint_button(b, solid)
	parent.add_child(b)
	return b


func _paint_button(b: Button, solid: bool) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var bg := BLUE if solid else Color.WHITE
		if st == "hover":
			bg = BLUE.lightened(0.12) if solid else Color("e8f1f8")
		elif st == "pressed":
			bg = BLUE.darkened(0.15) if solid else Color("d6e6f3")
		elif st == "disabled":
			bg = Color("e6e4de")
		var s := _box(bg, 14, 5, Color.TRANSPARENT if solid or st == "disabled" else BLUE)
		s.content_margin_left = 14
		s.content_margin_right = 14
		b.add_theme_stylebox_override(st, s)
	var ink := Color.WHITE if solid else BLUE
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", SOFT)


## Foto redonda (o las iniciales mientras se hace).
func _face(parent: Node, id: String, px: int) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(px, px)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	p.add_theme_stylebox_override("panel", _box(Color("cfdbe5"), px / 2, 0))
	parent.add_child(p)
	var words := String(Staff.person(id)["name"]).split(" ")
	var l := _text(p, words[0][0] + words[1][0], px / 3, BLUE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.add_child(t)
	_faces.get_or_add(id, []).append([t, l])
	_on_photo(id)


func _on_photo(id: String) -> void:
	var tex := Portraits.photo(id)
	if tex == null:
		return
	for f in _faces.get(id, []):
		f[0].texture = tex
		f[1].visible = false

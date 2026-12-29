extends "res://scripts/ui/panel_base.gd"
## La tablet de la tienda (Tab) y el ordenador de la oficina. Se enciende en un escritorio con las apps;
## cada app es una pantalla de tabs/. La tablet las tiene todas; el ordenador, solo OFFICE_APPS.

const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Auction = preload("res://scripts/core/auction.gd")
const Staff = preload("res://scripts/core/staff.gd")
const AppIcon = preload("res://scripts/ui/app_icon.gd")
const Wallpaper = preload("res://scripts/ui/wallpaper.gd")
## id de la app -> [pantalla, nombre, color del icono]
const APPS := {
	"orders": [preload("res://scripts/ui/tabs/orders_tab.gd"), "Mayorista", Color(0.85, 0.52, 0.2)],
	"jobs": [preload("res://scripts/ui/tabs/jobs_tab.gd"), "Encargos", Color(0.22, 0.6, 0.55)],
	"auction": [preload("res://scripts/ui/tabs/auction_tab.gd"), "Subastas", Color(0.62, 0.16, 0.2)],
	"licenses": [preload("res://scripts/ui/tabs/licenses_tab.gd"), "Licencias", Color(0.33, 0.34, 0.68)],
	"staff": [preload("res://scripts/ui/tabs/staff_tab.gd"), "Empleados", Color(0.11, 0.4, 0.66)],
	"furniture": [preload("res://scripts/ui/tabs/furniture_tab.gd"), "Muebles y equipo", Color(0.5, 0.34, 0.24)],
	"expansion": [preload("res://scripts/ui/tabs/expansion_tab.gd"), "Ampliación", Color(0.16, 0.47, 0.8)],
	"remodel": [preload("res://scripts/ui/tabs/remodel_tab.gd"), "Remodelar", Color(0.76, 0.32, 0.5)],
	"levels": [preload("res://scripts/ui/tabs/levels_tab.gd"), "Niveles", Color(0.3, 0.58, 0.28)],
}
const OFFICE_APPS := ["auction", "licenses", "staff"]
const LONG := ["jobs", "levels"]  ## listas largas: se desplazan

signal message(text: String)
signal buy_furniture(id: String)
signal expansion_bought

var office := false  ## es el ordenador de la oficina
var time_fn: Callable = func() -> float: return 540.0  ## hora de la tienda, en minutos
var app := ""        ## app abierta ("" = escritorio)
var tabs: TabContainer
var icons := {}      ## id -> icono del escritorio
var orders
var licenses
var furniture
var expansion
var jobs
var levels
var staff
var remodel
var auction
var _home: Control
var _paper: Wallpaper
var _clock: Label
var _day: Label
var _where: Label
var _back: Button
var _time: Label
var _money: Label
var _banner: PanelContainer
var _banner_text: Label
var _banner_tw: Tween
var _app_tw: Tween


func _ready() -> void:
	_case()
	for id in (OFFICE_APPS if office else APPS.keys()):
		set(id, _add_app(id))
	tabs.tab_changed.connect(func(_i): _on_tab())
	if furniture:
		furniture.buy_furniture.connect(func(id): buy_furniture.emit(id))
	if orders:
		orders.open_license.connect(func(id):
			open_app("licenses")
			licenses.go(id, "licencia"))
	licenses.go_to_orders.connect(func(id):
		if orders == null:
			_tell("Los pedidos se hacen desde la tablet (Tab).")
			return
		open_app("orders")
		orders.show_item(id))
	if expansion:
		expansion.expansion_bought.connect(func(): expansion_bought.emit())
	GameState.money_changed.connect(_on_state_changed.unbind(1))
	GameState.xp_changed.connect(_on_state_changed.unbind(2))


## La carcasa (tablet o monitor), la barra de arriba, el escritorio y el sitio de las apps.
func _case() -> void:
	var s := Vector2(1190, 694)
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = s
	offset_left = -s.x / 2
	offset_right = s.x / 2
	offset_top = -s.y / 2
	offset_bottom = s.y / 2
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.17, 0.18, 0.2) if office else Color(0.035, 0.035, 0.045)
	frame.set_corner_radius_all(12 if office else 36)
	frame.border_color = Color(0.3, 0.31, 0.34) if office else Color(0.42, 0.44, 0.48)
	frame.set_border_width_all(2)
	frame.set_content_margin_all(14 if office else 20)
	frame.shadow_color = Color(0, 0, 0, 0.45)
	frame.shadow_size = 14
	add_theme_stylebox_override("panel", frame)
	var screen := PanelContainer.new()
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(0.09, 0.1, 0.13)
	glass.set_corner_radius_all(4 if office else 14)
	screen.add_theme_stylebox_override("panel", glass)
	add_child(screen)
	var stack := Control.new()
	screen.add_child(stack)
	_paper = Wallpaper.new()
	_paper.tone = Color(0.24, 0.22, 0.34) if office else Color(0.15, 0.36, 0.5)
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(_paper)
	body = VBoxContainer.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_theme_constant_override("separation", 0)
	stack.add_child(body)
	# Barra de arriba.
	var bar := PanelContainer.new()
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0, 0, 0, 0.42)
	dark.content_margin_left = 16
	dark.content_margin_right = 16
	dark.content_margin_top = 4
	dark.content_margin_bottom = 4
	bar.add_theme_stylebox_override("panel", dark)
	body.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)
	_back = Kit.button(row, "‹  Inicio", go_home)
	_where = Kit.label(row, "", 18)
	_where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money = Kit.label(row, "", 16, Color(1, 1, 1, 0.9))
	_time = Kit.label(row, "", 16)
	Kit.button(row, "Apagar" if office else "Guardar (Tab)", close_panel)
	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	body.add_child(area)
	_build_home(area)
	tabs = TabContainer.new()
	tabs.tabs_visible = false
	tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	var page := StyleBoxFlat.new()
	page.bg_color = Color(0.1, 0.11, 0.14)
	page.set_content_margin_all(14)
	tabs.add_theme_stylebox_override("panel", page)
	tabs.visible = false
	area.add_child(tabs)
	# Aviso que baja desde arriba.
	_banner = Kit.card(area, Color(0.95, 0.95, 0.97), Color(0.75, 0.77, 0.8))
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_banner_text = Kit.label(_banner, "", 16, Color(0.13, 0.14, 0.18))
	# Esquinas redondeadas: un marco encima (recortar aquí rompe las fotos redondas de los empleados).
	var ring := Panel.new()
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_color = frame.bg_color
	edge.set_border_width_all(8)
	edge.set_expand_margin_all(8)
	edge.set_corner_radius_all(12 if office else 22)
	ring.add_theme_stylebox_override("panel", edge)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(ring)
	visible = false
	resized.connect(func() -> void: pivot_offset = size / 2.0)


func _build_home(area: Control) -> void:
	_home = MarginContainer.new()
	_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		_home.add_theme_constant_override("margin_" + side, 50)
	_home.add_theme_constant_override("margin_top", 26)
	area.add_child(_home)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_home.add_child(v)
	_clock = Kit.label(v, "", 74)
	_day = Kit.label(v, "", 19, Color(1, 1, 1, 0.8))
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	v.add_child(gap)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 18)
	v.add_child(grid)
	for id in (OFFICE_APPS if office else APPS.keys()):
		var icon := AppIcon.new()
		icon.app = id
		icon.title = APPS[id][1]
		icon.color = APPS[id][2]
		icon.pressed.connect(open_app.bind(id))
		grid.add_child(icon)
		icons[id] = icon


func _add_app(id: String) -> Control:
	var tab: Control = APPS[id][0].new()
	if id in LONG:
		var sc := ScrollContainer.new()
		sc.name = APPS[id][1]
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(sc)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(tab)
	else:
		tab.name = APPS[id][1]
		tabs.add_child(tab)
	tab.message.connect(_tell)
	return tab


## La página de la app `id` dentro de `tabs`.
func _page(id: String) -> Control:
	var tab: Control = get(id)
	return tab.get_parent() if id in LONG else tab


func _tell(text: String) -> void:
	message.emit(text)
	notify(text)


## Aviso dentro de la pantalla (los del juego quedan tapados).
func notify(text: String) -> void:
	if not visible:
		return
	_banner_text.text = text
	_banner.visible = true
	_banner.reset_size()
	if _banner_tw:
		_banner_tw.kill()
	_banner.position.y = -60.0
	_banner_tw = create_tween()
	_banner_tw.tween_property(_banner, "position:y", 10.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_interval(2.0 + text.length() * 0.03)
	_banner_tw.tween_property(_banner, "position:y", -90.0, 0.25)
	_banner_tw.tween_callback(func() -> void: _banner.visible = false)


# ---------- Escritorio y apps ----------

func open_app(id: String) -> void:
	tabs.set_block_signals(true)
	tabs.current_tab = tabs.get_tab_idx_from_control(_page(id))
	tabs.set_block_signals(false)
	_show_app(id)


## También cuenta como abrir una app cambiar `tabs.current_tab` a mano.
func _on_tab() -> void:
	for id in icons:
		if _page(id) == tabs.get_current_tab_control():
			_show_app(id)


func _show_app(id: String) -> void:
	var fresh := app != id
	app = id
	_home.visible = false
	tabs.visible = true
	refresh_all()
	if not fresh or not visible:
		return
	# Crece desde su icono.
	if _app_tw:
		_app_tw.kill()
	var icon: Control = icons[id]
	tabs.pivot_offset = icon.global_position + Vector2(icon.size.x / 2.0, 50) - (tabs.get_parent() as Control).global_position
	tabs.scale = Vector2.ONE * 0.15
	tabs.modulate.a = 0.0
	_app_tw = create_tween().set_parallel(true)
	_app_tw.tween_property(tabs, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_app_tw.tween_property(tabs, "modulate:a", 1.0, 0.12)


func go_home() -> void:
	app = ""
	if _app_tw:
		_app_tw.kill()
	tabs.scale = Vector2.ONE
	tabs.modulate.a = 1.0
	tabs.visible = false
	_home.visible = true
	_home.modulate.a = 0.0
	create_tween().tween_property(_home, "modulate:a", 1.0, 0.15)
	refresh_all()


func _on_state_changed() -> void:
	if visible:
		refresh_all()


## Siempre se enciende en el escritorio.
func open_panel() -> void:
	go_home()
	super.open_panel()
	refresh_all()


func refresh_all() -> void:
	_money.text = "%s   ·   Nivel %d" % [Pricing.format_money(GameState.money), GameState.level()]
	_where.text = APPS[app][1] if app != "" else ("Ordenador de la oficina" if office else GameState.store_name)
	_back.visible = app != ""
	_day.text = "Día %d   ·   %s" % [GameState.day, "Nivel máximo" if GameState.xp_for_next() < 0 else "%d XP para el nivel %d" % [GameState.xp_for_next() - GameState.xp, GameState.level() + 1]]
	for id in icons:
		icons[id].set_state(_badge(id), _note(id))
		get(id).refresh()


## Lo pendiente de cada app.
func _badge(id: String) -> String:
	match id:
		"jobs":
			return str(GameState.jobs.size()) if not GameState.jobs.is_empty() else ""
		"auction":
			return "Hoy" if GameState.auction_error() == "" else ""
		"staff":
			return "Plaza libre" if GameState.staff.size() < Staff.max_staff(GameState.level()) else ""
		"expansion":
			return "!" if GameState.expansion_error() == "" or Furn.ROOMS.any(func(r): return GameState.room_error(r["id"]) == "") else ""
	return ""


## Las que todavía no sirven dicen desde qué nivel.
func _note(id: String) -> String:
	var need: int = {"auction": Auction.MIN_LEVEL, "staff": int(Staff.SEATS[0]), "jobs": GameState.Jobs.MIN_LEVEL}.get(id, 1)
	return "Nivel %d" % need if GameState.level() < need else ""


func _process(_delta: float) -> void:
	if not visible:
		return
	var m: float = time_fn.call()
	_paper.minutes = m
	var t := "%02d:%02d" % [int(m) / 60, int(m) % 60]
	if t != _time.text:
		_time.text = t
		_clock.text = t


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_TAB:
		if not office:
			close_panel()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and app != "":
		go_home()
		get_viewport().set_input_as_handled()

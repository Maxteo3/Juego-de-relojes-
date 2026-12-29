extends "res://scripts/world/counter_view.gd"
## Con la caja fuerte o el cajón del mostrador abiertos (`safe`): se ven tus relojes usados y, a la
## derecha, el que elijas de cerca, con sus datos, y la mejora siguiente de la caja fuerte.

const Kit = preload("res://scripts/ui/ui_kit.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const PANEL_W := 460.0

var selected := 0
var safe
var _list: Array = []
var _panel: PanelContainer
var _title: Label
var _preview
var _name: Label
var _facts: Label
var _nav: HBoxContainer
var _to_case: Button
var _move: Button  ## entre el cajón y la caja fuerte
var _to_hand: Button
var _next: Label
var _upgrade: Button
var _msg: Label
var _marker: Node3D


func _ready() -> void:
	super()
	var layer := CanvasLayer.new()
	add_child(layer)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.11, 0.14, 0.96)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -PANEL_W - 16
	_panel.offset_right = -16
	_panel.offset_top = 16
	_panel.offset_bottom = -16
	_panel.visible = false
	layer.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = Kit.label(head, "", 19)
	_title.clip_text = true
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.button(head, "Cerrar (Esc)", close_panel)
	_preview = Preview.new()
	_preview.spin = true
	_preview.setup(Vector2(PANEL_W - 32, 230))
	v.add_child(_preview)
	_name = _wrap(v, 19, Color.WHITE)
	_facts = _wrap(v, 15, Color(1, 1, 1, 0.8))
	_nav = HBoxContainer.new()
	_nav.add_theme_constant_override("separation", 8)
	v.add_child(_nav)
	Kit.button(_nav, "Anterior", step.bind(-1))
	Kit.button(_nav, "Siguiente", step.bind(1))
	_to_case = Kit.button(_nav, "Poner en la vitrina", put_in_case)
	_to_hand = Kit.button(v, "Llevar en la mano", take_in_hand)
	_move = Kit.button(v, "", move_watch)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	v.add_child(HSeparator.new())
	_next = _wrap(v, 15, Color(1, 0.9, 0.65))
	_upgrade = Kit.button(v, "", upgrade)
	_upgrade.custom_minimum_size.y = 40
	_msg = _wrap(v, 14, Color(0.6, 1, 0.7))
	var k := ShapeKit.new()  # marco dorado del elegido
	k.rod("luz", [Vector3(-0.055, 0.004, 0.06), Vector3(0.055, 0.004, 0.06)], 0.0035, Color(1.0, 0.8, 0.3), 8)
	_marker = Node3D.new()
	add_child(_marker)
	k.build(_marker)
	_marker.visible = false


func _wrap(parent: Node, px: int, color: Color) -> Label:
	var l := Kit.label(parent, "", px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func open_for(p_safe) -> void:
	safe = p_safe
	active = true
	stage = "estantes"
	_cam.global_transform = store.player.camera.global_transform
	_cam.fov = store.player.camera.fov
	_cam.make_current()
	store.hud._cross.visible = false
	_msg.text = ""
	_panel.visible = true
	_reload()
	safe.swing(true)


## Vuelve a llenar los estantes (al abrir, al sacar un reloj o al mejorarla).
func _reload() -> void:
	_list = safe.list()
	safe.fill(_list)
	for c in _clicks:
		c["node"].queue_free()
	_clicks.clear()
	for i in safe.watches.size():
		var n := Node3D.new()
		add_child(n)
		n.global_transform = safe.global_transform * safe.click_xf(i)
		_clicks.append({"node": n, "half": Vector2(0.06, 0.07), "call": select.bind(i), "stage": "estantes", "lift": false})
	var look: Array = safe.view()
	_move_camera(safe.to_global(look[0]), safe.to_global(look[1]), look[2])
	select(clampi(selected, 0, maxi(_list.size() - 1, 0)))


func select(i: int) -> void:
	selected = i
	_refresh()


func step(d: int) -> void:
	if not _list.is_empty():
		select(posmod(selected + d, _list.size()))


func current() -> WatchInstance:
	return _list[selected] if selected < _list.size() else null


func _refresh() -> void:
	var in_safe := _is_safe()
	_title.text = safe.title()
	var w := current()
	_preview.visible = w != null
	_marker.visible = _is_safe() and w != null and selected < safe.watches.size()
	if not _is_safe():
		safe.mark(selected)
	_nav.visible = w != null
	_to_hand.visible = w != null
	_move.visible = w != null and GameState.has_room("office")
	_move.text = "Pasar al cajón del mostrador" if in_safe else "Pasar a la caja fuerte"
	_move.disabled = (GameState.drawer_free() if in_safe else GameState.safe_free()) <= 0
	_move.tooltip_text = "No queda sitio" if _move.disabled else ""
	if w:
		_preview.show_watch(w.model_key())
		if _marker.visible:
			_marker.global_transform = safe.global_transform * Transform3D(Basis.IDENTITY, safe.slots[selected])
		_name.text = "%s · %s" % [w.display_name(), Rarity.name_of(w.model.id)]
		var state := "Funciona" if w.is_running() else ("Le faltan piezas" if not w.is_complete() else "No funciona")
		_facts.text = "%s%s\nAutenticidad: %s\nVale aprox. %s\nTu precio de venta: %s" % [state, " · En el banco de relojero" if w.location == "bench" else "",
			Authenticity.status_text(w), Pricing.format_money(Valuation.estimate(w)), Pricing.format_money(w.list_price)]
		var why := _case_error(w)
		_to_case.disabled = why != ""
		_to_case.tooltip_text = why
	else:
		_name.text = "Está vacía"
		_facts.text = "Aquí se guardan los relojes usados que compras a vendedores, en lotes y en subastas."
	var n := GameState.next_safe() if in_safe else {}
	_upgrade.visible = not n.is_empty()
	if not in_safe:
		_next.text = "Aquí los relojes están a mano de los ladrones. En la caja fuerte de la oficina, no." if GameState.has_room("office") \
			else "Con la oficina (nivel 22) tendrás una caja fuerte: más sitio y a salvo de los ladrones."
		return
	if n.is_empty():
		_next.text = "Es la caja fuerte más grande."
		return
	var err := GameState.safe_error()
	_next.text = "Mejora: %s, para %d relojes%s" % [n["name"], n["slots"], ". %s." % err if err != "" else ""]
	_upgrade.text = "Mejorar por %s" % Pricing.format_money(int(n["cost"]))
	_upgrade.disabled = err != ""


func _is_safe() -> bool:
	return safe == store.back_rooms.safe


func move_watch() -> void:
	var w := current()
	if w and GameState.move_watch(w, not _is_safe()):
		_msg.text = "%s está %s." % [w.display_name(), GameState.place_name(w)]
		_reload()


## Vitrina de ocasión con sitio (null si no hay).
func _free_case():
	for c in store.used_cases():
		if c.visible and c.free_slot() >= 0:
			return c
	return null


func _case_error(w: WatchInstance) -> String:
	if not w.is_complete():
		return "Le faltan piezas: móntalo en el banco"
	return "" if _free_case() else "No hay sitio en una vitrina de ocasión"


func put_in_case() -> void:
	var w := current()
	if w == null or _case_error(w) != "":
		return
	var c = _free_case()
	c.place(w, c.free_slot())
	GameState.inventory_changed.emit()
	_msg.text = "%s está en la vitrina." % w.display_name()
	_reload()


## Lo coges del estante y la caja fuerte se cierra.
func take_in_hand() -> void:
	var w := current()
	if w == null:
		return
	var at: Transform3D = safe.global_transform * Transform3D(Basis.IDENTITY, safe.slots[mini(selected, safe.slots.size() - 1)])
	close_panel()
	store.carry.take_stored(w, at)


func upgrade() -> void:
	if not _is_safe() or not GameState.upgrade_safe():
		return
	safe.sync_level()
	store._rebuild_nav()
	_msg.text = "¡Caja fuerte nueva!"
	_reload()
	safe.swing(true)


func close_panel() -> void:
	if not active:
		return
	_panel.visible = false
	_marker.visible = false
	safe.swing(false)
	_leave()

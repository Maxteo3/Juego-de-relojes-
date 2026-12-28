extends "res://scripts/world/counter_view.gd"
## Examen de un reloj en el puesto de autenticidad: el reloj va de una herramienta a otra, el panel
## enseña la medida junto a la ficha del fabricante y el jugador da su veredicto.

const Gauge = preload("res://scripts/ui/auth_gauge.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const EXPERT_COST := 3000  ## lo que cobra el perito que te corrige si acusas a un original tuyo
const PANEL_W := 480.0

var watch: WatchInstance
var done: Array = []  ## pruebas hechas a este reloj
var test := ""        ## la que se está viendo

var _station
var _list: Array = []
var _on_done: Callable = Callable()  ## viene del vendedor: recibe "original", "copia", "error" o ""
var _node: Node3D
var _spots := {}
var _move: Tween
var _panel: PanelContainer
var _title: Label
var _sub: Label
var _nav: HBoxContainer
var _gauge
var _name: Label
var _expected: Label
var _reading: Label
var _hint: Label
var _reply: Label
var _tests := {}
var _yes: Button
var _no: Button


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
	v.add_theme_constant_override("separation", 7)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = Kit.label(head, "", 20)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.button(head, "Cerrar (Esc)", close_panel)
	_nav = HBoxContainer.new()
	v.add_child(_nav)
	Kit.button(_nav, "Anterior", _step.bind(-1))
	Kit.button(_nav, "Siguiente", _step.bind(1))
	_sub = Kit.label(v, "", 14, Color(1, 1, 1, 0.75))
	_gauge = Gauge.new()
	_gauge.custom_minimum_size = Vector2(PANEL_W - 32, 200)
	v.add_child(_gauge)
	_name = Kit.label(v, "", 17, Color(0.7, 0.85, 1.0))
	_expected = _wrap(v, 15, Color(1, 0.9, 0.65))
	_reading = _wrap(v, 15, Color.WHITE)
	_hint = _wrap(v, 13, Color(1, 1, 1, 0.65))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for t in AuthTests.TESTS:
		var b := Kit.button(grid, t["name"], run_test.bind(t["id"]))
		b.custom_minimum_size = Vector2((PANEL_W - 44) / 3.0, 44)
		b.add_theme_font_size_override("font_size", 14)
		_tests[t["id"]] = b
	v.add_child(HSeparator.new())
	Kit.label(v, "Tu veredicto", 17, Color(0.7, 0.85, 1.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_yes = Kit.button(row, "Es original", verdict.bind(false))
	_no = Kit.button(row, "Es una copia", verdict.bind(true))
	for b in [_yes, _no]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 40
	_reply = _wrap(v, 14, Color(1, 0.9, 0.6))


func _wrap(parent: Node, px: int, color: Color) -> Label:
	var l := Kit.label(parent, "", px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## `watches`: los que se pueden examinar. `on_done`: solo si el reloj es de un vendedor que espera.
func open_for(station, watches: Array, on_done := Callable()) -> void:
	_station = station
	_station.sync_tools()
	_list = watches
	_on_done = on_done
	active = true
	stage = "mesa"
	_cam.global_transform = store.player.camera.global_transform
	_cam.fov = store.player.camera.fov
	_cam.make_current()
	store.hud._cross.visible = false
	_drop_clicks("mesa")
	for n in _spots.values():
		n.queue_free()
	_spots.clear()
	for t in AuthTests.TESTS:  # también se pulsa la herramienta en la mesa
		var n := Node3D.new()
		add_child(n)
		n.global_transform = Transform3D(_station.global_basis, _station.spot(t["id"]))
		_spots[t["id"]] = n
		_clicks.append({"node": n, "half": Vector2(0.1, 0.1), "call": run_test.bind(t["id"]), "stage": "mesa", "lift": false})
	_panel.visible = true
	_nav.visible = watches.size() > 1
	_set_watch(watches[0])


func _step(d: int) -> void:
	_set_watch(_list[posmod(_list.find(watch) + d, _list.size())])


func _set_watch(w: WatchInstance) -> void:
	watch = w
	done = []
	test = ""
	if _node:
		_node.queue_free()
	_node = Node3D.new()
	add_child(_node)
	var model := WatchDisplay.create(w.model_key())
	if model:
		_node.add_child(model)
	_node.global_transform = Transform3D(_station.global_basis, _station.spot(""))
	_reply.text = ""
	_look_at("")
	_refresh()


## Encuadra la mesa, o la herramienta de la prueba, a la izquierda del panel.
func _look_at(id: String) -> void:
	var b: Basis = _station.global_basis
	var at: Vector3 = _station.spot(id) if id != "" else _station.to_global(Vector3(0, 0.95, 0))
	var back := Vector3(0, 0.95, 1.0) if id == "" else Vector3(0, 0.36, 0.42)
	var side: Vector3 = b.x * back.length() * 0.36  # sitio para el panel
	_move_camera(at + b * back + side, at + side, 50.0)


func run_test(id: String) -> void:
	if not active or watch == null:
		return
	var t := AuthTests.get_test(id)
	if int(t["tool"]) > GameState.auth_level():
		_reply.text = "Para esta prueba necesitas: %s (en el ordenador, Muebles y equipo)." % AuthTests.NEEDS[int(t["tool"])][1]
		return
	test = id
	if not done.has(id):
		done.append(id)
	_reply.text = ""
	if _move:
		_move.kill()
	# Pasa por el aire hasta la herramienta.
	var from := _node.global_position
	var to: Vector3 = _station.spot(id)
	_move = create_tween()
	_move.tween_method(func(k: float) -> void:
		_node.global_position = from.lerp(to, k) + Vector3(0, 0.1 * sin(k * PI), 0), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	_look_at(id)
	_refresh()


func _refresh() -> void:
	_title.text = watch.display_name()
	_sub.text = "%s · %s" % ["Lo trae un vendedor" if _on_done.is_valid() else "Tuyo (%d de %d)" % [_list.find(watch) + 1, _list.size()], Authenticity.status_text(watch)]
	for id in _tests:
		var tool := int(AuthTests.get_test(id)["tool"])
		var b: Button = _tests[id]
		var locked := tool > GameState.auth_level()
		b.text = AuthTests.get_test(id)["name"] + ("\n(%s)" % ("kit" if tool == 2 else "analizador") if locked else (" ✓" if done.has(id) else ""))
		b.modulate = Color(1, 1, 1, 0.5) if locked else (Color(1, 0.85, 0.5) if id == test else Color.WHITE)
	var r := AuthTests.run(watch, test) if test != "" else {}
	_gauge.show_test(test, r)
	_name.text = AuthTests.get_test(test)["name"] if test != "" else "Haz pruebas y compara"
	_expected.text = "Ficha del original: " + r["expected"] if test != "" else "En un original, todo coincide con la ficha. Si algo no cuadra, es una copia."
	_reading.text = "Este reloj: " + r["reading"] if test != "" else ""
	_hint.text = AuthTests.get_test(test)["look"] if test != "" else "Las mejores copias pasan las pruebas sencillas."
	var known := watch.auth_detected
	_yes.disabled = done.is_empty() or known
	_no.disabled = done.is_empty() or known
	if known:
		_reply.text = "Ya sabes que es una %s." % WatchInstance.AUTH_NAMES[watch.authenticity].to_lower()


## `copy`: el jugador dice que es una copia.
func verdict(copy: bool) -> void:
	if not active or done.is_empty() or watch.auth_detected:
		return
	var w := watch
	w.auth_checked = maxi(w.auth_checked, 1)
	var result := "original"
	if not copy:
		w.auth_passed = true  # sin confirmar si acertó: se sabrá si alguien reclama
		_reply.text = "Anotado: original."
	elif w.is_replica():
		result = "copia"
		w.auth_detected = true
		w.auth_passed = false
		w.auth_checked = maxi(w.auth_checked, w.authenticity)
		GameState.add_xp(GameState.XP_DETECT_REPLICA)
		var clues := AuthTests.clues(w, done)
		_reply.text = "¡Bien visto! Es una %s%s. +%d XP" % [WatchInstance.AUTH_NAMES[w.authenticity].to_lower(),
			" (lo delata: %s)" % ", ".join(clues) if not clues.is_empty() else "", GameState.XP_DETECT_REPLICA]
	else:
		result = "error"
		w.auth_passed = true
		w.auth_checked = 3
		GameState.add_xp(GameState.XP_FALSE_ALARM)
		if not _on_done.is_valid():
			GameState.lose_money(EXPERT_COST)
			_reply.text = "Un perito lo revisó y es original: te cobra %s. %d XP" % [Pricing.format_money(EXPERT_COST), GameState.XP_FALSE_ALARM]
	if _on_done.is_valid():
		_finish(result)
	else:
		var said := _reply.text
		_refresh()
		_reply.text = said


func close_panel() -> void:
	if active:
		_finish("")


func _finish(result: String) -> void:
	var back := _on_done
	var said := _reply.text
	_on_done = Callable()
	_panel.visible = false
	if _move:
		_move.kill()
	_node.queue_free()
	_node = null
	watch = null
	active = false
	if back.is_valid():
		back.call(result, said)
	_leave()

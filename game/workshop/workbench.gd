class_name Workbench
extends Node3D
## Banco de trabajo: inspeccionar, desmontar, montar y autenticar relojes.
## Funciona solo (abre workbench.tscn con F6) o dentro de la tienda (open_bench / set_active).

signal exit_requested

const Pricing = preload("res://scripts/core/pricing.gd")

const Jobs = preload("res://scripts/core/jobs.gd")
const BenchLook = preload("res://scripts/world/bench_look.gd")
const MODEL_PATH := "res://data/watches/diver_1968.tres"
const RIG_POS := Vector3(0, 0.792, 0)
const TRAY_POS := Vector3(0.13, 0.7745, -0.06)
## Bandeja chica, detrás de la otra: las piezas de dentro del movimiento.
const INNER_POS := Vector3(0.1175, 0.7745, -0.175)
## Bandeja de casillas pequeñas: agujas, tornillos, tija, muelles.
const TINY_POS := Vector3(0.312, 0.7745, -0.105)
const STRAP_SPOT := Vector3(-0.17, 0.7745, 0.02)
const TOOL_MAT_POS := Vector3(-0.2, 0.772, 0.21)
const TOOL_ORDER := ["caseback_wrench", "bezel_knife", "crystal_press", "hand_levers", "screwdriver", "loupe"]
## Máquinas de restauración y dónde están en la mesa.
const MACHINES := {"cleaner": Vector3(-0.2, 0.772, -0.2), "polisher": Vector3(0.33, 0.772, 0.17), "oiler": Vector3(0.15, 0.772, 0.19)}
## Vistas con V: [nombre, objetivo (local), yaw, pitch, distancia]
const VIEWS: Array = [
	["Libre", Vector3(0, 0.792, 0), 0.3, -0.85, 0.16],
	["Cenital", Vector3(0, 0.792, 0), 0.0, -1.5, 0.14],
	["Frontal", Vector3(0, 0.80, 0), 0.0, -0.18, 0.12],
	["Lateral", Vector3(0, 0.80, 0), 1.45, -0.3, 0.12],
	["Bandeja", Vector3(0.185, 0.775, -0.03), 0.0, -1.15, 0.24],
	["Herramientas", Vector3(-0.2, 0.775, 0.21), 0.0, -1.0, 0.5],
]

var watch: WatchInstance = null
var rig: Node3D
var tray: Node3D
var cam: OrbitCamera
var hud: WorkbenchHUD
var sfx: Sfx
var nodes: Dictionary = {}  # slot -> PartNode
var tool_props: Dictionary = {}  # id -> StaticBody3D en la mesa
var tool: String = WorkTools.HAND
var hovered: PartNode = null
var hovered_tool := ""
var exploded := false
var flipped := false
var active := false
var standalone := false
var view_index := 0
var _ui_layer: CanvasLayer
var _hover_point := Vector3.ZERO
var _rig_tween: Tween
var _rotor_speed := 0.0  # rad/s
var _held: Node3D
var _held_t := 0.0
var _use_t := 1.0  ## gesto de usar la herramienta (0 empieza, 1 terminado)
const HELD_POS := Vector3(0.062, -0.042, -0.13)
const HELD_ROT := Vector3(0.6, -0.6, 0.25)
var _menu: PopupMenu
var _menu_watches: Array = []
var _parts_menu: PopupMenu
var _parts_slot: StringName = &""
var timegrapher: Timegrapher
var _demo_tween: Tween
var train: GearTrain  ## el mecanismo del reloj del banco, simulado
var loose := LooseParts.new()
const SPEEDS := [1.0, 10.0, 60.0]
const DRAG_START := 7.0  ## píxeles que hay que mover para que sea agarrar y no un clic
const SLIP := 24.0  ## lo que se puede correr el ratón durante un clic
const SUNK := 0.0025  ## cuánto puede estar hundida una pieza en la que la sostiene (m)
const EASY := 16.0  ## píxeles alrededor de una pieza chica en los que ya se la señala
var _press := Vector2.INF
var _press_part: PartNode = null
var _carry_speed := Vector3.ZERO
var _was_going := false
var _unwinding := false
var modes := BenchModes.new()
var modes_panel: ModesPanel


func _ready() -> void:
	standalone = get_parent() == get_tree().root
	cam = OrbitCamera.new()
	cam.home_target = RIG_POS
	add_child(cam)
	_build_room()
	tray = Node3D.new()
	tray.name = "Tray"
	tray.position = TRAY_POS
	add_child(tray)
	rig = Node3D.new()
	rig.name = "WatchRig"
	rig.position = RIG_POS
	add_child(rig)
	sfx = Sfx.new()
	add_child(sfx)
	_build_tools()
	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)
	hud = WorkbenchHUD.new()
	_ui_layer.add_child(hud)
	hud.tool_selected.connect(select_tool)
	hud.change_watch_pressed.connect(show_watch_menu)
	hud.auth_pressed.connect(check_authenticity)
	_menu = PopupMenu.new()
	_ui_layer.add_child(_menu)
	_menu.id_pressed.connect(_on_menu_pick)
	_parts_menu = PopupMenu.new()
	_ui_layer.add_child(_parts_menu)
	_parts_menu.id_pressed.connect(_on_parts_pick)
	hud.rate_pressed.connect(open_timegrapher)
	hud.deliver_pressed.connect(deliver_job)
	hud.demo_pressed.connect(show_function)
	hud.speed_pressed.connect(next_speed)
	timegrapher = Timegrapher.new()
	timegrapher.sfx = sfx
	_ui_layer.add_child(timegrapher)
	timegrapher.finished.connect(_on_regulated)
	timegrapher.closed.connect(func(): cam.enabled = active)
	modes_panel = ModesPanel.new()
	modes_panel.bench = self
	_ui_layer.add_child(modes_panel)
	modes_panel.closed.connect(func(): cam.enabled = active)
	hud.modes_pressed.connect(open_modes)
	if standalone:
		set_watch(WatchFactory.create(load(MODEL_PATH), randi()))
	else:
		set_watch(null)
	select_tool(WorkTools.HAND)
	set_active(standalone)


# ---------- API ----------

func set_active(on: bool) -> void:
	active = on
	_ui_layer.visible = on
	cam.enabled = on
	if on:
		_start_train()
		cam.camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh()
	else:
		_set_hovered(null)
		_set_hovered_tool("")
		_menu.hide()
		_parts_menu.hide()
		timegrapher.close()
		modes_panel.close_panel()
		if _demo_tween:
			_demo_tween.kill()
		WatchHands.demo = 0.0


## Entrar desde la tienda: si el reloj del banco ya no está disponible, trae el primero del almacén.
func open_bench() -> void:
	var available := GameState.bench_watches()
	if watch == null or not (available.has(watch) or BenchModes.is_practice(watch)):
		var left := available.filter(func(w): return w.location == "bench")  # el que dejaste apoyado
		set_watch(left[0] if not left.is_empty() else (available[0] if not available.is_empty() else null))
	set_active(true)
	if watch == null:
		hud.toast("No tienes relojes usados. Practica con los modos (M) o compra un lote en el ordenador.", true, 5.0)


func set_watch(w: WatchInstance) -> void:
	for n in nodes.values():
		n.queue_free()
	nodes.clear()
	hovered = null
	if watch and watch != w and watch.location == "bench":
		watch.location = "storage"
	if modes.kind != BenchModes.NONE and modes.watch != w:
		modes.stop()
	watch = w
	exploded = false
	flipped = false
	_rotor_speed = 0.0
	loose = LooseParts.new()
	WatchHands.rotor = 0.0
	rig.rotation = Vector3.ZERO
	rig.position = RIG_POS
	if w:
		if not standalone:
			w.location = "bench"
		for s in w.model.slots:
			var n := PartBuilder.build(w.part(s.slot), s)
			if w.is_installed(s.slot):
				rig.add_child(n)
				n.position = s.local_position
			else:
				tray.add_child(n)
				n.position = _tray_pos(s.slot)
				n.rotation = _tray_rot(s.slot)
				n.rest_hands()
			nodes[s.slot] = n
	_start_train()
	_refresh()


func select_tool(id: String) -> void:
	tool = id
	hud.set_tool(id)
	sfx.play_sfx("tool")
	for k in tool_props:
		tool_props[k].visible = (k != id) or WorkTools.is_machine(k)
	_update_held_tool()
	_update_panel()


func show_watch_menu() -> void:
	_menu.clear()
	_menu_watches = GameState.bench_watches()
	if _menu_watches.is_empty():
		hud.toast("No tienes más relojes en el almacén", true)
		return
	for i in _menu_watches.size():
		var w: WatchInstance = _menu_watches[i]
		var tag := "  (en el banco)" if w == watch else ""
		var job := GameState.job_of(w)
		if BenchModes.is_practice(w):
			_menu.add_item("%s · muestra de la marca, para desarmar%s" % [w.display_name(), tag], i)
			continue
		_menu.add_item("%s · %s%s" % [w.display_name(), Authenticity.status_text(w) if job.is_empty() else "Encargo de " + str(job["client"]), tag], i)
	_menu.position = Vector2i(get_viewport().get_mouse_position()) + Vector2i(10, 10)
	_menu.popup()


## Modos del banco (tecla M).
func open_modes() -> void:
	_set_hovered(null)
	if loose.held:
		let_go()
	cam.enabled = false
	modes_panel.open_panel()


## Pone en el banco el reloj de un modo que acaba de empezar.
func start_mode(w: WatchInstance) -> void:
	if w == null:
		return
	set_watch(w)
	modes_panel.close_panel()
	hud.toast(modes.line() if modes.kind != BenchModes.NONE else "Muestra para mirar y desarmar: " + w.display_name(), false, 4.0)


## Cambia un grupo de piezas de la creación por el de otro reloj.
func swap_parts(group: String, id: String) -> void:
	var slots := modes.swap(group, id)
	for s in slots:
		_rebuild_part(s, "")
	if not slots.is_empty():
		train.look()
		sfx.play_sfx("install")
		_refresh()


## Con una ventana encima, el banco no escucha el teclado ni el ratón.
func _covered() -> bool:
	return timegrapher.visible or modes_panel.visible


func _run_mode(delta: float) -> void:
	if modes.kind == BenchModes.NONE:
		return
	var news := modes.update(delta)
	if not news.is_empty():
		hud.toast(news[0], news[1], 7.0)
		sfx.play_sfx("error" if news[1] else "reveal")
	var hurry := modes.limit() > 0.0 and not modes.over and modes.limit() - modes.elapsed < 30.0
	hud.set_mode(modes.line(), Color(1, 0.6, 0.45) if hurry else (Color(0.6, 1, 0.7) if modes.over else Color(0.75, 0.88, 1.0)))


func _on_menu_pick(i: int) -> void:
	if i >= 0 and i < _menu_watches.size():
		set_watch(_menu_watches[i])
		hud.toast("En el banco: " + watch.display_name())


func check_authenticity() -> void:
	if watch == null:
		return
	var r := Authenticity.check(watch, 1)  # aquí solo hay lupa: las demás pruebas, en el puesto de autenticidad
	if r["detected"]:
		sfx.play_sfx("reveal")
		if r["new"]:
			GameState.add_xp(GameState.XP_DETECT_REPLICA)
			hud.toast(r["text"] + "  +%d XP" % GameState.XP_DETECT_REPLICA, true, 5.0)
		else:
			hud.toast(r["text"], true, 4.0)
	else:
		sfx.play_sfx("install")
		hud.toast(r["text"], false, 4.0)
	_refresh()


## Por qué no se puede ajustar la marcha ahora ("" = se puede).
func rate_error() -> String:
	if watch == null:
		return "El banco está vacío"
	if not standalone and not GameState.has_equipment("timegrapher"):
		return "Necesitas el cronocomparador (nivel 4, en el ordenador)"
	if not watch.is_running():
		return "El reloj tiene que andar para medir su marcha"
	return ""


func open_timegrapher() -> void:
	var err := rate_error()
	if err != "":
		hud.toast(err, true, 3.5)
		sfx.play_sfx("error")
		return
	_set_hovered(null)
	cam.enabled = false
	timegrapher.open(watch, GameState.level())


func _on_regulated(p: float, first: bool) -> void:
	var text := "%s  %+.0f s/día" % [Timegrapher.grade(p), watch.rate]
	if first and not BenchModes.is_practice(watch):
		var xp := roundi((10.0 + 15.0 * (p - Timegrapher.PASS) / (1.0 - Timegrapher.PASS)) * (1.0 + 0.1 * (GameState.Levels.stage(GameState.level()) - 1.0)))
		text += "  +%d XP" % xp
		hud.toast(text, false, 4.0)
		GameState.add_xp(xp)
	else:
		hud.toast(text, false, 4.0)
	sfx.play_sfx("reveal")
	_refresh()


## Entrega el encargo que está en el banco, si ya no le falta nada.
func deliver_job() -> void:
	var job := GameState.job_of(watch) if watch else {}
	if job.is_empty():
		return
	var left: Array = Jobs.missing(job)
	if not left.is_empty():
		hud.toast("Falta: " + ", ".join(left), true, 4.0)
		sfx.play_sfx("error")
		return
	hud.toast("Encargo de %s entregado: %s  +%d XP" % [job["client"], Pricing.format_money(job["pay"]), job["xp"]], false, 4.0)
	sfx.play_sfx("reveal")
	GameState.deliver_job(job)
	var next := GameState.bench_watches()
	set_watch(next[0] if not next.is_empty() else null)


func click_part(slot: StringName) -> void:
	if watch == null:
		return
	_use_t = 0.0
	if tool == WorkTools.LOUPE:
		inspect(slot)
	elif WorkTools.is_machine(tool):
		restore(slot, Restoration.action_for_machine(tool))
	elif watch.is_installed(slot):
		try_remove(slot)
	else:
		try_install(slot)


func try_remove(slot: StringName) -> bool:
	var err := Disassembly.check_remove(watch, slot, tool)
	if err != "":
		_fail(slot, err)
		return false
	_take_off(slot)
	nodes[slot].move_to(_tray_pos(slot), _tray_rot(slot))
	return true


## Saca la pieza del reloj: el mecanismo lo nota en el acto.
func _take_off(slot: StringName) -> void:
	watch.remove(slot)
	var n: PartNode = nodes[slot]
	n.reparent(tray, true)
	n.rest_hands()
	if train:
		train.look()
	sfx.play_sfx("remove")
	_refresh()


func try_install(slot: StringName) -> bool:
	var err := Disassembly.check_install(watch, slot, tool)
	if err != "":
		_fail(slot, err)
		return false
	watch.install(slot)
	var n: PartNode = nodes[slot]
	loose.forget(n)
	n.reparent(rig, true)
	n.move_to(_home_pos(slot))
	sfx.play_sfx("install")
	if train:
		train.mesh()
	if watch.is_complete() and train and not train.is_going() and train.stopped_by() == "sin cuerda":
		hud.toast("Está todo montado: dale cuerda (mantén K)", false, 5.0)
	_refresh()
	return true


## Limpiar, pulir o lubricar una pieza. Cobra el consumible y da experiencia.
func restore(slot: StringName, action: String) -> bool:
	var err := Restoration.check_action(watch, slot, action)
	var free := BenchModes.is_practice(watch)
	var cost := 0 if free else Restoration.action_cost(action)
	if err == "" and GameState.money < cost:
		err = "No tienes dinero (%s)" % Pricing.format_money(cost)
	if err != "":
		_fail(slot, err)
		return false
	GameState.spend(cost)
	var msg := Restoration.apply(watch, slot, action)
	if not free:
		GameState.add_xp(Restoration.XP_ACTION)
	sfx.play_sfx("install")
	_rebuild_part(slot, Restoration.ACTIONS[action]["machine"])
	# Las piezas chicas van juntas en el canasto: un solo lavado las limpia a todas.
	var others: Array[StringName] = []
	if action == "clean":
		others = Restoration.basket(watch, slot)
	for s: StringName in others:
		Restoration.apply(watch, s, action)
		_rebuild_part(s, Restoration.ACTIONS[action]["machine"])
	if not others.is_empty():
		msg = "Canasto limpio: %d piezas" % (others.size() + 1)
	_run_machine(Restoration.ACTIONS[action]["machine"])
	hud.toast(msg if free else "%s  (-%s)" % [msg, Pricing.format_money(cost)])
	_refresh()
	return true


## Menú de recambios para la pieza (tecla B).
func show_parts_menu(slot: StringName) -> void:
	var err := Restoration.check_replace(watch, slot)
	if err != "":
		_fail(slot, err)
		return
	_parts_slot = slot
	var p := watch.part(slot)
	_parts_menu.clear()
	if BenchModes.is_practice(watch):
		_parts_menu.add_item("Pieza nueva (es práctica: no cuesta nada)", 1)
		_parts_menu.position = Vector2i(get_viewport().get_mouse_position()) + Vector2i(10, 10)
		_parts_menu.popup()
		return
	_parts_menu.add_item("Recambio original · %s" % Pricing.format_money(Restoration.replacement_cost(p, true)), 1)
	_parts_menu.add_item("Recambio genérico · %s (baja la originalidad)" % Pricing.format_money(Restoration.replacement_cost(p, false)), 0)
	_parts_menu.position = Vector2i(get_viewport().get_mouse_position()) + Vector2i(10, 10)
	_parts_menu.popup()


func _on_parts_pick(id: int) -> void:
	buy_replacement(_parts_slot, id == 1)


func buy_replacement(slot: StringName, original: bool) -> bool:
	if watch == null or Restoration.check_replace(watch, slot) != "":
		return false
	var free := BenchModes.is_practice(watch)
	var cost := 0 if free else Restoration.replacement_cost(watch.part(slot), original)
	if not GameState.spend(cost):
		hud.toast("No tienes dinero (%s)" % Pricing.format_money(cost), true)
		sfx.play_sfx("error")
		return false
	var p := Restoration.replace(watch, slot, original)
	if not free:
		GameState.add_xp(Restoration.XP_REPLACE)
	sfx.play_sfx("reveal")
	_rebuild_part(slot, "")
	hud.toast("Pieza nueva: " + p.display_name() if free else "Recambio %s: %s  (-%s)" % ["original" if original else "genérico", p.display_name(), Pricing.format_money(cost)])
	_refresh()
	return true


## Vuelve a crear el modelo 3D de una pieza (su aspecto cambia al restaurarla).
## Si viene de una máquina, sale de ella y vuelve a la bandeja.
func _rebuild_part(slot: StringName, from_machine: String) -> void:
	var old: PartNode = nodes[slot]
	if hovered == old:
		_set_hovered(null)
	var parent := old.get_parent()
	var home := old.position
	if watch.is_installed(slot):
		home = _home_pos(slot)
	elif parent == tray:
		home = _tray_pos(slot)
	var n := PartBuilder.build(watch.part(slot), watch.slot_def(slot))
	loose.forget(old)
	old.queue_free()
	parent.add_child(n)
	nodes[slot] = n
	if parent == tray:
		n.rest_hands()
	if from_machine != "" and parent == tray and MACHINES.has(from_machine):
		n.position = tray.to_local(to_global(MACHINES[from_machine] + Vector3(0, 0.13, 0)))
		n.rotation = _tray_rot(slot)
		n.move_to(home, _tray_rot(slot), 0.6)
	else:
		n.position = home
		if parent == tray:
			n.rotation = _tray_rot(slot)


func inspect(slot: StringName) -> void:
	var c := watch.part(slot).condition
	if c.revealed:
		hud.toast("Ya la has inspeccionado")
	else:
		c.revealed = true
		if c.hidden_defect:
			var free := BenchModes.is_practice(watch)
			if not free:
				GameState.add_xp(GameState.XP_FIND_DEFECT)
			hud.toast("¡Defecto oculto! %s%s" % [c.defect_note, "" if free else "  +%d XP" % GameState.XP_FIND_DEFECT], true, 4.0)
			sfx.play_sfx("reveal")
		else:
			hud.toast("Inspeccionada: sin defectos ocultos")
			sfx.play_sfx("install")
	_refresh()


func toggle_exploded() -> void:
	if watch == null:
		return
	exploded = not exploded
	for slot in watch.parts:
		nodes[slot].move_to(_home_pos(slot), Vector3.ZERO, 0.5)
	if _rig_tween:
		_rig_tween.kill()
		rig.rotation.z = PI if flipped else 0.0
	_rig_tween = create_tween()
	_rig_tween.tween_property(rig, "position", _rig_home(), 0.5).set_trans(Tween.TRANS_SINE)
	_refresh()


## Con el reloj separado en capas hace falta más altura para que no se meta en la mesa.
func _rig_home() -> Vector3:
	return RIG_POS + Vector3(0, 0.034 if exploded and watch and watch.model.slots.size() > 9 else 0.0, 0)


func flip() -> void:
	if watch == null:
		return
	flipped = not flipped
	if _rig_tween:
		_rig_tween.kill()
	# Se levanta del soporte, gira en el aire y vuelve a posarse.
	_rig_tween = create_tween().set_parallel(true)
	_rig_tween.tween_property(rig, "rotation:z", PI if flipped else 0.0, 0.55) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_rig_tween.tween_method(func(t: float) -> void:
		rig.position = _rig_home() + Vector3(0, 0.035 * sin(PI * t), 0), 0.0, 1.0, 0.55)
	_rig_tween.tween_callback(_throw_rotor).set_delay(0.36)  # cuando el fondo ya queda a la vista
	_refresh()


## El tirón de la muñeca al dar vuelta el reloj.
func _throw_rotor() -> void:
	_rotor_speed = 17.0 if flipped else -17.0


func next_view() -> void:
	set_view((view_index + 1) % VIEWS.size())


func set_view(i: int) -> void:
	view_index = i
	var v: Array = VIEWS[i]
	cam.set_view(v[1], v[2], v[3], v[4])


func exit() -> void:
	if standalone:
		get_tree().quit()
	else:
		exit_requested.emit()


# ---------- Entrada ----------

func _unhandled_input(event: InputEvent) -> void:
	if active and modes_panel.visible and event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_M]:
		modes_panel.close_panel()
		get_viewport().set_input_as_handled()
		return  # la misma tecla no la vuelve a abrir
	if not active or _covered():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var handled := true
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				select_tool(WorkTools.ALL[event.keycode - KEY_1]["id"])
			KEY_0:
				select_tool(WorkTools.ALL[9]["id"])
			KEY_G:
				show_function()
			KEY_X:
				toggle_exploded()
			KEY_R:
				flip()
			KEY_F:
				set_view(0)
			KEY_V:
				next_view()
			KEY_C:
				show_watch_menu()
			KEY_T:
				open_timegrapher()
			KEY_Z:
				next_speed()
			KEY_M:
				open_modes()
			KEY_B:
				if hovered and watch:
					show_parts_menu(hovered.slot)
			KEY_ESCAPE:
				exit()
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _press != Vector2.INF and loose.held == null:
		# Con la lupa o una máquina no se agarra nada: mover un poco el ratón no anula el clic.
		if _press_part and _can_grab() and event.position.distance_to(_press) > DRAG_START:
			_press = Vector2.INF
			grab(_press_part.slot)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			if loose.held:
				let_go()
			elif _press != Vector2.INF and is_instance_valid(_press_part) \
					and (_press_part == hovered or event.position.distance_to(_press) < SLIP):
				click_part(_press_part.slot)
			_press = Vector2.INF
			_press_part = null
		elif event.double_click:
			if hovered:
				cam.focus(_hover_point)
		elif hovered_tool != "":
			select_tool(hovered_tool)
		elif hovered:  # soltar sin mover es un clic; mover es agarrar la pieza
			_press = event.position
			_press_part = hovered
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	# Con una pieza en la mano, la rueda la gira en vez de acercar la cámara.
	if active and loose.held and event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			loose.yaw += deg_to_rad(12.0) * (1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		get_viewport().set_input_as_handled()


func _can_grab() -> bool:
	return tool != WorkTools.LOUPE and not WorkTools.is_machine(tool)


## Agarra una pieza para llevarla por la mesa. Si está montada, primero tiene que poder salir.
func grab(slot: StringName) -> bool:
	if watch == null or not _can_grab():
		return false
	if watch.is_installed(slot):
		var err := Disassembly.check_remove(watch, slot, tool)
		if err != "":
			_fail(slot, err)
			return false
		_take_off(slot)
	_carry_speed = Vector3.ZERO
	loose.grab(nodes[slot])
	return true


## Suelta la pieza: cerca de su sitio se monta; si no, cae sobre la mesa.
func let_go() -> void:
	var n := loose.held
	if n == null:
		return
	if near_home(n) and try_install(n.slot):
		return
	loose.drop(_carry_speed, _tray_rot(n.slot), _rest_height(n.slot))
	sfx.play_sfx("remove")


## ¿Está la pieza encima del lugar donde se monta?
func near_home(n: PartNode) -> bool:
	var at := rig.to_global(_home_pos(n.slot))
	var gap := n.global_position - at
	return Vector2(gap.x, gap.z).length() < 0.012


func _rest_height(slot: StringName) -> float:
	return _tray_pos(slot).y


## La pieza agarrada sigue al cursor, a un palmo de la mesa.
func _carry(delta: float) -> void:
	if loose.held:
		var mp := get_viewport().get_mouse_position()
		var from := cam.camera.project_ray_origin(mp)
		var way := cam.camera.project_ray_normal(mp)
		var top := RIG_POS.y + LooseParts.HOLD
		if way.y < -0.05:
			var to := tray.to_local(from + way * ((top - from.y) / way.y))
			var was := loose.held.position
			loose.carry(to, _tray_rot(loose.held.slot), delta)
			_carry_speed = _carry_speed.lerp((loose.held.position - was) / maxf(delta, 0.001), 0.4)
	if loose.busy():
		loose.update(minf(delta, 0.05), nodes.values().filter(func(n: PartNode) -> bool: return n.get_parent() == tray), TRAY_POS)


## Arranca el mecanismo del reloj que está en el banco, con la hora puesta.
func _start_train() -> void:
	var speed: float = train.speed if train else 1.0
	train = GearTrain.new(watch) if watch else null
	if train:
		train.speed = speed
		_was_going = train.is_going()


func next_speed() -> void:
	if train == null:
		return
	train.speed = SPEEDS[(SPEEDS.find(train.speed) + 1) % SPEEDS.size()]
	_refresh()


## El mecanismo avanza, y con él todo lo que está engranado.
func _run_train(delta: float) -> void:
	if train == null:
		return
	var turn := 0.0
	if Input.is_physical_key_pressed(KEY_K) and not _covered():
		var err := train.wind(delta)
		if err != "" and Input.is_physical_key_pressed(KEY_K) and not hud.is_toasting():
			hud.toast(err, true)
		turn = delta * 9.0 if err == "" and watch.wound < 1.0 else 0.0
	for k in [[KEY_J, -1.0], [KEY_L, 1.0]]:
		if Input.is_physical_key_pressed(k[0]) and not _covered():
			var err := train.set_hands(k[1] * delta * (240.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 30.0))
			if err != "" and not hud.is_toasting():
				hud.toast(err, true)
			turn = k[1] * delta * 5.0 if err == "" else 0.0
	if turn != 0.0:
		for slot: StringName in [&"crown", &"stem"]:
			nodes[slot].rotate_x(turn)
	var full := watch.wound
	train.update(delta)
	# Sin áncora o sin puente que lo frene, el muelle se vacía de golpe.
	var unwinding := full - watch.wound > 0.004 * maxf(delta, 0.001) * train.speed and not train.is_going() and watch.wound > 0.0
	if unwinding and not _unwinding:
		hud.toast("Nada frena el muelle: se está soltando la cuerda", true, 3.5)
	_unwinding = unwinding
	if train.is_going() != _was_going:
		_was_going = train.is_going()
		_refresh()
	hud.set_mechanism(train)


func _process(delta: float) -> void:
	if not active:
		return
	_swing_rotor(delta)
	_run_train(delta)
	_run_hands()
	_carry(delta)
	_move_held(delta)
	if _covered():
		return
	_run_mode(delta)
	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		move.y += 1
	if Input.is_physical_key_pressed(KEY_S):
		move.y -= 1
	if Input.is_physical_key_pressed(KEY_D):
		move.x += 1
	if Input.is_physical_key_pressed(KEY_A):
		move.x -= 1
	cam.slide(move, delta)


## La herramienta en la mano: entra desde abajo, tiembla un pelín y avanza al usarla.
func _move_held(delta: float) -> void:
	_held_t += delta
	_use_t = minf(1.0, _use_t + delta / 0.38)
	if _held == null:
		return
	var enter := exp(-_held_t * 9.0)
	var use := sin(PI * _use_t)
	_held.position = HELD_POS + Vector3(0.02, -0.08, 0) * enter \
		+ Vector3(0.0007 * sin(_held_t * 1.7), 0.0009 * sin(_held_t * 2.3), 0) + Vector3(-0.026, 0.016, -0.034) * use
	_held.rotation = HELD_ROT + Vector3(-0.25 * use, 0, 0.5 * use * sin(_use_t * 14.0))


## La máquina vibra mientras trabaja y se queda quieta.
func _run_machine(id: String) -> void:
	var m: Node3D = tool_props.get(id)
	if m == null:
		return
	var base: Vector3 = MACHINES[id]
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		m.position = base + Vector3(sin(t * 90.0), absf(sin(t * 70.0)) * 0.6, cos(t * 80.0)) * 0.0012 * (1.0 - t), 0.0, 1.0, 0.7)
	tw.tween_callback(func() -> void: m.position = base)


## El rotor es una pesa que gira libre: al dar vuelta el reloj sale lanzado, se va frenando y termina
## balanceándose hasta quedar con el contrapeso hacia abajo. Gira aunque el reloj no ande.
func _swing_rotor(delta: float) -> void:
	var slot := &"rotor" if nodes.has(&"rotor") else &"movement"  # en los antiguos va con el movimiento
	if watch == null or not watch.is_installed(slot) or not nodes.has(slot):
		return
	# Hacia dónde tira el peso, visto desde el reloj (el soporte está un pelín inclinado).
	var pull := (Vector3.DOWN + Vector3.BACK * 0.16) * rig.global_basis.orthonormalized()
	var before := WatchHands.rotor
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.016)
		left -= dt
		var to := -WatchHands.rotor
		_rotor_speed -= (pull.x * cos(to) - pull.z * sin(to)) * 70.0 * dt
		_rotor_speed = move_toward(_rotor_speed * exp(-0.75 * dt), 0.0, 0.5 * dt)
		WatchHands.rotor = wrapf(WatchHands.rotor + _rotor_speed * dt, -PI, PI)
	if train:
		train.wind_by_rotor(wrapf(WatchHands.rotor - before, -PI, PI))
	for h in nodes[slot].get_meta("agujas", []):
		if h[1] == WatchHands.ROTOR:
			(h[0] as Node3D).rotation.y = h[2] - WatchHands.rotor


## Cada cosa que gira se pone en el ángulo que le da el mecanismo.
func _run_hands() -> void:
	if train == null:
		return
	for n: PartNode in nodes.values():
		if n.has_meta("agujas") and watch.is_installed(n.slot):
			for h in n.get_meta("agujas"):
				(h[0] as Node3D).rotation.y = -(train.angle(h[1]) - h[2])
			if n.grip:
				n.aim_grip(train.angle(n.grip_kind))


func _physics_process(_delta: float) -> void:
	if not active or _covered():
		return
	var mp := get_viewport().get_mouse_position()
	var from := cam.camera.project_ray_origin(mp)
	var way := cam.camera.project_ray_normal(mp)
	var q := PhysicsRayQueryParameters3D.create(from, from + way * 3.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var found: PartNode = null
	var found_tool := ""
	if loose.held:
		_set_hovered(loose.held)
		return
	if not hit.is_empty():
		var col = hit["collider"]
		if col is PartNode and nodes.values().has(col):
			found = col
			_hover_point = hit["position"]
		elif col.has_meta("tool_id") and col.visible:
			found_tool = col.get_meta("tool_id")
	var mine := _part_under(mp, from, way, from.distance_to(hit["position"]) if not hit.is_empty() else INF, found, found_tool != "")
	if mine:
		found = mine
		found_tool = ""
	_set_hovered(found)
	_set_hovered_tool(found_tool)


## La pieza que señala el cursor: `hit` y `limit` son lo que tocó el motor. Si no toca ninguna, vale la
## pieza suelta más cercana al cursor: las de un milímetro no exigen puntería.
func _part_under(mp: Vector2, from: Vector3, way: Vector3, limit: float, hit: PartNode, taken := false) -> PartNode:
	var best := hit
	var near := limit
	var pixel := 2.0 * tan(deg_to_rad(cam.camera.fov / 2.0)) / get_viewport().get_visible_rect().size.y  # por metro
	var touched := {}
	for n: PartNode in nodes.values():
		var pad := 0.0
		if watch.is_installed(n.slot) and watch.part(n.slot).def.category == PartDef.Category.SCREW:
			pad = maxf(0.0, EASY * 0.6 * pixel * from.distance_to(n.global_position) - 0.0008)
		var d := n.ray_distance(from, way, pad)
		if d < INF:
			touched[n] = d
		if d < near:
			near = d
			best = n
	# Hundida en la que la sostiene (la minutería en la platina): gana la de encima.
	if best and watch.is_installed(best.slot):
		var on_top := watch.removal_blockers(best.slot)
		for n: PartNode in touched:
			if on_top.has(n.slot) and touched[n] - near < SUNK and LooseParts.radius(n) < LooseParts.radius(best) * 0.6:
				best = n
				break
	if best:
		_hover_point = from + way * near
	if best or taken:
		return best
	var closest := INF
	for n: PartNode in nodes.values():
		if watch.is_installed(n.slot) or n.slot == &"strap":
			continue
		var at := n.middle()
		var gap := cam.camera.unproject_position(at).distance_to(mp)
		var reach := maxf(EASY, LooseParts.radius(n) / (pixel * from.distance_to(at)))
		if gap < reach and gap < closest and not cam.camera.is_position_behind(at):
			closest = gap
			best = n
			_hover_point = at
	return best


# ---------- Internos ----------

func _set_hovered(n: PartNode) -> void:
	if n == hovered:
		return
	if hovered and is_instance_valid(hovered):
		hovered.set_highlight(false)
	hovered = n
	if n:
		n.set_highlight(true)
	_update_panel()


func _set_hovered_tool(id: String) -> void:
	if id == hovered_tool:
		return
	hovered_tool = id
	if id == "":
		hud.set_hint("")
	else:
		hud.set_hint(("Clic: Usar · %s" if WorkTools.is_machine(id) else "Clic: Coger · %s") % WorkTools.name_of(id))


func _update_panel() -> void:
	if hud == null:
		return
	if hovered == null or watch == null:
		hud.hide_part()
		return
	var slot := hovered.slot
	var err := ""
	var action := ""
	if tool == WorkTools.LOUPE:
		action = "Clic: Inspeccionar"
	elif WorkTools.is_machine(tool):
		var act := Restoration.action_for_machine(tool)
		err = Restoration.check_action(watch, slot, act)
		action = "Clic: " + String(Restoration.ACTIONS[act]["name"])
		if not BenchModes.is_practice(watch):
			action += " (%s)" % Pricing.format_money(Restoration.action_cost(act))
	elif watch.is_installed(slot):
		err = Disassembly.check_remove(watch, slot, tool)
		action = "Clic: Desmontar · Arrastrar: Agarrar"
	else:
		err = Disassembly.check_install(watch, slot, tool)
		action = "Clic: Montar · Arrastrar: Agarrar"
	var hint := action if err == "" else err
	if Restoration.check_replace(watch, slot) == "":
		hint += " · B: Recambio"
	hud.show_part(watch, slot, hint, err == "")


func _refresh() -> void:
	if hud:
		hud.set_summary(watch, exploded, flipped)
		var job := GameState.job_of(watch) if watch else {}
		hud.set_job(job, Jobs.missing(job) if not job.is_empty() else [])
		if modes.kind != BenchModes.NONE:
			hud.set_mode(modes.line())
		hud.rate_button.disabled = watch == null
		_update_panel()


func _fail(slot: StringName, err: String) -> void:
	hud.toast(err, true)
	sfx.play_sfx("error")
	nodes[slot].shake()


func _home_pos(slot: StringName) -> Vector3:
	var s := watch.slot_def(slot)
	return s.local_position + (s.explode_offset if exploded else Vector3.ZERO)


## Posición en la bandeja (local a `tray`). La correa va a su propia alfombrilla.
func _tray_pos(slot: StringName) -> Vector3:
	if slot == &"strap":
		return STRAP_SPOT - TRAY_POS + Vector3(0, 0.004, 0)
	var i := 0
	var box := _box_of(slot)
	for s in watch.model.slots:
		if s.slot == slot:
			break
		if s.removable and s.slot != &"strap" and _box_of(s.slot) == box:
			i += 1
	if box == 2:
		return TINY_POS - TRAY_POS + Vector3((i % 5) * 0.024, 0.0012, (i / 5) * 0.036)
	if box == 1:
		return INNER_POS - TRAY_POS + Vector3((i % 4) * 0.045, 0.0012, (i / 4) * 0.042)
	return Vector3((i % 3) * 0.055, 0.004, (i / 3) * 0.05)


## En qué bandeja va: 0 la grande, 1 la del movimiento, 2 la de casillas pequeñas.
func _box_of(slot: StringName) -> int:
	var c := watch.part(slot).def.category
	return 2 if c in PartDef.TINY else (1 if c in PartDef.FACE_DOWN else 0)


## Las piezas de dentro se dejan en la bandeja con la cara buena hacia arriba.
func _tray_rot(slot: StringName) -> Vector3:
	return Vector3(0, 0, PI) if watch.part(slot).def.category in PartDef.FACE_DOWN else Vector3.ZERO


## La función especial del reloj ("" si no tiene o si no se prueba).
static func function_of(w: WatchInstance) -> String:
	var look: Dictionary = PartBuilder.LOOKS[PartBuilder.style_of(w.model.slots[0].default_part)]
	return look["extras"][-1] if look.has("extras") else ""


## Hace andar la función: las agujas dan vueltas, o la sonería toca la hora.
func show_function() -> void:
	if watch == null or _demo_tween and _demo_tween.is_running():
		return
	var id := function_of(watch)
	if id == "":
		hud.toast("Este reloj solo da la hora", true)
		return
	train.look()
	if not watch.is_running() or not train.is_going():
		hud.toast("Primero tiene que andar" + (": " + train.stopped_by() if train.stopped_by() != "" else ""), true)
		sfx.play_sfx("error")
		return
	var text: Array = Complications.NAMES[id]
	hud.toast("%s. %s" % text, false, 6.0)
	_demo_tween = create_tween()
	if id != "repeater":
		if flipped != (id == "open"):
			flip()
		_demo_tween.tween_method(func(t: float) -> void: WatchHands.demo = t, 0.0, 1.0, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_demo_tween.tween_callback(func() -> void: WatchHands.demo = 0.0)
		return
	var now := Time.get_time_dict_from_system()
	var rings := Complications.chime(now["hour"], now["minute"])
	for e in [[rings.x, "gong_low", 0.55], [rings.y, "gong_both", 0.75], [rings.z, "gong_high", 0.4]]:
		for i in int(e[0]):
			_demo_tween.tween_callback(sfx.play_sfx.bind(e[1]))
			_demo_tween.tween_interval(e[2])
		_demo_tween.tween_interval(0.35)


## Herramientas físicas sobre una alfombrilla, delante del reloj.
func _build_tools() -> void:
	for i in TOOL_ORDER.size():
		var id: String = TOOL_ORDER[i]
		var p := ToolProps.build_prop(id)
		p.position = TOOL_MAT_POS + Vector3(-0.15 + i * 0.06, 0.0, 0)
		add_child(p)
		tool_props[id] = p
	for id in MACHINES:
		var m := ToolProps.build_prop(id)
		m.position = MACHINES[id]
		add_child(m)
		tool_props[id] = m


## La herramienta elegida aparece en primer plano, como si la tuvieras en la mano.
func _update_held_tool() -> void:
	if _held:
		_held.queue_free()
		_held = null
	if tool == WorkTools.HAND or cam == null or tool == "cleaner" or tool == "polisher":
		return
	_held = ToolProps.build("oiler_pen" if tool == "oiler" else tool)
	_held.position = HELD_POS + Vector3(0.02, -0.08, 0)  # entra desde abajo
	_held.rotation = HELD_ROT
	_held_t = 0.0
	_use_t = 1.0
	_held.scale = Vector3.ONE * 0.5
	cam.camera.add_child(_held)


func _build_room() -> void:
	if standalone:
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.07, 0.06, 0.05)
		env.sky = Sky.new()
		env.sky.sky_material = ProceduralSkyMaterial.new()
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(1.0, 0.9, 0.8)
		env.ambient_light_energy = 0.35
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		var we := WorldEnvironment.new()
		we.environment = env
		add_child(we)
	add_child(BenchProps.build(TRAY_POS, INNER_POS, TINY_POS, STRAP_SPOT, TOOL_MAT_POS, Vector3(0.2, 1.12, -0.14), RIG_POS))
	# La lámpara queda de lado para que su reflejo no tape la esfera.
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0.2, 1.12, -0.14)
	add_child(lamp)
	lamp.look_at(RIG_POS + Vector3(0, 0, 0.01), Vector3.FORWARD)
	lamp.light_color = Color(1.0, 0.96, 0.9)
	lamp.light_energy = 1.25
	lamp.spot_range = 1.2
	lamp.spot_angle = 45.0
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.005
	lamp.shadow_normal_bias = 0.3
	var fill := OmniLight3D.new()
	fill.position = Vector3(-0.4, 1.3, 0.8)
	fill.omni_range = 3.0
	fill.light_energy = 0.5
	fill.light_color = Color(0.8, 0.85, 1.0)
	add_child(fill)
	var probe := ReflectionProbe.new()
	probe.position = RIG_POS + Vector3(0, 0.1, 0)
	probe.size = Vector3(1.6, 1.0, 1.2)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	BenchLook.apply(self, probe, lamp, RIG_POS)

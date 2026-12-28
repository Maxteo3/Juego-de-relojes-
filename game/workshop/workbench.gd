class_name Workbench
extends Node3D
## Banco de trabajo: inspeccionar, desmontar, montar y autenticar relojes.
## Funciona solo (abre workbench.tscn con F6) o dentro de la tienda (open_bench / set_active).

signal exit_requested

const Pricing = preload("res://scripts/core/pricing.gd")

const Jobs = preload("res://scripts/core/jobs.gd")
const MODEL_PATH := "res://data/watches/diver_1968.tres"
const RIG_POS := Vector3(0, 0.792, 0)
const TRAY_POS := Vector3(0.13, 0.7745, -0.06)
## Bandeja chica, detrás de la otra: las piezas de dentro del movimiento.
const INNER_POS := Vector3(0.1175, 0.7745, -0.175)
const STRAP_SPOT := Vector3(-0.17, 0.7745, 0.02)
const TOOL_MAT_POS := Vector3(-0.2, 0.772, 0.21)
const TOOL_ORDER := ["caseback_wrench", "bezel_knife", "crystal_press", "hand_levers", "screwdriver", "loupe"]
## Máquinas de restauración y dónde están en la mesa.
const MACHINES := {"cleaner": Vector3(-0.2, 0.772, -0.2), "polisher": Vector3(0.33, 0.772, 0.17), "oiler": Vector3(0.15, 0.772, 0.19)}
const SAMPLE := "muestra-"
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


func _ready() -> void:
	standalone = get_parent() == get_tree().root
	_build_room()
	tray = Node3D.new()
	tray.name = "Tray"
	tray.position = TRAY_POS
	add_child(tray)
	rig = Node3D.new()
	rig.name = "WatchRig"
	rig.position = RIG_POS
	add_child(rig)
	cam = OrbitCamera.new()
	cam.home_target = RIG_POS
	add_child(cam)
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
	timegrapher = Timegrapher.new()
	timegrapher.sfx = sfx
	_ui_layer.add_child(timegrapher)
	timegrapher.finished.connect(_on_regulated)
	timegrapher.closed.connect(func(): cam.enabled = active)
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
		cam.camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh()
	else:
		_set_hovered(null)
		_set_hovered_tool("")
		_menu.hide()
		_parts_menu.hide()
		timegrapher.close()
		if _demo_tween:
			_demo_tween.kill()
		WatchHands.demo = 0.0


## Entrar desde la tienda: si el reloj del banco ya no está disponible, trae el primero del almacén.
func open_bench() -> void:
	var available := GameState.bench_watches()
	if watch == null or not (available.has(watch) or watch.uid.begins_with(SAMPLE)):
		var left := available.filter(func(w): return w.location == "bench")  # el que dejaste apoyado
		set_watch(left[0] if not left.is_empty() else (available[0] if not available.is_empty() else null))
	set_active(true)
	if watch == null:
		hud.toast("No tienes relojes usados. Compra un lote en el ordenador o a un vendedor.", true, 5.0)


func set_watch(w: WatchInstance) -> void:
	for n in nodes.values():
		n.queue_free()
	nodes.clear()
	hovered = null
	if watch and watch != w and watch.location == "bench":
		watch.location = "storage"
	watch = w
	exploded = false
	flipped = false
	_rotor_speed = 0.0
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
			nodes[s.slot] = n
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
	for id in WatchDisplay.FULL_WATCHES:
		if not standalone and GameState.has_license(id):
			_menu_watches.append(_sample(id))
	if _menu_watches.is_empty():
		hud.toast("No tienes más relojes en el almacén", true)
		return
	for i in _menu_watches.size():
		var w: WatchInstance = _menu_watches[i]
		var tag := "  (en el banco)" if w == watch else ""
		var job := GameState.job_of(w)
		if w.uid.begins_with(SAMPLE):
			_menu.add_item("%s · muestra de la marca, para desarmar%s" % [w.display_name(), tag], i)
			continue
		_menu.add_item("%s · %s%s" % [w.display_name(), Authenticity.status_text(w) if job.is_empty() else "Encargo de " + str(job["client"]), tag], i)
	_menu.position = Vector2i(get_viewport().get_mouse_position()) + Vector2i(10, 10)
	_menu.popup()


## Con cada licencia viene una muestra para desarmar y aprender: no se vende ni se guarda.
func _sample(id: String) -> WatchInstance:
	if watch and watch.uid == SAMPLE + id:
		return watch
	var w := WatchInstance.new(load("res://data/watches/%s.tres" % id))
	w.uid = SAMPLE + id
	w.regulated = true
	w.precision = 1.0
	for s in w.model.slots:
		var c := PartCondition.new()
		c.revealed = true
		w.parts[s.slot] = PartInstance.new(s.default_part, c)
	return w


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
	if first:
		var xp := roundi((10.0 + 15.0 * (p - Timegrapher.PASS) / (1.0 - Timegrapher.PASS)) * (1.0 + 0.1 * (GameState.level() - 1)))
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
	watch.remove(slot)
	var n: PartNode = nodes[slot]
	n.reparent(tray, true)
	n.move_to(_tray_pos(slot), _tray_rot(slot))
	sfx.play_sfx("remove")
	_refresh()
	return true


func try_install(slot: StringName) -> bool:
	var err := Disassembly.check_install(watch, slot, tool)
	if err != "":
		_fail(slot, err)
		return false
	watch.install(slot)
	var n: PartNode = nodes[slot]
	n.reparent(rig, true)
	n.move_to(_home_pos(slot))
	sfx.play_sfx("install")
	_refresh()
	return true


## Limpiar, pulir o lubricar una pieza. Cobra el consumible y da experiencia.
func restore(slot: StringName, action: String) -> bool:
	var err := Restoration.check_action(watch, slot, action)
	var cost := Restoration.action_cost(action)
	if err == "" and GameState.money < cost:
		err = "No tienes dinero (%s)" % Pricing.format_money(cost)
	if err != "":
		_fail(slot, err)
		return false
	GameState.spend(cost)
	var msg := Restoration.apply(watch, slot, action)
	GameState.add_xp(Restoration.XP_ACTION)
	sfx.play_sfx("install")
	_rebuild_part(slot, Restoration.ACTIONS[action]["machine"])
	_run_machine(Restoration.ACTIONS[action]["machine"])
	hud.toast("%s  (-%s)" % [msg, Pricing.format_money(cost)])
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
	_parts_menu.add_item("Recambio original · %s" % Pricing.format_money(Restoration.replacement_cost(p, true)), 1)
	_parts_menu.add_item("Recambio genérico · %s (baja la originalidad)" % Pricing.format_money(Restoration.replacement_cost(p, false)), 0)
	_parts_menu.position = Vector2i(get_viewport().get_mouse_position()) + Vector2i(10, 10)
	_parts_menu.popup()


func _on_parts_pick(id: int) -> void:
	buy_replacement(_parts_slot, id == 1)


func buy_replacement(slot: StringName, original: bool) -> bool:
	if watch == null or Restoration.check_replace(watch, slot) != "":
		return false
	var cost := Restoration.replacement_cost(watch.part(slot), original)
	if not GameState.spend(cost):
		hud.toast("No tienes dinero (%s)" % Pricing.format_money(cost), true)
		sfx.play_sfx("error")
		return false
	var p := Restoration.replace(watch, slot, original)
	GameState.add_xp(Restoration.XP_REPLACE)
	sfx.play_sfx("reveal")
	_rebuild_part(slot, "")
	hud.toast("Recambio %s: %s  (-%s)" % ["original" if original else "genérico", p.display_name(), Pricing.format_money(cost)])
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
	old.queue_free()
	parent.add_child(n)
	nodes[slot] = n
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
			GameState.add_xp(GameState.XP_FIND_DEFECT)
			hud.toast("¡Defecto oculto! %s  +%d XP" % [c.defect_note, GameState.XP_FIND_DEFECT], true, 4.0)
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
	if not active or timegrapher.visible:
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
			KEY_B:
				if hovered and watch:
					show_parts_menu(hovered.slot)
			KEY_ESCAPE:
				exit()
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click:
			if hovered:
				cam.focus(_hover_point)
		elif hovered_tool != "":
			select_tool(hovered_tool)
		elif hovered:
			click_part(hovered.slot)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not active:
		return
	_swing_rotor(delta)
	_run_hands()
	_move_held(delta)
	if timegrapher.visible:
		return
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
	if watch == null or not watch.is_installed(&"rotor") or not nodes.has(&"rotor"):
		return
	# Hacia dónde tira el peso, visto desde el reloj (el soporte está un pelín inclinado).
	var pull := (Vector3.DOWN + Vector3.BACK * 0.16) * rig.global_basis.orthonormalized()
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.016)
		left -= dt
		var to := -WatchHands.rotor
		_rotor_speed -= (pull.x * cos(to) - pull.z * sin(to)) * 70.0 * dt
		_rotor_speed = move_toward(_rotor_speed * exp(-0.75 * dt), 0.0, 0.5 * dt)
		WatchHands.rotor = wrapf(WatchHands.rotor + _rotor_speed * dt, -PI, PI)
	for h in nodes[&"rotor"].get_meta("agujas", []):
		(h[0] as Node3D).rotation.y = h[2] - WatchHands.rotor


## Si el reloj funciona, las agujas montadas marcan la hora y el segundero barre.
func _run_hands() -> void:
	if watch == null or not watch.is_running():
		return
	for n in nodes.values():
		if n.has_meta("agujas") and watch.is_installed(n.slot):
			for h in n.get_meta("agujas"):
				(h[0] as Node3D).rotation.y = -(WatchHands.angle(h[1]) - h[2])


func _physics_process(_delta: float) -> void:
	if not active or timegrapher.visible:
		return
	var mp := get_viewport().get_mouse_position()
	var from := cam.camera.project_ray_origin(mp)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.camera.project_ray_normal(mp) * 3.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var found: PartNode = null
	var found_tool := ""
	if not hit.is_empty():
		var col = hit["collider"]
		if col is PartNode and nodes.values().has(col):
			found = col
			_hover_point = hit["position"]
		elif col.has_meta("tool_id") and col.visible:
			found_tool = col.get_meta("tool_id")
	_set_hovered(found)
	_set_hovered_tool(found_tool)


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
		action = "Clic: %s (%s)" % [String(Restoration.ACTIONS[act]["name"]), Pricing.format_money(Restoration.action_cost(act))]
	elif watch.is_installed(slot):
		err = Disassembly.check_remove(watch, slot, tool)
		action = "Clic: Desmontar"
	else:
		err = Disassembly.check_install(watch, slot, tool)
		action = "Clic: Montar"
	var hint := action if err == "" else err
	if Restoration.check_replace(watch, slot) == "":
		hint += " · B: Recambio"
	hud.show_part(watch, slot, hint, err == "")


func _refresh() -> void:
	if hud:
		hud.set_summary(watch, exploded, flipped)
		var job := GameState.job_of(watch) if watch else {}
		hud.set_job(job, Jobs.missing(job) if not job.is_empty() else [])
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
	var inner := _is_inner(slot)
	for s in watch.model.slots:
		if s.slot == slot:
			break
		if s.removable and s.slot != &"strap" and _is_inner(s.slot) == inner:
			i += 1
	if inner:
		return INNER_POS - TRAY_POS + Vector3((i % 4) * 0.045, 0.0012, (i / 4) * 0.042)
	return Vector3((i % 3) * 0.055, 0.004, (i / 3) * 0.05)


## ¿Es una pieza de dentro del movimiento? (la platina no: va con las grandes)
func _is_inner(slot: StringName) -> bool:
	return watch.part(slot).def.category >= PartDef.Category.BARREL


## Las piezas de dentro se dejan en la bandeja con la cara buena hacia arriba.
func _tray_rot(slot: StringName) -> Vector3:
	return Vector3(0, 0, PI) if _is_inner(slot) and slot != &"module" else Vector3.ZERO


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
	if not watch.is_running():
		hud.toast("Primero tiene que andar", true)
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
	add_child(BenchProps.build(TRAY_POS, INNER_POS, STRAP_SPOT, TOOL_MAT_POS, Vector3(0.2, 1.12, -0.14), RIG_POS))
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
	fill.light_energy = 0.45
	fill.light_color = Color(0.8, 0.85, 1.0)
	add_child(fill)
	var probe := ReflectionProbe.new()
	probe.position = RIG_POS + Vector3(0, 0.1, 0)
	probe.size = Vector3(1.6, 1.0, 1.2)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)

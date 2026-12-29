extends Node3D
## Monta el barrio, la tienda, los muebles, el jugador y la interfaz, y lleva el ciclo del día.

const Geo = preload("res://scripts/world/geo.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const BoxScript = preload("res://scripts/world/box.gd")
const FurnitureBox = preload("res://scripts/world/furniture_box.gd")
const ReturnUI = preload("res://scripts/ui/return_ui.gd")
const FurnitureScript = preload("res://scripts/world/furniture.gd")
const CaseScript = preload("res://scripts/world/display_case.gd")
const UsedCaseScript = preload("res://scripts/world/used_case.gd")
const SecondRegister = preload("res://scripts/world/second_register.gd")
const UsableScript = preload("res://scripts/world/usable.gd")
const SignScript = preload("res://scripts/world/open_sign.gd")
const RegisterScript = preload("res://scripts/world/register.gd")
const CustomerScript = preload("res://scripts/world/customer.gd")
const ShellScript = preload("res://scripts/world/store_shell.gd")
const DayLight = preload("res://scripts/world/day_light.gd")
const Hood = preload("res://scripts/world/neighborhood.gd")
const StreetLife = preload("res://scripts/world/street_life.gd")
const TruckScript = preload("res://scripts/world/delivery_truck.gd")
const PlacementScript = preload("res://scripts/world/placement.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const ComputerUIScript = preload("res://scripts/ui/computer_ui.gd")
const CashCheckout = preload("res://scripts/world/cash_checkout.gd")
const CardCheckout = preload("res://scripts/world/card_checkout.gd")
const AuthView = preload("res://scripts/world/auth_view.gd")
const AuthStation = preload("res://scripts/world/auth_station.gd")
const BackRooms = preload("res://scripts/world/back_rooms.gd")
const DrawerScript = preload("res://scripts/world/watch_drawer.gd")
const Robbery = preload("res://scripts/world/robbery.gd")
const RobberyUI = preload("res://scripts/ui/robbery_ui.gd")
const RoomUI = preload("res://scripts/ui/room_ui.gd")
const SafeView = preload("res://scripts/world/safe_view.gd")
const PriceUIScript = preload("res://scripts/ui/price_ui.gd")
const JobUIScript = preload("res://scripts/ui/job_offer_ui.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")
const SellerUIScript = preload("res://scripts/ui/seller_offer_ui.gd")
const UsedCaseUIScript = preload("res://scripts/ui/used_case_ui.gd")
const SummaryScript = preload("res://scripts/ui/day_summary.gd")
const EmployeeScript = preload("res://scripts/world/employee.gd")
const Visuals = preload("res://scripts/world/visuals.gd")
const Graphics = preload("res://scripts/core/graphics.gd")
const GraphicsUI = preload("res://scripts/ui/graphics_ui.gd")
const WorkbenchScene = preload("res://workshop/workbench.tscn")
const BENCH_ORIGIN := Vector3(200, 0, 0)  # el banco se monta lejos de la tienda

enum Phase { PREP, OPEN, CLOSING, SUMMARY }

const OPEN_MINUTE := 9 * 60
const CLOSE_MINUTE := 21 * 60
const DAY_SECONDS := 240.0  # duración real de la jornada abierta
const SELLER_MIN_LEVEL := 3
const SELLER_CHANCE := 0.18
const JOB_CHANCE := 0.15
const FIRST_JOB_CHANCE := 0.35  ## si no tienes ningún encargo
## Zonas fijas donde no se pueden poner muebles (puerta, mostrador y cola, cartel). Las de la
## oficina y el almacén las da back_rooms.gd.
const RESERVED: Array = [Rect2(-1.3, 3.3, 2.6, 1.7), Rect2(1.3, 4.1, 0.8, 0.8)]
const COUNTER_ZONE := Rect2(-3.7, -1.5, 5.1, 3.6)  ## alrededor del mostrador, que se corre al ensanchar
const COUNTER_BODY := Rect2(-0.4, -1.1, 0.8, 2.2)
const SIGN_BODY := Rect2(1.6, 4.4, 0.2, 0.2)
const NAV_CELL := 0.25
const NAV_MARGIN := 0.3

## Puntos usados por los clientes.
var door_inside := Vector3(0, 0, 3.8)
var door_outside := Vector3(0, 0, 5.8)
## Carriles: por la acera y por la puerta, los que entran van por un lado y los que salen por
## el otro, para no cruzarse de frente.
const WALK_LANE := 0.45
const DOOR_LANE := 0.35

var register     ## la caja principal (ver registers())
var open_sign
var player
var hud
var computer_ui  ## la tablet (Tab)
var office_ui    ## el ordenador de la oficina
var cash         ## cobro en efectivo, sobre el mostrador
var card         ## cobro con tarjeta, en el posnet
var price_ui     ## precio, desde la vitrina
var auth         ## examen en el puesto de autenticidad
var safe_view    ## la caja fuerte o el cajón, abiertos
var watch_drawer ## cajón de relojes comprados, detrás del mostrador
var room_ui      ## compra de una instalación clausurada
var robbery_ui
var return_ui    ## devolver un mueble que está en su caja
var robbery_chance := Robbery.CHANCE
var back_rooms   ## oficina y almacén
var day_light    ## el sol, el cielo y las farolas según la hora
const CARD_CHANCE := 0.4
var seller_ui
var job_ui
var used_case_ui
var summary_ui
var graphics_ui  ## ajustes de video
var visuals      ## luz de la hora, clima y efectos
var ui_layer: CanvasLayer
var bench
var carry: WatchCarry  ## el reloj que lleva el jugador en la mano
var placement
var shell: Node3D
var _built_for := 0  ## ampliación con la que están puestos los muebles y el mostrador
var furniture_root: Node3D
var truck = null
var pending_deliveries: Array = []
var employees := {}         ## id -> empleado en la tienda
var bench_changed := false  ## un empleado ha tocado el reloj del banco: hay que volver a dibujarlo
var nav_version := 0        ## cambia con cada mueble que se mueve
var phase := Phase.PREP
var clock := float(OPEN_MINUTE)
var _spawn_timer := 2.0
var _nav: AStarGrid2D
var _nav_origin := Vector2.ZERO


func _ready() -> void:
	_setup_input()
	GameState.load_game()
	Graphics.load_settings()
	_build_environment()
	Hood.build(self)
	shell = ShellScript.build(self, GameState.expansion, GameState.design, GameState.store_name)
	_build_fixtures()
	furniture_root = Node3D.new()
	furniture_root.name = "Furniture"
	add_child(furniture_root)
	_build_ui()
	_build_bench()
	var door := AutoDoor.new()
	add_child(door)
	door.setup(player)
	var street := StreetLife.new()
	street.name = "Calle"
	street.player = player
	add_child(street)
	placement = PlacementScript.new()
	placement.main = self
	add_child(placement)
	placement.finished.connect(_on_placement_finished)
	_restore_world()
	carry.sync_bench()
	_rebuild_nav()
	CustomerScript.warm_models()
	StaffLook.warm()
	TruckRig.warm()
	WatchDisplay.warm(WatchDisplay.all_ids())
	AutoRig.warm("mueble_plant", AutoRig.PLANT_FIT, "plant")
	GameState.box_delivered.connect(_on_box_ordered)
	GameState.level_up.connect(_on_level_up)
	_sync_staff(false)
	GameState.staff_changed.connect(_sync_staff)
	GameState.design_changed.connect(_rebuild_shell)
	visuals.setup(self, day_light)
	graphics_ui.changed.connect(visuals.apply)
	hud.set_clock(OPEN_MINUTE)
	_update_status()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.toast("Día %d. Prepara la tienda y abre con el cartel de la puerta." % GameState.day, 6.0)


# ---------- Entrada ----------

func _setup_input() -> void:
	var keys := {"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A,
		"move_right": KEY_D, "interact": KEY_E, "drop": KEY_G}
	for action in keys:
		_add_key(action, keys[action])
	_add_key("move_forward", KEY_UP)
	_add_key("move_back", KEY_DOWN)
	_add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_RIGHT)
	if not InputMap.has_action("place"):
		InputMap.add_action("place")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("place", mb)


func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


## Va antes que el jugador: el modo colocar y la tecla M tienen prioridad.
func _input(event: InputEvent) -> void:
	if placement.active:
		if placement.handle_input(event) or event.is_action_pressed("interact") or event.is_action_pressed("drop"):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:  # saca la tablet (la guarda computer_ui.gd)
		if not player.frozen and not bench.active and not _any_panel_open():
			_open_computer()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		if not player.frozen and player.held_box == null and player.held_watch == null:
			var f = player.looked_at
			if f and f.is_in_group("furniture"):
				start_move(f)
				get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and not player.frozen:
		var at = player.looked_at if is_instance_valid(player.looked_at) else null
		if event.keycode == KEY_B and player.held_box == null and player.held_watch == null and at and at.is_in_group("furniture"):
			pack(at)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_X:
			var b = player.held_box if player.held_box else at
			if b and b.is_in_group("furniture_boxes"):
				_open_panel()
				return_ui.open_for(b)
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if auth.active:  # vuelve con el vendedor, si había uno esperando
			auth.close_panel()
		elif _any_panel_open():
			for p in _panels():
				p.close_panel()
		elif not player.frozen:
			_open_panel()
			graphics_ui.open_panel()
		get_viewport().set_input_as_handled()


func _panels() -> Array:
	return [computer_ui, office_ui, cash, card, auth, safe_view, seller_ui, job_ui, used_case_ui, price_ui, graphics_ui, summary_ui, room_ui, robbery_ui, return_ui]


func _any_panel_open() -> bool:
	if cash.active or card.active or auth.active or safe_view.active:
		return true
	for p in _panels():
		if p not in [cash, card, auth, safe_view] and p.visible:
			return true
	return false


# ---------- Construcción ----------

func _build_environment() -> void:
	day_light = DayLight.new()
	day_light.name = "Luz"
	day_light.time_fn = func() -> float: return 780.0 if bench and bench.active else clock  # en el banco, siempre luz de día
	add_child(day_light)
	visuals = Visuals.new()
	visuals.name = "Aspecto"
	add_child(visuals)


## Pone el modelo realista `id` (largo en X y con el frente a +Z) llenando `fit` y girado
## para que su frente mire a -X, hacia la tienda. Devuelve false si no hay modelo.
func _fixture_model(parent: Node3D, id: String, fit: Vector3) -> Node3D:
	var m := ModelLibrary.instance(id, fit, true)
	if m == null:
		return null
	m.rotation.y = -PI / 2
	parent.add_child(m)
	return m


## Dónde va el mostrador: a la misma distancia de la pared derecha, que se aleja al ampliar.
func _counter_at() -> Vector3:
	return Vector3(ShellScript.half(GameState.expansion) - 1.4, 0, 1.2)


func _around_counter(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(register.position.x, register.position.z), r.size)


func reserved() -> Array:
	return RESERVED + [_around_counter(COUNTER_ZONE)] + back_rooms.reserved()


## Obstáculos fijos para quien camina.
func fixed_obstacles() -> Array:
	return [_around_counter(COUNTER_BODY), SIGN_BODY] + back_rooms.obstacles()


## Lo que no se mueve: mostrador, cartel de abrir y ordenador de la oficina.
func _build_fixtures() -> void:
	register = RegisterScript.new()
	register.position = _counter_at()
	_built_for = GameState.expansion
	add_child(register)
	register.build()
	Geo.box_shape(register, Vector3(0.8, 1.3, 2.2), Vector3(0, 0.65, 0))
	register.queue_points = [Vector3(-0.9, 0, 0), Vector3(-1.7, 0, 0), Vector3(-2.5, 0, 0),
		Vector3(-3.3, 0, 0), Vector3(-3.3, 0, 0.8), Vector3(-3.3, 0, 1.6)]
	register.add_side()
	register.on_checkout = _open_checkout
	watch_drawer = DrawerScript.new()  # en la cara de atrás del mostrador, bajo el tablero
	watch_drawer.position = Vector3(0.39, 0.77, -0.3)
	watch_drawer.rotation.y = PI / 2.0
	register.add_child(watch_drawer)
	watch_drawer.on_use = _open_drawer
	var pc = UsableScript.new()
	# Mesa a 0,9 m: en el modelo la mesa está al 63 % del alto (encima va el monitor).
	var desk := _fixture_model(pc, "escritorio_pc", Vector3(1.2, 0.9 / 0.63, 0.8))
	if desk:
		var screen := PcScreen.new()
		screen.time_fn = func() -> float: return clock
		screen.position = Vector3(0.004, 1.222, -0.1755)
		desk.add_child(screen)
	else:
		Geo.box_mesh(pc, Vector3(0.8, 0.9, 1.2), Vector3(0, 0.45, 0), Color(0.45, 0.32, 0.22))
		Geo.box_mesh(pc, Vector3(0.1, 0.45, 0.7), Vector3(0.1, 1.15, 0), Color(0.1, 0.1, 0.12))
		Geo.box_mesh(pc, Vector3(0.02, 0.38, 0.62), Vector3(0.04, 1.15, 0), Color(0.3, 0.6, 0.95))
	Geo.box_shape(pc, Vector3(0.8, 1.4, 1.2), Vector3(0, 0.7, 0))
	pc.prompt_fn = _pc_prompt
	pc.on_use = _open_office
	pc.rotation.y = PI / 2.0  # el modelo mira a -X; en la oficina, hacia la puerta
	pc.position = BackRooms.DESK
	open_sign = SignScript.new()
	open_sign.position = Vector3(1.7, 0, 4.5)
	add_child(open_sign)
	open_sign.prompt_fn = _sign_prompt
	open_sign.on_use = _open_store
	player = PlayerScript.new()
	player.position = Vector3(0, 0.1, 1.5)
	add_child(player)
	back_rooms = BackRooms.new()
	back_rooms.name = "Trastienda"
	add_child(back_rooms)
	back_rooms.setup(self, player)
	back_rooms.add_child(pc)
	back_rooms.sync_expansion()
	back_rooms.safe.on_use = _open_safe


func _pc_prompt() -> String:
	return "E: Usar"


func _sign_prompt() -> String:
	return "E: Abrir la tienda" if phase == Phase.PREP else ""


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	hud = HudScript.new()
	ui_layer.add_child(hud)
	computer_ui = ComputerUIScript.new()
	ui_layer.add_child(computer_ui)
	computer_ui.time_fn = func() -> float: return clock
	computer_ui.message.connect(hud.toast)
	office_ui = ComputerUIScript.new()
	office_ui.office = true
	office_ui.time_fn = computer_ui.time_fn
	ui_layer.add_child(office_ui)
	office_ui.message.connect(hud.toast)
	computer_ui.buy_furniture.connect(_on_buy_furniture)
	computer_ui.expansion_bought.connect(_on_expansion_bought)
	computer_ui.expansion.room_bought.connect(_on_room_bought)
	cash = CashCheckout.new()
	cash.store = self
	add_child(cash)
	card = CardCheckout.new()
	card.store = self
	add_child(card)
	card.place_terminal(register)
	auth = AuthView.new()
	auth.store = self
	add_child(auth)
	safe_view = SafeView.new()
	safe_view.store = self
	add_child(safe_view)
	seller_ui = SellerUIScript.new()
	ui_layer.add_child(seller_ui)
	seller_ui.to_station.connect(_examine_for_seller)
	job_ui = JobUIScript.new()
	ui_layer.add_child(job_ui)
	price_ui = PriceUIScript.new()
	ui_layer.add_child(price_ui)
	used_case_ui = UsedCaseUIScript.new()
	ui_layer.add_child(used_case_ui)
	graphics_ui = GraphicsUI.new()
	ui_layer.add_child(graphics_ui)
	room_ui = RoomUI.new()
	ui_layer.add_child(room_ui)
	room_ui.bought.connect(_on_room_bought)
	robbery_ui = RobberyUI.new()
	ui_layer.add_child(robbery_ui)
	return_ui = ReturnUI.new()
	ui_layer.add_child(return_ui)
	return_ui.returned.connect(_on_returned)
	summary_ui = SummaryScript.new()
	ui_layer.add_child(summary_ui)
	summary_ui.next_day_pressed.connect(_start_next_day)
	for p in [computer_ui, office_ui, cash, card, auth, safe_view, seller_ui, job_ui, used_case_ui, price_ui, graphics_ui, room_ui, robbery_ui, return_ui]:
		p.closed.connect(_on_panel_closed)
	player.prompt_changed.connect(hud.set_prompt)


func _build_bench() -> void:
	bench = WorkbenchScene.instantiate()
	bench.position = BENCH_ORIGIN
	add_child(bench)
	bench.exit_requested.connect(_exit_bench)
	carry = WatchCarry.new()
	add_child(carry)
	carry.setup(self)


func _enter_bench() -> void:
	if carry.watch:  # primero lo apoya y después se abre
		player.frozen = true
		hud.set_prompt("")
		carry.put_on_bench(_enter_bench)
		return
	if bench_changed and bench.watch:
		bench.set_watch(bench.watch)
	bench_changed = false
	player.frozen = true
	hud.set_prompt("")
	ui_layer.visible = false
	bench.open_bench()


func _exit_bench() -> void:
	bench.set_active(false)
	carry.sync_bench()
	ui_layer.visible = true
	player.camera.make_current()
	player.frozen = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------- Muebles ----------

func furniture_nodes() -> Array:
	return furniture_root.get_children().filter(func(n): return not n.is_queued_for_deletion())


func cases() -> Array:
	return furniture_nodes().filter(func(n): return n.is_in_group("cases"))


func used_cases() -> Array:
	return furniture_nodes().filter(func(n): return n.is_in_group("used_cases"))


## Vitrinas donde un cliente puede mirar (nuevas y de ocasión).
func sale_points() -> Array:
	return furniture_nodes().filter(func(n): return n.is_in_group("cases") or n.is_in_group("used_cases"))


func spawn_furniture(entry: Dictionary):
	var def := Furn.get_def(str(entry["type"]))
	if def.is_empty():
		return null
	var f
	match def["kind"]:
		"case":
			f = CaseScript.new()
		"used_case":
			f = UsedCaseScript.new()
		"auth":
			f = AuthStation.new()
		"register":
			f = SecondRegister.new()
		_:
			f = FurnitureScript.new()
	f.position = Vector3(float(entry["x"]), 0, float(entry["z"]))
	furniture_root.add_child(f)
	f.setup(def, int(entry["uid"]))
	f.set_rot_steps(int(entry.get("rot", 0)))
	match def["kind"]:
		"case":
			f.on_price = _open_price
			if entry.has("stock_id"):
				f.set_stock(str(entry["stock_id"]), int(entry["stock_count"]))
		"used_case":
			f.on_open = _open_used_case
		"workbench":
			f.on_use = _enter_bench
		"auth":
			f.on_use = _open_station
		"register":
			f.reg.on_checkout = _open_checkout
			card.place_terminal(f.reg)
	return f


func _sync_furniture() -> void:
	GameState.furniture = []
	for f in furniture_nodes():
		GameState.furniture.append(f.to_save())


func _on_buy_furniture(id: String) -> void:
	var err := GameState.furniture_error(id)
	if err != "":
		hud.toast(err)
		return
	GameState.pay_furniture(id)
	hud.toast("Has comprado: %s (%s)." % [Furn.get_def(id)["name"], Pricing.format_money(int(Furn.get_def(id)["cost"]))])
	computer_ui.close_panel()
	open_box(_box_up(id, false))


# ---------- Muebles en cajas ----------

## Una caja con el mueble `type`, en los brazos del jugador o, si ya lleva algo, a su lado.
func _box_up(type: String, used: bool):
	var b = FurnitureBox.new()
	add_child(b)
	b.setup_furniture(type, used)
	b.position = player.global_position + Vector3(0, 0.6, 0) - player.global_basis.z * 0.8
	if player.held_box == null and player.held_watch == null:
		player.pick_up(b)
		return b
	var at := drop_spot(player.rotation.y, b)
	b.position = at["pos"] if not at.is_empty() else _free_box_spot(b)
	b.rotation.y = at.get("turn", 0.0)
	return b


## Coloca lo que hay en la caja.
func open_box(b) -> void:
	placement.start_box(b)
	hud.set_mode("Clic: Colocar · R: Girar · Esc: Dejar en la caja")


## Guarda un mueble en una caja. Los relojes nuevos que tenga quedan en otra, ahí mismo; los usados van
## al cajón o a la caja fuerte.
func pack(f) -> bool:
	var kind: String = f.def["kind"]
	if kind == "register":
		if not f.reg.queue.is_empty():
			hud.toast("Hay clientes en esa caja: guárdala cuando se vayan.")
			return false
		if GameState.all_in("cajero").size() > 1:
			hud.toast("Tienes dos cajeros: cambia a uno de puesto antes de guardar la segunda caja.", 5.0)
			return false
	if kind == "used_case" and f.displayed().size() > GameState.used_free():
		hud.toast("No hay sitio en el cajón para los %d relojes de la vitrina." % f.displayed().size(), 5.0)
		return false
	var at: Vector3 = f.position
	var turn: float = f.rotation.y
	if kind == "used_case":
		for i in f.capacity:
			f.remove_at(i)
		GameState.inventory_changed.emit()
	elif kind == "register":
		cash.forget(f.reg)
		card.forget(f.reg)
	# Que nadie se quede yendo a un mueble que ya no está.
	for c in get_tree().get_nodes_in_group("customers"):
		c.visited.erase(f)
		if c.target_case == f:
			c.target_case = null
		if kind == "register" and c.register == f.reg:
			c.register = null
	for e in employees.values():
		if e._case == f:
			e._case = null
		if kind == "register" and e.till == f.reg:
			e.till = register
	var watches := {"id": f.watch_id, "count": f.count} if kind == "case" and f.count > 0 else {}
	furniture_root.remove_child(f)
	f.queue_free()
	_sync_furniture()
	carry.sync_bench()
	_rebuild_nav()
	if not watches.is_empty():
		var w = _make_box(watches["id"], watches["count"])
		var spot := Vector3(at.x, BoxScript.SIZE.y / 2.0, at.z)
		w.rotation.y = turn
		w.fall_to(spot + Vector3(0, 0.5, 0), spot)
	_box_up(f.type_id, true)
	hud.toast("Guardaste en su caja: %s.%s" % [f.def["name"], " Los relojes quedaron en otra, en el suelo." if not watches.is_empty() else ""], 4.0)
	return true


func _remove_box(b) -> void:
	player.release_box(b)
	b.remove_from_group("boxes")
	b.remove_from_group("furniture_boxes")
	b.collision_layer = 0
	b.queue_free()
	settle_boxes.call_deferred()


func _on_returned(b) -> void:
	var cents: int = b.refund()
	var title: String = b.def()["name"]
	_remove_box(b)
	GameState.refund(cents)
	hud.toast("Devolviste: %s. Te dieron %s." % [title, Pricing.format_money(cents)], 4.0)


func start_move(f) -> void:
	if f.def["kind"] == "register" and not f.reg.queue.is_empty():
		hud.toast("Hay clientes en esa caja: muévela cuando se vayan.")
		return
	placement.start_move(f)
	hud.set_mode("Clic: Dejar · R: Girar · B: Guardar en caja · Esc: Cancelar")


func _on_placement_finished() -> void:
	hud.set_mode("")
	carry.sync_bench()


## Las partes de la tienda que puedes usar: el salón y, si las compraste, la oficina y el almacén.
func open_zones() -> Array:
	var out: Array = [ShellScript.interior(GameState.expansion)]
	if GameState.has_room("office"):
		out.append(ShellScript.office(GameState.expansion))
	if GameState.has_room("storage"):
		out.append(ShellScript.storage(GameState.expansion))
	return out


## ¿Cabe un mueble aquí? Dentro del local, fuera de zonas reservadas, sin tocar otros muebles
## y con su frente libre (y sin tapar el frente de los demás).
func can_place(def: Dictionary, pos: Vector3, rot: int, ignore_uid := -1) -> bool:
	var size := Furn.size_of(def)
	var fp := Furn.footprint(size, pos, rot)
	var free := Furn.clear_zones(def, pos, rot)
	var zones := open_zones()
	if def["kind"] in ["case", "used_case", "register"]:  # vitrinas y cajas, solo en el salón: a las otras no entran clientes
		zones = zones.slice(0, 1)
	if not zones.any(func(z): return z.encloses(fp) and free.all(func(fz): return z.encloses(fz))):
		return false
	for r in reserved():
		if r.intersects(fp) or (def["kind"] == "register" and free.any(func(fz): return r.intersects(fz))):
			return false
	for b in _loose_boxes().filter(func(b): return b != placement.box):  # no se tapa una caja con un mueble
		var at: Vector3 = b.resting()
		if fp.grow(0.2).has_point(Vector2(at.x, at.z)):
			return false
	var pp: Vector3 = player.global_position
	if Rect2(pp.x - 0.35, pp.z - 0.35, 0.7, 0.7).intersects(fp):
		return false
	for f in furniture_nodes():
		if f.uid == ignore_uid:
			continue
		var ofp: Rect2 = f.footprint()
		if ofp.grow(0.3).intersects(fp):
			return false
		if free.any(func(fz): return ofp.intersects(fz)):
			return false
		if f.clear_zones().any(func(fz): return fz.intersects(fp)):
			return false
	return true


## Lo llama el modo colocar al confirmar: mueve `moving` o saca el mueble de su caja `from`.
func finish_placement(def: Dictionary, pos: Vector3, rot: int, moving, from) -> bool:
	if not can_place(def, pos, rot, moving.uid if moving else -1):
		return false
	if moving:
		moving.position = pos
		moving.set_rot_steps(rot)
		moving.visible = true
		moving.collision_layer = 1
		moving.settle()
		hud.toast("%s movida." % def["name"])
	else:
		_remove_box(from)
		spawn_furniture({"uid": GameState.new_uid(), "type": def["id"], "x": pos.x, "z": pos.z, "rot": rot}).settle()
	_sync_furniture()
	_rebuild_nav()
	return true


func _on_expansion_bought() -> void:
	if ShellScript.has_rooms(GameState.expansion - 1):
		var wall := ShellScript.back_z(GameState.expansion - 1)
		_push_back(wall, ShellScript.back_z(GameState.expansion) - wall)
	_spread_sides()
	back_rooms.sync_expansion()
	_rebuild_shell()
	_rebuild_nav()
	register.update_positions()


## Al ensancharse, el mostrador y lo que estaba contra las paredes de los lados se corren con ellas.
func _spread_sides() -> void:
	var d: float = _counter_at().x - register.position.x
	if d <= 0.0:
		return
	var was := _built_for
	var wall := ShellScript.back_z(was)
	for f in furniture_nodes():
		if f.position.z > wall:
			f.position.x += Furn.side_shift(f.footprint(), was, GameState.expansion)
	# Quien esté detrás del mostrador (y las cajas que haya ahí) va con él.
	for n in _loose_boxes() + employees.values() + [player]:
		if n is BoxScript and n.spot.is_finite():
			n.stay()
		if n.position.x > register.position.x - 0.8 and absf(n.position.z - register.position.z) < 2.0:
			n.position.x += d
			if n is EmployeeScript:
				n.path = []
	register.position = _counter_at()
	_built_for = GameState.expansion
	_sync_furniture()


## Al ampliar, la oficina y el almacén (lo que está detrás de `wall`) se corren enteros hacia atrás,
## con sus muebles, sus cajas y quien esté dentro.
func _push_back(wall: float, dz: float) -> void:
	var inside: Array = furniture_nodes() + _loose_boxes() + _shelved() + employees.values() + [player]
	for n in inside:
		if n is BoxScript and n.spot.is_finite():
			n.stay()
		if n.position.z < wall:
			n.position.z += dz
			if n is EmployeeScript:
				n.path = []
	_sync_furniture()


## Vuelve a montar el local: por una ampliación, una remodelación o un nombre nuevo.
func _rebuild_shell() -> void:
	shell.queue_free()
	shell = ShellScript.build(self, GameState.expansion, GameState.design, GameState.store_name)
	visuals.shell_changed()


# ---------- Navegación de los clientes (rejilla A*) ----------

func _rebuild_nav() -> void:
	nav_version += 1
	var far := ShellScript.far_z(GameState.expansion)
	var bz := ShellScript.back_z(GameState.expansion)
	var half := ShellScript.half(GameState.expansion)
	_nav_origin = Vector2(-half, far)
	_nav = AStarGrid2D.new()
	var w := int(ceil(half * 2.0 / NAV_CELL))
	var h := int(ceil((5.0 - _nav_origin.y) / NAV_CELL))
	_nav.region = Rect2i(0, 0, w, h)
	_nav.cell_size = Vector2(NAV_CELL, NAV_CELL)
	_nav.offset = _nav_origin + Vector2(NAV_CELL, NAV_CELL) / 2.0
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	var blocked: Array = []
	blocked.append_array(fixed_obstacles())
	var walls := ShellScript.inner_walls(GameState.expansion)
	for f in furniture_nodes():
		if f.visible:
			blocked.append(f.footprint())
	for x in w:
		for y in h:
			var c := _nav.offset + Vector2(x, y) * NAV_CELL
			var solid := absf(c.x) > (half if c.y > bz else ShellScript.ROOMS_HALF) - 0.25 or c.y < far + 0.35 or c.y > 4.85 \
				or walls.any(func(r): return r.grow(0.25).has_point(c))
			if not solid:
				for r in blocked:
					if r.grow(NAV_MARGIN).has_point(c):
						solid = true
						break
			if solid:
				_nav.set_point_solid(Vector2i(x, y), true)


func _cell(p: Vector3) -> Vector2i:
	var c := Vector2i(floori((p.x - _nav_origin.x) / NAV_CELL), floori((p.z - _nav_origin.y) / NAV_CELL))
	return c.clamp(_nav.region.position, _nav.region.end - Vector2i.ONE)


func _nearest_free(c: Vector2i) -> Vector2i:
	if not _nav.is_point_solid(c):
		return c
	for r in range(1, 12):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if _nav.is_in_boundsv(n) and not _nav.is_point_solid(n):
					return n
	return c


## Camino dentro de la tienda evitando muebles. Devuelve puntos (y = 0).
func nav_path(from: Vector3, to: Vector3) -> Array:
	var a := _nearest_free(_cell(from))
	var b := _nearest_free(_cell(to))
	var pts := _nav.get_point_path(a, b, true)
	var out: Array = []
	var prev_dir := Vector2.ZERO
	for i in pts.size():
		if i == 0:
			continue
		var p: Vector2 = pts[i]
		var dir := (p - pts[i - 1]).normalized()
		if i > 1 and dir.is_equal_approx(prev_dir) and not out.is_empty():
			out[out.size() - 1] = Vector3(p.x, 0, p.y)
		else:
			out.append(Vector3(p.x, 0, p.y))
		prev_dir = dir
	if b == _cell(to):
		out.append(Vector3(to.x, 0, to.z))
	return out


## Desde la acera hasta dentro de la puerta.
func entry_path(from: Vector3) -> Array:
	return [Vector3(signf(from.x) * 0.5, 0, Hood.WALK_Z - WALK_LANE), door_outside + Vector3(-DOOR_LANE, 0, 0),
		door_inside + Vector3(-DOOR_LANE, 0, 0)]


## Desde la puerta hasta perderse por la calle.
func exit_path() -> Array:
	var side := -1.0 if randf() < 0.5 else 1.0
	return [door_outside + Vector3(DOOR_LANE, 0, 0), Vector3(side * 0.5, 0, Hood.WALK_Z + WALK_LANE),
		Vector3(side * 22.0, 0, Hood.WALK_Z + WALK_LANE)]


## Por dónde se sale por la puerta desde dentro (el carril de salida).
func exit_door_inside() -> Vector3:
	return door_inside + Vector3(DOOR_LANE, 0, 0)


# ---------- Stock y repartos ----------

func _restore_world() -> void:
	for e in GameState.furniture:
		spawn_furniture(e)
	for w in GameState.used_inventory:
		if w.location.begins_with("case:"):
			var parts: PackedStringArray = w.location.split(":")
			var placed := false
			if parts.size() == 3:
				for c in used_cases():
					if c.uid == int(parts[1]):
						placed = c.place(w, int(parts[2]))
			if not placed:
				w.location = "storage"
		elif w.location == "hand":  # se guardó la partida con el reloj en la mano
			w.location = "storage"
	_unblock_doors()
	var saved: Array = GameState.boxes.duplicate()
	saved.sort_custom(func(a, b): return float(a.get("y", 0.0)) < float(b.get("y", 0.0)))  # las de abajo, primero
	for b in saved:
		_restore_box(b)


## Las cajas vuelven a donde las dejaste; las que no tengan sitio, a la zona de entrega.
func _restore_box(b: Dictionary) -> void:
	var box = FurnitureBox.new() if b.has("furniture") else BoxScript.new()
	add_child(box)
	if b.has("furniture"):
		box.setup_furniture(b["furniture"], b["used"])
	else:
		box.setup(b["id"], int(b["count"]))
	var i := int(b.get("shelf", -1))
	if i >= 0 and i < shelf_count() and box_on_shelf(i) == null:
		box.shelf = i
		box.position = shelf_at(i)
		return
	if b.has("x"):
		var p := Vector3(b["x"], 0, b["z"])
		var turn := float(b["rot"])
		p.y = rest_height(p, turn, box)
		if p.y < 1.8 and _open_floor(p):
			box.position = p
			box.rotation.y = turn
			return
	box.position = _free_box_spot(box)


## Suelo donde puede haber una caja: la vereda o dentro, sin tocar paredes ni muebles.
func _open_floor(p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	if p.z > 5.3:
		return absf(p.x) < 20.0 and p.z < Hood.SIDEWALK_Z.y
	var room := open_zones().any(func(r): return r.grow(-0.19).has_point(at))
	var busy: Array = fixed_obstacles() + furniture_nodes().map(func(f): return f.footprint())
	return room and not back_rooms.in_doorway(p) and not busy.any(func(r): return r.grow(0.19).has_point(at))


## Partidas anteriores: aparta los muebles que tapen las puertas, y saca los que hayan
## quedado en una habitación clausurada.
func _unblock_doors() -> void:
	var inside := ShellScript.interior(GameState.expansion)
	var moved := 0
	for f in furniture_nodes():
		var fp: Rect2 = f.footprint()
		if not reserved().any(func(r): return r.intersects(fp)) and open_zones().any(func(z): return z.grow(0.1).encloses(fp)):
			continue
		var best := Vector3.INF
		var x := inside.position.x
		while x < inside.end.x:
			var z := inside.position.y
			while z < inside.end.y:
				var p := Vector3(snappedf(x, 0.25), 0, snappedf(z, 0.25))
				if p.distance_to(f.position) < best.distance_to(f.position) and can_place(f.def, p, f.rot_steps, f.uid):
					best = p
				z += 0.25
			x += 0.25
		if best.is_finite():
			f.position = best
			moved += 1
	if moved > 0:
		_sync_furniture()


func _collect_state() -> void:
	_sync_furniture()
	GameState.boxes = []
	for b in get_tree().get_nodes_in_group("boxes"):
		if not b.is_queued_for_deletion() and b.count > 0:
			var e: Dictionary = b.to_save()
			if b.shelf >= 0:
				e["shelf"] = b.shelf
			elif b.get_parent() == self:  # las que lleva alguien vuelven a la zona de entrega
				var p: Vector3 = b.resting()
				e.merge({"x": snappedf(p.x, 0.001), "y": snappedf(p.y, 0.001), "z": snappedf(p.z, 0.001), "rot": snappedf(b.rotation.y, 0.001)})
			GameState.boxes.append(e)
	for d in pending_deliveries:
		GameState.boxes.append({"id": d["id"], "count": d["qty"]})


func _on_box_ordered(id: String, qty: int) -> void:
	pending_deliveries.append({"id": id, "qty": qty})
	if truck == null:
		truck = TruckScript.new()
		add_child(truck)
		truck.setup(self)


func truck_finished() -> void:
	truck = null
	if not pending_deliveries.is_empty():
		_on_box_ordered.call_deferred(pending_deliveries[0]["id"], pending_deliveries[0]["qty"])
		pending_deliveries.pop_front()


## El camión deja una caja: sale de la parte de atrás y cae en la zona de entrega.
func spawn_delivered_box(id: String, qty: int, from: Vector3, via := Vector3.INF) -> void:
	var b = _make_box(id, qty)
	var target: Vector3 = b.position
	# Sale por la puerta trasera del camión y cae en arco en la zona de entrega.
	var start := via if via.is_finite() else from
	var d := Vector2(target.x - start.x, target.z - start.z).length()
	b.fall_to(from, target, 0.5 + d * 0.06, clampf(0.35 + d * 0.07, 0.45, 0.85), via)


func _make_box(id: String, qty: int):
	var b = BoxScript.new()
	add_child(b)
	b.setup(id, qty)
	b.position = _free_box_spot(b)
	return b


## Hueco libre en la zona de entrega. Cuenta también las cajas que aún van por el aire, para que
## cada una caiga al costado de la anterior.
func _free_box_spot(ignore = null) -> Vector3:
	var r: Rect2 = Hood.DELIVERY_RECT
	var best := Vector3.INF
	for n in 15:
		var p := Vector3(r.position.x + 0.35 + (n % 5) * 0.65, 0, r.position.y + 0.3 + (n / 5) * 0.5)
		p.y = rest_height(p, 0.0, ignore)
		if p.y < best.y:  # el montón más bajo
			best = p
	return best if best.is_finite() else Vector3(r.get_center().x, BoxScript.SIZE.y / 2.0, r.end.y + 0.4)


## Altura a la que queda una caja puesta en `p` con el giro `turn`: en el suelo o encima de otra.
## INF si se apoyaría a medias (se caería).
func rest_height(p: Vector3, turn := 0.0, ignore = null) -> float:
	var under = null
	for b in _loose_boxes():
		if b != ignore and BoxScript.overlap(p, turn, b.resting(), b.rotation.y) \
				and (under == null or b.resting().y > under.resting().y):
			under = b
	if under == null:
		return BoxScript.SIZE.y / 2.0
	var c: Vector3 = (p - under.resting()).rotated(Vector3.UP, -under.rotation.y)
	if absf(c.x) > BoxScript.SIZE.x / 2.0 - 0.04 or absf(c.z) > BoxScript.SIZE.z / 2.0 - 0.04:
		return INF
	return under.resting().y + BoxScript.SIZE.y


## Las cajas que están en el suelo (o cayendo), no las que lleva alguien.
func _loose_boxes() -> Array:
	return get_tree().get_nodes_in_group("boxes").filter(func(b): return b.get_parent() == self and b.shelf < 0 and not b.is_queued_for_deletion())


# ---------- Estanterías del almacén ----------

## 0 mientras el almacén está clausurado.
func shelf_count() -> int:
	return back_rooms.racks.size() * back_rooms.RackScript.SLOTS if GameState.has_room("storage") else 0


## Centro del hueco `i`.
func shelf_at(i: int) -> Vector3:
	var n: int = back_rooms.RackScript.SLOTS
	return back_rooms.racks[i / n].slot_at(i % n)


func _shelved() -> Array:
	return get_tree().get_nodes_in_group("boxes").filter(func(b): return b.shelf >= 0 and not b.is_queued_for_deletion())


func box_on_shelf(i: int):
	for b in _shelved():
		if b.shelf == i:
			return b
	return null


## Primer hueco libre (-1 si están todos ocupados).
func free_shelf() -> int:
	for i in shelf_count():
		if box_on_shelf(i) == null:
			return i
	return -1


## Guarda una caja, con lo que tenga dentro, en el hueco `i`.
func shelve(b, i: int) -> void:
	b.reparent(self, true)
	b.rotation = Vector3.ZERO
	b.set_held(false)
	b.shelf = i
	var to := shelf_at(i)
	b.fall_to(to + Vector3(0, 0.06, 0.5), to, 0.0, 0.22)


## Dónde puede soltar el jugador su caja: delante si cabe y, si hay una pared o un mueble, más cerca
## o a un lado. Devuelve {"pos", "turn"}, o {} si no hay sitio.
func drop_spot(turn: float, box) -> Dictionary:
	var me: Vector3 = player.global_position
	for a: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 150.0, -150.0, 180.0]:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, turn + deg_to_rad(a))
		for t: float in [turn, snappedf(turn, PI / 2.0)]:  # torcida como el jugador, o recta con la pared
			for d: float in [0.9, 0.75, 0.65, 0.57]:
				var p := me + dir * d
				p.y = rest_height(p, t, box)
				if p.y < 1.1 and not back_rooms.in_doorway(p) and BoxScript.gap(p, t, me) > 0.32 and _box_clear(p, t, me):
					return {"pos": p, "turn": t}
	return {}


## ¿Está libre de paredes y muebles el sitio `p`, y también el camino desde el jugador?
func _box_clear(p: Vector3, turn: float, from: Vector3) -> bool:
	var skip: Array[RID] = [player.get_rid()]
	for b in get_tree().get_nodes_in_group("boxes"):
		skip.append(b.get_rid())
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(from.x, p.y, from.z), p)
	ray.exclude = skip
	if not space.intersect_ray(ray).is_empty():
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = BoxScript.SIZE + Vector3(0.02, -0.08, 0.02)
	q.shape = shape
	q.transform = Transform3D(Basis(Vector3.UP, turn), p)
	q.exclude = skip
	return space.intersect_shape(q, 1).is_empty()


## Al quitar una caja, las que tenía encima caen hasta su sitio.
func settle_boxes() -> void:
	var all := _loose_boxes()
	all.sort_custom(func(a, b): return a.resting().y < b.resting().y)
	for i in all.size():
		var at: Vector3 = all[i].resting()
		var y: float = BoxScript.SIZE.y / 2.0
		for j in i:
			var low: Vector3 = all[j].resting()
			if low.y < at.y - 0.05 and BoxScript.overlap(at, all[i].rotation.y, low, all[j].rotation.y):
				y = maxf(y, low.y + BoxScript.SIZE.y)
		if at.y - y > 0.02:
			all[i].fall_to(all[i].position, Vector3(at.x, y, at.z))


## Devuelve a una vitrina un reloj que un cliente no llegó a pagar.
func return_watch(id: String) -> void:
	for c in cases():
		if c.watch_id == id and c.can_accept(id):
			c.add_one(id)
			return
	for c in cases():
		if c.can_accept(id):
			c.add_one(id)
			return
	_make_box(id, 1)


func return_used(w: WatchInstance) -> void:
	GameState.add_used_watch(w)
	for c in used_cases():
		var i: int = c.free_slot()
		if i >= 0:
			c.place(w, i)
			return


# ---------- Empleados ----------

## Pone en la tienda a los contratados y despide a los que ya no están. `arrive`: los nuevos llegan
## andando por la calle; si no (al cargar la partida), ya están en su puesto.
func _sync_staff(arrive := true) -> void:
	for id in employees.keys():
		if GameState.role_of(id) == "":
			employees[id].leave()
			employees.erase(id)
	for s in GameState.staff:
		if employees.has(s["id"]):
			employees[s["id"]].set_role(s["role"])
			continue
		var e = EmployeeScript.new()
		add_child(e)
		e.setup(self, s["id"], s["role"])
		e.position = Vector3(-14.0, 0, Hood.WALK_Z) if arrive else EmployeeScript.IDLE.get(s["role"], register.behind())
		employees[s["id"]] = e


## Las cajas en uso: la principal y, si la compraste, la segunda.
func registers() -> Array:
	return [register] + furniture_nodes().filter(func(f): return f.def["kind"] == "register" and f.visible).map(func(f): return f.reg)


## El cajero que atiende la caja `till` (null si no hay).
func cashier(till):
	for e in employees.values():
		if e.role == "cajero" and e.till == till:
			return e
	return null


func _player_at(till) -> bool:
	return player.global_position.distance_to(till.global_position) < 2.2


## A qué caja va un cliente: a la de la fila más corta; si nadie la atiende, solo si vale la pena.
func best_register():
	var best = register
	var least := INF
	for t in registers():
		var n: float = t.queue.size() + (0.0 if cashier(t) or _player_at(t) else 1.5)
		if n < least:
			least = n
			best = t
	return best


## La caja del cajero `e`: la primera, o la segunda si ya hay otro. Si está solo y en la suya no hay nadie,
## va a la otra cuando tiene gente y tú no estás ahí.
func till_for(e):
	var all := registers()
	var team := GameState.all_in("cajero")
	var mine = all[clampi(team.find(e.id), 0, all.size() - 1)]
	if team.size() == 1 and mine.queue.is_empty():
		for t in all:
			if not t.queue.is_empty() and not _player_at(t):
				return t
	return mine


## ¿Hay un empleado cobrando en esa caja?
func _charging(till) -> bool:
	var e = cashier(till)
	return e != null and e.client != null


## El banco de relojero de la tienda (null si no hay o se está moviendo).
func workbench():
	for f in furniture_nodes():
		if f.def["kind"] == "workbench" and f.visible:
			return f
	return null


## El puesto de autenticidad de la tienda (null si no hay o se está moviendo).
func auth_station():
	for f in furniture_nodes():
		if f.def["kind"] == "auth" and f.visible:
			return f
	return null


## Apunta la venta de lo que lleva `c`, cobrada por ti o por el cajero, y lo despide.
func complete_sale(c) -> void:
	var w: WatchInstance = c.carrying_used
	var units := maxi(c.carrying_count, 1)
	for i in units:
		GameState.record_sale(c.carrying_id, c.price / units)
	if w and Authenticity.complaint_roll(w, c.price, randf()):
		GameState.complaints.append({"name": w.display_name(), "price": c.price})
	c.finish_checkout()


## Un empleado deja la caja que llevaba en la zona de entrega.
func put_down_box(b) -> void:
	b.reparent(self, true)
	b.rotation = Vector3.ZERO
	b.set_held(false)
	b.fall_to(b.position, _free_box_spot(b), 0.3, 0.4)


# ---------- Ventanas ----------

func _open_panel() -> void:
	player.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.set_prompt("")


func _on_panel_closed() -> void:
	var st = auth_station()
	if st:
		st.sync_tools()  # por si se compró equipo
	if not cash.active and not card.active and not seller_ui.visible and not job_ui.visible:
		for t in registers():
			if not _charging(t):
				t.set_drawer(false)
	if not _any_panel_open() and not bench.active:
		player.frozen = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## La tablet: se lleva siempre encima.
func _open_computer() -> void:
	_open_panel()
	computer_ui.open_panel()


func _open_office() -> void:
	_open_panel()
	office_ui.open_panel()


## Aviso que se ve aunque haya una pantalla abierta.
func _tell(text: String, seconds: float) -> void:
	hud.toast(text, seconds)
	for ui in [computer_ui, office_ui]:
		ui.notify(text)


func _open_checkout(customer) -> void:
	_open_panel()
	if not customer.is_seller():
		customer.till().set_drawer(true)
	if customer.is_job():
		job_ui.open_for(customer)
	elif customer.is_seller():
		seller_ui.open_for(customer)
	elif randf() < CARD_CHANCE:
		card.open_for(customer)
	else:
		cash.open_for(customer)


## Examina tus relojes usados.
func _open_station() -> void:
	var mine: Array = [carry.watch] if carry.watch else GameState.storage_watches()
	if mine.is_empty():
		hud.toast("No tienes relojes usados que examinar. Cuando alguien venga a venderte uno, llévalo al puesto desde el mostrador.", 5.0)
		return
	_open_panel()
	bench_changed = true
	auth.open_for(auth_station(), mine)


## El vendedor espera en el mostrador mientras miras su reloj.
func _examine_for_seller(w: WatchInstance) -> void:
	auth.open_for(auth_station(), [w], seller_ui.resume)


func _open_safe() -> void:
	_open_watches(back_rooms.safe)


func _open_drawer() -> void:
	_open_watches(watch_drawer)


## La caja fuerte o el cajón; si llevas un reloj en la mano, lo guarda ahí.
func _open_watches(place) -> void:
	var w := carry.put_in_safe(place == back_rooms.safe)
	if w:
		var i: int = place.list().find(w)
		if i >= 0:
			safe_view.selected = i
		else:
			hud.toast("Ahí no cabe: %s queda %s." % [w.display_name(), GameState.place_name(w)], 4.0)
	_open_panel()
	safe_view.open_for(place)


## Desde la puerta de una instalación clausurada.
func open_room_offer(id: String) -> void:
	_open_panel()
	room_ui.open_for(id)


func _on_room_bought(id: String) -> void:
	back_rooms.doors[id].unlock()
	_rebuild_nav()
	_tell("¡%s disponible! %s" % [Furn.get_room(id)["name"], Furn.get_room(id)["desc"]], 6.0)


## Un reloj tuyo ya no está (te lo robaron): si estaba en el banco, se retira.
func watch_gone(w: WatchInstance) -> void:
	if bench.watch == w:
		bench.set_watch(null)


func _open_price(c) -> void:
	_open_panel()
	price_ui.open_for(c)


func _open_used_case(c) -> void:
	_open_panel()
	used_case_ui.open_for(c)


func _on_level_up(lv: int) -> void:
	var text := "¡Nivel %d! Nuevo: %s." % [lv, ", ".join(Unlocks.for_level(lv))]
	if bench.active:
		bench.hud.toast(text, false, 7.0)
	else:
		_tell(text, 7.0)


# ---------- Ciclo del día ----------

func _open_store() -> void:
	if phase != Phase.PREP:
		return
	phase = Phase.OPEN
	hud.toast("¡Tienda abierta! Llegan clientes.")
	_update_status()


func _process(delta: float) -> void:
	if placement.active:
		placement.update()
	match phase:
		Phase.OPEN:
			clock += delta * (CLOSE_MINUTE - OPEN_MINUTE) / DAY_SECONDS
			hud.set_clock(int(clock))
			_spawn_timer -= delta
			if _spawn_timer <= 0.0:
				var wait: Vector2 = GameState.spawn_interval()
				_spawn_timer = randf_range(wait.x, wait.y)
				if get_tree().get_nodes_in_group("customers").size() < GameState.max_customers():
					spawn_customer()
			if clock >= CLOSE_MINUTE:
				phase = Phase.CLOSING
				hud.toast("Son las 21:00. Atiende a los últimos clientes.", 5.0)
				_update_status()
		Phase.CLOSING:
			if get_tree().get_nodes_in_group("customers").is_empty():
				_show_summary()


func _seller_present() -> bool:
	for c in get_tree().get_nodes_in_group("customers"):
		if c.is_seller():
			return true
	return false


func spawn_customer(role := "") -> Node3D:
	if role == "":
		role = "buyer"
		if GameState.level() >= SELLER_MIN_LEVEL and randf() < SELLER_CHANCE and not _seller_present():
			role = "seller"
		elif GameState.can_take_job() and not _seller_present() \
				and randf() < (FIRST_JOB_CHANCE if GameState.jobs.is_empty() else JOB_CHANCE):
			role = "job"
	var offer := {}
	if role == "seller":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		offer = SellerFactory.create_offer(rng, GameState.level())
	elif role == "job":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var job: Dictionary = GameState.new_job(rng)
		offer = {"job": job, "watch": job["watch"], "asking": 0}
	var c = CustomerScript.new()
	c.add_to_group("customers")
	var side := -1.0 if randf() < 0.5 else 1.0
	c.position = Vector3(side * randf_range(16.0, 20.0), 0, Hood.WALK_Z - WALK_LANE + randf_range(-0.1, 0.1))
	add_child(c)
	c.setup(self, role, offer)
	return c


func _show_summary() -> void:
	phase = Phase.SUMMARY
	_update_status()
	_open_panel()
	summary_ui.show_summary()


func _start_next_day() -> void:
	GameState.next_day()
	var msgs: Array = GameState.process_complaints() + GameState.process_jobs() + GameState.pay_wages()
	var stolen: Array = []
	if Robbery.possible() and randf() < robbery_chance:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		stolen = Robbery.run(self, rng)
	if GameState.auction_error() == "":
		msgs.append("Hoy hay subasta: entra desde la tablet (Tab).")
	_collect_state()
	GameState.save_game()
	phase = Phase.PREP
	clock = OPEN_MINUTE
	hud.set_clock(OPEN_MINUTE)
	hud.refresh()
	_update_status()
	_on_panel_closed()
	var text := "Partida guardada. Día %d: prepara la tienda." % GameState.day
	if not msgs.is_empty():
		text = "\n".join(msgs) + "\n" + text
	hud.toast(text, 8.0)
	if not stolen.is_empty():
		_open_panel()
		robbery_ui.show_losses(stolen)


func _update_status() -> void:
	var t := ""
	match phase:
		Phase.PREP: t = "Cerrado"
		Phase.OPEN: t = ""
		Phase.CLOSING: t = "Cerrando…"
		Phase.SUMMARY: t = "Fin del día"
	hud.set_status(t)
	open_sign.set_open(phase == Phase.OPEN)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_collect_state()
		GameState.save_game()

extends Node3D
## Persona que entra en la tienda.
## - Comprador: mira vitrinas (nuevas o de ocasión), decide según el precio, hace cola y paga.
## - Vendedor: va directo al mostrador con un reloj para venderlo.

const Geo = preload("res://scripts/world/geo.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")

enum State { ENTER, TO_CASE, BROWSE, TO_QUEUE, IN_QUEUE, PAYING, LEAVE }

const SPEED := 1.6
const PATIENCE := 90.0
const MAX_TRIES := 2

var role := "buyer"
var state := State.ENTER
var store  # main.gd
var path: Array = []
var target_case = null
var carrying_id := ""  ## reloj nuevo (catálogo)
var carrying_used: WatchInstance = null  ## reloj de segunda mano
var price := 0
var offer: Dictionary = {}  ## vendedor: {"watch": WatchInstance, "asking": int, "counters": int}
var tries := 0
var visited: Array = []
var _timer := 0.0
var _patience := PATIENCE
var _bubble: Label3D
var _held: Node3D


func setup(p_store, p_role := "buyer", p_offer := {}) -> void:
	store = p_store
	role = p_role
	offer = p_offer
	if is_seller():
		offer["counters"] = 0
	var body_color := Color.from_hsv(randf(), 0.45, 0.75)
	if is_seller():
		body_color = Color(0.25, 0.22, 0.2)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.25
	cap.height = 1.5
	body.mesh = cap
	body.position = Vector3(0, 0.75, 0)
	body.material_override = Geo.mat(body_color)
	add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.17
	sph.height = 0.34
	head.mesh = sph
	head.position = Vector3(0, 1.65, 0)
	head.material_override = Geo.mat(Color(0.95, 0.8, 0.68))
	add_child(head)
	if is_seller():
		Geo.box_mesh(self, Vector3(0.4, 0.05, 0.4), Vector3(0, 1.8, 0), Color(0.15, 0.12, 0.1))
		Geo.box_mesh(self, Vector3(0.26, 0.14, 0.26), Vector3(0, 1.88, 0), Color(0.15, 0.12, 0.1))
		_hold_watch(offer["watch"].case_color())
	_bubble = Geo.label(self, "", Vector3(0, 2.15, 0), 36)
	path = store.entry_path(position)


func is_seller() -> bool:
	return role == "seller"


func is_waiting_to_pay() -> bool:
	return state == State.IN_QUEUE


func carrying_name() -> String:
	if carrying_used:
		return carrying_used.display_name()
	return Catalog.watch_name(carrying_id)


func say(text: String) -> void:
	_bubble.text = text


func _process(delta: float) -> void:
	match state:
		State.BROWSE:
			_timer -= delta
			if _timer <= 0.0:
				_decide()
		State.IN_QUEUE, State.TO_QUEUE:
			_patience -= delta
			if _patience <= 0.0:
				_give_up()
			elif _patience < 25.0:
				say("¡Date prisa!")
	if path.is_empty():
		return
	var tgt: Vector3 = path[0]
	var to := Vector3(tgt.x - position.x, 0, tgt.z - position.z)
	var step := SPEED * delta
	if to.length() <= step:
		position = Vector3(tgt.x, 0, tgt.z)
		path.pop_front()
		if path.is_empty():
			_arrived()
	else:
		position += to.normalized() * step
		look_at(position + to, Vector3.UP)


func _arrived() -> void:
	match state:
		State.ENTER:
			if is_seller():
				state = State.TO_QUEUE
				store.register.join_queue(self)
			else:
				_choose_case()
		State.TO_CASE:
			state = State.BROWSE
			_timer = randf_range(1.5, 3.0)
			if is_instance_valid(target_case):
				var c: Vector3 = target_case.global_position
				look_at(Vector3(c.x, position.y, c.z), Vector3.UP)
		State.TO_QUEUE:
			state = State.IN_QUEUE
		State.LEAVE:
			queue_free()


func _choose_case() -> void:
	var options: Array = []
	for c in store.sale_points():
		if visited.has(c):
			continue
		if c.is_in_group("used_cases"):
			if not c.displayed().is_empty():
				options.append(c)
		elif c.count > 0:
			options.append(c)
	if options.is_empty():
		say("No hay nada…")
		GameState.record_lost()
		_leave()
		return
	target_case = options.pick_random()
	visited.append(target_case)
	state = State.TO_CASE
	var side: Vector3 = target_case.global_transform.basis.x * randf_range(-0.3, 0.3) * target_case.size.x
	path = store.nav_path(position, target_case.front_point() + side)


func _decide() -> void:
	if not is_instance_valid(target_case):
		_choose_case()
		return
	if target_case.is_in_group("used_cases"):
		_decide_used()
		return
	if target_case.count == 0:
		_choose_case()
		return
	var id: String = target_case.watch_id
	var market: float = int(Catalog.get_watch(id)["market"]) * (1.0 + float(target_case.tolerance))
	var p := GameState.get_price(id)
	if randf() < Pricing.buy_probability(p, int(market)):
		carrying_id = target_case.take_one()
		price = p
		_hold_watch(Catalog.watch_color(carrying_id))
		_go_pay()
	else:
		_too_expensive()


func _decide_used() -> void:
	var opts: Array = target_case.displayed()
	if opts.is_empty():
		_choose_case()
		return
	var w: WatchInstance = opts.pick_random()
	var market := Valuation.estimate(w, 50.0, true)
	if randf() < Pricing.buy_probability(w.list_price, market):
		target_case.take(w)
		GameState.remove_used_watch(w)
		carrying_used = w
		price = w.list_price
		_hold_watch(w.case_color())
		_go_pay()
	else:
		_too_expensive()


func _go_pay() -> void:
	say("¡Me lo llevo!")
	state = State.TO_QUEUE
	store.register.join_queue(self)


func _too_expensive() -> void:
	tries += 1
	say("¡Qué caro!")
	if tries >= MAX_TRIES:
		GameState.record_lost()
		_leave()
	else:
		_choose_case()


func _hold_watch(color: Color) -> void:
	if _held:
		_held.queue_free()
	_held = Geo.watch_model(self, color)
	_held.position = Vector3(0.3, 1.0, -0.2)
	_held.scale = Vector3.ONE * 1.5


func go_to_queue_spot(p: Vector3) -> void:
	if state == State.IN_QUEUE or state == State.TO_QUEUE:
		state = State.TO_QUEUE
		path = store.nav_path(position, p)


func start_checkout() -> void:
	state = State.PAYING


func cancel_checkout() -> void:
	if state == State.PAYING:
		state = State.IN_QUEUE


## Comprador: ya ha pagado.
func finish_checkout() -> void:
	say("¡Gracias!")
	carrying_id = ""
	carrying_used = null
	_drop_held()
	store.register.leave_queue(self)
	_leave()


## Vendedor: trato cerrado (sold = true) o no.
func finish_seller(sold: bool, text: String) -> void:
	say(text)
	if sold:
		_drop_held()
	store.register.leave_queue(self)
	_leave()


func _drop_held() -> void:
	if _held:
		_held.queue_free()
		_held = null


func _give_up() -> void:
	say("¡Me voy!")
	store.register.leave_queue(self)
	if carrying_id != "":
		store.return_watch(carrying_id)
		carrying_id = ""
	if carrying_used:
		store.return_used(carrying_used)
		carrying_used = null
	if not is_seller():
		GameState.record_lost()
		_drop_held()
	_leave()


func _leave() -> void:
	state = State.LEAVE
	path = store.nav_path(position, store.door_inside) + store.exit_path()

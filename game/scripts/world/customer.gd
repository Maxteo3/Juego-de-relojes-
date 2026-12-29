extends Node3D
## Persona que entra en la tienda.
## - Comprador: mira vitrinas (nuevas o de ocasión), decide según el precio, hace cola y paga.
## - Vendedor: va directo al costado del mostrador con un reloj para venderlo.

const Geo = preload("res://scripts/world/geo.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")

enum State { ENTER, TO_CASE, BROWSE, TO_QUEUE, IN_QUEUE, PAYING, LEAVE, TAKE }

const SPEED := 1.4
## Lo que tarda en alargar la mano, coger el reloj y recogerla; el reloj llega a la mano
## cuando quedan TAKE_HAND segundos.
const TAKE_TIME := 1.25
const TAKE_HAND := 0.47
const TAKE_REACH := 0.45  ## cuándo sale el primero de la vitrina
const TAKE_EACH := 0.24   ## lo que tarda en coger cada uno de más
## Giro máximo (rad/s): media vuelta en algo más de medio segundo, como una persona.
const TURN_SPEED := 5.5
## Distancia a la que se esquiva a otra persona (m) y cuánto se espera como mucho si está
## parada justo delante (s): pasado ese rato sigue, para que nadie se quede atascado.
const AVOID_DIST := 1.5
const MAX_YIELD := 1.2
## Para las pruebas: false = sin esquivar (como antes).
static var avoid := true
## Si en STUCK_TIME segundos no avanza ni STUCK_DIST metros (dos que se esquivan sin fin), sigue derecho
## un momento sin apartarse.
const STUCK_TIME := 1.2
const STUCK_DIST := 0.3
const PATIENCE := 90.0
const MAX_TRIES := 2
## Caja en la que cabe el modelo realista de persona (metros).

var role := "buyer"
var state := State.ENTER
var store  # main.gd
var register = null  ## en qué caja hace cola
var path: Array = []
var target_case = null
var carrying_id := ""  ## reloj nuevo (catálogo)
var carrying_count := 0  ## cuántos de ese modelo se lleva
var carrying_used: WatchInstance = null  ## reloj de segunda mano
var price := 0  ## total a pagar
var offer: Dictionary = {}  ## vendedor: {"watch": WatchInstance, "asking": int, "counters": int}
var tries := 0
var visited: Array = []
var _timer := 0.0
var _stuck := 0.0
var _stuck_at := Vector3.INF
var _firm := 0.0  ## segundos que le quedan de seguir derecho
var _patience := PATIENCE
var _bubble: Label3D
var _held: Node3D
var _realistic := false  ## usa el modelo 3D realista de persona
var look := ""  ## qué persona es (ver PersonLook)
var _rig: PersonRig  ## persona realista con esqueleto (se anima sola)
var _face := NAN  ## hacia dónde girarse cuando está quieta (NAN: como esté)
var _pace := randf_range(0.92, 1.08)  ## cada uno anda a su ritmo
var _go := 0.0     ## arranque: 0 parado, 1 a su paso
var _pause := 0.0  ## se detiene un momento (para hacer un gesto) antes de seguir
var _queue_left := true  ## false: se ha despedido pero aún no ha dejado su sitio en la cola
var _spot := Vector3.INF  ## sitio elegido delante de la vitrina
var _thinks := randf() < 0.5  ## de los que miran con la mano en la barbilla
var _yield := 0.0  ## cuánto lleva esperando a que se aparte alguien
var _wallet := randf_range(0.92, 1.08)  ## los hay más tacaños y más generosos
var _found_expensive := false


func setup(p_store, p_role := "buyer", p_offer := {}) -> void:
	store = p_store
	role = p_role
	_patience = GameState.patience()
	offer = p_offer
	if is_seller():
		offer["counters"] = 0
	var body_color := Color.from_hsv(randf(), 0.45, 0.75)
	if is_seller():
		body_color = Color(0.25, 0.22, 0.2)
	look = PersonLook.pick()
	# El modelo mira a +Z; los clientes caminan hacia -Z (look_at): se gira media vuelta.
	_rig = PersonLook.create(look)
	if _rig:
		_rig.rotation.y = PI
		add_child(_rig)
		_realistic = true
	else:
		_build_body(body_color)
	if is_seller():
		_hold_watch(offer["watch"].case_color(), offer["watch"].model_key())
	_bubble = Geo.label(self, "", Vector3(0, 2.15, 0), 36)
	path = store.entry_path(position)


## Cuerpo hecho con formas simples (cuando no hay modelo realista).
func _build_body(body_color: Color) -> void:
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


## Va directo al mostrador con un reloj en la mano (a venderlo o a dejar un encargo).
func is_seller() -> bool:
	return role != "buyer"


## Viene a dejar su reloj para que se lo arregles.
func is_job() -> bool:
	return role == "job"


func is_waiting_to_pay() -> bool:
	return state == State.IN_QUEUE


func carrying_name() -> String:
	if carrying_used:
		return carrying_used.display_name()
	var n := Catalog.watch_name(carrying_id)
	return "%d × %s" % [carrying_count, n] if carrying_count > 1 else n


func say(text: String) -> void:
	_bubble.text = text


func _process(delta: float) -> void:
	if _rig:
		_rig.pose = _rig_pose()
		_rig.look_target = _look_at_what()
		_rig.impatience = 1.0 if _patience < 40.0 and state == State.IN_QUEUE else 0.0
	match state:
		State.BROWSE:
			_timer -= delta
			if _timer <= 0.0:
				_decide()
			elif is_instance_valid(target_case):
				target_case.attend(self)
		State.TAKE:
			_timer -= delta
			if _held == null and _timer <= TAKE_HAND:
				if carrying_used:
					_hold_watch(carrying_used.case_color(), carrying_used.model_key())
				else:
					_hold_watch(Catalog.watch_color(carrying_id), carrying_id, carrying_count)
			if _timer <= 0.0:
				_go_pay()
		State.IN_QUEUE, State.TO_QUEUE:
			_patience -= delta
			if _patience <= 0.0:
				_give_up()
			elif _patience < 25.0:
				say("¡Date prisa!")
	_pause -= delta
	if not _queue_left and _pause <= -0.35:
		_queue_left = true
		_quit_queue()
	if path.is_empty() or _pause > 0.0:
		_go = 0.0
		_stuck_at = Vector3.INF
		if not is_nan(_face):
			rotation.y = rotate_toward(rotation.y, _face, TURN_SPEED * delta)
		return
	var tgt: Vector3 = path[0]
	var to := Vector3(tgt.x - position.x, 0, tgt.z - position.z)
	if to.length() < 0.001:
		path.pop_front()
		if path.is_empty():
			_arrived()
		return
	# Se gira poco a poco hacia donde va; en una esquina cerrada frena y gira casi en el sitio
	# (los pasos de la animación siguen a lo que avanza, así que también acortan).
	_face = NAN
	_firm -= delta
	if _stuck_at.distance_to(position) > STUCK_DIST or not _stuck_at.is_finite():
		_stuck_at = position
		_stuck = 0.0
	_stuck += delta
	if _stuck > STUCK_TIME:
		_firm = 1.2
		_stuck = 0.0
	var dir := to.normalized()
	var slow := 1.0
	if avoid and _firm <= 0.0:
		var a := _avoidance(dir, to.length())
		dir = a[0]
		slow = a[1]
		if slow == 0.0:
			_yield += delta
			if _yield > MAX_YIELD:
				slow = 0.4
		else:
			_yield = 0.0
	var want := _yaw_to(dir)
	rotation.y = rotate_toward(rotation.y, want, TURN_SPEED * delta)
	var off := absf(angle_difference(rotation.y, want))
	# Arranca y frena con suavidad, no de golpe.
	_go = move_toward(_go, 1.0, delta * 2.8)
	var ease_in := lerpf(0.3, 1.0, _go)
	var brake := clampf(to.length() / 0.45, 0.4, 1.0) if path.size() == 1 and state != State.ENTER else 1.0
	var step := SPEED * _pace * delta * clampf(cos(off), 0.15, 1.0) * slow * minf(ease_in, brake)
	if to.length() <= step:
		position = Vector3(tgt.x, 0, tgt.z)
		path.pop_front()
		if path.is_empty():
			_arrived()
	else:
		position += dir * step
		if avoid and _firm <= 0.0:
			_keep_apart(delta)


func _arrived() -> void:
	match state:
		State.ENTER:
			if is_seller():
				state = State.TO_QUEUE
				store.register.join_queue(self)  # en la caja principal, a un costado
			else:
				_choose_case()
		State.TO_CASE:
			state = State.BROWSE
			_timer = randf_range(1.5, 3.0)
			if is_instance_valid(target_case):
				var c: Vector3 = target_case.global_position
				_face = _yaw_to(c - position)
		State.TO_QUEUE:
			state = State.IN_QUEUE
			# En la cola, de cara al mostrador.
			_face = _yaw_to(till().global_position - position)
		State.LEAVE:
			queue_free()


## Esquivar a los demás: devuelve [dirección, velocidad 0..1]. Quien está delante y cerca
## empuja hacia el costado (pasan uno al lado del otro); si está quieto y pegado delante,
## se espera (velocidad 0). No se esquiva a quien ya está detrás ni más allá del destino.
func _avoidance(dir: Vector3, left: float) -> Array:
	var side := Vector3.ZERO
	var slow := 1.0
	for c in _others():
		if c == self:
			continue
		var o: Vector3 = c.position - position
		o.y = 0.0
		var d := o.length()
		if d < 0.01 or d > AVOID_DIST or d > left + 0.4:
			continue
		var ahead := o.dot(dir) / d
		# A quien está parado se le rodea también al pasarle por el lado.
		var standing: bool = c.path.is_empty()
		if ahead < (-0.1 if standing else 0.2):
			continue
		ahead = maxf(ahead, 0.3)
		# Hacia qué lado apartarse: el contrario a donde está el otro (a la derecha si está
		# justo enfrente, así dos que se cruzan se apartan cada uno a su derecha).
		var right := Vector3(-dir.z, 0, dir.x)
		var lat := o.dot(right)
		var away := -signf(lat) if absf(lat) > 0.05 else 1.0
		side += right * away * (1.0 - d / AVOID_DIST) * ahead
		if d < 0.6 and ahead > 0.8 and standing:
			slow = 0.0
		elif d < 0.7 and ahead > 0.6:
			slow = minf(slow, 0.5)
	return [(dir + side * 2.0).normalized(), slow]


## Giro (rotation.y) con el que esta persona mira en la dirección `d` (look_at mira a -Z).
static func _yaw_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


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
		if tries == 0:  # si ya ha opinado de un precio, se va con esa cara
			say("No hay nada…")
		GameState.record_lost(_found_expensive)
		_leave()
		return
	# Mejor una vitrina donde no haya nadie.
	var empty := options.filter(func(o): return _crowd_at(o) == 0)
	target_case = (empty if not empty.is_empty() else options).pick_random()
	visited.append(target_case)
	state = State.TO_CASE
	_spot = _free_spot(target_case)
	path = store.nav_path(position, _spot)


## Los demás clientes y los empleados.
func _others() -> Array:
	return get_tree().get_nodes_in_group("customers") + get_tree().get_nodes_in_group("staff")


func _crowd_at(case_node) -> int:
	return get_tree().get_nodes_in_group("customers").filter(func(c):
		return c != self and c.target_case == case_node and c.state in [State.TO_CASE, State.BROWSE, State.TAKE]).size()


## Punto delante de la vitrina, lo más lejos posible de los que ya la miran o van hacia ella.
func _free_spot(case_node) -> Vector3:
	var best := Vector3.ZERO
	var far := -1.0
	var along: Vector3 = case_node.global_transform.basis.x * case_node.size.x
	for i in 8:
		var p: Vector3 = case_node.front_point() + along * randf_range(-0.42, 0.42)
		var d := 9.0
		for c in get_tree().get_nodes_in_group("customers"):
			if c != self and c._spot.is_finite() and c.state in [State.TO_CASE, State.BROWSE, State.TAKE]:
				d = minf(d, p.distance_to(c._spot))
		if d > far:
			far = d
			best = p
		if d > 0.9:
			break
	return best


## Al andar, nadie se mete dentro de otro: se resbala por su lado.
func _keep_apart(delta: float) -> void:
	for c in _others():
		if c == self:
			continue
		var o: Vector3 = position - c.position
		o.y = 0.0
		var d := o.length()
		if d < 0.6 and d > 0.01:
			position += o / d * minf((0.6 - d) * 6.0, 1.2) * delta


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
	var market: float = int(Catalog.get_watch(id)["market"]) * (1.0 + float(target_case.tolerance) + GameState.comfort()) * _wallet
	var p := GameState.get_price(id)
	if randf() < Pricing.buy_probability(p, int(market)):
		carrying_count = Pricing.units_wanted(p, int(market), target_case.count)
		for i in carrying_count:
			carrying_id = target_case.take_one(_hand(), TAKE_REACH + TAKE_EACH * i)
		price = p * carrying_count
		_take(p / market)
	else:
		_refuse(p / market)


func _decide_used() -> void:
	var opts: Array = target_case.displayed()
	if opts.is_empty():
		_choose_case()
		return
	var w: WatchInstance = opts.pick_random()
	var market := int(Valuation.estimate(w, 50.0, true) * (1.0 + GameState.comfort()) * _wallet)
	if randf() < Pricing.buy_probability(w.list_price, market):
		target_case.take(w, _hand())
		GameState.remove_used_watch(w)
		carrying_used = w
		price = w.list_price
		_take(float(w.list_price) / maxf(market, 1.0))
	else:
		_refuse(float(w.list_price) / maxf(market, 1.0))


func _hand() -> Node3D:
	return _rig.hand if _rig else self


## Alarga la mano y coge el reloj (o varios); después va a pagar. `ratio`: precio / lo que cree que vale.
func _take(ratio: float) -> void:
	var what := "¡Me llevo %d!" % carrying_count if carrying_count > 1 else "¡Me lo llevo!"
	if ratio <= 0.8:
		what = "¡Qué ganga!\n" + what
	elif ratio > 1.1:
		what = "Es caro, pero…\n" + what
	say(what)
	state = State.TAKE
	_timer = TAKE_TIME + TAKE_EACH * maxi(carrying_count - 1, 0)


## A dónde mira ahora: al cajero mientras espera o paga; al pasar cerca, un vistazo al jugador.
func _look_at_what() -> Vector3:
	var eyes: Vector3 = store.player.global_position + Vector3(0, 1.55, 0) if store and store.get("player") else Vector3.INF
	if not eyes.is_finite():
		return Vector3.INF
	var d := eyes.distance_to(global_position + Vector3(0, 1.55, 0))
	match state:
		State.IN_QUEUE, State.PAYING:
			var seller = store.cashier(till())
			if seller and seller.position.z < 5.0:
				return seller.global_position + Vector3(0, 1.55, 0)
			return eyes if d < 5.0 else till().global_position + Vector3(0, 1.2, 0)
		State.BROWSE, State.TAKE:
			return Vector3.INF
	return eyes if d < 2.6 else Vector3.INF


func _go_pay() -> void:
	state = State.TO_QUEUE
	store.best_register().join_queue(self)


## Su caja.
func till():
	return register if is_instance_valid(register) else store.register


func _quit_queue() -> void:
	till().leave_queue(self)


## No lo compra y dice por qué. Si le parece un robo se va sin mirar nada más.
func _refuse(ratio: float) -> void:
	tries += 1
	if ratio <= 1.03:
		say("No me convence…")
	else:
		_found_expensive = true
		say("Un poco caro…" if ratio <= 1.2 else ("¡Qué caro!" if ratio <= 1.5 else "¡Es un robo!"))
	if _rig:
		_rig.gesture(PersonRig.Gesture.NO, 1.2)
		_pause = 0.95
	if tries >= MAX_TRIES or ratio > 1.5:
		GameState.record_lost(_found_expensive)
		_leave()
	else:
		_choose_case()


func _hold_watch(color: Color, model_id := "", count := 1) -> void:
	if _held:
		_held.queue_free()
	if _rig:
		# En la palma de la mano derecha; con el antebrazo hacia delante, la esfera mira arriba.
		_held = Geo.watch_model(_rig.hand, color, model_id)
		_held.position = Vector3(0, 0, 0.035)
		_held.rotation.x = PI / 2
		_held.scale = Vector3.ONE * 1.3
		# Los demás, en fila sobre los dedos y la muñeca.
		for i in range(1, count):
			var other := Geo.watch_model(_held, color, model_id)
			other.position = Vector3(0.036 * (1 if i % 2 else -1) * ((i + 1) / 2), 0.004 * i, 0.0)
			other.rotation.z = -0.18 * (1 if i % 2 else -1) * ((i + 1) / 2)
		return
	_held = Geo.watch_model(self, color, model_id)
	# Con el modelo realista fijo, el reloj va junto a la mano derecha (brazos caídos).
	_held.position = Vector3(0.18, 0.78, -0.14) if _realistic else Vector3(0.3, 1.0, -0.2)
	_held.scale = Vector3.ONE * 1.5


## Postura de la persona realista según lo que esté haciendo.
func _rig_pose() -> int:
	if state == State.PAYING:
		return PersonRig.Pose.PAY
	if _held:
		return PersonRig.Pose.HOLD
	if state == State.TAKE:
		return PersonRig.Pose.REACH
	if state == State.BROWSE:
		return PersonRig.Pose.THINK if _thinks else PersonRig.Pose.BROWSE
	return PersonRig.Pose.NORMAL


## Carga a las personas al abrir la tienda, para que no haya un tirón con el primer cliente.
static func warm_models() -> void:
	PersonLook.warm()


func go_to_queue_spot(p: Vector3) -> void:
	if state == State.IN_QUEUE or state == State.TO_QUEUE:
		state = State.TO_QUEUE
		path = store.nav_path(position, p)


func start_checkout() -> void:
	state = State.PAYING
	if _rig:
		_rig.gesture(PersonRig.Gesture.NOD, 1.0)


func cancel_checkout() -> void:
	if state == State.PAYING:
		state = State.IN_QUEUE


## Comprador: ya ha pagado.
func finish_checkout() -> void:
	say("¡Gracias!")
	_goodbye()
	carrying_id = ""
	carrying_used = null
	_drop_held()
	_leave_queue_soon()
	_leave()


## Vendedor: trato cerrado (sold = true) o no.
func finish_seller(sold: bool, text: String) -> void:
	say(text)
	if sold:
		_goodbye()
		_drop_held()
	_leave_queue_soon()
	_leave()


## La cola avanza cuando esta persona echa a andar, no mientras se despide.
func _leave_queue_soon() -> void:
	if _pause > 0.0:
		_queue_left = false
	else:
		_quit_queue()


## Se despide con la mano antes de irse.
func _goodbye() -> void:
	if _rig:
		_rig.gesture(PersonRig.Gesture.NOD if is_seller() else PersonRig.Gesture.WAVE, 1.7)
		_pause = 1.1


func _drop_held() -> void:
	if _held:
		_held.queue_free()
		_held = null


func _give_up() -> void:
	say("¡Me voy!")
	_quit_queue()
	if carrying_id != "":
		for i in carrying_count:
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
	path = store.nav_path(position, store.exit_door_inside()) + store.exit_path()

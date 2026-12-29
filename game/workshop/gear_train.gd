class_name GearTrain
extends RefCounted
## El mecanismo del reloj que está en el banco, simulado: nada gira "porque sí".
##
## Mecánico: el muelle real empuja el barrilete, y cada rueda mueve el piñón de la siguiente hasta la
## rueda de escape. El volante es un oscilador con su espiral: cada vez que pasa por el centro mueve
## el áncora, que suelta medio diente y le devuelve un empujón. Si falta una pieza, está rota o seca,
## la fuerza no pasa de ahí. Sin nada que la frene, la cuerda se va de golpe.
## Cuarzo: la pila alimenta el circuito, que da un pulso por segundo al motor; el motor empuja el
## mismo tren al revés (del segundero hacia la minutería).
##
## Las relaciones salen de contar dientes: 80:10, 80:10, 75:10 y 80:8 dan ocho horas por vuelta de
## barrilete, una hora en el centro, un minuto en la cuarta y seis segundos en el escape.

## Ruedas en el orden en que se pasan la fuerza.
const CHAIN: Array[StringName] = [&"barrel", &"center_wheel", &"third_wheel", &"fourth_wheel", &"escapement"]
const TEETH: Array[int] = [80, 80, 75, 80, 15]  ## dientes de cada rueda
const PINION: Array[int] = [0, 10, 10, 10, 8]  ## dientes del piñón que lleva en su eje
const SWEEP_PINION := 10  ## segundero central: lo mueve la tercera rueda
## Minutería: el cañón (10) mueve la rueda de minutos (30), cuyo piñón (8) mueve la de horas (32): 12 a 1.
const CANNON := 10
const MINUTE_WHEEL := 30
const MINUTE_PINION := 8
const HOUR_WHEEL := 32

const TURNS := 6.0  ## vueltas de barrilete con la cuerda a tope (48 horas)
const FREQ := 2.5  ## oscilaciones por segundo del volante (18 000 alternancias por hora)
const STEP := 1.0 / 120.0
const HALF_TOOTH := PI / 15.0  ## lo que suelta el áncora en cada golpe
const KICK := 4.0  ## empujón del escape al volante (rad/s) con toda la fuerza
const DRAG := 0.5  ## roce del volante limpio
const LIFT := 0.61  ## tramo (rad) en que la clavija del volante toca el áncora
const ROLLER := 1.2  ## radio de la clavija y distancia del áncora al volante (mm)
const FORK_REACH := 7.79
const FREE_SPEED := 40.0  ## velocidad a la que se escapa un tren sin freno (rad/s)

var watch: WatchInstance
var quartz := false
var speed := 1.0  ## cuántas veces más rápido pasa el tiempo en el banco
## Lo que lleva girado cada rueda, en radianes y sin signo (las vecinas giran al revés).
var turned: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var balance := 0.0  ## ángulo del volante
var swing := 0.0  ## su velocidad
var beats := 0  ## golpes dados
var _lock := 0.0  ## hasta dónde deja pasar el áncora a la rueda de escape
var _run := 0.0  ## velocidad de la última rueda
var _sweep := 0.0
var _cannon := 0.0
var _minute_wheel := 0.0
var _hour := 0.0
var _hands0 := Vector3.ZERO  ## dónde apuntaban las agujas al poner el reloj en el banco
var _t0 := 0.0
var _pulse := 0.0
var _has: Array[bool] = [false, false, false, false, false]
var _links := 0
var _push := 0.0  ## fuerza que le llega a la rueda de escape (0 a 1)
var _fork := false
var _balance_ok := false
var _drag := DRAG
var _w0 := TAU * FREQ


func _init(w: WatchInstance) -> void:
	watch = w
	quartz = w.model.movement == WatchModel.Movement.QUARTZ
	look()
	set_clock()
	if is_going() and not quartz:  # ya venía andando
		swing = _full_swing() * _w0


## Pone las agujas en la hora del ordenador.
func set_clock() -> void:
	_t0 = WatchHands.local_time()
	_hands0 = WatchHands.now()
	_sweep = 0.0
	_cannon = 0.0
	_minute_wheel = 0.0
	_hour = 0.0


# --- Qué hay montado ----------------------------------------------------------

## La pieza está puesta y sirve. En los relojes que no la tienen aparte cuenta la que la lleva dentro.
func ok(slot: StringName) -> bool:
	while watch.slot_def(slot) == null:
		if not WatchInstance.INSIDE_OF.has(slot):
			return false
		slot = WatchInstance.INSIDE_OF[slot]
	var p: PartInstance = watch.parts.get(slot)
	return p != null and not p.condition.is_broken()


func _oiled() -> bool:
	var p: PartInstance = watch.parts.get(&"movement")
	return p != null and p.condition.lubrication >= WatchInstance.DRY_LIMIT


## Mira qué piezas hay y hasta dónde llega la fuerza.
func look() -> void:
	var held := ok(&"movement") and ok(&"bridge")
	for i in CHAIN.size():
		_has[i] = ok(CHAIN[i]) and (held if i < 4 else ok(&"movement"))
	_fork = ok(&"fork") and _has[4]
	_balance_ok = ok(&"balance") and (quartz or ok(&"hairspring")) and ok(&"movement")
	_links = 0
	if quartz:  # de la última rueda hacia atrás
		while _links < 4 and _has[4 - _links]:
			_links += 1
	else:
		while _links < 5 and _has[_links]:
			_links += 1
	_push = _force() if _links == 5 else 0.0
	_w0 = TAU * FREQ * (1.0 + watch.rate / 86400.0)
	var b := watch.part(&"balance") if watch.slot_def(&"balance") else watch.part(&"movement")
	_drag = DRAG * (1.0 + 0.8 * b.condition.dirt / 100.0)


## Fuerza del muelle que queda después de pasar por todas las ruedas.
func _force() -> float:
	if quartz or watch.wound <= 0.0 or not ok(&"mainspring") or not _oiled():
		return 0.0
	var f := lerpf(0.55, 1.0, minf(1.0, watch.wound * 1.6))
	if watch.slot_def(&"remontoir"):  # fuerza constante hasta el final de la cuerda
		f = 1.0 if ok(&"remontoir") else f * 0.8
	for slot in CHAIN:
		var p := watch.part(slot) if watch.slot_def(slot) else watch.part(&"movement")
		f *= 1.0 - 0.07 * p.condition.dirt / 100.0
	return f * lerpf(0.75, 1.0, watch.part(&"movement").condition.lubrication / 100.0)


## Amplitud a la que se queda el volante con la fuerza que recibe (radianes).
func _full_swing() -> float:
	return KICK * _push / _w0 / (1.0 - exp(-_drag * 0.25 / FREQ))


## El mecanismo está completo y tiene con qué andar.
func is_going() -> bool:
	if quartz:
		return _links >= 1 and ok(&"barrel") and _balance_ok and _oiled()
	return _links == 5 and _push > 0.0 and _fork and _balance_ok


## Por qué está parado, en pocas palabras ("" = anda).
func stopped_by() -> String:
	if is_going():
		return ""
	var need: Array[StringName] = [&"movement", &"barrel"]
	if quartz:
		need.append_array([&"balance", &"escapement"])
	else:
		need.append_array([&"mainspring", &"center_wheel", &"third_wheel", &"fourth_wheel", &"bridge", &"escapement", &"fork", &"hairspring", &"balance"])
	for slot in need:
		var s := slot
		while watch.slot_def(s) == null and WatchInstance.INSIDE_OF.has(s):
			s = WatchInstance.INSIDE_OF[s]
		if not watch.parts.has(s):
			return "falta " + watch.part(s).display_name()
		if watch.parts[s].condition.is_broken():
			return "roto: " + watch.part(s).display_name()
	if not _oiled():
		return "está seco"
	return "sin cuerda"


# --- El paso del tiempo -------------------------------------------------------

func update(delta: float) -> void:
	look()
	var left := minf(delta, 0.1) * speed
	while left > 0.0:
		var dt := minf(left, STEP)
		left -= dt
		if quartz:
			_step_quartz(dt)
		else:
			_step(dt)


func _step(dt: float) -> void:
	# El volante, con su espiral: va y viene, y el roce lo va parando.
	if _balance_ok:
		var was := balance
		var c := cos(_w0 * dt)
		var s := sin(_w0 * dt)
		var k := exp(-_drag * dt / 2.0)
		balance = (was * c + swing / _w0 * s) * k
		swing = (swing * c - was * _w0 * s) * k
		var size := Vector2(balance, swing / _w0).length()
		if _links == 5 and _fork:
			if signf(balance) != signf(was) and absf(swing) > 4.0:
				# Pasa por el centro: el áncora suelta medio diente y le devuelve el empujón.
				if _push > 0.0 or _run > 0.0:
					_lock += HALF_TOOTH
					beats += 1
				var more := (size + KICK * _push / _w0) / size
				balance *= more
				swing *= more
			elif _push > 0.0 and size < 0.3:  # con cuerda, arranca solo
				swing = 6.5 if swing >= 0.0 else -6.5
	else:
		balance = move_toward(balance, 0.0, dt * 6.0)
		swing = 0.0
	# El tren: empuja contra el áncora, o se escapa si no hay nada que lo frene.
	if _links == 0 or watch.wound <= 0.0 or not ok(&"mainspring") or not _oiled():
		_run = 0.0
		return
	var last := _links - 1
	var held := last == 4 and _fork
	_run = minf(_run + 120.0 * maxf(_push, 0.4) * dt, FREE_SPEED)
	var go := _run * dt
	if held:
		if _lock - turned[4] > HALF_TOOTH * 2.0 or _lock < turned[4]:
			_lock = ceilf(turned[4] / HALF_TOOTH - 0.001) * HALF_TOOTH
		if turned[4] + go >= _lock:
			go = maxf(0.0, _lock - turned[4])
			_run = 0.0
	else:
		_lock = turned[4]
	_advance(last, go)


## Un pulso por segundo: el rotor del motor avanza un sexto de vuelta.
func _step_quartz(dt: float) -> void:
	balance = 0.0
	if is_going():
		_pulse += dt * (1.0 + watch.rate / 86400.0)
		while _pulse >= 1.0:
			_pulse -= 1.0
			_lock += TAU / 6.0
			beats += 1
	else:
		_lock = turned[4]
	if _links > 0 and _lock > turned[4]:
		_advance(4, minf(_lock - turned[4], 14.0 * maxf(1.0, speed / 6.0) * dt))


## Gira la rueda `i` y, diente contra diente, todas las que están engranadas antes que ella.
func _advance(i: int, by: float) -> void:
	while by > 0.0 and _has[i]:
		turned[i] += by
		if i == 2 and _has[1]:
			_sweep += by * TEETH[2] / SWEEP_PINION
		elif i == 1:
			turn_hands(by)
		elif i == 0:
			watch.wound = maxf(0.0, watch.wound - by / TAU / TURNS)
		if i == 0 or quartz and i == 1:
			return
		by *= float(PINION[i]) / TEETH[i - 1]
		i -= 1


## Mueve el cañón de minutos y, por la minutería, la rueda de horas.
func turn_hands(by: float) -> void:
	_cannon += by
	if ok(&"motion"):
		_minute_wheel += by * CANNON / MINUTE_WHEEL
		_hour += by * CANNON / MINUTE_WHEEL * MINUTE_PINION / HOUR_WHEEL


## Al volver a montar una rueda, sus dientes entran en los huecos de las vecinas (el más cercano).
func mesh() -> void:
	look()
	if not quartz:
		turned[4] = roundf(turned[4] / HALF_TOOTH) * HALF_TOOTH
	_lock = turned[4]
	for i in range(3, -1, -1):
		var tooth := TAU / TEETH[i]
		var want := turned[i + 1] * PINION[i + 1] / TEETH[i]
		turned[i] = want + roundf((turned[i] - want) / tooth) * tooth
	var leaf := TAU / SWEEP_PINION
	var at := turned[2] * TEETH[2] / SWEEP_PINION
	_sweep = at + roundf((_sweep - at) / leaf) * leaf


# --- Lo que hace el relojero --------------------------------------------------

## Da cuerda con la corona. Devuelve "" o por qué no se puede.
func wind(delta: float) -> String:
	if quartz:
		return "Es de cuarzo: anda con pila, no lleva cuerda"
	for slot: StringName in [&"crown", &"stem", &"mainspring", &"barrel", &"bridge"]:
		if not ok(slot):
			return "La cuerda no agarra: revisa corona, tija y barrilete"
	watch.wound = minf(1.0, watch.wound + delta * 0.22)
	return ""


## El rotor da cuerda al girar, para los dos lados.
func wind_by_rotor(angle_moved: float) -> void:
	if not quartz and ok(&"rotor") and ok(&"barrel") and ok(&"mainspring") and ok(&"bridge"):
		watch.wound = minf(1.0, watch.wound + absf(angle_moved) / TAU * 0.004)


## Pone en hora: mueve el cañón de minutos sin tocar el tren (resbala sobre su eje).
func set_hands(minutes: float) -> String:
	for slot: StringName in [&"crown", &"stem", &"motion"]:
		if not ok(slot):
			return "Para poner en hora hacen falta la corona, la tija y la minutería"
	turn_hands(minutes / 60.0 * TAU)
	return ""


# --- Lo que se ve -------------------------------------------------------------

## Cuánto se aparta de la hora del ordenador lo que marcan las agujas (segundos).
func shift() -> float:
	return _t0 + _hour / TAU * 43200.0 - WatchHands.local_time()


## Amplitud del volante, en grados.
func amplitude() -> float:
	return rad_to_deg(Vector2(balance, swing / _w0).length())


func reserve_hours() -> float:
	return watch.wound * TURNS * 8.0


## Ángulo del áncora: lo empuja la clavija del volante, y después descansa contra su tope.
func fork_angle() -> float:
	var a := clampf(balance, -LIFT, LIFT)
	if absf(balance) < LIFT and not _balance_ok:
		a = LIFT
	return -atan2(ROLLER * sin(a), FORK_REACH - ROLLER * cos(a))


## Ángulo de cualquier cosa que se mueva (ver WatchHands), según el mecanismo.
func angle(kind: int) -> float:
	match kind:
		0: return _hands0.x + _hour
		1: return _hands0.y + _cannon
		2: return _hands0.z + _sweep
		WatchHands.CAGE: return _hands0.z + _sweep + WatchHands.demo * TAU * 2.0
		WatchHands.CAGE_BACK: return -_hands0.z - _sweep - WatchHands.demo * TAU * 2.0
		WatchHands.DRUM: return -turned[0]
		WatchHands.SLOW, WatchHands.TICK_SLOW: return turned[1]
		WatchHands.THIRD, WatchHands.TICK_THIRD: return -turned[2]
		WatchHands.FOURTH, WatchHands.TICK: return turned[3]
		WatchHands.ESCAPE, WatchHands.MOTOR: return -turned[4]
		WatchHands.BALANCE: return balance
		WatchHands.FORK: return fork_angle()
		WatchHands.SWEEP: return _sweep
		WatchHands.CANNON: return _cannon
		WatchHands.MINUTE_WHEEL: return -_minute_wheel
		WatchHands.HOUR_WHEEL: return _hour
		WatchHands.RESERVE:
			if watch.model.movement != WatchModel.Movement.QUARTZ:
				return deg_to_rad(lerpf(-20.0, 48.0, watch.wound) - 60.0 * sin(PI * WatchHands.demo))
	return WatchHands.angle(kind, shift())

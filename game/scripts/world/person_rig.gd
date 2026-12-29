class_name PersonRig
extends Node3D
## Persona realista con esqueleto automático (AutoRig) y animaciones hechas por código.
## Al andar manda el pie: apoya el talón, se queda clavado en el suelo mientras el cuerpo pasa
## por encima, empuja con los dedos y vuela al paso siguiente; la pierna se calcula desde ahí.
## Las caderas giran y ceden, la cintura y el pecho giran al revés, los hombros acompañan a los
## brazos y la cabeza se queda estable. Quieta: respira, cambia el peso de pierna y mira.
## Mira a +Z (el que la usa la gira) y no necesita que nadie le diga si camina.

## REACH: alarga la mano hacia la vitrina. THINK: mira con la mano en la barbilla.
## CARRY: lleva una caja con los dos brazos. BID: levanta la mano derecha (una paleta).
enum Pose { NORMAL, BROWSE, HOLD, PAY, REACH, THINK, CARRY, BID }
## Gestos sueltos que se suman a la postura: asentir, negar (con los hombros) y saludar.
enum Gesture { NONE, NOD, NO, WAVE }

const STRIDE := 1.35      ## metros por ciclo completo (dos pasos) a paso normal
const NORMAL_SPEED := 1.4 ## m/s a los que da pasos de STRIDE
const DUTY := 0.62        ## parte del ciclo con el pie en el suelo
const FRONT := 0.255      ## a qué distancia por delante apoya (en ciclos)

var pose := Pose.NORMAL
## Quieta en la postura actual (para fotos y pruebas).
var frozen := false
## A dónde mira (punto global; INF: a nada en particular).
var look_target := Vector3.INF
## 0..1: golpea el suelo con el pie y consulta el reloj.
var impatience := 0.0
var skel: Skeleton3D
## Punto en la palma de la mano derecha: lo que se le cuelgue sigue a la mano.
var hand: Node3D

var _phase := 0.0
var _walk := 0.0
var _stride := STRIDE
var _speed := 0.0
var _last := Vector3.INF
var _last_yaw := 0.0
var _t := 0.0
var _seed := 0.0
var _swing := 1.0  ## cada persona balancea los brazos un poco distinto
var _blend := {Pose.BROWSE: 0.0, Pose.HOLD: 0.0, Pose.PAY: 0.0, Pose.REACH: 0.0, Pose.THINK: 0.0, Pose.CARRY: 0.0, Pose.BID: 0.0}
var _look := Vector3.ZERO  ## giro, inclinación y cuánto manda (0..1), ya suavizados
var _tap := 0.0
var _gest := Gesture.NONE
var _gest_t := 0.0
var _gest_len := 1.0
var _rest: Array[Vector3] = []  ## posición de cada hueso en reposo (en el esqueleto)
var _feet: Array = []
var _height := 1.8
var _tuck := [0.0, 0.0]  ## cuánto se recoge cada brazo (en el modelo vienen abiertos)


func setup(data: PersonData) -> void:
	name = "Persona"
	skel = AutoRig.build_skeleton(data)
	add_child(skel)
	for b in data.bones:
		_rest.append(b["pos"])
	_feet = data.feet
	_height = data.height
	for k in 2:
		_tuck[k] = 0.75 * maxf(0.0, data.splay[k] - deg_to_rad(9.0))
	_seed = randf() * 100.0
	_phase = randf() * TAU
	_swing = randf_range(0.85, 1.15)
	var att := BoneAttachment3D.new()
	att.bone_name = "antebrazo_d"
	skel.add_child(att)
	hand = Node3D.new()
	hand.name = "Mano"
	hand.position = data.hand_r
	att.add_child(hand)


func height() -> float:
	return _height


## Posición de un hueso en reposo.
func rest(bone: int) -> Vector3:
	return _rest[bone]


func gesture(kind: Gesture, seconds := 1.3) -> void:
	_gest = kind
	_gest_t = 0.0
	_gest_len = seconds


## Sigue `look_target` con la cabeza si está más o menos delante.
func _track(delta: float) -> void:
	var want := Vector3(_look.x, _look.y, 0.0)
	if look_target.is_finite():
		var d := global_transform.basis.inverse() * (look_target - global_position - Vector3(0, 1.6, 0))
		var yaw := atan2(d.x, d.z)
		if absf(yaw) < deg_to_rad(105.0):
			want = Vector3(clampf(yaw, -1.0, 1.0), clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.4, 0.6), 1.0)
	_look = _look.lerp(want, 1.0 - exp(-delta * 5.0))


func _process(delta: float) -> void:
	if frozen:
		return
	_t += delta
	_gest_t += delta
	if _gest_t >= _gest_len:
		_gest = Gesture.NONE
	_tap = move_toward(_tap, impatience, delta * 1.5)
	_track(delta)
	var p := global_position
	var yaw := global_rotation.y
	var moved := 0.0
	if _last != Vector3.INF:
		moved = Vector2(p.x - _last.x, p.z - _last.z).length()
		if moved > 1.0:  # teletransporte (aparece o lo colocan): no es un paso
			moved = 0.0
		# Girar en el sitio también se hace dando pasitos.
		moved = maxf(moved, absf(angle_difference(_last_yaw, yaw)) * 0.14)
	moved /= maxf(scale.y, 0.1)  # el que es más bajo da más pasos
	_last = p
	_last_yaw = yaw
	_speed = lerpf(_speed, moved / maxf(delta, 0.0001), minf(1.0, delta * 10.0))
	var going := _speed > 0.12
	_walk = move_toward(_walk, 1.0 if going else 0.0, delta * 3.5)
	# Más despacio, pasos más cortos.
	_stride = clampf(0.45 + 0.9 * _speed / NORMAL_SPEED, 0.5, STRIDE * 1.1)
	var adv := moved / _stride
	if not going and _walk > 0.0:
		adv = maxf(adv, delta * 0.8 * _walk)  # al pararse, termina el paso en vez de arrastrar los pies
	_phase = fmod(_phase + adv * TAU, TAU)
	for k in _blend:
		_blend[k] = move_toward(_blend[k], 1.0 if pose == k else 0.0, delta * 2.5)
	_animate()


## Curva suave para entrar y salir de una postura.
static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _animate() -> void:
	var w := _ease(_walk)
	var idle := 1.0 - w
	var amp := w * clampf(_stride / STRIDE, 0.0, 1.1)
	var cyc := _phase / TAU  # 0: el talón izquierdo toca el suelo; 0.5: el derecho
	var c := cos(_phase)     # +1: pie izquierdo delante; -1: derecho delante
	var load := cos(_phase - 0.25 * TAU)  # +1: todo el peso en la izquierda
	var browse := _ease(_blend[Pose.BROWSE])
	var hold := _ease(_blend[Pose.HOLD])
	var pay := _ease(_blend[Pose.PAY])
	var reach_p := _ease(_blend[Pose.REACH])
	var think := _ease(_blend[Pose.THINK])
	var carry := _ease(_blend[Pose.CARRY])
	var bid := _ease(_blend[Pose.BID])
	browse = maxf(browse, think * 0.55)
	var tap := _ease(_tap) * idle
	# Gesto: entra y sale suave.
	var env := smoothstep(0.0, 0.22, _gest_t) * smoothstep(0.0, 0.3, _gest_len - _gest_t) if _gest != Gesture.NONE else 0.0
	var g_nod := env if _gest == Gesture.NOD else 0.0
	var g_no := env if _gest == Gesture.NO else 0.0
	var g_wave := env if _gest == Gesture.WAVE else 0.0
	# Respiración (algo más rápida andando) y cambio de peso de una pierna a otra al esperar.
	var breath := sin(_t * lerpf(1.6, 2.6, w) + _seed)
	var shift := clampf(sin(_t * 0.42 + _seed) * 1.8, -1.0, 1.0) * idle

	# --- Caderas: avanzan con la pierna, ceden hacia la que vuela y se cargan sobre la que apoya.
	var hip_yaw := -deg_to_rad(6.5) * c * amp
	var hip_roll := deg_to_rad(3.5) * cos(_phase - 0.18 * TAU) * amp + deg_to_rad(2.0) * shift
	var hips_rot := Quaternion.from_euler(Vector3(0, hip_yaw, hip_roll))
	var hips := _rest[AutoRig.B_HIPS]
	hips.x += 0.020 * load * amp + 0.022 * shift
	hips.y += (-0.030 + 0.016 * cos(2.0 * _phase - 0.6 * TAU)) * amp - 0.004 * absf(shift)
	hips.z += -0.03 * browse
	# --- Pies.
	var ankles: Array[Vector3] = []
	var pitches: Array[float] = []
	var bends: Array[float] = []
	for k in 2:
		var f := _foot(fposmod(cyc + 0.5 * k, 1.0), k, _stride * w, amp)
		var a := _rest[AutoRig.B_FOOT_L + AutoRig.LEG_STEP * k]
		# Al andar, los pies pisan más cerca de la línea del centro.
		ankles.append(Vector3(a.x * lerpf(1.0, 0.72, amp), a.y + f.y, a.z + f.x))
		if k == 1 and tap > 0.0:
			# Golpecitos con la punta del pie, girando sobre el talón (en tandas).
			var beat := maxf(0.0, sin(_t * 11.0)) * smoothstep(-0.1, 0.3, sin(_t * 0.9 + _seed))
			var tp := -deg_to_rad(13.0) * beat * tap
			var pz: float = _feet[k]["heel"] - a.z
			ankles[k] += Vector3(0, a.y * cos(tp) + pz * sin(tp) - a.y, pz + a.y * sin(tp) - pz * cos(tp))
			f.z += tp
		pitches.append(f.z)
		bends.append(f.w)
	# La cadera baja lo justo para que las dos piernas lleguen a su pie.
	for k in 2:
		var b := AutoRig.B_THIGH_L + AutoRig.LEG_STEP * k
		var off := hips_rot * (_rest[b] - _rest[AutoRig.B_HIPS])
		var reach := 0.998 * (_rest[b].distance_to(_rest[b + 1]) + _rest[b + 1].distance_to(_rest[b + 2]))
		var flat := Vector2(ankles[k].x - hips.x - off.x, ankles[k].z - hips.z - off.z).length_squared()
		hips.y = minf(hips.y, ankles[k].y - off.y + sqrt(maxf(reach * reach - flat, 0.0)))
	skel.set_bone_pose_position(AutoRig.B_HIPS, hips)
	skel.set_bone_pose_rotation(AutoRig.B_HIPS, hips_rot)
	var thigh_x := [0.0, 0.0]
	for k in 2:
		thigh_x[k] = _leg(k, hips, hips_rot, ankles[k], pitches[k], bends[k])

	# --- Tronco: la cintura y el pecho giran al revés que la cadera, y se inclinan un poco.
	var chest_yaw := deg_to_rad(8.0) * cos(_phase - 0.03 * TAU) * amp * _swing
	var chest_roll := -deg_to_rad(2.0) * load * amp - deg_to_rad(1.2) * shift
	var lean := deg_to_rad(4.0) * amp + deg_to_rad(1.0) * sin(2.0 * _phase) * amp \
		+ deg_to_rad(13.0) * browse + deg_to_rad(4.0) * pay + deg_to_rad(15.0) * reach_p - deg_to_rad(0.9) * breath * idle
	var turn := chest_yaw + deg_to_rad(9.0) * pay * idle + deg_to_rad(14.0) * reach_p + _look.x * 0.18 * _look.z * idle + deg_to_rad(3.0) * sin(_t * 0.31 + _seed) * idle
	_rot(AutoRig.B_WAIST, lean * 0.45, (turn - hip_yaw) * 0.45, (chest_roll - hip_roll) * 0.55)
	_rot(AutoRig.B_CHEST, lean * 0.55, (turn - hip_yaw) * 0.55, (chest_roll - hip_roll) * 0.45)
	# El pecho se hincha hacia delante y los hombros suben al tomar aire.
	var puff := (breath * 0.5 + 0.5) * lerpf(1.0, 0.8, w)
	_move(AutoRig.B_BREATH, Vector3(0, 0.004, 0.010) * puff)

	# --- Cabeza: deshace el giro del tronco (la vista va al frente) y mira alrededor si espera.
	var look := deg_to_rad(24.0) * sin(_t * 0.37 + _seed) * idle * (1.0 - browse) * (1.0 - pay) * (1.0 - 0.6 * hold)
	look *= 1.0 - _look.z
	# De vez en cuando mira el reloj que lleva; con prisa, más.
	var glance := maxf(maxf(0.0, sin(_t * 0.6 + _seed)), tap * smoothstep(0.1, 0.5, sin(_t * 1.1))) * hold
	var seek := _look.z * (1.0 - glance)
	var nod := deg_to_rad(16.0) * browse - lean * (1.0 - browse) * 0.8 + deg_to_rad(14.0) * glance \
		+ (_look.y - lean * 0.2 * (1.0 - browse)) * seek * (1.0 - browse) + deg_to_rad(16.0) * reach_p \
		+ deg_to_rad(9.0) * (1.0 - cos(_gest_t * 9.0)) * g_nod
	var head_yaw := look + deg_to_rad(10.0) * sin(_t * 0.8 + _seed) * browse - turn - deg_to_rad(12.0) * glance \
		+ _look.x * seek * (1.0 - browse * 0.6) + deg_to_rad(17.0) * sin(_gest_t * 11.0) * g_no
	var tilt := deg_to_rad(5.0) * think
	_rot(AutoRig.B_NECK, nod * 0.4, head_yaw * 0.4, -chest_roll * 0.5 + tilt)
	_rot(AutoRig.B_HEAD, nod * 0.6, head_yaw * 0.6, -chest_roll * 0.5 + tilt)

	# --- Brazos: péndulo contrario a la pierna de su lado, con un pelín de retraso; el codo se
	# dobla al ir hacia delante y el hombro acompaña. El derecho además sostiene el reloj o paga.
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var step := AutoRig.ARM_STEP * k
		var busy := minf(1.0, hold + pay + reach_p + think + carry + bid) if k == 1 else maxf(g_wave, carry)
		var free := 1.0 - busy
		var back := side * cos(_phase - 0.05 * TAU) * amp * _swing  # +1: brazo atrás
		var elbow := side * cos(_phase - 0.10 * TAU) * amp * _swing
		var arm := deg_to_rad(19.0 * back - 3.0 * amp) - lean * (idle * 0.9 + 0.5 * w)
		var fore := -deg_to_rad(12.0 * amp + 11.0 * maxf(0.0, -elbow) + 3.0 * idle)
		if k == 1:
			arm = arm * free - deg_to_rad(15.0) * hold - deg_to_rad(38.0) * pay \
				- deg_to_rad(62.0) * reach_p - deg_to_rad(40.0) * think - deg_to_rad(62.0) * bid
			fore = fore * free - deg_to_rad(74.0 + 8.0 * glance) * hold - deg_to_rad(42.0) * pay \
				- deg_to_rad(16.0) * reach_p - deg_to_rad(122.0 + 3.0 * sin(_t * 1.7)) * think - deg_to_rad(88.0) * bid
		else:
			arm = arm * free - deg_to_rad(38.0) * g_wave
			fore = fore * free - deg_to_rad(112.0) * g_wave
		arm -= deg_to_rad(26.0) * carry
		fore -= deg_to_rad(62.0) * carry
		var twist := 0.0  # hacia dentro o hacia fuera
		if k == 1:
			twist = deg_to_rad(58.0) * think + deg_to_rad(6.0) * reach_p
		else:
			twist = deg_to_rad(38.0) * g_wave
		twist -= side * deg_to_rad(6.0) * carry
		var shrug := deg_to_rad(7.0) * g_no
		_rot(AutoRig.B_CLAV_L + step, 0, deg_to_rad(5.0) * cos(_phase - 0.05 * TAU) * amp * free,
			side * (deg_to_rad(0.8) * puff + shrug))
		_rot(AutoRig.B_ARM_L + step, arm, twist, side * (deg_to_rad(3.5) * amp * free + shrug - _tuck[k]) - chest_roll * 0.6)
		_rot(AutoRig.B_FORE_L + step, fore, 0, deg_to_rad(20.0) * sin(_gest_t * 12.0) * g_wave if k == 0 else 0.0)
	if skel.get_bone_count() > AutoRig.B_COAT:
		_coat(thigh_x, hip_roll)


## Faldón del abrigo (solo algunos empleados): el muslo que avanza empuja la parte de delante y el
## que se queda atrás, la de detrás; el otro lado cuelga y lo sigue solo un poco.
func _coat(thigh_x: Array, hip_roll: float) -> void:
	for q in 4:
		var mine: float = thigh_x[q % 2]
		var other: float = thigh_x[1 - q % 2]
		var ang := 0.0
		if q < 2:
			ang = minf(minf(mine * 0.85, other * 0.4), 0.0) + maxf(mine, 0.0) * 0.12
		else:
			ang = maxf(maxf(mine * 0.8, other * 0.4), 0.0) + minf(mine, 0.0) * 0.12
		_rot(AutoRig.B_COAT + q, ang, 0, -hip_roll * 0.6)


## Dónde está el tobillo en el momento `t` (0..1) del ciclo de su pierna, respecto a su sitio
## de reposo: x = adelante, y = arriba, z = giro del pie (+: punta abajo), w = doblez de dedos.
## `s`: metros por ciclo; `amp`: 0 quieta, 1 andando a paso normal.
func _foot(t: float, k: int, s: float, amp: float) -> Vector4:
	if t < DUTY:
		return _planted(t, k, s, amp)
	# En el aire: del despegue al apoyo siguiente, llegando ya a la velocidad del suelo.
	var u := (t - DUTY) / (1.0 - DUTY)
	var a := _planted(DUTY, k, s, amp)
	var b := _planted(0.0, k, s, amp)
	var e := 0.02
	var va := (a.x - _planted(DUTY - e, k, s, amp).x) / e * (1.0 - DUTY)
	var vb := (_planted(e, k, s, amp).x - b.x) / e * (1.0 - DUTY)
	var u2 := u * u
	var u3 := u2 * u
	var x := (2.0 * u3 - 3.0 * u2 + 1.0) * a.x + (u3 - 2.0 * u2 + u) * va \
		+ (3.0 * u2 - 2.0 * u3) * b.x + (u3 - u2) * vb
	var y := lerpf(a.y, b.y, _ease(u)) + 0.035 * sin(PI * u) * amp
	var pitch := lerpf(a.z, b.z, _ease(clampf(u * 1.25, 0.0, 1.0)))
	return Vector4(x, y, pitch, a.w * (1.0 - _ease(clampf(u * 2.5, 0.0, 1.0))))


## Pie en el suelo: talón, planta entera y despegue rodando sobre la bola del pie.
func _planted(t: float, k: int, s: float, amp: float) -> Vector4:
	var pitch := 0.0
	if t < 0.10:
		pitch = -deg_to_rad(17.0) * (1.0 - _ease(t / 0.10)) * amp
	elif t > 0.30:
		var q := (t - 0.30) / (DUTY - 0.30)
		pitch = deg_to_rad(50.0) * q * q * (1.6 - 0.6 * q) * amp
	var ankle := _rest[AutoRig.B_FOOT_L + AutoRig.LEG_STEP * k]
	var pz: float = (_feet[k]["heel"] if pitch < 0.0 else _feet[k]["ball"]) - ankle.z
	var x := s * (FRONT - t) + pz + ankle.y * sin(pitch) - pz * cos(pitch)
	var y := ankle.y * cos(pitch) + pz * sin(pitch) - ankle.y
	return Vector4(x, y, pitch, maxf(pitch, 0.0))


## Coloca muslo, pierna, pie y dedos para que el tobillo quede en `ankle` (en el esqueleto).
## Devuelve cuánto se inclina el muslo (-: hacia delante).
func _leg(k: int, hips: Vector3, hips_rot: Quaternion, ankle: Vector3, pitch: float, bend: float) -> float:
	var b := AutoRig.B_THIGH_L + AutoRig.LEG_STEP * k
	var r0 := _rest[b]
	var r1 := _rest[b + 1]
	var r2 := _rest[b + 2]
	var hip := hips + hips_rot * (r0 - _rest[AutoRig.B_HIPS])
	var l1 := r0.distance_to(r1)
	var l2 := r1.distance_to(r2)
	var to := ankle - hip
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.9999)
	var dir := to.normalized()
	var fwd := hips_rot * Vector3(0, 0, 1)
	var pole := (fwd - dir * fwd.dot(dir)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var knee := hip + dir * along + pole * sqrt(maxf(l1 * l1 - along * along, 0.0))
	var side0 := (r2 - r0).cross(Vector3(0, 0, 1)).normalized()
	var side := dir.cross(pole).normalized()
	var g1 := Quaternion(_frame(knee - hip, side) * _frame(r1 - r0, side0).transposed())
	var g2 := Quaternion(_frame(hip + dir * d - knee, side) * _frame(r2 - r1, side0).transposed())
	var foot := Quaternion(Vector3(1, 0, 0), pitch)
	skel.set_bone_pose_rotation(b, hips_rot.inverse() * g1)
	skel.set_bone_pose_rotation(b + 1, g1.inverse() * g2)
	skel.set_bone_pose_rotation(b + 2, g2.inverse() * foot)
	_rot(b + 3, -bend, 0, 0)
	return atan2(-(knee.z - hip.z), hip.y - knee.y)


static func _frame(dir: Vector3, side: Vector3) -> Basis:
	var y := dir.normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _rot(bone: int, x: float, y: float, z: float) -> void:
	skel.set_bone_pose_rotation(bone, Quaternion.from_euler(Vector3(x, y, z)))


func _move(bone: int, offset: Vector3) -> void:
	skel.set_bone_pose_position(bone, skel.get_bone_rest(bone).origin + offset)

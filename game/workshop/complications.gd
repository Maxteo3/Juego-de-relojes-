class_name Complications
extends RefCounted
## Las funciones que se ven en la esfera: reserva de marcha, fase de la luna, segundo huso, hora
## mundial, calendario perpetuo... Las partes que se mueven quedan anotadas en "agujas" de la pieza
## (malla, qué marca, ángulo base) y WatchHands les da el ángulo de verdad: la luna es la de hoy.

const B := preload("res://workshop/part_builder.gd")
const NIGHT := Color(0.03, 0.06, 0.2)
const MOON := Color(0.96, 0.84, 0.5)
## Nombre y explicación de cada función, para las webs y el banco.
const NAMES := {
	"reserve": ["Reserva de marcha", "Una aguja dice cuánta cuerda le queda."],
	"gmt": ["Segundo huso", "Una cuarta aguja da la vuelta en 24 horas y marca la hora de otro país."],
	"moon": ["Fases de la luna", "La luna de la esfera es la que hay esta noche en el cielo."],
	"open": ["Esqueleto", "Sin esfera: se ven girar las ruedas por delante y por detrás."],
	"flyback": ["Cronógrafo con fecha grande", "Contadores que vuelven a cero de golpe y fecha en dos ventanas."],
	"world": ["Hora mundial", "Un aro de día y noche da la hora en 24 ciudades a la vez."],
	"perpetual": ["Calendario perpetuo", "Día, fecha, mes y luna. Sabe qué años son bisiestos."],
	"repeater": ["Repetición de minutos", "Con una palanca toca la hora: grave las horas, doble los cuartos, agudo los minutos."],
	"tourbillon": ["Tourbillon", "El corazón del reloj da una vuelta por minuto."],
}


static func dial(n: PartNode, part: PartInstance, look: Dictionary, top: float, trim: Color, ink: Color) -> void:
	if not n.has_meta("agujas"):
		n.set_meta("agujas", [])
	for f: String in look.get("extras", []):
		match f:
			"reserve": _reserve(n, part, top, trim, ink)
			"moon": _moon(n, part, Vector3(0, top, 0.0082), 0.0043, trim, part.def.proto_color)
			"stars": _stars(n, part, top)
			"flyback": _big_date(n, part, top, trim)
			"world": _world(n, part, top, trim)
			"perpetual": _perpetual(n, part, top, trim, ink)


static func _mat(part: PartInstance, c: Color, metal := 0.0, rough := 0.45) -> StandardMaterial3D:
	return B.material_for(part.def, part.condition, c, metal, rough)


static func _moving(n: PartNode, st: SurfaceTool, mat: Material, at: Vector3, which: int) -> void:
	n.get_meta("agujas").append([n.add_mesh(st.commit(), mat, at), which, 0.0])


static func _ticks(st: SurfaceTool, c: Vector3, count: int, r: float, len: float, w: float, from := 0.0, span := TAU) -> void:
	for i in count:
		var a := from + span * i / (count if span == TAU else count - 1)
		B._box(st, Vector3(w, 0.00004, len), Transform3D(Basis(Vector3.UP, -a), c + B._polar(r - len / 2.0, a, 0.00004)))


## Aguja fina de contador, con contrapeso.
static func _small_hand(len: float) -> SurfaceTool:
	var st := B._st()
	B._hand_facet(st, B._v2([0.0002, 0.0010, 0.00026, -len * 0.55, 0.0, -len, -0.00026, -len * 0.55, -0.0002, 0.0010]), 0.0, 0.00012, 0.00014)
	B._cyl(st, 0.00045, 0.0003, B._xf(Vector3(0, 0.0002, 0)), 16)
	return st


static func _reserve(n: PartNode, part: PartInstance, top: float, trim: Color, ink: Color) -> void:
	var c := Vector3(0, top, 0.0116)
	const R := 0.0058
	var span := deg_to_rad(50.0)
	var red := B._st()
	B._band(red, R - 0.0008, R, top + 0.00004, -span, -span * 0.45, Vector2(0, c.z))
	n.add_mesh(red.commit(), _mat(part, Color(0.85, 0.16, 0.1)))
	var good := B._st()
	B._band(good, R - 0.0008, R, top + 0.00004, -span * 0.41, span, Vector2(0, c.z))
	n.add_mesh(good.commit(), _mat(part, trim, 1.0, 0.2))
	var ticks := B._st()
	_ticks(ticks, c, 7, R + 0.0009, 0.0007, 0.00016, -span, span * 2.0)
	n.add_mesh(ticks.commit(), _mat(part, ink))
	B._label(n, "72", c + Vector3(0.0043, 0.00004, -0.0021), B._flat_basis(0.0), 0.0007, ink, false)
	B._label(n, "0", c + Vector3(-0.0043, 0.00004, -0.0021), B._flat_basis(0.0), 0.0007, ink, false)
	B._label(n, "RESERVA", c + Vector3(0, 0.00004, 0.0018), B._flat_basis(0.0), 0.0007, ink, false)
	_moving(n, _small_hand(0.0050), _mat(part, trim, 1.0, 0.15), c, WatchHands.RESERVE)


## Ventana de la luna: el disco lleva dos lunas y dos cejas las esconden al crecer y menguar.
static func _moon(n: PartNode, part: PartInstance, c: Vector3, r: float, trim: Color, cover_color: Color) -> void:
	var k := r / 0.0043
	var sky := B._st()
	B._cyl(sky, r, 0.00005, B._xf(c + Vector3(0, 0.00002, 0)), 56)
	n.add_mesh(sky.commit(), _mat(part, NIGHT, 0.3, 0.25))
	var stars := B._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 16:
		var at := Vector2.from_angle(rng.randf_range(PI, TAU)) * sqrt(rng.randf()) * r * 0.9
		B._extrude(stars, _spark(at, rng.randf_range(0.00011, 0.00022) * k), 0.00002, B._xf(c + Vector3(0, 0.00005, 0)))
	n.add_mesh(stars.commit(), _mat(part, MOON, 0.6, 0.3))
	var moon := B._st()
	var seas := B._st()
	for s: float in [-1.0, 1.0]:
		B._lathe(moon, B._v2([0.00135 * k, 0.00007, 0.0012 * k, 0.00013, 0.0, 0.00016]), 32, B._xf(Vector3(0, 0, s * 0.0024 * k)))
		for p in [[-0.0004, -0.0003, 0.00034], [0.0005, 0.0001, 0.00026], [-0.0001, 0.0006, 0.0002]]:
			B._cyl(seas, p[2] * k, 0.00002, B._xf(Vector3(p[0] * k * s, 0.000165, (p[1] - 0.0024) * k * s)), 14)
	_moving(n, moon, _mat(part, MOON, 0.7, 0.25), c, WatchHands.MOON)
	_moving(n, seas, _mat(part, MOON.darkened(0.3), 0.5, 0.45), c, WatchHands.MOON)
	# Tapa de abajo, con las dos cejas.
	var low := PackedVector2Array()
	for i in 33:
		low.append(Vector2.from_angle(PI * i / 32.0) * r * 0.99)
	var edge: Array = []
	const HUMP := 0.00152
	for i in 65:
		# Más puntos donde la ceja cae casi vertical, para que la curva salga redonda.
		var t := i / 64.0
		var x := -cos(PI * fmod(t * 2.0, 1.0)) * HUMP + (-0.0024 if t < 0.5 else 0.0024)
		if i == 64:
			x = 0.0024 + HUMP
		var p := Vector2(x, -sqrt(maxf(0.0, HUMP * HUMP - pow(absf(x) - 0.0024, 2.0)))) * k
		if p.length() > r * 0.985:
			p = p.normalized() * r * 0.985
		low.append(p)
		edge.append(c + Vector3(p.x, 0.0003, p.y))
	var cover := B._st()
	B._extrude(cover, low, 0.00012, B._xf(c + Vector3(0, 0.00018, 0)))
	n.add_mesh(cover.commit(), _mat(part, cover_color, 1.0 if cover_color == trim else 0.35, 0.3))
	var line := B._st()  # filete pulido que remata el corte
	B._tube(line, edge, 0.00013 * k, 5)
	n.add_mesh(line.commit(), _mat(part, trim, 1.0, 0.12))
	var rim := B._st()
	B._rim(rim, B._v2([r * 0.97, 0.0, r * 0.97, 0.00032, r, 0.00038, r * 1.06, 0.0]), 64, B._xf(c))
	n.add_mesh(rim.commit(), _mat(part, trim, 1.0, 0.12))


static func _spark(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 8:
		out.append(at + Vector2.from_angle(PI / 4 * i) * r * (1.0 if i % 2 == 0 else 0.35))
	return out


## Cielo estrellado en el fondo de la esfera.
static func _stars(n: PartNode, part: PartInstance, top: float) -> void:
	var st := B._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 130:
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.0154
		if (absf(p.x) < 0.0058 and p.y > -0.0108 and p.y < -0.0054) or p.distance_to(Vector2(0, 0.0082)) < 0.0052:
			continue
		B._extrude(st, _spark(p, 0.00009 + 0.0002 * pow(rng.randf(), 4.0)), 0.00002, B._xf(Vector3(0, top + 0.00001, 0)))
	n.add_mesh(st.commit(), _mat(part, Color(0.95, 0.9, 0.75), 0.5, 0.3))


## Fecha grande: dos ventanas juntas, una por cifra.
static func _big_date(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var c := Vector3(0, top, -0.0119)
	var fr := B._st()
	var pl := B._st()
	for s: float in [-1.0, 1.0]:
		var x := s * 0.00135
		B._bevel(fr, B._v2([x - 0.00135, -0.0017, x + 0.00135, -0.0017, x + 0.00135, 0.0017, x - 0.00135, 0.0017]), 0.0003, 0.00012, B._xf(c))
		B._box(pl, Vector3(0.0022, 0.0001, 0.0029), B._xf(c + Vector3(x, 0.0003, 0)))
		B._label(n, "2", c + Vector3(x, 0.00037, 0), B._flat_basis(0.0), 0.0025, Color(0.05, 0.05, 0.06), true)
	n.add_mesh(fr.commit(), _mat(part, trim, 1.0, 0.15))
	n.add_mesh(pl.commit(), _mat(part, Color(0.95, 0.95, 0.93), 0.0, 0.5))


## Aro de 24 horas, mitad día y mitad noche, que gira al revés; y un globo en el centro.
static func _world(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var day := B._st()
	var night := B._st()
	var marks := B._st()
	var dark := B._st()
	B._band(day, 0.0112, 0.0138, 0.00004, -PI / 2, PI / 2)
	B._band(night, 0.0112, 0.0138, 0.00004, PI / 2, PI * 1.5)
	for i in 24:
		var a := TAU * i / 24.0
		if i == 0 or i == 12:
			continue
		var st := dark if i < 6 or i > 18 else marks
		B._box(st, Vector3(0.00028, 0.00004, 0.0013 if i % 3 == 0 else 0.0007), Transform3D(Basis(Vector3.UP, -a), B._polar(0.0125, a, 0.00007)))
	for p in BrandLogo.scaled("solenne", 0.0011, Vector2(0, -0.0125)):
		B._extrude(dark, p, 0.00005, B._xf(Vector3(0, 0.00005, 0)))
	for p in BrandLogo.scaled("ilvane", 0.0010, Vector2(0, 0.0125)):
		B._extrude(marks, p, 0.00005, B._xf(Vector3(0, 0.00005, 0)))
	var at := Vector3(0, top, 0)
	_moving(n, day, _mat(part, Color(0.95, 0.85, 0.6), 0.2, 0.4), at, WatchHands.DAY_RING)
	_moving(n, night, _mat(part, NIGHT, 0.3, 0.3), at, WatchHands.DAY_RING)
	_moving(n, marks, _mat(part, Color(0.95, 0.9, 0.75)), at, WatchHands.DAY_RING)
	_moving(n, dark, _mat(part, Color(0.6, 0.35, 0.08)), at, WatchHands.DAY_RING)
	var gold := B._st()
	for r: float in [0.0109, 0.0138]:
		B._rim(gold, B._v2([r, 0.0, r, 0.00012, r + 0.0003, 0.00012, r + 0.0003, 0.0]), 80, B._xf(at))
	# Globo: meridianos y paralelos en relieve.
	for q: float in [-0.75, -0.4, 0.0, 0.4, 0.75]:
		var line: Array = []
		for i in 25:
			var t := deg_to_rad(lerpf(-90.0, 90.0, i / 24.0))
			line.append(at + Vector3(cos(t) * q * 0.0108, 0.00003, sin(t) * 0.0108))
		B._tube(gold, line, 0.00006, 4)
	for z: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
		var hw := sqrt(1.0 - z * z) * 0.0108
		B._tube(gold, [at + Vector3(-hw, 0.00003, z * 0.0108), at + Vector3(0, 0.00003, z * 0.0108), at + Vector3(hw, 0.00003, z * 0.0108)], 0.00006, 4)
	n.add_mesh(gold.commit(), _mat(part, trim, 1.0, 0.2))


static func _perpetual(n: PartNode, part: PartInstance, top: float, trim: Color, ink: Color) -> void:
	var plate := B._st()
	var rim := B._st()
	var ticks := B._st()
	var blue := Color(0.06, 0.12, 0.5)
	for e in [[-0.0083, ["L", "M", "X", "J", "V", "S", "D"], WatchHands.WEEKDAY], [0.0083, ["E", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"], WatchHands.MONTH]]:
		var c := Vector3(e[0], top, 0)
		var names: Array = e[1]
		B._cyl(plate, 0.0039, 0.00004, B._xf(c + Vector3(0, 0.00002, 0)), 44)
		B._rim(rim, B._v2([0.0038, 0.0, 0.0038, 0.0002, 0.0040, 0.00026, 0.0042, 0.0]), 56, B._xf(c))
		for i in names.size():
			var a: float = TAU * i / names.size()
			B._label(n, names[i], c + B._polar(0.0030, a, 0.00006), B._flat_basis(a), 0.0009 if names.size() > 7 else 0.0011, ink, true)
		_moving(n, _small_hand(0.0024), _mat(part, blue, 1.0, 0.2), c + Vector3(0, 0.00004, 0), e[2])
	# Abajo: la fecha alrededor de la luna.
	var c6 := Vector3(0, top, 0.0083)
	B._cyl(plate, 0.0049, 0.00004, B._xf(c6 + Vector3(0, 0.00002, 0)), 48)
	B._rim(rim, B._v2([0.0048, 0.0, 0.0048, 0.0002, 0.0050, 0.00026, 0.0052, 0.0]), 64, B._xf(c6))
	_ticks(ticks, c6, 31, 0.0047, 0.0005, 0.00013)
	for d in [1, 6, 11, 16, 21, 26]:
		var a: float = TAU * (d - 1) / 31.0
		B._label(n, str(d), c6 + B._polar(0.0038, a, 0.00006), B._flat_basis(a), 0.0008, ink, true)
	_moon(n, part, c6 + Vector3(0, 0.00004, 0), 0.0030, trim, trim)
	var hand := B._st()
	B._hand_facet(hand, B._v2([0.00018, 0.0008, 0.0002, -0.0030, 0.0, -0.0045, -0.0002, -0.0030, -0.00018, 0.0008]), 0.0, 0.00036, 0.00012)
	B._cyl(hand, 0.0004, 0.0005, B._xf(Vector3(0, 0.0003, 0)), 16)
	_moving(n, hand, _mat(part, blue, 1.0, 0.2), c6, WatchHands.DATE)
	n.add_mesh(plate.commit(), _mat(part, (part.def.proto_color as Color).lightened(0.35), 0.0, 0.4))
	n.add_mesh(rim.commit(), _mat(part, trim, 1.0, 0.12))
	n.add_mesh(ticks.commit(), _mat(part, ink))


## Cuántos tonos toca la repetición: [horas, cuartos, minutos que sobran].
static func chime(hour: int, minute: int) -> Vector3i:
	return Vector3i((hour + 11) % 12 + 1, minute / 15, minute % 15)

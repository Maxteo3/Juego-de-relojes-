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
	"regatta": ["Cuenta atrás de regata", "Cinco ventanas cambian de color, una por minuto, hasta la largada."],
	"jump": ["Hora saltante", "La hora se lee en una ventana y salta de golpe al cumplirse los sesenta minutos."],
	"retro": ["Fecha retrógrada", "La aguja recorre un abanico y el día 1 vuelve de un salto al principio."],
	"orbit": ["Planetario", "Los planetas giran alrededor del sol, en el lugar en el que están hoy."],
	"twin": ["Doble tourbillon", "Dos jaulas que giran una al revés de la otra y se reparten el esfuerzo."],
	"regulator": ["Regulador", "Horas arriba, segundos abajo y los minutos solos en el centro."],
	"sun": ["Salida y puesta del sol", "Dos agujas marcan a qué hora amanece y anochece hoy."],
	"tide": ["Mareas", "La aguja sigue a la luna: arriba pleamar, abajo bajamar."],
	"automaton": ["Autómata", "Cada diez segundos la figura de la esfera se mueve, empujada por una leva."],
	"carousel": ["Carrusel", "El volante viaja en una jaula que da una vuelta por hora."],
	"sky": ["Cielo sidéreo", "El disco de estrellas da la vuelta en 23 horas y 56 minutos."],
	"equation": ["Ecuación del tiempo", "Cuántos minutos se adelanta o se atrasa hoy el sol verdadero."],
	"eclipse": ["Próximo eclipse", "Una aguja cuenta los días que faltan para el próximo eclipse de sol."],
	"secular": ["Calendario secular", "Una aguja que da la vuelta en cuatrocientos años, además de sonería y calendario perpetuo."],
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
			"jump": _jump(n, part, top, trim)
			"regatta": _regatta(n, part, top, trim, look["accent"])
			"retro": _retro(n, part, top, trim, ink)
			"orbit": _orbit(n, part, top, trim)
			"twin": B._tourbillon(n, part, top, look, -1.0)
			"regulator": _regulator(n, part, top, trim, ink)
			"sun": _sun(n, part, top, trim)
			"tide": _tide(n, part, top, trim)
			"automaton": _automaton(n, part, top, trim)
			"carousel": _carousel(n, part, top, trim)
			"sky": _sky(n, part, top, trim)
			"equation": _equation(n, part, top, trim, ink)
			"eclipse": _eclipse(n, part, top, trim)
			"secular": _secular(n, part, top, trim, ink)


## Ventanas que atraviesan la esfera, para que se vea el disco que gira detrás.
static func windows(extras: Array) -> Array:
	if extras.has("jump"):
		return [B._v2([-0.0027, -0.0114, 0.0027, -0.0114, 0.0027, -0.0074, -0.0027, -0.0074])]
	if extras.has("regatta"):
		return [-32.0, -16.0, 0.0, 16.0, 32.0].map(func(a: float) -> PackedVector2Array:
			var c := B._polar(0.0131, deg_to_rad(a), 0.0)
			return B._circle(Vector2(c.x, c.z), 0.00145, 28))
	return []


## Hora saltante: un disco con las doce horas detrás de la ventana.
static func _jump(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var disc := B._st()
	B._band(disc, 0.0062, 0.0126, -0.00042, 0.0, TAU)
	_moving(n, disc, _mat(part, Color(0.95, 0.94, 0.9), 0.0, 0.5), Vector3.ZERO, WatchHands.JUMP)
	var nums := B._st()
	for h in 12:
		var a := TAU * h / 12.0
		_number(nums, str(12 if h == 0 else h), 0.0042, Transform3D(B._flat_basis(a), B._polar(0.0094, a, -0.00039)))
	_moving(n, nums, _mat(part, Color(0.05, 0.05, 0.07), 0.0, 0.5), Vector3.ZERO, WatchHands.JUMP)
	var fr := B._st()
	var inner: PackedVector2Array = windows(["jump"])[0]
	var outer := B._inset(inner, -0.0005)
	for i in 4:
		var j := (i + 1) % 4
		B._bevel(fr, PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]), 0.00026, 0.0001, B._xf(Vector3(0, top, 0)))
	n.add_mesh(fr.commit(), _mat(part, trim, 1.0, 0.12))


## Número recortado en malla (los rótulos no sirven para lo que gira).
static func _number(st: SurfaceTool, text: String, size: float, xf: Transform3D) -> void:
	var t := TextMesh.new()
	t.font = ThemeDB.fallback_font
	t.font_size = 48
	t.pixel_size = size / 48.0
	t.depth = 0.0
	t.curve_step = 2.0
	t.text = text
	# La negrita automática de la fuente deja sin malla al 1 y al 4: se engrosa repitiéndolo corrido.
	for dx: float in [-0.02, 0.02]:
		st.append_from(t, 0, xf * Transform3D(Basis.IDENTITY, Vector3(dx * size, 0, 0)))


## Regata: detrás de las cinco ventanas gira un disco mitad azul y mitad rojo.
static func _regatta(n: PartNode, part: PartInstance, top: float, trim: Color, red_color: Color) -> void:
	var red := B._st()
	var blue := B._st()
	B._band(red, 0.0110, 0.0150, -0.0004, deg_to_rad(-40.0), deg_to_rad(44.0))
	B._band(blue, 0.0110, 0.0150, -0.0004, deg_to_rad(-124.0), deg_to_rad(-40.0))
	_moving(n, red, _mat(part, red_color, 0.0, 0.35), Vector3.ZERO, WatchHands.REGATTA)
	_moving(n, blue, _mat(part, Color(0.05, 0.2, 0.62), 0.0, 0.35), Vector3.ZERO, WatchHands.REGATTA)
	var rims := B._st()
	for i in 5:
		B._rim(rims, B._v2([0.00142, -0.0003, 0.00142, 0.00016, 0.0016, 0.00024, 0.0018, 0.0002, 0.0019, 0.0]), 32,
			B._xf(B._polar(0.0131, deg_to_rad(-32.0 + 16.0 * i), top)))
	n.add_mesh(rims.commit(), _mat(part, trim, 1.0, 0.12))


## Fecha retrógrada: medio abanico de 31 días, abajo.
static func _retro(n: PartNode, part: PartInstance, top: float, trim: Color, ink: Color) -> void:
	var c := Vector3(0, top, 0.0040)
	const R := 0.0092
	var from := deg_to_rad(240.0)
	var span := deg_to_rad(-120.0)
	const FOLDS := 15
	var folds: Array[SurfaceTool] = [B._st(), B._st()]  # el abanico: pliegues claros y oscuros
	var wide := span - 0.24
	for i in FOLDS:
		B._band(folds[i % 2], 0.0030, R + 0.0003, top + 0.00003, from + 0.12 + wide * i / FOLDS, from + 0.12 + wide * (i + 1) / FOLDS, Vector2(0, c.z))
	n.add_mesh(folds[0].commit(), _mat(part, Color(0.98, 0.91, 0.83), 0.0, 0.4))
	n.add_mesh(folds[1].commit(), _mat(part, Color(0.93, 0.8, 0.7), 0.0, 0.4))
	ink = (part.def.proto_color as Color).darkened(0.55)
	var gold := B._st()
	for r: float in [0.0030, R + 0.0002]:
		B._band(gold, r, r + 0.00018, top + 0.00006, from + 0.12, from + span - 0.12, Vector2(0, c.z))
	n.add_mesh(gold.commit(), _mat(part, trim, 1.0, 0.15))
	var ticks := B._st()
	_ticks(ticks, c, 31, R, 0.0006, 0.00013, from, span)
	for d in [1, 6, 11, 16, 21, 26, 31]:
		var a: float = from + span * (d - 1) / 30.0
		B._box(ticks, Vector3(0.00022, 0.00005, 0.0011), Transform3D(Basis(Vector3.UP, -a), c + B._polar(R - 0.00055, a, 0.00005)))
		B._label(n, str(d), c + B._polar(R - 0.0019, a, 0.00007), B._flat_basis(a + PI), 0.0012, ink, true)
	n.add_mesh(ticks.commit(), _mat(part, ink))
	_moving(n, _small_hand(0.0086), _mat(part, Color(0.08, 0.12, 0.42), 1.0, 0.2), c, WatchHands.RETRO)


## Planetario: el sol en el centro y cuatro planetas en sus órbitas, donde están hoy.
static func _orbit(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var at := Vector3(0, top, 0)
	var stars := B._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 70:
		var p := Vector2.from_angle(rng.randf() * TAU) * lerpf(0.0030, 0.0138, sqrt(rng.randf()))
		if p.length() > 0.0108 and (p.y > 0.0100 or p.y < -0.0075):  # sitio de la marca
			continue
		B._extrude(stars, _spark(p, 0.0001 + 0.0002 * pow(rng.randf(), 3.0)), 0.00002, B._xf(at))
	n.add_mesh(stars.commit(), _mat(part, Color(0.95, 0.92, 0.8), 0.5, 0.3))
	var sun := B._st()
	for p in BrandLogo.scaled("solenne", 0.0031):
		B._extrude(sun, p, 0.00012, B._xf(at))
	n.add_mesh(sun.commit(), _mat(part, Color(1.0, 0.74, 0.22), 0.7, 0.2))
	var rings := B._st()
	for e in [[0.0042, 0.00052, Color(0.72, 0.66, 0.6), WatchHands.MERCURY], [0.0061, 0.00078, Color(0.95, 0.78, 0.45), WatchHands.VENUS],
			[0.0082, 0.00086, Color(0.12, 0.42, 0.9), WatchHands.EARTH], [0.0103, 0.00070, Color(0.86, 0.27, 0.12), WatchHands.MARS]]:
		var r: float = e[0]
		var k: float = e[1]
		B._rim(rings, B._v2([r - 0.00006, 0.0, r - 0.00006, 0.00005, r + 0.00006, 0.00005, r + 0.00006, 0.0]), 72, B._xf(at))
		var ball := B._st()
		B._lathe(ball, B._v2([k, 0.00002, k * 0.92, 0.00014, k * 0.7, 0.00023, k * 0.4, 0.00028, 0.0, 0.0003]), 22, B._xf(Vector3(0, 0, -r)))
		_moving(n, ball, _mat(part, e[2], 0.0, 0.2), at, e[3])
		if e[3] == WatchHands.EARTH:  # tierra firme, y la luna al lado
			var land := B._st()
			for q in [[-0.00024, -0.0002, 0.00026], [0.00026, 0.00012, 0.00022], [-0.00012, 0.00036, 0.00014]]:
				B._cyl(land, q[2], 0.00006, B._xf(Vector3(q[0], 0.00027, q[1] - r)), 10)
			_moving(n, land, _mat(part, Color(0.2, 0.62, 0.3), 0.0, 0.4), at, e[3])
			var moon := B._st()
			B._lathe(moon, B._v2([0.00026, 0.00002, 0.0002, 0.00016, 0.0, 0.0002]), 12, B._xf(Vector3(0.00115, 0, -r - 0.0004)))
			_moving(n, moon, _mat(part, Color(0.92, 0.92, 0.9), 0.0, 0.3), at, e[3])
	n.add_mesh(rings.commit(), _mat(part, trim, 1.0, 0.2))


## Subesfera hundida con su aro.
static func _well(n: PartNode, part: PartInstance, c: Vector3, r: float, trim: Color, color: Color) -> void:
	var plate := B._st()
	B._cyl(plate, r, 0.00004, B._xf(c + Vector3(0, 0.00002, 0)), 48)
	n.add_mesh(plate.commit(), _mat(part, color, 0.2, 0.35))
	var rim := B._st()
	B._rim(rim, B._v2([r - 0.0001, 0.0, r - 0.0001, 0.0002, r + 0.0001, 0.00028, r + 0.0004, 0.0]), 56, B._xf(c))
	n.add_mesh(rim.commit(), _mat(part, trim, 1.0, 0.12))


## Regulador: arriba las horas y abajo los segundos, cada uno en su subesfera.
static func _regulator(n: PartNode, part: PartInstance, top: float, trim: Color, ink: Color) -> void:
	var ticks := B._st()
	for s: float in [-1.0, 1.0]:
		var c := Vector3(0, top, 0.0082 * s)
		_well(n, part, c, 0.0048, trim, (part.def.proto_color as Color).lightened(0.4))
		_ticks(ticks, c, 12 if s < 0.0 else 60, 0.0046, 0.0007 if s < 0.0 else 0.0004, 0.00022 if s < 0.0 else 0.0001)
		for i in 12 if s < 0.0 else 4:
			var a := TAU * i / (12.0 if s < 0.0 else 4.0)
			var text := str(12 if i == 0 else i) if s < 0.0 else str(60 if i == 0 else i * 15)
			B._label(n, text, c + B._polar(0.0034, a, 0.00006), B._flat_basis(0.0), 0.0010, ink, true)
	n.add_mesh(ticks.commit(), _mat(part, ink))


## Salida y puesta del sol: escala de 24 horas, con el mediodía arriba.
static func _sun(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var c := Vector3(0, top, 0.0083)
	_well(n, part, c, 0.0048, trim, NIGHT)
	var day := B._st()
	B._band(day, 0.0, 0.0030, top + 0.00006, -PI / 2, PI / 2, Vector2(0, c.z))
	n.add_mesh(day.commit(), _mat(part, Color(0.98, 0.76, 0.34), 0.3, 0.3))
	var rays := B._st()
	for p in BrandLogo.scaled("solenne", 0.0011, Vector2(0, -0.0015)):
		B._extrude(rays, p, 0.00004, B._xf(c + Vector3(0, 0.00006, 0)))
	n.add_mesh(rays.commit(), _mat(part, Color(0.86, 0.42, 0.08), 0.4, 0.3))
	var moon := B._st()
	for p in BrandLogo.scaled("ilvane", 0.0010, Vector2(0, 0.0016)):
		B._extrude(moon, p, 0.00004, B._xf(c + Vector3(0, 0.00005, 0)))
	n.add_mesh(moon.commit(), _mat(part, MOON, 0.6, 0.3))
	var ticks := B._st()
	_ticks(ticks, c, 24, 0.0046, 0.0004, 0.00012)
	n.add_mesh(ticks.commit(), _mat(part, B.PRINT_WHITE))
	for e in [["12", 0.0], ["18", PI / 2], ["24", PI], ["6", -PI / 2]]:
		B._label(n, e[0], c + B._polar(0.0037, e[1], 0.00007), B._flat_basis(0.0), 0.0009, B.PRINT_WHITE, true)
	_moving(n, _small_hand(0.0034), _mat(part, Color(1.0, 0.86, 0.45), 1.0, 0.15), c, WatchHands.SUNRISE)
	_moving(n, _small_hand(0.0034), _mat(part, Color(0.95, 0.3, 0.12), 0.4, 0.25), c + Vector3(0, 0.0002, 0), WatchHands.SUNSET)


## Mareas: arriba pleamar, abajo bajamar. En la punta de la aguja va la luna, que es quien tira del agua.
static func _tide(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var c := Vector3(0, top, 0.0083)
	_well(n, part, c, 0.0048, trim, Color(0.01, 0.13, 0.19))
	var foam := B._st()
	for w in [[0.0006, 0.0040, 0.00016], [0.0017, 0.0036, 0.00013], [0.0027, 0.0029, 0.0001]]:
		var line: Array = []
		for i in 25:
			var x := lerpf(-w[1], w[1], i / 24.0)
			line.append(c + Vector3(x, 0.00008, w[0] + sin(x * 3400.0 + w[0] * 900.0) * 0.00028))
		B._tube(foam, line, w[2], 5)
	n.add_mesh(foam.commit(), _mat(part, Color(0.25, 0.72, 0.8), 0.3, 0.25))
	var ticks := B._st()
	_ticks(ticks, c, 12, 0.0046, 0.0004, 0.00014)
	n.add_mesh(ticks.commit(), _mat(part, B.PRINT_WHITE))
	B._label(n, "PLEAMAR", c + Vector3(0, 0.00007, -0.0033), B._flat_basis(0.0), 0.0006, B.PRINT_WHITE, true)
	B._label(n, "BAJAMAR", c + Vector3(0, 0.00024, 0.0036), B._flat_basis(0.0), 0.0006, B.PRINT_WHITE, true)
	_moving(n, _small_hand(0.0036), _mat(part, trim.lightened(0.3), 1.0, 0.15), c + Vector3(0, 0.0002, 0), WatchHands.TIDE)
	var ball := B._st()
	B._lathe(ball, B._v2([0.00055, 0.0002, 0.0005, 0.00045, 0.0003, 0.0006, 0.0, 0.00065]), 18, B._xf(Vector3(0, 0, -0.0024)))
	_moving(n, ball, _mat(part, MOON, 0.6, 0.25), c + Vector3(0, 0.0002, 0), WatchHands.TIDE)


## Autómata: una cabeza de dragón que abre la mandíbula.
static func _automaton(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var c := Vector3(-0.0008, top, 0.0092)
	var mm := func(flat: Array) -> PackedVector2Array: return Transform2D(0.0, Vector2.ONE * 0.001, 0.0, Vector2.ZERO) * B._v2(flat)
	var gold := B._st()
	B._bevel(gold, mm.call([-5.0, 2.6, -4.8, 0.6, -3.4, -0.9, -4.9, -2.5, -2.4, -1.9, -2.6, -3.3, -0.6, -2.1, 0.6, -1.75, 2.4, -1.5, 3.4, -1.7, 4.3, -0.9, 4.6, 0.0,
		4.2, 0.65, 3.9, 0.05, 3.3, 0.1, 3.05, 0.6, 2.75, 0.12, 1.9, 0.15, 1.65, 0.55, 1.35, 0.15, -0.4, 0.2, -1.0, 1.6, -2.0, 3.2, -4.0, 3.9]), 0.0007, 0.00028, B._xf(c))
	n.add_mesh(gold.commit(), _mat(part, trim, 1.0, 0.2))
	# Escamas del cuello y la ceja, en verde y rojo.
	var scales := B._st()
	for q in [[-3.7, 1.0], [-2.7, 0.5], [-3.9, 2.2], [-2.9, 1.7], [-1.9, 1.2], [-3.1, 2.9], [-2.1, 2.3]]:
		B._lathe(scales, B._v2([0.00042, 0.0, 0.0003, 0.00016, 0.0, 0.0002]), 10, B._xf(c + Vector3(q[0] * 0.001, 0.00066, q[1] * 0.001)))
	n.add_mesh(scales.commit(), _mat(part, Color(0.05, 0.45, 0.22), 0.5, 0.15))
	var eye := B._st()
	B._lathe(eye, B._v2([0.00042, 0.0006, 0.00036, 0.0009, 0.0, 0.00102]), 16, B._xf(c + Vector3(0.0007, 0, -0.00085)))
	n.add_mesh(eye.commit(), _mat(part, Color(0.85, 0.05, 0.04), 0.0, 0.05))
	var fire := B._st()
	B._bevel(fire, mm.call([5.0, 0.7, 6.0, -0.5, 6.0, 0.2, 7.8, -0.5, 6.9, 0.6, 8.0, 1.0, 6.7, 1.3, 7.2, 2.2, 5.7, 1.6]), 0.0004, 0.00015, B._xf(c))
	n.add_mesh(fire.commit(), _mat(part, Color(1.0, 0.36, 0.06), 0.2, 0.25))
	var jaw := B._st()  # gira sobre la bisagra, en el fondo de la boca
	B._bevel(jaw, mm.call([-0.5, -0.1, 0.9, 0.35, 1.5, 0.3, 1.75, -0.1, 2.0, 0.3, 3.1, 0.3, 3.4, -0.15, 3.65, 0.25, 4.3, 0.2, 4.0, 0.95, 2.4, 1.35, 0.8, 1.45, -0.4, 0.9]), 0.0006, 0.00022)
	B._lathe(jaw, B._v2([0.0005, 0.0, 0.0005, 0.0008, 0.0003, 0.00095, 0.0, 0.00095]), 16)
	_moving(n, jaw, _mat(part, trim, 1.0, 0.2), c + Vector3(-0.0004, 0, 0.0006), WatchHands.AUTOMATON)


## Carrusel: la jaula da una vuelta por hora; adentro late el volante.
static func _carousel(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var c := Vector3(0, top, 0.0082)
	_well(n, part, c, 0.0050, trim, Color(0.05, 0.02, 0.02))
	var ring := B._st()
	B._lathe(ring, B._v2([0.0043, 0.00008, 0.0043, 0.0002, 0.0047, 0.0002, 0.0047, 0.00008, 0.0043, 0.00008]), 48)
	for k in 3:
		B._bevel(ring, B._v2([-0.0004, 0.0, 0.0004, 0.0, 0.00022, -0.0045, -0.00022, -0.0045]), 0.0002, 0.0001,
			Transform3D(Basis(Vector3.UP, TAU * k / 3.0), Vector3(0, 0.00055, 0)))
	_moving(n, ring, _mat(part, B.STEEL, 1.0, 0.1), c, WatchHands.CAROUSEL)
	var mark := B._st()  # la llama: por ella se ve dónde va la jaula
	B._bevel(mark, B._v2([-0.0006, -0.0030, 0.0006, -0.0030, 0.0, -0.0046]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0006, 0)))
	_moving(n, mark, _mat(part, Color(1.0, 0.34, 0.06), 0.2, 0.25), c, WatchHands.CAROUSEL)
	var wheel := B._st()
	B._lathe(wheel, B._v2([0.0028, 0.00026, 0.0028, 0.00046, 0.0033, 0.00046, 0.0033, 0.00026, 0.0028, 0.00026]), 40)
	for k in 2:
		B._box(wheel, Vector3(0.0058, 0.0001, 0.0003), Transform3D(Basis(Vector3.UP, PI / 2 * k), Vector3(0, 0.00036, 0)))
	_moving(n, wheel, _mat(part, B.GOLD, 1.0, 0.15), c, WatchHands.BALANCE)
	var ruby := B._st()
	B._lathe(ruby, B._v2([0.0006, 0.0007, 0.0004, 0.00095, 0.0, 0.00095]), 16, B._xf(c))
	n.add_mesh(ruby.commit(), _mat(part, Color(0.75, 0.04, 0.12), 0.0, 0.06))


## Cielo sidéreo: el disco de estrellas, con dos constelaciones y el horizonte fijo por encima.
static func _sky(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var c := Vector3(0, top, 0.0082)
	_well(n, part, c, 0.0052, trim, Color(0.015, 0.03, 0.12))
	var stars := B._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 46:
		B._extrude(stars, _spark(Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.0047, 0.00009 + 0.00018 * pow(rng.randf(), 3.0)), 0.00002, B._xf(Vector3(0, 0.00005, 0)))
	var lines := B._st()
	for shape: Array in [[-3.4, -1.6, -2.5, -2.1, -1.6, -1.9, -0.8, -2.4, 0.2, -2.1, 0.0, -3.1, -0.9, -3.3, -0.8, -2.4], [0.9, 1.2, 1.7, 0.5, 2.6, 1.0, 3.1, 0.1, 3.9, 0.7]]:
		var path: Array = []
		for i in range(0, shape.size(), 2):
			var p := Vector2(shape[i], shape[i + 1]) * 0.001
			path.append(Vector3(p.x, 0.00006, p.y))
			B._extrude(stars, _spark(p, 0.00034), 0.00003, B._xf(Vector3(0, 0.00007, 0)))
		B._tube(lines, path, 0.00004, 4)
	_moving(n, stars, _mat(part, Color(0.96, 0.95, 0.88), 0.4, 0.3), c, WatchHands.SKY)
	_moving(n, lines, _mat(part, Color(0.45, 0.62, 0.9), 0.3, 0.4), c, WatchHands.SKY)
	var horizon: Array = []
	for i in 49:
		var a := TAU * i / 48.0
		horizon.append(c + Vector3(cos(a) * 0.0040, 0.0002, sin(a) * 0.0034 - 0.0010))
	var gold := B._st()
	B._tube(gold, horizon, 0.0001, 5)
	n.add_mesh(gold.commit(), _mat(part, trim, 1.0, 0.15))
	for e in [["N", Vector3(0, 0.0002, 0.0035)], ["S", Vector3(0, 0.0002, -0.0048)]]:
		B._label(n, e[0], c + e[1], B._flat_basis(0.0), 0.0007, B.PRINT_WHITE, true)


## Ecuación del tiempo: de -15 a +17 minutos, seis grados por minuto.
static func _equation(n: PartNode, part: PartInstance, top: float, trim: Color, ink: Color) -> void:
	var c := Vector3(0, top, 0.0083)
	_well(n, part, c, 0.0048, trim, Color(0.97, 0.98, 0.98))
	var per := deg_to_rad(6.0)
	for e in [[-15.0, 0.0, Color(0.32, 0.5, 0.86)], [0.0, 17.0, Color(0.96, 0.7, 0.25)]]:
		var arc := B._st()
		B._band(arc, 0.0040, 0.0045, top + 0.00006, e[0] * per, e[1] * per, Vector2(0, c.z))
		n.add_mesh(arc.commit(), _mat(part, e[2], 0.3, 0.3))
	var ticks := B._st()
	for m in range(-15, 18):
		var len := 0.0008 if m % 5 == 0 else 0.0004
		B._box(ticks, Vector3(0.00012, 0.00004, len), Transform3D(Basis(Vector3.UP, -m * per), c + B._polar(0.0040 - len / 2.0, m * per, 0.00006)))
	n.add_mesh(ticks.commit(), _mat(part, ink))
	for m in [-15, -10, -5, 0, 5, 10, 15]:
		B._label(n, ("+" if m > 0 else "") + str(m), c + B._polar(0.0027, m * per, 0.00007), B._flat_basis(0.0), 0.0007, ink, true)
	B._label(n, "MINUTOS", c + Vector3(0, 0.00007, 0.0022), B._flat_basis(0.0), 0.0006, ink, false)
	_moving(n, _small_hand(0.0040), _mat(part, Color(0.08, 0.16, 0.5), 1.0, 0.2), c, WatchHands.EQUATION)


## Días que faltan para el próximo eclipse: dos grados por día.
static func _eclipse(n: PartNode, part: PartInstance, top: float, trim: Color) -> void:
	var c := Vector3(0, top, 0.0082)
	_well(n, part, c, 0.0046, trim, Color(0.03, 0.03, 0.04))
	var ticks := B._st()
	_ticks(ticks, c, 36, 0.0044, 0.00035, 0.0001)
	_ticks(ticks, c, 12, 0.0044, 0.0007, 0.00016)
	n.add_mesh(ticks.commit(), _mat(part, trim, 1.0, 0.2))
	for d in [0, 30, 60, 90, 120, 150]:
		B._label(n, str(d), c + B._polar(0.0031, deg_to_rad(d * 2.0), 0.00007), B._flat_basis(0.0), 0.0008, trim.lightened(0.3), true)
	var hand := B._st()
	B._hand_facet(hand, B._v2([0.0002, 0.0010, 0.00022, -0.0015, -0.00022, -0.0015, -0.0002, 0.0010]), 0.0, 0.00012, 0.00014)
	B._cyl(hand, 0.00045, 0.0003, B._xf(Vector3(0, 0.0002, 0)), 16)
	B._lathe(hand, B._v2([0.00062, 0.0001, 0.00062, 0.0003, 0.00085, 0.0003, 0.00085, 0.0001, 0.00062, 0.0001]), 24, B._xf(Vector3(0, 0, -0.0023)))
	B._hand_facet(hand, B._v2([0.0002, -0.0031, 0.0, -0.0043, -0.0002, -0.0031]), 0.0, 0.00012, 0.00014)
	_moving(n, hand, _mat(part, trim, 1.0, 0.12), c, WatchHands.ECLIPSE)
	var disc := B._st()  # la luna, tapando el sol
	B._cyl(disc, 0.00064, 0.0001, B._xf(Vector3(0, 0.00026, -0.0023)), 24)
	_moving(n, disc, _mat(part, Color(0.01, 0.01, 0.012), 0.0, 0.2), c, WatchHands.ECLIPSE)


## Calendario secular: un cursor recorre el borde de la esfera en cuatrocientos años.
static func _secular(n: PartNode, part: PartInstance, top: float, trim: Color, ink: Color) -> void:
	var at := Vector3(0, top, 0)
	var ring := B._st()
	B._rim(ring, B._v2([0.01520, 0.0, 0.01520, 0.00010, 0.01535, 0.00010, 0.01535, 0.0]), 80, B._xf(at))
	n.add_mesh(ring.commit(), _mat(part, trim, 1.0, 0.15))
	for e in [["100", PI / 2], ["200", PI], ["300", -PI / 2]]:
		B._label(n, e[0], at + B._polar(0.0143, e[1], 0.00007), B._flat_basis(0.0), 0.0008, ink, true)
	var cur := B._st()
	B._bevel(cur, B._v2([-0.0008, -0.0159, 0.0008, -0.0159, 0.0, -0.0139]), 0.0004, 0.00016)
	_moving(n, cur, _mat(part, Color(0.95, 0.32, 0.55), 0.5, 0.15), at, WatchHands.SECULAR)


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
		WatchHands.show_date(n.get_child(-1), "decena" if s < 0.0 else "unidad")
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
	var blue := Color(0.06, 0.12, 0.5) if ink.get_luminance() < 0.5 else trim  # que se vea sobre la subesfera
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
	n.add_mesh(plate.commit(), _mat(part, (part.def.proto_color as Color).lightened(0.35 if ink.get_luminance() < 0.5 else 0.06), 0.0, 0.4))
	n.add_mesh(rim.commit(), _mat(part, trim, 1.0, 0.12))
	n.add_mesh(ticks.commit(), _mat(part, ink))


## Cuántos tonos toca la repetición: [horas, cuartos, minutos que sobran].
static func chime(hour: int, minute: int) -> Vector3i:
	return Vector3i((hour + 11) % 12 + 1, minute / 15, minute % 15)

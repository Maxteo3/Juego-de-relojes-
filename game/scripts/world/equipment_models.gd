extends RefCounted
## Modelos 3D del equipo del menú "Muebles y equipo" (el frente mira a +Z, apoyados en y = 0).

const Sites = preload("res://scripts/core/brand_sites.gd")

const BRASS := Color(0.86, 0.66, 0.3)
const STEEL := Color(0.75, 0.77, 0.8)
const DARK := Color(0.09, 0.09, 0.11)
const PAPER := Color(0.96, 0.93, 0.84)
const INK := Color(0.16, 0.14, 0.2)


## null si `id` no tiene modelo.
static func build(id: String) -> Node3D:
	var root := Node3D.new()
	var k := ShapeKit.new()
	match id:
		"timegrapher":
			_timegrapher(k, root)
		"auth_kit":
			_auth_kit(k, root)
		"calibre_analyzer":
			_analyzer(k, root)
		"ads", "ads_big":
			_ads(k, root)
		"wholesale", "wholesale_gold":
			_wholesale(k, root)
		"school":
			_school(k, root)
		_:
			root.free()
			return null
	k.xf = Transform3D.IDENTITY
	k.build(root)
	return root


static func _at(pos: Vector3, deg := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(deg * PI / 180.0), pos)


## Texto pegado a la pieza que se está dibujando; mira a +Z de esa pieza. `h`: alto en metros.
static func _text(root: Node3D, xf: Transform3D, text: String, pos: Vector3, h: float, color: Color, font := "", bold := true) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = h / 64.0
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	if font != "":
		l.font = Sites.font(font, bold)
	l.transform = xf * Transform3D(Basis.IDENTITY, pos)
	root.add_child(l)


## Rueda dentada tumbada (eje Y).
static func _gear(k: ShapeKit, r: float, pos: Vector3, color: Color, teeth: int, axis := Vector3.UP) -> void:
	k.knurl("metal", r, 0.006, pos, axis, color, teeth)
	k.turn("metal", [[r * 0.16, 0.006], [r * 0.16, 0.011], [0.0, 0.011]], pos, axis, STEEL, 12)
	k.turn("vidrio", [[r * 0.09, 0.011], [r * 0.07, 0.013], [0.0, 0.0135]], pos, axis, Color(0.8, 0.05, 0.15), 10)


## Reloj sencillo mirando a `axis`: caja, esfera, índices y agujas.
static func _watch(k: ShapeKit, r: float, base: Transform3D, dial: Color, band: Color) -> void:
	var old := k.xf
	k.xf = old * base
	k.turn("metal", [[r * 0.9, -r * 0.3], [r, -r * 0.2], [r, 0.0], [r * 0.86, r * 0.1], [r * 0.82, 0.03 * r]], Vector3.ZERO, Vector3.BACK, STEEL, 40)
	k.turn("liso", [[r * 0.84, 0.0], [0.0, 0.0]], Vector3(0, 0, r * 0.03), Vector3.BACK, dial, 40)
	for i in 12:
		var a := TAU * i / 12.0
		k.box("luz", Vector3(r * 0.05, r * (0.2 if i % 3 == 0 else 0.12), r * 0.02), Vector3(sin(a), cos(a), 0) * r * 0.68 + Vector3(0, 0, r * 0.05), Color(0.95, 0.93, 0.85), Vector3(0, 0, -a))
	for h in [[-0.95, 0.42, 0.07], [0.95, 0.6, 0.05]]:
		k.box("luz", Vector3(r * h[2], r * h[1], r * 0.02), Vector3(sin(h[0]), cos(h[0]), 0) * r * h[1] / 2.0 + Vector3(0, 0, r * 0.08), Color(0.95, 0.93, 0.85), Vector3(0, 0, -h[0]))
	k.knurl("metal", r * 0.13, r * 0.16, Vector3(r, 0, -r * 0.1), Vector3.RIGHT, STEEL, 12)
	for s: float in [-1.0, 1.0]:
		k.rbox("cuero", Vector3(r * 1.05, r * 1.3, r * 0.16), Vector3(0, s * r * 1.55, -r * 0.12), band, r * 0.05)
	k.xf = old


## Consola con pantalla de trazas y micrófono con un reloj sujeto.
static func _timegrapher(k: ShapeKit, root: Node3D) -> void:
	var body := Color(0.88, 0.88, 0.85)
	k.rbox("pintura", Vector3(0.52, 0.09, 0.3), Vector3(-0.12, 0.057, 0), body, 0.012)
	k.rbox("metal", Vector3(0.5, 0.012, 0.31), Vector3(-0.12, 0.1, 0), Color(0.5, 0.52, 0.56), 0.004)
	for x in [-0.33, 0.09]:
		for z in [-0.11, 0.11]:
			k.turn("goma", [[0.018, 0.0], [0.018, 0.013]], Vector3(x, 0, z), Vector3.UP, DARK, 14)
	for i in 3:
		k.knurl("metal", 0.02, 0.022, Vector3(-0.31 + 0.065 * i, 0.057, 0.15), Vector3.BACK, Color(0.24, 0.25, 0.28), 20)
	for i in 4:
		k.rbox("liso", Vector3(0.03, 0.02, 0.012), Vector3(-0.07 + 0.042 * i, 0.057, 0.152), [Color(0.2, 0.62, 0.3), Color(0.9, 0.7, 0.2), Color(0.3, 0.45, 0.8), Color(0.75, 0.2, 0.18)][i], 0.003)
	# Pantalla inclinada.
	k.xf = _at(Vector3(-0.12, 0.235, -0.045), Vector3(-14, 0, 0))
	k.rbox("pintura", Vector3(0.48, 0.27, 0.07), Vector3.ZERO, body, 0.014)
	k.rbox("liso", Vector3(0.43, 0.22, 0.01), Vector3(0, 0, 0.034), DARK, 0.004)
	k.box("luz", Vector3(0.41, 0.2, 0.002), Vector3(0, 0, 0.0395), Color(0.02, 0.09, 0.08))
	for i in 9:
		k.box("luz", Vector3(0.0012, 0.135, 0.001), Vector3(-0.2 + 0.05 * i, -0.028, 0.041), Color(0.05, 0.24, 0.2))
	for i in 4:
		k.box("luz", Vector3(0.4, 0.0012, 0.001), Vector3(0, -0.09 + 0.042 * i, 0.041), Color(0.05, 0.24, 0.2))
	for i in 46:
		for s: float in [-1.0, 1.0]:
			k.box("luz", Vector3(0.0045, 0.0045, 0.001), Vector3(-0.195 + 0.0085 * i, -0.03 + s * 0.02 + 0.0007 * i + 0.002 * sin(i * 2.3), 0.042), Color(0.35, 1.0, 0.55))
	for t in [["+3 s/d", -0.13], ["285°", 0.0], ["0,1 ms", 0.125]]:
		_text(root, k.xf, t[0], Vector3(t[1], 0.07, 0.042), 0.036, Color(0.6, 1.0, 0.75), "tecnica")
	k.xf = Transform3D.IDENTITY
	# Micrófono: base, mordazas y el reloj que está midiendo.
	k.rbox("metal", Vector3(0.17, 0.035, 0.17), Vector3(0.31, 0.018, 0.02), Color(0.35, 0.36, 0.4), 0.006)
	k.turn("metal", [[0.02, 0.0], [0.014, 0.02], [0.014, 0.09], [0.026, 0.1], [0.026, 0.115], [0.0, 0.115]], Vector3(0.31, 0.035, 0.0), Vector3.UP, STEEL, 24)
	k.xf = _at(Vector3(0.31, 0.2, 0.03), Vector3(-35, 0, 0))
	k.rbox("metal", Vector3(0.17, 0.016, 0.05), Vector3(0, -0.0, -0.035), Color(0.4, 0.41, 0.45), 0.004)
	for s: float in [-1.0, 1.0]:
		k.rbox("metal", Vector3(0.018, 0.05, 0.055), Vector3(s * 0.082, 0, -0.012), BRASS, 0.004)
	_watch(k, 0.058, Transform3D.IDENTITY, Color(0.1, 0.16, 0.32), Color(0.55, 0.45, 0.42))
	k.xf = Transform3D.IDENTITY
	k.rod("goma", [Vector3(0.31, 0.02, -0.065), Vector3(0.3, 0.012, -0.13), Vector3(0.22, 0.01, -0.17), Vector3(0.13, 0.02, -0.17), Vector3(0.08, 0.05, -0.145)], 0.006, DARK, 8)


## Maletín de cuero abierto con lupa, linterna ultravioleta, pinzas y certificado.
static func _auth_kit(k: ShapeKit, root: Node3D) -> void:
	var foam := Color(0.13, 0.13, 0.16)
	k.rbox("cuero", Vector3(0.6, 0.11, 0.38), Vector3(0, 0.055, 0), Color.WHITE, 0.01)
	k.rbox("goma", Vector3(0.56, 0.012, 0.34), Vector3(0, 0.108, 0), foam, 0.003)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.rbox("metal", Vector3(0.045, 0.05, 0.045), Vector3(x * 0.281, 0.028, z * 0.171), BRASS, 0.008)
		k.rbox("metal", Vector3(0.045, 0.035, 0.012), Vector3(x * 0.18, 0.085, 0.193), BRASS, 0.003)
	k.rod("cuero", [Vector3(-0.075, 0.07, 0.19), Vector3(-0.07, 0.06, 0.225), Vector3(-0.04, 0.055, 0.24), Vector3(0.04, 0.055, 0.24), Vector3(0.07, 0.06, 0.225), Vector3(0.075, 0.07, 0.19)], 0.011, Color(0.75, 0.7, 0.7), 10)
	# Tapa.
	k.xf = _at(Vector3(0, 0.11, -0.19), Vector3(-14, 0, 0))
	k.rbox("cuero", Vector3(0.6, 0.38, 0.05), Vector3(0, 0.19, -0.02), Color.WHITE, 0.01)
	k.rbox("goma", Vector3(0.55, 0.33, 0.006), Vector3(0, 0.19, 0.005), Color(0.3, 0.07, 0.1), 0.002)
	_text(root, k.xf, "AUTENTICIDAD", Vector3(0, 0.305, 0.0095), 0.045, BRASS.lightened(0.2), "clasica")
	# Fichas de números de serie en la tapa.
	for i in 3:
		var x := -0.17 + 0.17 * i
		k.rbox("liso", Vector3(0.14, 0.17, 0.003), Vector3(x, 0.155, 0.011), PAPER, 0.001)
		k.turn("metal", [[0.032, 0.0], [0.032, 0.006], [0.026, 0.008], [0.0, 0.008]], Vector3(x, 0.18, 0.012), Vector3.BACK, [STEEL, BRASS, Color(0.8, 0.55, 0.45)][i], 28)
		_text(root, k.xf, ["N.º 48213", "N.º 07756", "N.º 91040"][i], Vector3(x, 0.117, 0.014), 0.021, INK, "tecnica")
		k.box("liso", Vector3(0.1, 0.003, 0.001), Vector3(x, 0.095, 0.013), Color(0.6, 0.57, 0.5))
	k.xf = Transform3D.IDENTITY
	# Lupa con mango.
	var c := Vector3(-0.17, 0.125, -0.03)
	k.turn("metal", [[0.075, -0.008], [0.083, -0.004], [0.083, 0.008], [0.075, 0.012], [0.071, 0.008], [0.071, -0.004]], c, Vector3.UP, BRASS, 40)
	k.turn("transparente", [[0.073, 0.0], [0.045, 0.007], [0.0, 0.01]], c, Vector3.UP, Color(0.65, 0.85, 1.0, 0.4), 32)
	k.turn("madera", [[0.0, 0.0], [0.01, 0.002], [0.014, 0.05], [0.017, 0.09], [0.012, 0.11], [0.0, 0.113]], c + Vector3(0.05, 0, 0.066), Vector3(0.55, 0, 0.8), Color(0.45, 0.24, 0.14), 20)
	# Linterna ultravioleta con su luz.
	var t := Vector3(0.02, 0.137, -0.1)
	k.turn("metal", [[0.0, 0.0], [0.016, 0.0], [0.016, 0.12], [0.024, 0.14], [0.024, 0.17], [0.02, 0.17]], t, Vector3(1, 0, 0.12), Color(0.16, 0.16, 0.2), 24)
	k.turn("luz", [[0.021, 0.168], [0.0, 0.168]], t, Vector3(1, 0, 0.12), Color(0.62, 0.35, 1.0), 24)
	k.rbox("luz", Vector3(0.018, 0.004, 0.01), t + Vector3(0.06, 0.016, 0.007), Color(0.7, 0.45, 1.0), 0.001)
	# Pinzas y reloj a examinar.
	for s: float in [-1.0, 1.0]:
		k.rod("metal", [Vector3(0.0, 0.122, 0.03 + s * 0.002), Vector3(0.06, 0.122, 0.035 + s * 0.011), Vector3(0.15, 0.122, 0.05 + s * 0.001)], 0.004, STEEL, 6, 0.0015)
	_watch(k, 0.04, _at(Vector3(0.2, 0.13, 0.06), Vector3(-90, 0, 0)), Color(0.12, 0.3, 0.22), Color(0.4, 0.35, 0.35))


## Microscopio con cámara, un movimiento en la platina y monitor.
static func _analyzer(k: ShapeKit, root: Node3D) -> void:
	var white := Color(0.9, 0.91, 0.93)
	var grey := Color(0.27, 0.29, 0.33)
	k.rbox("pintura", Vector3(0.3, 0.05, 0.34), Vector3(-0.19, 0.025, 0), white, 0.014)
	k.rbox("pintura", Vector3(0.09, 0.4, 0.08), Vector3(-0.19, 0.24, -0.12), white, 0.014)
	k.rbox("pintura", Vector3(0.1, 0.08, 0.24), Vector3(-0.19, 0.43, -0.03), white, 0.018)
	for s: float in [-1.0, 1.0]:
		k.knurl("metal", 0.034, 0.024, Vector3(-0.19 + s * 0.045, 0.14, -0.12), Vector3(s, 0, 0), grey, 26)
		k.knurl("metal", 0.018, 0.016, Vector3(-0.19 + s * 0.069, 0.14, -0.12), Vector3(s, 0, 0), STEEL, 18)
	# Oculares y cámara.
	for s: float in [-1.0, 1.0]:
		k.turn("metal", [[0.017, 0.0], [0.017, 0.07], [0.023, 0.075], [0.023, 0.1], [0.018, 0.105]], Vector3(-0.19 + s * 0.03, 0.445, 0.05), Vector3(0, 0.6, 0.8), grey, 22)
		k.turn("vidrio", [[0.018, 0.103], [0.0, 0.107]], Vector3(-0.19 + s * 0.03, 0.445, 0.05), Vector3(0, 0.6, 0.8), Color(0.2, 0.3, 0.45), 22)
	k.turn("metal", [[0.03, 0.0], [0.03, 0.05], [0.038, 0.055], [0.038, 0.11], [0.032, 0.115], [0.0, 0.115]], Vector3(-0.19, 0.468, -0.06), Vector3.UP, grey, 28)
	k.turn("luz", [[0.0385, 0.08], [0.0385, 0.086]], Vector3(-0.19, 0.468, -0.06), Vector3.UP, Color(0.3, 0.75, 1.0), 28)
	# Revólver con tres objetivos.
	k.turn("metal", [[0.0, 0.0], [0.045, 0.004], [0.045, 0.02], [0.03, 0.03]], Vector3(-0.19, 0.365, 0.03), Vector3.UP, STEEL, 28)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2.0
		var dir := Vector3(cos(a) * 0.25, -1.0, sin(a) * 0.25).normalized()
		k.turn("metal", [[0.017, 0.0], [0.017, 0.055], [0.01, 0.075], [0.0, 0.075]], Vector3(-0.19 + cos(a) * 0.024, 0.37, 0.03 + sin(a) * 0.024), dir, STEEL, 20)
		k.turn("metal", [[0.0175, 0.02], [0.0175, 0.028]], Vector3(-0.19 + cos(a) * 0.024, 0.37, 0.03 + sin(a) * 0.024), dir, [Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.1), Color(0.2, 0.5, 0.9)][i], 20)
	# Platina con el movimiento.
	k.rbox("metal", Vector3(0.24, 0.018, 0.2), Vector3(-0.19, 0.2, 0.04), grey, 0.004)
	k.rbox("metal", Vector3(0.05, 0.13, 0.04), Vector3(-0.19, 0.13, -0.07), grey, 0.004)
	var m := Vector3(-0.19, 0.209, 0.05)
	k.turn("metal", [[0.075, 0.0], [0.075, 0.012], [0.07, 0.015], [0.0, 0.015]], m, Vector3.UP, Color(0.82, 0.8, 0.76), 40)
	_gear(k, 0.03, m + Vector3(-0.032, 0.015, 0.018), BRASS, 30)
	_gear(k, 0.021, m + Vector3(0.022, 0.015, 0.034), Color(0.86, 0.6, 0.42), 24)
	_gear(k, 0.025, m + Vector3(0.036, 0.015, -0.014), BRASS, 26)
	# Monitor con el calibre y la curva.
	k.rbox("pintura", Vector3(0.17, 0.014, 0.13), Vector3(0.22, 0.007, 0), white, 0.004)
	k.rbox("pintura", Vector3(0.04, 0.16, 0.025), Vector3(0.22, 0.08, -0.03), white, 0.006)
	k.xf = _at(Vector3(0.22, 0.265, 0.0), Vector3(-6, -8, 0))
	k.rbox("liso", Vector3(0.41, 0.27, 0.03), Vector3.ZERO, DARK, 0.008)
	k.box("luz", Vector3(0.38, 0.24, 0.002), Vector3(0, 0, 0.0155), Color(0.04, 0.08, 0.15))
	k.turn("luz", [[0.076, 0.0], [0.072, 0.0]], Vector3(-0.09, 0.0, 0.018), Vector3.BACK, Color(0.3, 0.75, 1.0), 40)
	for g in [[-0.115, 0.02, 0.034, 28], [-0.062, 0.026, 0.022, 20], [-0.08, -0.034, 0.028, 24]]:
		k.turn("luz", [[g[2], 0.0], [g[2] * 0.75, 0.0]], Vector3(g[0], g[1], 0.018), Vector3.BACK, Color(0.95, 0.75, 0.35), 30)
		for i in int(g[3]):
			var a: float = TAU * i / g[3]
			k.box("luz", Vector3(0.003, 0.005, 0.001), Vector3(g[0] + sin(a) * g[2], g[1] + cos(a) * g[2], 0.0185), Color(0.95, 0.75, 0.35), Vector3(0, 0, -a))
	for i in 24:
		var h := 0.012 + 0.05 * absf(sin(i * 1.7) * cos(i * 0.6))
		k.box("luz", Vector3(0.004, h, 0.001), Vector3(0.02 + 0.0065 * i, -0.095 + h / 2.0, 0.018), Color(0.3, 0.9, 0.65))
	_text(root, k.xf, "CALIBRE", Vector3(0.095, 0.085, 0.018), 0.032, Color(0.7, 0.85, 1.0), "tecnica")
	_text(root, k.xf, "ORIGINAL", Vector3(0.095, 0.035, 0.018), 0.036, Color(0.35, 1.0, 0.6), "tecnica")
	_text(root, k.xf, "99,8 %", Vector3(0.095, -0.005, 0.018), 0.032, Color.WHITE, "tecnica")


## Cartel de acera de dos hojas, megáfono y folletos.
static func _ads(k: ShapeKit, root: Node3D) -> void:
	var wood := Color(0.78, 0.55, 0.36)
	for s: float in [1.0, -1.0]:
		k.xf = Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3.ZERO) * _at(Vector3(0, 0, 0.15), Vector3(-11, 0, 0))
		for x: float in [-1.0, 1.0]:
			k.rbox("madera", Vector3(0.045, 0.9, 0.03), Vector3(x * 0.26, 0.45, 0), wood, 0.005)
		for y in [0.13, 0.875]:
			k.rbox("madera", Vector3(0.48, 0.05, 0.028), Vector3(0, y, 0), wood, 0.005)
		k.rbox("liso", Vector3(0.48, 0.7, 0.012), Vector3(0, 0.505, 0), Color(0.09, 0.15, 0.3), 0.002)
		k.box("luz", Vector3(0.43, 0.006, 0.001), Vector3(0, 0.75, 0.0068), BRASS)
		k.box("luz", Vector3(0.43, 0.006, 0.001), Vector3(0, 0.3, 0.0068), BRASS)
		_text(root, k.xf, GameState.store_name.to_upper(), Vector3(0, 0.8, 0.008), minf(0.085, 0.62 / GameState.store_name.length()), Color.WHITE, "clasica")
		_watch(k, 0.078, _at(Vector3(0, 0.525, 0.012)), Color(0.93, 0.9, 0.82) if s > 0 else Color(0.5, 0.12, 0.16), Color(0.7, 0.6, 0.55))
		_text(root, k.xf, "RELOJES", Vector3(0, 0.255, 0.008), 0.075, BRASS.lightened(0.25), "clasica")
		_text(root, k.xf, "¡a la vuelta!", Vector3(0, 0.195, 0.008), 0.045, Color.WHITE, "elegante", false)
	k.xf = Transform3D.IDENTITY
	k.turn("metal", [[0.012, -0.29], [0.012, 0.29]], Vector3(0, 0.89, 0), Vector3.RIGHT, STEEL, 12)
	# Megáfono.
	k.xf = _at(Vector3(0.4, 0.14, 0.2), Vector3(-12, 35, 0))
	k.turn("pintura", [[0.03, -0.12], [0.034, -0.04], [0.05, 0.05], [0.12, 0.17], [0.125, 0.175], [0.116, 0.172], [0.045, 0.05], [0.0, 0.04]], Vector3.ZERO, Vector3.BACK, Color(0.9, 0.9, 0.9), 36)
	k.turn("pintura", [[0.123, 0.158], [0.13, 0.168], [0.13, 0.18], [0.12, 0.18]], Vector3.ZERO, Vector3.BACK, Color(0.85, 0.18, 0.14), 36)
	k.turn("pintura", [[0.0, -0.155], [0.036, -0.152], [0.036, -0.09]], Vector3.ZERO, Vector3.BACK, Color(0.85, 0.18, 0.14), 28)
	k.rbox("goma", Vector3(0.026, 0.1, 0.034), Vector3(0, -0.075, -0.06), DARK, 0.006, Vector3(0.2, 0, 0))
	k.xf = Transform3D.IDENTITY
	# Folletos.
	for i in 6:
		k.xf = _at(Vector3(-0.42, 0.004 + 0.006 * i, 0.22), Vector3(0, 12 + 7 * sin(i * 2.1), 0))
		k.rbox("liso", Vector3(0.15, 0.005, 0.21), Vector3.ZERO, [PAPER, Color(0.95, 0.8, 0.35)][i % 2], 0.001)
	k.box("liso", Vector3(0.12, 0.001, 0.05), Vector3(0, 0.003, -0.06), Color(0.09, 0.15, 0.3))
	_text(root, k.xf * _at(Vector3(0, 0.0045, 0.02), Vector3(-90, 0, 0)), "-20 %", Vector3.ZERO, 0.05, Color(0.8, 0.15, 0.12), "fuerte")


## Cajas del mayorista y el contrato firmado.
static func _wholesale(k: ShapeKit, root: Node3D) -> void:
	var kraft := Color(0.72, 0.53, 0.35)
	for b in [[Vector3(0.44, 0.27, 0.34), Vector3(-0.14, 0.135, -0.08), 4.0], [Vector3(0.36, 0.22, 0.3), Vector3(-0.17, 0.38, -0.09), -9.0]]:
		var s: Vector3 = b[0]
		k.xf = _at(b[1], Vector3(0, b[2], 0))
		k.rbox("liso", s, Vector3.ZERO, kraft, 0.004)
		k.box("liso", Vector3(0.05, 0.001, s.z * 1.002), Vector3(0, s.y / 2.0, 0), Color(0.86, 0.72, 0.5))
		for z: float in [-1.0, 1.0]:
			k.box("liso", Vector3(0.05, 0.07, 0.001), Vector3(0, s.y / 2.0 - 0.035, z * s.z / 2.0), Color(0.86, 0.72, 0.5))
		k.rbox("liso", Vector3(0.13, 0.08, 0.002), Vector3(-s.x * 0.27, -s.y * 0.14, s.z / 2.0 + 0.001), PAPER, 0.0005)
		for i in 14:
			k.box("liso", Vector3(0.002 + 0.003 * float(i % 3 == 0), 0.035, 0.001), Vector3(-s.x * 0.27 - 0.05 + 0.0077 * i, -s.y * 0.14 - 0.012, s.z / 2.0 + 0.003), INK)
		_text(root, k.xf, "RELOJES", Vector3(-s.x * 0.27, -s.y * 0.14 + 0.024, s.z / 2.0 + 0.003), 0.024, INK, "tecnica")
	# Carpeta con el contrato, apoyada en las cajas.
	k.xf = _at(Vector3(0.24, 0.225, 0.13), Vector3(-17, -8, 0))
	k.rbox("madera", Vector3(0.32, 0.45, 0.012), Vector3.ZERO, Color(0.5, 0.3, 0.18), 0.004)
	k.rbox("liso", Vector3(0.28, 0.39, 0.003), Vector3(0, -0.01, 0.008), Color(0.98, 0.97, 0.93), 0.001)
	k.rbox("metal", Vector3(0.12, 0.035, 0.02), Vector3(0, 0.2, 0.014), STEEL, 0.004)
	k.turn("metal", [[0.022, -0.004], [0.022, 0.004], [0.012, 0.004], [0.012, -0.004]], Vector3(0, 0.226, 0.01), Vector3.BACK, STEEL, 20)
	_text(root, k.xf, "CONTRATO", Vector3(0, 0.145, 0.0105), 0.045, INK, "clasica")
	for i in 6:
		k.box("liso", Vector3(0.22 if i % 3 < 2 else 0.14, 0.004, 0.001), Vector3(0.0 if i % 3 < 2 else -0.04, 0.1 - 0.016 * i, 0.01), Color(0.62, 0.62, 0.65))
	_text(root, k.xf, "-10 %", Vector3(0, -0.035, 0.0105), 0.075, Color(0.1, 0.5, 0.25), "fuerte")
	k.box("liso", Vector3(0.12, 0.002, 0.001), Vector3(-0.055, -0.155, 0.01), INK)
	_text(root, k.xf, GameState.store_name.left(12), Vector3(-0.055, -0.135, 0.0105), 0.04, Color(0.12, 0.2, 0.6), "elegante", false)
	k.turn("pintura", [[0.034, 0.0], [0.034, 0.004], [0.026, 0.007], [0.0, 0.006]], Vector3(0.085, -0.14, 0.009), Vector3.BACK, Color(0.7, 0.1, 0.12), 14)
	# Pluma.
	k.xf = _at(Vector3(0.05, 0.012, 0.32), Vector3(0, 22, 0))
	k.turn("pintura", [[0.0, -0.1], [0.01, -0.095], [0.012, 0.0], [0.011, 0.06]], Vector3.ZERO, Vector3.RIGHT, Color(0.08, 0.1, 0.22), 16)
	k.turn("metal", [[0.0122, -0.01], [0.0122, 0.0]], Vector3.ZERO, Vector3.RIGHT, BRASS, 16)
	k.turn("metal", [[0.011, 0.06], [0.008, 0.068], [0.0, 0.1]], Vector3.ZERO, Vector3.RIGHT, BRASS, 16)


## Diploma enmarcado en su atril, con sello y cinta, y el título enrollado delante.
static func _school(k: ShapeKit, root: Node3D) -> void:
	var walnut := Color(0.42, 0.22, 0.13)
	k.xf = _at(Vector3(0, 0.29, 0.0), Vector3(-12, 0, 0))
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.7, 0.05, 0.035), Vector3(0, s * 0.235, 0), walnut, 0.01)
		k.rbox("madera", Vector3(0.05, 0.42, 0.035), Vector3(s * 0.325, 0, 0), walnut, 0.01)
		k.box("metal", Vector3(0.6, 0.007, 0.01), Vector3(0, s * 0.207, 0.012), BRASS)
		k.box("metal", Vector3(0.007, 0.42, 0.01), Vector3(s * 0.297, 0, 0.012), BRASS)
	k.box("liso", Vector3(0.61, 0.43, 0.01), Vector3(0, 0, -0.004), PAPER)
	k.box("liso", Vector3(0.61, 0.43, 0.006), Vector3(0, 0, -0.014), Color(0.35, 0.25, 0.18))
	for s: float in [-1.0, 1.0]:
		k.box("liso", Vector3(0.55, 0.003, 0.001), Vector3(0, s * 0.18, 0.0015), BRASS.darkened(0.25))
		k.box("liso", Vector3(0.003, 0.36, 0.001), Vector3(s * 0.275, 0, 0.0015), BRASS.darkened(0.25))
	_text(root, k.xf, "DIPLOMA", Vector3(0, 0.125, 0.003), 0.085, INK, "clasica")
	_text(root, k.xf, "Maestro relojero", Vector3(0, 0.045, 0.003), 0.058, Color(0.5, 0.12, 0.16), "elegante", false)
	_text(root, k.xf, "otorgado a " + GameState.store_name, Vector3(0, -0.015, 0.003), 0.031, INK, "elegante", false)
	for x in [-0.17, 0.02]:
		k.box("liso", Vector3(0.14, 0.002, 0.001), Vector3(x, -0.12, 0.002), INK)
	_text(root, k.xf, "R. Volante", Vector3(-0.17, -0.1, 0.003), 0.034, Color(0.12, 0.2, 0.6), "elegante", false)
	_text(root, k.xf, "A. Áncora", Vector3(0.02, -0.1, 0.003), 0.034, Color(0.12, 0.2, 0.6), "elegante", false)
	# Sello dorado con cintas.
	for s: float in [-1.0, 1.0]:
		k.box("liso", Vector3(0.024, 0.085, 0.002), Vector3(0.19 + s * 0.014, -0.13, 0.003), Color(0.62, 0.1, 0.14), Vector3(0, 0, s * 0.22))
	k.knurl("metal", 0.042, 0.008, Vector3(0.19, -0.085, 0.003), Vector3.BACK, BRASS, 28)
	k.turn("metal", [[0.03, 0.008], [0.03, 0.011], [0.026, 0.011], [0.026, 0.009], [0.0, 0.009]], Vector3(0.19, -0.085, 0.003), Vector3.BACK, BRASS.lightened(0.15), 28)
	k.xf = Transform3D.IDENTITY
	# Atril.
	k.rbox("madera", Vector3(0.6, 0.03, 0.1), Vector3(0, 0.02, 0.06), walnut.darkened(0.2), 0.006)
	k.rbox("madera", Vector3(0.6, 0.03, 0.015), Vector3(0, 0.042, 0.105), walnut.darkened(0.2), 0.004)
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.03, 0.03, 0.32), Vector3(s * 0.2, 0.018, -0.08), walnut.darkened(0.2), 0.006)
		k.rbox("madera", Vector3(0.025, 0.36, 0.02), Vector3(s * 0.2, 0.17, -0.15), walnut.darkened(0.2), 0.005, Vector3(0.3, 0, 0))
	# Título enrollado con su cinta.
	k.xf = _at(Vector3(-0.08, 0.034, 0.24), Vector3(0, 10, 0))
	k.turn("liso", [[0.0, -0.16], [0.012, -0.16], [0.012, -0.165], [0.032, -0.165], [0.032, 0.165], [0.012, 0.165], [0.012, 0.16], [0.0, 0.16]], Vector3.ZERO, Vector3.RIGHT, PAPER, 28)
	k.turn("pintura", [[0.034, -0.014], [0.034, 0.014]], Vector3.ZERO, Vector3.RIGHT, Color(0.62, 0.1, 0.14), 28)
	for s: float in [-1.0, 1.0]:
		k.rod("pintura", [Vector3(0, 0.034, 0), Vector3(s * 0.02, 0.055, 0.008), Vector3(s * 0.042, 0.048, 0.012), Vector3(s * 0.03, 0.036, 0.012), Vector3(0, 0.034, 0.002)], 0.005, Color(0.62, 0.1, 0.14), 6)

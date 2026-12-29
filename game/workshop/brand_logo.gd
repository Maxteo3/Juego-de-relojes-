class_name BrandLogo
extends RefCounted
## Emblema de cada marca, como contornos planos: el mismo dibujo va aplicado en la esfera, en la
## corona, grabado en el fondo y en el rotor, y en la web y las cajas de la marca.
## Unidades: caben en un círculo de radio 1; x a la derecha, y hacia abajo.

static var _cache := {}


## Contornos del emblema (la clave es la familia: "vantor" para "vantor_sport").
static func shapes(family: String) -> Array:
	if not _cache.has(family):
		_cache[family] = _make(family)
	return _cache[family]


static func of(id: String) -> Array:
	return shapes(id.get_slice("_", 0))


static func scaled(family: String, r: float, at := Vector2.ZERO) -> Array:
	return shapes(family).map(func(p: PackedVector2Array) -> PackedVector2Array:
		return Transform2D(0.0, Vector2.ONE * r, 0.0, at) * p)


static func _make(f: String) -> Array:
	match f:
		"cal_auto", "cal_manual":  # calibres sin marca: una rueda dentada
			return _around(10, _p([-0.13, -0.74, -0.09, -1.0, 0.09, -1.0, 0.13, -0.74])) + [_arc(Vector2.ZERO, 0.78, 0.52, 0, 180), _arc(Vector2.ZERO, 0.78, 0.52, 180, 360), _ngon(20, 0.24)]
		"diver":  # tridente
			return [_p([-0.1, -1, 0.1, -1, 0.1, 1, -0.1, 1]), _arc(Vector2(0, -0.35), 0.72, 0.54, 0, 180),
				_p([-0.72, -0.35, -0.72, -0.85, -0.54, -0.6, -0.54, -0.35]), _p([0.54, -0.35, 0.54, -0.6, 0.72, -0.85, 0.72, -0.35])]
		"dress":  # V dentro de un rombo
			return [_p([0, -1, 0.75, 0, 0.6, 0, 0, -0.8]), _p([0, -1, 0, -0.8, -0.6, 0, -0.75, 0]),
				_p([-0.5, -0.15, -0.26, -0.15, 0, 0.55, 0.26, -0.15, 0.5, -0.15, 0, 0.95])]
		"field":  # hélice
			return _around(3, _p([-0.1, -0.2, -0.2, -0.7, 0.0, -1.0, 0.2, -0.75, 0.1, -0.2])) + [_ngon(12, 0.17)]
		"tibrel":  # un uno en un disco
			return _ring(Vector2.ZERO, 1.0, 0.8) + [_p([-0.32, -0.32, 0.05, -0.62, 0.24, -0.62, 0.24, 0.62, -0.02, 0.62, -0.02, -0.26, -0.2, -0.12])]
		"juncal":  # tres cañas
			return [-0.42, 0.0, 0.42].map(func(x: float) -> PackedVector2Array: return Transform2D(x * 0.5, Vector2(x, 0.95)) * _leaf(0.0, 1.9 - absf(x) * 0.8, 0.13))
		"florvena":  # tulipán
			return [_p([-0.62, -0.75, -0.3, -0.35, 0.0, -0.95, 0.3, -0.35, 0.62, -0.75, 0.55, 0.0, 0.0, 0.32, -0.55, 0.0]), _p([-0.06, 0.38, 0.06, 0.38, 0.06, 1.0, -0.06, 1.0]), _p([0.1, 0.8, 0.55, 0.35, 0.42, 0.75])]
		"cuprano":  # ancla
			return [_p([-0.09, -0.5, 0.09, -0.5, 0.09, 0.8, -0.09, 0.8]), _p([-0.5, -0.36, 0.5, -0.36, 0.5, -0.18, -0.5, -0.18]), _arc(Vector2(0, 0.1), 0.86, 0.66, 20, 160)] + _ring(Vector2(0, -0.74), 0.26, 0.13)
		"argentel":  # luna y hoja
			return [_arc(Vector2.ZERO, 1.0, 0.8, 40, 320), _leaf(-0.62, 0.62, 0.2)]
		"krevast":  # cristal de hielo
			return _around(6, _p([-0.07, -0.16, -0.07, -1.0, 0.07, -1.0, 0.07, -0.16])) + _around(6, _p([-0.07, -0.55, -0.32, -0.86, -0.2, -0.9, 0.0, -0.66, 0.2, -0.9, 0.32, -0.86, 0.07, -0.55]))
		"volcaris":  # volcán
			return [_p([-1.0, 0.85, -0.34, -0.2, -0.12, -0.02, 0.1, -0.2, 0.3, -0.05, 0.36, -0.2, 1.0, 0.85]), _p([-0.16, -0.35, -0.24, -0.72, 0.0, -1.0, 0.02, -0.66, 0.2, -0.8, 0.14, -0.35])]
		"numantis":  # arco de piedra
			return [_arc(Vector2(0, -0.05), 0.95, 0.62, 180, 360), _p([-0.95, -0.02, -0.62, -0.02, -0.62, 0.9, -0.95, 0.9]), _p([0.62, -0.02, 0.95, -0.02, 0.95, 0.9, 0.62, 0.9]), _p([-0.12, -0.45, 0.12, -0.45, 0.06, 0.4, -0.06, 0.4])]
		"regalune":  # corona sobre una luna
			return [_p([-0.8, -0.05, -0.95, -0.85, -0.42, -0.45, 0.0, -1.0, 0.42, -0.45, 0.95, -0.85, 0.8, -0.05]), _arc(Vector2(0, -0.1), 1.0, 0.8, 35, 145)]
		"thaloren":  # espiral de caracola
			var shell := PackedVector2Array()
			for i in 49:
				shell.append(Vector2.from_angle(TAU * 1.5 * i / 48.0) * lerpf(0.12, 1.0, i / 48.0))
			for i in 49:
				shell.append(Vector2.from_angle(TAU * 1.5 * (48 - i) / 48.0) * lerpf(0.0, 0.74, (48 - i) / 48.0))
			return [shell]
		"draquelion":  # ojo de dragón
			return [_arc(Vector2(0, 0.55), 1.15, 0.95, 205, 335), _arc(Vector2(0, -0.55), 1.15, 0.95, 25, 155), _leaf(-0.44, 0.44, 0.15)]
		"fenixor":  # ave en llamas
			return [_p([0.0, -1.0, 0.14, -0.4, 0.95, -0.75, 0.6, 0.05, 0.2, 0.25, 0.32, 0.9, 0.0, 0.55, -0.32, 0.9, -0.2, 0.25, -0.6, 0.05, -0.95, -0.75, -0.14, -0.4])]
		"meteoryx":  # bólido con su estela
			return [_ngon(10, 0.36, 0.0, Vector2(-0.45, 0.45)), _p([-0.1, 0.35, 0.95, -0.95, -0.35, 0.1]), _p([0.02, 0.62, 0.9, -0.2, 0.0, 0.42]), _p([-0.62, -0.02, 0.2, -0.9, -0.42, -0.0])]
		"iridelle":  # gota facetada
			return [_p([0, -1, 0.0, -0.1, -0.62, 0.15]), _p([0.06, -0.95, 0.66, 0.15, 0.06, -0.1]), _p([-0.6, 0.24, -0.04, 0.0, -0.04, 0.95]), _p([0.04, 0.0, 0.6, 0.24, 0.04, 0.95])]
		"umbrakar":  # el sol tapado
			return [_ngon(32, 0.56)] + _around(8, _p([-0.12, -0.68, 0.0, -1.0, 0.12, -0.68]))
		"aeternyx":  # infinito
			return _ring(Vector2(-0.48, 0), 0.52, 0.3) + _ring(Vector2(0.48, 0), 0.52, 0.3)
		"kronel":  # K de bloques
			return [_p([-0.7, -0.85, -0.3, -0.85, -0.3, 0.85, -0.7, 0.85]), _p([-0.18, -0.08, 0.4, -0.85, 0.85, -0.85, 0.2, -0.02]),
				_p([-0.18, 0.08, 0.2, 0.02, 0.85, 0.85, 0.4, 0.85])]
		"vantor":  # tres galones
			return [0.0, 0.45, 0.9].map(func(d: float) -> PackedVector2Array:
				var w := 1.0 - d * 0.55
				return _p([-w, -0.8 + d, -w + 0.3, -0.8 + d, 0, -0.35 + d, w - 0.3, -0.8 + d, w, -0.8 + d, 0, 0.05 + d]))
		"lumea":  # flor de seis pétalos
			return _around(6, _leaf(0.22, 1.0, 0.24)) + [_ngon(16, 0.15)]
		"atria":  # A de cabina
			return [_p([-0.95, 0.85, -0.1, -0.95, 0.1, -0.95, 0.1, -0.5, -0.5, 0.85]), _p([0.22, -0.7, 0.95, 0.85, 0.5, 0.85, 0.22, 0.2]),
				_p([-0.2, 0.55, 0.22, 0.55, 0.34, 0.85, -0.33, 0.85])]
		"solenne":  # sol
			return _around(12, _p([-0.09, -0.5, 0, -1.0, 0.09, -0.5])) + [_ngon(28, 0.4)]
		"brisal":  # tres olas
			return [-0.55, 0.0, 0.55].map(func(y: float) -> PackedVector2Array: return _wave(y, 0.9 if y == 0.0 else 0.7, 0.13))
		"corvane":  # alas
			return [_p([-0.1, -0.1, -1.0, -0.55, -0.85, -0.2, -0.1, 0.12]), _p([0.1, -0.1, 0.1, 0.12, 0.85, -0.2, 1.0, -0.55]),
				_p([-0.1, 0.2, -0.75, -0.08, -0.6, 0.2, -0.1, 0.42]), _p([0.1, 0.2, 0.1, 0.42, 0.6, 0.2, 0.75, -0.08]), _ngon(3, 0.34, PI, Vector2(0, 0.62))]
		"ondara":  # gota sobre una ola
			var drop := PackedVector2Array([Vector2(0, -1.0)])
			for i in 17:
				drop.append(Vector2(0, -0.05) + Vector2.from_angle(deg_to_rad(-30.0 + 240.0 * i / 16.0)) * 0.46)
			return [drop, _wave(0.72, 0.9, 0.12)]
		"haldric":  # escudo partido
			return [_p([-0.08, -0.9, -0.8, -0.65, -0.75, 0.15, -0.08, 0.95]), _p([0.08, -0.9, 0.8, -0.65, 0.78, -0.2, 0.08, -0.2]),
				_p([0.08, -0.04, 0.77, -0.04, 0.7, 0.25, 0.08, 0.95])]
		"astrelle":  # estrella de cuatro puntas y dos pequeñas
			return [_star(4, 1.0, 0.2), _star(4, 0.3, 0.08, Vector2(0.65, -0.65)), _star(4, 0.22, 0.06, Vector2(-0.62, 0.62))]
		"obrion":  # O coronada
			return _ring(Vector2(0, 0.25), 0.7, 0.45) + [_p([-0.5, -0.5, -0.62, -1.0, -0.25, -0.75, 0, -1.0, 0.25, -0.75, 0.62, -1.0, 0.5, -0.5])]
		"mareva":  # brillante tallado
			return [_p([-0.95, -0.35, -0.5, -0.8, -0.2, -0.35]), _p([-0.42, -0.8, 0.42, -0.8, 0.0, -0.42]), _p([0.5, -0.8, 0.95, -0.35, 0.2, -0.35]),
				_p([-0.9, -0.24, -0.22, -0.24, -0.06, 0.8]), _p([-0.12, -0.24, 0.12, -0.24, 0.0, 0.9]), _p([0.22, -0.24, 0.9, -0.24, 0.06, 0.8])]
		"telmaro":  # T y arco de reserva
			return [_p([-0.6, -0.35, 0.6, -0.35, 0.6, -0.08, 0.14, -0.08, 0.14, 0.95, -0.14, 0.95, -0.14, -0.08, -0.6, -0.08]), _arc(Vector2(0, 0.0), 0.98, 0.8, 200, 340)]
		"norvaltis":  # rosa de los vientos
			return _around(4, _p([0, -1.0, 0.2, -0.2, 0, -0.08])) + _around(4, _p([0, -0.62, 0.0, -0.2, -0.14, -0.26]))
		"ilvane":  # luna y estrella
			var moon := PackedVector2Array()
			for i in 25:
				moon.append(Vector2.from_angle(deg_to_rad(55.0 + 250.0 * i / 24.0)) * 0.95)
			for i in 21:
				moon.append(Vector2(0.36, 0) + Vector2.from_angle(deg_to_rad(284.0 - 208.0 * i / 20.0)) * 0.78)
			return [moon, _star(5, 0.36, 0.15, Vector2(0.45, 0.0))]
		"quorvex":  # engranaje abierto
			return _around(6, _arc(Vector2.ZERO, 0.8, 0.5, 246, 294)) + _around(6, _p([-0.14, -0.78, -0.1, -1.0, 0.1, -1.0, 0.14, -0.78])) + [_p([0.1, 0.1, 0.3, 0.0, 0.85, 0.75, 0.65, 0.9])]
		"drakmor":  # tres garras
			return [[-0.55, 0.85], [0.0, 1.0], [0.55, 0.85]].map(func(c: Array) -> PackedVector2Array:
				var x: float = c[0]
				var h: float = c[1]
				return _p([x + 0.3, -h, x + 0.26, -h * 0.2, x - 0.02, h * 0.45, x - 0.38, h, x - 0.2, h * 0.3, x - 0.1, -h * 0.3]))
		"velquist":  # globo con meridianos
			return _ring(Vector2.ZERO, 0.98, 0.82) + [_lens(0.36, 0.07), _lens(-0.36, 0.07), _p([-0.8, -0.06, 0.8, -0.06, 0.8, 0.06, -0.8, 0.06])]
		"sovrane":  # corona de cinco puntas
			return [_p([-0.75, 0.35, -0.95, -0.55, -0.5, -0.1, -0.32, -0.8, 0, -0.15, 0.32, -0.8, 0.5, -0.1, 0.95, -0.55, 0.75, 0.35]),
				_p([-0.75, 0.5, 0.75, 0.5, 0.72, 0.75, -0.72, 0.75]), _ngon(12, 0.12, 0, Vector2(0, -0.6)), _ngon(12, 0.1, 0, Vector2(-0.32, -0.93)), _ngon(12, 0.1, 0, Vector2(0.32, -0.93))]
		"orsavel":  # campana
			var bell := PackedVector2Array([Vector2(-0.8, 0.55)])
			for i in 9:
				var t := i / 8.0
				bell.append(Vector2(-0.52 + 0.02 * t, 0.3).lerp(Vector2(-0.4, -0.55), t))
			for i in 7:
				bell.append(Vector2(0, -0.55) + Vector2.from_angle(PI + PI * i / 6.0) * 0.4)
			for i in 9:
				var t := i / 8.0
				bell.append(Vector2(0.4, -0.55).lerp(Vector2(0.52, 0.3), t))
			bell.append(Vector2(0.8, 0.55))
			return [bell, _ngon(14, 0.17, 0, Vector2(0, 0.78))]
		"nimbo":  # nube con dos gotas
			var cloud := _ngon(24, 0.42, 0, Vector2(-0.48, -0.08))
			for c in [[0.0, -0.4, 0.55], [0.5, -0.1, 0.44]]:
				cloud = Geometry2D.merge_polygons(cloud, _ngon(24, c[2], 0, Vector2(c[0], c[1])))[0]
			cloud = Geometry2D.merge_polygons(cloud, _p([-0.5, -0.1, 0.5, -0.1, 0.5, 0.34, -0.5, 0.34]))[0]
			return [cloud, _p([-0.3, 0.46, -0.1, 0.46, -0.24, 0.94, -0.44, 0.94]), _p([0.24, 0.46, 0.44, 0.46, 0.3, 0.94, 0.1, 0.94])]
		"bauro":  # dos cuadrados cruzados
			return [_p([-0.85, -0.85, 0.3, -0.85, 0.3, -0.15, -0.15, -0.15, -0.15, 0.3, -0.85, 0.3]), _p([0, 0, 0.85, 0, 0.85, 0.85, 0, 0.85])]
		"casteline":  # perla rodeada de doce pétalos
			return _around(12, _ngon(14, 0.2, 0, Vector2(0, -0.78))) + [_ngon(28, 0.42)]
		"perlisse":  # piedra tallada, vista de arriba
			return _around(8, _p([-0.33, -0.94, 0.33, -0.94, 0.19, -0.56, -0.19, -0.56])) + [_ngon(8, 0.48, PI / 8)]
		"malkor":  # martillo de taller
			return [_p([-0.92, -0.42, -0.5, -0.86, 0.72, -0.86, 0.72, -0.22, -0.5, -0.22]), _p([0.8, -0.94, 0.98, -0.94, 0.98, -0.14, 0.8, -0.14]), _p([-0.15, -0.12, 0.17, -0.12, 0.22, 0.98, -0.2, 0.98])]
		"edevane":  # E de tres escalones
			return [_p([-0.8, -0.85, 0.8, -0.85, 0.6, -0.45, -0.8, -0.45]), _p([-0.8, -0.2, 0.5, -0.2, 0.3, 0.2, -0.8, 0.2]), _p([-0.8, 0.45, 0.8, 0.45, 0.6, 0.85, -0.8, 0.85])]
		"grivald":  # velero
			return [_p([-0.08, -1, -0.08, 0.4, -0.8, 0.4]), _p([0.1, -0.7, 0.75, 0.4, 0.1, 0.4]), _p([-0.95, 0.55, 0.95, 0.55, 0.6, 0.95, -0.6, 0.95])]
		"auremont":  # abanico con su clavo
			return [206, 238, 270, 302, 334].map(func(a: int) -> PackedVector2Array: return _arc(Vector2(0, 0.42), 1.04, 0.32, a - 13, a + 13)) + [_ngon(16, 0.2, 0, Vector2(0, 0.5))]
		"zephirel":  # planeta con su anillo, que pasa por delante
			var turn := Transform2D(-0.38, Vector2.ZERO)
			var front := PackedVector2Array()
			for i in 25:
				var a := deg_to_rad(lerpf(-28.0, 208.0, i / 24.0))
				front.append(turn * Vector2(cos(a) * 1.0, sin(a) * 0.36))
			for i in 25:
				var a := deg_to_rad(lerpf(208.0, -28.0, i / 24.0))
				front.append(turn * Vector2(cos(a) * 0.8, sin(a) * 0.2))
			return [front] + Geometry2D.clip_polygons(_ngon(32, 0.56), Geometry2D.offset_polygon(front, 0.08)[0])
		"zarkeron":  # Z partida
			return [_p([-0.8, -0.85, 0.85, -0.85, 0.1, -0.05, -0.4, -0.05, 0.05, -0.5, -0.8, -0.5]), _p([0.8, 0.85, -0.85, 0.85, -0.1, 0.05, 0.4, 0.05, -0.05, 0.5, 0.8, 0.5])]
	return [_p([0, -1, 0.7, 0, 0, 1, -0.7, 0])]


# --- Figuras ---

static func _p(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(Vector2(flat[i], flat[i + 1]))
	return out


static func _ngon(n: int, r: float, rot := 0.0, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(at + Vector2(sin(TAU * i / n + rot), -cos(TAU * i / n + rot)) * r)
	return out


static func _star(n: int, r1: float, r2: float, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n * 2:
		var a := PI * i / n
		out.append(at + Vector2(sin(a), -cos(a)) * (r1 if i % 2 == 0 else r2))
	return out


## Tramo de aro entre dos ángulos (grados; 0 a la derecha, 90 abajo).
static func _arc(at: Vector2, r1: float, r0: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 17:
		out.append(at + Vector2.from_angle(deg_to_rad(lerpf(from, to, i / 16.0))) * r1)
	for i in 17:
		out.append(at + Vector2.from_angle(deg_to_rad(lerpf(to, from, i / 16.0))) * r0)
	return out


static func _ring(at: Vector2, r1: float, r0: float) -> Array:
	return [_arc(at, r1, r0, 0, 180), _arc(at, r1, r0, 180, 360)]


static func _around(n: int, shape: PackedVector2Array) -> Array:
	var out: Array = []
	for i in n:
		out.append(Transform2D(TAU * i / n, Vector2.ZERO) * shape)
	return out


static func _leaf(r0: float, r1: float, w: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s: float in [1.0, -1.0]:
		for i in 8:
			var t := i / 8.0 if s > 0.0 else 1.0 - i / 8.0
			out.append(Vector2(sin(PI * t) * w * s, -lerpf(r0, r1, t)))
	return out


static func _wave(y: float, half: float, th: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s: float in [-1.0, 1.0]:
		for i in 25:
			var x := lerpf(-half, half, (i if s < 0.0 else 24 - i) / 24.0)
			out.append(Vector2(x, y + sin(x / half * TAU) * 0.13 + s * th))
	return out


static func _lens(x: float, th: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s: float in [-1.0, 1.0]:
		for i in 13:
			var t := (i if s < 0.0 else 12 - i) / 12.0
			out.append(Vector2(x * sin(PI * t) + s * th, lerpf(-0.82, 0.82, t)))
	return out

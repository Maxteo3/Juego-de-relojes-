class_name BenchProps
extends RefCounted
## Modelos de la mesa del relojero: tablero con cajones, alfombrillas, bandejas, soporte del
## reloj, lámpara articulada y lo que hay alrededor. Todo en una malla (una pasada por material).

const WOOD := Color(0.60, 0.40, 0.25)
const DARKWOOD := Color(0.38, 0.23, 0.15)
const BRASS := Color(0.80, 0.62, 0.30)
const STEEL := Color(0.74, 0.75, 0.78)
const IRON := Color(0.10, 0.13, 0.14)
const FELT := Color(0.10, 0.27, 0.19)


## `tray` y `strap`: centros de las bandejas; `mat`: alfombrilla de las herramientas; `lamp`:
## dónde está la luz y `aim` hacia dónde apunta.
static func build(tray: Vector3, inner: Vector3, tiny: Vector3, strap: Vector3, tools: Vector3, lamp: Vector3, aim: Vector3) -> MeshInstance3D:
	var k := ShapeKit.new()
	_table(k)
	_surroundings(k)
	_work_mat(k)
	_tray(k, tray)
	_inner_tray(k, inner)
	_tiny_tray(k, tiny)
	_strap_tray(k, strap)
	_tool_mat(k, tools)
	_holder(k)
	_lamp(k, lamp, aim)
	var mi := MeshInstance3D.new()
	mi.name = "Mesa"
	mi.mesh = k.mesh()
	return mi


static func _table(k: ShapeKit) -> void:
	# Tablero de cinco tablones con el canto biselado (superficie en y = 0,77).
	for i in 5:
		k.rbox("madera", Vector3(1.4, 0.034, 0.1385), Vector3(0, 0.753, -0.23 + i * 0.14), WOOD.lightened(0.05 * (i % 2)), 0.0012)
	for x: float in [-0.708, 0.708]:
		k.rbox("madera", Vector3(0.028, 0.040, 0.706), Vector3(x, 0.752, 0.05), DARKWOOD, 0.004)
	k.rbox("madera", Vector3(1.444, 0.040, 0.016), Vector3(0, 0.752, 0.408), DARKWOOD, 0.004)
	# Faldón con tres cajones.
	k.rbox("madera", Vector3(1.32, 0.13, 0.60), Vector3(0, 0.668, 0.05), DARKWOOD, 0.004)
	for i in 3:
		var x := (i - 1) * 0.42
		k.rbox("madera", Vector3(0.39, 0.100, 0.018), Vector3(x, 0.668, 0.356), WOOD, 0.005)
		k.rbox("madera", Vector3(0.33, 0.060, 0.006), Vector3(x, 0.668, 0.366), WOOD.lightened(0.08), 0.0025)
		for s: float in [-1.0, 1.0]:
			k.turn("metal", [[0.007, 0.0], [0.006, 0.002], [0.0032, 0.003], [0.0032, 0.014]], Vector3(x + s * 0.035, 0.668, 0.369), Vector3.BACK, BRASS, 12)
		k.rod("metal", [Vector3(x - 0.042, 0.668, 0.384), Vector3(x - 0.015, 0.664, 0.388), Vector3(x + 0.015, 0.664, 0.388), Vector3(x + 0.042, 0.668, 0.384)], 0.0036, BRASS, 8)
	# Patas torneadas y travesaños.
	for x: float in [-0.64, 0.64]:
		for z: float in [-0.23, 0.33]:
			k.rbox("madera", Vector3(0.062, 0.15, 0.062), Vector3(x, 0.665, z), DARKWOOD, 0.004)
			k.turn("madera", [[0.0, 0.0], [0.017, 0.0], [0.024, 0.02], [0.018, 0.05], [0.020, 0.07], [0.029, 0.36], [0.031, 0.48], [0.022, 0.53], [0.031, 0.555], [0.031, 0.59]],
				Vector3(x, 0, z), Vector3.UP, DARKWOOD, 16)
		k.rbox("madera", Vector3(0.026, 0.036, 0.54), Vector3(x, 0.17, 0.05), DARKWOOD, 0.004)
	k.rbox("madera", Vector3(1.26, 0.036, 0.026), Vector3(0, 0.17, 0.05), DARKWOOD, 0.004)


## Pared, suelo, balda con frascos y archivador de piezas al fondo.
static func _surroundings(k: ShapeKit) -> void:
	k.box("revoque", Vector3(3.0, 2.2, 0.05), Vector3(0, 1.1, -0.35), Color(0.62, 0.58, 0.50))
	k.box("tablas", Vector3(3.0, 0.02, 3.0), Vector3(0, 0, 0.5), Color(0.42, 0.33, 0.27))
	k.rbox("madera", Vector3(3.0, 0.05, 0.024), Vector3(0, 1.02, -0.315), DARKWOOD, 0.006)
	k.box("liso", Vector3(3.0, 1.0, 0.004), Vector3(0, 0.50, -0.324), DARKWOOD.darkened(0.6))
	for i in 20:
		k.rbox("madera", Vector3(0.147, 1.0, 0.016), Vector3(-1.425 + i * 0.15, 0.50, -0.319), WOOD.darkened(0.25), 0.004)
	# Archivador de piezas: 4 x 3 cajoncitos.
	var o := Vector3(-0.53, 0.77, -0.21)
	k.rbox("madera", Vector3(0.27, 0.196, 0.13), o + Vector3(0, 0.098, 0), DARKWOOD, 0.004)
	for c in 4:
		for r in 3:
			var p := o + Vector3(-0.0945 + c * 0.063, 0.038 + r * 0.060, 0.067)
			k.rbox("madera", Vector3(0.058, 0.054, 0.008), p, WOOD.lightened(0.05 * ((c + r) % 2)), 0.002)
			k.rbox("liso", Vector3(0.028, 0.011, 0.002), p + Vector3(0, 0.012, 0.0045), Color(0.90, 0.86, 0.74), 0.0006)
			k.turn("metal", [[0.0022, 0.0], [0.0022, 0.004], [0.0048, 0.007], [0.0040, 0.0105], [0.0, 0.0112]], p + Vector3(0, -0.010, 0.004), Vector3.BACK, BRASS, 12)
	# Balda con frascos y cajitas.
	k.rbox("madera", Vector3(0.72, 0.022, 0.12), Vector3(-0.36, 1.25, -0.262), WOOD, 0.004)
	for x: float in [-0.64, -0.08]:
		k.rod("metal", [Vector3(x, 1.238, -0.215), Vector3(x, 1.19, -0.235), Vector3(x, 1.15, -0.275), Vector3(x, 1.13, -0.322)], 0.005, IRON, 8)
	var tints := [Color(0.75, 0.48, 0.12, 0.75), Color(0.25, 0.50, 0.62, 0.7), Color(0.70, 0.76, 0.72, 0.5), Color(0.45, 0.24, 0.12, 0.8)]
	for i in 4:
		var p := Vector3(-0.62 + i * 0.075, 1.261, -0.262)
		var h := 0.052 + 0.012 * (i % 2)
		k.turn("transparente", [[0.0, 0.0], [0.024, 0.0], [0.026, 0.003], [0.026, h], [0.016, h + 0.012], [0.016, h + 0.018]], p, Vector3.UP, tints[i], 20)
		k.turn("liso", [[0.0262, 0.0], [0.0262, 0.022]], p + Vector3(0, 0.012, 0), Vector3.UP, Color(0.88, 0.83, 0.70), 20)
		k.knurl("pintura", 0.018, 0.013, p + Vector3(0, h + 0.016, 0), Vector3.UP, Color(0.13, 0.12, 0.12), 18)
	for i in 3:
		k.rbox("liso", Vector3(0.11, 0.036, 0.085), Vector3(-0.19 + 0.006 * i, 1.279 + i * 0.037, -0.262), [Color(0.45, 0.14, 0.12), Color(0.16, 0.26, 0.38), Color(0.62, 0.52, 0.34)][i], 0.003, Vector3(0, 0.08 * (i - 1), 0))


## Alfombrilla de corte bajo el reloj: canto redondeado y cuadrícula cada 2 cm.
static func _work_mat(k: ShapeKit) -> void:
	var base := Color(0.17, 0.24, 0.23)
	var line := Color(0.33, 0.43, 0.41)
	var y := 0.7730
	k.slab("goma", ShapeKit.rounded(0.36, 0.26, 0.012, 6), 0.0030, Vector3(0, 0.7700, 0.02), base)
	for i in 17:
		k.quad("goma", _line(Vector3(-0.16 + i * 0.02, y + 0.0002, 0.02), 0.0009 if i % 4 == 0 else 0.0004, 0.236), Vector3.UP, line)
	for i in 12:
		k.quad("goma", _line(Vector3(0, y + 0.0002, -0.09 + i * 0.02), 0.336, 0.0009 if i % 5 == 1 else 0.0004), Vector3.UP, line)


static func _line(c: Vector3, w: float, l: float) -> Array:
	return [c + Vector3(-w / 2, 0, -l / 2), c + Vector3(w / 2, 0, -l / 2), c + Vector3(w / 2, 0, l / 2), c + Vector3(-w / 2, 0, l / 2)]


## Bandeja chica para el interior del movimiento: ocho pocitos (como _tray_pos).
static func _inner_tray(k: ShapeKit, at: Vector3) -> void:
	var c := at + Vector3(0.0675, 0.0, 0.021)
	k.rbox("goma", Vector3(0.182, 0.005, 0.086), c + Vector3(0, -0.0025, 0), Color(0.12, 0.17, 0.3), 0.001)
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.194, 0.010, 0.006), c + Vector3(0, 0.0010, s * 0.0445), DARKWOOD, 0.0015)
		k.rbox("madera", Vector3(0.006, 0.010, 0.095), c + Vector3(s * 0.0940, 0.0010, 0), DARKWOOD, 0.0015)
	for i in 3:
		k.rbox("madera", Vector3(0.0018, 0.0036, 0.084), c + Vector3((i - 1) * 0.045, 0.0017, 0), DARKWOOD, 0.0005)
	k.rbox("madera", Vector3(0.182, 0.0036, 0.0018), c + Vector3(0, 0.0017, 0), DARKWOOD, 0.0005)


## Bandeja de quince casillas para agujas, tornillos y muelles (como _tray_pos).
static func _tiny_tray(k: ShapeKit, at: Vector3) -> void:
	var c := at + Vector3(0.048, 0.0, 0.036)
	k.rbox("goma", Vector3(0.122, 0.005, 0.110), c + Vector3(0, -0.0025, 0), Color(0.88, 0.87, 0.82), 0.001)
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.132, 0.010, 0.005), c + Vector3(0, 0.0010, s * 0.0570), DARKWOOD, 0.0015)
		k.rbox("madera", Vector3(0.005, 0.010, 0.119), c + Vector3(s * 0.0635, 0.0010, 0), DARKWOOD, 0.0015)
		k.rbox("madera", Vector3(0.122, 0.0030, 0.0014), c + Vector3(0, 0.0014, s * 0.0180), DARKWOOD, 0.0004)
	for i in 4:
		k.rbox("madera", Vector3(0.0014, 0.0030, 0.108), c + Vector3((i - 1.5) * 0.024, 0.0014, 0), DARKWOOD, 0.0004)


## Bandeja de piezas: madera con fondo de fieltro y nueve casillas (como _tray_pos).
static func _tray(k: ShapeKit, at: Vector3) -> void:
	var c := at + Vector3(0.055, 0.0, 0.05)
	k.rbox("goma", Vector3(0.186, 0.005, 0.166), c + Vector3(0, -0.0025, 0), FELT, 0.001)
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.198, 0.013, 0.007), c + Vector3(0, 0.0020, s * 0.0815), DARKWOOD, 0.0015)
		k.rbox("madera", Vector3(0.007, 0.013, 0.170), c + Vector3(s * 0.0955, 0.0020, 0), DARKWOOD, 0.0015)
		k.rbox("madera", Vector3(0.0022, 0.0042, 0.156), c + Vector3(s * 0.0275, 0.0020, 0), DARKWOOD, 0.0006)
		k.rbox("madera", Vector3(0.184, 0.0042, 0.0022), c + Vector3(0, 0.0020, s * 0.0250), DARKWOOD, 0.0006)
		for t: float in [-1.0, 1.0]:
			k.rbox("metal", Vector3(0.012, 0.0136, 0.012), c + Vector3(s * 0.0945, 0.0021, t * 0.0805), BRASS, 0.0016)


static func _strap_tray(k: ShapeKit, at: Vector3) -> void:
	k.rbox("goma", Vector3(0.058, 0.004, 0.176), at + Vector3(0, -0.0026, 0), FELT, 0.001)
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.0055, 0.010, 0.186), at + Vector3(s * 0.0305, 0.0005, 0), DARKWOOD, 0.0014)
		k.rbox("madera", Vector3(0.0665, 0.010, 0.0055), at + Vector3(0, 0.0005, s * 0.0905), DARKWOOD, 0.0014)


## Rollo de herramientas de cuero, abierto: costuras, ribete y una presilla por herramienta.
static func _tool_mat(k: ShapeKit, at: Vector3) -> void:
	var skin := Color(0.33, 0.19, 0.11)
	k.slab("liso", ShapeKit.rounded(0.372, 0.142, 0.010, 5), 0.0022, at + Vector3(0, -0.0020, 0), skin.darkened(0.35))
	k.slab("goma", ShapeKit.rounded(0.360, 0.130, 0.007, 5), 0.0006, at + Vector3(0, 0.0002, 0), Color(0.20, 0.22, 0.26))
	for s: float in [-1.0, 1.0]:
		for i in 30:
			k.box("liso", Vector3(0.0062, 0.0005, 0.0010), at + Vector3(-0.174 + i * 0.012, 0.0004, s * 0.0680), Color(0.80, 0.66, 0.42))
	for x: float in [-0.105, -0.035, 0.035, 0.105]:
		k.rbox("liso", Vector3(0.0022, 0.0016, 0.122), at + Vector3(x, 0.0012, 0), skin, 0.0005)


## Cojín giratorio donde se apoya el reloj.
static func _holder(k: ShapeKit) -> void:
	k.turn("metal", [[0.0, 0.0], [0.0345, 0.0], [0.0355, 0.0012], [0.0350, 0.0028], [0.0315, 0.0034]], Vector3(0, 0.7730, 0), Vector3.UP, BRASS.darkened(0.15), 40)
	k.turn("goma", [[0.0312, 0.0], [0.0312, 0.0030], [0.0300, 0.0050], [0.0270, 0.0057], [0.0, 0.0057]], Vector3(0, 0.7763, 0), Vector3.UP, Color(0.13, 0.13, 0.14), 40)


## Lámpara de brazo: base pesada, dos tramos de doble varilla con muelles y pantalla esmaltada.
static func _lamp(k: ShapeKit, light: Vector3, aim: Vector3) -> void:
	var green := Color(0.10, 0.30, 0.25)
	var foot := Vector3(0.40, 0.770, -0.21)
	k.turn("pintura", [[0.0, 0.0], [0.066, 0.0], [0.070, 0.004], [0.068, 0.012], [0.040, 0.022], [0.020, 0.028], [0.016, 0.040], [0.0, 0.040]], foot, Vector3.UP, green, 36)
	k.turn("metal", [[0.011, 0.0], [0.011, 0.030], [0.0, 0.032]], foot + Vector3(0, 0.038, 0), Vector3.UP, STEEL, 18)
	var axis := (light - aim).normalized()  # hacia la espalda de la pantalla
	var head := light + axis * 0.092
	var a := foot + Vector3(0, 0.068, 0)
	var b := Vector3(0.50, 1.10, -0.235)
	var c := head + Vector3(0.016, 0.018, -0.006)
	for seg in [[a, b], [b, c]]:
		var d: Vector3 = (seg[1] - seg[0]).normalized()
		var side := d.cross(Vector3.BACK).normalized() * 0.0085
		for s: float in [-1.0, 1.0]:
			k.tube("metal", seg[0] + side * s, seg[1] + side * s, 0.0036, 0.0036, STEEL, 10)
		k.coil("metal", seg[0].lerp(seg[1], 0.12) + Vector3(0, 0, 0.009), seg[0].lerp(seg[1], 0.42) + Vector3(0, 0, 0.009), 0.0050, 0.0010, 16, STEEL.darkened(0.25), 7)
		k.tube("metal", seg[0].lerp(seg[1], 0.42) + Vector3(0, 0, 0.009), seg[0].lerp(seg[1], 0.62) + Vector3(0, 0, 0.004), 0.0009, 0.0009, STEEL, 6)
	for p: Vector3 in [a, b, c]:
		k.turn("pintura", [[0.0, -0.012], [0.015, -0.012], [0.0165, -0.009], [0.0165, 0.009], [0.015, 0.012], [0.0, 0.012]], p, Vector3.BACK, green, 20)
		k.knurl("metal", 0.0085, 0.009, p + Vector3(0, 0, 0.012), Vector3.BACK, BRASS, 16)
	# Pantalla: campana esmaltada por fuera y blanca por dentro, con la bombilla.
	var out := [[0.0605, 0.0], [0.0605, 0.004], [0.0575, 0.006], [0.054, 0.024], [0.042, 0.046], [0.026, 0.062], [0.020, 0.070], [0.019, 0.096], [0.016, 0.100], [0.0, 0.100]]
	k.turn("pintura", out, light + axis * 0.004, axis, green, 40)
	k.turn("liso", [[0.0, 0.066], [0.024, 0.060], [0.040, 0.044], [0.052, 0.023], [0.0560, 0.004], [0.0605, 0.0]], light + axis * 0.004, axis, Color(0.95, 0.94, 0.90), 40)
	k.turn("luz", [[0.0, 0.016], [0.010, 0.018], [0.016, 0.028], [0.014, 0.042], [0.008, 0.056]], light + axis * 0.004, axis, Color(1.0, 0.95, 0.80), 18)
	k.rod("goma", [foot + Vector3(0.02, 0.010, -0.050), foot + Vector3(0.05, 0.003, -0.080), foot + Vector3(0.14, 0.003, -0.085), foot + Vector3(0.30, 0.003, -0.075)], 0.0028, Color(0.10, 0.10, 0.10), 8)

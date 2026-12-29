extends "res://scripts/world/furniture.gd"
## Puesto de autenticidad: mesa con lupa, balanza y micrófono. Con el kit aparecen la luz negra y el
## registro de números de serie; con el analizador, el microscopio. Las pruebas, en auth_view.gd.

const Sites = preload("res://scripts/core/brand_sites.gd")
const TOP := 0.86
const BRASS := Color(0.86, 0.66, 0.3)
const STEEL := Color(0.75, 0.77, 0.8)
const DARK := Color(0.09, 0.09, 0.11)
## Dónde va el reloj en cada prueba ("" = la alfombrilla), sobre la mesa.
const SPOTS := {
	"": Vector3(0.0, 0.008, 0.17), "lupa": Vector3(-0.42, 0.012, 0.16), "peso": Vector3(-0.53, 0.052, -0.13),
	"sonido": Vector3(-0.19, 0.05, -0.14), "uv": Vector3(0.14, 0.012, -0.13), "calibre": Vector3(0.48, 0.09, -0.09),
	"serie": Vector3(0.27, 0.012, 0.17),
}

var _kit: Node3D
var _scope: Node3D


func _build_visual() -> void:
	var k := ShapeKit.new()
	_desk(k)
	k.xf = Transform3D(Basis.IDENTITY, Vector3(0, TOP, 0))
	_basic(k)
	k.xf = Transform3D.IDENTITY
	k.build(self)
	_text("AUTENTICIDAD", Vector3(0, TOP + 0.31, -size.z / 2.0 + 0.052), 0.085, BRASS.lightened(0.25))
	_kit = _tool_node(_kit_tools)
	_scope = _tool_node(_microscope)
	sync_tools()


func _tool_node(draw: Callable) -> Node3D:
	var n := Node3D.new()
	n.position.y = TOP
	add_child(n)
	var k := ShapeKit.new()
	draw.call(k)
	k.build(n)
	return n


## Enseña solo las herramientas que ya tienes.
func sync_tools() -> void:
	_kit.visible = GameState.has_equipment("auth_kit")
	_scope.visible = GameState.has_equipment("calibre_analyzer")


## Punto de la mesa, en el mundo, donde se apoya el reloj para la prueba `id`.
func spot(id: String) -> Vector3:
	return to_global(SPOTS[id] + Vector3(0, TOP, 0))


func get_prompt(player) -> String:
	if player.held_box:
		return ""
	return "E: Examinar" if player.held_watch else "E: Examinar relojes · M: Mover · B: Guardar"


func _text(text: String, pos: Vector3, h: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Sites.font("clasica", true)
	l.font_size = 64
	l.pixel_size = h / 64.0
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	l.position = pos
	add_child(l)


func _desk(k: ShapeKit) -> void:
	var walnut := Color(0.5, 0.31, 0.2)
	var w := size.x
	var d := size.z
	k.rbox("madera", Vector3(w, 0.045, d), Vector3(0, TOP - 0.0225, 0), walnut, 0.008)
	for s: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.4, TOP - 0.1, d - 0.08), Vector3(s * (w / 2.0 - 0.22), (TOP - 0.1) / 2.0 + 0.055, -0.01), walnut.darkened(0.12), 0.006)
		k.rbox("madera", Vector3(0.42, 0.055, d - 0.06), Vector3(s * (w / 2.0 - 0.22), 0.0275, -0.01), walnut.darkened(0.4), 0.006)
		for i in 3:
			var y := 0.2 + 0.23 * i
			k.rbox("madera", Vector3(0.35, 0.2, 0.02), Vector3(s * (w / 2.0 - 0.22), y, d / 2.0 - 0.045), walnut.lightened(0.04), 0.006)
			k.rod("metal", [Vector3(s * (w / 2.0 - 0.22) - 0.05, y, d / 2.0 - 0.036), Vector3(s * (w / 2.0 - 0.22) - 0.045, y, d / 2.0 - 0.012), Vector3(s * (w / 2.0 - 0.22) + 0.045, y, d / 2.0 - 0.012), Vector3(s * (w / 2.0 - 0.22) + 0.05, y, d / 2.0 - 0.036)], 0.005, BRASS, 8)
	k.rbox("madera", Vector3(w - 0.8, 0.5, 0.02), Vector3(0, 0.55, -d / 2.0 + 0.06), walnut.darkened(0.25), 0.004)
	# Respaldo con el nombre y una regleta de luz.
	k.rbox("madera", Vector3(w, 0.44, 0.04), Vector3(0, TOP + 0.22, -d / 2.0 + 0.025), walnut.darkened(0.1), 0.008)
	k.rbox("liso", Vector3(w - 0.1, 0.15, 0.006), Vector3(0, TOP + 0.31, -d / 2.0 + 0.047), Color(0.1, 0.2, 0.17), 0.002)
	k.rbox("metal", Vector3(w - 0.3, 0.03, 0.07), Vector3(0, TOP + 0.425, -d / 2.0 + 0.07), DARK, 0.006)
	k.box("luz", Vector3(w - 0.34, 0.004, 0.04), Vector3(0, TOP + 0.409, -d / 2.0 + 0.075), Color(1.0, 0.96, 0.86))


## Lo que trae el puesto. `k.xf` ya está a la altura de la mesa.
func _basic(k: ShapeKit) -> void:
	k.rbox("goma", Vector3(0.3, 0.006, 0.22), SPOTS[""] - Vector3(0, 0.005, 0), Color(0.12, 0.3, 0.24), 0.002)
	# Lupa con brazo sobre su base.
	var l: Vector3 = SPOTS["lupa"]
	k.rbox("goma", Vector3(0.16, 0.008, 0.15), Vector3(l.x, 0.004, l.z), DARK, 0.002)
	k.turn("metal", [[0.035, 0.0], [0.035, 0.012], [0.01, 0.018], [0.0, 0.018]], Vector3(l.x - 0.16, 0, l.z - 0.04), Vector3.UP, BRASS, 24)
	k.rod("metal", [Vector3(l.x - 0.16, 0.015, l.z - 0.04), Vector3(l.x - 0.165, 0.09, l.z - 0.04), Vector3(l.x - 0.14, 0.15, l.z - 0.03), Vector3(l.x - 0.075, 0.16, l.z - 0.01)], 0.006, BRASS, 8)
	k.turn("metal", [[0.07, -0.008], [0.078, -0.004], [0.078, 0.006], [0.07, 0.01], [0.066, 0.006], [0.066, -0.004]], Vector3(l.x, 0.16, l.z), Vector3.UP, BRASS, 36)
	k.turn("transparente", [[0.067, 0.0], [0.04, 0.006], [0.0, 0.009]], Vector3(l.x, 0.16, l.z), Vector3.UP, Color(0.7, 0.88, 1.0, 0.18), 32)
	# Balanza.
	var b: Vector3 = SPOTS["peso"]
	k.rbox("pintura", Vector3(0.2, 0.034, 0.22), Vector3(b.x, 0.017, b.z + 0.02), Color(0.88, 0.88, 0.86), 0.006)
	k.turn("metal", [[0.03, 0.034], [0.03, 0.04], [0.078, 0.042], [0.08, 0.05], [0.0, 0.051]], Vector3(b.x, 0, b.z), Vector3.UP, STEEL, 36)
	k.rbox("liso", Vector3(0.1, 0.004, 0.03), Vector3(b.x - 0.02, 0.035, b.z + 0.108), DARK, 0.001)
	k.box("luz", Vector3(0.09, 0.001, 0.022), Vector3(b.x - 0.02, 0.0378, b.z + 0.108), Color(0.55, 0.85, 0.6))
	# Micrófono de contacto y altavoz.
	var m: Vector3 = SPOTS["sonido"]
	k.rbox("metal", Vector3(0.15, 0.03, 0.13), Vector3(m.x, 0.015, m.z), Color(0.3, 0.31, 0.35), 0.006)
	k.rbox("goma", Vector3(0.09, 0.018, 0.11), Vector3(m.x, 0.039, m.z), DARK, 0.004)
	k.rbox("madera", Vector3(0.09, 0.13, 0.08), Vector3(m.x + 0.13, 0.065, m.z - 0.07), Color(0.42, 0.25, 0.16), 0.006)
	k.turn("goma", [[0.034, 0.0], [0.034, 0.004], [0.014, 0.001], [0.0, 0.004]], Vector3(m.x + 0.13, 0.075, m.z - 0.03), Vector3.BACK, Color(0.16, 0.16, 0.18), 24)
	k.rod("goma", [Vector3(m.x + 0.06, 0.02, m.z - 0.05), Vector3(m.x + 0.085, 0.01, m.z - 0.02), Vector3(m.x + 0.12, 0.012, m.z - 0.03)], 0.004, DARK, 6)


## Kit de autenticidad: cabina de luz negra y registro de números de serie.
func _kit_tools(k: ShapeKit) -> void:
	var u: Vector3 = SPOTS["uv"]
	for s: float in [-1.0, 1.0]:
		k.rbox("liso", Vector3(0.012, 0.15, 0.18), Vector3(u.x + s * 0.095, 0.075, u.z), DARK, 0.003)
	k.rbox("liso", Vector3(0.2, 0.15, 0.012), Vector3(u.x, 0.075, u.z - 0.085), DARK, 0.003)
	k.rbox("liso", Vector3(0.2, 0.025, 0.12), Vector3(u.x, 0.158, u.z - 0.03), DARK, 0.005)
	k.box("luz", Vector3(0.15, 0.004, 0.05), Vector3(u.x, 0.144, u.z - 0.03), Color(0.6, 0.35, 1.0))
	k.rbox("liso", Vector3(0.18, 0.006, 0.17), Vector3(u.x, 0.003, u.z), Color(0.2, 0.12, 0.34), 0.002)
	var r := Vector3(0.55, 0.0, 0.2)
	k.rbox("cuero", Vector3(0.3, 0.012, 0.2), r + Vector3(0, 0.006, 0), Color(0.55, 0.5, 0.5), 0.003)
	for s: float in [-1.0, 1.0]:
		k.rbox("liso", Vector3(0.138, 0.016, 0.185), r + Vector3(s * 0.071, 0.018, 0), Color(0.95, 0.92, 0.83), 0.004)
		for i in 9:
			k.box("liso", Vector3(0.1 - 0.02 * float(i % 3), 0.0005, 0.003), r + Vector3(s * 0.071, 0.0263, -0.07 + 0.017 * i), Color(0.3, 0.3, 0.4))


## Microscopio del analizador de calibre.
func _microscope(k: ShapeKit) -> void:
	var c: Vector3 = SPOTS["calibre"]
	var white := Color(0.9, 0.91, 0.93)
	k.rbox("pintura", Vector3(0.2, 0.035, 0.22), Vector3(c.x, 0.0175, c.z), white, 0.01)
	k.rbox("pintura", Vector3(0.06, 0.3, 0.05), Vector3(c.x, 0.17, c.z - 0.1), white, 0.01)
	k.rbox("pintura", Vector3(0.07, 0.055, 0.16), Vector3(c.x, 0.31, c.z - 0.045), white, 0.012)
	k.rbox("metal", Vector3(0.16, 0.012, 0.14), Vector3(c.x, 0.082, c.z), Color(0.27, 0.29, 0.33), 0.003)
	k.rbox("metal", Vector3(0.04, 0.05, 0.03), Vector3(c.x, 0.056, c.z - 0.07), Color(0.27, 0.29, 0.33), 0.003)
	k.turn("metal", [[0.024, 0.0], [0.024, 0.03], [0.014, 0.075], [0.0, 0.075]], Vector3(c.x, 0.285, c.z), Vector3.DOWN, STEEL, 24)
	for s: float in [-1.0, 1.0]:
		k.turn("metal", [[0.012, 0.0], [0.012, 0.05], [0.016, 0.055], [0.016, 0.072], [0.0, 0.072]], Vector3(c.x + s * 0.021, 0.325, c.z + 0.02), Vector3(0, 0.6, 0.8), Color(0.27, 0.29, 0.33), 18)
		k.knurl("metal", 0.022, 0.016, Vector3(c.x + s * 0.03, 0.12, c.z - 0.1), Vector3(s, 0, 0), DARK, 20)

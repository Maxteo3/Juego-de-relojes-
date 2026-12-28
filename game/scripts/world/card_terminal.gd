extends Node3D
## Posnet: pantalla, teclado e impresora de tickets. Tumbado en el plano XZ, con la cara en y = 0,
## y se lee desde +Z mirando a -Z (lo de arriba de la pantalla queda hacia -Z).

const Sites = preload("res://scripts/core/brand_sites.gd")
const Pricing = preload("res://scripts/core/pricing.gd")

const BODY := Color(0.13, 0.14, 0.17)
const KEY_SIZE := Vector3(0.027, 0.006, 0.0135)
const IDLE := Color(0.93, 0.96, 1.0)
const GOOD := Color(0.72, 1.0, 0.78)
const BAD := Color(1.0, 0.76, 0.72)
## Teclas por filas: [lo que devuelve, texto, color, ancho].
const ROWS := [
	[["1", "1"], ["2", "2"], ["3", "3"]],
	[["4", "4"], ["5", "5"], ["6", "6"]],
	[["7", "7"], ["8", "8"], ["9", "9"]],
	[["limpiar", "C"], ["0", "0"], ["00", "00"]],
	[["cancelar", "CANCELAR"], ["borrar", "BORRAR"], ["ok", "OK"]],
]
const COLORS := {"cancelar": Color(0.78, 0.16, 0.14), "borrar": Color(0.92, 0.7, 0.12), "ok": Color(0.13, 0.62, 0.28)}

var keys := {}  ## nombre -> Node3D
var _shop: Label3D  ## nombre de la tienda
var _title: Label3D
var _amount: Label3D
var _line: Label3D
var _glow: StandardMaterial3D
var _led: StandardMaterial3D
var _ticket: Node3D
var _ticket_text: Label3D


func _init() -> void:
	var k := ShapeKit.new()
	k.rbox("liso", Vector3(0.108, 0.034, 0.2), Vector3(0, -0.0175, -0.006), BODY, 0.009)
	k.rbox("liso", Vector3(0.1, 0.03, 0.1), Vector3(0, -0.026, -0.045), BODY.darkened(0.25), 0.008)
	# Joroba de la impresora, con la ranura del papel.
	k.rbox("liso", Vector3(0.1, 0.022, 0.026), Vector3(0, 0.0, -0.09), BODY.lightened(0.05), 0.007)
	k.box("liso", Vector3(0.066, 0.001, 0.004), Vector3(0, 0.0112, -0.09), Color(0.01, 0.01, 0.01))
	# Marco de la pantalla y franja de color a los lados.
	k.rbox("vidrio", Vector3(0.096, 0.003, 0.058), Vector3(0, 0.0, -0.044), Color(0.02, 0.02, 0.03), 0.001)
	for s: float in [-1.0, 1.0]:
		k.rbox("pintura", Vector3(0.003, 0.012, 0.15), Vector3(s * 0.0535, -0.017, 0.0), Color(0.15, 0.45, 0.85), 0.001)
	k.box("liso", Vector3(0.05, 0.004, 0.002), Vector3(0, -0.02, 0.0935), Color(0.01, 0.01, 0.01))  # ranura del chip
	k.build(self)

	_glow = _flat_material(IDLE)
	_plate(Vector3(0.088, 0.0008, 0.05), Vector3(0, 0.0017, -0.044), _glow)
	_plate(Vector3(0.088, 0.0008, 0.0105), Vector3(0, 0.0019, -0.0638), _flat_material(Color(0.1, 0.25, 0.55)))
	_led = _flat_material(Color(0.1, 0.12, 0.1))
	_plate(Vector3(0.006, 0.0008, 0.003), Vector3(0.042, 0.0113, -0.09), _led)
	_shop = _text(self, "", Vector3(0, 0.0026, -0.0638), 0.0075, Color.WHITE)
	_title = _text(self, "", Vector3(0, 0.0026, -0.0535), 0.0075, Color(0.2, 0.24, 0.34))
	_amount = _text(self, "", Vector3(0, 0.0026, -0.0405), 0.0185, Color(0.05, 0.07, 0.14))
	_line = _text(self, "", Vector3(0, 0.0026, -0.0255), 0.0068, Color(0.2, 0.24, 0.34))

	for r in ROWS.size():
		for c in 3:
			_key(ROWS[r][c][0], ROWS[r][c][1], Vector3(-0.0325 + 0.0325 * c, 0.003, 0.0 + 0.0178 * r))

	_ticket = Node3D.new()
	_ticket.position = Vector3(0, 0.011, -0.09)
	_ticket.rotation.x = deg_to_rad(38)
	add_child(_ticket)
	var paper := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.062, 0.0004, 0.085)
	paper.mesh = bm
	paper.position.z = -0.0425
	paper.material_override = _flat_material(Color(0.97, 0.97, 0.95))
	_ticket.add_child(paper)
	_ticket_text = _text(_ticket, "", Vector3(0, 0.0006, -0.0425), 0.0062, Color(0.12, 0.12, 0.15), "tecnica")
	_ticket_text.line_spacing = 4
	reset()


static func _flat_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _plate(size: Vector3, at: Vector3, material: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = at
	m.material_override = material
	add_child(m)


## Texto tumbado sobre la cara. `h`: alto de la línea en metros.
static func _text(parent: Node3D, text: String, at: Vector3, h: float, color: Color, font := "redonda") -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Sites.font(font, true)
	l.font_size = 72
	l.pixel_size = h / 72.0
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	l.rotation.x = -PI / 2
	l.position = at
	parent.add_child(l)
	return l


func _key(id: String, text: String, at: Vector3) -> void:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	var big := COLORS.has(id)
	var color: Color = COLORS.get(id, Color(0.8, 0.82, 0.86))
	var k := ShapeKit.new()
	k.rbox("liso", KEY_SIZE + (Vector3(0.003, 0, 0.0015) if big else Vector3.ZERO), Vector3(0, -KEY_SIZE.y / 2.0, 0), color, 0.002)
	k.build(node)
	_text(node, text, Vector3(0, 0.0005, 0), 0.0058 if big and text.length() > 3 else 0.0105, Color.WHITE if id in ["cancelar", "ok"] else Color(0.06, 0.06, 0.08))
	keys[id] = node


## Hunde una tecla un instante.
func press(id: String) -> void:
	var mesh: Node3D = keys[id].get_child(0)
	var tw := create_tween()
	tw.tween_property(mesh, "position:y", -0.003, 0.04)
	tw.tween_property(mesh, "position:y", 0.0, 0.09)


func show_screen(title: String, amount: String, line: String, back := IDLE) -> void:
	_title.text = title
	_amount.text = amount
	_amount.pixel_size = 0.0185 / 72.0 * minf(1.0, 10.0 / maxf(amount.length(), 1.0))
	_line.text = line
	_glow.albedo_color = back
	_led.albedo_color = Color(0.2, 1.0, 0.35) if back == GOOD else (Color(1.0, 0.2, 0.15) if back == BAD else Color(0.1, 0.12, 0.1))


## Saca el ticket por la ranura.
func print_ticket(item: String, total: int, seconds: float) -> void:
	_ticket_text.text = "%s\n----------------\n%s\n%s\n\nTARJETA\nAPROBADO" % [GameState.store_name.to_upper().left(18), item.left(18), Pricing.format_money(total)]
	_ticket.visible = true
	_ticket.scale = Vector3(1, 1, 0.02)
	create_tween().tween_property(_ticket, "scale", Vector3.ONE, seconds)


func reset() -> void:
	_shop.text = GameState.store_name.to_upper()
	_ticket.visible = false
	show_screen("LISTO", "", "Tarjeta o contacto")

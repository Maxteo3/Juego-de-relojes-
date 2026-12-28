extends RefCounted
## Letrero de la fachada, con el nombre de la tienda. Un estilo por cada entrada "sign" de decor.gd.
## Va sobre el frente del cartel (cara en z = 5.1, entre y = 3.44 y 3.96).

const Sites = preload("res://scripts/core/brand_sites.gd")
const CENTER := Vector3(0, 3.7, 5.1)
const MAX_WIDTH := 5.9
const FONTS := {"clasico": "clasica", "madera": "elegante", "corporeo": "clasica", "luminoso": "redonda", "neon": "redonda", "bombillas": "fuerte"}


static func build(root: Node3D, id: String, color: Color, text: String) -> Node3D:
	var sign_node := Node3D.new()
	sign_node.name = "Letrero"
	sign_node.position = CENTER
	root.add_child(sign_node)
	var k := ShapeKit.new()
	match id:
		"madera":
			var wood := Color(0.62, 0.4, 0.24)
			for i in 3:  # tres tablones con herrajes
				k.rbox("madera", Vector3(6.3, 0.165, 0.05), Vector3(0, -0.17 + 0.17 * i, 0.03), wood.darkened(0.06 * i), 0.012)
			for s: float in [-1.0, 1.0]:
				k.rbox("metal", Vector3(0.09, 0.54, 0.02), Vector3(s * 2.98, 0, 0.062), Color(0.2, 0.2, 0.22), 0.004)
				for y in [-0.17, 0.0, 0.17]:
					k.screw(0.018, Vector3(s * 2.98, y, 0.072), Vector3.BACK, Color(0.6, 0.6, 0.62))
			_flat(sign_node, id, text, 0.36, Color(0.14, 0.07, 0.04), Vector3(0.008, -0.01, 0.058))
			_flat(sign_node, id, text, 0.36, color, Vector3(0, 0, 0.061))
		"corporeo":
			_solid(sign_node, id, text, 0.38, color)
		"luminoso":
			k.rbox("pintura", Vector3(6.4, 0.54, 0.14), Vector3(0, 0, 0.06), Color(0.12, 0.12, 0.14), 0.02)
			k.box("luz", Vector3(6.26, 0.43, 0.01), Vector3(0, 0, 0.13), color.lerp(Color.WHITE, 0.72))
			_flat(sign_node, id, text, 0.34, color.lerp(Color(0.05, 0.05, 0.12), 0.72), Vector3(0, 0, 0.14))
			_glow(sign_node, color.lerp(Color.WHITE, 0.6), 0.6)
		"neon":
			k.rbox("pintura", Vector3(6.4, 0.54, 0.05), Vector3(0, 0, 0.025), Color(0.05, 0.05, 0.07), 0.01)
			var loop := []
			for p in ShapeKit.rounded(6.22, 0.44, 0.12, 6):
				loop.append(Vector3(p.x, p.y, 0.085))
			loop.append(loop[0])
			k.rod("luz", loop, 0.011, color.lerp(Color.WHITE, 0.12), 8)
			for halo in [[60, 0.16], [30, 0.3]]:  # resplandor alrededor de las letras
				var h := _flat(sign_node, id, text, 0.32, Color(color, 0.0), Vector3(0, 0, 0.06 + 0.004 * float(halo[1])))
				h.outline_size = halo[0]
				h.outline_modulate = Color(color, halo[1])
				h.alpha_cut = Label3D.ALPHA_CUT_DISABLED
			_flat(sign_node, id, text, 0.32, color.lerp(Color.WHITE, 0.12), Vector3(0, 0, 0.085))
			_glow(sign_node, color, 0.9)
		"bombillas":
			k.rbox("pintura", Vector3(6.4, 0.54, 0.08), Vector3(0, 0, 0.04), Color(0.5, 0.09, 0.1), 0.02)
			for i in 40:
				for s: float in [-1.0, 1.0]:
					_bulb(k, Vector3(-3.12 + 0.16 * i, s * 0.225, 0.08))
			for s: float in [-1.0, 1.0]:
				for y in [-0.11, 0.0, 0.11]:
					_bulb(k, Vector3(s * 3.12, y, 0.08))
			_flat(sign_node, id, text, 0.27, color, Vector3(0, 0, 0.085))
			_glow(sign_node, Color(1.0, 0.85, 0.6), 0.7)
		_:
			_flat(sign_node, id, text, 0.38, color, Vector3(0, 0, 0.02))
	k.build(sign_node)
	return sign_node


static func _bulb(k: ShapeKit, at: Vector3) -> void:
	k.turn("metal", [[0.03, 0.0], [0.03, 0.012]], at, Vector3.BACK, Color(0.85, 0.66, 0.3), 10)
	k.turn("luz", [[0.024, 0.01], [0.027, 0.028], [0.018, 0.045], [0.0, 0.052]], at, Vector3.BACK, Color(1.0, 0.93, 0.7), 8)


static func _glow(parent: Node3D, color: Color, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.1, 1.5)
	l.light_specular = 0.0
	l.omni_range = 5.0
	l.light_color = color
	l.light_energy = energy
	parent.add_child(l)


## Alto de letra para que el nombre entre en el cartel.
static func _fit(font: Font, text: String, h: float) -> float:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 128).x * h / 128.0
	return h if w <= MAX_WIDTH else h * MAX_WIDTH / w


static func _flat(parent: Node3D, id: String, text: String, h: float, color: Color, at: Vector3) -> Label3D:
	var font := Sites.font(FONTS[id], true)
	var l := Label3D.new()
	l.text = text if id == "madera" else text.to_upper()
	l.font = font
	l.font_size = 128
	l.pixel_size = _fit(font, l.text, h) / 128.0
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	parent.add_child(l)
	return l


## Letras de metal que sobresalen de la pared.
static func _solid(parent: Node3D, id: String, text: String, h: float, color: Color) -> void:
	var font := Sites.font(FONTS[id], true)
	var t := TextMesh.new()
	t.text = text.to_upper()
	t.font = font
	t.font_size = 64
	t.pixel_size = _fit(font, t.text, h) / 64.0
	t.depth = 0.09
	t.curve_step = 1.0
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.55
	m.roughness = 0.35
	t.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.position = Vector3(0, 0, 0.05)
	parent.add_child(mi)

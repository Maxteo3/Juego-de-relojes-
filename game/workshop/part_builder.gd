class_name PartBuilder
extends RefCounted
## Genera el modelo 3D de cada pieza: caja torneada con asas, bisel con escala,
## esfera con índices aplicados y textos, agujas con luminiscente, correa, movimiento...
## Tres estilos según el id de la pieza: buceo ("diver"), vestir ("dress") y aviador ("field").
## Medidas reales en metros (caja de 40 mm). Si PartDef.mesh_scene existe, se usa ese modelo.
## Cada pieza junta su geometría en pocas mallas (una por material) para no cargar la GPU.

const DIRT_COLOR := Color(0.33, 0.26, 0.18)
const STEEL := Color(0.8, 0.81, 0.83)
const DARK_STEEL := Color(0.42, 0.43, 0.45)
const LUME := Color(0.9, 0.93, 0.84)
const GOLD := Color(0.88, 0.7, 0.34)
const PRINT_WHITE := Color(0.93, 0.93, 0.9)
const BRANDS := {"diver": "NAUTEL", "dress": "VELLMONT", "field": "MARLOWE"}


static func style_of(def: PartDef) -> String:
	var s := String(def.id)
	for k in BRANDS:
		if s.begins_with(k):
			return k
	return "diver"


## Material de la pieza. La suciedad oscurece el color y quita brillo; el pulido lo devuelve.
static func material_for(def: PartDef, cond: PartCondition, color_override = null, metallic := -1.0, rough := -1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base: Color = def.proto_color if color_override == null else color_override
	var dirt_k := clampf(cond.dirt / 100.0, 0.0, 1.0) * 0.55
	m.albedo_color = Color(base.lerp(DIRT_COLOR, dirt_k), base.a)
	m.metallic = def.proto_metallic if metallic < 0.0 else metallic
	var r0: float = def.proto_roughness if rough < 0.0 else rough
	m.roughness = clampf(r0 + dirt_k * 0.5 + (100.0 - cond.polish) / 100.0 * 0.25, 0.0, 1.0)
	if base.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Cristal: una sola capa y poco reflejo (tratamiento antirreflejos), para que la esfera se vea negra.
		m.metallic_specular = 0.0
		m.roughness = 0.05 + dirt_k * 0.4
		# El vidrio casi no difunde luz: color oscuro y algo de reflejo nítido. La suciedad lo enturbia.
		m.albedo_color = Color(Color(0.04, 0.05, 0.06).lerp(DIRT_COLOR, dirt_k), base.a + dirt_k * 0.5)
		m.metallic_specular = 0.25
	return m


static func build(part: PartInstance, slot: SlotDef) -> PartNode:
	var n := PartNode.new()
	n.slot = slot.slot
	n.name = "Part_" + String(slot.slot)
	if part.def.mesh_scene:
		n.add_child(part.def.mesh_scene.instantiate())
		return n
	var style := style_of(part.def)
	match part.def.category:
		PartDef.Category.CASE:
			_case(n, part, style)
		PartDef.Category.STRAP:
			_strap(n, part, style)
		PartDef.Category.CASEBACK:
			_caseback(n, part, style)
		PartDef.Category.CROWN:
			_crown(n, part, style)
		PartDef.Category.BEZEL:
			_bezel(n, part, style)
		PartDef.Category.CRYSTAL:
			_crystal(n, part)
		PartDef.Category.HANDS:
			_hands(n, part, style)
		PartDef.Category.DIAL:
			_dial(n, part, style)
		PartDef.Category.MOVEMENT:
			_movement(n, part)
	return n


# --- Piezas -----------------------------------------------------------------

static func _case(n: PartNode, part: PartInstance, style: String) -> void:
	var st := _st()
	# Carrura torneada: flancos algo abombados y chaflanes arriba y abajo.
	_lathe(st, _v2([0.0182, -0.005, 0.0196, -0.0043, 0.0203, -0.0018, 0.0203, 0.0018, 0.0198, 0.0043,
		0.0189, 0.005, 0.0168, 0.005, 0.0168, -0.005, 0.0182, -0.005]), 72)
	# Asas: perfil lateral curvado hacia la muñeca.
	var lug := _v2([-0.0045, 0.0165, -0.0045, 0.0222, -0.0036, 0.0243, -0.0014, 0.0248,
		0.0012, 0.0226, 0.0033, 0.0186, 0.0036, 0.0165])
	var w := 0.0028 if style == "diver" else 0.0022
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x0: float = 0.0101 if sx > 0.0 else -0.0101 - w
			var b := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, sz))
			_extrude(st, lug, w, Transform3D(b, Vector3(x0, 0, 0)))
	# Protectores de corona (solo el de buceo).
	if style == "diver":
		for sz in [-1.0, 1.0]:
			var g := _v2([0.0195, 0.0033 * sz, 0.0222, 0.0035 * sz, 0.0228, 0.0047 * sz,
				0.0216, 0.0069 * sz, 0.0195, 0.0078 * sz])
			_extrude(st, g, 0.0052, _xf(Vector3(0, -0.0026, 0)))
	n.add_mesh(st.commit(), material_for(part.def, part.condition))
	# Barras de las asas (pasadores de la correa), en acero oscuro.
	var bars := _st()
	for sz in [-1.0, 1.0]:
		_cyl(bars, 0.0006, 0.0202, _xf(Vector3(0, -0.0024, 0.0226 * sz), Vector3(0, 0, PI / 2)), 12)
	n.add_mesh(bars.commit(), material_for(part.def, part.condition, DARK_STEEL, 1.0, 0.4))


static func _bezel(n: PartNode, part: PartInstance, style: String) -> void:
	if style != "diver":
		# Bisel liso y pulido.
		var sm := _st()
		_lathe(sm, _v2([0.0170, -0.0012, 0.0209, -0.0012, 0.0211, 0.0002, 0.0203, 0.0013,
			0.0180, 0.0017, 0.0170, 0.0013, 0.0170, -0.0012]), 72)
		n.add_mesh(sm.commit(), material_for(part.def, part.condition))
		n.add_ring_collider(0.0168, 0.0212, 0.0035)
		return
	var steel := material_for(part.def, part.condition, STEEL, 1.0, 0.28)
	var ring := _st()
	_lathe(ring, _v2([0.0170, -0.0012, 0.0211, -0.0012, 0.0213, 0.0, 0.0211, 0.0013, 0.0205, 0.0017,
		0.0201, 0.0017, 0.0201, 0.0010, 0.0170, 0.0010, 0.0170, -0.0012]), 72)
	# Canto moleteado para agarrarlo con los dedos.
	for i in 120:
		var a := TAU * i / 120.0
		_box(ring, Vector3(0.0005, 0.0019, 0.00045), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.0212, 0.0001, sin(a) * 0.0212)))
	n.add_mesh(ring.commit(), steel)
	# Inserto de color con la escala de 60 minutos.
	var ins := _st()
	_lathe(ins, _v2([0.0172, 0.0010, 0.0201, 0.0010, 0.0201, 0.0016, 0.0174, 0.0013, 0.0172, 0.0010]), 72)
	n.add_mesh(ins.commit(), material_for(part.def, part.condition, null, 0.05, 0.22))
	var marks := _st()
	for i in range(1, 60):
		var a := TAU * i / 60.0
		var len := 0.0
		var wid := 0.0
		if i % 10 == 0:
			_label(n, str(i), _polar(0.01875, a, 0.00153), _flat_basis(a), 0.0013, PRINT_WHITE, true)
			continue
		elif i % 5 == 0:
			len = 0.0019
			wid = 0.00055
		elif i < 15:
			len = 0.0010
			wid = 0.00026
		else:
			continue
		_box(marks, Vector3(wid, 0.00008, len), Transform3D(Basis(Vector3.UP, -a), _polar(0.0194 - len / 2.0, a, 0.00153)))
	# Triángulo del cero, con su punto luminiscente.
	_extrude(marks, _v2([-0.0013, -0.0201, 0.0013, -0.0201, 0.0, -0.0178]), 0.00008, _xf(Vector3(0, 0.00148, 0)))
	n.add_mesh(marks.commit(), material_for(part.def, part.condition, PRINT_WHITE, 0.0, 0.45))
	var pip := _st()
	_cyl(pip, 0.0005, 0.0002, _xf(Vector3(0, 0.0016, -0.0194)), 16)
	n.add_mesh(pip.commit(), material_for(part.def, part.condition, LUME, 0.0, 0.55))
	n.add_ring_collider(0.0168, 0.0212, 0.0035)


static func _crystal(n: PartNode, part: PartInstance) -> void:
	var st := _st()
	_lathe(st, _v2([0.0, -0.0008, 0.0172, -0.0008, 0.0172, 0.0006, 0.0161, 0.0014, 0.0125, 0.0022,
		0.0065, 0.0027, 0.0, 0.0028]), 64)
	n.add_mesh(st.commit(), material_for(part.def, part.condition))
	n.add_cylinder_collider(0.0172, 0.003, Vector3(0, 0.0008, 0))


static func _crown(n: PartNode, part: PartInstance, style: String) -> void:
	var k := 0.8 if style == "dress" else 1.0
	var axis := Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3.ZERO)  # eje de la corona = +X
	var st := _st()
	_lathe(st, _v2([0.0, -0.0016, 0.0021 * k, -0.0016, 0.0028 * k, -0.0012, 0.0029 * k, 0.0016,
		0.0025 * k, 0.0025, 0.0, 0.0026]), 40, axis)
	var grooves := 18 if style == "dress" else 26
	for i in grooves:
		var a := TAU * i / grooves
		var r := 0.0029 * k
		_box(st, Vector3(0.0003, 0.0022, 0.0004 * k), axis * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * r, 0.0002, sin(a) * r)))
	_cyl(st, 0.0011, 0.0016, axis * _xf(Vector3(0, -0.0022, 0)), 20)  # tubo
	_cyl(st, 0.0005, 0.004, axis * _xf(Vector3(0, -0.0045, 0)), 12)  # tija
	n.add_mesh(st.commit(), material_for(part.def, part.condition))
	n.add_cylinder_collider(0.0032, 0.005, Vector3(0.0005, 0, 0), Vector3(0, 0, PI / 2))


static func _caseback(n: PartNode, part: PartInstance, style: String) -> void:
	var st := _st()
	_lathe(st, _v2([0.0, -0.0014, 0.0145, -0.0014, 0.0160, -0.0010, 0.0195, -0.0008,
		0.0195, 0.0007, 0.0, 0.0007]), 64)
	# Anillo grabado alrededor del texto.
	_lathe(st, _v2([0.0124, -0.0014, 0.0129, -0.0014, 0.0129, -0.00155, 0.0124, -0.00155, 0.0124, -0.0014]), 64)
	n.add_mesh(st.commit(), material_for(part.def, part.condition))
	if style != "dress":
		# Muescas para la llave de fondo.
		var notch := _st()
		for i in 6:
			var a := TAU * i / 6.0
			_box(notch, Vector3(0.0028, 0.00025, 0.0013), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.0179, -0.00092, sin(a) * 0.0179)))
		n.add_mesh(notch.commit(), material_for(part.def, part.condition, Color(0.22, 0.22, 0.24), 0.6, 0.6))
	var down := _down_basis()
	var ink := Color(0.38, 0.39, 0.41)
	_label(n, BRANDS.get(style, ""), Vector3(0, -0.00148, -0.0028), down, 0.0019, ink, true)
	var info := "ACERO INOXIDABLE · 300 m" if style == "diver" else "ACERO INOXIDABLE"
	_label(n, info, Vector3(0, -0.00148, 0.0012), down, 0.0008, ink, false)
	_label(n, "Nº 4%05d" % (hash(part.def.id) % 100000), Vector3(0, -0.00148, 0.0040), down, 0.0007, ink, false)
	n.add_cylinder_collider(0.0195, 0.0016)


static func _dial(n: PartNode, part: PartInstance, style: String) -> void:
	var top := 0.0003
	var st := _st()
	_cyl(st, 0.0168, 0.0006, Transform3D.IDENTITY, 72)
	n.add_mesh(st.commit(), material_for(part.def, part.condition, null, 0.0, 0.26 if style != "dress" else 0.5))
	var light_dial := style == "dress"
	var print_col := Color(0.12, 0.12, 0.13) if light_dial else PRINT_WHITE
	var printed := material_for(part.def, part.condition, print_col, 0.0, 0.5)
	# Minutero exterior impreso.
	var track := _st()
	for i in 60:
		if i % 5 == 0 and style != "field":
			continue
		var a := TAU * i / 60.0
		var len := 0.0016 if i % 5 == 0 else 0.0009
		_box(track, Vector3(0.00022 if i % 5 else 0.0004, 0.00004, len), Transform3D(Basis(Vector3.UP, -a), _polar(0.0160 - len / 2.0, a, top + 0.00002)))
	match style:
		"diver":
			_diver_indices(n, part, top)
			_label(n, BRANDS["diver"], Vector3(0, top + 0.00003, -0.0079), _flat_basis(0.0), 0.0014, PRINT_WHITE, true)
			_label(n, "AUTOMATIC", Vector3(0, top + 0.00003, 0.0064), _flat_basis(0.0), 0.0007, PRINT_WHITE, false)
			_label(n, "300 m", Vector3(0, top + 0.00003, 0.0079), _flat_basis(0.0), 0.0009, Color(0.85, 0.3, 0.2), false)
		"dress":
			var gold := material_for(part.def, part.condition, GOLD, 1.0, 0.22)
			var idx := _st()
			for i in 12:
				var a := TAU * i / 12.0
				for off in ([-0.0006, 0.0006] if i == 0 else [0.0]):
					var p: Vector3 = _polar(0.0128, a, top + 0.00012) + Vector3(cos(a), 0, sin(a)) * off
					_box(idx, Vector3(0.0007, 0.00024, 0.0038), Transform3D(Basis(Vector3.UP, -a), p))
			n.add_mesh(idx.commit(), gold)
			_label(n, BRANDS["dress"], Vector3(0, top + 0.00003, -0.0072), _flat_basis(0.0), 0.0013, print_col, true)
			_label(n, "MANUAL", Vector3(0, top + 0.00003, 0.0070), _flat_basis(0.0), 0.0006, print_col, false)
		"field":
			for h in range(1, 13):
				var a := TAU * h / 12.0
				var big := h % 3 == 0
				_label(n, str(h), _polar(0.0122 if not big else 0.0119, a, top + 0.00003), _flat_basis(0.0), 0.0030 if big else 0.0024, PRINT_WHITE, true)
			_label(n, BRANDS["field"], Vector3(0, top + 0.00003, -0.0062), _flat_basis(0.0), 0.0011, PRINT_WHITE, true)
	n.add_mesh(track.commit(), printed)
	n.add_cylinder_collider(0.0168, 0.0008)


## Índices de buceo: triángulo a las 12, barras a las 3-6-9 y puntos; borde de acero y luminiscente.
static func _diver_indices(n: PartNode, part: PartInstance, top: float) -> void:
	var frame := _st()
	var lume := _st()
	for i in 12:
		var a := TAU * i / 12.0
		var shape: PackedVector2Array
		if i == 0:
			shape = _v2([-0.0020, -0.0152, 0.0020, -0.0152, 0.0, -0.0119])
		elif i % 3 == 0:
			shape = _rot2(_v2([-0.0007, -0.0150, 0.0007, -0.0150, 0.0007, -0.0108, -0.0007, -0.0108]), a)
		else:
			shape = _rot2(_circle(Vector2(0, -0.0132), 0.0010, 20), a)
		var outer: PackedVector2Array = Geometry2D.offset_polygon(shape, 0.00022)[0]
		_extrude(frame, outer, 0.00022, _xf(Vector3(0, top, 0)))
		_extrude(lume, shape, 0.00028, _xf(Vector3(0, top, 0)))
	n.add_mesh(frame.commit(), material_for(part.def, part.condition, STEEL, 1.0, 0.25))
	n.add_mesh(lume.commit(), material_for(part.def, part.condition, LUME, 0.0, 0.55))


static func _hands(n: PartNode, part: PartInstance, style: String) -> void:
	var th := 0.00018
	if style == "dress":
		var st := _st()
		_hand_shape(st, _v2([-0.00045, 0.0016, 0.00045, 0.0016, 0.00085, 0.0, 0.0, -0.0089, -0.00085, 0.0]), deg_to_rad(-60), 0.00005, th)
		_hand_shape(st, _v2([-0.00035, 0.0022, 0.00035, 0.0022, 0.00070, 0.0, 0.0, -0.0138, -0.00070, 0.0]), deg_to_rad(60), 0.0002, th)
		_hand_shape(st, _v2([-0.00012, 0.0032, 0.00012, 0.0032, 0.00012, -0.0150, -0.00012, -0.0150]), PI, 0.00035, th * 0.8)
		_cyl(st, 0.0009, 0.0004, _xf(Vector3(0, 0.0003, 0)), 20)
		n.add_mesh(st.commit(), material_for(part.def, part.condition))
		n.add_box_collider(Vector3(0.012, 0.002, 0.012), Vector3(0, 0.0004, 0))
		return
	# Agujas de espada con luminiscente (buceo y aviador).
	var frame_col := STEEL if style == "diver" else Color(0.16, 0.16, 0.17)
	var frame := _st()
	var lume := _st()
	var hour := _v2([-0.0006, 0.0022, 0.0006, 0.0022, 0.0011, -0.0010, 0.0012, -0.0062, 0.0, -0.0093, -0.0012, -0.0062, -0.0011, -0.0010])
	var minute := _v2([-0.0005, 0.0030, 0.0005, 0.0030, 0.0008, -0.0010, 0.0009, -0.0112, 0.0, -0.0139, -0.0009, -0.0112, -0.0008, -0.0010])
	for h in [[hour, deg_to_rad(-60), 0.00005], [minute, deg_to_rad(60), 0.0002]]:
		_hand_shape(frame, h[0], h[1], h[2], th)
		var inner: Array = Geometry2D.offset_polygon(h[0], -0.00026)
		var tip: Array = Geometry2D.intersect_polygons(inner[0], _v2([-0.01, -0.0016, 0.01, -0.0016, 0.01, -0.02, -0.01, -0.02])) if inner.size() > 0 else []
		if tip.size() > 0:
			_hand_shape(lume, tip[0], h[1], h[2] + th, 0.00006)
	_cyl(frame, 0.0012, 0.0003, _xf(Vector3(0, 0.0002, 0)), 20)
	n.add_mesh(frame.commit(), material_for(part.def, part.condition, frame_col, 1.0 if style == "diver" else 0.3, 0.3))
	n.add_mesh(lume.commit(), material_for(part.def, part.condition, null, 0.0, 0.55))
	# Segundero con piruleta luminiscente.
	var sec := _st()
	var red := Color(0.82, 0.18, 0.1) if style == "diver" else PRINT_WHITE
	_hand_shape(sec, _v2([-0.00012, 0.0036, 0.00012, 0.0036, 0.00012, -0.0152, -0.00012, -0.0152]), PI, 0.00035, 0.00012)
	_hand_shape(sec, _circle(Vector2(0, -0.0105), 0.00115, 20), PI, 0.00035, 0.00012)
	_hand_shape(sec, _circle(Vector2(0, 0.0030), 0.0006, 16), PI, 0.00035, 0.00012)
	_cyl(sec, 0.0006, 0.0003, _xf(Vector3(0, 0.0005, 0)), 16)
	n.add_mesh(sec.commit(), material_for(part.def, part.condition, red, 0.2, 0.4))
	var dot := _st()
	_hand_shape(dot, _circle(Vector2(0, -0.0105), 0.0008, 20), PI, 0.00047, 0.00005)
	n.add_mesh(dot.commit(), material_for(part.def, part.condition, null, 0.0, 0.55))
	n.add_box_collider(Vector3(0.012, 0.002, 0.012), Vector3(0, 0.0004, 0))


static func _strap(n: PartNode, part: PartInstance, style: String) -> void:
	var t: float = {"diver": 0.0036, "dress": 0.0028, "field": 0.0026}[style]
	var body := _st()
	var detail := _st()
	var metal := _st()
	var holes := _st()
	for side in [-1.0, 1.0]:
		var z0 := 0.0215
		var z1 := 0.105 if side > 0.0 else 0.084
		var w0 := 0.0198
		var w1 := 0.0172
		var pts: Array = [Vector2(-w0 / 2.0, z0), Vector2(w0 / 2.0, z0)]
		if side > 0.0:
			pts.append(Vector2(w1 / 2.0, z1 - w1 / 2.0))
			for k in range(1, 12):  # punta redondeada
				var a := PI * k / 12.0
				pts.append(Vector2(cos(a) * w1 / 2.0, z1 - w1 / 2.0 + sin(a) * w1 / 2.0))
			pts.append(Vector2(-w1 / 2.0, z1 - w1 / 2.0))
		else:
			pts.append_array([Vector2(w1 / 2.0, z1), Vector2(-w1 / 2.0, z1)])
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(Vector2(p.x, p.y * side))
		_extrude(body, poly, t, _xf(Vector3(0, -0.002 - t / 2.0, 0)))
		var ytop: float = -0.002 + t / 2.0
		if style == "diver":
			# Nervios transversales del caucho.
			var z := z0 + 0.006
			while z < z1 - 0.016:
				var ww := lerpf(w0, w1, (z - z0) / (z1 - z0)) * 0.72
				_box(detail, Vector3(ww, 0.0003, 0.0011), _xf(Vector3(0, ytop + 0.00015, z * side)))
				z += 0.0042
		else:
			# Costuras a lo largo de los bordes.
			var z := z0 + 0.002
			while z < z1 - (0.012 if side > 0.0 else 0.002):
				var ww := lerpf(w0, w1, (z - z0) / (z1 - z0))
				for sx in [-1.0, 1.0]:
					_box(detail, Vector3(0.00035, 0.00012, 0.0017), _xf(Vector3(sx * (ww / 2.0 - 0.0012), ytop + 0.00004, (z + 0.0009) * side)))
				z += 0.0028
		if side > 0.0:
			for k in 7:  # agujeros
				_cyl(holes, 0.0009, t + 0.0002, _xf(Vector3(0, -0.002, (z1 - 0.014 - k * 0.0062) * side)), 14)
			# Trabilla.
			_box(metal if style == "diver" else detail, Vector3(w0 + 0.0012, t + 0.0012, 0.0035), _xf(Vector3(0, -0.002, (z0 + 0.012) * side)))
		else:
			# Hebilla de acero con su púa.
			var zb := z1 - 0.0005
			for sx in [-1.0, 1.0]:
				_box(metal, Vector3(0.0016, 0.0022, 0.0125), _xf(Vector3(sx * (w1 / 2.0 + 0.0008), -0.002, (zb + 0.0055) * side)))
			_box(metal, Vector3(w1 + 0.0032, 0.0022, 0.0016), _xf(Vector3(0, -0.002, (zb + 0.0112) * side)))
			_cyl(metal, 0.0007, w1 + 0.0016, _xf(Vector3(0, -0.002, zb * side), Vector3(0, 0, PI / 2)), 10)
			_box(metal, Vector3(0.0009, 0.0006, 0.012), _xf(Vector3(0, ytop + 0.0002, (zb + 0.0058) * side)))
	n.add_mesh(body.commit(), material_for(part.def, part.condition))
	var detail_col: Color = part.def.proto_color.darkened(0.25) if style == "diver" else Color(0.85, 0.8, 0.68)
	n.add_mesh(detail.commit(), material_for(part.def, part.condition, detail_col))
	n.add_mesh(metal.commit(), material_for(part.def, part.condition, STEEL, 1.0, 0.3))
	n.add_mesh(holes.commit(), material_for(part.def, part.condition, Color(0.02, 0.02, 0.02), 0.0, 0.9))
	for side in [-1.0, 1.0]:
		n.add_box_collider(Vector3(0.02, 0.004, 0.07), Vector3(0, -0.002, side * 0.058))


static func _movement(n: PartNode, part: PartInstance) -> void:
	var auto := String(part.def.id).contains("auto")
	var plate := _st()
	_lathe(plate, _v2([0.0, -0.0021, 0.0158, -0.0021, 0.0163, -0.0016, 0.0163, 0.0021, 0.0, 0.0021]), 64)
	n.add_mesh(plate.commit(), material_for(part.def, part.condition))
	var yb := -0.0021  # cara de los puentes (mira al fondo)
	var bridges := _st()
	_extrude(bridges, _v2([-0.0150, 0.0015, 0.0135, 0.0015, 0.0128, 0.0070, 0.0040, 0.0138, -0.0060, 0.0135, -0.0128, 0.0075]), 0.0004, _xf(Vector3(0, yb - 0.0004, 0)))
	_extrude(bridges, _v2([-0.0140, -0.0020, -0.0020, -0.0020, -0.0015, -0.0075, -0.0060, -0.0120, -0.0120, -0.0085]), 0.0004, _xf(Vector3(0, yb - 0.0004, 0)))
	# Volante.
	var bal := Vector3(0.0065, yb - 0.0007, -0.0075)
	_lathe(bridges, _v2([0.0031, -0.00025, 0.0039, -0.00025, 0.0039, 0.00025, 0.0031, 0.00025, 0.0031, -0.00025]), 32, _xf(bal))
	for k in 3:
		var a := TAU * k / 3.0
		_box(bridges, Vector3(0.0062, 0.0002, 0.0003), Transform3D(Basis(Vector3.UP, a), bal))
	if not auto:
		# Rueda de trinquete con dientes.
		var rw := Vector3(-0.0045, yb - 0.0006, 0.0065)
		_cyl(bridges, 0.0048, 0.0004, _xf(rw), 48)
		for k in 40:
			var a := TAU * k / 40.0
			_box(bridges, Vector3(0.0006, 0.0004, 0.0004), Transform3D(Basis(Vector3.UP, -a), rw + Vector3(cos(a) * 0.0049, 0, sin(a) * 0.0049)))
	n.add_mesh(bridges.commit(), material_for(part.def, part.condition, part.def.proto_color.lightened(0.18), 1.0, 0.3))
	if auto:
		var rotor := _st()
		var pts := PackedVector2Array([Vector2.ZERO])
		for k in 25:
			var a := deg_to_rad(-15.0 + 210.0 * k / 24.0)
			pts.append(Vector2(cos(a), sin(a)) * 0.0150)
		_extrude(rotor, pts, 0.0006, _xf(Vector3(0, yb - 0.0014, 0)))
		n.add_mesh(rotor.commit(), material_for(part.def, part.condition, GOLD, 1.0, 0.2))
		_label(n, "A-28 · 25 RUBÍES", Vector3(0.0, yb - 0.00143, 0.0085), _down_basis(), 0.0009, Color(0.35, 0.25, 0.1), false)
	var screws := _st()
	for p in [Vector2(-0.012, 0.004), Vector2(0.010, 0.004), Vector2(-0.004, 0.011), Vector2(-0.010, -0.006), Vector2(-0.004, -0.004)]:
		_cyl(screws, 0.00065, 0.0003, _xf(Vector3(p.x, yb - 0.00055, p.y)), 14)
	n.add_mesh(screws.commit(), material_for(part.def, part.condition, Color(0.15, 0.25, 0.65), 1.0, 0.25))
	var jewels := _st()
	for p in [Vector2(0.0065, -0.0075), Vector2(0.004, 0.006), Vector2(-0.008, 0.002), Vector2(-0.008, -0.009), Vector2(0.0, 0.0)]:
		_cyl(jewels, 0.0007, 0.00025, _xf(Vector3(p.x, yb - (0.0017 if p == Vector2.ZERO and auto else 0.0005), p.y)), 14)
	n.add_mesh(jewels.commit(), material_for(part.def, part.condition, Color(0.75, 0.05, 0.12), 0.0, 0.1))
	n.add_cylinder_collider(0.0163, 0.0042)


# --- Geometría --------------------------------------------------------------

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _xf(pos: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), pos)


static func _v2(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(Vector2(flat[i], flat[i + 1]))
	return out


static func _circle(c: Vector2, r: float, seg: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


## Gira un contorno (x, z) alrededor del centro como una posición de la esfera (0 = las 12).
static func _rot2(poly: PackedVector2Array, a: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(Vector2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)))
	return out


## Punto a radio r en la posición de la esfera a (0 = las 12, sentido horario visto desde arriba).
static func _polar(r: float, a: float, y: float) -> Vector3:
	return Vector3(sin(a) * r, y, -cos(a) * r)


## Orientación de un texto tumbado boca arriba, con su parte de arriba hacia fuera.
static func _flat_basis(a: float) -> Basis:
	return Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, -PI / 2)


## Texto en la cara de abajo (fondo, rotor): se lee bien al dar la vuelta al reloj con R.
static func _down_basis() -> Basis:
	return Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))


## Añade un triángulo con la cara visible hacia donde apuntan sus normales.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var tv := b
		b = c
		c = tv
		var tn := nb
		nb = nc
		nc = tn
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.add_vertex(c)


## Sólido de revolución: perfil (radio, altura) recorrido en sentido antihorario alrededor de Y.
static func _lathe(st: SurfaceTool, prof: PackedVector2Array, seg := 48, xf := Transform3D.IDENTITY) -> void:
	for i in prof.size() - 1:
		var p0 := prof[i]
		var p1 := prof[i + 1]
		var t := p1 - p0
		if t.length() < 1e-9:
			continue
		var n2 := Vector2(t.y, -t.x).normalized()
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var c0 := Vector2(cos(a0), sin(a0))
			var c1 := Vector2(cos(a1), sin(a1))
			var v00 := xf * Vector3(p0.x * c0.x, p0.y, p0.x * c0.y)
			var v01 := xf * Vector3(p0.x * c1.x, p0.y, p0.x * c1.y)
			var v10 := xf * Vector3(p1.x * c0.x, p1.y, p1.x * c0.y)
			var v11 := xf * Vector3(p1.x * c1.x, p1.y, p1.x * c1.y)
			var n0 := (xf.basis * Vector3(n2.x * c0.x, n2.y, n2.x * c0.y)).normalized()
			var n1 := (xf.basis * Vector3(n2.x * c1.x, n2.y, n2.x * c1.y)).normalized()
			if p1.x > 1e-9 or p0.x > 1e-9:
				_tri(st, v00, v10, v11, n0, n0, n1)
				_tri(st, v00, v11, v01, n0, n1, n1)


## Prisma: contorno (x, z) extruido hacia arriba una altura h.
static func _extrude(st: SurfaceTool, poly: PackedVector2Array, h: float, xf := Transform3D.IDENTITY) -> void:
	var cnt := poly.size()
	if cnt < 3:
		return
	var area := 0.0
	for i in cnt:
		var a := poly[i]
		var b := poly[(i + 1) % cnt]
		area += a.x * b.y - b.x * a.y
	var sgn := 1.0 if area > 0.0 else -1.0
	var up := (xf.basis * Vector3.UP).normalized()
	var idx := Geometry2D.triangulate_polygon(poly)
	for k in range(0, idx.size(), 3):
		var p := [poly[idx[k]], poly[idx[k + 1]], poly[idx[k + 2]]]
		for y in [0.0, h]:
			var nn := up if y > 0.0 else -up
			_tri(st, xf * Vector3(p[0].x, y, p[0].y), xf * Vector3(p[1].x, y, p[1].y), xf * Vector3(p[2].x, y, p[2].y), nn, nn, nn)
	for i in cnt:
		var a := poly[i]
		var b := poly[(i + 1) % cnt]
		var e := b - a
		var n2 := Vector2(e.y, -e.x).normalized() * sgn
		var nn := (xf.basis * Vector3(n2.x, 0, n2.y)).normalized()
		var a0 := xf * Vector3(a.x, 0, a.y)
		var b0 := xf * Vector3(b.x, 0, b.y)
		var a1 := xf * Vector3(a.x, h, a.y)
		var b1 := xf * Vector3(b.x, h, b.y)
		_tri(st, a0, b0, b1, nn, nn, nn)
		_tri(st, a0, b1, a1, nn, nn, nn)


static func _box(st: SurfaceTool, size: Vector3, xf := Transform3D.IDENTITY) -> void:
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	_extrude(st, _v2([-hx, -hz, hx, -hz, hx, hz, -hx, hz]), size.y, xf * _xf(Vector3(0, -size.y / 2.0, 0)))


static func _cyl(st: SurfaceTool, r: float, h: float, xf := Transform3D.IDENTITY, seg := 32) -> void:
	_lathe(st, _v2([0.0, -h / 2.0, r, -h / 2.0, r, h / 2.0, 0.0, h / 2.0]), seg, xf)


## Aguja: contorno apuntando a las 12, girada al ángulo a y a la altura y.
static func _hand_shape(st: SurfaceTool, poly: PackedVector2Array, a: float, y: float, th: float) -> void:
	_extrude(st, poly, th, Transform3D(Basis(Vector3.UP, -a), Vector3(0, y, 0)))


## Texto impreso o grabado (Label3D tumbado). size = altura de las letras en metros.
static func _label(n: Node3D, text: String, pos: Vector3, basis: Basis, size: float, color: Color, bold: bool) -> void:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = 0.00001
	l.font_size = int(size / l.pixel_size)
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if bold:
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.variation_embolden = 0.7
		f.spacing_glyph = int(l.font_size * 0.08)
		l.font = f
	l.transform = Transform3D(basis, pos)
	n.add_child(l)

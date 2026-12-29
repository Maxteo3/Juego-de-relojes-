class_name WatchDisplay
extends RefCounted
## Relojes expuestos (vitrinas, en la mano de un cliente): el mismo modelo detallado del taller,
## con la correa cerrada, fundido en pocas mallas para que una vitrina llena no cueste nada.
## Cada modelo se construye una sola vez; las copias comparten las mallas.

## Colores de los relojes nuevos del catálogo: caja, bisel, esfera, agujas y correa.
const NEW_WATCHES := {
	"kronel_basic": ["kronel", Color(0.78, 0.79, 0.81), Color(0.8, 0.81, 0.83), Color(0.93, 0.94, 0.95), Color(0.12, 0.13, 0.16), Color(0.07, 0.07, 0.08)],
	"vantor_sport": ["vantor", Color(0.76, 0.77, 0.79), Color(0.03, 0.1, 0.32), Color(0.04, 0.2, 0.55), Color(0.95, 0.95, 0.9), Color(0.74, 0.75, 0.77)],
	"lumea_rose": ["lumea", Color(0.9, 0.6, 0.5), Color(0.92, 0.62, 0.52), Color(0.98, 0.86, 0.86), Color(0.72, 0.4, 0.34), Color(0.75, 0.42, 0.46)],
	"atria_chrono": ["atria", Color(0.74, 0.75, 0.77), Color(0.03, 0.03, 0.035), Color(0.05, 0.05, 0.06), Color(0.95, 0.95, 0.9), Color(0.72, 0.73, 0.75)],
	"solenne_classic": ["solenne", Color(0.9, 0.7, 0.32), Color(0.92, 0.73, 0.36), Color(0.96, 0.93, 0.84), Color(0.05, 0.1, 0.4), Color(0.2, 0.09, 0.04)],
	"brisal_mini": ["brisal", Color(0.8, 0.81, 0.83), Color(0.82, 0.83, 0.85), Color(0.1, 0.42, 0.4), Color(0.96, 0.96, 0.92), Color(0.12, 0.3, 0.3)],
	"corvane_aero": ["corvane", Color(0.5, 0.51, 0.52), Color(0.42, 0.43, 0.44), Color(0.17, 0.21, 0.11), Color(0.95, 0.92, 0.8), Color(0.36, 0.2, 0.1)],
	"ondara_deep": ["ondara", Color(0.7, 0.71, 0.73), Color(0.75, 0.25, 0.04), Color(0.04, 0.04, 0.05), Color(0.96, 0.95, 0.9), Color(0.05, 0.05, 0.055)],
	"haldric_regent": ["haldric", Color(0.9, 0.7, 0.34), Color(0.22, 0.03, 0.06), Color(0.3, 0.04, 0.08), Color(0.96, 0.82, 0.5), Color(0.2, 0.05, 0.06)],
	"astrelle_noir": ["astrelle", Color(0.13, 0.13, 0.15), Color(0.16, 0.16, 0.18), Color(0.03, 0.04, 0.09), Color(0.92, 0.7, 0.58), Color(0.12, 0.12, 0.14)],
	"obrion_grand": ["obrion", Color(0.93, 0.74, 0.36), Color(0.95, 0.77, 0.4), Color(0.97, 0.95, 0.88), Color(0.06, 0.1, 0.35), Color(0.07, 0.05, 0.05)],
	"mareva_tourbillon": ["mareva", Color(0.86, 0.87, 0.9), Color(0.88, 0.89, 0.92), Color(0.05, 0.1, 0.24), Color(0.9, 0.91, 0.94), Color(0.03, 0.06, 0.16)],
	"nimbo_pop": ["nimbo", Color(0.96, 0.96, 0.93), Color(0.95, 0.34, 0.12), Color(1.0, 0.74, 0.08), Color(0.98, 0.98, 0.95), Color(0.08, 0.36, 0.72)],
	"bauro_cuadro": ["bauro", Color(0.78, 0.79, 0.81), Color(0.8, 0.81, 0.83), Color(0.7, 0.24, 0.12), Color(0.96, 0.92, 0.82), Color(0.3, 0.17, 0.09)],
	"casteline_perla": ["casteline", Color(0.86, 0.87, 0.9), Color(0.88, 0.89, 0.92), Color(0.93, 0.93, 0.97), Color(0.14, 0.2, 0.44), Color(0.6, 0.66, 0.8)],
	"perlisse_brillo": ["perlisse", Color(0.92, 0.74, 0.42), Color(0.94, 0.77, 0.46), Color(0.3, 0.07, 0.32), Color(0.96, 0.82, 0.54), Color(0.9, 0.73, 0.42)],
	"malkor_octa": ["malkor", Color(0.74, 0.75, 0.78), Color(0.78, 0.79, 0.82), Color(0.03, 0.3, 0.32), Color(0.94, 0.95, 0.95), Color(0.72, 0.73, 0.76)],
	"tibrel_uno": ["tibrel", Color(0.8, 0.81, 0.83), Color(0.84, 0.16, 0.11), Color(0.97, 0.97, 0.94), Color(0.1, 0.12, 0.2), Color(0.8, 0.14, 0.1)],
	"juncal_eco": ["juncal", Color(0.66, 0.67, 0.66), Color(0.6, 0.62, 0.58), Color(0.78, 0.7, 0.46), Color(0.16, 0.2, 0.1), Color(0.33, 0.38, 0.18)],
	"florvena_brisa": ["florvena", Color(0.86, 0.87, 0.9), Color(0.88, 0.89, 0.92), Color(0.78, 0.66, 0.88), Color(0.95, 0.95, 0.97), Color(0.52, 0.36, 0.64)],
	"cuprano_bronce": ["cuprano", Color(0.62, 0.38, 0.18), Color(0.45, 0.26, 0.12), Color(0.07, 0.22, 0.2), Color(0.95, 0.82, 0.6), Color(0.2, 0.11, 0.06)],
}
## Sitio de cada pieza (el mismo que en los relojes del taller).
const PLACES := {
	PartDef.Category.CASE: Vector3.ZERO,
	PartDef.Category.STRAP: Vector3.ZERO,
	PartDef.Category.CROWN: Vector3(0.0215, 0, 0),
	PartDef.Category.BEZEL: Vector3(0, 0.0052, 0),
	PartDef.Category.CRYSTAL: Vector3(0, 0.0063, 0),
	PartDef.Category.HANDS: Vector3(0, 0.0050, 0),
	PartDef.Category.HOUR_HAND: Vector3(0, 0.0050, 0),
	PartDef.Category.MINUTE_HAND: Vector3(0, 0.0050, 0),
	PartDef.Category.SECOND_HAND: Vector3(0, 0.0050, 0),
	PartDef.Category.DIAL: Vector3(0, 0.0044, 0),
}
## Lo que baja la correa cerrada desde el centro de la caja, y tamaño al que se exponen.
## Los que además se desarman enteros: salen de su ficha en data/watches.
const FULL_WATCHES := ["telmaro_reserva", "norvaltis_gmt", "ilvane_luna", "quorvex_abierto", "drakmor_flyback",
	"velquist_mundi", "sovrane_perpetuo", "orsavel_sonata",
	"edevane_salto", "grivald_regata", "auremont_abanico", "zephirel_orbita", "zarkeron_doble",
	"argentel_plata", "krevast_polar", "volcaris_lava", "numantis_regulador", "regalune_corona", "thaloren_abismo",
	"draquelion_escama", "fenixor_brasa", "meteoryx_hierro", "iridelle_opalo", "umbrakar_eclipse", "aeternyx_infinito"]
const DROP := 0.064
const SCALE := 1.3

static var _cache := {}
static var _mats := {}
static var _asked := false


static func all_ids() -> Array:
	return NEW_WATCHES.keys() + FULL_WATCHES + ["diver_1968", "dress_1975", "field_1962"]


static func has(id: String) -> bool:
	return NEW_WATCHES.has(id) or ResourceLoader.exists("res://data/watches/%s.tres" % id)


## Construye ahora los del catálogo (al cargar la tienda) para que no haya tirones después.
static func warm(ids: Array) -> void:
	_load_ready()
	for id in ids:
		_template(id)


## Trae los que ya están calculados (ver Prebaked).
static func _load_ready() -> void:
	if _asked:
		return
	_asked = true
	var saved := Prebaked.fetch("watches")
	for id in saved:
		var t: Dictionary = saved[id].duplicate()
		t["labels"] = t["labels"].map(func(s: PackedScene) -> Node: return s.instantiate())
		_cache[id] = t


## Los relojes calculados, listos para guardar (los rótulos son nodos: van como escenas).
static func pack() -> Dictionary:
	var out := {}
	for id in all_ids():
		var t: Dictionary = _template(id).duplicate()
		t["labels"] = t["labels"].map(func(l: Node) -> PackedScene:
			var s := PackedScene.new()
			s.pack(l)
			return s)
		out[id] = t
	return out


static func _stand_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(28.0)).scaled(Vector3.ONE * SCALE), Vector3(0, DROP * 0.93 * SCALE, -0.012))


## El cojín de un reloj expuesto (se queda en la vitrina aunque se lleven el reloj).
static func cushion() -> Node3D:
	var root := Node3D.new()
	var c := MeshInstance3D.new()
	c.mesh = _cushion()
	c.transform = _stand_xf() * Transform3D(Basis.IDENTITY, Vector3(0, -DROP * 0.5, 0))
	root.add_child(c)
	return root


## Reloj listo para poner en la escena. `stand`: colocado para ir sobre su cojín (ver
## `cushion`), con la esfera inclinada hacia +Z; si no, centrado en la caja (para la mano).
static func create(id: String, stand := false) -> Node3D:
	if not has(id):
		return null
	var t: Dictionary = _template(id)
	var root := Node3D.new()
	root.name = "Reloj_" + id
	var body := Node3D.new()
	body.scale = Vector3.ONE * SCALE
	root.add_child(body)
	if stand:
		body.transform = _stand_xf()
		root.set_meta("cojin", true)
	for m in t["still"]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		body.add_child(mi)
	for l in t["labels"]:
		var text: Label3D = l.duplicate()
		WatchHands.show_date(text)
		body.add_child(text)
	var hands := WatchHands.new()
	hands.name = "Agujas"
	body.add_child(hands)
	for h in t["moving"]:
		var mi := MeshInstance3D.new()
		mi.mesh = h[0]
		mi.position = h[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hands.add_child(mi)
		hands.add_hand(mi, h[1], h[2])
	return root


static func _template(id: String) -> Dictionary:
	_load_ready()
	if _cache.has(id):
		return _cache[id]
	var parts: Array[PartDef] = []
	var places := {}
	if NEW_WATCHES.has(id):
		var c: Array = NEW_WATCHES[id]
		var steel: bool = PartBuilder.LOOKS[c[0]]["strap"] == "steel"
		var dive: bool = PartBuilder.LOOKS[c[0]]["bezel"] in ["dive", "tachy"]
		parts = [
			_def(c[0], "case", PartDef.Category.CASE, c[1], 1.0, 0.25),
			_def(c[0], "strap", PartDef.Category.STRAP, c[5], 1.0 if steel else 0.0, 0.3 if steel else 0.65),
			_def(c[0], "crown", PartDef.Category.CROWN, c[1], 1.0, 0.2),
			_def(c[0], "bezel", PartDef.Category.BEZEL, c[2], 0.3 if dive else 1.0, 0.15),
			_def(c[0], "crystal", PartDef.Category.CRYSTAL, Color(0.85, 0.92, 1, 0.08), 0.0, 0.05),
			_def(c[0], "dial", PartDef.Category.DIAL, c[3], 0.0, 0.4),
			_def(c[0], "hands", PartDef.Category.HANDS, c[4], 0.6, 0.25),
		]
	else:
		for s in (load("res://data/watches/%s.tres" % id) as WatchModel).slots:
			var cat: int = s.default_part.category
			# De los esqueletos también se ve el interior.
			if PLACES.has(cat) or (cat >= PartDef.Category.MOVEMENT and cat != PartDef.Category.ROTOR and PartBuilder.LOOKS[PartBuilder.style_of(s.default_part)].get("open", false)):
				parts.append(s.default_part)
				places[s.default_part] = s.local_position
	PartBuilder.loop_strap = true
	AiPart.far = true
	var still := {}   # material -> SurfaceTool
	var moving := {}  # "aguja|material" -> [SurfaceTool, material, aguja, base, eje]
	var labels: Array = []
	for d in parts:
		var slot := SlotDef.new()
		slot.slot = &"expuesto"
		var n := PartBuilder.build(PartInstance.new(d), slot)
		var at: Vector3 = places.get(d, PLACES.get(d.category, Vector3.ZERO))
		var hand_of := {}
		for h in n.get_meta("agujas", []):
			hand_of[h[0]] = h
		for c in n.get_children():
			if c is Label3D:
				# De lejos no se leen: no se dibujan.
				var l: Label3D = c.duplicate()
				l.position += at
				l.visibility_range_end = 3.5
				labels.append(l)
			elif c is MeshInstance3D:
				var src: StandardMaterial3D = c.material_override
				var mat := _shared(src)
				if hand_of.has(c):  # cada aguja gira sobre su propio eje
					var h: Array = hand_of[c]
					_add(moving, "%d|%s|%.3f|%d" % [h[1], c.position + at, h[2], mat.get_instance_id()], c, -c.position, src, mat, [h[1], h[2], at + c.position])
				else:
					_add(still, str(mat.get_instance_id()), c, at, src, mat, [])
		n.free()
	PartBuilder.loop_strap = false
	AiPart.far = false
	var out := {"still": [], "moving": [], "labels": labels}
	for k in still:
		out["still"].append(_finish(still[k]))
	for k in moving:
		out["moving"].append([_finish(moving[k]), moving[k][2][0], moving[k][2][1], moving[k][2][2]])
	_cache[id] = out
	return out


static func _def(family: String, part: String, cat: int, color: Color, metallic: float, rough: float) -> PartDef:
	var d := PartDef.new()
	d.id = StringName(family + "_" + part)
	d.category = cat
	d.proto_color = color
	d.proto_metallic = metallic
	d.proto_roughness = rough
	return d


## Material común para muchas piezas: el color va en los vértices. Los que tienen textura propia
## (esfera, grano de la correa) o son transparentes conservan el suyo.
static func _shared(src: StandardMaterial3D) -> StandardMaterial3D:
	var tex := src.albedo_texture
	var grain: bool = src.normal_enabled and src.metallic < 0.5
	var glass := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var metal := src.metallic > 0.5
	var gloss := src.roughness < 0.24
	var key := "%s|%s|%s|%s|%s" % [tex.get_instance_id() if tex else 0, src.normal_texture if grain else null, src.albedo_color if glass else null, metal, gloss]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	if glass:
		m = src.duplicate()
	else:
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.metallic = 1.0 if metal else 0.0
		m.roughness = (0.16 if gloss else 0.32) if metal else (0.15 if gloss else 0.5)
		m.metallic_specular = 0.5 if metal or gloss else 0.3
		m.albedo_texture = tex
		if grain:
			m.normal_enabled = true
			m.normal_texture = src.normal_texture
			m.normal_scale = src.normal_scale
			m.uv1_triplanar = true
			m.uv1_scale = src.uv1_scale
	_mats[key] = m
	return m


static func _add(into: Dictionary, key: String, mi: MeshInstance3D, at: Vector3, src: StandardMaterial3D,
		mat: StandardMaterial3D, info: Array) -> void:
	if not into.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		into[key] = [st, mat, info]
	var dst: SurfaceTool = into[key][0]
	var a: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv = a[Mesh.ARRAY_TEX_UV]
	# Las piezas hechas con código traen los triángulos sueltos; las de Triverse, con índices.
	var idx = a[Mesh.ARRAY_INDEX]
	for i in (idx if idx != null and not idx.is_empty() else range(v.size())):
		dst.set_color(Color(src.albedo_color, 1.0))
		dst.set_normal(nr[i])
		dst.set_uv(uv[i] if uv != null else Vector2.ZERO)
		dst.add_vertex(v[i] + mi.position + at)


## Malla final, con versiones simplificadas para verla de lejos.
static func _finish(e: Array) -> Mesh:
	var st: SurfaceTool = e[0]
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, e[1])
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


## Cojín de ante sobre el que descansa la correa.
static func _cushion() -> Mesh:
	if not _cache.has("cojin"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array = []
		for q in 17:
			var x := -0.0225 * cos(PI * q / 16.0)
			var k := pow(maxf(1.0 - pow(absf(x) / 0.0227, 4.0), 0.0), 0.3)
			var ring := PackedVector3Array()
			for i in 28:
				var a := TAU * i / 28.0
				ring.append(Vector3(x, sin(a) * 0.0235 * k, cos(a) * 0.0315 * k))
			rings.append(ring)
		PartBuilder._loft(st, rings)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.82, 0.74)
		m.roughness = 0.95
		st.set_material(m)
		_cache["cojin"] = st.commit()
	return _cache["cojin"]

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
## Aspecto de cada familia de relojes. La familia es el principio del id de la pieza
## ("diver_case" -> "diver"). Las tres primeras se desmontan en el taller; las demás son los
## relojes nuevos del catálogo (ver scripts/world/watch_display.gd).
##   bezel: dive (giratorio) | smooth | fluted | tachy    strap: rubber | leather | canvas | steel
##          gmt (24 h en dos tonos) | cities (hora mundial)
##   index: dive | baton | arabic | roman | short          hands: sword | dauphine | breguet | open
##   extras: funciones de la esfera (ver Complications)    skip: horas sin índice    face: dibujo de la esfera
##   shape: caja con forma (cushion | square | flower | octagon; ver _outline)    gems: piedras en el bisel
## Los que tienen "calibre" se desarman también por dentro (ver CalibreBuilder).
const Finishes := preload("res://workshop/finishes.gd")
const LOOKS := {
	"diver": {"brand": "NAUTEL", "sub": "AUTOMATIC", "note": "300 m", "bezel": "dive", "index": "dive", "hands": "sword", "strap": "rubber", "mark": "NT-22", "rubies": 25, "winder": true},
	"dress": {"brand": "VELLMONT", "sub": "MANUAL", "bezel": "smooth", "index": "baton", "hands": "dauphine", "strap": "leather", "light": true, "trim": Color(0.88, 0.7, 0.34), "mark": "V-75", "rubies": 17},
	"field": {"brand": "MARLOWE", "bezel": "smooth", "index": "arabic", "hands": "sword", "strap": "canvas", "mark": "M-6", "rubies": 17},
	# Calibres sueltos de los relojes antiguos: los comparten varias marcas.
	"cal_auto": {"brand": "AUTOMÁTICO", "bezel": "smooth", "mark": "A-28", "rubies": 25, "winder": true, "trim": Color(0.86, 0.68, 0.34)},
	"cal_manual": {"brand": "MANUAL", "bezel": "smooth", "mark": "M-17", "rubies": 17},
	"kronel": {"brand": "KRONEL", "sub": "QUARTZ", "bezel": "smooth", "index": "baton", "hands": "dauphine", "strap": "leather", "light": true, "date": true, "trim": Color(0.45, 0.47, 0.5), "calibre": "K-3", "rubies": 4, "quartz": true},
	"vantor": {"brand": "VANTOR", "sub": "SPORT", "note": "200 m", "bezel": "dive", "index": "dive", "hands": "sword", "strap": "steel", "date": true, "calibre": "V-21", "rubies": 21},
	"lumea": {"brand": "LUMEA", "sub": "PARIS", "bezel": "fluted", "index": "baton", "hands": "dauphine", "strap": "leather", "light": true, "trim": Color(0.8, 0.48, 0.4), "calibre": "L-17", "rubies": 17},
	"atria": {"brand": "ATRIA", "sub": "CHRONO", "bezel": "tachy", "index": "baton", "hands": "sword", "strap": "steel", "chrono": true, "trim": Color(0.8, 0.81, 0.83), "calibre": "AT-50", "rubies": 27},
	"solenne": {"brand": "SOLENNE", "sub": "AUTOMATIC", "bezel": "fluted", "index": "roman", "hands": "dauphine", "strap": "leather", "light": true, "trim": Color(0.88, 0.7, 0.34), "calibre": "S-31", "rubies": 31},
	"brisal": {"brand": "BRISAL", "sub": "MINI", "bezel": "smooth", "index": "arabic", "hands": "sword", "strap": "canvas", "date": true, "calibre": "B-2", "rubies": 4, "quartz": true},
	"corvane": {"brand": "CORVANE", "sub": "AERO", "note": "100 m", "bezel": "fluted", "index": "arabic", "hands": "sword", "strap": "leather", "calibre": "C-26", "rubies": 26},
	"ondara": {"brand": "ONDARA", "sub": "DEEP", "note": "600 m", "bezel": "dive", "index": "dive", "hands": "sword", "strap": "rubber", "date": true, "calibre": "O-600", "rubies": 28},
	"haldric": {"brand": "HALDRIC", "sub": "REGENT", "bezel": "tachy", "index": "roman", "hands": "dauphine", "strap": "leather", "chrono": true, "trim": Color(0.88, 0.7, 0.34), "calibre": "H-72", "rubies": 33},
	"astrelle": {"brand": "ASTRELLE", "sub": "NOIR", "bezel": "fluted", "index": "baton", "hands": "dauphine", "strap": "steel", "trim": Color(0.88, 0.62, 0.5), "calibre": "AS-9", "rubies": 29},
	"obrion": {"brand": "OBRION", "sub": "GRAND TOURBILLON", "bezel": "fluted", "index": "roman", "hands": "dauphine", "strap": "leather", "light": true, "tourbillon": true, "trim": Color(0.92, 0.74, 0.36), "calibre": "OB-1", "rubies": 27},
	"mareva": {"brand": "MARÉVA", "sub": "TOURBILLON", "bezel": "smooth", "index": "baton", "hands": "dauphine", "strap": "leather", "tourbillon": true, "trim": Color(0.85, 0.86, 0.9), "calibre": "M-60", "rubies": 23},
	"telmaro": {"brand": "TELMARO", "bezel": "smooth", "index": "baton", "hands": "dauphine", "strap": "leather", "trim": Color(0.9, 0.78, 0.5), "date": true,
		"extras": ["reserve"], "skip": [6], "module": "reserve", "calibre": "TM-72", "rubies": 27, "glass_back": true},
	"norvaltis": {"brand": "NORVALTIS", "sub": "AUTOMATIC", "note": "GMT", "bezel": "gmt", "index": "dive", "hands": "sword", "strap": "steel", "date": true, "accent": Color(0.95, 0.42, 0.08),
		"extras": ["gmt"], "module": "gmt", "calibre": "NV-24", "rubies": 26, "glass_back": true},
	"ilvane": {"brand": "ILVANE", "bezel": "smooth", "index": "baton", "hands": "breguet", "strap": "leather", "trim": Color(0.93, 0.68, 0.55), "face": "plain",
		"extras": ["stars", "moon"], "skip": [6], "module": "moon", "calibre": "IL-29", "rubies": 31, "glass_back": true},
	"quorvex": {"brand": "QUORVEX", "bezel": "smooth", "index": "baton", "hands": "open", "strap": "rubber", "trim": Color(0.8, 0.81, 0.83), "accent": Color(0.95, 0.4, 0.08),
		"open": true, "extras": ["open"], "calibre": "QX-0", "rubies": 25, "glass_back": true},
	"drakmor": {"brand": "DRAKMOR", "bezel": "tachy", "index": "baton", "hands": "sword", "strap": "rubber", "chrono": true, "trim": Color(0.74, 0.75, 0.78), "face": "tapiz", "plates": Color(0.12, 0.12, 0.13),
		"extras": ["flyback"], "skip": [0], "module": "chrono", "calibre": "DK-13", "rubies": 35, "glass_back": true},
	"velquist": {"brand": "VELQUIST", "bezel": "cities", "index": "short", "hands": "dauphine", "strap": "leather", "trim": Color(0.88, 0.89, 0.92), "face": "guilloche",
		"extras": ["world"], "module": "world", "calibre": "VQ-24", "rubies": 33, "glass_back": true},
	"sovrane": {"brand": "SOVRANE", "bezel": "fluted", "index": "baton", "hands": "breguet", "strap": "leather", "light": true, "trim": Color(0.92, 0.74, 0.36), "face": "guilloche",
		"extras": ["perpetual"], "skip": [3, 6, 9], "module": "perpetual", "calibre": "SV-1461", "rubies": 37, "glass_back": true},
	"orsavel": {"brand": "ORSAVEL", "bezel": "smooth", "index": "baton", "hands": "breguet", "strap": "leather", "trim": Color(0.92, 0.74, 0.38), "tourbillon": true, "open": true,
		"extras": ["repeater"], "module": "repeater", "calibre": "OR-60", "rubies": 43, "glass_back": true},
	"nimbo": {"brand": "NIMBO", "sub": "POP", "shape": "cushion", "bezel": "smooth", "index": "arabic", "hands": "sword", "strap": "rubber", "calibre": "N-1", "rubies": 3, "quartz": true},
	"bauro": {"brand": "BAURO", "sub": "CUADRO", "shape": "square", "bezel": "smooth", "index": "short", "hands": "sword", "strap": "leather", "date": true, "calibre": "BR-4", "rubies": 4, "quartz": true},
	"casteline": {"brand": "CASTELINE", "sub": "PERLA", "shape": "flower", "bezel": "smooth", "index": "roman", "hands": "breguet", "strap": "leather", "light": true, "face": "pearl", "trim": Color(0.85, 0.86, 0.9), "calibre": "CS-12", "rubies": 17},
	"perlisse": {"brand": "PERLISSE", "sub": "BRILLO", "bezel": "smooth", "gems": true, "index": "baton", "hands": "dauphine", "strap": "steel", "trim": Color(0.94, 0.77, 0.46), "calibre": "PR-19", "rubies": 24},
	"malkor": {"brand": "MALKOR", "sub": "AUTOMATIC", "note": "150 m", "shape": "octagon", "bezel": "smooth", "index": "baton", "hands": "sword", "strap": "steel", "face": "tapiz", "date": true, "calibre": "MK-8", "rubies": 26},
	"edevane": {"brand": "EDEVANE", "shape": "cushion", "bezel": "smooth", "index": "short", "hands": "dauphine", "strap": "leather", "trim": Color(0.86, 0.87, 0.9), "face": "guilloche",
		"extras": ["jump"], "module": "jump", "calibre": "ED-12", "rubies": 29, "glass_back": true},
	"grivald": {"brand": "GRIVALD", "bezel": "dive", "index": "dive", "hands": "sword", "strap": "rubber", "light": true, "trim": Color(0.8, 0.81, 0.83), "accent": Color(0.86, 0.14, 0.1),
		"extras": ["regatta"], "skip": [11, 0, 1], "module": "regatta", "calibre": "GV-10", "rubies": 30, "glass_back": true},
	"auremont": {"brand": "AUREMONT", "bezel": "fluted", "index": "baton", "hands": "breguet", "strap": "leather", "trim": Color(0.93, 0.68, 0.55), "face": "sun",
		"extras": ["retro"], "skip": [5, 6, 7], "module": "retro", "calibre": "AU-31", "rubies": 34, "glass_back": true},
	"zephirel": {"brand": "ZEPHIREL", "bezel": "smooth", "index": "short", "hands": "breguet", "strap": "leather", "trim": Color(0.88, 0.89, 0.92), "face": "plain",
		"extras": ["orbit"], "module": "orbit", "calibre": "ZP-8", "rubies": 39, "glass_back": true},
	"zarkeron": {"brand": "ZARKERON", "shape": "octagon", "bezel": "smooth", "index": "baton", "hands": "dauphine", "strap": "leather", "trim": Color(0.93, 0.68, 0.55), "face": "tapiz", "tourbillon": true,
		"extras": ["twin"], "module": "twin", "calibre": "ZK-2", "rubies": 45, "glass_back": true},
	"tibrel": {"brand": "TIBREL", "sub": "UNO", "bezel": "smooth", "index": "arabic", "hands": "sword", "strap": "rubber", "light": true, "calibre": "TB-1", "rubies": 4, "quartz": true},
	"juncal": {"brand": "JUNCAL", "sub": "ECO", "shape": "cushion", "bezel": "smooth", "index": "short", "hands": "sword", "strap": "canvas", "light": true, "face": "cane", "calibre": "JC-5", "rubies": 17},
	"florvena": {"brand": "FLORVENA", "sub": "BRISA", "shape": "flower", "bezel": "smooth", "index": "baton", "hands": "breguet", "strap": "leather", "light": true, "face": "petals", "trim": Color(0.86, 0.87, 0.92), "calibre": "FV-18", "rubies": 18},
	"cuprano": {"brand": "CUPRANO", "sub": "AUTOMATIC", "note": "200 m", "bezel": "dive", "index": "dive", "hands": "sword", "strap": "leather", "date": true, "trim": Color(0.8, 0.52, 0.28), "finish": "bronze", "calibre": "CU-29", "rubies": 24},
	"argentel": {"brand": "ARGENTEL", "bezel": "fluted", "index": "roman", "hands": "breguet", "strap": "leather", "light": true, "trim": Color(0.93, 0.93, 0.92), "face": "guilloche", "finish": "silver",
		"extras": ["reserve"], "skip": [6], "module": "reserve", "calibre": "AG-92", "rubies": 28, "glass_back": true},
	"krevast": {"brand": "KREVAST", "sub": "POLAR", "note": "100 m", "bezel": "gmt", "index": "dive", "hands": "sword", "strap": "rubber", "light": true, "accent": Color(0.1, 0.5, 0.85), "face": "ice",
		"extras": ["gmt"], "module": "gmt", "calibre": "KV-90", "rubies": 27, "glass_back": true},
	"volcaris": {"brand": "VOLCARIS", "shape": "cushion", "bezel": "smooth", "index": "baton", "hands": "open", "strap": "rubber", "trim": Color(0.62, 0.3, 0.16), "accent": Color(1.0, 0.36, 0.06), "finish": "lava",
		"open": true, "extras": ["open"], "calibre": "VL-7", "rubies": 28, "glass_back": true},
	"numantis": {"brand": "NUMANTIS", "bezel": "smooth", "index": "short", "hands": "breguet", "strap": "leather", "light": true, "trim": Color(0.8, 0.66, 0.4), "face": "guilloche",
		"extras": ["regulator"], "skip": [0, 6], "module": "regulator", "calibre": "NU-3", "rubies": 27, "glass_back": true},
	"regalune": {"brand": "REGALUNE", "bezel": "fluted", "index": "baton", "hands": "breguet", "strap": "leather", "trim": Color(0.92, 0.74, 0.36), "face": "plain", "finish": "crown",
		"extras": ["stars", "sun"], "skip": [6], "module": "sun", "calibre": "RG-12", "rubies": 41, "glass_back": true},
	"thaloren": {"brand": "THALOREN", "sub": "ABISMO", "note": "1000 m", "bezel": "dive", "index": "dive", "hands": "sword", "strap": "rubber", "trim": Color(0.62, 0.75, 0.78), "accent": Color(0.1, 0.75, 0.85), "face": "abyss",
		"extras": ["tide"], "skip": [6], "module": "tide", "calibre": "TH-1000", "rubies": 38, "glass_back": true},
	"draquelion": {"brand": "DRAQUELION", "shape": "octagon", "bezel": "smooth", "index": "short", "hands": "dauphine", "strap": "leather", "trim": Color(0.92, 0.74, 0.36), "face": "scales", "finish": "scales",
		"extras": ["automaton"], "skip": [5, 6, 7], "module": "automaton", "calibre": "DQ-10", "rubies": 49, "glass_back": true},
	"fenixor": {"brand": "FENIXOR", "bezel": "fluted", "index": "baton", "hands": "dauphine", "strap": "leather", "trim": Color(0.96, 0.7, 0.36), "face": "ember", "finish": "ember",
		"extras": ["carousel"], "skip": [6], "module": "carousel", "calibre": "FX-60", "rubies": 48, "glass_back": true},
	"meteoryx": {"brand": "METEORYX", "shape": "octagon", "bezel": "smooth", "index": "short", "hands": "dauphine", "strap": "rubber", "trim": Color(0.88, 0.9, 0.94), "face": "meteorite", "finish": "meteorite",
		"extras": ["sky"], "skip": [6], "module": "sky", "calibre": "MX-23", "rubies": 53, "glass_back": true},
	"iridelle": {"brand": "IRIDELLE", "shape": "flower", "bezel": "smooth", "gems": true, "index": "baton", "hands": "breguet", "strap": "leather", "light": true, "trim": Color(0.9, 0.91, 0.94), "face": "opal", "finish": "opal",
		"extras": ["equation"], "skip": [6], "module": "equation", "calibre": "IR-16", "rubies": 52, "glass_back": true},
	"umbrakar": {"brand": "UMBRAKAR", "bezel": "smooth", "index": "short", "hands": "dauphine", "strap": "leather", "trim": Color(0.98, 0.74, 0.26), "face": "eclipse", "finish": "void",
		"extras": ["eclipse"], "skip": [6], "module": "eclipse", "calibre": "UK-0", "rubies": 61, "glass_back": true},
	"aeternyx": {"brand": "AETERNYX", "bezel": "fluted", "index": "baton", "hands": "breguet", "strap": "leather", "trim": Color(0.86, 0.8, 0.98), "tourbillon": true, "face": "infinity", "finish": "infinity",
		"extras": ["perpetual", "repeater", "secular"], "skip": [3, 6, 9], "module": "secular", "calibre": "AX-400", "rubies": 77, "glass_back": true},
}

## Correa cerrada alrededor de un cojín (relojes expuestos) en vez de extendida (taller).
static var loop_strap := false
static var _tex := {}


static func style_of(def: PartDef) -> String:
	var s := String(def.id)
	for k in LOOKS:
		if s.begins_with(k + "_"):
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
	n.weight = part.def.weight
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
		PartDef.Category.HOUR_HAND, PartDef.Category.MINUTE_HAND, PartDef.Category.SECOND_HAND:
			_one_hand(n, part, style, part.def.category - PartDef.Category.HOUR_HAND)
		PartDef.Category.DIAL:
			_dial(n, part, style)
		_:
			if LOOKS[style].has("calibre"):
				CalibreBuilder.build(n, part, LOOKS[style], style)
			else:
				_movement(n, part, style)
	_apply_real_model(n, part)
	return n


## Si hay un modelo realista "pieza_<id>", sustituye al hecho con código: ocupa su mismo
## sitio y tamaño, y mantiene las colisiones, el resaltado y el tono de suciedad.
static func _apply_real_model(n: PartNode, part: PartInstance) -> void:
	if not ModelLibrary.has("pieza_" + String(part.def.id)):
		return
	var box := ModelLibrary.bounds(n, Transform3D.IDENTITY)
	var m := ModelLibrary.instance("pieza_" + String(part.def.id), box.size)
	if m == null:
		return
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.visible = false
	n.materials.clear()
	var dirt_k := clampf(part.condition.dirt / 100.0, 0.0, 1.0) * 0.55
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(i)
			if not src is StandardMaterial3D:
				continue
			var mat: StandardMaterial3D = src.duplicate()
			mat.albedo_color = mat.albedo_color.lerp(DIRT_COLOR, dirt_k)
			mat.roughness = clampf(mat.roughness + dirt_k * 0.5, 0.0, 1.0)
			mi.set_surface_override_material(i, mat)
			n.materials.append(mat)
	m.position = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	n.add_child(m)


# --- Piezas -----------------------------------------------------------------

static func _case(n: PartNode, part: PartInstance, style: String) -> void:
	var look: Dictionary = LOOKS[style]
	var shape: String = look.get("shape", "")
	var st := _st()
	# Carrura torneada: flanco cepillado algo abombado, con chaflanes pulidos arriba y abajo.
	_turned(st, shape, _v2([0.0168, -0.005, 0.0183, -0.005, 0.0194, -0.0043, 0.0200, -0.0034, 0.0203, -0.0018,
		0.0204, 0.0, 0.0203, 0.0018, 0.0201, 0.0034, 0.0196, 0.0044, 0.0188, 0.005, 0.0168, 0.005, 0.0168, -0.005]))
	# Asas: nacen del flanco y caen curvadas hacia la muñeca, con el canto exterior biselado.
	var lug := PackedVector2Array()
	for p in _bezier(Vector2(0.0040, 0.0150), Vector2(0.0036, 0.0222), Vector2(-0.0030, 0.0254), 9):
		lug.append(p)
	for p in _bezier(Vector2(-0.0048, 0.0252), Vector2(-0.0056, 0.0236), Vector2(-0.0046, 0.0205), 5):
		lug.append(p)
	lug.append(Vector2(-0.0042, 0.0150))
	var w := 0.0031 if look["bezel"] in ["dive", "tachy", "gmt"] else 0.0024
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var b := Basis(Vector3(0, 1, 0), Vector3(sx, 0, 0), Vector3(0, 0, sz))
			_bevel(st, lug, w, 0.0007, Transform3D(b, Vector3(sx * 0.0101, 0, 0)))
	# Protectores de corona.
	if look["bezel"] == "dive":
		for sz in [-1.0, 1.0]:
			var g := PackedVector2Array([Vector2(0.0190, 0.0033 * sz)])
			for p in _bezier(Vector2(0.0222, 0.0034 * sz), Vector2(0.0236, 0.0050 * sz), Vector2(0.0212, 0.0074 * sz), 6):
				g.append(p)
			g.append(Vector2(0.0188, 0.0088 * sz))
			_bevel(st, g, 0.0028, 0.0008, _xf(Vector3(0, -0.0001, 0)))
			_bevel(st, g, 0.0028, 0.0008, Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(0, 0.0001, 0)))
	var steel := material_for(part.def, part.condition)
	_grain(steel, "brushed", 260.0, 0.25)
	var finish: String = look.get("finish", "")
	n.add_mesh(Finishes.dress(st, steel, finish), steel)
	# Filo pulido entre la carrura y las asas, y pasadores de la correa.
	var shine := _st()
	_turned(shine, shape, _v2([0.0196, 0.0044, 0.0199, 0.0043, 0.0193, 0.0051, 0.0188, 0.0051]))
	n.add_mesh(shine.commit(), material_for(part.def, part.condition, look["trim"] if finish in ["void", "lava", "scales", "ember", "infinity"] else null, 1.0, 0.08))
	var bars := _st()
	for sz in [-1.0, 1.0]:
		_cyl(bars, 0.0006, 0.0202, _xf(Vector3(0, -0.0024, 0.0226 * sz), Vector3(0, 0, PI / 2)), 12)
	n.add_mesh(bars.commit(), material_for(part.def, part.condition, DARK_STEEL, 1.0, 0.4))
	if look.get("extras", []).has("repeater"):
		# Palanca de la repetición, en el flanco izquierdo.
		var slide := _st()
		var side := Transform3D(Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), Vector3(-0.0200, 0, 0.0014))
		_bevel(slide, _v2([-0.0052, -0.0011, 0.0052, -0.0011, 0.0052, 0.0011, -0.0052, 0.0011]), 0.0007, 0.0003, side)
		_bevel(slide, _v2([-0.0046, -0.0016, -0.0018, -0.0016, -0.0018, 0.0016, -0.0046, 0.0016]), 0.0019, 0.0005, side)
		n.add_mesh(slide.commit(), material_for(part.def, part.condition, look["trim"], 1.0, 0.12))
	if look.get("chrono", false):
		# Pulsadores del cronógrafo, a los lados de la corona.
		var push := _st()
		for sz in [-1.0, 1.0]:
			var a: float = deg_to_rad(27.0) * sz
			var xf := Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -PI / 2), Vector3(cos(a) * 0.0213, 0, sin(a) * 0.0213))
			_cyl(push, 0.0009, 0.0030, xf, 20)
			_lathe(push, _v2([0.0, 0.0010, 0.0017, 0.0010, 0.0019, 0.0013, 0.0019, 0.0025, 0.0016, 0.0029, 0.0, 0.0030]), 28, xf)
		n.add_mesh(push.commit(), material_for(part.def, part.condition, null, 1.0, 0.12))


static func _bezel(n: PartNode, part: PartInstance, style: String) -> void:
	var kind: String = LOOKS[style]["bezel"]
	var shape: String = LOOKS[style].get("shape", "")
	n.add_ring_collider(0.0168, {"square": 0.0245, "cushion": 0.0225, "octagon": 0.0220}.get(shape, 0.0212), 0.0035)
	if shape != "" or LOOKS[style].get("gems", false):
		_shaped_bezel(n, part, shape)
		return
	if AiPart.has("bisel_" + style):  # grabado, de Triverse
		var ai := "bisel_" + style
		n.add_mesh(AiPart.ring(ai, 0.0179, 0.0211, -0.0012, 0.0031), AiPart.material(ai, part, 0.2))
		# El modelo tiene los bordes poligonales: un aro pulido por dentro y otro por fuera los dejan redondos.
		var clean := _st()
		_rim(clean, _v2([0.0166, -0.0010, 0.0166, 0.0014, 0.0168, 0.0019, 0.0172, 0.0021, 0.0178, 0.0021, 0.0181, 0.0018, 0.0182, 0.0010]), 96)
		_lathe(clean, _v2([0.0200, -0.0012, 0.0211, -0.0012, 0.0214, -0.0009, 0.0214, 0.0002, 0.0212, 0.0006, 0.0204, 0.0008]), 96)
		n.add_mesh(clean.commit(), material_for(part.def, part.condition, null, 1.0, 0.12))
		return
	var look_finish: String = LOOKS[style].get("finish", "")
	if kind == "smooth" or kind == "fluted":
		var sm := _st()
		if kind == "smooth":
			# Bisel pulido: caída suave hacia fuera y un filo vivo junto al cristal.
			_lathe(sm, _v2([0.0170, -0.0012, 0.0206, -0.0012, 0.0210, -0.0008, 0.0211, -0.0001, 0.0208, 0.0006,
				0.0201, 0.0012, 0.0190, 0.0016, 0.0179, 0.0018, 0.0174, 0.0018, 0.0170, 0.0013, 0.0170, -0.0012]), 96)
		else:
			_lathe(sm, _v2([0.0170, -0.0012, 0.0205, -0.0012, 0.0207, -0.0006, 0.0204, 0.0001,
				0.0181, 0.0015, 0.0176, 0.0019, 0.0172, 0.0018, 0.0170, 0.0013, 0.0170, -0.0012]), 96)
			# Estriado: un anillo de dientes en V que atrapan la luz.
			var teeth := 84 if look_finish != "crown" else 0
			for i in teeth:
				var a := TAU * i / teeth
				var da := PI / teeth
				var o0 := Vector3(cos(a - da) * 0.0206, 0.0, sin(a - da) * 0.0206)
				var o1 := Vector3(cos(a + da) * 0.0206, 0.0, sin(a + da) * 0.0206)
				var om := Vector3(cos(a) * 0.0211, 0.0004, sin(a) * 0.0211)
				var i0 := Vector3(cos(a - da) * 0.0181, 0.0014, sin(a - da) * 0.0181)
				var i1 := Vector3(cos(a + da) * 0.0181, 0.0014, sin(a + da) * 0.0181)
				var im := Vector3(cos(a) * 0.0181, 0.0019, sin(a) * 0.0181)
				_quad(sm, o0, om, im, i0)
				_quad(sm, om, o1, i1, im)
		if look_finish == "crown":
			_crown_points(n, part)
		var metal := material_for(part.def, part.condition, null, -1.0, minf(part.def.proto_roughness, 0.16) if style != "field" else -1.0)
		n.add_mesh(Finishes.dress(sm, metal, look_finish), metal)
		return
	var steel := material_for(part.def, part.condition, STEEL if look_finish != "bronze" else LOOKS[style]["trim"], 1.0, 0.16)
	var ring := _st()
	_lathe(ring, _v2([0.0170, -0.0012, 0.0208, -0.0012, 0.0211, -0.0009, 0.0211, 0.0009, 0.0208, 0.0014, 0.0204, 0.0017,
		0.0201, 0.0017, 0.0201, 0.0010, 0.0170, 0.0010, 0.0170, -0.0012]), 96)
	if kind == "dive" or kind == "gmt":
		# Canto dentado para agarrarlo con los dedos.
		for i in 90:
			var a := TAU * i / 90.0
			_bevel(ring, _v2([-0.00042, -0.0009, 0.00042, -0.0009, 0.00042, 0.0008, -0.00042, 0.0008]), 0.0007, 0.0003,
				Transform3D(Basis(Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), Vector3(0, 1, 0)), Vector3(cos(a) * 0.0208, 0, sin(a) * 0.0208)))
	n.add_mesh(Finishes.dress(ring, steel, look_finish), steel)
	# Inserto de color (cerámica brillante) con la escala.
	var ins := _st()
	_lathe(ins, _v2([0.0172, 0.0010, 0.0201, 0.0010, 0.0201, 0.00155, 0.0187, 0.00155, 0.0174, 0.00125, 0.0172, 0.0010]), 96)
	n.add_mesh(ins.commit(), material_for(part.def, part.condition, null, 0.05, 0.12))
	if kind == "gmt":  # la mitad de abajo, de día, en otro color
		var day := _st()
		_band(day, 0.0187, 0.0201, 0.00157, PI / 2, PI * 1.5)
		_band(day, 0.0174, 0.0187, 0.00127, PI / 2, PI * 1.5, Vector2.ZERO, 0.00157)
		n.add_mesh(day.commit(), material_for(part.def, part.condition, LOOKS[style]["accent"], 0.05, 0.14))
	# Aro pulido entre el inserto y el cristal.
	var lip := _st()
	_lathe(lip, _v2([0.0170, 0.0010, 0.0175, 0.0012, 0.0174, 0.0016, 0.0171, 0.0017, 0.0170, 0.0010]), 96)
	n.add_mesh(lip.commit(), steel)
	var marks := _st()
	if kind == "tachy":
		for v in [60, 70, 80, 90, 100, 120, 150, 200, 300]:
			var a: float = TAU * 60.0 / v
			_label(n, str(v), _polar(0.0190, a, 0.00162), _flat_basis(a), 0.0010, PRINT_WHITE, true)
			_box(marks, Vector3(0.00025, 0.00008, 0.0007), Transform3D(Basis(Vector3.UP, -a), _polar(0.0178, a, 0.00142)))
		_label(n, "TAQUÍMETRO", _polar(0.0190, 0.18, 0.00162), _flat_basis(0.18), 0.0006, PRINT_WHITE, false)
		n.add_mesh(marks.commit(), material_for(part.def, part.condition, PRINT_WHITE, 0.0, 0.45))
		return
	if kind == "gmt" or kind == "cities":
		const CITIES := ["LON", "PAR", "CAI", "MOS", "DXB", "KHI", "DAC", "BKK", "HKG", "TYO", "SYD", "NOU",
			"AKL", "MID", "HNL", "ANC", "LAX", "DEN", "MEX", "NYC", "CCS", "BUE", "RIO", "AZO"]
		for i in 24:
			var a := TAU * i / 24.0
			if kind == "cities":
				_label(n, CITIES[i], _polar(0.0190, a, 0.00164), _flat_basis(a), 0.00115, PRINT_WHITE, true)
			elif i % 2 == 0 and i > 0:
				_label(n, str(i), _polar(0.0188, a, 0.00166), _flat_basis(a), 0.0015, PRINT_WHITE, true)
			elif i > 0:
				_box(marks, Vector3(0.0004, 0.00008, 0.0010), Transform3D(Basis(Vector3.UP, -a), _polar(0.0190, a, 0.00162)))
		if kind == "gmt":
			_extrude(marks, _v2([-0.0013, -0.0199, 0.0013, -0.0199, 0.0, -0.0179]), 0.00012, _xf(Vector3(0, 0.00152, 0)))
			n.add_mesh(marks.commit(), material_for(part.def, part.condition, PRINT_WHITE, 0.0, 0.45))
		return
	for i in range(1, 60):
		var a := TAU * i / 60.0
		var len := 0.0
		var wid := 0.0
		if i % 10 == 0:
			_label(n, str(i), _polar(0.0187, a, 0.00164), _flat_basis(a), 0.0016, PRINT_WHITE, true)
			continue
		elif i % 5 == 0:
			len = 0.0019
			wid = 0.00055
		elif i < 15:
			len = 0.0010
			wid = 0.00026
		else:
			continue
		_box(marks, Vector3(wid, 0.00008, len), Transform3D(Basis(Vector3.UP, -a), _polar(0.0197 - len / 2.0, a, 0.00156)))
	# Triángulo del cero, con su punto luminiscente.
	_extrude(marks, _v2([-0.0014, -0.0199, 0.0014, -0.0199, 0.0, -0.0177]), 0.00012, _xf(Vector3(0, 0.00150, 0)))
	n.add_mesh(marks.commit(), material_for(part.def, part.condition, PRINT_WHITE, 0.0, 0.45))
	var pip := _st()
	_lathe(pip, _v2([0.0, 0.0001, 0.0006, 0.0001, 0.0005, 0.0003, 0.0, 0.0004]), 18, _xf(Vector3(0, 0.0015, -0.0192)))
	n.add_mesh(pip.commit(), material_for(part.def, part.condition, LUME, 0.0, 0.55))


static func _crystal(n: PartNode, part: PartInstance) -> void:
	# Zafiro algo abombado, con el canto biselado (el bisel recoge un hilo de luz).
	var st := _st()
	_lathe(st, _v2([0.0172, 0.0004, 0.0164, 0.0013, 0.0125, 0.0019, 0.0065, 0.0023, 0.0, 0.0024]), 72)
	n.add_mesh(st.commit(), material_for(part.def, part.condition))
	var edge := _st()
	_lathe(edge, _v2([0.0172, -0.0008, 0.0172, 0.0004, 0.0164, 0.0013]), 72)
	var m := material_for(part.def, part.condition)
	m.albedo_color = Color(0.7, 0.8, 0.88, clampf(m.albedo_color.a + 0.12, 0.0, 1.0))
	n.add_mesh(edge.commit(), m)
	n.add_cylinder_collider(0.0172, 0.003, Vector3(0, 0.0008, 0))


static func _crown(n: PartNode, part: PartInstance, style: String) -> void:
	var look: Dictionary = LOOKS[style]
	var fine: bool = look["bezel"] in ["smooth", "fluted"]
	var k := 0.82 if fine else 1.0
	var axis := Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3.ZERO)  # eje de la corona = +X
	var st := _st()
	_lathe(st, _v2([0.0, -0.0016, 0.0021 * k, -0.0016, 0.0026 * k, -0.0012, 0.0026 * k, 0.0016,
		0.0024 * k, 0.0022, 0.0019 * k, 0.0026, 0.0012 * k, 0.0028, 0.0, 0.0029]), 48, axis)
	# Estrías: dientes biselados alrededor.
	var grooves := 24 if fine else 30
	for i in grooves:
		var a := TAU * i / grooves
		var hw := PI * 0.0027 * k / grooves * 0.72
		_bevel(st, _v2([-hw, -0.0011, hw, -0.0011, hw, 0.0014, -hw, 0.0014]), 0.0005 * k, 0.0002, axis * Transform3D(
			Basis(Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), Vector3(0, 1, 0)), Vector3(cos(a), 0, sin(a)) * 0.0025 * k))
	_cyl(st, 0.0011, 0.0016, axis * _xf(Vector3(0, -0.0022, 0)), 20)  # tubo
	if not look.has("calibre"):
		_cyl(st, 0.0005, 0.004, axis * _xf(Vector3(0, -0.0045, 0)), 12)  # tija (en los demás es una pieza aparte)
	var metal := material_for(part.def, part.condition, null, -1.0, minf(part.def.proto_roughness, 0.2))
	n.add_mesh(Finishes.dress(st, metal, look.get("finish", "")), metal)
	if style in ["lumea", "solenne", "mareva", "casteline"]:
		# Cabujón de zafiro en la punta.
		var gem := _st()
		_lathe(gem, _v2([0.0013, 0.0027, 0.0011, 0.0033, 0.0006, 0.0037, 0.0, 0.0038]), 24, axis)
		n.add_mesh(gem.commit(), material_for(part.def, part.condition, {"lumea": Color(0.75, 0.2, 0.35), "casteline": Color(0.95, 0.92, 0.93)}.get(style, Color(0.08, 0.13, 0.5)), 0.0, 0.05))
	else:
		# El emblema de la casa, en relieve.
		var logo := _st()
		for p in BrandLogo.scaled(style, 0.0013 * k):
			_bevel(logo, p, 0.0002, 0.00006, axis * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.00280, 0)))
		n.add_mesh(logo.commit(), material_for(part.def, part.condition, look.get("trim", STEEL), 1.0, 0.1))
	n.add_cylinder_collider(0.0032, 0.005, Vector3(0.0005, 0, 0), Vector3(0, 0, PI / 2))


static func _caseback(n: PartNode, part: PartInstance, style: String) -> void:
	var look: Dictionary = LOOKS[style]
	if look.get("glass_back", false):
		_glass_back(n, part, look, style)
		return
	var st := _st()
	_turned(st, look.get("shape", ""), _v2([0.0, -0.0014, 0.0140, -0.0014, 0.0150, -0.0013, 0.0158, -0.0010, 0.0185, -0.0008, 0.0193, -0.0005,
		0.0195, 0.0, 0.0195, 0.0007, 0.0, 0.0007]))
	var mat := material_for(part.def, part.condition)
	_grain(mat, "brushed", 200.0, 0.2)
	n.add_mesh(st.commit(), mat)
	# Medallón: dos aros pulidos en relieve alrededor del texto.
	var rings := _st()
	for r: float in [0.0124, 0.0076]:
		_lathe(rings, _v2([r, -0.0013, r + 0.0001, -0.00155, r + 0.0004, -0.00155, r + 0.0005, -0.0013]), 80)
	n.add_mesh(rings.commit(), material_for(part.def, part.condition, null, 1.0, 0.1))
	if look["bezel"] != "smooth" or style == "field":
		# Muescas para la llave de fondo.
		var notch := _st()
		for i in 6:
			var a := TAU * i / 6.0
			_box(notch, Vector3(0.0028, 0.00025, 0.0016), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.0177, -0.00092, sin(a) * 0.0177)))
		n.add_mesh(notch.commit(), material_for(part.def, part.condition, Color(0.16, 0.16, 0.18), 0.6, 0.6))
	var down := _down_basis()
	var ink := Color(0.2, 0.21, 0.23)
	_label(n, look["brand"], Vector3(0, -0.00146, 0.0026), down, 0.0019, ink, true)
	var logo := _st()
	for p in BrandLogo.scaled(style, 0.0030):
		_bevel(logo, p, 0.00016, 0.00006, Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(0, -0.0014, -0.0020)))
	n.add_mesh(logo.commit(), material_for(part.def, part.condition, look.get("trim", STEEL), 1.0, 0.1))
	# Texto grabado en círculo, entre los dos aros.
	var stuff := "BRONCE MACIZO" if look.get("finish", "") == "bronze" else "ACERO INOXIDABLE"
	var info := "%s · %s · Nº 4%05d · " % [stuff, look.get("note", "300 m"), hash(part.def.id) % 100000] if look["bezel"] == "dive" \
		else "%s · Nº 4%05d · HECHO A MANO · " % [stuff, hash(part.def.id) % 100000]
	for i in info.length():
		if info[i] == " ":
			continue
		var a := TAU * i / info.length()
		# (visto desde abajo el sentido se invierte)
		var out := Vector3(-sin(a), 0, -cos(a))
		var right := Vector3(-cos(a), 0, sin(a))
		_label(n, info[i], out * 0.0101 + Vector3(0, -0.00146, 0), Basis(right, out, Vector3(0, -1, 0)), 0.0013, ink, true)
	n.add_cylinder_collider(0.0195, 0.0016)


## Fondo de cristal: se ve el movimiento, y en el aro van la marca y la función.
static func _glass_back(n: PartNode, part: PartInstance, look: Dictionary, style: String) -> void:
	var ring := _st()
	_turned(ring, look.get("shape", ""), _v2([0.0175, -0.00130, 0.0175, -0.0014, 0.0178, -0.0014, 0.0186, -0.0008, 0.0193, -0.0005,
		0.0195, 0.0, 0.0195, 0.0007, 0.0150, 0.0007, 0.0150, -0.0012]))
	var mat := material_for(part.def, part.condition)
	_grain(mat, "brushed", 200.0, 0.2)
	n.add_mesh(Finishes.dress(ring, mat, look.get("finish", "")), mat)
	if look.get("finish", "") == "silver":  # contraste de platero: la ley y una luna, en un óvalo
		var stamp := _st()
		for x: float in [-0.00095, 0.00095]:
			_lathe(stamp, _v2([0.00078, 0.0, 0.00078, 0.00010, 0.00066, 0.00010, 0.00066, 0.0]), 20, _down_at(Vector3(x, -0.00138, 0.0181)))
		n.add_mesh(stamp.commit(), material_for(part.def, part.condition, DARK_STEEL, 0.6, 0.5))
		_label(n, "925", Vector3(0.00095, -0.00142, 0.0181), _down_basis(), 0.0006, Color(0.12, 0.12, 0.14), true)
		_label(n, "AG", Vector3(-0.00095, -0.00142, 0.0181), _down_basis(), 0.0006, Color(0.12, 0.12, 0.14), true)
	# Canal de esmalte oscuro: las letras claras se leen igual en acero, en oro o en negro.
	var band := _st()
	_lathe(band, _v2([0.0150, -0.00132, 0.0176, -0.00132]), 80)
	n.add_mesh(band.commit(), material_for(part.def, part.condition, Color(0.035, 0.04, 0.055), 0.0, 0.38))
	var lip := _st()
	_lathe(lip, _v2([0.0148, -0.0012, 0.0149, -0.00150, 0.0153, -0.00150, 0.0154, -0.0013]), 80)
	n.add_mesh(lip.commit(), material_for(part.def, part.condition, look.get("trim", STEEL), 1.0, 0.1))
	var glass := _st()
	_lathe(glass, _v2([0.0, -0.0013, 0.0150, -0.0011]), 64)
	n.add_mesh(glass.commit(), material_for(part.def, part.condition, Color(0.85, 0.92, 1, 0.06), 0.0, 0.05))
	var kind: String = look["extras"][-1]
	var info := "%s · %s · Nº %04d · " % [look["brand"], String(Complications.NAMES[kind][0]).to_upper(), hash(style) % 10000]
	for i in info.length():
		if info[i] == " ":
			continue
		var a := TAU * i / info.length()
		var out := Vector3(-sin(a), 0, -cos(a))
		_label(n, info[i], out * 0.0164 + Vector3(0, -0.00139, 0), Basis(Vector3(-cos(a), 0, sin(a)), out, Vector3(0, -1, 0)), 0.0016, Color(0.97, 0.9, 0.74), true)
	n.add_cylinder_collider(0.0195, 0.0016)


static func _dial(n: PartNode, part: PartInstance, style: String) -> void:
	var look: Dictionary = LOOKS[style]
	var top := 0.0003
	var light_dial: bool = look.get("light", false)
	var trim: Color = look.get("trim", STEEL)
	var open: bool = look.get("open", false)
	var extras: Array = look.get("extras", [])
	var holes := Complications.windows(extras)
	var pieces := _pierced(0.0168, holes) if not holes.is_empty() else []
	var st := _st()
	if open:
		# Esqueleto: solo el aro de las horas y un puente arriba para la marca.
		_lathe(st, _v2([0.0117, -0.0002, 0.0168, -0.0002, 0.0168, top, 0.0120, top, 0.0117, top - 0.0002, 0.0117, -0.0002]), 80)
		var plaque := PackedVector2Array()
		for i in 17:
			plaque.append(Vector2.from_angle(deg_to_rad(lerpf(-151.0, -29.0, i / 16.0))) * 0.0121)
		_bevel(st, plaque, 0.0004, 0.00015, _xf(Vector3(0, top - 0.0004, 0)))
	elif holes.is_empty():
		_cyl(st, 0.0168, 0.0005, _xf(Vector3(0, -0.00005, 0)), 72)
	for p: PackedVector2Array in pieces:  # con ventanas de verdad: detrás gira un disco
		_extrude(st, p, 0.00058, _xf(Vector3(0, -0.0003, 0)))
	n.add_mesh(st.commit(), material_for(part.def, part.condition, null, 0.35 if open else 0.0, 0.5))
	# Cara de la esfera con acabado de rayos de sol (mate en el aviador).
	var paint: String = look.get("face", "sun")
	var pearl: bool = paint in ["pearl", "opal"]
	var face: ArrayMesh = _disc(0.0168, top, 72) if pieces.is_empty() else _face_of(pieces, 0.0168, top)
	if pearl:
		face = _wavy_disc(0.0168, top)
	var fm := material_for(part.def, part.condition, Color.WHITE if paint in Finishes.WHITE else null, 0.0 if style in ["field", "dress"] else 0.35, 0.55 if style == "field" else (0.2 if pearl else 0.32))
	if style != "field" and paint != "plain":
		fm.albedo_texture = Finishes.texture(paint) if paint in Finishes.FACES else _texture(paint)
	if not open:
		n.add_mesh(face, fm)
	# Realce: el anillo inclinado que baja del cristal a la esfera.
	var reh := _st()
	_lathe(reh, _v2([0.0168, top, 0.0168, 0.0011, 0.0166, 0.0011, 0.0159, top + 0.00002]), 96)
	n.add_mesh(reh.commit(), material_for(part.def, part.condition, trim if light_dial else (part.def.proto_color as Color).lightened(0.06), 0.9 if light_dial else 0.2, 0.25))
	var print_col := Color(0.12, 0.12, 0.13) if light_dial else PRINT_WHITE
	var printed := material_for(part.def, part.condition, print_col, 0.0, 0.5)
	# Minutero exterior impreso.
	var track := _st()
	for i in 60:
		if i % 5 == 0 and look["index"] != "arabic":
			continue
		var a := TAU * i / 60.0
		var len := 0.0014 if i % 5 == 0 else 0.0008
		_box(track, Vector3(0.00016 if i % 5 else 0.0004, 0.00004, len), Transform3D(Basis(Vector3.UP, -a), _polar(0.0157 - len / 2.0, a, top + 0.00002)))
	var skip: Array = look.get("skip", []).duplicate()  # horas cuyo índice ocupa otra cosa (fecha, subesferas, tourbillon)
	if look.get("date", false):
		skip.append(3)
	if look.get("chrono", false):
		skip.append_array([3, 6, 9])
	if look.get("tourbillon", false):
		skip.append(6)
	if extras.has("twin") or extras.has("secular"):
		skip.append(0)
	match look["index"]:
		"dive":
			_diver_indices(n, part, top, skip)
		"baton":
			var idx := _st()
			for i in 12:
				if skip.has(i):
					continue
				var a := TAU * i / 12.0
				for off in ([-0.0007, 0.0007] if i == 0 else [0.0]):
					var p: Vector3 = _polar(0.0128, a, top) + Vector3(cos(a), 0, sin(a)) * off
					var hw := 0.00045 if i % 3 else 0.00055
					_bevel(idx, _v2([-hw, -0.0021, hw, -0.0021, hw * 0.7, 0.0021, -hw * 0.7, 0.0021]), 0.0004, 0.0003,
						Transform3D(Basis(Vector3.UP, -a), p))
			n.add_mesh(idx.commit(), material_for(part.def, part.condition, trim, 1.0, 0.12))
		"roman":
			var nums := ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
			for i in 12:
				if skip.has(i):
					continue
				var a := TAU * i / 12.0
				_label(n, nums[i], _polar(0.0123, a, top + 0.00004), _flat_basis(a), 0.0030, Color(0.1, 0.1, 0.14) if light_dial else trim.lightened(0.2), true, true)
			var circ := _st()
			for r: float in [0.0101, 0.0148]:
				_rim(circ, _v2([r, top, r, top + 0.00005, r + 0.00012, top + 0.00005, r + 0.00012, top]), 96)
			n.add_mesh(circ.commit(), printed)
		"short":
			var idx := _st()
			for i in 12:
				if skip.has(i):
					continue
				var hw := 0.0005 if i % 3 == 0 else 0.00035
				_bevel(idx, _v2([-hw, -0.0157, hw, -0.0157, hw, -0.0142, -hw, -0.0142]), 0.0004, 0.0002, Transform3D(Basis(Vector3.UP, -TAU * i / 12.0), Vector3(0, top, 0)))
			n.add_mesh(idx.commit(), material_for(part.def, part.condition, trim, 1.0, 0.12))
		"arabic":
			for h in range(1, 13):
				var a := TAU * h / 12.0
				var big := h % 3 == 0
				_label(n, str(h), _polar(0.0122 if not big else 0.0118, a, top + 0.00004), _flat_basis(0.0), 0.0031 if big else 0.0025, print_col if light_dial else Color(0.93, 0.9, 0.78), true)
			# Triángulo y puntos luminiscentes junto al minutero.
			var lum := _st()
			for h in 12:
				var a := TAU * h / 12.0
				_cyl(lum, 0.00035, 0.00008, _xf(_polar(0.0147, a, top + 0.00004)), 12)
			n.add_mesh(lum.commit(), material_for(part.def, part.condition, LUME, 0.0, 0.55))
	if look.get("date", false):
		var fr := _st()
		_bevel(fr, _v2([0.0106, -0.0016, 0.0146, -0.0016, 0.0146, 0.0016, 0.0106, 0.0016]), 0.0003, 0.00015, _xf(Vector3(0, top, 0)))
		n.add_mesh(fr.commit(), material_for(part.def, part.condition, trim, 1.0, 0.15))
		var pl := _st()
		_box(pl, Vector3(0.0033, 0.0001, 0.0025), _xf(Vector3(0.0126, top + 0.0003, 0)))
		n.add_mesh(pl.commit(), material_for(part.def, part.condition, Color(0.95, 0.95, 0.93), 0.0, 0.5))
		_label(n, "22", Vector3(0.0126, top + 0.00037, 0), _flat_basis(0.0), 0.0019, Color(0.05, 0.05, 0.06), true)
		WatchHands.show_date(n.get_child(-1), "dia")
	if look.get("chrono", false):
		_subdials(n, part, top, trim, look)
	if look.get("tourbillon", false):
		_tourbillon(n, part, top, look, -1.0 if extras.has("secular") else 1.0)  # abajo está la luna
	# Marca: emblema aplicado y textos.
	var serif: bool = look["index"] in ["roman"] or style in ["dress", "lumea", "mareva"]
	var by := -0.0070 if look["index"] != "roman" else -0.0062
	var logo_at := Vector2(0, by - (0.0019 if look["index"] == "arabic" else 0.0021))
	if extras.has("jump"):  # arriba está la ventana de la hora
		by = 0.0082
		logo_at = Vector2(0, 0.0058)
	elif extras.has("orbit"):  # el centro es del sistema solar: la marca va en arco, por fuera
		logo_at = Vector2(0, 0.0123)
	elif extras.has("twin"):  # entre los dos tourbillons
		logo_at = Vector2(-0.0076, 0)
	elif extras.has("regulator"):  # entre las dos subesferas
		logo_at = Vector2(-0.0086, 0)
	elif extras.has("secular"):  # la marca va sobre el tourbillon
		by = -0.0144
		logo_at = Vector2(0, 0.0020)
	if extras.has("orbit"):
		var name: String = look["brand"]
		for i in name.length():
			var a := (i - (name.length() - 1) / 2.0) * 0.155
			_label(n, name[i], _polar(0.0122, a, top + 0.00004), _flat_basis(a), 0.0016, print_col, true)
	elif extras.has("twin") or extras.has("regulator"):
		_label(n, look["brand"], Vector3(0.0072 if extras.has("twin") else 0.0086, top + 0.00004, 0), _flat_basis(0.0), 0.0010, print_col, true)
	else:
		_label(n, look["brand"], Vector3(0, top + 0.00004, by), _flat_basis(0.0), 0.0009 if extras.has("secular") else (0.0016 if look["index"] != "arabic" else 0.0012), print_col, true, serif)
	var logo := _st()
	var lr: float = {"roman": 0.0010, "arabic": 0.0010}.get(look["index"], 0.0012)
	if extras.has("flyback") or extras.has("secular"):
		lr = 0.0009
	var low := extras.has("tide")  # con algo a las 6, los textos chicos suben
	for p in BrandLogo.scaled(style, lr, logo_at):
		_bevel(logo, p, 0.0002, 0.00005, _xf(Vector3(0, top, 0)))
	n.add_mesh(logo.commit(), material_for(part.def, part.condition, trim, 1.0, 0.12))
	Complications.dial(n, part, look, top, trim, print_col)
	if look.has("sub") and not look.get("tourbillon", false) and not look.get("chrono", false):
		_label(n, look["sub"], Vector3(0, top + 0.00004, -0.0049 if low else 0.0062), _flat_basis(0.0), 0.0008, print_col, false)
	if look.has("note"):
		_label(n, look["note"], Vector3(0, top + 0.00004, -0.0037 if low else 0.0077), _flat_basis(0.0), 0.0009, Color(0.88, 0.3, 0.2), false)
	n.add_mesh(track.commit(), printed)
	n.add_cylinder_collider(0.0168, 0.0008)


## Tres contadores hundidos del cronógrafo, con su escala y su agujita.
static func _subdials(n: PartNode, part: PartInstance, top: float, trim: Color, look: Dictionary) -> void:
	var rim := _st()
	var ticks := _st()
	var plate := _st()
	var hand := _st()
	var turn := 0
	for c in [Vector3(0.0083, 0, 0), Vector3(0, 0, 0.0083), Vector3(-0.0083, 0, 0)]:
		_cyl(plate, 0.0038, 0.00004, _xf(c + Vector3(0, top + 0.00002, 0)), 40)
		_rim(rim, _v2([0.0037, top, 0.0037, top + 0.00022, 0.0039, top + 0.00026, 0.0041, top]), 48, _xf(c))
		for i in 12:
			var a := TAU * i / 12.0
			var len := 0.0009 if i % 3 == 0 else 0.0005
			_box(ticks, Vector3(0.00014, 0.00004, len), Transform3D(Basis(Vector3.UP, -a), c + _polar(0.0035 - len / 2.0, a, top + 0.00006)))
		var ha: float = [0.9, 2.6, 5.1][turn]
		if look.has("plates"):  # cronógrafo de los que se prueban en el banco: agujas sueltas
			if turn == 0:
				n.set_meta("agujas", [])
			var one := _st()
			_hand_facet(one, _v2([0.00024, 0.0010, 0.00024, -0.0027, 0.0, -0.0032, -0.00024, -0.0027, -0.00024, 0.0010]), 0.0, 0.0001, 0.00014)
			_cyl(one, 0.00045, 0.0003, _xf(Vector3(0, 0.0002, 0)), 14)
			n.get_meta("agujas").append([n.add_mesh(one.commit(), material_for(part.def, part.condition, Color(0.88, 0.16, 0.08), 0.2, 0.35), c + Vector3(0, top, 0)),
				[WatchHands.CHRONO, WatchHands.CHRONO, WatchHands.FOURTH][turn], 0.0])
			turn += 1
			continue
		_hand_facet(hand, _v2([0.00022, 0.0009, 0.00022, -0.0029, 0.0, -0.0032, -0.00022, -0.0029, -0.00022, 0.0009]), ha, top + 0.0001, 0.00012, c)
		_cyl(hand, 0.0004, 0.0002, _xf(c + Vector3(0, top + 0.00018, 0)), 14)
		turn += 1
	n.add_mesh(plate.commit(), material_for(part.def, part.condition, look.get("plates", Color(0.82, 0.83, 0.85)), 0.3, 0.4))
	n.add_mesh(rim.commit(), material_for(part.def, part.condition, trim, 1.0, 0.15))
	n.add_mesh(ticks.commit(), material_for(part.def, part.condition, PRINT_WHITE if look.has("plates") else Color(0.1, 0.1, 0.12), 0.0, 0.5))
	if not look.has("plates"):
		n.add_mesh(hand.commit(), material_for(part.def, part.condition, Color(0.75, 0.14, 0.1), 0.2, 0.35))


## Tourbillon a las 6: abertura con marco, y la jaula con el volante, que da una vuelta por minuto.
## `side` -1: el segundo, a las 12, que gira al revés.
static func _tourbillon(n: PartNode, part: PartInstance, top: float, look: Dictionary, side := 1.0) -> void:
	var c := Vector3(0, top, 0.0082 * side)
	var twin: bool = look.get("extras", []).has("twin")
	var spin: int = 2 if not twin else (WatchHands.CAGE if side > 0.0 else WatchHands.CAGE_BACK)
	var hole := _st()
	_cyl(hole, 0.0049, 0.00004, _xf(c + Vector3(0, 0.00002, 0)), 48)
	n.add_mesh(hole.commit(), material_for(part.def, part.condition, Color(0.03, 0.03, 0.05), 0.6, 0.35))
	var rim := _st()
	_rim(rim, _v2([0.0048, 0.0, 0.0048, 0.0003, 0.0050, 0.0004, 0.0054, 0.0003, 0.0056, 0.0]), 64, _xf(c))
	n.add_mesh(rim.commit(), material_for(part.def, part.condition, look["trim"] if twin else GOLD, 1.0, 0.12))
	if style_of(part.def) == "orsavel" and AiPart.has("jaula"):
		var cage := n.add_mesh(AiPart.disc("jaula", 0.0047, 0.0001, 0.0007), AiPart.material("jaula", part), c)
		var axis := _st()
		_lathe(axis, _v2([0.0005, 0.0008, 0.0003, 0.0010, 0.0, 0.0010]), 16)
		if not n.has_meta("agujas"):
			n.set_meta("agujas", [])
		n.get_meta("agujas").append([cage, 2, 0.0])
		n.add_mesh(axis.commit(), material_for(part.def, part.condition, Color(0.75, 0.04, 0.12), 0.0, 0.06), c)
		return
	# La jaula se dibuja centrada en su eje para que quien la muestre pueda girarla.
	var gold := _st()
	_lathe(gold, _v2([0.0030, 0.00012, 0.0030, 0.00026, 0.0036, 0.00026, 0.0036, 0.00012, 0.0030, 0.00012]), 48)
	for k in 2:
		_box(gold, Vector3(0.0062, 0.0001, 0.0003), Transform3D(Basis(Vector3.UP, PI / 2 * k), Vector3(0, 0.0002, 0)))
	var steel := _st()
	for k in 3:
		_bevel(steel, _v2([-0.0004, 0.0, 0.0004, 0.0, 0.0002, -0.0046, -0.0002, -0.0046]), 0.0002, 0.0001,
			Transform3D(Basis(Vector3.UP, TAU * k / 3.0), Vector3(0, 0.0003, 0)))
	_cyl(steel, 0.0008, 0.0003, _xf(Vector3(0, 0.0004, 0)), 20)
	var ruby := _st()
	_lathe(ruby, _v2([0.0005, 0.0005, 0.0003, 0.0007, 0.0, 0.0007]), 16)
	for e in [[gold, GOLD, 1.0, 0.15], [steel, STEEL, 1.0, 0.1], [ruby, Color(0.75, 0.04, 0.12), 0.0, 0.06]]:
		var mi := n.add_mesh(e[0].commit(), material_for(part.def, part.condition, e[1], e[2], e[3]), c)
		if not n.has_meta("agujas"):
			n.set_meta("agujas", [])
		n.get_meta("agujas").append([mi, spin, 0.0])


## Índices de buceo: triángulo a las 12, barras a las 3-6-9 y puntos; marco de acero biselado
## y relleno luminiscente abombado.
static func _diver_indices(n: PartNode, part: PartInstance, top: float, skip: Array = []) -> void:
	var frame := _st()
	var lume := _st()
	for i in 12:
		if skip.has(i):
			continue
		var a := TAU * i / 12.0
		var shape: PackedVector2Array
		if i == 0:
			shape = _v2([-0.0019, -0.0150, 0.0019, -0.0150, 0.0, -0.0118])
		elif i % 3 == 0:
			shape = _rot2(_v2([-0.0007, -0.0149, 0.0007, -0.0149, 0.0007, -0.0108, -0.0007, -0.0108]), a)
		else:
			shape = _rot2(_circle(Vector2(0, -0.0132), 0.0010, 24), a)
		_bevel(frame, _inset(shape, -0.00030), 0.00034, 0.00014, _xf(Vector3(0, top, 0)))
		_bevel(lume, shape, 0.00042, 0.0001, _xf(Vector3(0, top, 0)))
	n.add_mesh(frame.commit(), material_for(part.def, part.condition, STEEL, 1.0, 0.12))
	n.add_mesh(lume.commit(), material_for(part.def, part.condition, LUME, 0.0, 0.55))


## Qué agujas lleva un estilo: 0 horas, 1 minutos, 2 segundos.
static func hands_of(look: Dictionary) -> Array[int]:
	var out: Array[int] = [0, 1, 2]
	if look.get("extras", []).has("jump"):  # la hora se lee en su ventana
		out.erase(0)
	if look.get("tourbillon", false) and look["hands"] in ["dauphine", "breguet", "open"]:  # el segundero es la jaula
		out.erase(2)
	return out


## Una sola aguja: se dibujan todas y queda la que se pide. La de 24 horas va con la horaria, y la
## tapita del centro, con la de más arriba.
static func _one_hand(n: PartNode, part: PartInstance, style: String, which: int) -> void:
	_hands(n, part, style)
	# La tapita del centro va con la aguja de más arriba: en el regulador, la de los minutos.
	var top: int = 1 if LOOKS[style].get("extras", []).has("regulator") else hands_of(LOOKS[style])[-1]
	var kinds := {}
	for h in n.get_meta("agujas"):
		kinds[h[0]] = 0 if h[1] == WatchHands.GMT else h[1]
	var reach := 0.0
	n.materials.clear()
	for c in n.get_children():
		if c is CollisionShape3D or c is MeshInstance3D and kinds.get(c, top) != which:
			n.remove_child(c)
			c.free()
		elif c is MeshInstance3D and not n.materials.has(c.material_override):
			n.materials.append(c.material_override)
	var moving: Array = n.get_meta("agujas").filter(func(h) -> bool: return is_instance_valid(h[0]))
	for h in moving:
		if h[1] == which:
			var box: AABB = (h[0] as MeshInstance3D).mesh.get_aabb()
			reach = maxf(reach, Vector2(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))).length())
	n.set_meta("agujas", moving)
	n.add_box_collider(Vector3(0.0026, 0.0007, reach + 0.002))
	n.grip = n.get_child(-1)
	n.grip_reach = reach
	n.grip_kind = which
	n.aim_grip(0.0)


static func _hands(n: PartNode, part: PartInstance, style: String) -> void:
	var look: Dictionary = LOOKS[style]
	# Cada aguja va en su malla y queda anotada en "agujas" (malla, qué marca, ángulo al que
	# apunta) para que el banco las haga andar cuando el reloj funciona.
	var moving: Array = []
	n.set_meta("agujas", moving)
	n.add_box_collider(Vector3(0.012, 0.002, 0.012), Vector3(0, 0.0004, 0))
	var chrono: bool = look.get("chrono", false)
	if look.get("extras", []).has("gmt"):
		# Cuarta aguja: una vuelta en 24 horas.
		var g := _st()
		_hand_shape(g, _v2([-0.00022, 0.0026, 0.00022, 0.0026, 0.00018, -0.0082, -0.00018, -0.0082]), 0.0, -0.00006, 0.0001)
		_hand_shape(g, _v2([-0.0011, -0.0082, 0.0011, -0.0082, 0.0, -0.0105]), 0.0, -0.00006, 0.0001)
		moving.append([n.add_mesh(g.commit(), material_for(part.def, part.condition, look["accent"], 0.2, 0.3)), WatchHands.GMT, 0.0])
	if look["hands"] in ["dauphine", "breguet", "open"]:
		# Agujas dauphine: dos facetas que se encuentran en una arista central.
		var mat := material_for(part.def, part.condition, null, maxf(part.def.proto_metallic, 0.8), 0.14)
		var dh := _st()
		var lume := _st()
		var regulator: bool = look.get("extras", []).has("regulator")
		var hour_at := Vector3(0, 0, -0.0082) if regulator else Vector3.ZERO  # cada una gira en su subesfera
		if regulator:
			_fancy_hand(dh, lume, "breguet", 0.0040, deg_to_rad(-60), 0.00005)
			_lathe(dh, _v2([0.0006, 0.00005, 0.0006, 0.0004, 0.0, 0.0005]), 18)
		elif look["hands"] == "dauphine":
			_hand_facet(dh, _v2([0.0004, 0.0018, 0.0011, -0.0006, 0.0, -0.0090, -0.0011, -0.0006, -0.0004, 0.0018]), deg_to_rad(-60), 0.00005, 0.00026)
		else:
			_fancy_hand(dh, lume, look["hands"], 0.0092, deg_to_rad(-60), 0.00005)
		if not look.get("extras", []).has("jump"):  # la hora saltante se lee en su ventana
			moving.append([n.add_mesh(dh.commit(), mat, hour_at), 0, deg_to_rad(-60)])
		var dm := _st()
		var lume2 := _st()
		if look["hands"] == "dauphine":
			_hand_facet(dm, _v2([0.0003, 0.0022, 0.0009, -0.0006, 0.0, -0.0140, -0.0009, -0.0006, -0.0003, 0.0022]), deg_to_rad(60), 0.00024, 0.00024)
		else:
			_fancy_hand(dm, lume2, look["hands"], 0.0142, deg_to_rad(60), 0.00026)
		moving.append([n.add_mesh(dm.commit(), mat), 1, deg_to_rad(60)])
		if look["hands"] == "open":
			var glow := material_for(part.def, part.condition, look["accent"], 0.0, 0.4)
			moving.append([n.add_mesh(lume.commit(), glow), 0, deg_to_rad(-60)])
			moving.append([n.add_mesh(lume2.commit(), glow), 1, deg_to_rad(60)])
		if not look.get("tourbillon", false):
			var ds := _st()
			if regulator:
				_hand_shape(ds, _v2([-0.00014, 0.0012, 0.00014, 0.0012, 0.00008, -0.0043, -0.00008, -0.0043]), PI, 0.0002, 0.00012)
				_lathe(ds, _v2([0.0005, 0.0001, 0.0005, 0.0004, 0.0, 0.0005]), 18)
				moving.append([n.add_mesh(ds.commit(), mat, -hour_at), 2, PI])
			else:
				_hand_shape(ds, _v2([-0.00012, 0.0034, 0.00012, 0.0034, 0.00007, -0.0150, -0.00007, -0.0150]), PI, 0.0005, 0.00012)
				_hand_shape(ds, _circle(Vector2(0, 0.0030), 0.00055, 16), PI, 0.0005, 0.00012)
				moving.append([n.add_mesh(ds.commit(), mat if not look.has("accent") else material_for(part.def, part.condition, look["accent"], 0.2, 0.3)), 2, PI])
		var cap := _st()
		_lathe(cap, _v2([0.0009, 0.0, 0.0009, 0.0006, 0.0007, 0.0008, 0.0, 0.0008]), 24)
		n.add_mesh(cap.commit(), mat)
		return
	# Agujas de espada con luminiscente (buceo, aviador y cronógrafo).
	var dark := style == "field"
	var frame_col := Color(0.16, 0.16, 0.17) if dark else STEEL
	var hour := _v2([-0.0006, 0.0022, 0.0006, 0.0022, 0.0011, -0.0010, 0.0013, -0.0062, 0.0, -0.0093, -0.0013, -0.0062, -0.0011, -0.0010])
	var minute := _v2([-0.0005, 0.0030, 0.0005, 0.0030, 0.0008, -0.0010, 0.0010, -0.0112, 0.0, -0.0141, -0.0010, -0.0112, -0.0008, -0.0010])
	var frame_mat := material_for(part.def, part.condition, frame_col, 0.4 if dark else 1.0, 0.16)
	var lume_mat := material_for(part.def, part.condition, null, 0.0, 0.55)
	var which := 0
	for h in [[hour, deg_to_rad(-60), 0.00005], [minute, deg_to_rad(60), 0.00026]]:
		var frame := _st()
		var lume := _st()
		var turn := Transform3D(Basis(Vector3.UP, -h[1]), Vector3(0, h[2], 0))
		_bevel(frame, h[0], 0.0002, 0.00012, turn)
		var inner: Array = Geometry2D.offset_polygon(h[0], -0.00034)
		var tip: Array = Geometry2D.intersect_polygons(inner[0], _v2([-0.01, -0.0016, 0.01, -0.0016, 0.01, -0.02, -0.01, -0.02])) if inner.size() > 0 else []
		if tip.size() > 0:
			_bevel(lume, tip[0], 0.00026, 0.00005, turn)
		moving.append([n.add_mesh(frame.commit(), frame_mat), which, h[1]])
		if tip.size() > 0:
			moving.append([n.add_mesh(lume.commit(), lume_mat), which, h[1]])
		which += 1
	var hub := _st()
	_lathe(hub, _v2([0.0013, 0.0001, 0.0013, 0.0004, 0.0011, 0.0005, 0.0, 0.0005]), 24)
	n.add_mesh(hub.commit(), frame_mat)
	# Segundero: con piruleta luminiscente, o fino y con contrapeso en el cronógrafo.
	var sec := _st()
	var red := PRINT_WHITE if dark else Color(0.82, 0.18, 0.1)
	_hand_shape(sec, _v2([-0.00015, 0.0036, 0.00015, 0.0036, 0.00008, -0.0152, -0.00008, -0.0152]), PI, 0.0005, 0.00012)
	if not chrono:
		_hand_shape(sec, _circle(Vector2(0, -0.0105), 0.00115, 24), PI, 0.0005, 0.00012)
	_hand_shape(sec, _circle(Vector2(0, 0.0032), 0.0008, 18), PI, 0.0005, 0.00012)
	_lathe(sec, _v2([0.0008, 0.0005, 0.0008, 0.0007, 0.0006, 0.0008, 0.0, 0.0008]), 20)
	moving.append([n.add_mesh(sec.commit(), material_for(part.def, part.condition, red, 0.2, 0.3)), 2, PI])
	if not chrono:
		var dot := _st()
		_hand_shape(dot, _circle(Vector2(0, -0.0105), 0.0008, 24), PI, 0.00062, 0.00005)
		moving.append([n.add_mesh(dot.commit(), material_for(part.def, part.condition, null, 0.0, 0.55)), 2, PI])


## Agujas "breguet" (fina, con un aro hueco cerca de la punta) y "open" (solo el marco y la punta pintada).
static func _fancy_hand(st: SurfaceTool, paint: SurfaceTool, kind: String, len: float, a: float, y: float) -> void:
	if kind == "breguet":
		var ring := len * 0.74
		var r := 0.0010
		_hand_facet(st, _v2([0.0003, 0.0020, 0.00045, -0.0004, 0.00026, -ring + r * 0.8, -0.00026, -ring + r * 0.8, -0.00045, -0.0004, -0.0003, 0.0020]), a, y, 0.00022)
		_hand_facet(st, _v2([0.00030, -ring - r * 0.8, 0.0, -len, -0.00030, -ring - r * 0.8]), a, y, 0.00022)
		_lathe(st, _v2([r * 0.62, 0.0, r, 0.0, r, 0.0001, r * 0.81, 0.00022, r * 0.62, 0.0001, r * 0.62, 0.0]), 28, Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO) * _xf(Vector3(0, y, -ring)))
		return
	for s: float in [-1.0, 1.0]:
		_hand_shape(st, _v2([0.0, 0.0020, s * 0.0006, 0.0020, s * 0.0011, -0.0010, s * 0.0012, -len * 0.70, 0.0, -len, 0.0, -len + 0.0011, s * 0.0008, -len * 0.68, s * 0.0007, -0.0014, 0.0, -0.0010]), a, y, 0.0002)
	_hand_shape(paint, _v2([-0.0009, -len * 0.52, 0.0009, -len * 0.52, 0.0009, -len * 0.68, 0.0, -len + 0.0010, -0.0009, -len * 0.68]), a, y + 0.00004, 0.0002)


const STRAP_Z0 := 0.0205


## Punto de la correa a `d` metros del asa, por el lado `side` (+1: el de los agujeros).
## Extendida es plana; cerrada baja en arco y las dos mitades se juntan bajo la caja.
static func _strap_at(side: float, d: float) -> Vector3:
	if not loop_strap:
		return Vector3(0, -0.002, (STRAP_Z0 + d) * side)
	const A0 := 0.6
	const R := 0.0205 / 0.5646  # (0.5646 = sen A0: así acaba justo en el centro)
	var a := A0 + d / R
	return Vector3(0, -0.002 - R * (cos(A0) - cos(a)) * 0.86, (STRAP_Z0 + R * (sin(a) - sin(A0))) * side)


static func _strap_len(side: float) -> float:
	if loop_strap:
		return 0.0205 / 0.5646 * (PI - 0.6)
	return 0.0845 if side > 0.0 else 0.0635


## Marco en ese punto: Y sale de la cara vista de la correa y Z sigue la correa hacia la punta.
static func _strap_xf(side: float, d: float, up := 0.0) -> Transform3D:
	var p := _strap_at(side, d)
	var z := (_strap_at(side, d + 0.0005) - _strap_at(side, d - 0.0005)).normalized()
	var y := z.cross(Vector3.RIGHT).normalized() * side
	return Transform3D(Basis(y.cross(z), y, z), p + y * up)


static func _strap(n: PartNode, part: PartInstance, style: String) -> void:
	var kind: String = LOOKS[style]["strap"]
	for side in [-1.0, 1.0]:
		n.add_box_collider(Vector3(0.02, 0.004, 0.07), Vector3(0, -0.002, side * 0.058))
	if kind == "steel":
		_bracelet(n, part)
		return
	var body := _st()
	var detail := _st()
	var metal := _st()
	var holes := _st()
	var t0: float = {"rubber": 0.0040, "leather": 0.0038, "canvas": 0.0026}[kind]
	var t1: float = {"rubber": 0.0030, "leather": 0.0021, "canvas": 0.0024}[kind]
	const W0 := 0.0198
	const W1 := 0.0168
	for side in [-1.0, 1.0]:
		var total := _strap_len(side)
		var width := func(d: float) -> float: return lerpf(W0, W1, clampf(d / total, 0.0, 1.0))
		var thick := func(d: float) -> float: return lerpf(t0, t1, smoothstep(0.0, total * 0.45, d))
		# Cuerpo: sección redondeada y acolchada que se estrecha y adelgaza hacia la punta.
		var rings: Array = []
		var steps := 30
		for i in steps + 1:
			var d := total * i / steps
			var w: float = width.call(d)
			if side > 0.0 and not loop_strap and d > total - W1 / 2.0:  # punta redondeada
				var q := (d - (total - W1 / 2.0)) / (W1 / 2.0)
				w = maxf(W1 * sqrt(maxf(1.0 - q * q, 0.0)), 0.0012)
			rings.append(_strap_ring(_strap_xf(side, d), w, thick.call(d), 0.0007 if kind == "leather" else 0.0002))
		_loft(body, rings)
		if kind == "rubber":
			# Nervios transversales del caucho.
			var d := 0.007
			while d < total - 0.018:
				var w: float = width.call(d) * 0.36
				_bevel(detail, _v2([-w, -0.0009, w, -0.0009, w, 0.0009, -w, 0.0009]), 0.0007, 0.0004, _strap_xf(side, d, thick.call(d) / 2.0 - 0.0001))
				d += 0.0040
		else:
			# Pespunte a lo largo de los bordes, y uno cruzado junto a la caja.
			var d := 0.003
			while d < total - (0.011 if side > 0.0 else 0.003):
				var w: float = width.call(d)
				for sx in [-1.0, 1.0]:
					var xf := _strap_xf(side, d, thick.call(d) / 2.0 + (0.00018 if kind == "leather" else 0.00004))
					_box(detail, Vector3(0.00032, 0.00022, 0.0015), xf * _xf(Vector3(sx * (w / 2.0 - 0.0014), 0, 0)))
				d += 0.0024
			for i in 6:
				_box(detail, Vector3(0.0015, 0.00022, 0.00032), _strap_xf(side, 0.0032, thick.call(0.0032) / 2.0 + (0.0006 if kind == "leather" else 0.0002)) * _xf(Vector3((i - 2.5) * 0.0026, 0, 0)))
		if side > 0.0:
			if not loop_strap:
				for k in 7:  # agujeros
					var d := total - 0.014 - k * 0.0062
					_cyl(holes, 0.0008, thick.call(d) + 0.0003, _strap_xf(side, d), 16)
			for d in ([total * 0.62] if loop_strap else []):
				_keeper(body, side, d, width.call(d), thick.call(d))
		else:
			if not loop_strap:
				for d in [total - 0.008, total - 0.016]:
					_keeper(body, side, d, width.call(d), thick.call(d))
			_buckle(metal, _strap_xf(side, total - 0.0005), W1)
	var bm := material_for(part.def, part.condition)
	_grain(bm, {"rubber": "matte", "leather": "leather", "canvas": "canvas"}[kind], 110.0 if kind != "canvas" else 330.0, 0.8 if kind != "rubber" else 0.3)
	n.add_mesh(body.commit(), bm)
	var col: Color = part.def.proto_color
	n.add_mesh(detail.commit(), material_for(part.def, part.condition, col.darkened(0.2) if kind == "rubber" else col.lerp(Color(0.92, 0.88, 0.78), 0.65)))
	n.add_mesh(metal.commit(), material_for(part.def, part.condition, LOOKS[style].get("trim", STEEL), 1.0, 0.16))
	if not loop_strap:
		n.add_mesh(holes.commit(), material_for(part.def, part.condition, Color(0.02, 0.02, 0.02), 0.0, 0.9))


## Sección de la correa: cara de arriba abombada, cantos redondos y cara de abajo plana.
static func _strap_ring(xf: Transform3D, w: float, t: float, crown: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var hw := w / 2.0
	var ht := t / 2.0
	var r := minf(ht * 0.8, hw * 0.45)
	for i in 7:  # cara de arriba, de izquierda a derecha
		var x := lerpf(-hw + r, hw - r, i / 6.0)
		var q := x / maxf(hw, 0.0001)
		out.append(xf * Vector3(x, ht + crown * (1.0 - q * q), 0))
	for a in [0.33, 0.66]:
		out.append(xf * Vector3(hw - r + sin(a * PI / 2) * r, ht - r + cos(a * PI / 2) * r, 0))
	out.append(xf * Vector3(hw, 0, 0))
	out.append(xf * Vector3(hw - r * 0.5, -ht, 0))
	out.append(xf * Vector3(-hw + r * 0.5, -ht, 0))
	out.append(xf * Vector3(-hw, 0, 0))
	for a in [0.66, 0.33]:
		out.append(xf * Vector3(-hw + r - sin(a * PI / 2) * r, ht - r + cos(a * PI / 2) * r, 0))
	return out


## Trabilla del mismo material que la correa.
static func _keeper(st: SurfaceTool, side: float, d: float, w: float, t: float) -> void:
	var rings: Array = []
	for z in [-0.0021, -0.0017, 0.0017, 0.0021]:
		var g := 0.0012 if absf(z) < 0.002 else 0.0006
		rings.append(_strap_ring(_strap_xf(side, d) * _xf(Vector3(0, 0.0001, z)), w + g, t + g * 1.3, 0.0003))
	_loft(st, rings)


## Hebilla: marco de varilla redonda, eje y púa.
static func _buckle(st: SurfaceTool, xf: Transform3D, w: float) -> void:
	var hw := w / 2.0 + 0.0011
	var path: Array = []
	for c in [[Vector3(hw - 0.002, 0, 0.0085), 0.0], [Vector3(-hw + 0.002, 0, 0.0085), PI / 2]]:
		for i in 6:
			var a: float = c[1] + PI / 2 * i / 5.0
			path.append(xf * (c[0] + Vector3(cos(a), 0, sin(a)) * 0.002))
	path.push_front(xf * Vector3(hw, 0, -0.001))
	path.append(xf * Vector3(-hw, 0, -0.001))
	_tube(st, path, 0.0011)
	_cyl(st, 0.0007, w + 0.0022, xf * _xf(Vector3.ZERO, Vector3(0, 0, PI / 2)), 14)
	_tube(st, [xf * Vector3(0, 0.0006, 0), xf * Vector3(0, 0.0016, 0.003), xf * Vector3(0, 0.0014, 0.0108)], 0.0006)


## Brazalete de acero: eslabones de tres piezas, la central pulida y las de fuera cepilladas.
static func _bracelet(n: PartNode, part: PartInstance) -> void:
	var outer := _st()
	var center := _st()
	const PITCH := 0.0052
	for side in [-1.0, 1.0]:
		var total := _strap_len(side)
		var count := int(total / PITCH)
		var pitch := total / count
		for i in count:
			var d := pitch * (i + 0.5)
			var w := lerpf(0.0198, 0.0160, d / total)
			var hz := pitch * 0.47
			var xf := _strap_xf(side, d, -0.0016)
			for c in [[-0.36, 0.13], [0.36, 0.13]]:
				var x: float = c[0] * w
				var hw: float = c[1] * w
				_link(outer, x, hw, hz, 0.0031, 0.0005, xf)
			var cw := w * 0.215
			_link(center, 0.0, cw, hz, 0.0033, 0.0008, _strap_xf(side, d + pitch * 0.5 * (0.0 if i == count - 1 else 0.5), -0.0016))
	var om := material_for(part.def, part.condition, null, 1.0, 0.32)
	_grain(om, "brushed", 260.0, 0.25)
	n.add_mesh(outer.commit(), om)
	n.add_mesh(center.commit(), material_for(part.def, part.condition, null, 1.0, 0.1))


## Un eslabón macizo: también tiene cara de abajo, que se ve al dar vuelta el reloj.
static func _link(st: SurfaceTool, x: float, hw: float, hz: float, h: float, b: float, xf: Transform3D) -> void:
	var p := _v2([x - hw, -hz, x + hw, -hz, x + hw, hz, x - hw, hz])
	_bevel(st, p, h, b, xf)
	_quad(st, xf * Vector3(p[0].x, 0, p[0].y), xf * Vector3(p[1].x, 0, p[1].y), xf * Vector3(p[2].x, 0, p[2].y),
		xf * Vector3(p[3].x, 0, p[3].y), xf.basis * Vector3.DOWN)


static func _movement(n: PartNode, part: PartInstance, style: String) -> void:
	CalibreBuilder.whole(n, part, LOOKS[style], style)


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
static func _down_at(p: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), p)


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


## Tramo de anillo plano, de cara arriba (0 = las 12). `y1`: altura del borde de fuera si es inclinado.
static func _band(st: SurfaceTool, r0: float, r1: float, y: float, from: float, to: float, at := Vector2.ZERO, y1 := INF) -> void:
	var steps := maxi(4, int(absf(to - from) / TAU * 72.0))
	var c := Vector3(at.x, 0, at.y)
	for i in steps:
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		var h := y if y1 == INF else y1
		_quad(st, c + _polar(r0, a, y), c + _polar(r0, b, y), c + _polar(r1, b, h), c + _polar(r1, a, h))


## Aro que se mira de frente, con el perfil escrito de dentro hacia fuera (`_lathe` lo dejaría del revés).
static func _rim(st: SurfaceTool, prof: PackedVector2Array, seg := 48, xf := Transform3D.IDENTITY) -> void:
	prof.reverse()
	_lathe(st, prof, seg, xf)


## Sólido de revolución: perfil (radio, altura) recorrido en sentido antihorario alrededor de Y.
## Los cambios suaves de dirección del perfil se sombrean redondeados; los bruscos, con arista.
static func _lathe(st: SurfaceTool, prof: PackedVector2Array, seg := 48, xf := Transform3D.IDENTITY) -> void:
	var cnt := prof.size() - 1
	var flat := PackedVector2Array()
	for i in cnt:
		var t := prof[i + 1] - prof[i]
		flat.append(Vector2(t.y, -t.x).normalized())
	var closed := prof[0].is_equal_approx(prof[cnt])
	var cs := PackedVector2Array()
	for s in seg + 1:
		cs.append(Vector2(cos(TAU * s / seg), sin(TAU * s / seg)))
	for i in cnt:
		var p0 := prof[i]
		var p1 := prof[i + 1]
		if p0.distance_to(p1) < 1e-9:
			continue
		var m0 := flat[i]
		var m1 := flat[i]
		var prev := i - 1 if i > 0 else (cnt - 1 if closed else -1)
		var next := i + 1 if i < cnt - 1 else (0 if closed else -1)
		if prev >= 0 and flat[prev].dot(flat[i]) > 0.72:
			m0 = (flat[prev] + flat[i]).normalized()
		if next >= 0 and flat[next].dot(flat[i]) > 0.72:
			m1 = (flat[next] + flat[i]).normalized()
		for s in seg:
			var c0 := cs[s]
			var c1 := cs[s + 1]
			var v00 := xf * Vector3(p0.x * c0.x, p0.y, p0.x * c0.y)
			var v01 := xf * Vector3(p0.x * c1.x, p0.y, p0.x * c1.y)
			var v10 := xf * Vector3(p1.x * c0.x, p1.y, p1.x * c0.y)
			var v11 := xf * Vector3(p1.x * c1.x, p1.y, p1.x * c1.y)
			var n00 := (xf.basis * Vector3(m0.x * c0.x, m0.y, m0.x * c0.y)).normalized()
			var n01 := (xf.basis * Vector3(m0.x * c1.x, m0.y, m0.x * c1.y)).normalized()
			var n10 := (xf.basis * Vector3(m1.x * c0.x, m1.y, m1.x * c0.y)).normalized()
			var n11 := (xf.basis * Vector3(m1.x * c1.x, m1.y, m1.x * c1.y)).normalized()
			if p1.x > 1e-9:
				_tri(st, v00, v10, v11, n00, n10, n11)
			if p0.x > 1e-9:
				_tri(st, v00, v11, v01, n00, n11, n01)


## Contorno de una caja con forma: cuánto se aleja del círculo en el ángulo `a`. A las 12, 3, 6 y 9 vale
## siempre 1: ahí van las asas y la corona, que así encajan en todas.
static func _outline(shape: String, a: float) -> float:
	var c := absf(cos(a))
	var s := absf(sin(a))
	match shape:
		"octagon":
			return 1.0 / cos(wrapf(a, -PI / 8.0, PI / 8.0))
		"cushion":
			return pow(pow(c, 3.4) + pow(s, 3.4), -1.0 / 3.4)
		"square":  # lados rectos y esquinas redondas
			const K := 0.72
			if minf(c, s) / maxf(c, s) <= K:
				return 1.0 / maxf(c, s)
			return K * (c + s) + sqrt(maxf(0.0, K * K * (c + s) * (c + s) - 2.0 * K * K + (1.0 - K) * (1.0 - K)))
		"flower":  # doce pétalos
			return 1.0 + 0.075 * absf(sin(6.0 * a))
	return 1.0


## Lleva un punto torneado al contorno: el centro (cristal, esfera) sigue redondo y la forma aparece hacia el borde.
static func _to_shape(shape: String, p: Vector3, dome: bool) -> Vector3:
	var r := Vector2(p.x, p.z).length()
	var w := clampf((r - 0.0178) / 0.0022, 0.0, 1.0)
	if w == 0.0:
		return p
	var a := atan2(p.z, p.x)
	var k := 1.0 + (_outline(shape, a) - 1.0) * w
	var y := p.y
	if dome and shape == "flower":  # los pétalos son abombados
		y *= 1.0 - 0.35 * w * (1.0 - absf(sin(6.0 * a)))
	return Vector3(p.x * k, y, p.z * k)


## Pieza torneada y llevada a la forma de la caja. Las normales se rehacen con la deformación, triángulo
## por triángulo: las curvas quedan lisas y las aristas (las del octógono), vivas.
static func _turned(st: SurfaceTool, shape: String, prof: PackedVector2Array, dome := false) -> void:
	if shape == "":
		_lathe(st, prof, 96)
		return
	var raw := _st()
	_lathe(raw, prof, 144 if shape == "flower" else 96)
	var arr := raw.commit().surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	const E := 0.00001
	for t in range(0, v.size(), 3):
		var mid := (v[t] + v[t + 1] + v[t + 2]) / 3.0
		for i in range(t, t + 3):
			var p := v[i].lerp(mid, 0.06)  # apenas hacia dentro: así cada cara mira la suya en las aristas
			var nn := nr[i]
			if Vector2(p.x, p.z).length() > 0.0177:
				var o := _to_shape(shape, p, dome)
				var dx := _to_shape(shape, p + Vector3(E, 0, 0), dome) - o
				var dy := _to_shape(shape, p + Vector3(0, E, 0), dome) - o
				var dz := _to_shape(shape, p + Vector3(0, 0, E), dome) - o
				dx /= E
				dy /= E
				dz /= E
				nn = (dy.cross(dz) * nn.x + dz.cross(dx) * nn.y + dx.cross(dy) * nn.z).normalized()
			st.set_normal(nn)
			st.add_vertex(_to_shape(shape, v[i], dome))


## Bisel con forma (y, en el octógono, sus ocho tornillos) o con piedras engarzadas.
static func _shaped_bezel(n: PartNode, part: PartInstance, shape: String) -> void:
	var st := _st()
	var polish := material_for(part.def, part.condition, null, -1.0, minf(part.def.proto_roughness, 0.16))
	if shape == "":
		_bezel_gems(n, part, polish)
		return
	var finish: String = LOOKS[style_of(part.def)].get("finish", "")
	if shape == "octagon":  # plano y de cantos vivos
		_turned(st, shape, _v2([0.0170, -0.0012, 0.0208, -0.0012, 0.0211, -0.0009, 0.0211, 0.0006, 0.0205, 0.0014,
			0.0179, 0.0018, 0.0174, 0.0018, 0.0170, 0.0013, 0.0170, -0.0012]))
	else:
		_turned(st, shape, _v2([0.0170, -0.0012, 0.0206, -0.0012, 0.0210, -0.0008, 0.0211, -0.0001, 0.0208, 0.0006,
			0.0201, 0.0012, 0.0190, 0.0016, 0.0179, 0.0018, 0.0174, 0.0018, 0.0170, 0.0013, 0.0170, -0.0012]), true)
	var ring := n.add_mesh(Finishes.dress(st, polish, finish), polish)
	if LOOKS[style_of(part.def)].get("gems", false):
		_petal_gems(n, part, shape)
	if shape == "flower":  # los pétalos se manchaban con su propia sombra
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shape != "octagon":
		return
	var heads := _st()
	var slots := _st()
	for i in 8:
		var a := PI / 8.0 + TAU * i / 8.0
		var tilt := Basis(Vector3(-sin(a), 0, cos(a)), -0.10)  # la cara del bisel cae hacia fuera
		var xf := Transform3D(tilt, Vector3(cos(a) * 0.0203, 0.00142, sin(a) * 0.0203))
		_lathe(heads, _v2([0.00098, 0.0, 0.00098, 0.0002, 0.0008, 0.00032, 0.0, 0.00032]), 20, xf)
		_box(slots, Vector3(0.0015, 0.00006, 0.00026), xf * Transform3D(Basis(Vector3.UP, 0.6 + i * 1.1), Vector3(0, 0.00031, 0)))
	var tone: Color = LOOKS[style_of(part.def)].get("trim", STEEL)
	n.add_mesh(heads.commit(), material_for(part.def, part.condition, tone, 1.0, 0.08))
	n.add_mesh(slots.commit(), material_for(part.def, part.condition, Color(0.03, 0.03, 0.04), 0.3, 0.6))


## Doce puntas de corona sobre el bisel, cada una con su perla.
static func _crown_points(n: PartNode, part: PartInstance) -> void:
	var gold := _st()
	var pearls := _st()
	for i in 12:
		var a := TAU * i / 12.0 + PI / 12.0
		# De pie sobre la cuesta del bisel: X a lo largo del borde, Z hacia fuera.
		var out := Vector3(cos(a), 0, sin(a))
		var slope := (out * 0.0023 + Vector3.DOWN * 0.0014).normalized()
		var side := Vector3(-sin(a), 0, cos(a))
		var xf := Transform3D(Basis(-side, slope.cross(-side), slope), out * 0.0181 + Vector3(0, 0.0017, 0))
		_bevel(gold, _v2([-0.0040, 0.0001, 0.0040, 0.0001, 0.0026, 0.0009, 0.0010, 0.0011, 0.0, 0.0023, -0.0010, 0.0011, -0.0026, 0.0009]), 0.0007, 0.0002, xf)
		_lathe(pearls, _v2([0.00052, 0.0002, 0.0005, 0.0005, 0.0003, 0.0008, 0.0, 0.0009]), 14, xf * _xf(Vector3(0, 0.0, 0.0025)))
	n.add_mesh(gold.commit(), material_for(part.def, part.condition, Color(0.98, 0.82, 0.46), 1.0, 0.1))
	n.add_mesh(pearls.commit(), material_for(part.def, part.condition, Color(0.96, 0.93, 0.9), 0.0, 0.12))


## Piedra tallada: facetas claras y oscuras alternadas, para que brille aunque esté quieta.
static func _gem(light: SurfaceTool, deep: SurfaceTool, xf: Transform3D, k: float, odd: int) -> void:
	var girdle: Array[Vector3] = []
	var table: Array[Vector3] = []
	for i in 6:
		var d := Vector3(cos(TAU * (i + 0.5) / 6.0), 0, sin(TAU * (i + 0.5) / 6.0))
		girdle.append(xf * (d * k))
		table.append(xf * (d * k * 0.56 + Vector3(0, k * 0.52, 0)))
	for i in 6:
		_quad(light if (i + odd) % 2 else deep, girdle[i], girdle[(i + 1) % 6], table[(i + 1) % 6], table[i])
	for i in range(1, 5):
		_tri(light, table[0], table[i], table[i + 1], xf.basis.y, xf.basis.y, xf.basis.y)


## Piedras de colores por el borde de los pétalos.
static func _petal_gems(n: PartNode, part: PartInstance, shape: String) -> void:
	var light := _st()
	var deep := _st()
	const COUNT := 36
	for i in COUNT:
		var a := TAU * (i + 0.5) / COUNT
		var p := _to_shape(shape, Vector3(cos(a) * 0.0193, 0.00148, sin(a) * 0.0193), true)
		_gem(light, deep, Transform3D(Basis.IDENTITY, p), 0.00072, i)
	n.add_mesh(light.commit(), material_for(part.def, part.condition, Color(0.97, 0.98, 1.0), 0.0, 0.04))
	n.add_mesh(deep.commit(), material_for(part.def, part.condition, Color(0.62, 0.80, 0.90), 0.3, 0.04))


## Bisel con 48 piedras talladas, sujetas por granitos de metal.
static func _bezel_gems(n: PartNode, part: PartInstance, polish: Material) -> void:
	const COUNT := 48
	const R := 0.0193
	var st := _st()
	_lathe(st, _v2([0.0170, -0.0012, 0.0207, -0.0012, 0.0211, -0.0008, 0.0211, 0.0004, 0.0208, 0.0010, 0.0206, 0.0010, 0.0205, 0.0006,
		0.0181, 0.0010, 0.0180, 0.0017, 0.0174, 0.0018, 0.0170, 0.0013, 0.0170, -0.0012]), 96)
	# Facetas claras y oscuras alternadas: brillan aunque la piedra esté quieta.
	var light := _st()
	var deep := _st()
	for i in COUNT:
		var a := TAU * i / COUNT
		var xf := Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.14), Vector3(cos(a) * R, 0.00085, sin(a) * R))
		var girdle: Array[Vector3] = []
		var table: Array[Vector3] = []
		for k in 8:
			var d := Vector3(cos(TAU * (k + 0.5) / 8.0), 0, sin(TAU * (k + 0.5) / 8.0))
			girdle.append(xf * (d * 0.00118))
			table.append(xf * (d * 0.00066 + Vector3(0, 0.00062, 0)))
		for k in 8:
			var j := (k + 1) % 8
			_quad(light if (k + i) % 2 else deep, girdle[k], girdle[j], table[j], table[k])
		for k in range(1, 7):
			_tri(light, table[0], table[k], table[k + 1], xf.basis.y, xf.basis.y, xf.basis.y)
		for r: float in [R - 0.00095, R + 0.00095]:
			var b := a + PI / COUNT
			_lathe(st, _v2([0.00032, 0.0, 0.0002, 0.00034, 0.0, 0.0004]), 6, _xf(Vector3(cos(b) * r, 0.0009, sin(b) * r)))
	n.add_mesh(st.commit(), polish)
	n.add_mesh(light.commit(), material_for(part.def, part.condition, Color(0.97, 0.98, 1.0), 0.0, 0.04))
	n.add_mesh(deep.commit(), material_for(part.def, part.condition, Color(0.56, 0.68, 0.84), 0.3, 0.04))


## Disco con ventanas, en trozos sin huecos: se corta por el medio de cada ventana.
static func _pierced(r: float, holes: Array) -> Array:
	var mm := Transform2D(0.0, Vector2.ONE * 1000.0, 0.0, Vector2.ZERO)  # recorta en milímetros, por precisión
	var cuts: Array = []
	for h: PackedVector2Array in holes:
		var c := Vector2.ZERO
		for p in h:
			c += p / h.size()
		cuts.append(c.angle())
	if cuts.size() == 1:
		cuts.append(cuts[0] + PI)
	cuts.sort()
	var out: Array = []
	for i in cuts.size():
		var a: float = cuts[i]
		var b: float = cuts[i + 1] if i + 1 < cuts.size() else cuts[0] + TAU
		var wedge := PackedVector2Array([Vector2.ZERO])
		var steps := maxi(3, ceili((b - a) / TAU * 72.0))
		for k in steps + 1:
			wedge.append(Vector2.from_angle(lerpf(a, b, float(k) / steps)) * r)
		var piece := mm * wedge
		for h: PackedVector2Array in holes:
			var cut := Geometry2D.clip_polygons(piece, mm * h)
			if not cut.is_empty():
				piece = cut[0]
		out.append(mm.affine_inverse() * piece)
	return out


## Cara de la esfera hecha con esos trozos, con las mismas coordenadas de textura que `_disc`.
static func _face_of(pieces: Array, r: float, y: float) -> ArrayMesh:
	var st := _st()
	for poly: PackedVector2Array in pieces:
		var idx := _triangles(poly)
		for k in range(0, idx.size(), 3):
			var t := [poly[idx[k]], poly[idx[k + 1]], poly[idx[k + 2]]]
			if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
				t.reverse()
			for p: Vector2 in t:
				st.set_normal(Vector3.UP)
				st.set_uv(p / r * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(Vector3(p.x, y, p.y))
	return st.commit()


## Esfera plana de normales onduladas: los reflejos corren por el nácar al mover el reloj.
static func _wavy_disc(r: float, y: float) -> ArrayMesh:
	const RINGS := 9
	const SEG := 48
	var st := _st()
	for i in RINGS:
		for s in SEG:
			var q: Array = []
			for e in [[i, s], [i + 1, s], [i + 1, s + 1], [i, s + 1]]:
				q.append(Vector2.from_angle(TAU * e[1] / SEG) * e[0] / RINGS)
			for k: int in ([0, 1, 2, 0, 2, 3] if i > 0 else [0, 1, 2]):
				var p: Vector2 = q[k]
				st.set_normal(Vector3(0.16 * sin(p.x * 9.0 + 3.0 * p.y), 1.0, 0.16 * sin(p.y * 11.0 - 4.0 * p.x + 1.0)).normalized())
				st.set_uv(p * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(Vector3(p.x * r, y, p.y * r))
	return st.commit()


## Cara plana (cuatro puntos) con su propia normal, hacia arriba.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out := Vector3.UP) -> void:
	var nn := (c - a).cross(d - b).normalized()
	if nn.dot(out) < 0.0:
		nn = -nn
	_tri(st, a, b, c, nn, nn, nn)
	_tri(st, a, c, d, nn, nn, nn)


## Contorno encogido `k` metros hacia dentro (negativo: agrandado), con los mismos vértices.
static func _inset(poly: PackedVector2Array, k: float) -> PackedVector2Array:
	var cnt := poly.size()
	var area := 0.0
	for i in cnt:
		area += poly[i].cross(poly[(i + 1) % cnt])
	var sgn := 1.0 if area > 0.0 else -1.0
	var out := PackedVector2Array()
	for i in cnt:
		var e0 := (poly[i] - poly[(i - 1 + cnt) % cnt]).normalized()
		var e1 := (poly[(i + 1) % cnt] - poly[i]).normalized()
		var n0 := Vector2(-e0.y, e0.x) * sgn
		var n1 := Vector2(-e1.y, e1.x) * sgn
		var m := (n0 + n1).normalized()
		out.append(poly[i] + m * k / maxf(m.dot(n0), 0.35))
	return out


## Triángulos de un contorno. En metros las piezas son tan chicas que Godot redondea mal y tapa los
## huecos (una ventana redonda salía hexagonal): se calcula en milímetros.
static func _triangles(poly: PackedVector2Array) -> PackedInt32Array:
	return Geometry2D.triangulate_polygon(Transform2D(0.0, Vector2.ONE * 1000.0, 0.0, Vector2.ZERO) * poly)


## Prisma con el borde de arriba achaflanado: es lo que hace brillar los cantos del metal.
static func _bevel(st: SurfaceTool, poly: PackedVector2Array, h: float, b: float, xf := Transform3D.IDENTITY) -> void:
	var top := _inset(poly, b)
	var idx := _triangles(top)
	if idx.is_empty():
		_extrude(st, poly, h, xf)
		return
	var cnt := poly.size()
	var up := (xf.basis * Vector3.UP).normalized()
	for k in range(0, idx.size(), 3):
		_tri(st, xf * Vector3(top[idx[k]].x, h, top[idx[k]].y), xf * Vector3(top[idx[k + 1]].x, h, top[idx[k + 1]].y),
			xf * Vector3(top[idx[k + 2]].x, h, top[idx[k + 2]].y), up, up, up)
	# Los cantos curvos van con sombreado liso; las esquinas de verdad (más de 35°) quedan vivas.
	var face := PackedVector2Array()
	for i in cnt:
		var e := (poly[(i + 1) % cnt] - poly[i]).normalized()
		var side := Vector2(e.y, -e.x)
		face.append(side if side.dot(poly[i] - top[i] + poly[(i + 1) % cnt] - top[(i + 1) % cnt]) > 0.0 else -side)
	for i in cnt:
		var j := (i + 1) % cnt
		var ends: Array[Vector3] = []
		for e in [[(i - 1 + cnt) % cnt, i], [i, j]]:
			var m := face[i]
			if face[e[0]].dot(face[e[1]]) > 0.82:
				m = (face[e[0]] + face[e[1]]).normalized()
			ends.append((xf.basis * Vector3(m.x, 0, m.y)).normalized())
		var a0 := xf * Vector3(poly[i].x, 0, poly[i].y)
		var b0 := xf * Vector3(poly[j].x, 0, poly[j].y)
		var a1 := xf * Vector3(poly[i].x, h - b, poly[i].y)
		var b1 := xf * Vector3(poly[j].x, h - b, poly[j].y)
		var a2 := xf * Vector3(top[i].x, h, top[i].y)
		var b2 := xf * Vector3(top[j].x, h, top[j].y)
		_tri(st, a0, b0, b1, ends[0], ends[1], ends[1])
		_tri(st, a0, b1, a1, ends[0], ends[1], ends[0])
		var ua := (ends[0] + up).normalized()
		var ub := (ends[1] + up).normalized()
		_tri(st, a1, b1, b2, ua, ub, ub)
		_tri(st, a1, b2, a2, ua, ub, ua)


## Superficie que une una serie de secciones cerradas (mismo número de puntos), con sombreado
## suave y las dos puntas tapadas.
static func _loft(st: SurfaceTool, rings: Array) -> void:
	var m: int = rings[0].size()
	var centers := PackedVector3Array()
	for r in rings:
		var c := Vector3.ZERO
		for p in r:
			c += p / m
		centers.append(c)
	var nrm: Array = []
	for i in rings.size():
		var a: PackedVector3Array = rings[maxi(i - 1, 0)]
		var b: PackedVector3Array = rings[mini(i + 1, rings.size() - 1)]
		var row := PackedVector3Array()
		for k in m:
			var nn: Vector3 = (rings[i][(k + 1) % m] - rings[i][(k - 1 + m) % m]).cross(b[k] - a[k]).normalized()
			row.append(nn if nn.dot(rings[i][k] - centers[i]) > 0.0 else -nn)
		nrm.append(row)
	for i in rings.size() - 1:
		for k in m:
			var q := (k + 1) % m
			_tri(st, rings[i][k], rings[i][q], rings[i + 1][q], nrm[i][k], nrm[i][q], nrm[i + 1][q])
			_tri(st, rings[i][k], rings[i + 1][q], rings[i + 1][k], nrm[i][k], nrm[i + 1][q], nrm[i + 1][k])
	for e in [[0, 1], [rings.size() - 1, rings.size() - 2]]:
		var out: Vector3 = (centers[e[0]] - centers[e[1]]).normalized()
		for k in m:
			_tri(st, centers[e[0]], rings[e[0]][k], rings[e[0]][(k + 1) % m], out, out, out)


## Varilla redonda a lo largo de una línea de puntos.
static func _tube(st: SurfaceTool, path: Array, r: float, sides := 10) -> void:
	var rings: Array = []
	var ref := Vector3.UP
	for i in path.size():
		var t: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(t.dot(ref)) > 0.95:
			ref = Vector3.RIGHT
		var u := t.cross(ref).normalized()
		var w := t.cross(u)
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides
			ring.append(path[i] + (u * cos(a) + w * sin(a)) * r)
		rings.append(ring)
	_loft(st, rings)


## Rueda dentada tumbada.
static func _bezier(a: Vector2, b: Vector2, c: Vector2, cnt: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in cnt:
		var t := float(i) / (cnt - 1)
		out.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	return out


## Disco con coordenadas de textura (para el acabado de la esfera).
static func _disc(r: float, y: float, seg: int) -> ArrayMesh:
	var st := _st()
	for s in seg:
		for a in [Vector2.ZERO, Vector2.from_angle(TAU * s / seg), Vector2.from_angle(TAU * (s + 1) / seg)]:
			st.set_normal(Vector3.UP)
			st.set_uv(a * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(a.x * r, y, a.y * r))
	return st.commit()


## Texturas hechas por código (una vez): "sun" es color; las demás son relieve.
static func _texture(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	const FACES := ["sun", "guilloche", "tapiz", "pearl"]
	var size := 256 if kind in FACES else 128
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var img: Image
	if kind in FACES:
		img = Image.create(size, size, false, Image.FORMAT_RGB8)
		var rays := PackedFloat32Array()
		for i in 720:
			rays.append(rng.randf())
		for y in size:
			for x in size:
				var p := Vector2(x, y) - Vector2.ONE * size / 2.0
				var a := p.angle()
				var v := 0.80 + 0.13 * cos(2.0 * a + 1.0) + 0.07 * rays[int((a + PI) / TAU * 719.0)]
				if kind == "guilloche":  # ondas grabadas que salen del centro
					v = 0.86 + 0.06 * cos(2.0 * a + 1.0) + 0.09 * sin(p.length() * 0.95 + 2.2 * sin(a * 24.0))
				elif kind == "tapiz":  # cuadraditos en relieve
					var q := Vector2(fposmod(p.x, 11.0), fposmod(p.y, 11.0))
					v = 0.5 if q.x < 2.0 or q.y < 2.0 else 0.78 + 0.02 * (q.x - q.y) + 0.12 * cos(2.0 * a + 1.0)
				elif kind == "pearl":  # nácar: vetas onduladas que pasan del rosa al verde y al azul
					var q := p / 34.0
					q += Vector2(sin(q.y * 1.3 + 0.6), sin(q.x * 1.1 + 2.0)) * 0.9
					var h := sin(q.x * 1.2 + sin(q.y * 0.9)) + 0.6 * sin(q.y * 1.7 - q.x * 0.6)
					var tint := Color.from_hsv(fposmod(0.62 + h * 0.2, 1.0), 0.17, 0.93 + 0.07 * sin(h * 5.0))
					img.set_pixel(x, y, tint)
					continue
				v *= 1.0 - 0.22 * smoothstep(0.30, 0.5, p.length() / size)
				img.set_pixel(x, y, Color(v, v, v))
	else:
		img = Image.create(size, size, false, Image.FORMAT_RGB8)
		var hgt := PackedFloat32Array()
		hgt.resize(size * size)
		var dots := PackedVector2Array()
		for i in 90:
			dots.append(Vector2(rng.randf(), rng.randf()) * size)
		var line := PackedFloat32Array()
		for i in size:
			line.append(rng.randf())
		for y in size:
			for x in size:
				var v := 0.0
				match kind:
					"brushed":
						v = line[y] * 0.8 + rng.randf() * 0.1
					"matte":
						v = rng.randf()
					"canvas":
						v = absf(sin(PI * x / 16.0)) if (x / 16 + y / 16) % 2 == 0 else absf(sin(PI * y / 16.0))
					"perlage":
						v = 1.0 - Vector2(fposmod(x + (16 if (y / 32) % 2 else 0), 32) - 16, y % 32 - 16).length() / 23.0
					"leather":  # celdas: grano de la piel
						var d0 := INF
						var d1 := INF
						for q in dots:
							var dx := absf(q.x - x)
							var dy := absf(q.y - y)
							var d := Vector2(minf(dx, size - dx), minf(dy, size - dy)).length()
							if d < d0:
								d1 = d0
								d0 = d
							elif d < d1:
								d1 = d
						v = smoothstep(0.0, 4.0, d1 - d0)
				hgt[y * size + x] = v
		for y in size:
			for x in size:
				var dx := hgt[y * size + (x + 1) % size] - hgt[y * size + (x - 1 + size) % size]
				var dy := hgt[((y + 1) % size) * size + x] - hgt[((y - 1 + size) % size) * size + x]
				var nn := Vector3(-dx, dy, 1.6).normalized()
				img.set_pixel(x, y, Color(nn.x * 0.5 + 0.5, nn.y * 0.5 + 0.5, nn.z * 0.5 + 0.5))
	img.generate_mipmaps(not kind in FACES)
	_tex[kind] = ImageTexture.create_from_image(img)
	return _tex[kind]


## Relieve fino (cepillado, grano de piel, lona...) proyectado sobre la pieza.
static func _grain(m: StandardMaterial3D, kind: String, scale: float, strength: float) -> void:
	m.normal_enabled = true
	m.normal_texture = _texture(kind)
	m.normal_scale = strength
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale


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
	var idx := _triangles(poly)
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


## Aguja con dos facetas que suben hasta una arista central (contorno simétrico en x).
static func _hand_facet(st: SurfaceTool, poly: PackedVector2Array, a: float, y: float, th: float, at := Vector3.ZERO) -> void:
	var xf := Transform3D(Basis(Vector3.UP, -a), Vector3(0, y, 0) + at)
	var z0 := INF
	var z1 := -INF
	for p in poly:
		z0 = minf(z0, p.y)
		z1 = maxf(z1, p.y)
	var low := th * 0.3
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var p1 := xf * Vector3(p.x, low, p.y)
		var q1 := xf * Vector3(q.x, low, q.y)
		var ps := xf * Vector3(0, th, clampf(p.y, z0 * 0.995, z1 - 0.0003))
		var qs := xf * Vector3(0, th, clampf(q.y, z0 * 0.995, z1 - 0.0003))
		_quad(st, p1, q1, qs, ps)
		var mid := Vector3((p.x + q.x) / 2.0, 0, 0)
		_quad(st, xf * Vector3(p.x, 0, p.y), xf * Vector3(q.x, 0, q.y), q1, p1, xf.basis * (mid if mid.length() > 1e-6 else Vector3(0, 0, p.y)))


## Texto impreso o grabado (Label3D tumbado). size = altura de las letras en metros.
static func _label(n: Node3D, text: String, pos: Vector3, basis: Basis, size: float, color: Color, bold: bool, serif := false) -> void:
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
		f.base_font = _serif_font() if serif else ThemeDB.fallback_font
		f.variation_embolden = 0.7 if not serif else 0.3
		f.spacing_glyph = int(l.font_size * 0.08)
		l.font = f
	l.transform = Transform3D(basis, pos)
	n.add_child(l)


static func _serif_font() -> Font:
	if not _tex.has("serif"):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Georgia", "Times New Roman", "DejaVu Serif", "serif"])
		_tex["serif"] = f
	return _tex["serif"]

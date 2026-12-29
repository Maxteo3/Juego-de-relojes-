extends SceneTree
## Escribe las fichas de los relojes de marca. Los que se desarman enteros: sus piezas (data/parts) y el modelo
## con sus huecos (data/watches). Para cambiar uno, se cambia la tabla y se vuelve a ejecutar:
## Godot --headless --path game -s res://tools/crear_relojes.gd   (y después tests/bake_props.gd)

const Catalog = preload("res://scripts/core/catalog.gd")
const S := Color(0.78, 0.79, 0.81)
const GOLD := Color(0.9, 0.7, 0.32)
const ROSE := Color(0.88, 0.6, 0.48)
const BLACK := Color(0.07, 0.07, 0.08)

## id: [modelo, tipo, año, caja, bisel, esfera, agujas, correa, puentes, rotor]
const WATCHES := {
	"telmaro_reserva": ["Reserva", WatchModel.Kind.DRESS, 2021, S, S, Color(0.02, 0.2, 0.12), Color(0.92, 0.82, 0.56), Color(0.27, 0.13, 0.06), Color(0.8, 0.8, 0.82), GOLD],
	"norvaltis_gmt": ["Rumbo GMT", WatchModel.Kind.DIVER, 2022, S, Color(0.02, 0.1, 0.16), Color(0.05, 0.09, 0.12), Color(0.92, 0.94, 0.86), Color(0.76, 0.77, 0.79), Color(0.62, 0.64, 0.68), Color(0.3, 0.32, 0.36)],
	"ilvane_luna": ["Luna", WatchModel.Kind.DRESS, 2023, ROSE, ROSE, Color(0.02, 0.05, 0.17), ROSE, Color(0.04, 0.08, 0.2), Color(0.86, 0.7, 0.6), ROSE],
	"quorvex_abierto": ["Esqueleto", WatchModel.Kind.DRESS, 2024, Color(0.36, 0.37, 0.39), Color(0.32, 0.33, 0.35), Color(0.1, 0.1, 0.11), Color(0.86, 0.87, 0.89), BLACK, Color(0.2, 0.21, 0.23), Color(0.28, 0.29, 0.31)],
	"drakmor_flyback": ["Flyback", WatchModel.Kind.CHRONOGRAPH, 2023, Color(0.1, 0.1, 0.11), Color(0.03, 0.03, 0.035), Color(0.36, 0.04, 0.05), Color(0.95, 0.95, 0.92), BLACK, Color(0.24, 0.24, 0.26), Color(0.55, 0.08, 0.07)],
	"velquist_mundi": ["Hora Mundial", WatchModel.Kind.DRESS, 2024, S, Color(0.03, 0.09, 0.27), Color(0.16, 0.36, 0.55), Color(0.92, 0.93, 0.95), Color(0.05, 0.1, 0.24), Color(0.8, 0.81, 0.84), Color(0.85, 0.86, 0.9)],
	"sovrane_perpetuo": ["Perpetuo", WatchModel.Kind.DRESS, 2025, GOLD, GOLD, Color(0.93, 0.89, 0.79), Color(0.05, 0.1, 0.45), Color(0.06, 0.05, 0.05), Color(0.88, 0.74, 0.42), GOLD],
	"orsavel_sonata": ["Sonata", WatchModel.Kind.DRESS, 2025, Color(0.88, 0.89, 0.92), Color(0.9, 0.91, 0.94), Color(0.04, 0.07, 0.16), Color(0.94, 0.8, 0.5), Color(0.05, 0.06, 0.12), Color(0.84, 0.68, 0.36), GOLD],
}
const MODULES := {"reserve": "Módulo de reserva de marcha", "gmt": "Módulo de segundo huso", "moon": "Módulo de fases de la luna", "chrono": "Módulo de cronógrafo",
	"world": "Módulo de hora mundial", "perpetual": "Módulo de calendario perpetuo", "repeater": "Módulo de sonería"}
const C := PartDef.Category


## hueco: [nombre, categoría, parte del valor, herramienta, acciones, tapado por, hace falta para andar, sitio, separación]
func _slots(m: float) -> Dictionary:
	var f := CalibreBuilder.FACE + 0.001
	var clean := [&"clean"]
	var polish := [&"clean", &"polish"]
	var oil := [&"clean", &"lubricate"]
	var at := func(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, f + y, p.y)
	return {
		"case": ["Caja", C.CASE, 0.12, "", polish, [], false, Vector3.ZERO, Vector3.ZERO],
		"strap": ["Correa", C.STRAP, 0.03, "", clean, [], false, Vector3.ZERO, Vector3(0, -0.012, 0)],
		"caseback": ["Fondo de cristal", C.CASEBACK, 0.03, "caseback_wrench", polish, ["strap"], false, Vector3(0, -0.0057, 0), Vector3(0, -0.044, 0)],
		"crown": ["Corona con emblema", C.CROWN, 0.02, "", oil, ["caseback"], true, Vector3(0.0215, 0, 0), Vector3(0.018, 0, 0)],
		"bezel": ["Bisel", C.BEZEL, 0.05, "bezel_knife", polish, [], false, Vector3(0, 0.0052, 0), Vector3(0, 0.022, 0)],
		"crystal": ["Cristal de zafiro", C.CRYSTAL, 0.03, "crystal_press", polish, ["bezel"], false, Vector3(0, 0.0063, 0), Vector3(0, 0.032, 0)],
		"hands": ["Juego de agujas", C.HANDS, 0.03, "hand_levers", clean, ["crystal"], true, Vector3(0, 0.0050, 0), Vector3(0, 0.017, 0)],
		"dial": ["Esfera", C.DIAL, 0.09, "", clean, ["hands"], false, Vector3(0, 0.0044, 0), Vector3(0, 0.011, 0)],
		"module": ["", C.MODULE, 0.12, "screwdriver", oil, ["dial"], false, Vector3(0, 0.0032, 0), Vector3(0, 0.005, 0)],
		"movement": ["Platina del calibre ", C.MOVEMENT, 0.12, "", oil, ["caseback", "crown", "dial", "module", "rotor", "balance", "escapement", "bridge", "gears", "barrel"], true, Vector3(0, 0.001, 0), Vector3(0, -0.006, 0)],
		"barrel": ["Barrilete", C.BARREL, 0.04, "", oil, ["bridge"], true, at.call(CalibreBuilder.BARREL), Vector3(0, -0.012, 0)],
		"gears": ["Tren de ruedas", C.GEARS, 0.05, "", oil, ["bridge"], true, at.call(CalibreBuilder.TRAIN), Vector3(0, -0.012, 0)],
		"bridge": ["Puentes", C.BRIDGE, 0.05, "screwdriver", polish, ["caseback", "rotor"], true, at.call(Vector2.ZERO, -0.0014), Vector3(0, -0.018, 0)],
		"escapement": ["Escape: rueda y áncora", C.ESCAPEMENT, 0.05, "", oil, ["balance"], true, at.call(CalibreBuilder.ESCAPE), Vector3(0, -0.015, 0)],
		"balance": ["Volante y espiral", C.BALANCE, 0.07, "screwdriver", clean, ["caseback", "rotor"], true, at.call(CalibreBuilder.BALANCE), Vector3(0, -0.022, 0)],
		"rotor": ["Rotor con emblema", C.ROTOR, 0.05, "screwdriver", polish, ["caseback"], false, at.call(Vector2.ZERO, -0.0026), Vector3(0, -0.031, 0)],
	}


## Los más sencillos: [modelo, tipo, año, calibre, color del calibre]. Sus colores están en WatchDisplay.
const SIMPLE := {
	"kronel_basic": ["Basic", WatchModel.Kind.DRESS, 2020, "Calibre de cuarzo K-3", Color(0.72, 0.73, 0.76)],
	"vantor_sport": ["Sport", WatchModel.Kind.DIVER, 2021, "Calibre automático V-21", Color(0.78, 0.79, 0.82)],
	"brisal_mini": ["Mini", WatchModel.Kind.FIELD, 2021, "Calibre de cuarzo B-2", Color(0.74, 0.75, 0.78)],
	"lumea_rose": ["Rose", WatchModel.Kind.DRESS, 2022, "Calibre manual L-17", Color(0.88, 0.66, 0.54)],
	"atria_chrono": ["Chrono", WatchModel.Kind.CHRONOGRAPH, 2022, "Calibre automático AT-50", Color(0.76, 0.77, 0.8)],
	"corvane_aero": ["Aero", WatchModel.Kind.FIELD, 2022, "Calibre automático C-26", Color(0.7, 0.71, 0.72)],
	"solenne_classic": ["Classic", WatchModel.Kind.DRESS, 2023, "Calibre automático S-31", Color(0.88, 0.72, 0.4)],
	"ondara_deep": ["Deep", WatchModel.Kind.DIVER, 2023, "Calibre automático O-600", Color(0.72, 0.73, 0.76)],
	"haldric_regent": ["Regent", WatchModel.Kind.CHRONOGRAPH, 2024, "Calibre automático H-72", Color(0.88, 0.72, 0.4)],
	"astrelle_noir": ["Noir", WatchModel.Kind.DRESS, 2024, "Calibre automático AS-9", Color(0.3, 0.3, 0.33)],
	"mareva_tourbillon": ["Tourbillon", WatchModel.Kind.DRESS, 2025, "Calibre manual M-60", Color(0.82, 0.83, 0.86)],
	"obrion_grand": ["Grand", WatchModel.Kind.DRESS, 2025, "Calibre manual OB-1", Color(0.9, 0.74, 0.42)],
}
## Parte del valor de cada pieza en los sencillos, y lo que se separa al explotarlo.
const SIMPLE_PARTS := {"case": [0.2, 0.0], "strap": [0.05, -0.012], "caseback": [0.05, -0.024], "crown": [0.04, 0.0], "bezel": [0.07, 0.016],
	"crystal": [0.05, 0.028], "hands": [0.06, 0.011], "dial": [0.13, 0.005], "movement": [0.35, -0.011]}


func _initialize() -> void:
	for id in SIMPLE:
		_make_simple(id)
	for id in WATCHES:
		_make(id)
	quit()


## Nueve piezas: el movimiento va entero.
func _make_simple(id: String) -> void:
	var w: Array = SIMPLE[id]
	var c: Array = WatchDisplay.NEW_WATCHES[id]
	var family: String = c[0]
	var steel: bool = PartBuilder.LOOKS[family]["strap"] == "steel"
	var ceramic: bool = PartBuilder.LOOKS[family]["bezel"] in ["dive", "tachy"]
	var looks := {"case": [c[1], 1.0, 0.25], "strap": [c[5], 1.0 if steel else 0.0, 0.3 if steel else 0.65], "caseback": [c[1], 1.0, 0.25],
		"crown": [c[1], 1.0, 0.2], "bezel": [c[2], 0.3 if ceramic else 1.0, 0.15], "crystal": [Color(0.85, 0.92, 1, 0.08), 0.0, 0.05],
		"hands": [c[4], 0.6, 0.25], "dial": [c[3], 0.0, 0.4], "movement": [w[4], 1.0, 0.33]}
	var names := {"caseback": "Fondo de acero", "crown": "Corona", "crystal": "Cristal", "movement": w[3], "strap": "Brazalete de acero" if steel else "Correa"}
	var m := WatchModel.new()
	m.id = id
	m.brand = String(Catalog.watch_name(id)).get_slice(" ", 0)
	m.model_name = w[0]
	m.kind = w[1]
	m.movement = WatchModel.Movement.AUTOMATIC if "automático" in String(w[3]) else (WatchModel.Movement.QUARTZ if "cuarzo" in String(w[3]) else WatchModel.Movement.MANUAL)
	m.year = w[2]
	m.mint_value = int(Catalog.get_watch(id)["market"])
	var defs := _slots(m.mint_value)
	for slot: String in SIMPLE_PARTS:
		var d: Array = defs[slot]
		var p := PartDef.new()
		p.id = StringName(family + ("_auto_" if slot == "movement" and "automático" in String(w[3]) else "_") + slot)
		p.display_name = names.get(slot, d[0])
		p.category = d[1]
		p.base_value = maxi(100, int(m.mint_value * float(SIMPLE_PARTS[slot][0]) * 0.6 / 100.0) * 100)
		p.tool_required = d[3]
		p.allowed_actions.assign(d[4])
		p.proto_color = looks[slot][0]
		p.proto_metallic = looks[slot][1]
		p.proto_roughness = looks[slot][2]
		var path := "res://data/parts/%s_%s.tres" % [family, slot]
		ResourceSaver.save(p, path)
		p.take_over_path(path)
		var s := SlotDef.new()
		s.slot = slot
		s.default_part = p
		s.blocked_by.assign(d[5].filter(func(b): return SIMPLE_PARTS.has(b)).map(func(b): return StringName(b)))
		s.removable = slot != "case"
		s.required_to_run = d[6]
		s.local_position = d[7]
		s.explode_offset = Vector3(0.018, 0, 0) if slot == "crown" else Vector3(0, SIMPLE_PARTS[slot][1], 0)
		m.slots.append(s)
	ResourceSaver.save(m, "res://data/watches/%s.tres" % id)
	print("%s: %d piezas" % [id, m.slots.size()])


func _make(id: String) -> void:
	var w: Array = WATCHES[id]
	var family: String = id.get_slice("_", 0)
	var look: Dictionary = PartBuilder.LOOKS[family]
	var mint := int(Catalog.get_watch(id)["market"])
	var defs := _slots(mint)
	if not look.has("module"):
		defs.erase("module")
	var strap: String = look["strap"]
	var ceramic: bool = not look["bezel"] in ["smooth", "fluted"]
	var looks := {
		"case": [w[3], 1.0, 0.24], "strap": [w[7], 1.0 if strap == "steel" else 0.0, 0.3 if strap == "steel" else 0.65], "caseback": [w[3], 1.0, 0.25],
		"crown": [w[3], 1.0, 0.2], "bezel": [w[4], 0.3 if ceramic else 1.0, 0.15], "crystal": [Color(0.85, 0.92, 1, 0.08), 0.0, 0.05],
		"hands": [w[6], 0.6, 0.25], "dial": [w[5], 0.0, 0.4], "module": [Color(0.7, 0.71, 0.74), 1.0, 0.3], "movement": [(w[8] as Color).darkened(0.12), 1.0, 0.35],
		"barrel": [Color(0.86, 0.7, 0.38), 1.0, 0.22], "gears": [Color(0.88, 0.71, 0.38), 1.0, 0.2], "bridge": [w[8], 1.0, 0.24],
		"escapement": [Color(0.82, 0.83, 0.86), 1.0, 0.15], "balance": [Color(0.9, 0.73, 0.4), 1.0, 0.16], "rotor": [w[9], 1.0, 0.2]}
	var m := WatchModel.new()
	m.id = id
	m.brand = String(Catalog.watch_name(id)).get_slice(" ", 0)
	m.model_name = w[0]
	m.kind = w[1]
	m.movement = WatchModel.Movement.AUTOMATIC
	m.year = w[2]
	m.mint_value = mint
	for slot: String in defs:
		var d: Array = defs[slot]
		var p := PartDef.new()
		p.id = StringName(family + "_" + slot)
		p.display_name = String(d[0]) if slot != "module" else String(MODULES[look["module"]])
		if slot == "movement":
			p.display_name += String(look["calibre"])
		elif slot == "strap" and strap == "steel":
			p.display_name = "Brazalete de acero"
		p.category = d[1]
		p.base_value = maxi(100, int(mint * float(d[2]) * 0.6 / 100.0) * 100)
		p.tool_required = d[3]
		p.allowed_actions.assign(d[4])
		p.proto_color = looks[slot][0]
		p.proto_metallic = looks[slot][1]
		p.proto_roughness = looks[slot][2]
		var path := "res://data/parts/%s_%s.tres" % [family, slot]
		ResourceSaver.save(p, path)
		p.take_over_path(path)
		var s := SlotDef.new()
		s.slot = slot
		s.default_part = p
		s.blocked_by.assign(d[5].filter(func(b): return defs.has(b)).map(func(b): return StringName(b)))
		s.removable = slot != "case"
		s.required_to_run = d[6]
		s.local_position = d[7]
		s.explode_offset = d[8]
		m.slots.append(s)
	ResourceSaver.save(m, "res://data/watches/%s.tres" % id)
	print("%s: %d piezas" % [id, m.slots.size()])

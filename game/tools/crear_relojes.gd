extends SceneTree
## Escribe las fichas de los relojes de marca. Los que se desarman enteros: sus piezas (data/parts) y el modelo
## con sus huecos (data/watches). Para cambiar uno, se cambia la tabla y se vuelve a ejecutar:
## Godot --headless --path game -s res://tools/crear_relojes.gd   (y después tests/bake_props.gd)

const Catalog = preload("res://scripts/core/catalog.gd")
const S := Color(0.78, 0.79, 0.81)
const GOLD := Color(0.9, 0.7, 0.32)
const ROSE := Color(0.88, 0.6, 0.48)
const SILVER := Color(0.93, 0.93, 0.92)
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
	"edevane_salto": ["Salto", WatchModel.Kind.DRESS, 2024, S, S, Color(0.03, 0.19, 0.14), Color(0.93, 0.94, 0.95), Color(0.1, 0.07, 0.05), Color(0.8, 0.81, 0.84), Color(0.86, 0.87, 0.9)],
	"grivald_regata": ["Regata", WatchModel.Kind.DIVER, 2023, S, Color(0.02, 0.06, 0.2), Color(0.94, 0.95, 0.96), Color(0.9, 0.93, 0.86), Color(0.02, 0.07, 0.22), Color(0.66, 0.68, 0.72), Color(0.75, 0.12, 0.1)],
	"auremont_abanico": ["Abanico", WatchModel.Kind.DRESS, 2024, ROSE, ROSE, Color(0.42, 0.08, 0.06), Color(0.96, 0.8, 0.66), Color(0.24, 0.07, 0.05), Color(0.88, 0.68, 0.56), ROSE],
	"zephirel_orbita": ["Órbita", WatchModel.Kind.DRESS, 2025, Color(0.88, 0.89, 0.92), Color(0.9, 0.91, 0.94), Color(0.02, 0.04, 0.16), Color(0.94, 0.85, 0.62), Color(0.03, 0.05, 0.14), Color(0.34, 0.4, 0.62), GOLD],
	"zarkeron_doble": ["Doble Tourbillon", WatchModel.Kind.DRESS, 2025, Color(0.2, 0.19, 0.22), ROSE, Color(0.13, 0.11, 0.17), ROSE, Color(0.06, 0.05, 0.07), Color(0.26, 0.24, 0.3), ROSE],
	"argentel_plata": ["Plata", WatchModel.Kind.DRESS, 2022, SILVER, SILVER, Color(0.9, 0.91, 0.93), Color(0.08, 0.14, 0.42), Color(0.12, 0.13, 0.17), Color(0.88, 0.89, 0.92), SILVER],
	"krevast_polar": ["Polar", WatchModel.Kind.DIVER, 2023, S, Color(0.86, 0.9, 0.93), Color(0.62, 0.8, 0.9), Color(0.05, 0.13, 0.2), Color(0.85, 0.88, 0.9), Color(0.7, 0.76, 0.82), Color(0.35, 0.6, 0.78)],
	"volcaris_lava": ["Lava", WatchModel.Kind.CHRONOGRAPH, 2024, Color(0.09, 0.08, 0.08), Color(0.13, 0.1, 0.09), Color(0.08, 0.05, 0.05), Color(0.94, 0.9, 0.86), BLACK, Color(0.17, 0.12, 0.11), Color(0.85, 0.24, 0.06)],
	"numantis_regulador": ["Regulador", WatchModel.Kind.DRESS, 2024, Color(0.72, 0.66, 0.54), Color(0.74, 0.68, 0.56), Color(0.92, 0.88, 0.78), Color(0.07, 0.12, 0.34), Color(0.3, 0.2, 0.11), Color(0.82, 0.72, 0.5), Color(0.8, 0.66, 0.4)],
	"regalune_corona": ["Corona", WatchModel.Kind.DRESS, 2025, GOLD, GOLD, Color(0.12, 0.05, 0.24), Color(0.96, 0.82, 0.48), Color(0.11, 0.05, 0.18), Color(0.86, 0.72, 0.42), GOLD],
	"thaloren_abismo": ["Abismo", WatchModel.Kind.DIVER, 2025, Color(0.52, 0.55, 0.58), Color(0.01, 0.12, 0.15), Color(0.01, 0.24, 0.3), Color(0.9, 0.97, 0.95), Color(0.02, 0.1, 0.13), Color(0.3, 0.42, 0.46), Color(0.1, 0.55, 0.62)],
	"draquelion_escama": ["Escama", WatchModel.Kind.DRESS, 2025, Color(0.12, 0.34, 0.2), GOLD, Color(0.03, 0.15, 0.09), Color(0.95, 0.8, 0.42), Color(0.03, 0.1, 0.06), Color(0.2, 0.36, 0.26), GOLD],
	"fenixor_brasa": ["Brasa", WatchModel.Kind.DRESS, 2025, ROSE, Color(0.62, 0.12, 0.06), Color(0.5, 0.07, 0.03), Color(0.99, 0.84, 0.55), Color(0.2, 0.04, 0.02), Color(0.9, 0.58, 0.36), Color(0.92, 0.45, 0.18)],
	"meteoryx_hierro": ["Hierro", WatchModel.Kind.DRESS, 2026, Color(0.42, 0.44, 0.47), Color(0.5, 0.52, 0.56), Color(0.5, 0.52, 0.55), Color(0.93, 0.95, 0.98), BLACK, Color(0.36, 0.39, 0.44), Color(0.18, 0.34, 0.72)],
	"iridelle_opalo": ["Ópalo", WatchModel.Kind.DRESS, 2026, Color(0.9, 0.91, 0.94), Color(0.92, 0.93, 0.95), Color(0.78, 0.93, 0.92), Color(0.42, 0.22, 0.6), Color(0.86, 0.9, 0.92), Color(0.84, 0.87, 0.92), Color(0.55, 0.85, 0.82)],
	"umbrakar_eclipse": ["Eclipse", WatchModel.Kind.DRESS, 2026, Color(0.03, 0.03, 0.035), Color(0.04, 0.04, 0.045), Color(0.015, 0.015, 0.02), Color(0.98, 0.76, 0.3), BLACK, Color(0.07, 0.07, 0.08), Color(0.95, 0.68, 0.2)],
	"aeternyx_infinito": ["Infinito", WatchModel.Kind.DRESS, 2026, Color(0.88, 0.89, 0.93), Color(0.44, 0.32, 0.74), Color(0.09, 0.05, 0.2), Color(0.93, 0.9, 0.99), Color(0.08, 0.05, 0.16), Color(0.62, 0.54, 0.86), Color(0.9, 0.86, 0.98)],
}
const MODULES := {"reserve": "Módulo de reserva de marcha", "gmt": "Módulo de segundo huso", "moon": "Módulo de fases de la luna", "chrono": "Módulo de cronógrafo",
	"world": "Módulo de hora mundial", "perpetual": "Módulo de calendario perpetuo", "repeater": "Módulo de sonería",
	"regatta": "Módulo de cuenta atrás", "jump": "Módulo de hora saltante", "retro": "Módulo de fecha retrógrada", "orbit": "Módulo de planetario", "twin": "Diferencial de los dos tourbillons",
	"regulator": "Módulo de regulador", "sun": "Módulo de salida y puesta del sol", "tide": "Módulo de mareas", "automaton": "Leva del autómata", "carousel": "Tren del carrusel",
	"sky": "Módulo del cielo", "equation": "Leva de la ecuación del tiempo", "eclipse": "Módulo de eclipses", "secular": "Módulo de calendario secular"}
const C := PartDef.Category


## hueco: [nombre, categoría, parte del valor, herramienta, acciones, tapado por, hace falta para andar, sitio, separación, gramos]
func _slots() -> Dictionary:
	var f := CalibreBuilder.FACE + 0.001
	var clean := [&"clean"]
	var polish := [&"clean", &"polish"]
	var oil := [&"clean", &"lubricate"]
	var at := func(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, f + y, p.y)
	var out := {
		"case": ["Caja", C.CASE, 0.12, "", polish, [], false, Vector3.ZERO, Vector3.ZERO, 38.0],
		"strap": ["Correa", C.STRAP, 0.03, "", clean, [], false, Vector3.ZERO, Vector3(0, -0.012, 0), 14.0],
		"caseback": ["Fondo de cristal", C.CASEBACK, 0.03, "caseback_wrench", polish, ["strap"], false, Vector3(0, -0.0057, 0), Vector3(0, -0.044, 0), 9.0],
		"crown": ["Corona con emblema", C.CROWN, 0.02, "", oil, ["caseback"], true, Vector3(0.0215, 0, 0), Vector3(0.022, 0, 0), 0.8],
		"stem": ["Tija", C.STEM, 0.01, "", clean, ["caseback", "crown"], true, Vector3(0.0155, 0, 0), Vector3(0.012, 0, 0), 0.12],
		"bezel": ["Bisel", C.BEZEL, 0.05, "bezel_knife", polish, [], false, Vector3(0, 0.0052, 0), Vector3(0, 0.026, 0), 6.0],
		"crystal": ["Cristal de zafiro", C.CRYSTAL, 0.03, "crystal_press", polish, ["bezel"], false, Vector3(0, 0.0063, 0), Vector3(0, 0.036, 0), 1.9],
		"second_hand": ["Segundero", C.SECOND_HAND, 0.01, "hand_levers", clean, ["crystal"], true, Vector3(0, 0.0050, 0), Vector3(0, 0.0215, 0), 0.03],
		"minute_hand": ["Minutero", C.MINUTE_HAND, 0.01, "hand_levers", clean, ["second_hand"], true, Vector3(0, 0.0050, 0), Vector3(0, 0.0185, 0), 0.06],
		"hour_hand": ["Aguja de las horas", C.HOUR_HAND, 0.01, "hand_levers", clean, ["minute_hand"], true, Vector3(0, 0.0050, 0), Vector3(0, 0.0155, 0), 0.05],
		"dial": ["Esfera con sus números", C.DIAL, 0.09, "", clean, ["hour_hand"], false, Vector3(0, 0.0044, 0), Vector3(0, 0.011, 0), 2.4],
		"module": ["", C.MODULE, 0.12, "screwdriver", oil, ["dial"], false, Vector3(0, 0.0032, 0), Vector3(0, 0.0065, 0), 3.2],
		"motion": ["Minutería", C.MOTION, 0.015, "", clean, ["module"], true, Vector3(0, 0.0022, 0), Vector3(0, 0.0025, 0), 0.35],
		"ring": ["Aro del movimiento", C.RING, 0.02, "screwdriver", polish, ["caseback"], false, Vector3(0, f, 0), Vector3(0, -0.010, 0), 2.6],
		"movement": ["Platina del calibre ", C.MOVEMENT, 0.105, "", oil, ["caseback", "crown", "stem", "dial", "module", "motion", "ring", "rotor", "regulator", "balance", "hairspring", "fork", "escapement", "bridge", "remontoir", "third_wheel", "fourth_wheel", "center_wheel", "barrel", "mainspring"], true, Vector3(0, 0.001, 0), Vector3(0, -0.005, 0), 9.5],
		"mainspring": ["Muelle real", C.MAINSPRING, 0.015, "", clean, ["barrel"], true, at.call(CalibreBuilder.BARREL), Vector3(0, -0.0085, 0), 0.5],
		"center_wheel": ["Rueda de centro", C.CENTER_WHEEL, 0.02, "", clean, ["bridge", "barrel", "third_wheel", "fourth_wheel"], true, at.call(Vector2.ZERO), Vector3(0, -0.0085, 0), 0.32],
		"fourth_wheel": ["Cuarta rueda", C.FOURTH_WHEEL, 0.015, "", clean, ["bridge", "third_wheel", "remontoir"], true, at.call(CalibreBuilder.FOURTH), Vector3(0, -0.0105, 0), 0.18],
		"third_wheel": ["Tercera rueda", C.THIRD_WHEEL, 0.015, "", clean, ["bridge", "remontoir"], true, at.call(CalibreBuilder.THIRD), Vector3(0, -0.0125, 0), 0.22],
		"remontoir": ["Fuerza constante", C.REMONTOIR, 0.04, "", clean, ["bridge"], false, at.call(CalibreBuilder.FOURTH), Vector3(0, -0.0145, 0), 0.09],
		"barrel": ["Barrilete", C.BARREL, 0.03, "", oil, ["bridge"], true, at.call(CalibreBuilder.BARREL), Vector3(0, -0.0125, 0), 1.6],
		"escapement": ["Rueda de escape y áncora", C.ESCAPEMENT, 0.05, "", oil, ["fork"], true, at.call(CalibreBuilder.ESCAPE), Vector3(0, -0.0105, 0), 0.15],
		"fork": ["Áncora", C.FORK, 0.02, "", clean, ["hairspring"], true, at.call(CalibreBuilder.FORK), Vector3(0, -0.0125, 0), 0.03],
		"hairspring": ["Espiral", C.HAIRSPRING, 0.02, "", clean, ["balance"], true, at.call(CalibreBuilder.BALANCE), Vector3(0, -0.0165, 0), 0.01],
		"balance": ["Volante con su espiral", C.BALANCE, 0.06, "screwdriver", clean, ["caseback", "rotor", "regulator"], true, at.call(CalibreBuilder.BALANCE), Vector3(0, -0.0215, 0), 0.45],
		"regulator": ["Cuello de cisne", C.REGULATOR, 0.02, "", clean, ["caseback", "rotor"], false, at.call(CalibreBuilder.BALANCE), Vector3(0, -0.026, 0), 0.04],
		"bridge": ["Puentes", C.BRIDGE, 0.05, "", polish, ["caseback", "rotor"], true, at.call(Vector2.ZERO, -0.0014), Vector3(0, -0.019, 0), 3.4],
	}
	for i in CalibreBuilder.SCREWS.size():
		var spot: Vector2 = Vector2.from_angle(deg_to_rad(CalibreBuilder.SCREWS[i].x)) * CalibreBuilder.SCREWS[i].y
		out["screw_%d" % (i + 1)] = ["Tornillo de puente", C.SCREW, 0.002, "screwdriver", clean, ["caseback", "rotor"], i < 2, at.call(spot, -0.0021), Vector3(0, -0.026, 0), 0.02]
		out["bridge"][5].append("screw_%d" % (i + 1))
	out["rotor"] = ["Rotor con emblema", C.ROTOR, 0.05, "screwdriver", polish, ["caseback"], false, at.call(Vector2.ZERO, -0.0026), Vector3(0, -0.034, 0), 4.2]
	return out


## Lo que lleva cada reloj: cuanto más raro, más piezas sueltas y más mecanismo.
func _choose(id: String, look: Dictionary, auto: bool, quartz: bool) -> Dictionary:
	var out := _slots()
	var tier := Rarity.of(id)
	for i in [0, 1, 2]:
		if not i in PartBuilder.hands_of(look):
			out.erase(["hour_hand", "minute_hand", "second_hand"][i])
	for i in range([2, 3, 4, 4, 4, 5, 6, 6][tier], CalibreBuilder.SCREWS.size()):
		out.erase("screw_%d" % (i + 1))
	for e in [["module", look.has("module")], ["rotor", auto], ["mainspring", not quartz], ["fork", not quartz and tier >= Rarity.RARE],
			["hairspring", not quartz and tier >= Rarity.EPIC], ["regulator", not quartz and tier >= Rarity.LEGENDARY],
			["remontoir", not quartz and tier >= Rarity.MYTHIC], ["ring", tier >= Rarity.EXOTIC]]:
		if not e[1]:
			out.erase(e[0])
	if out.has("fork"):
		out["escapement"][0] = "Rueda de escape"
	if out.has("hairspring"):
		out["balance"][0] = "Volante"
	return out


## Quién tapa a quién, saltando las piezas que este reloj no lleva.
func _covers(defs: Dictionary, names: Array) -> Array[StringName]:
	var all := _slots()
	var out: Array[StringName] = []
	for b: String in names:
		if defs.has(b):
			if not StringName(b) in out:
				out.append(StringName(b))
		elif b in ["second_hand", "minute_hand", "hour_hand", "module", "fork", "hairspring"]:  # lo tapa lo que tapaba a esa
			for c in _covers(defs, all[b][5]):
				if not c in out:
					out.append(c)
	return out


## Los más sencillos, sin función: [modelo, tipo, año, calibre, color de los puentes]. Sus colores están en WatchDisplay.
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
	"nimbo_pop": ["Pop", WatchModel.Kind.FIELD, 2022, "Calibre de cuarzo N-1", Color(0.76, 0.77, 0.8)],
	"bauro_cuadro": ["Cuadro", WatchModel.Kind.DRESS, 2022, "Calibre de cuarzo BR-4", Color(0.74, 0.74, 0.76)],
	"casteline_perla": ["Perla", WatchModel.Kind.DRESS, 2023, "Calibre manual CS-12", Color(0.82, 0.83, 0.87)],
	"perlisse_brillo": ["Brillo", WatchModel.Kind.DRESS, 2023, "Calibre automático PR-19", Color(0.88, 0.72, 0.42)],
	"malkor_octa": ["Octa", WatchModel.Kind.DIVER, 2023, "Calibre automático MK-8", Color(0.5, 0.52, 0.56)],
	"tibrel_uno": ["Uno", WatchModel.Kind.FIELD, 2021, "Calibre de cuarzo TB-1", Color(0.78, 0.79, 0.82)],
	"juncal_eco": ["Eco", WatchModel.Kind.FIELD, 2022, "Calibre manual JC-5", Color(0.72, 0.7, 0.6)],
	"florvena_brisa": ["Brisa", WatchModel.Kind.DRESS, 2023, "Calibre manual FV-18", Color(0.84, 0.82, 0.9)],
	"cuprano_bronce": ["Bronce", WatchModel.Kind.DIVER, 2023, "Calibre automático CU-29", Color(0.7, 0.46, 0.26)],
}
## Parte del valor de cada pieza en los sencillos, donde la caja y la esfera pesan más.
const SIMPLE_PARTS := {"case": 0.2, "strap": 0.05, "caseback": 0.05, "crown": 0.035, "bezel": 0.07, "crystal": 0.05, "dial": 0.13,
	"second_hand": 0.015, "minute_hand": 0.02, "hour_hand": 0.02, "movement": 0.08}
## En los de cuarzo, lo que ocupa el lugar del muelle, el escape y el volante.
const QUARTZ := {"barrel": "Pila de botón", "gears": "Tren de ruedas", "bridge": "Puente", "escapement": "Motor paso a paso", "balance": "Circuito, cristal de cuarzo y bobina"}


func _initialize() -> void:
	for id in SIMPLE:
		_make_simple(id)
	for id in WATCHES:
		_make(id)
	quit()


## Lo que comparten todos los calibres: color, brillo y aspereza de cada pieza de dentro.
func _inner_looks(bridge: Color, quartz: bool, crown: Array, hands: Color) -> Dictionary:
	var steel := [Color(0.82, 0.83, 0.86), 1.0, 0.15]
	var out := {"movement": [CalibreBuilder.plate_tone(bridge), 1.0, 0.35], "bridge": [bridge, 1.0, 0.24], "stem": steel, "crown": crown,
		"barrel": [Color(0.8, 0.81, 0.84) if quartz else Color(0.86, 0.7, 0.38), 1.0, 0.2], "mainspring": [Color(0.62, 0.66, 0.74), 1.0, 0.16],
		"escapement": steel, "fork": steel, "balance": [Color(0.9, 0.73, 0.4), 1.0, 0.16], "hairspring": [Color(0.12, 0.25, 0.75), 1.0, 0.25],
		"regulator": steel, "remontoir": [Color(0.9, 0.73, 0.4), 1.0, 0.15], "ring": [bridge.lightened(0.1), 1.0, 0.25], "module": [Color(0.7, 0.71, 0.74), 1.0, 0.3]}
	for s in ["center_wheel", "third_wheel", "fourth_wheel", "motion"]:
		out[s] = [CalibreBuilder.GEAR, 1.0, 0.2]
	for s in ["hour_hand", "minute_hand", "second_hand"]:
		out[s] = [hands, 0.6, 0.25]
	for i in 6:
		out["screw_%d" % (i + 1)] = [CalibreBuilder.BLUED, 1.0, 0.18]
	return out


func _make_simple(id: String) -> void:
	var w: Array = SIMPLE[id]
	var c: Array = WatchDisplay.NEW_WATCHES[id]
	var family: String = c[0]
	var look: Dictionary = PartBuilder.LOOKS[family]
	var steel: bool = look["strap"] == "steel"
	var ceramic: bool = look["bezel"] in ["dive", "tachy"]
	var auto := "automático" in String(w[3])
	var quartz := "cuarzo" in String(w[3])
	var looks := _inner_looks(w[4], quartz, [c[1], 1.0, 0.2], c[4])
	looks.merge({"case": [c[1], 1.0, 0.25], "strap": [c[5], 1.0 if steel else 0.0, 0.3 if steel else 0.65], "caseback": [c[1], 1.0, 0.25],
		"bezel": [c[2], 0.3 if ceramic else 1.0, 0.15], "crystal": [Color(0.85, 0.92, 1, 0.08), 0.0, 0.05], "dial": [c[3], 0.0, 0.4],
		"rotor": [look.get("trim", Color(0.8, 0.66, 0.36)), 1.0, 0.2]})
	var names := {"caseback": "Fondo de acero", "crown": "Corona", "crystal": "Cristal", "movement": "Platina del c" + String(w[3]).substr(1), "strap": "Brazalete de acero" if steel else "Correa"}
	if quartz:
		names.merge(QUARTZ)
	_write(id, family, w, WatchModel.Movement.AUTOMATIC if auto else (WatchModel.Movement.QUARTZ if quartz else WatchModel.Movement.MANUAL), looks, names, SIMPLE_PARTS)


func _make(id: String) -> void:
	var w: Array = WATCHES[id]
	var family: String = id.get_slice("_", 0)
	var look: Dictionary = PartBuilder.LOOKS[family]
	var steel: bool = look["strap"] == "steel"
	var ceramic: bool = not look["bezel"] in ["smooth", "fluted"]
	var looks := _inner_looks(w[8], false, [w[3], 1.0, 0.2], w[6])
	looks.merge({"case": [w[3], 1.0, 0.24], "strap": [w[7], 1.0 if steel else 0.0, 0.3 if steel else 0.65], "caseback": [w[3], 1.0, 0.25],
		"bezel": [w[4], 0.3 if ceramic else 1.0, 0.15], "crystal": [Color(0.85, 0.92, 1, 0.08), 0.0, 0.05], "dial": [w[5], 0.0, 0.4], "rotor": [w[9], 1.0, 0.2]})
	var names := {"movement": "Platina del calibre " + String(look["calibre"])}
	if look.has("module"):
		names["module"] = MODULES[look["module"]]
	if steel:
		names["strap"] = "Brazalete de acero"
	_write(id, family, w, WatchModel.Movement.AUTOMATIC, looks, names, {})


func _write(id: String, family: String, w: Array, movement: int, looks: Dictionary, names: Dictionary, share: Dictionary) -> void:
	var mint := int(Catalog.get_watch(id)["market"])
	var defs := _choose(id, PartBuilder.LOOKS[family], movement == WatchModel.Movement.AUTOMATIC, movement == WatchModel.Movement.QUARTZ)
	var m := WatchModel.new()
	m.id = id
	m.brand = String(Catalog.watch_name(id)).get_slice(" ", 0)
	m.model_name = w[0]
	m.kind = w[1]
	m.movement = movement as WatchModel.Movement
	m.year = w[2]
	m.mint_value = mint
	var screw: PartDef = null
	var grams := 0.0
	for slot: String in defs:
		var d: Array = defs[slot]
		var one_screw := slot.begins_with("screw_")
		var p := PartDef.new()
		if one_screw and screw:  # todos los tornillos son el mismo repuesto
			p = screw
		else:
			p.id = StringName(family + ("_screw" if one_screw else "_" + slot))
			p.display_name = names.get(slot, d[0])
			p.category = d[1]
			p.base_value = maxi(100, int(mint * float(share.get(slot, d[2])) * 0.6 / 100.0) * 100)
			p.tool_required = d[3]
			p.allowed_actions.assign(d[4])
			p.bare = slot == "escapement" and defs.has("fork") or slot == "balance" and defs.has("hairspring")
			p.weight = 62.0 if slot == "strap" and PartBuilder.LOOKS[family]["strap"] == "steel" else d[9]
			p.proto_color = looks[slot][0]
			p.proto_metallic = looks[slot][1]
			p.proto_roughness = looks[slot][2]
			if slot != "case":
				_save(p)
			if one_screw:
				screw = p
		grams += p.weight
		var s := SlotDef.new()
		s.slot = slot
		s.default_part = p
		s.blocked_by = _covers(defs, d[5])
		s.removable = slot != "case"
		s.required_to_run = d[6]
		s.local_position = d[7]
		s.explode_offset = d[8]
		m.slots.append(s)
	var case_def: PartDef = m.slots[0].default_part
	if AuthTests.SPECS.has(id):  # que las piezas sumen lo que dice la ficha
		case_def.weight = maxf(12.0, float(AuthTests.SPECS[id]["weight"]) - (grams - case_def.weight))
	_save(case_def)
	ResourceSaver.save(m, "res://data/watches/%s.tres" % id)
	print("%s: %d piezas" % [id, m.slots.size()])


func _save(p: PartDef) -> void:
	var path := "res://data/parts/%s.tres" % p.id
	ResourceSaver.save(p, path)
	p.take_over_path(path)

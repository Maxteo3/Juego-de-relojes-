class_name AuthTests
extends RefCounted
## Pruebas del puesto de autenticidad. Cada una da una medida y lo que dice la ficha del fabricante:
## comparar es cosa del jugador. Un original siempre cuadra con su ficha.
## `tool`: 1 viene con el puesto, 2 kit de autenticidad, 3 analizador de calibre.
## `catches`: qué copias delata (1 burda, 2 buena, 3 casi perfecta).

const TESTS := [
	{"id": "lupa", "name": "Lupa", "tool": 1, "catches": [1], "look": "Mira las letras y los puntos de la esfera."},
	{"id": "peso", "name": "Balanza", "tool": 1, "catches": [1, 2], "look": "Compara el peso con el de la ficha."},
	{"id": "sonido", "name": "Escuchar", "tool": 1, "catches": [1], "look": "Cuenta los tics de un segundo."},
	{"id": "serie", "name": "N.º de serie", "tool": 2, "catches": [1, 2], "look": "Busca el número en el registro de la casa."},
	{"id": "uv", "name": "Luz negra", "tool": 2, "catches": [1, 2], "look": "Fíjate en cuánto brilla la pintura."},
	{"id": "calibre", "name": "Calibre", "tool": 3, "catches": [1, 2, 3], "look": "Cuenta los rubíes y lee el grabado."},
]
const NEEDS := {2: ["auth_kit", "Kit de autenticidad"], 3: ["calibre_analyzer", "Analizador de calibre"]}
const WEIGHT_MARGIN := 3.0  ## gramos

## Ficha de cada modelo. `glow`: brillo de la pintura luminosa con luz negra (0 a 1).
const SPECS := {
	"diver_1968": {"weight": 142.0, "ticks": 5, "year": 68, "serial": [2000, 4999], "rubies": 9, "calibre": "NT-22", "glow": 0.25, "glow_text": "Brillo tenue y verdoso, gastado por los años."},
	"dress_1975": {"weight": 58.0, "ticks": 6, "year": 75, "serial": [1000, 3999], "rubies": 8, "calibre": "V-75", "glow": 0.0, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"telmaro_reserva": {"weight": 76.0, "ticks": 6, "year": 21, "serial": [1000, 4999], "rubies": 7, "calibre": "TM-72", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"norvaltis_gmt": {"weight": 151.0, "ticks": 6, "year": 22, "serial": [2000, 6999], "rubies": 8, "calibre": "NV-24", "glow": 0.45, "glow_text": "Brillo verde parejo en agujas y puntos."},
	"ilvane_luna": {"weight": 71.0, "ticks": 5, "year": 23, "serial": [100, 1999], "rubies": 9, "calibre": "IL-29", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"quorvex_abierto": {"weight": 88.0, "ticks": 6, "year": 24, "serial": [1, 999], "rubies": 6, "calibre": "QX-0", "glow": 0.35, "glow_text": "Brillan solo las puntas naranjas de las agujas."},
	"drakmor_flyback": {"weight": 129.0, "ticks": 6, "year": 23, "serial": [100, 1499], "rubies": 9, "calibre": "DK-13", "glow": 0.40, "glow_text": "Brillo parejo en las dos agujas grandes."},
	"velquist_mundi": {"weight": 83.0, "ticks": 5, "year": 24, "serial": [1, 799], "rubies": 8, "calibre": "VQ-24", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"sovrane_perpetuo": {"weight": 112.0, "ticks": 5, "year": 25, "serial": [1, 499], "rubies": 7, "calibre": "SV-1461", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"orsavel_sonata": {"weight": 138.0, "ticks": 5, "year": 25, "serial": [1, 99], "rubies": 9, "calibre": "OR-60", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"edevane_salto": {"weight": 79.0, "ticks": 5, "year": 24, "serial": [1, 899], "rubies": 7, "calibre": "ED-12", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"grivald_regata": {"weight": 134.0, "ticks": 6, "year": 23, "serial": [100, 1999], "rubies": 8, "calibre": "GV-10", "glow": 0.50, "glow_text": "Brillo verde parejo en agujas y puntos."},
	"auremont_abanico": {"weight": 86.0, "ticks": 5, "year": 24, "serial": [1, 699], "rubies": 8, "calibre": "AU-31", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"zephirel_orbita": {"weight": 104.0, "ticks": 5, "year": 25, "serial": [1, 299], "rubies": 9, "calibre": "ZP-8", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"zarkeron_doble": {"weight": 149.0, "ticks": 5, "year": 25, "serial": [1, 49], "rubies": 9, "calibre": "ZK-2", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"argentel_plata": {"weight": 94.0, "ticks": 6, "year": 22, "serial": [1000, 4999], "rubies": 8, "calibre": "AG-92", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"krevast_polar": {"weight": 138.0, "ticks": 6, "year": 23, "serial": [2000, 6999], "rubies": 7, "calibre": "KV-90", "glow": 0.45, "glow_text": "Brillo celeste parejo en agujas y puntos."},
	"volcaris_lava": {"weight": 118.0, "ticks": 6, "year": 24, "serial": [100, 1499], "rubies": 8, "calibre": "VL-7", "glow": 0.40, "glow_text": "Brillan solo las puntas de las agujas."},
	"numantis_regulador": {"weight": 92.0, "ticks": 5, "year": 24, "serial": [1, 999], "rubies": 7, "calibre": "NU-3", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"regalune_corona": {"weight": 127.0, "ticks": 5, "year": 25, "serial": [1, 199], "rubies": 9, "calibre": "RG-12", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"thaloren_abismo": {"weight": 163.0, "ticks": 6, "year": 25, "serial": [1, 299], "rubies": 8, "calibre": "TH-1000", "glow": 0.50, "glow_text": "Brillo turquesa muy fuerte en agujas y puntos."},
	"draquelion_escama": {"weight": 146.0, "ticks": 5, "year": 25, "serial": [1, 77], "rubies": 9, "calibre": "DQ-10", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"fenixor_brasa": {"weight": 141.0, "ticks": 5, "year": 25, "serial": [1, 77], "rubies": 8, "calibre": "FX-60", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"meteoryx_hierro": {"weight": 152.0, "ticks": 5, "year": 26, "serial": [1, 33], "rubies": 9, "calibre": "MX-23", "glow": 0.30, "glow_text": "Brillan las estrellas del disco."},
	"iridelle_opalo": {"weight": 109.0, "ticks": 5, "year": 26, "serial": [1, 33], "rubies": 8, "calibre": "IR-16", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"umbrakar_eclipse": {"weight": 157.0, "ticks": 5, "year": 26, "serial": [1, 9], "rubies": 9, "calibre": "UK-0", "glow": 0.20, "glow_text": "Brilla solo la corona alrededor de la luna."},
	"aeternyx_infinito": {"weight": 171.0, "ticks": 5, "year": 26, "serial": [1, 9], "rubies": 9, "calibre": "AX-400", "glow": 0.00, "glow_text": "No lleva pintura luminosa: no brilla nada."},
	"field_1962": {"weight": 74.0, "ticks": 5, "year": 62, "serial": [5000, 7999], "rubies": 7, "calibre": "M-6", "glow": 0.18, "glow_text": "Brillo muy tenue, casi apagado."},
}


static func get_test(id: String) -> Dictionary:
	for t in TESTS:
		if t["id"] == id:
			return t
	return {}


static func spec(w: WatchInstance) -> Dictionary:
	return SPECS.get(w.model_key(), SPECS["diver_1968"])


## ¿Delata esta prueba a este reloj?
static func gives_away(w: WatchInstance, id: String) -> bool:
	return w.is_replica() and get_test(id)["catches"].has(w.authenticity) and not (id == "sonido" and not w.is_running())


## Hace la prueba: {"expected": String, "reading": String, y los datos para dibujarla}. Un mismo
## reloj da siempre lo mismo.
static func run(w: WatchInstance, id: String) -> Dictionary:
	var s := spec(w)
	var bad := gives_away(w, id)
	var crude := w.authenticity == WatchInstance.Auth.REPLICA_CRUDE
	var rng := RandomNumberGenerator.new()
	rng.seed = (w.uid + id).hash()
	match id:
		"lupa":
			return {"expected": "Letras derechas y puntos a la misma distancia.", "reading": "Esfera a 10 aumentos.",
				"brand": w.model.brand.to_upper(), "crooked": bad, "seed": rng.randi()}
		"peso":
			var g: float = s["weight"] + rng.randf_range(-2.0, 2.0)
			if bad:
				g = s["weight"] * rng.randf_range(0.62, 0.78) if crude else s["weight"] - rng.randf_range(5.5, 9.0)
			return {"expected": "%d g, con un margen de ±%d g." % [int(s["weight"]), int(WEIGHT_MARGIN)],
				"reading": "%s g" % ("%.1f" % g).replace(".", ","), "grams": snappedf(g, 0.1)}
		"sonido":
			var n: int = 1 if bad else int(s["ticks"])
			if not w.is_running():
				n = 0
			return {"expected": "%d tics por segundo." % int(s["ticks"]),
				"reading": "El reloj no anda: no se oye nada." if n == 0 else "%d %s por segundo" % [n, "tic" if n == 1 else "tics"], "ticks": n}
		"serie":
			var num := rng.randi_range(int(s["serial"][0]), int(s["serial"][1]))
			var year: int = s["year"]
			if bad:
				if rng.randf() < 0.5:
					year += rng.randi_range(4, 11)
				else:
					num = int(s["serial"][1]) + rng.randi_range(400, 1900)
			return {"expected": "Del %02d-%04d al %02d-%04d." % [s["year"], s["serial"][0], s["year"], s["serial"][1]],
				"reading": "Grabado: %02d-%04d" % [year, num], "number": "%02d-%04d" % [year, num]}
		"uv":
			var glow: float = s["glow"]
			if bad:
				glow = rng.randf_range(0.85, 1.0)
			return {"expected": s["glow_text"], "reading": "Esfera a oscuras, bajo la luz negra.", "glow": glow}
		"calibre":
			var rubies: int = s["rubies"]
			var mark: String = s["calibre"]
			if bad:
				rubies -= rng.randi_range(2, 3)
				if crude:
					mark = "QUARTZ"
			return {"expected": "%d rubíes a la vista y grabado «%s»." % [int(s["rubies"]), s["calibre"]],
				"reading": "Movimiento bajo el microscopio.", "rubies": rubies, "mark": mark}
	return {}


## Nombres de las pruebas hechas que delataban la copia.
static func clues(w: WatchInstance, done: Array) -> Array:
	return done.filter(func(id): return gives_away(w, id)).map(func(id): return String(get_test(id)["name"]).to_lower())
